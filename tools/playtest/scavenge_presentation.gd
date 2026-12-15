extends SceneTree

var failures := 0


func _initialize() -> void:
	call_deferred("check_presentation")


func check_presentation() -> void:
	check_armory_pacing()
	check_resolution()
	check_field_gear()
	check_weapon_cycles()
	await check_preparation_draw()
	check_radio()
	await check_briefing()
	await check_field_directions()
	print("PRESENTATION CHECKS failures=", failures)
	quit(int(failures > 0))


func check_armory_pacing() -> void:
	var field = load("res://scripts/screens/scavenge.gd").new()
	field.preparation = load("res://scripts/scavenge/field_preparation.gd").new()
	field.add_child(field.preparation)
	field.prepare_web_draws = true
	field.params = {"light_field": false}
	field._process(1.0)
	for frame in 60:
		field._process(1.0 / 60)
	check(not field.params.light_field, "a single delay leaves the initial graphics quality intact")
	for frame in 16:
		field._process(0.05)
	check(field.params.light_field, "sustained armory slowdown selects lighter 3D rendering")
	field.free()


func check_resolution() -> void:
	var field = load("res://scripts/screens/scavenge.gd").new()
	var container := SubViewportContainer.new()
	field.add_child(container)
	field.world_view = SubViewport.new()
	container.add_child(field.world_view)
	field.resolution_limit = 2.0
	field.world_view.size = Vector2i(1280, 720)
	field.world_view.msaa_3d = Viewport.MSAA_2X
	field._track_frame_pacing(0.15)
	sample_frames(field, 240, 1.0 / 120.0)
	check(field.world_view.size == Vector2i(1280, 720), "one hitch does not reduce resolution")
	sample_frames(field, 90, 1.0 / 30.0)
	check(field.world_view.size.x < 1280, "sustained slowdown reduces resolution promptly")
	sample_frames(field, 1440, 1.0 / 120.0)
	check(field.world_view.size == Vector2i(1280, 720), "sustained fast frames restore sharpness")
	sample_frames(field, 20, 0.05)
	check(field.world_view.size.x <= 960, "severe slowdown cuts the 3D workload in the first second")
	sample_frames(field, 120, 0.1)
	check(field.world_view.size == Vector2i(640, 360), "sustained overload reaches but does not cross the minimum")
	check(field.world_view.msaa_3d == Viewport.MSAA_DISABLED, "overload at minimum resolution drops multisampling")
	sample_frames(field, 6000, 1.0 / 120.0)
	check(field.world_view.size == Vector2i(1280, 720) and field.world_view.msaa_3d == Viewport.MSAA_2X,
		"recovery restores multisampling and stops at the display limit")
	field.free()


func sample_frames(field: Control, count: int, delta: float) -> void:
	for frame in count:
		field._track_frame_pacing(delta)


func check_field_gear() -> void:
	var game = root.get_node("Game")
	var art = load("res://scripts/scavenge/weapon_art.gd")
	for weapon: Dictionary in game.scavenge.weapons:
		var field = load("res://scripts/screens/scavenge.gd").new()
		var model: Dictionary = art.MODELS[weapon.id]
		field.weapon_model = model
		var view = art.new(model, field._weapon_size(), Color(weapon.color), Vector2.ZERO)
		field.held_art = view
		field.add_child(view)
		var rest: Transform2D = field._weapon_pose()
		for i in 8:
			view.advance(1.0/60.0, Vector2(0.035 * i, 0.0), true, 0.5, 1.0, 0.5)
		var running: Transform2D = field._weapon_pose()
		check(rest.origin.distance_to(running.origin) > 4.0, weapon.id + " carries weight into a turn and dash")
		if weapon.has("capacity"):
			var swap: Transform2D = view.reload_pose(rest, 0.6)
			check(swap.origin.distance_to(rest.origin) > 10.0 and view.reload_pose(rest, 1.0).is_equal_approx(rest),
				weapon.id + " presents the socket and returns to the original sight line")
		else:
			field.vent = 1.0
			field.recoil = field.RECOIL_TIME
			var open: Transform2D = field._weapon_pose()
			view.present(open, 0.0, 1.0, 0.6, 0.0, 0.5)
			var aim: Vector2 = open.basis_xform((model.muzzle - model.rear) * view.size).normalized()
			check(aim.dot(open.origin.direction_to(field.CROSSHAIR)) > 0.9999 and (view.position + view.pivot_offset).is_equal_approx(open.origin),
				weapon.id + " keeps the effects registered during recovery")
		field.vent = 0.0
		field.recoil = 0.0
		for tick in 120:
			view.advance(1.0/60.0, Vector2(0.245, 0.0), false, 0.0, 0.0, 0.0)
		check(rest.is_equal_approx(field._weapon_pose()), weapon.id + " settles without drift")
		field.free()


