extends "res://tools/playtest/sanctuary.gd"
## Optional long run. Preset the catalog and habitats so every reserve can
## be selected. Start each area at its own camp. Take the wildlife and skill
## routes, respond to nearby patrols, and walk all the way to extraction.
var finished = 0
var duration = 0.0


func travel(goal: Vector2):
	var s = w.sim
	for i in 1800:
		if w.mode != "field" or s.pos.distance_to(goal) < .9:
			break
		if i % 10 == 0 and s.enemies.any(func(e): return e.awake and e.pos.distance_to(s.pos) < 14):
			clear_hostiles(11)
			if w.mode != "field":
				break
		var p = driver._next_waypoint(goal)
		s.yaw = s.pos.angle_to_point(p)
		s.pitch = -.075
		w.field.keys = {KEY_W: true}
		w.field.dash_queued = s.dash_ready <= 0 and s.pos.distance_to(p) > 6
		tick()
	w.field.keys = {}
	if w.mode == "field":
		check(s.pos.distance_to(goal) < 1.05, "travel " + str(goal))
		tick(5)


func route(id, site):
	w.camp(0, id, site)
	if not await wait_for("camp"):
		return
	w.enter()
	driver = Driver.new(w.sim, false)
	tick(7)
	var r = w.reserve
	var old = faults
	for col in 2:
		if w.mode != "field":
			break
		var task = r.encounters[col]
		var p = task.center + Vector2(0, 13)
		if task.kind == 0:
			p = task.actors[0].at + Vector2(0, 8)
		if task.kind == 4:
			p = task.center
		if task.kind == 9:
			p = task.sites[0] + Vector2(0, 7)
		if task.kind == 5:
			p = task.sites[0] + Vector2(0, 6)
		travel(p)
		if w.mode != "field":
			break
		if task.kind in [5, 9]:
			tick(37)
		restore(task)
	if w.mode == "field":
		travel(r.HOME)
		tick(55)
	var safe = w.mode == "home"
	var success = safe and Park.mask(w.journal, id, site) == 3
	if success:
		finished += 1
		duration += w.trip.time
	check(success, "return with both " + id + " " + str(site))
	print(
		"OUTING ",
		JSON.stringify(
			{
				"species": id,
				"reserve": r.title(),
				"area": Park.SECTORS[site],
				"actions": r.encounters.slice(0, 2).map(func(t): return Park.ACTS[t.kind]),
				"success": success,
				"seconds": snappedf(w.trip.time if safe or w.mode == "lost" else w.sim.time, 0.1),
				"kills": w.sim.kills,
				"hp": roundi(w.sim.hp),
				"faults": faults - old
			}
		)
	)


func run():
	if not "--playtest-wilds" in OS.get_cmdline_user_args():
		quit(2)
		return
	main = load("res://scenes/main.tscn").instantiate()
	root.add_child(main)
	w = main.current
	await wait_for("camp")
	var j = w.journal
	for id in Park.SPECIES:
		j.notes[id] = 1
	for z in 4:
		j.shelf[A.GIFTS[z]] = 1
		j.shelf[A.TROPHIES[z]] = 1
		j.shelf[A.STAPLES[z]] = 2
		j.habitats[z] = 2
	j.lanterns = 4
	j.bases = [0, 1, 2, 3]
	var only = OS.get_environment("ONLY").split(",")
	for id in Park.SPECIES:
		if only[0] != "" and not id in only:
			continue
		for site in 3:
			print("START ", id, " ", site)
			await route(id, site)
	check(cam_ok, "third-person field")
	if only[0] == "":
		check(j.won and finished == 90, "all restored")
	print("RESTORED ", finished, " time ", snappedf(duration, .1), " s  checks ", checks, " failures ", faults)
	main.queue_free()
	await process_frame
	OS.delay_msec(650)
	await process_frame
	quit(int(faults > 0))
