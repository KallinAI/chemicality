extends SceneTree
## godot --headless --fixed-fps 60 --script tools/playtest/scavenge_chapters.gd
## Optional user arguments after -- are chapter numbers. Only defense victories are
## fixtures in a full run. Use --alternate to reverse the region order and change seeds.
## --trail follows marked bends on the minimap and skips optional bond pads.
## --duo brings Moss as automatic support and checks both partners' saved XP.
## The default exercises the shoulder camera every frame. Use --first-person for the eye view.
## The driver deploys from the briefing, clears the field sites and extracts through the FPS screen.
## A run that does not extract also reports where it ended, and every failure says why it counts.
const Regions := ["nw","n","ne","e","se","s","sw","w"]
const Step := 1.0 / 30.0
var failures := 0
var checked_orders := {}
var checked_dialogue := {}
var guided_turns := 0
var pilot_frames := 0
var field_frames := 0
var follow_trail := false
var alternate := false
var duo := false
var main
var game
var requested := Array(OS.get_cmdline_user_args())

## Use the on-screen route instead of the bot's independent pathfinder for hidden
## mission sites. Combat and close-range interactions still use the regular bot.
class TrailDriver extends "res://scripts/dev/scavenge_bot.gd":
	var screen
	var turns := 0

	func _chapter_waypoint(goal: Vector2) -> Vector2:
		if screen.route_turn.is_finite() and sim.level.cell_at(goal) == screen.route_end:
			turns += 1
			return screen.route_turn
		return super._chapter_waypoint(goal)


func _initialize() -> void:
	call_deferred("campaign")

func campaign() -> void:
	game = root.get_node("Game")
	game.persist = false
	main = load("res://scenes/main.tscn").instantiate()
	root.add_child(main)
	await process_frame
	game.new_game(["Pip","Rivet","Moss"], ["Li","Na","Ne"])
	duo = requested.has("--duo")
	requested.erase("--duo")
	if duo:
		game.save.field_support = game.save.machines[2].id
	var route := Regions.duplicate()
	var base_seed := 2012
	var chapters_seen := 0
	follow_trail = requested.has("--trail")
	requested.erase("--trail")
	if requested.has("--first-person"):
		game.field_first_person_enabled = true
		game.field_third_person = false
		requested.erase("--first-person")
	if requested.has("--alternate"):
		alternate = true
		requested.erase("--alternate")
		route.reverse()
		base_seed = 7301
	print("Region order: ", ", ".join(route))
	for rid: String in route:
		for suffix: String in ["1","1b","2","2b","3","3b"]:
			var id := rid + suffix
			var stage: Dictionary = game.stage_by_id(id)
			if not game.stage_unlocked(stage):
				push_error("Campaign progression stopped before " + id)
				quit(1)
				return
			var transmission: String = game.defense_contact(stage)
			if game.defense_story(stage).is_empty():
				push_error("Missing defense briefing at " + id)
				failures += 1
			game.apply_results({"stage":stage,"victory":true,"rows":[],"leftover":0,"points":{},"core_hp":20,"core_max":20,"waves_cleared":10,"waves_total":10})
			if not game.defense_story(stage).is_empty():
				push_error("Stale briefing after clearing " + id)
				failures += 1
			while not game.pending_find().is_empty():
				game.let_go()
			id = game.pending_field_id()
			if (id.is_empty() and not transmission.is_empty()) or (not id.is_empty() and transmission != game.field_mission(id).contact):
				push_error("Wrong transmission before chapter %d" % (chapters_seen + 1))
				failures += 1
			if id == "":
				continue
			stage = game.stage_by_id(id)
			chapters_seen += 1
			var chapter := int(game.field_mission(id)["chapter"])
			if not game.field_mission_available(stage) or chapter != chapters_seen:
				push_error("Missing chronological mission at " + id)
				quit(1)
				return
			if not requested.is_empty() and not requested.has(str(chapter)):
				game.bank_scavenge({"state":"extracted","field_mission":id,"survivor":chapter==1},rid)
				continue
			var passed := false
			for attempt in 5:
				passed = await play(id, rid, chapter, base_seed + chapter*13 + attempt*43)
				if passed:
					break
			if not passed:
				print("FAILED: chapter %d was not finished in 5 attempts" % chapter)
				main.queue_free()
				await process_frame
				quit(1)
				return
	if chapters_seen != 16 or not game.stage_unlocked(game.stage_by_id("beacon")):
		push_error("Campaign failed to unlock the Beacon finale")
		failures += 1
	if requested.is_empty():
		await check_beacon()
	if game.field_third_person:
		print("Shoulder view frames: ", pilot_frames, " / ", field_frames)
		if pilot_frames != field_frames or pilot_frames == 0:
			push_error("Lost shoulder view during gameplay")
			failures += 1
	print("Radio captions checked: ", checked_dialogue.size())
	print("HUD layouts checked: ", checked_orders.size(), ", trail steering frames: ", guided_turns)
	if follow_trail and requested.is_empty() and guided_turns == 0:
		push_error("No chapter followed a marked bend")
		failures += 1
	print("Campaign route complete. ", chapters_seen, " chapters, Beacon unlocked: ", game.stage_unlocked(game.stage_by_id("beacon")))
	main.queue_free()
	await process_frame
	OS.delay_msec(650) # Let the audio mixer retire the final field voices.
	await process_frame
	quit(int(failures > 0))

