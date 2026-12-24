extends Control
## One field is resident at a time. Keep only plain trip data when crossing a pass.
const A = preload("res://scripts/wilds/atlas.gd")
const Park = preload("res://scripts/wilds/sanctuary.gd")
const Reserve = preload("res://scripts/wilds/reserve.gd")
const Gear = preload("res://scripts/wilds/gear.gd")
var gear
var reserve
var victory = false
var benefits = []
var plan_target = ""
const Logbook = preload("res://scripts/wilds/journal.gd")
const Land = preload("res://scripts/wilds/land.gd")
const Ecology = preload("res://scripts/wilds/ecology.gd")
const View = preload("res://scripts/wilds/view.gd")
const Packs = preload("res://scripts/scavenge/wild_packs.gd")
const WEB_RELOCK_DELAY_MS := 1500
const PREVIEW_JOURNAL := "user://wilds-reserve-preview.json"
var reserve_preview := false
const LEADS = A.LEADS
const TRAILS = A.TRAILS
const CROSSING = A.CROSSING
const PEARL := "Moon pearl"
const STONE := "Sunstone"
const HORN := "Titan horn"
const SKY := Color("#98e9ff")
const MINT := Color("#81f4cf")
const GOLD := Color("#ffcc75")
const RED := Color("#ff8775")
const FOCUS := 0.85
var game
var field
var sim
var wild_packs
var last_field_load = {}
var field_decode_usec := 0
var ui
var mode := "loading"
var hint := ""
var hint_left := 0.0
var hint_color := MINT
var phase := 0
var selected := 0
var journal: Dictionary
var testing := false
var route: Array
var wildlife := []
var camp_pets := []
var loot := []
var bag := []

var titan := {}
var flocks := []
var focused := {}
var led := false
var took := false
var pursuit := false
var fallen := false
var in_danger := 0.0
var map_image: Texture2D

var sleep_hint := false
var titan_alerted := false
var guide_pips := []
var next_pip := 0.0
var level
var survey := 0.0

var country
var zone := 0
var target := 0
var arrival := -1
var trip: Dictionary
var recalled: Dictionary
var visits: Dictionary
var changes: Array
var gate := -1
var gate_time := 0.0
var local_ids: Array
var migrant := ""
var calf := ""
var restored := false
var write_ok := true
var source_save: Dictionary
var source_config: Dictionary
var source_persist: bool
var map_from := ""
var map_tab := 0
var lock_requested := 0
var lock_denied := false
var relock_after := 0
var relock_queued := false
var missing := ""


func _ready() -> void:
	game = get_node("/root/Game")
	source_save = game.save
	source_persist = game.persist
	source_config = game.scavenge
	# Wildlife companions and equipment are temporary. Never replace the campaign on disk.
	game.persist = false
	game.scavenge = source_config.duplicate(true)
	testing = DisplayServer.get_name() == "headless" or "--playtest-wilds" in OS.get_cmdline_user_args()
	reserve_preview = not OS.has_feature("web") and "--reserve-preview" in OS.get_cmdline_user_args()
	if reserve_preview:
		journal = Logbook.read(PREVIEW_JOURNAL, "")
		if journal.visits == 0:
			for id in Park.SPECIES:
				journal.notes[id] = 1
			for z in 4:
				journal.shelf[A.STAPLES[z]] = 1
				journal.shelf[A.GIFTS[z]] = 1
				journal.habitats[z] = 1
			journal.bases = [0, 1, 2, 3]
			journal.seen = [0, 1, 2, 3]
	else:
		journal = Logbook.blank() if testing else Logbook.read()
	selected = journal.lead
	phase = journal.visits
	wild_packs = Packs.new()
	add_child(wild_packs)
	ui = View.new()
	ui.w = self
	add_child(ui)
	ui.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var cfg = game.scavenge
	cfg.map_size = 61
	cfg.guardian = ""
	cfg.shardwing_roosts = 0
	cfg.region_rules = {}
	cfg.rooms = 5
	cfg.sight = 10.5
	cfg.guardian_wake = 5.0
	cfg.reinforce_every = 99999
	cfg.extraction = {"hold_radius": 2.65, "waves": []}
	cfg.extract_seconds = 1.25
	cfg.extract_radius = 2.65
	cfg.tier_hp_step = 0
	cfg.tier_damage_step = 0
	if reserve_preview:
		camp(0, "Mg", 0)
	else:
		camp(journal.last)


