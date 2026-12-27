extends Control
## The crossing owns the stage clock, checkpoints and squad. The field supplies
## third-person movement, weapon physics, enemy AI and rendering.
const Profile = preload("res://scripts/stages/progress.gd")
const Course = preload("res://scripts/stages/course.gd")
const Squad = preload("res://scripts/stages/squad.gd")
const View = preload("res://scripts/stages/view.gd")
const Tracer = preload("res://scripts/stages/tracer.gd")
const Gear = preload("res://scripts/wilds/gear.gd")
const Packs = preload("res://scripts/scavenge/wild_packs.gd")
const MINT = Color("#85f9d0")
const GOLD = Color("#ffcf74")
const SKY = Color("#78deff")
const WEB_RELOCK_DELAY_MS = 1500
var game
var field
var sim
var level
var course
var squad
var gear
var tracer: Tracer
var trip := {}
var profile
var ui
var wild_packs
var last_field_load = {}
var field_decode_usec := 0
var mode := "loading"
var source_save
var source_persist
var source_config
var testing := false
var hint := ""
var hint_color := MINT
var hint_left := 0.0
var stride := 0.0
var caches := 0
var lock_requested := 0
var lock_denied := false
var relock_after := 0
var relock_queued := false
var failure := ""
var retry := false
var fresh_clear := false
var busy := false
var missing := ""


func _ready():
	game = get_node("/root/Game")
	source_save = game.save
	source_persist = game.persist
	source_config = game.scavenge
	game.persist = false
	game.save = {"machines": [], "bench": [], "cores": {}, "field_missions": {}, "route": [], "cells": 0}
	game.scavenge = source_config.duplicate(true)
	testing = DisplayServer.get_name() == "headless" or "--playtest-stages" in OS.get_cmdline_user_args()
	profile = Profile.read("" if testing else Profile.SAVE)
	wild_packs = Packs.new()
	add_child(wild_packs)
	ui = View.new()
	ui.w = self
	add_child(ui)
	ui.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var cfg = game.scavenge
	cfg.guardian = ""
	cfg.shardwing_roosts = 0
	cfg.region_rules = {}
	cfg.rooms = 5
	cfg.guardian_wake = 12.0
	cfg.reinforce_every = 99999
	cfg.extraction = {"hold_radius": 2.65, "waves": []}
	cfg.extract_seconds = .01
	cfg.extract_radius = 2.65
	cfg.tier_hp_step = 0
	cfg.tier_damage_step = 0
	prepare()


func _exit_tree():
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	if OS.has_feature("web"):
		JavaScriptBridge.eval("window.chemicalityStagesReady=false")
	if game != null and is_instance_valid(game):
		game.save = source_save
		game.scavenge = source_config
		game.persist = source_persist


func story():
	if mode in ["start", "shop", "lost"]:
		get_tree().set_meta("chemicality_story", true)
		get_tree().reload_current_scene()


func prepare():
	if busy:
		return
	busy = true
	mode = "loading"
	missing = ""
	ui.confirm = false
	ui.selected = ""
	if OS.has_feature("web"):
		JavaScriptBridge.eval("window.chemicalityStagesReady=false")
	if is_instance_valid(field):
		field.queue_free()
		await get_tree().process_frame
	course = Course.new(profile)
	game.scavenge.map_size = course.size
	game.scavenge.sight = 14.0 + course.number * .63
	squad = Squad.new()
	gear = Gear.new()
	trip = {"weapon": profile.gun}
	stride = 0
	caches = 0
	hint_left = 0
	lock_denied = false
	relock_queued = false
	# Download only the known squad and the animals on this route. The bench
	# must also be ready if the player swaps right before starting.
	var families = []
	for id in profile.found + course.encounters.keys():
		var family = Packs.family_of(game.model(id))
		if family not in families:
			families.append(family)
			wild_packs.fetch(family)
	for family in families:
		while wild_packs.fetching(family):
			await wild_packs.settled
		if not Packs.has(family):
			missing = family
			busy = false
			mode = "failed"
			return
	var params = game.plan_scavenge(
		{"region": Course.REGIONS[course.number], "seed": 2287 + course.number * 167, "partner_id": -1, "wild": ""}
	)
	params.requested_at = Time.get_ticks_usec()
	params.light_field = false
	params.crossing = true
	params.trails = [course.path] + course.forks
	await get_tree().process_frame
	field = load("res://scripts/screens/scavenge.gd").new()
	field.main = self
	field.params = params
	# Mac OpenGL also compiles the first visible variant synchronously.
	# Share the small loading viewport used by WebGL before the player moves.
	if OS.has_feature("macos") and DisplayServer.get_name() != "headless":
		field.prepare_web_draws = true
	field.field_built.connect(_outfit, CONNECT_ONE_SHOT)
	field.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(field)
	move_child(ui, -1)
	sim = field.sim
	level = sim.level
	field.overlay.hide()
	field.overlay.set_process_input(false)
	field.banked = true
	field.set_process_input(false)
	course.sculpt(self)
	while field.overlay.deploy.disabled:
		await get_tree().process_frame
	field.set_process(false)
	field._set_world_rendering(true)
	mode = "lost" if retry else ("shop" if profile.clears else "start")
	busy = false
	if OS.has_feature("web"):
		JavaScriptBridge.eval("window.chemicalityStagesReady=true")
	print("CROSSING READY ", profile.clears + 1, " ", mode)


func _outfit():
	course.decorate(self)
	squad.place(self)
	gear.fit_weapon(self, profile.gun)
	tracer = Tracer.new()
	field.world.add_child(tracer)
	if field.prepare_web_draws:
		tracer.prepare_sample()


