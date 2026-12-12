extends SceneTree

var failures := 0


func _initialize() -> void:
	call_deferred("check_presentation")


func check_presentation() -> void:
	check_resolution()
	await check_preparation_draw()
	await check_briefing()
	print("PRESENTATION CHECKS failures=", failures)
	quit(int(failures > 0))


func check_resolution() -> void:
	var field = load("res://scripts/screens/scavenge.gd").new()
	var container := SubViewportContainer.new()
	field.add_child(container)
	field.world_view = SubViewport.new()
	container.add_child(field.world_view)
	field.resolution_limit = 2.0
	field.world_view.size = Vector2i(1280, 720)
	field._track_frame_pacing(0.15)
	sample_frames(field, 240, 1.0 / 120.0)
	check(field.world_view.size == Vector2i(1280, 720), "one hitch does not reduce resolution")
	sample_frames(field, 90, 1.0 / 30.0)
	check(field.world_view.size.x < 1280, "sustained slowdown reduces resolution promptly")
	sample_frames(field, 1440, 1.0 / 120.0)
	check(field.world_view.size == Vector2i(1280, 720), "sustained fast frames restore sharpness")
	sample_frames(field, 120, 0.1)
	check(field.world_view.size == Vector2i(640, 360), "sustained overload reaches but does not cross the minimum")
	sample_frames(field, 5000, 1.0 / 120.0)
	check(field.world_view.size == Vector2i(1280, 720), "recovery stops at the display limit")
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


func check_briefing() -> void:
	var game = root.get_node("Game")
	game.persist = false
	game.new_game(["Pip", "Rivet", "Moss"], ["Li", "Na", "Ne"])
	var armory = load("res://scripts/scavenge/field_armory.gd").new()
	armory.weapons = game.scavenge.weapons
	armory.weapon = armory.weapons[0]
	armory.region = "nw"
	armory.rule = {}
	armory.mission = game.scavenge.campaign_missions[-1]
	root.add_child(armory)
	await process_frame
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
	armory.queue_free()
	await process_frame


func check(passed: bool, message: String) -> void:
	failures += int(not passed)
	print("PASS " if passed else "FAIL ", message)