func _exit_tree() -> void:
	if OS.has_feature("web"):
		JavaScriptBridge.eval("window.chemicalityWildsReady = false")
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	if game != null and is_instance_valid(game):
		game.save = source_save
		game.persist = source_persist
		game.scavenge = source_config


func story() -> void:
	if not mode in ["camp", "home", "lost", "failed"]:
		return
	get_tree().set_meta("chemicality_story", true)
	get_tree().reload_current_scene()


func home() -> Vector2:
	return Reserve.HOME if reserve else A.HOME


# A small first outing has a real payoff. Its next step follows the
# creature and the loose pearl, including after a detour through a pass.
func pearl_step():
	if reserve or zone != A.VALE or journal.habitats[A.VALE] > 0 or plan_target not in ["", "Mg"]:
		return {}
	if PEARL in bag:
		return {"at": A.HOME, "text": "Stand in the blue beam to bring the pearl home"}
	for item in loot:
		if item.title == PEARL:
			return {"at": item.at, "text": "Walk up to the moon pearl"}
	for a in wildlife:
		if a.id == "Mg":
			return {"at": a.at, "text": "Follow the moth’s lights" if a.noted else "Hold right-click on the moth to study it"}
	return {}


func nearest_return() -> Vector2:
	if reserve and sim.pos.distance_to(reserve.pickup_at) < sim.pos.distance_to(home()):
		return reserve.pickup_at
	return home()


func destination(side: int) -> String:
	return Park.SECTORS[reserve.neighbor(side)] if reserve else A.NAMES[A.neighbor(zone, side)]


func camp(next: int, species := "", sector := 0, day := -1, retry_slot := -1) -> void:
	if species != "" and (not Park.unlocked(journal, species) or sector not in range(3)):
		return
	if day < 0:
		plan_target = ""
	phase = maxi(journal.visits, day)
	victory = false
	reserve = Reserve.new(species, sector) if species != "" else null
	if reserve:
		reserve.retry_slot = retry_slot
	benefits = []
	for z in 4:
		benefits.append(Park.service(journal, z))
	game.scavenge.map_size = Reserve.SIZE if reserve else 61
	if reserve:
		next = reserve.zone
	target = next
	arrival = -1
	visits = {}
	trip = {
		"weapon": journal.weapon,
		"found": [],
		"day": phase,
		"species": species,
		"areas": [sector] if reserve else [],
		"work": {},
		"notes": {},
		"families": {},
		"places": [next],
		"bag": [],
		"time": 0.0,
		"kills": 0,
		"carry": {}
	}
	bag = trip.bag
	var names := []
	for id in LEADS:
		names.append(game.model_name(id))
	game.new_game(names, LEADS)
	open_zone()


func local_state() -> Dictionary:
	var key = reserve.sector if reserve else zone
	if not visits.has(key):
		visits[key] = {"dead": [], "health": {}, "taken": [], "picked": [], "guide": {}, "ecology": {}, "active": 0.0}
	return visits[key]