func check_camera(field, suit: Array[Node], meshes: Dictionary) -> void:
	field_frames += 1
	var outside: bool = field._showing_pilot()
	if field.companion_actor == null or not Rect2(Vector2.ZERO, field.SCREEN_SIZE).has_point(field.reticle):
		push_error("Missing reticle or missing field companion")
		failures += 1
	if not outside:
		return
	pilot_frames += 1
	var eye: Vector3 = field.sim.eye_position()
	var lens: Vector3 = field.camera.position
	var target: Vector3 = field.shoulder.focus
	var trace: Dictionary = field.sim.trace_shot()
	# A foreground rock may be nearer than the end of an empty ray. It may
	# never move the reticle off the real shot or hide an aimed-at creature.
	var projected: Vector2 = field._project(field.shoulder.aim_point)
	if projected.distance_to(field.reticle) > 0.1 or (not trace.target.is_empty() and not target.is_equal_approx(field.shoulder.aim_point)):
		push_error("Shoulder reticle diverged from the aim point")
		failures += 1
	var to_lens := eye.distance_to(lens)
	var to_target := lens.distance_to(target)
	if field._trace_static(eye, eye.direction_to(lens), to_lens) < to_lens - 0.01 or field._trace_static(lens, lens.direction_to(target), to_target) < to_target - 0.21:
		push_error("Terrain obstructed the shoulder camera or its aim point")
		failures += 1
	# At very close range the suit shader clears the view along the aim ray.
	# Elsewhere the gesture must keep the reticle clear on its own.
	for part: MeshInstance3D in suit:
		if not part.is_visible_in_tree():
			continue
		var start := part.to_local(lens)
		var end := part.to_local(target)
		if part.get_aabb().intersects_segment(start, end) == null:
			continue
		if not meshes.has(part.mesh):
			var triangles := TriangleMesh.new()
			triangles.create_from_faces(part.mesh.get_faces())
			meshes[part.mesh] = triangles
		if not meshes[part.mesh].intersect_segment(start, end).is_empty():
			var ray: Vector3 = field.camera.to_local(target).normalized()
			for surface in part.mesh.get_surface_count():
				var material := part.get_surface_override_material(surface) as ShaderMaterial
				var cutout: Variant = material.get_shader_parameter("aim_ray") if material != null else null
				if cutout is Vector3 and ray.is_equal_approx(cutout):
					continue
				push_error("Reticle obstructed by %s at %.2fs" % [part.name, field.sim.time])
				failures += 1
				break