func check_weapon_cycles() -> void:
	var cfg: Dictionary = root.get_node("Game").scavenge.duplicate()
	const STEP := 1.0 / 60.0
	for weapon: Dictionary in cfg.weapons:
		cfg.weapons = [weapon]
		var sim = load("res://scripts/scavenge/sim.gd").new(cfg, 43)
		sim.enemies.clear()
		var name := String(weapon.id)
		var capacity := int(weapon.get("capacity", 0))
		if name == "ferrite" or name == "cinder":
			check(capacity == (8 if name == "ferrite" else 6) and sim.ammo_left == capacity, name + " issues a full pack")
			sim.shoot()
			for frame in 90:
				sim.step(STEP, Vector2.ZERO)
			sim._upgrade_rounds()
			check(sim.ammo_left == capacity - 1 and sim.can_fire(), name + " preserves a partial pack through idle time and a relay")
			var shots := 1
			for frame in 420:
				sim.step(STEP, Vector2.ZERO, 0, 0, true)
				for ev in sim.events:
					shots += int(ev.type == "shot")
				if sim.reload_left > 0.0:
					break
			check(shots == capacity and sim.ammo_left == 0 and not sim.overheated and not sim.shoot()
				and sim.events.any(func(ev): return ev.type == "reload"), name + " starts a reload exactly on empty")
			for frame in floori(weapon.reload_time / STEP) - 1:
				sim.step(STEP, Vector2.ZERO, 0, 0, true)
			sim._upgrade_rounds()
			check(sim.ammo_left == 0 and sim.reload_progress() > 0.95 and not sim.can_fire(),
				name + " stays empty through a held trigger and an upgrade until the pack seats")
			sim.step(2.0 * STEP, Vector2.ZERO)
			check(sim.can_fire() and sim.ammo_left == capacity and sim.events.any(func(ev): return ev.type == "reloaded"),
				name + " automatically restores the full count")
			sim.rule = cfg.region_rules.transition
			check(is_equal_approx(sim.reload_duration(), weapon.reload_time * sim.rule.reload_mult),
				name + " reloads more slowly in a magnetic region")
		else:
			for frame in 360:
				sim.step(STEP, Vector2.ZERO, 0, 0, true)
				if sim.overheated:
					break
			check(sim.overheated and sim.reload_left == 0.0 and not sim.can_fire(), name + " uses a heat cycle")
			for frame in 120:
				sim.step(STEP, Vector2.ZERO)
			check(sim.heat == 0.0 and sim.can_fire(), name + " recovers without a reload")


func check_preparation_draw() -> void:
	var preparation = load("res://scripts/scavenge/field_preparation.gd").new()
	root.add_child(preparation)
	var viewport := SubViewport.new()
	viewport.size = Vector2i(32, 32)
	viewport.render_target_update_mode = SubViewport.UPDATE_DISABLED
	preparation.add_child(viewport)
	preparation.viewport = viewport
	var sample := ColorRect.new()
	sample.size = Vector2(32, 32)
	viewport.add_child(sample)
	var draws := [0]
	sample.draw.connect(func(): draws[0] += 1)
	var rendered := DisplayServer.get_name() != "headless"
	check(await preparation.draw_view(), "preparation waits for a completed draw" if rendered else "headless preparation yields without a renderer")
	if DisplayServer.get_name() != "headless":
		check(draws[0] > 0, "preparation draws an undisplayed viewport")
	preparation.cancelled = true
	check(not await preparation.draw_view(), "a cancelled preparation cannot schedule more draws")
	preparation.queue_free()
	await process_frame