func enter():
	if mode not in ["start", "shop", "lost"] or busy:
		return
	retry = false
	fresh_clear = false
	if gear.gun != profile.gun:
		gear.equip(self, profile.gun)
	var ranks = profile.levels
	sim.max_hp += 25 * ranks[0]
	sim.hp = sim.max_hp
	sim.bond.picks.append("Magnet")
	sim.cfg.player.dash = sim.cfg.player.dash.duplicate()
	sim.cfg.player.dash.cooldown *= 1.0 - .12 * ranks[5]
	sim.cfg.pistol.damage *= 1.0 + .18 * ranks[1]
	sim.cfg.pistol.heat_per_shot *= 1.0 - .15 * ranks[2]
	squad.deploy(self)
	field._begin()
	field.hud.hide()
	field.call_trail.hide()
	field.locked = false
	lock_requested = Time.get_ticks_msec()
	mode = "field"
	if testing:
		Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	if profile.clears == 0 and profile.found.is_empty():
		say("Reach the far gate   ·   Follow the green posts")


func say(text, tint := MINT):
	hint = text
	hint_left = 2.5
	hint_color = tint


func pace(dt):
	var forward = field._down(KEY_W) and sim.velocity.dot(sim.forward()) > 2.5 and sim.dash_time <= 0
	var aiming = field._down(MOUSE_BUTTON_RIGHT) or sim.firing or sim.time - sim.last_shot < .28
	stride = move_toward(stride, 1.0 if forward and not aiming else 0.0, dt * (1.05 if forward and not aiming else 5.0))
	sim.cfg.player.speed = lerpf(gear.walk_speed, 6.7, smoothstep(.13, 1, stride))


func advance(dt):
	if mode != "field":
		return
	hint_left = maxf(0, hint_left - dt)
	pace(dt)
	field.locked = false
	field._process(dt)
	tracer.step(field, gear)
	if sim.state == "playing":
		if sim.caches > caches:
			caches = sim.caches
			say("Supply cache   ·   +%d cells" % course.cache_value(), GOLD)
		var handled = sim.events.size()
		course.step(self, dt)
		if sim.state == "playing":
			squad.step(self, dt)
		for i in range(handled, sim.events.size()):
			field._react(sim.events[i])
	if sim.state != "playing":
		finish()


func finish():
	if mode not in ["field", "map"]:
		return
	var safe = sim.state == "extracted"
	field.sfx.end_field(safe)
	field.keys.clear()
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	fresh_clear = safe
	retry = not safe
	if safe:
		profile.finish(sim)
		ui.tab = 0
	else:
		failure = "Lost %d loose cells" % sim.cells if sim.cells else "Your equipment and friends are safe"
	print(
		"CROSSING RESULT ",
		course.number + 1,
		" ",
		sim.state,
		" ",
		snappedf(sim.time, .1),
		"s  HP ",
		roundi(sim.hp),
		"  kills ",
		sim.kills,
		"  cells ",
		sim.cells
	)
	prepare()


func pause_play() -> void:
	if mode == "field":
		ui.confirm = false
		if OS.has_feature("web") and not field.free_look:
			relock_after = Time.get_ticks_msec() + WEB_RELOCK_DELAY_MS
		field.free_look = false
		relock_queued = false
		mode = "map"
		field.keys.clear()
		field.attack_queued = false
		field.dash_queued = false
		Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
		field.sfx.pause_field(true)
		field._set_world_rendering(false)
	elif mode == "map":
		mode = "field"
		field.sfx.pause_field(false)
		field._set_world_rendering(true)
		if not testing:
			lock_denied = false
			if OS.has_feature("web"):
				# Escape can release pointer lock on key-up and doesn't grant a new
				# user gesture. Resume now and recapture on the next gameplay input.
				field.free_look = true
				Input.mouse_mode = Input.MOUSE_MODE_HIDDEN
			else:
				Input.mouse_mode = Input.MOUSE_MODE_CAPTURED


func _process(dt: float) -> void:
	if mode != "field" and hint_left > 0:
		hint_left -= dt
	if mode == "field" and not testing:
		if Input.mouse_mode == Input.MOUSE_MODE_CAPTURED:
			field.free_look = false
			relock_queued = false
			lock_requested = 0
		elif field.free_look:
			if relock_queued and Time.get_ticks_msec() >= relock_after:
				relock_queued = false
				Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
		else:
			# Browser lock requests complete asynchronously. Freeze until the request resolves.
			if OS.has_feature("web") and lock_requested > 0 and Time.get_ticks_msec() - lock_requested < 480:
				return
			lock_denied = lock_requested > 0
			pause_play()
		advance(minf(0.08, dt))
	ui.queue_redraw()


func _input(event: InputEvent) -> void:
	if ui:
		ui.controls(event)
	if mode != "field" or not field.free_look:
		return
	if event is InputEventKey and event.pressed and not event.echo and event.keycode != KEY_ESCAPE:
		relock_queued = true
	elif event is InputEventMouseButton and event.pressed and event.button_index in [MOUSE_BUTTON_LEFT, MOUSE_BUTTON_RIGHT]:
		relock_queued = true


func _notification(what: int) -> void:
	if what == NOTIFICATION_WM_WINDOW_FOCUS_OUT and mode == "field" and not testing:
		pause_play()


func facet(radius: float, col: Color, parent: Node3D) -> MeshInstance3D:
	var mesh = SphereMesh.new()
	mesh.radius = radius
	mesh.height = radius * 2
	mesh.radial_segments = 7
	mesh.rings = 3
	var mat = StandardMaterial3D.new()
	mat.albedo_color = col
	mat.emission_enabled = true
	mat.emission = col
	mat.emission_energy_multiplier = 1.5
	mesh.material = mat
	var node = MeshInstance3D.new()
	node.mesh = mesh
	parent.add_child(node)
	return node
