extends "res://tools/playtest/wilds.gd"
## Separate full routes, input fixtures, map surveys and journal checks.
## Only the ROUTE lines measure uninterrupted runs from launch to extraction.
const Park = preload("res://scripts/wilds/sanctuary.gd")
const Land = preload("res://scripts/wilds/land.gd")
var tested = []
var layouts = {}
var combos = {}
var respond = true
var evading = false


# A route can either ignore the new warnings, or react using only the
# regular controls. Don't steer during travel or isolated input checks.
func tick(n := 1) -> void:
	if not evading or not respond:
		super.tick(n)
		return
	for i in n:
		if w.mode != "field":
			break
		var keys = w.field.keys.duplicate()
		if w.reserve.priority >= 0:
			var t = w.reserve.encounters[w.reserve.priority]
			var attack = t.strike
			var s = w.sim
			if attack.mark and attack.age > .32:
				if attack.speed > 0:
					var contact = attack.delay + s.pos.distance_to(attack.origin) / attack.speed - attack.age
					if contact < .14 and s.dash_ready <= 0:
						w.field.dash_queued = true
						w.field.keys[KEY_W] = true
				elif attack.in_lane(s.pos):
					var side = attack.axis.orthogonal()
					if (s.pos - attack.origin).dot(side) < 0:
						side = -side
					var move = driver._local(side)
					w.field.keys[KEY_W] = move.y > .36
					w.field.keys[KEY_S] = move.y < -.36
					w.field.keys[KEY_D] = move.x > .36
					w.field.keys[KEY_A] = move.x < -.36
		super.tick()
		if w.mode == "field":
			w.field.keys = keys


func click(at):
	var event = InputEventMouseButton.new()
	event.button_index = MOUSE_BUTTON_LEFT
	event.pressed = true
	event.position = at
	w.ui.controls(event)


func aim(point: Vector3):
	var ray = point - w.sim.eye_position()
	var flat = Vector2(ray.x, ray.z)
	w.sim.yaw = flat.angle()
	w.sim.pitch = atan2(ray.y, flat.length())


func observe(task, index):
	w.field.keys = {MOUSE_BUTTON_RIGHT: true}
	for i in 200:
		if task.done or task.bits & (1 << index) or w.mode != "field":
			break
		aim(w.level.on_floor(task.actors[index].at, 1.1))
		tick()
	w.field.keys = {}


func fire_at(task, index):
	var previous = w.sim.last_shot
	for n in 95:
		if w.mode != "field" or task.done or w.sim.last_shot > previous:
			break
		aim(task.objects[index].position)
		w.field.keys = {w.field.KEY_MOUSE_FIRE: true}
		tick()
	w.field.keys = {}
	if task.kind in [6, 8]:
		# Let the simulation see a release, even on consecutive shots at
		# the same switch across a round boundary.
		tick()


func solve_mirrors(task, goal):
	for m in 16:
		var val = task.bits
		for n in 4:
			if m & (1 << n):
				val ^= 15 ^ (1 << posmod(n + 2, 4))
		if val == goal:
			for n in 4:
				if m & (1 << n):
					fire_at(task, n)
			return


func clear_hostiles(seconds := 27.0, hunt := false) -> void:
	if w.reserve and not w.sim.enemies.any(func(e): return e.awake and e.guardian):
		# The general field driver selects targets inside their wake range
		# (10.5 m), shorter than the reserve crawler's effective range.
		hold_position()
	else:
		super.clear_hostiles(seconds, hunt)


func hold_position():
	# Use the ordinary aim and fire inputs when a patrol interrupts the route.
	var s = w.sim
	for n in 650:
		if w.mode != "field":
			break
		var nearest = null
		var distance = 19.0
		for e in s.enemies:
			if not e.awake or e.get("channeling", false) or not w.level.line_of_sight(e.pos, s.pos):
				continue
			var gap = s.pos.distance_to(e.pos)
			if gap < distance:
				nearest = e
				distance = gap
		if nearest == null:
			break
		aim(w.level.on_floor(nearest.pos, s.aim_height(nearest, .7)))
		var strafe = evading and w.reserve.priority == 2
		w.field.keys = {
			w.field.KEY_MOUSE_FIRE: true, KEY_S: distance < 4.5, KEY_D: strafe and n % 96 < 48, KEY_A: strafe and n % 96 >= 48
		}
		tick()
	w.field.keys = {}