func play(id: String, rid: String, chapter: int, seed_value: int) -> bool:
	# On the reverse route, encounter the first surveyor through ordinary Scavenge.
	var params := {"region": rid, "seed": seed_value}
	if chapter != 1 or not alternate:
		params["field_mission"] = id
	await main.goto("scavenge", params)
	await process_frame
	var field = main.current
	while field.overlay.deploy.disabled:
		await process_frame
	field._begin()
	field.set_process(false)
	var sim = field.sim
	if sim.mission_id != id or (sim.fieldwork == null and sim.optional_rescue.is_empty()):
		push_error("Chapter failed to launch: " + id)
		quit(1)
		return false
	var driver
	if follow_trail:
		driver = TrailDriver.new(sim)
		driver.screen = field
		driver.detour_to_pads = false
	else:
		driver = load("res://scripts/dev/scavenge_bot.gd").new(sim)
	if sim.working_route() and field._direction(field.route_turn if field.route_turn.is_finite() else sim.fieldwork.station()) != "ahead":
		push_error("Deployed facing away from the first objective in " + id)
		failures += 1
	var suit: Array[Node] = field.pilot.body.find_children("*", "MeshInstance3D", true, false)
	var meshes := {}
	check_order(field)
	for tick in 30*490:
		if sim.state != "playing":
			break
		steer(field, driver)
		if game.field_third_person:
			field._process(Step)
			check_camera(field, suit, meshes)
		else:
			field._play(Step)
			if tick % 8 == 0:
				field._sync_world(8*Step)
				field._update_hud()
		if tick % 8 == 0:
			check_order(field)
		if tick % 30 == 0:
			await process_frame
	if follow_trail:
		guided_turns += driver.turns
	print("Chapter %02d  %-23s seed %d  %-10s  %.1fs  sites %d/%d  kills %d  HP %d" % [chapter,game.field_mission(id).name,seed_value,sim.state,sim.time,sim.fieldwork.index if sim.fieldwork else 0,game.field_mission(id).fieldwork.size(),sim.kills,sim.hp])
	if sim.state != "extracted":
		# Enough to tell a stall from a lost fight: where, what the screen asked for, what was close.
		var near := 0
		var nearest := ""
		var gap := 15.0
		for e: Dictionary in sim.enemies:
			var d: float = sim.pos.distance_to(e.pos)
			if e.awake and d < 15.0:
				near += 1
				if d < gap:
					gap = d
					nearest = ", nearest %s %.1f m" % [e.kind, d]
		print("    ended at %.1v, driver heading for %.1v (%.1f m away); objective \"%s\"; %d hostiles awake within 15 m%s" % [
			sim.pos, driver.destination, sim.pos.distance_to(driver.destination), field.objective.text, near, nearest])
	if sim.state == "playing":
		failures += 1
		print("    FAILED: still on the field after 490 s")
	if sim.state != "extracted":
		return false
	if not sim.mission_ready() or not game.save.field_missions.has(id) or sim.time > 480:
		failures += 1
		print("    FAILED: chapter must complete its objectives and bank the win within 480 s")
	if duo:
		if sim.support.is_empty() or sim.companion_xp <= 0 or sim.support_xp <= 0:
			push_error("Both companions must earn XP in " + id)
			failures += 1
		else:
			for member: Dictionary in [sim.companion, sim.support]:
				var saved = game.machine_by_id(member.id)
				if saved.level != member.level or not is_equal_approx(saved.xp, member.xp):
					push_error("Incorrect saved progress for " + member.name + " in " + id)
					failures += 1
	await check_return(field, chapter)
	return true


