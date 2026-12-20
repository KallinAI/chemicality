extends SceneTree

var game
var field


func _initialize() -> void:
	call_deferred("capture")


func capture() -> void:
	game = root.get_node("Game")
	game.persist = false
	var main = load("res://scenes/main.tscn").instantiate()
	root.add_child(main)
	await process_frame
	game.new_game(["Pip", "Rivet", "Moss"], ["Li", "Na", "Ne"])
	for suffix in ["1", "1b", "2", "2b", "3", "3b"]:
		var stage: Dictionary = game.stage_by_id("nw" + suffix)
		game.apply_results({"stage":stage,"victory":true,"rows":[],"leftover":0,"points":{},"core_hp":20,"core_max":20,"waves_cleared":10,"waves_total":10})
		if suffix == "2":
			game.bank_scavenge({"state":"extracted","field_mission":"nw2","survivor":true}, "nw")
	await deploy(main)
	await pose(Vector2(41, 59), Vector3(41, 2.5, 33), "approach")
	await pose(Vector2(42.2, 56.5), field.sim.level.on_floor(Vector2(41, 53.2), 1.45), "filament")
	var sim = field.sim
	var mission = sim.fieldwork.authored_operation()
	sim.pos = Vector2(41, 57)
	sim.fieldwork.advance(sim, 0.1)
	var feed: Vector3 = sim.level.on_floor(mission.FEED, 1.45)
	sim.companion_at = sim.pos
	sim.fieldwork.strike_equipment(sim, sim.eye_position(), sim.eye_position().direction_to(feed))
	await pose(Vector2(40, 44), sim.level.on_floor(mission.BREACH, 1.45), "sealed")
	await pose(Vector2(33.5, 43), sim.level.on_floor(mission.SERVICE, 1.35), "resonator")
	sim.pos = mission.SERVICE + Vector2(1.7, 0)
	var toward: Vector3 = sim.level.on_floor(mission.SERVICE, 1.35) - sim.eye_position()
	sim.yaw = Vector2(toward.x, toward.z).angle()
	sim.pitch = atan2(toward.y, Vector2(toward.x, toward.z).length())
	sim.fieldwork.advance(sim, 0.1)
	await pose(Vector2(34, 41), Vector3(37, 1.7, 33), "protected")
	await pose(Vector2(34, 33.5), Vector3(41, 1.5, 31.5), "fissure")
	await pose(Vector2(41, 34), sim.level.on_floor(mission.RECORDER, 0.35), "recorder")
	await pose(Vector2(39, 31), Vector3(39, 1.6, 25), "north")
	sim.pos = mission.RECORDER
	sim.fieldwork.advance(sim, 0.1)
	await pose(Vector2(49.2, 25.3), sim.level.on_floor(mission.UPLINK - Vector2(0, 0.55), 1.2), "analyser")
	await deploy(main)
	sim = field.sim
	mission = sim.fieldwork.authored_operation()
	sim.pos = Vector2(41, 57)
	sim.fieldwork.advance(sim, 0.1)
	feed = sim.level.on_floor(mission.FEED, 1.45)
	sim.companion_at = sim.pos
	sim.fieldwork.strike_equipment(sim, sim.eye_position(), sim.eye_position().direction_to(feed))
	sim.pos = Vector2(41, 42)
	var seam: Vector3 = sim.level.on_floor(mission.BREACH, 1.45)
	sim.companion_at = sim.pos
	sim.fieldwork.strike_equipment(sim, sim.eye_position(), sim.eye_position().direction_to(seam))
	await pose(Vector2(41, 41), Vector3(41, 1.45, 31.5), "direct")
	print("CAPTURE direct_used=", mission.direct_used, " service_used=", mission.service_used)
	main.queue_free()
	await process_frame
	quit()


func deploy(main) -> void:
	await main.goto("scavenge", {"region":"nw", "seed":2038, "field_mission":"nw3b", "wild":""})
	await process_frame
	field = main.current
	while field.overlay.deploy.disabled:
		await process_frame
	field._begin()
	field.set_process(false)
	field.world_view.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	print("CAPTURE layout=", field.sim.level.mission_layout)
	print("MISSION MESHES ", field.station_view.find_children("*", "MeshInstance3D", true, false).size())


func pose(at: Vector2, look: Vector3, label: String) -> void:
	var sim = field.sim
	sim.pos = at
	var aim: Vector3 = look - sim.eye_position()
	sim.yaw = Vector2(aim.x, aim.z).angle()
	sim.pitch = atan2(aim.y, Vector2(aim.x, aim.z).length())
	for frame in 40:
		sim.time += 1.0 / 30.0
		field._sync_world(1.0 / 30.0)
		field._update_hud()
		field.effects_layer.queue_redraw()
		field.world_view.render_target_update_mode = SubViewport.UPDATE_ALWAYS
		await process_frame
	await RenderingServer.frame_post_draw
	var path := "/tmp/towers-listening-" + label + ".png"
	root.get_texture().get_image().save_png(path)
	print("CAPTURE ", path, " player=", at, " eye=", sim.eye_position())
