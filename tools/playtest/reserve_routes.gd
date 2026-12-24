extends "res://tools/playtest/sanctuary.gd"
## Optional long run. Preset the catalog and habitats so every reserve can
## be selected. Start each area at its own camp. The default route pairs
## wildlife and skill. Pass --combat to include every combat clearing.
var finished = 0
var duration = 0.0
var hp_lost = 0.0
var quiet_seconds = 0.0
var include_combat = false
var detour = false
var defeats = 0
var measure = false


func tick(n := 1) -> void:
	for i in n:
		if w.mode != "field":
			break
		var hp = w.sim.hp
		var before = w.sim.time
		super.tick()
		hp_lost += maxf(0, hp - w.sim.hp)
		# Count only time outside active clearings without a nearby fight.
		if w.reserve.priority < 0 and w.in_danger <= 0:
			quiet_seconds += w.sim.time - before


func travel(goal: Vector2):
	var s = w.sim
	for i in 1800:
		if w.mode != "field" or s.pos.distance_to(goal) < .9:
			break
		if i % 10 == 0 and s.enemies.any(func(e): return e.awake and e.pos.distance_to(s.pos) < 14):
			if include_combat and s.enemies.any(func(e): return e.awake and e.guardian and e.pos.distance_to(s.pos) < 18):
				# Strafe and dodge charges instead of standing in the lane.
				clear_hostiles(10)
			else:
				hold_position()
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
	hp_lost = 0.0
	quiet_seconds = 0.0
	w.camp(0, id, site)
	if not await wait_for("camp"):
		return
	w.enter()
	driver = Driver.new(w.sim, false)
	tick(7)
	var r = w.reserve
	var starting_gun = w.gear.NAMES[w.gear.gun]
	var old = faults
	var active_seconds = 0.0
	if detour:
		# An alternate approach, with the same health and gear. Visit the
		# guarded stand first to avoid pulling its patrol into a clearing.
		travel(r.spring)
	var slots = [0, 1]
	if include_combat:
		slots = [(site + r.index) % 2, 2]
		if (site + r.index) % 4 >= 2:
			slots.reverse()
	for col in slots:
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
		var start = w.sim.time
		restore(task)
		active_seconds += w.sim.time - start
	if w.mode == "field":
		travel(w.nearest_return())
		tick(55)
	var safe = w.mode == "home"
	var success = safe and Park.mask(w.journal, id, site) == ((1 << slots[0]) | (1 << slots[1]))
	if success:
		finished += 1
		duration += w.trip.time
	# A real loss is part of the risk test. Never retry a mechanic check or
	# a navigation failure. The standard survey requires a clean first run.
	var died = w.mode == "lost" and w.sim.state == "dead" and faults == old
	var retry = not measure and include_combat and not detour and died
	if retry or (measure and died):
		defeats += 1
		check(Park.mask(w.journal, id, site) == 0, "lost outing didn't bank work")
	else:
		check(success, "return with both " + id + " " + str(site))
	print(
		"OUTING ",
		JSON.stringify(
			{
				"species": id,
				"reserve": r.title(),
				"area": Park.SECTORS[site],
				"actions": slots.map(func(i): return Park.ACTS[r.encounters[i].kind]),
				"success": success,
				"seconds": snappedf(w.trip.time if safe or w.mode == "lost" else w.sim.time, 0.1),
				"kills": w.sim.kills,
				"hp": roundi(w.sim.hp),
				"hp_lost": snappedf(hp_lost, .1),
				"quiet_seconds": snappedf(quiet_seconds, .1),
				"clearing_seconds": snappedf(active_seconds, .1),
				"weapon": w.gear.NAMES[w.gear.gun],
				"starting_weapon": starting_gun,
				"day": w.phase,
				"via_guarded_stand": detour,
				"faults": faults - old
			}
		)
	)
	return retry


func run():
	if not "--playtest-wilds" in OS.get_cmdline_user_args():
		quit(2)
		return
	main = load("res://scenes/main.tscn").instantiate()
	root.add_child(main)
	w = main.current
	await wait_for("camp")
	var j = w.journal
	include_combat = "--combat" in OS.get_cmdline_user_args()
	# For difficulty measurements, record every first attempt exactly once.
	# A death is an outcome. A stalled mechanic or bad route still fails.
	measure = "--measure" in OS.get_cmdline_user_args()
	respond = "--ignore-warnings" not in OS.get_cmdline_user_args()
	detour = "--via-stand" in OS.get_cmdline_user_args()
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
			if measure:
				# Do not let one earlier death change the next trial's
				# dawn, benefits, captured weapon, or patrol composition.
				var serial = Park.SPECIES.find(id) * 3 + site
				w.journal = j.duplicate(true)
				w.journal.visits = serial
				w.journal.weapons = [0, 1, 2, 3]
				w.journal.weapon = serial % 4
			print("START ", id, " ", site)
			if await route(id, site):
				print("RETRY NEXT DAWN ", id, " ", site, " via guarded stand")
				detour = true
				await route(id, site)
				detour = false
	check(cam_ok, "third-person field")
	if only[0] == "":
		if measure:
			check(finished + defeats == 90, "all routes attempted")
		else:
			check(j.won and finished == 90, "all restored")
	print(
		"RESTORED ",
		finished,
		" safe time ",
		snappedf(duration, .1),
		" s  defeats ",
		defeats,
		"  checks ",
		checks,
		" failures ",
		faults
	)
	main.queue_free()
	await process_frame
	OS.delay_msec(650)
	await process_frame
	quit(int(faults > 0))