func replay_stones(task):
	var round_at_start = task.round_index
	for n in 800:
		if w.mode != "field" or task.done or task.round_index != round_at_start:
			break
		if task.interrupted:
			hold_position()
			tick()
		elif task.show_until > task.elapsed:
			aim(task.objects[1].position)
			tick()
		else:
			fire_at(task, task.pattern[task.progress if task.round_index == 0 else -1 - task.progress])


func restore(task, probe = false):
	var s = w.sim
	var c = task.center
	evading = true
	match task.kind:
		0:
			observe(task, 0)
			check(task.progress == 1, "stray trusts player")
			walk(c)
			tick(25)
			check(task.sprung and not task.done, "stray takes cover")
			clear_hostiles(15)
			for hunter in task.backup:
				if hunter.hp > 0 and w.mode == "field":
					walk(hunter.pos, false, 9.0)
					clear_hostiles(12)
			walk(c)
			walk(task.sites[0])
			tick(35)
		1:
			walk(c)
			check(task.left == task.POLLEN_TIME and "collected" in task.status(), "auto-collect pollen")
			if probe:
				walk(c.lerp(task.sites[0], 0.5))
				var left = task.left
				check(left > 0 and left < task.POLLEN_TIME, "pollen clock starts outside the ring")
				check(
					Vector3(w.sim.pos.x, task.pollen.position.y, w.sim.pos.y).is_equal_approx(task.pollen.position),
					"pollen follows pilot"
				)
				tap_map_key()
				tick(30)
				check(w.mode == "map" and task.left == left, "map pauses pollen")
				tap_map_key()
				tick(170)
				walk(task.sites[0])
				check(task.left == 0 and task.bits == 0, "expired pollen cannot deliver")
			for i in 3:
				walk(c)
				if w.mode != "field":
					break
				check(task.left == task.POLLEN_TIME, "refill pollen")
				walk(task.sites[i])
				if w.mode != "field":
					break
				check(task.left == 0 and Park.bits(task.bits) == i + 1, "one delivery per pickup")
				check(not task.flower_rings[i].visible, "remove the pollinated flower's blue ring")
			if w.mode == "field":
				check(not task.pollen.visible and not task.pollen_ring.visible, "completed clearing stops offering pollen")
		2:
			for index in 3:
				var a = task.actors[index]
				walk(a.start + a.start.direction_to(c) * [13.5, 17.0, 10.0][index])
				tick(7)
				observe(task, index)
		3:
			for p in task.sites:
				walk(p)
				tick(44)
			walk(c)
		4:
			observe(task, 0)
			walk(task.sites[0], true)
			tick(105)
			for i in 105:
				if task.done or w.mode != "field":
					break
				tick()
		5:
			for p in task.sites:
				walk(p, true, 1.65)
			walk(c, true)
		6:
			if probe:
				aim(task.objects[1].position)
				tick(180)
				fire_at(task, (task.pattern[0] + 1) % 3)
				check(task.progress == 0 and task.show_until > task.elapsed, "bad sequence replays")
			replay_stones(task)
			check(task.round_index == 1 and not task.done, "echo switches to reverse")
			replay_stones(task)
		7:
			for shot in 18:
				if task.done or w.mode != "field":
					break
				if task.orb_count() >= 2:
					walk(task.sites[task.pad_index()], true, 1.25)
				for index in 4:
					if task.objects[index].visible:
						fire_at(task, index)
						break
		8:
			solve_mirrors(task, 15)
			check(task.round_index == 1 and not task.done, "mirror target changes")
			for i in 60:
				if not task.strike.mark or w.mode != "field":
					break
				tick()
			if w.mode == "field":
				check(task.marked_lights.filter(func(o): return o.visible).size() == 2, "two target diamonds")
				solve_mirrors(task, task.light_goal)
		9:
			for p in task.sites:
				if task.latch.visible:
					for n in 80:
						aim(task.latch.position)
						w.field.keys = {w.field.KEY_MOUSE_FIRE: true}
						tick()
						if not task.latch.visible:
							break
					w.field.keys = {}
					check(not task.latch.visible, "third gate unlocked by shot")
				walk(p, false, 3.4)
				s.yaw = s.pos.angle_to_point(p)
				w.field.keys = {KEY_W: true}
				w.field.dash_queued = true
				tick(6)
				w.field.keys = {}
		10, 11, 12, 13:
			if task.kind == 13:
				check(task.group.all(func(e): return e.channeling), "shield starts active")
				for n in 8:
					if task.bits == 3 or w.mode != "field":
						break
					for i in 2:
						if task.objects[i].visible:
							fire_at(task, i)
							break
				check(task.bits == 3, "both shields break")
			for i in 6:
				if task.done or w.mode != "field":
					break
				clear_hostiles(8)
				if w.mode == "field" and not task.done:
					var alive = (task.group + task.backup).filter(func(e): return e.hp > 0 and not e.get("dormant", false))
					if alive.is_empty():
						break
					var aim_point = alive[0].pos
					walk(aim_point, false, 10)
					tick(6)
			if task.kind == 10:
				for n in 60:
					if task.done or w.mode != "field":
						break
					if (task.group + task.backup).any(func(e): return e.hp > 0 and not e.get("dormant", false)):
						clear_hostiles(16)
						for enemy in task.group + task.backup:
							if enemy.hp > 0 and not enemy.get("dormant", false):
								walk(enemy.pos, false, 10)
								break
					elif s.pos.distance_to(c) > 5.4:
						walk(c)
					tick(8)
			tick(7)
		14:
			for n in 500:
				if task.done or w.mode != "field":
					break
				var times = task.sites.duplicate()
				if task.green_spore >= 0:
					times[task.green_spore] = -100
				var i = times.find(times.max())
				if task.objects[i].visible:
					fire_at(task, i)
				else:
					tick()
	evading = false
	if w.mode != "lost" or w.sim.state != "dead":
		check(task.done, "clear " + Park.ACTS[task.kind] + " " + task.status())
	if task.done and task.kind not in tested:
		tested.append(task.kind)
	print("ENCOUNTER ", task.kind, " ", Park.ACTS[task.kind], " ", task.done, " ", task.status(), " ", int(w.sim.hp), " HP")