func grab_state() -> void:
	recalled.active += sim.time
	trip.time += sim.time
	trip.kills += sim.kills
	for key in [
		"hp",
		"pistol_heat",
		"overheated",
		"dash_ready",
		"call_cooldown",
		"call_left",
		"active_skill",
		"running_time",
		"attack_cooldown",
		"companion_cooldown",
		"calls_used"
	]:
		trip.carry[key] = sim.get(key)
	for group in flocks:
		for e in group:
			if e.hp <= 0:
				if e.id not in recalled.dead:
					recalled.dead.append(e.id)
			else:
				recalled.health[e.id] = e.hp
	if not reserve and not titan.is_empty():
		if titan.hp <= 0:
			recalled["horn_at"] = titan.pos
		else:
			recalled.health[titan.id] = titan.hp
			recalled["awake"] = titan.awake
	for p in sim.pickups:
		if p.kind == "medkit":
			recalled.picked.erase(p.pos)
	if reserve:
		reserve.remember(self)
		return
	if zone == A.VALE:
		recalled.guide = {
			"at": wildlife[0].at, "line": wildlife[0].line, "led": led, "took": took, "pursuit": pursuit, "charge": charge_index
		}
	country.remember(self)


func cross(side: int) -> void:
	if mode != "field" or side not in [0, 1]:
		return
	grab_state()
	if reserve:
		reserve = Reserve.new(reserve.id, reserve.neighbor(side))
		if not reserve.sector in trip.areas:
			trip.areas.append(reserve.sector)
	else:
		target = A.neighbor(zone, side)
	if not target in trip.places:
		trip.places.append(target)
	arrival = 1 - side
	open_zone()


func wait_packs(ids: Array) -> bool:
	var families = []
	for id in ids:
		var family = Packs.family_of(game.model(id))
		if family not in families:
			families.append(family)
			wild_packs.fetch(family)
	for family in families:
		while wild_packs.fetching(family):
			await wild_packs.settled
		if not Packs.has(family):
			missing = family
			return false
	return true


func guests() -> Array:
	var ids = journal.homes.keys().filter(func(id): return game.models.has(id))
	if ids.size() <= 5:
		return ids
	var small = []
	if not journal.history.is_empty():
		var latest = journal.history.back().get("species", "")
		if latest in ids:
			small.append(latest)
	for i in ids.size():
		var id = ids[(i + phase) % ids.size()]
		if id not in small:
			small.append(id)
		if small.size() == 5:
			break
	return small


