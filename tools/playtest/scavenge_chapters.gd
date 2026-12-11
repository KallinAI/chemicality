extends SceneTree
## godot --headless --fixed-fps 60 --script tools/playtest/scavenge_chapters.gd
## Optional user arguments after -- are chapter numbers. Only defense victories are
## fixtures in a full run. Use --alternate to reverse the region order and change seeds.
## The driver deploys from the armory, clears the field sites and extracts through the FPS screen.
## A run that does not extract also reports where it ended, and every failure says why it counts.
const Regions := ["nw","n","ne","e","se","s","sw","w"]
const Step := 1.0 / 30.0
var failures := 0
var alternate := false
var main
var game
var requested := Array(OS.get_cmdline_user_args())

func _initialize() -> void:
	call_deferred("campaign")

func campaign() -> void:
	game = root.get_node("Game")
	game.persist = false
	main = load("res://scenes/main.tscn").instantiate()
	root.add_child(main)
	await process_frame
	game.new_game(["Pip","Rivet","Moss"], ["Li","Na","Ne"])
	var route := Regions.duplicate()
	var base_seed := 2012
	var chapters_seen := 0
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
			game.apply_results({"stage":stage,"victory":true,"rows":[],"leftover":0,"points":{},"core_hp":20,"core_max":20,"waves_cleared":10,"waves_total":10})
			if not game.field_slot(stage):
				continue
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
	print("Campaign route complete. ", chapters_seen, " chapters, Beacon unlocked: ", game.stage_unlocked(game.stage_by_id("beacon")))
	main.queue_free()
	await process_frame
	OS.delay_msec(650) # Let the audio mixer retire the final field voices.
	await process_frame
	quit(int(failures > 0))

func play(id: String, rid: String, chapter: int, seed_value: int) -> bool:
	# On the reverse route, encounter the first surveyor through ordinary Scavenge.
	var params := {"region": rid, "seed": seed_value}
	if chapter != 1 or not alternate:
		params["field_mission"] = id
	main.goto("scavenge", params)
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
	var driver = load("res://scripts/dev/scavenge_bot.gd").new(sim)
	for tick in 30*490:
		if sim.state != "playing":
			break
		steer(field, driver)
		field._play(Step)
		if tick % 8 == 0:
			field._sync_world(8*Step)
			field._update_hud()
		if tick % 30 == 0:
			await process_frame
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
	# A chapter is meant to take 180 to 480 s. The driver knows the map and aims at once, and about
	# one of its runs in 160 comes in a few seconds under, so it is allowed ten.
	if sim.time < 170 or sim.time > 480 or not game.save.field_missions.has(id):
		failures += 1
		print("    FAILED: %s" % ("the mission was not banked" if not game.save.field_missions.has(id) else "a chapter is meant to take 180 to 480 s (the driver may be 10 s under)"))
	return true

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