func first_route():
	await begin(0, true)
	pearl()
	check(Park.unlocked(w.journal, "Mg"), "pearl and observation unlock first reserve")
	check(w.ui.suggested == "Mg", "return offers direct first reserve")
	w.camp(w.journal.last)
	await wait_for("camp")
	click(Vector2(200, 268))
	check(w.map_tab == 1, "camp opens sanctuary")
	click(Vector2(549, 302))
	check(w.map_tab == 2 and w.ui.board.index == 0, "suggests first reserve")
	click(Vector2(549, 302))
	if not await wait_for("camp"):
		return
	check(w.reserve != null and w.reserve.id == "Mg", "select Moonflower Vale")
	if not w.reserve:
		return
	click(Vector2(84, 268))
	driver = Driver.new(w.sim, false)
	tick(7)
	tap_map_key(KEY_M)
	var old = w.sim.time
	tick(10)
	check(w.mode == "map" and w.sim.time == old, "pause freezes reserve")
	tap_map_key(KEY_M)
	check(w.mode == "field", "M resumes the reserve")
	var r = w.reserve
	var task = r.encounters[0]
	walk(task.actors[0].at + Vector2(0, 10))
	restore(task)
	walk(r.points[1] + Vector2(0, 13))
	tick(5)
	restore(r.encounters[1])
	check(r.mask(w) == 3 and w.journal.plots.is_empty(), "work is provisional")
	check(r.pickup_at.is_finite() and w.nearest_return() == r.pickup_at, "two tasks open a nearby return beam")
	walk(r.pickup_at, true)
	tick(50)
	check(w.mode == "home" and Park.restored(w.journal, "Mg") == 1, "first resident reaches camp")
	print(
		"ROUTE Moonflower Vale | ",
		w.mode,
		" | %0.1f s | %d HP | " % [w.trip.time, w.sim.hp],
		w.trip.kills,
		" kills | ",
		w.changes
	)


