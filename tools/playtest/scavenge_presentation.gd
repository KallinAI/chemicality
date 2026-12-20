extends SceneTree

var failures := 0


func _initialize() -> void:
	call_deferred("check_presentation")


func check_presentation() -> void:
	check_briefing_pacing()
	check_resolution()
	await check_preparation_draw()
	check_radio()
	await check_briefing()
	await check_field_directions()
	print("PRESENTATION CHECKS failures=", failures)
	quit(int(failures > 0))


func check_briefing_pacing() -> void:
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
	check(field.params.light_field, "sustained board slowdown selects lighter 3D rendering")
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
	var board = load("res://scripts/scavenge/field_briefing.gd").new()
	board.selected_id = game.save.field_companion
	board.region = "nw"
	board.rule = {}
	board.mission = game.scavenge.campaign_missions[-1]
	root.add_child(board)
	await process_frame
	var displayed: Array = board.find_children("*", "Label", true, false)
	for line in [board.mission.purpose, board.mission.order]:
		check(displayed.any(func(label): return label.text == line and label.visible), "board shows the mission stakes and steps before Brief")
	board._show_mission_brief()
	await process_frame
	var briefing: Control = board.mission_brief
	check(briefing != null and briefing.is_visible_in_tree(), "the mission briefing opens")
	if briefing != null:
		var labels := briefing.find_children("*", "Label", true, false)
		check(labels.any(func(label): return label.text == board.mission.brief), "the briefing includes the escape-story context")
		check(labels.any(func(label): return label.text == board.mission.order), "the briefing includes the complete field objectives")
		board._show_mission_brief()
		check(board.mission_brief == briefing, "reopening does not stack briefing dialogs")
	var escape := InputEventKey.new()
	escape.keycode = KEY_ESCAPE
	escape.pressed = true
	board._input(escape)
	check(board.mission_brief == null, "Escape returns to the board")
	check(board.deploy.disabled, "reading a briefing cannot bypass field preparation")
	board.finish_preparation()
	check(board.deploy.disabled, "a prepared field waits for the selected companion")
	check(board.attack_name.text == "Ember Bloom" and board.portrait.creature_id == "Li", "starter attack and portrait agree")
	check(board.attack_key.text == "LEFT CLICK" and board.attack_key.visible
		and displayed.any(func(label): return label.text.contains("Hold to repeat")),
		"the briefing pairs the lead special with its mouse control and repeat hint")
	board.companions.select(2)
	board.companions.item_selected.emit(2)
	check(board.attack_name.text == "Star Pulse" and board.portrait.creature_id == "Ne" and board.skill_hint.text.contains("Stillness")
		and board.attack_key.modulate == board.attack_name.get_theme_color("font_color"),
		"switching companions updates the attack, automatic skill and portrait together")
	board.set_companion_ready(false, "Lead")
	check(board.deploy.disabled and not board.deploy.visible and board.retry_button.visible, "a missing partner offers retry and prevents going solo")
	board.set_companion_ready(true)
	check(not board.deploy.disabled and board.deploy.visible and not board.retry_button.visible, "Set Out unlocks when the last dependency arrives")
	board.queue_free()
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
	# Fixed-step tests can quit before the audio thread retires the field sound.
	OS.delay_msec(120)
	await process_frame


func check(passed: bool, message: String) -> void:
	failures += int(not passed)
	print("PASS " if passed else "FAIL ", message)