func check_return(field, chapter: int) -> void:
	var record: bool = field.overlay.get_children().any(func(node): return node.get_script() == field.FlightRecord)
	if field.camp_chapter != chapter or record != (chapter in [6, 14]):
		push_error("Incorrect first-clear report for chapter %d" % chapter)
		failures += 1
	if chapter not in [5, 6, 7, 11, 15]:
		return
	field._leave()
	while main.navigating:
		await process_frame
	while not game.pending_find().is_empty():
		main.current._release_find()
		while main.navigating:
			await process_frame
	var hub = main.current
	if not hub.camp.visible or not hub.camp.dialogue.visible or hub.camp.vista.moment != chapter:
		push_error("Camp missed the return from chapter %d" % chapter)
		failures += 1
	hub._show_camp(false)
	hub._show_camp(true)
	if hub.camp.vista.moment != 0 or hub.camp.dialogue.visible or hub.camp.vista.chapter != chapter:
		push_error("Reopening camp replayed or reset chapter %d" % chapter)
		failures += 1


func check_beacon() -> void:
	var stage: Dictionary = game.stage_by_id("beacon")
	await main.goto("stage", {"stage":stage})
	var screen = main.current
	for wave in [4, 12, 22]:
		screen.map.advance(8.0)
		screen.battle.wave_started.emit(wave)
		screen._process(0.0)
		if screen.battle.total_waves() < wave or screen.radio == null or screen.radio.until <= screen.map.reactor.age:
			push_error("Missing Beacon approach on wave %d" % wave)
			failures += 1
	var waves: int = screen.battle.total_waves()
	for first_clear in [true, false]:
		var result: Dictionary = game.apply_results({"stage":stage, "victory":true, "rows":[], "leftover":0, "points":{}, "core_hp":20, "core_max":20, "waves_cleared":waves, "waves_total":waves})
		await main.goto("results", {"results":result})
		var departure = main.current.finale
		if first_clear != is_instance_valid(departure):
			push_error("Departure should play on the first Beacon victory only")
			failures += 1
		elif first_clear:
			if departure.crew.is_empty() or departure.crew.front().id != game.save.field_companion:
				push_error("Field companion missing from the ramp")
				failures += 1
			departure.skip.pressed.emit()
			await process_frame
			if is_instance_valid(departure):
				push_error("Could not skip departure")
				failures += 1


func check_order(field) -> void:
	var order: Label = field.objective
	var detail: Label = field.objective_detail
	var panel: Rect2 = field.objective_panel.get_global_rect()
	var radio = field.field_radio
	if radio.visible and not checked_dialogue.has(radio.words.text):
		checked_dialogue[radio.words.text] = true
		var box: Rect2 = radio.get_global_rect()
		if box.end.y >= panel.position.y or box.position.y < 220 or not box.encloses(radio.words.get_global_rect()) or not box.encloses(radio.speaker.get_global_rect()):
			push_error("Caption outside the lower HUD: %s, %s" % [radio.words.text, box])
			failures += 1
	var key := order.text + "\n" + detail.text
	if checked_orders.has(key):
		return
	checked_orders[key] = true
	var width := detail.get_theme_font("font").get_string_size(detail.text, HORIZONTAL_ALIGNMENT_LEFT, -1, detail.get_theme_font_size("font_size")).x
	var fits := panel.encloses(order.get_global_rect()) and panel.encloses(detail.get_global_rect())
	if panel.get_center().x != 320.0 or panel.end.y != 350.0 or panel.position.x <= 136 or panel.end.x >= 526:
		push_error("Objective moved outside the bottom center: " + str(panel))
		failures += 1
	if not fits or order.get_global_rect().intersects(detail.get_global_rect()) or order.get_line_count() > 2 or width > detail.size.x:
		push_error("Clipped objective: %s, bounds %s, title %s, detail %s (%.1f px)" % [key, panel, order.get_global_rect(), detail.get_global_rect(), width])
		failures += 1


func steer(field, driver) -> void:
	var input: Dictionary = driver.chapter_controls()
	field.sim.look(input.turn, input.lift)
	var movement: Vector2 = input.move
	field.keys = {
		KEY_W: movement.y > 0, KEY_S: movement.y < 0,
		KEY_D: movement.x > 0, KEY_A: movement.x < 0,
		field.KEY_MOUSE_FIRE: input.fire
	}
	field.dash_queued = input.dash