func fixture(id, sector):
	w.journal.notes[id] = 1
	w.journal.habitats[Park.home(id)] = 2
	if id in A.MIGRANTS:
		w.journal.shelf[A.GIFTS[Park.home(id)]] = 1
	w.camp(0, id, sector)
	if not await wait_for("camp"):
		return
	check(w.reserve and w.reserve.id == id and w.reserve.sector == sector, "opened reserve " + id)
	w.enter()
	driver = Driver.new(w.sim, false)
	tick(5)


func encounters():
	# Position the pilot in each clearing to test a mechanic in isolation.
	# All actions within a clearing use game input.
	for pair in [["Mg", 1], ["Mg", 2], ["Nb", 0], ["Sr", 1], ["O", 0], ["Mg", 0]]:
		await fixture(pair[0], pair[1])
		for task in w.reserve.encounters:
			if task.kind in tested:
				continue
			if w.mode != "field":
				break
			w.sim.pos = task.center + Vector2(0, 13)
			if task.kind == 0:
				w.sim.pos = task.actors[0].at + Vector2(1, 9)
			if task.kind in [4, 10, 12, 14]:
				w.sim.pos = task.center + Vector2(0, 4)
			w.sim.hp = w.sim.max_hp
			w.field.shoulder.reset()
			tick(8)
			restore(task, true)
		if w.mode == "field":
			w.sim.abandon()
			tick()
	check(tested.size() == 15, "all 15 activities " + str(tested))
	check(Park.restored(w.journal, "Mg") == 1 and w.journal.plots.size() == 1, "retreat keeps previous work only")


func backtrack():
	await fixture("Mg", 0)
	var first = w.reserve
	var task = first.encounters[1]
	w.sim.pos = task.center + Vector2(0, 13)
	tick(4)
	fire_at(task, 0)
	check(task.bits == 1, "shoot first orb")
	for n in 2:
		var side = 1 - n
		w.sim.pos = w.reserve.ports[side]
		tick(9)
		var hp = w.sim.hp
		var heat = w.sim.pistol_heat
		if not await wait_for("field"):
			return
		check(w.sim.hp == hp and w.sim.pistol_heat == heat, "pass carries health and heat")
		check(w.reserve.sector == side and w.sim.pos == w.reserve.inlets[n], "pass destination")
	check(w.reserve.encounters[1].bits == 1 and not w.reserve.encounters[1].objects[0].visible, "orb remains broken")
	check(w.trip.areas == [0, 1], "distinct areas in outing")
	w.sim.abandon()
	tick()