func open_zone() -> void:
	mode = "loading"
	relock_queued = false
	if OS.has_feature("web"):
		JavaScriptBridge.eval("window.chemicalityWildsReady = false")
	lock_denied = false
	missing = ""
	if arrival < 0:
		Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	if is_instance_valid(field):
		if field.started and field.sim.state == "playing":
			field.sfx.end_field(false)
		field.queue_free()
		await get_tree().process_frame
	zone = target
	restored = journal.habitats[zone] > 0
	local_ids = A.resident_ids(zone, phase)
	migrant = A.migrant(zone, phase)
	var parent = A.migrant(A.neighbor(zone, 0), phase)
	calf = parent if trip.notes.has(parent) else ""
	if reserve:
		local_ids = [reserve.id]
		migrant = ""
		calf = ""
	recalled = local_state()
	gate = -1
	gate_time = 0
	titan = {}
	country = Ecology.new()
	var needed = local_ids + ([] if reserve else guests()) + [LEADS[selected]]
	if migrant != "":
		needed.append(migrant)
	if calf != "":
		needed.append(calf)
	if not await wait_packs(needed):
		mode = "failed"
		Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
		return
	wildlife.clear()
	camp_pets.clear()
	loot.clear()
	flocks.clear()
	guide_pips.clear()
	herd_warned = false
	scattered.clear()
	rush_time = 0
	charge_index = 0
	focused = {}
	hint = ""
	hint_left = 0
	led = false
	took = false
	pursuit = false
	fallen = false
	sleep_hint = false
	titan_alerted = false
	survey = 0
	next_pip = 0
	in_danger = 0
	route = TRAILS[phase % TRAILS.size()]
	var params = game.plan_scavenge(
		{
			"region": Park.REGIONS[zone] if reserve else A.IDS[zone],
			"seed": reserve.seed_value if reserve else 1654 + phase * 24 + zone * 120,
			"wild": "",
			"partner_id": game.save.machines[selected].id
		}
	)
	params.requested_at = Time.get_ticks_usec()
	params.light_field = false
	params.wilds = true
	await get_tree().process_frame
	field = load("res://scripts/screens/scavenge.gd").new()
	field.main = self
	field.params = params
	field.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(field)
	move_child(ui, -1)
	sim = field.sim
	level = sim.level
	field.overlay.hide()
	field.overlay.set_process_input(false)
	field.banked = true
	field.set_process_input(false)
	# The built-in terrain builder yields one frame before surveying the level.
	# Shape both the collision grid and the visible world from the same paths.
	Land.build(self)
	if arrival >= 0:
		sim.pos = (reserve.inlets if reserve else A.INLETS[zone])[arrival]
		sim.yaw = (reserve.ports if reserve else A.PORTS[zone])[arrival].angle_to_point(sim.pos)

	while field.overlay.deploy.disabled:
		if field.overlay.unavailable != "":
			missing = field.overlay.unavailable
			mode = "failed"
			Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
			return
		await get_tree().process_frame
	field.set_process(false)
	if reserve and benefits[1]:
		sim.max_hp += 20
		sim.hp = sim.max_hp
	if arrival >= 0:
		# Choosing the lead resets its cooldown. Restore after the last model has finished loading.
		for key in trip.carry:
			sim.set(key, trip.carry[key])
		field._sync_world(0.0)
	if reserve:
		reserve.populate(self)
	else:
		country.populate(self)
	gear = Gear.new()
	gear.prepare(self)
	anim_wild(0.01)
	field._set_world_rendering(true)
	mode = "camp"
	if arrival >= 0:
		enter()
		if reserve:
			say(reserve.title() + "   ·   " + Park.SECTORS[reserve.sector], MINT)
		elif calf != "" and not trip.families.has(calf):
			say("Small tracks lead to the " + A.REFUGE_NAMES[zone].to_lower(), GOLD)
		else:
			say(A.NAMES[zone] + "   ·   " + A.WEATHER[zone][int(A.weather(zone, phase))], A.COLORS[zone])
	else:
		if OS.has_feature("web"):
			JavaScriptBridge.eval("window.chemicalityWildsReady = true")
		print("WILDS READY ", reserve.title() if reserve else A.NAMES[zone])


func pack(kinds: Array, points: Array) -> void:
	var group := []
	for i in kinds.size():
		var enemy = sim._spawn(kinds[i], points[i], false)
		enemy.hp *= 1.85
		enemy.max_hp = enemy.hp
		enemy.damage *= 1.48
		enemy.speed *= 1.19
		# Reserve creatures can challenge a pilot at rifle range. Per-spawn
		# copies keep other Wilds zones and shared enemy definitions intact.
		if reserve:
			var stage = reserve.sector
			if enemy.kind == "crawler":
				enemy.spit = enemy.spit.merged(
					{"range": [3.0, 17.0 + stage], "speed": 10.0 + stage, "every": 1.8 - stage * .14, "damage": 10 + stage * 2},
					true
				)
				enemy.spit_timer = minf(enemy.spit_timer, .85 + i * .08)
			if enemy.kind == "skitter":
				enemy.speed *= 1.1 + .07 * stage
				enemy.damage += 1.5 * stage
			if enemy.kind == "shardwing":
				enemy.flight.spec = enemy.flight.spec.merged({"range": 7.2 + stage, "dive_speed": 9.0 + stage}, true)
		group.append(enemy)
	flocks.append(group)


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