func check_radio() -> void:
	var radio = load("res://scripts/presentation/field_radio.gd").new()
	var response = load("res://scripts/scavenge/echo_response.gd")
	root.add_child(radio)
	radio.transmit("MARA  /  Listen.", 1.0, true)
	radio.transmit("Repair complete", 1.5)
	check(radio.words.text == "Listen.", "mission dialogue survives a routine repair")
	radio.transmit("LOG  /  I hear it.", 1.8, true)
	radio.sync(4.7, 311)
	check(radio.words.text == "I hear it." and radio.speaker.text == "PILOT", "the next speaker waits for Mara")
	for beat in [response.TAPS, response.ANSWER]:
		radio.transmit("ORBIT  /  Reply received.", 10.0, true, beat, response.FIRST_TAP)
		radio.sync(10.3, 311)
		check(not radio.visible, "the circuit falls silent before the reply")
		var start: float = 10.0 + response.FIRST_TAP
		for i in 2:
			radio.sync(start + beat[i] + 0.02, 311)
			check(radio.visible and radio.words.text.count("Tap.") == i + 1, "the caption follows tap %d" % (i + 1))
		radio.sync(start + 0.75, 311)
		check((radio.words.text == "Reply received.") == (beat == response.TAPS), "the extra pause distinguishes Kestrel’s answer")
		radio.sync(start + 1.1, 311)
		check(radio.words.text == "Reply received.", "the last tap reveals the reply")
	radio.free()


func check_briefing() -> void:
	var game = root.get_node("Game")
	game.persist = false
	game.new_game(["Pip", "Rivet", "Moss"], ["Li", "Na", "Ne"])
	game.save.field_companion = game.save.machines[0].id
	var story: String = game.field_message(game.scavenge.campaign_missions[-1].report)
	check(story.contains("Pip") and not story.contains("{partner}"), "the last field report remembers the companion")
	var armory = load("res://scripts/scavenge/field_armory.gd").new()
	armory.weapons = game.scavenge.weapons
	armory.weapon = armory.weapons[0]
	armory.region = "nw"
	armory.rule = {}
	armory.mission = game.scavenge.campaign_missions[-1]
	root.add_child(armory)
	await process_frame
	var displayed: Array = armory.find_children("*", "Label", true, false)
	for line in [armory.mission.purpose, armory.mission.order]:
		check(displayed.any(func(label): return label.text == line and label.visible), "armory shows the mission stakes and steps before Brief")
	armory._show_mission_brief()
	await process_frame
	var briefing: Control = armory.mission_brief
	check(briefing != null and briefing.is_visible_in_tree(), "the mission briefing opens")
	if briefing != null:
		var labels := briefing.find_children("*", "Label", true, false)
		check(labels.any(func(label): return label.text == armory.mission.brief), "the briefing includes the escape-story context")
		check(labels.any(func(label): return label.text == armory.mission.order), "the briefing includes the complete field objectives")
		armory._show_mission_brief()
		check(armory.mission_brief == briefing, "reopening does not stack briefing dialogs")
	var escape := InputEventKey.new()
	escape.keycode = KEY_ESCAPE
	escape.pressed = true
	armory._input(escape)
	check(armory.mission_brief == null, "Escape returns to the armory")
	check(armory.deploy.disabled, "reading a briefing cannot bypass field preparation")
	armory.finish_preparation()
	check(armory.deploy.disabled and armory.wheel.is_processing(), "a cached field still lets the wheel finish")
	armory.set_companion_ready(false)
	for frame in 240:
		if not armory.wheel.is_processing():
			break
		armory.wheel._process(1.0 / 60.0)
	check(armory.deploy.disabled and not armory.wheel.is_processing(), "the settled wheel waits for a late companion")
	armory.set_companion_ready(true)
	check(not armory.deploy.disabled, "Set Out unlocks when the last dependency arrives")
	armory.queue_free()
	await process_frame