func landscape_checks():
	# Reuse the real field's terrain grid and enemy configuration. This survey
	# does not move a player through all areas or measure play time.
	for id in Park.SPECIES:
		var seen = []
		for site in 3:
			var r = w.Reserve.new(id, site)
			w.reserve = r
			w.zone = r.zone
			w.visits = {}
			w.recalled = w.local_state()
			w.flocks = []
			Land.build(w)
			var distances = w.level.distances(w.level.start)
			var recipe = []
			for task in r.encounters:
				recipe.append(task.kind)
				check(task.kind not in seen, "unique encounter per species " + id)
				seen.append(task.kind)
			check(not combos.has(str(recipe)), "unique site " + str(recipe))
			combos[str(recipe)] = true
			layouts[hash(w.level.grid)] = true
			var positions = [r.HOME, r.START] + r.points + r.ports + r.inlets
			for to in r.points + r.ports + [r.shelter + Vector2(3.4, 1), r.spring, r.HOME]:
				var from = r.START if to != r.HOME else r.points[2]
				w.sim.pos = from
				r.trail.choose(w, to, "Survey")
				var line = r.trail.route
				var valid = line.size() > 1 and line[0] == from and line[-1] == to
				for k in range(1, line.size()):
					if not w.sim._clear_path(line[k - 1], line[k], w.sim.cfg.player.radius):
						valid = false
						break
				check(valid, "%s %d trail over blocked ground to %s" % [id, site, to])
			w.sim.pos = r.START
			for enemy in w.sim.enemies:
				positions.append(enemy.pos)
			for pickup in w.sim.pickups:
				positions.append(pickup.pos)
			for spot in positions:
				var cell = w.level.cell_at(spot)
				check(distances[cell.y * w.level.size + cell.x] >= 0, "%s %d unreachable %s" % [id, site, spot])
			for p in r.points:
				for i in 18:
					var q = p + Vector2.from_angle(i * TAU / 18) * 16
					check(w.level.is_open(w.level.cell_at(q)), "%s %d blocked clearing %s" % [id, site, q])
	check(layouts.size() == 90 and combos.size() == 90, "90 distinct site maps and encounter sets")
	print("SURVEY ", layouts.size(), " maps, ", combos.size(), " encounter sets")


func ledger():
	var j = Book.blank()
	var file = OS.get_cache_dir().path_join("chemicality-sanctuary-%d.json" % OS.get_process_id())
	var prev = file + ".old"
	var trip = {"places": [0, 1, 2, 3], "bag": A.STAPLES + A.GIFTS + A.TROPHIES, "notes": {}, "kills": 0}
	for id in Park.SPECIES:
		for day in 24:
			var locate = Park.forecast(id, day)
			var spot = locate.zone
			check(
				(
					locate.day >= day
					and locate.day < day + 8
					and (A.migrant(spot, locate.day) == id or id in A.resident_ids(spot, locate.day))
				),
				"forecast " + id
			)
		trip.notes[id] = Park.home(id)
	Book.bank(j, trip, true, 0, 175)
	trip.bag = A.STAPLES
	Book.bank(j, trip, true, 1, 127)
	j.version = 2
	for key in ["won", "plots", "guides", "circuits"]:
		j.erase(key)
	check(Book.write(j, prev), "write v2 fixture")
	j = Book.read(file, prev)
	check(j.version == 3 and j.notes.size() == 30 and j.lanterns == 4 and j.plots.is_empty() and not j.won, "v2 conversion")
	var m = 0
	for id in Park.SPECIES:
		check(Park.unlocked(j, id), "unlocked " + id)
		trip = {"places": [Park.home(id)], "bag": [], "notes": {}, "kills": 0, "species": id, "areas": [0], "work": {0: 1}}
		Book.bank(j, trip, false, m % 8, 5.0)
		check(not j.plots.has(id), "lost attempt")
		Book.bank(j, trip, true, m % 8, 46.0)
		Book.bank(j, trip, true, m % 8, 46.0)
		check(Park.restored(j, id) == 0 and Park.mask(j, id, 0) == 1, "repeat never multiplies credit")
		trip.work = {0: 2, 1: 5, 2: 6}
		trip.areas = [0, 1, 2]
		Book.bank(j, trip, true, m % 8, 198.0)
		m += 1
		check(Park.restored(j, id) == 3 and j.won == (m == 30), "win threshold " + id)
		check(not j.circuits.has(id), "split attempts do not count as circuit")
	check(Park.score(j) == Park.TOTALS and j.guides == 255 and Park.rank(Park.score(j)) == 3, "full win without optional goals")
	for z in 4:
		check(Park.service(j, z), "service " + str(z))
	trip.work = {0: 7, 1: 7, 2: 7}
	Book.bank(j, trip, true, 7, 253.0)
	check(Park.mastery(j) == 3 and j.circuits.size() == 1 and j.won, "post victory challenges")
	check(Book.write(j, file), "save v3")
	var fresh = Book.read(file, prev)
	check(fresh.won and fresh.plots == j.plots and fresh.circuits == j.circuits and fresh.guides == 255, "v3 reload")
	check(Book.read(prev).plots.is_empty(), "previous file intact")
	for f in [file, prev]:
		DirAccess.remove_absolute(f)
	return fresh