func shard(at: Vector2, col: Color, h: float) -> void:
	var parent = Node3D.new()
	field.world.add_child(parent)
	parent.position = level.on_floor(at)
	for i in 3:
		var mesh = CylinderMesh.new()
		mesh.radial_segments = 5
		mesh.top_radius = 0
		mesh.bottom_radius = h * (0.17 if i == 0 else 0.11)
		mesh.height = h * (1.0 if i == 0 else 0.62)
		var n = MeshInstance3D.new()
		n.mesh = mesh
		var mat = StandardMaterial3D.new()
		mat.albedo_color = col.darkened(0.26)
		mat.emission_enabled = true
		mat.emission = col
		mat.emission_energy_multiplier = 0.52
		mesh.material = mat
		parent.add_child(n)
		var side = [0, -1, 1][i]
		n.position = Vector3(h * 0.20 * side, mesh.height * 0.40, h * 0.09 * side)
		n.rotation = Vector3(0.15, -0.41, -0.48 * side)


func tall_crystals(at: Vector2, col: Color) -> void:
	shard(at, col, 3.5)
	shard(at + Vector2(-0.75, 0.38), col, 1.3)
	shard(at + Vector2(0.95, 0.64), col, 1.9)


func place_find(title: String, point: Vector2, col: Color) -> void:
	if title in recalled.taken or loot.any(func(f): return f.title == title):
		return
	var node = Node3D.new()
	field.world.add_child(node)
	node.position = level.on_floor(point, 0.85)
	var center = facet(0.32, col, node)
	if title != PEARL:
		center.scale = Vector3(0.84, 1.36, 0.84)
	for i in 9:
		var satellite = facet(0.045, col, node)
		satellite.position = Vector3(cos(i * TAU / 9) * 0.56, 0.29 * sin(i * TAU / 9), sin(i * TAU / 9) * 0.56)
	var ring = load("res://scripts/scavenge/terrain.gd").ground_light(point, 1.1, Color(col, 0.70), true, level)
	field.world.add_child(ring)
	loot.append({"title": title, "at": point, "object": node, "ring": ring, "color": col})


func add_wildlife(id: String, p: Vector2, factor: float) -> void:
	var wild = load("res://scripts/scavenge/wild_view.gd").new(game.model(id), p, level)
	field.world.add_child(wild)
	wild.rig.scale *= factor
	wild.skin.set_shader_parameter("shoulder_view", true)
	wildlife.append({"id": id, "actor": wild, "home": p, "at": p, "line": 1, "fear": 0.0, "hello": 10.0, "noted": false})


func choose(shift: int) -> void:
	if mode != "camp" or field.overlay.deploy.disabled:
		return
	var next = posmod(selected + shift, LEADS.size())
	mode = "switching"
	var available = await wait_packs([LEADS[next]])
	mode = "camp"
	if not available:
		say("Could not load " + game.model_name(LEADS[next]), RED)
		return
	selected = next
	field.overlay.selected_id = game.save.machines[selected].id
	field._prepare_companion(field.overlay)
	field._sync_world(0.0)


func change_start(shift: int) -> void:
	if mode == "camp" and reserve:
		camp(zone, reserve.id, posmod(reserve.sector + shift, 3))
		return
	if mode != "camp" or journal.bases.size() < 2:
		return
	camp(journal.bases[posmod(journal.bases.find(zone) + shift, journal.bases.size())])


func enter() -> void:
	if mode != "camp" or field.overlay.deploy.disabled:
		return
	field._begin()
	if not field.started:
		return
	if reserve and arrival < 0:
		var slot = reserve.retry_slot
		if slot >= 0:
			var activity = Park.ACTS[reserve.encounters[slot].kind]
			reserve.trail.choose(self, reserve.points[slot], activity)
			say("Follow the moths   ·   " + activity, MINT)
			reserve.retry_slot = -1
		else:
			say(reserve.objective(self) + "   ·   Esc for map", MINT)
	lock_requested = Time.get_ticks_msec()
	mode = "field"
	field.hud.hide()
	field.call_trail.hide()
	# Leave the game’s shot renderer intact and remove its navigation layer.
	field.effects_layer.draw.disconnect(field._draw_effects)
	field.effects_layer.reparent(field)
	field.effects_layer.draw.connect(shot)
	field.locked = false
	if testing:
		Input.mouse_mode = Input.MOUSE_MODE_VISIBLE


