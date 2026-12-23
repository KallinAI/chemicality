extends SceneTree
## Real hub, briefing, field, bond choices, route split, reward, and return to camp.
## Use practice to match the launcher crew or expect-loss for a controlled lethal impact.
## Use -- screenshots with a graphical display and D set to an output directory.
const Bot = preload("res://scripts/dev/scavenge_bot.gd")
const STEP := 1.0 / 30.0
var main
var game
var screenshots := false
var failures := 0
var tier := 0
var frames := 0
var captured_return := false


func _initialize() -> void:
	call_deferred("play")


func check(condition: bool, what: String) -> void:
	if not condition:
		failures += 1
		push_error(what)


func capture(file: String) -> void:
	if not screenshots:
		return
	await process_frame
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png(OS.get_environment("D").path_join(file + ".png"))


func play() -> void:
	game = root.get_node("Game")
	game.persist = false
	main = load("res://scenes/main.tscn").instantiate()
	root.add_child(main)
	await process_frame
	game.new_game(["Pip", "Tess", "Glow"])
	var args := OS.get_cmdline_user_args()
	screenshots = args.has("screenshots")
	var seed_value := 2012
	for arg in args:
		if arg.begins_with("tier="): tier = int(arg.trim_prefix("tier="))
		if arg.begins_with("seed="): seed_value = int(arg.trim_prefix("seed="))
	var route := ["nw","n","ne","e","se","s","sw","w"]
	for i in tier:
		var r: String = route[i]
		game.choose_region(r)
		game.bank_scavenge({"state":"extracted","field_mission":r+"-2","expedition":true,"survivor":true,"creature":game.expeditions[i].recruit}, r)
		if i < 5:
			game.befriend(game.model_name(game.expeditions[i].recruit))
		if args.has("practice"):
			for member: Dictionary in game.save.machines:
				game.add_xp(member, 150)
	var rid: String = route[tier]
	game.choose_region(rid)
	var initial_cells: int = game.cells()
	var initial_order: String = game.pending_field_id()
	await main.goto("guide", {"class":"carbon"})
	await capture("guide")
	await main.goto("hub", {"show_camp":false})
	main.current._select_region(rid)
	await capture("survey")
	await main.goto("scavenge", {"region":rid, "expedition":true,"field_mission":game.pending_field_id(), "seed":seed_value + tier*53})
	for i in 5:
		var field = main.current
		await process_frame
		if i == 0:
			while field.overlay.deploy.disabled:
				await process_frame
			await capture("briefing")
			field._begin()
		else:
			while not field.started:
				await process_frame
		field.set_process(false)
		var sim = field.sim
		var driver := Bot.new(sim)
		driver.detour_to_pads = false
		var seen := false
		check(sim.bond.picks.size() == i, "bond continuity")
		check(sim.support.get("model") == "Ca", "support continuity")
		while sim.state == "playing" and sim.time < 195:
			var input := driver.chapter_controls()
			# A naturally lethal seed can become survivable as weapons change.
			# Trigger a real hazard in field four, after all the route payouts.
			if args.has("expect-loss") and i==3 and sim.time>=7.0 and not sim.dodging():
				input.dash = false
				sim.dynamics.mark(sim,sim.pos,3.0,0.01,sim.max_hp*20.0,"rock")
			sim.look(input.turn, input.lift)
			var move: Vector2 = input.move
			field.keys = {KEY_W:move.y > 0, KEY_S:move.y < 0, KEY_D:move.x > 0, KEY_A:move.x < 0, field.KEY_MOUSE_FIRE:input.fire}
			field.dash_queued = input.dash
			field._process(STEP)
			frames += 1
			if not field._showing_pilot() or field.camera.position.distance_to(sim.eye_position()) < 0.45 or not field._rendering_world:
				push_error("Shoulder camera missing on frame %d" % frames)
				quit(1)
				return
			if not seen and ((i == 1 and sim.time > 6.5) or (i == 3 and sim.dynamics.phase == 2)):
				seen = true
				await capture("field%d" % i)
			if screenshots and sim.returning != null and sim.returning.elapsed>4.0 and not captured_return:
				captured_return = true
				await capture("return%d" % (tier+1))
			if int(sim.time / STEP) % (450 if screenshots else 45) == 0:
				await process_frame
		print("UI ", i+1, " ",sim.state, " ", int(sim.time), "s ",sim.hp, " HP ",field.objective.text)
		if sim.state == "dead" and args.has("expect-loss"):
			check(game.cores() == tier and game.pending_field_id() == initial_order, "death keeps the route open")
			check(i==3 and game.route_record(rid,"risk").is_empty() and game.route_record(rid,"shelter").is_empty(),"controlled defeat never records a time")
			check(game.cells() == initial_cells + floori(field.trip.cells * sim.cfg.death_keep), "death banks a quarter of all sectors")
			check(game.save.machines[0].level == sim.companion.level and field.trip.xp > 0, "death retains earned XP")
			field._leave()
			await main.navigation_finished
			break
		if sim.state != "extracted":
			check(false, "Unfinished field at %s -> %s" % [sim.pos,driver.destination])
			break
		if i < 4:
			check(game.cores() == tier, "no early payout")
			if i == 0:
				await capture("pads")
			var choice = field.overlay
			# Drive the same keyboard path as the UI, including the hold-to-walk threshold.
			for lane in i % 3:
				var right := InputEventKey.new()
				right.keycode = KEY_D
				right.pressed = true
				choice._input(right)
			var walk := InputEventKey.new()
			walk.keycode = KEY_W
			walk.pressed = true
			choice._input(walk)
			for frame in 28:
				choice._process(1.0 / 60.0)
			if i == 1:
				await process_frame
				check(field.overlay.fork, "route choice")
				await capture("fork")
				field.overlay._commit(int(args.has("risk")))
			await main.navigation_finished
		else:
			await capture("report")
			check(not args.has("expect-loss"), "the loss case must exercise defeat")
			check(game.cores() == tier + 1, "core installed")
			var record: Dictionary = game.route_record(rid,"risk" if args.has("risk") else "shelter")
			check(not record.is_empty() and record.splits.size()==5 and absf(record.seconds-frames*STEP)<0.08, "reported active time matches the five sectors")
			print("RELEASE_TIMING ", JSON.stringify({"mission":tier+1,"region":rid,"seconds":field.trip.time,
				"fields":field.trip.splits,"links":field.trip.links,"counters":field.trip.counters,
				"seed":seed_value+tier*53,"route":field.trip.branch, "frames":frames}))
			check(game.save.machines[0].level == sim.companion.level, "XP banked once")
			field._leave()
			await main.navigation_finished
			if tier < 5:
				main.current._keep_find()
				await main.navigation_finished
				check(game.save.machines.size() == tier+4, "recruit came home")
	await main.goto("title")
	main.queue_free()
	await process_frame
	# Let the audio mixer retire the last field voices before exiting.
	OS.delay_msec(650)
	await process_frame
	print("UI CHECKS shoulder frames=",frames," failures=", failures)
	quit(int(failures > 0))