func planning():
	w.camp(0)
	await wait_for("camp")
	w.ui.open_notes()
	click(Vector2(243, 29))
	click(w.ui.board.badge(28).get_center())
	var seen = w.journal.visits
	var future = Park.forecast("Og", seen)
	click(Vector2(549, 302))
	await wait_for("camp")
	check(
		w.plan_target == "Og" and w.phase == future.day and w.journal.visits == seen, "plan a sighting without advancing a save"
	)
	check(w.zone in w.journal.bases and A.migrant(future.zone, w.phase) == "Og", "plan routes from an open base")
	w.ui.open_notes()
	click(Vector2(323, 29))
	click(w.ui.board.region(2).get_center())
	check(w.map_tab == 3 and w.ui.page == 2, "habitat previews")
	w.ui.back()
	w.camp(0, "Mg", 1)
	await wait_for("camp")
	click(Vector2(310, 269))
	await wait_for("camp")
	check(not w.reserve and w.plan_target == "" and w.phase == seen and w.level.size == 61, "return to wild region")
	w.journal = Book.blank()
	w.journal.habitats[0] = 1
	w.journal.notes.Mg = 1
	w.journal.visits = 1
	w.camp(0)
	await wait_for("camp")
	w.enter()
	w.sim.pos = w.home()
	tick(50)
	click(Vector2(240, 284))
	await wait_for("camp")
	check(w.reserve and w.reserve.id == "Mg", "reserve shortcut from recap")


func test_upgrades():
	var r = w.reserve
	check(r.rewards == [true, true, true], "all reserve upgrades")
	w.sim.hp = 61.0
	w.sim.pos = r.spring
	tick(5)
	check(w.sim.hp > 61 and r.healing, "healing garden")
	w.sim.pos = r.shelter
	r.storm_at = -.1
	tick(5)
	check(r.sheltered and r.storm.is_empty(), "safe nursery")
	check(w.flocks.size() < 4, "opened shortcut")
	w.sim.pistol_heat = .74
	w.sim.dash_ready = 1.0
	tick(5)
	check(w.sim.pistol_heat < .66 and w.sim.dash_ready < .81, "cooling and recharge")
	w.sim.pos = w.home()


func run():
	if not "--playtest-wilds" in OS.get_cmdline_user_args():
		quit(2)
		return
	var game = root.get_node("Game")
	original = game.save.duplicate(true)
	config = game.scavenge.duplicate(true)
	main = load("res://scenes/main.tscn").instantiate()
	root.add_child(main)
	w = main.current
	await wait_for("camp")
	var j = ledger()
	await first_route()
	await planning()
	w.journal.plots.Mg = 3
	await encounters()
	await backtrack()
	landscape_checks()
	w.journal = j
	w.journal.plots.Mg = 27
	w.journal.won = false
	await fixture("Mg", 2)
	check(w.benefits == [true, true, true, true] and w.sim.max_hp == 120, "sanctuary perks apply")
	w.trip.work = {2: 3}
	w.sim.pos = w.home()
	tick(49)
	check(w.victory and w.journal.won, "one-time victory recap")
	await fixture("Mg", 0)
	test_upgrades()
	tick(49)
	check(not w.victory and w.journal.won, "post-win exploration")
	check(cam_ok, "third person only with sparse HUD")
	main.queue_free()
	await process_frame
	check(game.save == original and game.scavenge == config, "story unchanged")
	print("SANCTUARY CHECKS ", checks, " failures ", faults)
	OS.delay_msec(650)
	await process_frame
	quit(int(faults > 0))