func check_landscape(field) -> void:
	var canyon: MeshInstance3D = field.world.find_child("Canyon", true, false)
	var level = field.sim.level
	var intrusions := 0
	for section: MeshInstance3D in canyon.get_children():
		for point: Vector3 in section.mesh.surface_get_arrays(0)[Mesh.ARRAY_VERTEX]:
			var at := Vector2(point.x, point.z)
			var cell: Vector2i = level.cell_at(at)
			if level.is_open(cell):
				var offset: Vector2 = (at - level.center_of(cell)).abs()
				if maxf(offset.x, offset.y) < level.cell_size * 0.5 - 0.001:
					intrusions += 1
	check(canyon.get_child_count() > 0 and intrusions == 0, "cliff bevels and fallen rock stay outside walkable cells")
	var plants: Node = field.world.find_child("CleavageColonies", true, false)
	var materials := {}
	for batch: MultiMeshInstance3D in plants.find_children("*", "MultiMeshInstance3D", true, false):
		var mesh := batch.multimesh.mesh
		for index in mesh.get_surface_count():
			materials[mesh.surface_get_material(index)] = true
	var pilot: Vector2 = field.sim.pos
	var companion: Vector2 = field.sim.companion_at
	var visitors := Vector4(pilot.x, pilot.y, companion.x, companion.y)
	field._sync_world(0.0)
	check(materials.size() >= 2 and materials.keys().all(func(mat): return mat.get_shader_parameter("visitors") == visitors),
		"stems and translucent membranes respond to the same pilot and companion positions")


func check_field_directions() -> void:
	var game = root.get_node("Game")
	var main = load("res://scenes/main.tscn").instantiate()
	root.add_child(main)
	await process_frame
	game.new_game(["Pip", "Rivet", "Moss"], ["Li", "Na", "Ne"])
	game.save.route = ["nw", "n"]
	game.save.field_missions["n3b"] = true
	game.save.survivor_home = true
	await main.goto("scavenge", {"seed":2064, "region":"n", "field_mission":"n3b", "wild":""})
	var field = main.current
	while field.overlay.deploy.disabled:
		await process_frame
	field._begin()
	field.set_process(false)
	check_landscape(field)
	var sim = field.sim
	var route = sim.fieldwork
	var first: Vector2 = route.station()
	check(field._route_hint(sim.pos + Vector2.RIGHT * 0.72).begins_with("Step "), "the analyser still guides the last step outside its interaction radius")
	check(field._route_hint(sim.pos) == "On site", "reaching the marked stance ends walking directions")
	sim.pos = first
	route.complete(sim)
	route.link_left = 0.1
	field._update_hud()
	check(field.objective.text.contains("keep the link") and field.objective_detail.text.contains("3m"), "a timed approach takes priority over an inactive contact")
	route.advance(sim, 0.2)
	field._update_hud()
	check(route.needs_restart and route.station() == first and field.objective.text.contains("return to"), "an expired link names the station that can restart it")
	route.advance(sim, 0.1)
	field._update_hud()
	check(not route.needs_restart and field.objective_detail.text.contains("left"), "returning to the first station automatically restores the timer")
	sim.pos = route.station()
	route.advance(sim, 0.1)
	route.work = 0.4
	field._update_hud()
	check(field.objective.text.contains("crosshair") and field.objective_detail.text.contains("%"), "the moving target gives a reacquisition cue after losing the lock")
	route.complete(sim)
	sim.enemies.clear()
	sim.pos = route.station()
	route.advance(sim, 0.5)
	sim.pos = sim.start_pos()
	route.advance(sim, 0.5)
	field._update_hud()
	check(field.objective.text.begins_with("Return") and field.objective_detail.text.contains("m"), "leaving a partially charged defense shows a way back alongside progress")
	main.queue_free()
	await process_frame
	# Fixed-step tests can quit before the audio thread retires the armory sound.
	OS.delay_msec(120)
	await process_frame


func check(passed: bool, message: String) -> void:
	failures += int(not passed)
	print("PASS " if passed else "FAIL ", message)