func shot() -> void:
	if sim.time - sim.last_shot < 0.11:
		field._draw_pistol_shot(gear.TINT[gear.gun])


func pause_play() -> void:
	if mode == "field":
		if OS.has_feature("web") and not field.free_look:
			relock_after = Time.get_ticks_msec() + WEB_RELOCK_DELAY_MS
		field.free_look = false
		relock_queued = false
		mode = "map"
		map_from = "field"
		map_tab = 0
		ui.page = zone
		ui.board.prepare(self)
		ui.retreat = false
		field.keys.clear()
		field.attack_queued = false
		field.dash_queued = false
		Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
		field.sfx.pause_field(true)
		field._set_world_rendering(false)
	elif mode == "map" and map_from == "field":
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


func finish() -> void:
	var safe = sim.state == "extracted"
	mode = "home" if safe else "lost"
	field.sfx.end_field(safe)
	field.keys.clear()
	field._set_world_rendering(false)
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	trip.time += sim.time
	trip.kills += sim.kills
	var finished = journal.won
	changes = Logbook.bank(journal, trip, safe, selected, trip.time)
	victory = journal.won and not finished
	for i in changes.size():
		for id in A.MIGRANTS:
			if changes[i] == id + " family":
				changes[i] = game.model_name(id) + " family"
	ui.suggest_return()
	write_ok = testing or Logbook.write(journal, PREVIEW_JOURNAL if reserve_preview else Logbook.PATH)
	print("WILDS RESULT ", JSON.stringify(journal.history.back()))


func say(s: String, color := MINT) -> void:
	hint = s
	hint_left = 2.9
	hint_color = color


func _process(dt: float) -> void:
	if mode == "camp" and hint_left > 0:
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


func advance(dt: float) -> void:
	if mode != "field":
		return
	field.locked = false
	field._process(dt)
	# The normal mission recap and campaign economy are never entered.
	if sim.state != "playing":
		finish()
		return
	if field.hud.visible:
		field.hud.hide()
	hint_left = maxf(0, hint_left - dt)
	in_danger = maxf(0, in_danger - dt)
	anim_wild(dt)
	for item in loot.duplicate():
		item.object.rotation.y = sim.time * 1.9
		item.object.position.y = level.floor_height(item.at) + 0.92 + sin(sim.time * 2.8) * 0.1
		if sim.pos.distance_to(item.at) < 1.55:
			bag.append(item.title)
			recalled.taken.append(item.title)
			item.object.queue_free()
			item.ring.queue_free()
			loot.erase(item)
			if item.title == STONE:
				took = true
				if titan.hp > 0:
					titan.awake = true
					titan.charge_ready = 0.4
					wake_hunters()
			say(
				"Sunstone taken   ·   Run!" if item.title == STONE and titan.hp > 0 else item.title + "   ·   Stowed",
				item.color
			)
	watch_pack()
	gear.step(self, dt)
	if reserve:
		if benefits[2] and (sim.overheated or sim.time - sim.last_shot > sim.cfg.pistol.cool_delay):
			sim.pistol_heat = maxf(0, sim.pistol_heat - dt * 0.24)
		if benefits[3]:
			sim.dash_ready = maxf(0, sim.dash_ready - dt * 0.36)
		# The field has already drained this frame's combat events. A trap
		# or a Titan collision can add a kill (including its physical drop)
		# before the next tick clears the queue.
		var handled = sim.events.size()
		reserve.step(self, dt)
		for i in range(handled, sim.events.size()):
			field._react(sim.events[i])
	else:
		country.step(self, dt)
	if sim.state != "playing":
		finish()
		return
	gate = -1
	for side in 2:
		var d = sim.pos.distance_to((reserve.ports if reserve else A.PORTS[zone])[side])
		if d < 9:
			gate = side
		if d < 2.35:
			gate_time += dt
			if gate_time >= 0.18:
				cross(side)
			return
	gate_time = 0


func wake_hunters() -> void:
	if pursuit:
		return
	pursuit = true
	for e in flocks[2] + flocks[3]:
		if e.hp > 0:
			e.awake = true


func watch_pack() -> void:
	for group in flocks:
		if group.any(func(e): return e.awake or e.hp < e.max_hp):
			for e in group:
				if e.hp > 0:
					e.awake = true
	for e in sim.enemies:
		if e.awake and e.pos.distance_to(sim.pos) < 22:
			in_danger = 2.0
	if reserve or zone != A.VALE:
		return
	if titan.hp > 0:
		var distance = sim.pos.distance_to(titan.pos)
		if titan.hp < titan.max_hp or (sim.time - sim.last_shot < 0.2 and distance < 23):
			titan.awake = true
		if not sleep_hint and distance < 20 and level.line_of_sight(sim.pos, titan.pos):
			sleep_hint = true
			if not titan.awake:
				say("Sleeping Titan   ·   Keep your distance", GOLD)
		if not pursuit and titan.hp < 0.52 * titan.max_hp:
			wake_hunters()
		if titan.awake and not titan_alerted:
			titan_alerted = true
			if not took:
				say("The Titan is awake", RED)
	elif not fallen:
		fallen = true
		place_find(HORN, titan.pos, RED)
		say("The Titan dropped its horn", GOLD)


func anim_wild(dt: float) -> void:
	for pet in camp_pets:
		pet.actor.pose(pet.at, sim.pos, sim.time, dt, 0.0, 0.0, false)
	var candidate = {}
	var best = 1.0
	var aiming = field._down(MOUSE_BUTTON_RIGHT)
	for a in wildlife:
		a.hello += dt
		a.fear = maxf(0.0, a.fear - dt)
		var gap = sim.pos.distance_to(a.at)
		if (gap < 18 and sim.time - sim.last_shot < 0.15) or (gap < 4 and sim.dash_time > 0.0):
			if a.fear == 0 and not a.noted:
				say("Startled   ·   Give it a moment", GOLD)
			a.fear = 3.2
		if zone == A.VALE and a == wildlife[1] and grazer_run(a, dt):
			continue
		if a.id == calf:
			country.young(self, a, dt)
		elif a.id == migrant:
			country.migrate(self, a, dt)
		elif zone == A.VALE and a.id == "Mg":
			fly(a, gap, dt)
		else:
			var target = a.home + Vector2(cos(sim.time * 0.49), sin(sim.time * 0.8)) * 2.65
			if a.fear > 0 or gap < 2.3:
				target = a.home + sim.pos.direction_to(a.home) * 4.8
			elif gap < 9 and aiming:
				target = a.at
			var p = a.at.move_toward(target, dt * (5 if a.fear > 0 else 1.4))
			if level.is_open(level.cell_at(p)):
				a.at = p
		a.actor.pose(a.at, sim.pos, sim.time, dt, minf(a.fear, 1), a.actor.greeting_phase(a.hello), false)
		if gap > 26 or not level.line_of_sight(sim.pos, a.at):
			continue
		var spot = level.on_floor(a.at, 0.68 if a.id == calf else (0.85 if a.id == "Mg" else 1.1))
		if field.camera.is_position_behind(spot):
			continue
		var center = field._project(spot)
		var offset = field.reticle - center
		# The calf is low to the ground. Accept its back and head as well as its centre.
		if a.id == calf:
			offset.y += clampf(-offset.y, 0.0, 160.0 / maxf(gap, 1.0))
		var ok = offset.length() / clampf(410.0 / maxf(gap, 1), 24, 105)
		if ok < best:
			candidate = a
			best = ok
	if candidate != focused:
		survey = 0
	focused = candidate
	if aimed_at_wildlife():
		survey += dt
		if survey >= focus_time() and not focused.noted:
			focused.noted = true
			focused.hello = 0
			if focused.id != calf:
				trip.notes[focused.id] = zone
			country.observed(self, focused)
	else:
		survey = 0


func focus_time() -> float:
	return 1.65 if focused.get("id", "") == calf and calf != "" else FOCUS


func aimed_at_wildlife() -> bool:
	if calf != "" and focused.get("id", "") == calf:
		if sim.pos.distance_to(focused.at) > 12 or sim.velocity.length() > 0.4:
			return false
	return not focused.is_empty() and field._down(MOUSE_BUTTON_RIGHT) and not sim.firing and focused.fear <= 0


# The valley's grazer crosses the low pass in response to the nest alarm.
# The player can run alongside it or draw a pursuer through its path.
var charge_index := 0
var herd_warned := false
var scattered := {}
var rush_time := 0.0


func grazer_run(a: Dictionary, dt: float) -> bool:
	if not took or not a.noted:
		return false
	rush_time += dt
	if not herd_warned and rush_time > 1.35 and not fallen:
		say(game.model_name(a.id) + " is clearing the east pass", MINT)
		herd_warned = true
	if charge_index >= CROSSING.size():
		a.actor.pose(a.at, sim.pos, sim.time, dt, 0, 0, false)
		return true
	var destination = CROSSING[charge_index]
	var speed = 11.4 if charge_index < 4 else 6.0
	a.at = a.at.move_toward(destination, dt * speed)
	if a.at == destination:
		charge_index += 1
	a.actor.pose(a.at, sim.pos, sim.time, dt, 0, 0, false)
	if DisplayServer.get_name() != "headless":
		if int(sim.time * 10) != int((sim.time - dt) * 10):
			field._burst(level.on_floor(a.at, 0.16), MINT, 4, 0.07, 1.4)
	for e in sim.enemies:
		if not e.awake or scattered.has(e.id) or a.at.distance_to(e.pos) > 6.75:
			continue
		if not level.line_of_sight(e.pos, a.at):
			continue
		scattered[e.id] = true
		if e.charge_state != "":
			sim._end_charge(e)
		e.stagger = 5.4
		e.windup = 0.0
		e.spit_lane = null
		e.slamming = false
		e.rush_time = 0.0
		e.charge_ready = 2.3
		field._burst(level.on_floor(e.pos, 0.85), MINT, 16, 0.12, 3.7)
	return true


func fly(a: Dictionary, gap: float, dt: float) -> void:
	if a.noted and a.line < route.size():
		# Guide from a few metres ahead. A dash can carry the player past the moth.
		# If the player stops to look around, wait at a visible distance.
		var along = (sim.pos - a.at).dot(a.at.direction_to(route[a.line]))
		var speed = (
			clampf((sim.velocity.length() + 3.2) + along * 0.52, 0.0, 10.0) if gap < 8.0 or along > 0 or a.hello < 0.34 else 0.0
		)
		if a.fear > 0:
			speed = 6.4
		var destination = route[a.line]
		a.at = a.at.move_toward(destination, dt * speed)
		if a.at == destination:
			a.line += 1
		if speed > 0.5 and not guide_pips.is_empty() and sim.time >= next_pip:
			var light = guide_pips.pop_front()
			guide_pips.append(light)
			light.position = level.on_floor(a.at, 0.69 + 0.16 * sin(sim.time * 6.0))
			light.show()
			next_pip = sim.time + 0.225
	if a.line == route.size() and gap < 8.0 and not led:
		led = true
		place_find(PEARL, a.at + Vector2(-1.6, 0.2), SKY)
		a.hello = 0
		say("Walk up to the moon pearl", SKY)
	var i := 0
	for light in guide_pips:
		light.scale = Vector3.ONE * (0.35 + float(i) / 5.0)
		i += 1


func _input(event: InputEvent) -> void:
	if mode == "field" and reserve and reserve.priority >= 0 and event is InputEventMouseButton:
		if event.button_index == MOUSE_BUTTON_LEFT and not event.pressed:
			reserve.encounters[reserve.priority].last_switch = -1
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
