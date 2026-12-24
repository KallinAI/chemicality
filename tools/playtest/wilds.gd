extends SceneTree
## Run with godot --headless --script tools/playtest/wilds.gd -- --playtest-wilds.
## Timed routes drive normal field controls. Only setup and isolated save tests use fixtures.
const A = preload("res://scripts/wilds/atlas.gd")
const Book = preload("res://scripts/wilds/journal.gd")
const Driver = preload("res://scripts/dev/scavenge_bot.gd")
const DT = 1.0 / 30.0
var main
var w
var driver
var faults = 0
var checks = 0
var cam_ok = true
var original = {}
var config = {}


func _initialize() -> void:
	call_deferred("run")


func check(ok: bool, reason: String) -> void:
	checks += 1
	if ok:
		return
	faults += 1
	print("FAIL ", reason, " ", [w.zone, w.mode, w.sim.pos, w.sim.hp] if w != null and w.sim != null else [])


func wait_for(state: String) -> bool:
	for i in 1400:
		if w.mode == state:
			return true
		if w.mode == "failed":
			break
		await process_frame
	check(false, "expected " + state + " got " + w.mode + " " + w.missing)
	return false


func tick(n := 1) -> void:
	for i in n:
		if w.mode != "field":
			break
		w.advance(DT)
		if w.mode == "field":
			cam_ok = cam_ok and w.field._showing_pilot() and not w.field.hud.visible


func walk(goal: Vector2, dash := false, stop := 0.55) -> void:
	if w.mode != "field":
		return
	var s = w.sim
	var last = s.pos
	for i in 1700:
		if w.mode != "field" or s.pos.distance_to(goal) <= stop:
			break
		var waypoint = driver._next_waypoint(goal)
		s.yaw = s.pos.angle_to_point(waypoint)
		s.pitch = -0.075
		w.field.keys = {KEY_W: true}
		w.field.dash_queued = dash and s.dash_ready <= 0 and s.pos.distance_to(waypoint) > 4.5
		tick()
		if i % 80 == 79:
			if last.distance_to(s.pos) < 0.25:
				break
			last = s.pos
	if w.mode == "field":
		check(s.pos.distance_to(goal) <= stop, "path to " + str(goal))
		w.field.keys = {}


func path(points: Array, dash := false) -> void:
	for p in points:
		walk(p, dash)


func study(index: int) -> void:
	var a = w.wildlife[index]
	w.field.keys = {MOUSE_BUTTON_RIGHT: true}
	for i in 100:
		if a.noted or w.mode != "field":
			break
		w.sim.yaw = w.sim.pos.angle_to_point(a.at)
		var h = w.level.on_floor(a.at, 1.05) - w.sim.eye_position()
		w.sim.pitch = atan2(h.y, a.at.distance_to(w.sim.pos))
		tick()
	w.field.keys = {}
	if not a.noted:
		print(
			"MISSED ",
			[
				a.id,
				a.fear,
				a.at,
				w.focused.get("id", "-"),
				w.survey,
				w.sim.velocity,
				w.sim.time - w.sim.last_shot,
				w.level.line_of_sight(w.sim.pos, a.at),
				w.field._project(w.level.on_floor(a.at, 0.68)),
				w.field.reticle
			]
		)
	check(a.noted, "observe " + a.id)


func validate() -> void:
	driver = Driver.new(w.sim, false)
	for p in [A.HOME, w.sim.pos] + A.PORTS[w.zone] + A.INLETS[w.zone] + A.ROAM[w.zone] + w.country.SITES[w.zone].slice(1):
		check(w.level.is_open(w.level.cell_at(p)), "open " + str(p))
		check(driver._path_length(p) >= 0, "connected " + str(p))
	for e in w.sim.enemies + w.sim.pickups:
		check(w.level.is_open(w.level.cell_at(e.pos)), "spawn " + str(e.pos))
	for a in w.wildlife + w.camp_pets:
		check(w.level.is_open(w.level.cell_at(a.at)), "creature " + str(a.at))
	check(not w.game.persist, "story save disabled")
	check(w.sim.companion.model == A.LEADS[w.selected], "selected companion in " + str(w.zone))
	check(w.sim.support.is_empty(), "one companion")


func tap_map_key(code = KEY_ESCAPE) -> void:
	var event = InputEventKey.new()
	event.keycode = code
	event.pressed = true
	w._input(event)
	event.echo = true
	w._input(event)
	event.echo = false
	event.pressed = false
	w._input(event)


func begin(region: int, first := false) -> void:
	if not first:
		w.camp(region)
	if not await wait_for("camp"):
		return
	validate()
	if first:
		var skills = []
		for i in 8:
			w.choose(1)
			for frame in 500:
				if w.mode == "camp" and not w.field.overlay.deploy.disabled:
					break
				await process_frame
			check(w.sim.companion.model == A.LEADS[w.selected], "companion " + str(i))
			var pair = w.sim.attack.name + "/" + w.sim.field_skill(w.sim.companion.type)
			if not pair in skills:
				skills.append(pair)
		check(skills.size() == 8, "eight distinct attack / skill combinations")
		print("LEADS ", skills)
		w.ui.open_notes()
		w.ui.back()
	w.enter()
	check(w.mode == "field", "deployed")
	tick(10)
	tap_map_key()
	check(w.mode == "map", "one Escape opens the map, ignoring repeat")
	tap_map_key()
	check(w.mode == "field", "one Escape resumes")


func finish_run(title: String, items: Array) -> void:
	if w.mode == "field":
		walk(A.HOME)
		tick(50)
	check(w.mode == "home", title + " extraction")
	for item in items:
		check(item in w.bag, title + " missing " + item)
	print(
		"ROUTE ",
		title,
		" | ",
		w.mode,
		" | %0.1f s | %d HP | " % [w.trip.time, w.sim.hp],
		w.trip.kills,
		" kills | ",
		w.bag,
		" | ",
		w.trip.notes.keys()
	)


func pass_through(side: int) -> void:
	check(w.mode == "field", "active before crossing")
	if w.mode != "field":
		return
	var zone = w.zone
	var notes = w.trip.notes.duplicate()
	var lead = w.sim.companion.model
	walk(A.PORTS[zone][side])
	tick(14)
	if w.mode != "loading":
		check(false, "pass never triggered")
		return
	var loot = w.bag.duplicate()
	var hp = w.sim.hp
	var heat = w.sim.pistol_heat
	var dash = w.sim.dash_ready
	if not await wait_for("field"):
		return
	validate()
	check(w.zone == A.neighbor(zone, side), "pass endpoint")
	check(w.bag == loot and w.trip.notes == notes, "pack and notes kept")
	check(w.sim.hp == hp and w.sim.pistol_heat == heat and w.sim.dash_ready == dash, "health heat and dash kept")
	check(w.sim.companion.model == lead, "lead kept")
	print("CROSS ", zone, " -> ", w.zone, " ", w.sim.hp, " HP, ", w.bag)


func clear_hostiles(seconds := 27.0, hunt := false) -> void:
	var end = w.sim.time + seconds
	while w.mode == "field" and w.sim.time < end:
		var s = w.sim
		var hostile = s.enemies.any(func(e): return e.awake and e.pos.distance_to(s.pos) < 18)
		if not hostile and (not hunt or w.fallen):
			break
		var input = driver.think(DT)
		var move: Vector2 = input.move
		if not hostile and hunt and not w.fallen:
			var line = w.titan.pos - s.pos
			s.yaw = line.angle()
			s.pitch = atan2(w.level.floor_height(w.titan.pos) + 1.5 - s.eye_position().y, line.length())
			move = Vector2(0, 1)
			input.turn = 0
			input.lift = 0
			input.fire = true
		var dodge = driver._dodge()
		if dodge != Vector2.ZERO:
			move = dodge
			w.field.dash_queued = driver._big_attack_coming()
		s.look(input.turn, input.get("lift", 0))
		w.field.keys = {
			KEY_W: move.y > 0.3,
			KEY_S: move.y < -0.3,
			KEY_D: move.x > 0.3,
			KEY_A: move.x < -0.3,
			w.field.KEY_MOUSE_FIRE: input.fire
		}
		tick()
	w.field.keys = {}


func pearl() -> void:
	study(0)
	path(w.route)
	tick(25)
	walk(w.route.back() + Vector2(-1.6, 0.2))
	check(w.PEARL in w.bag, "pearl surfaced")
	var reverse = w.route.duplicate()
	reverse.reverse()
	path(reverse)
	finish_run("Moth trail", [w.PEARL])
	check(w.sim.hp == w.sim.max_hp and w.trip.kills == 0, "peaceful return")


func fen() -> void:
	walk(Vector2(54, 79))
	study(0)
	path([Vector2(29, 78), Vector2(27, 58)])
	for i in 550:
		if w.country.popped:
			break
		tick()
	walk(Vector2(29, 48))
	path([Vector2(27, 63), Vector2(27, 81), Vector2(38, 94), Vector2(61, 97)])
	finish_run("Tidal pools", [A.STAPLES[1]])


func basin() -> void:
	var stance = w.country.ROCK + (w.country.ROCK - w.titan.pos) * 0.68
	walk(Vector2(66, 76))
	walk(stance)
	for j in 420:
		if w.country.smashed or w.mode != "field":
			break
		tick()
	check(w.country.smashed and not w.fallen, "baited charge")
	walk(Vector2(61, 56), true)
	path([Vector2(65, 71), Vector2(68, 84), Vector2(61, 99)], true)
	finish_run("Bull bait", [A.STAPLES[2]])


func shelf() -> void:
	path([Vector2(46, 80), Vector2(27, 65), Vector2(40, 60)])
	shoot_prisms()
	walk(w.country.RIDGE)
	clear_hostiles()
	path([Vector2(38, 56), Vector2(26, 65), Vector2(43, 80), Vector2(61, 96)], true)
	finish_run("Prism hunt", [A.STAPLES[3]])


func shoot_prisms() -> void:
	for i in 360:
		if w.mode != "field" or w.country.prisms.is_empty():
			break
		var target = w.country.prisms.front().node.position
		var ray = target - w.sim.eye_position()
		w.sim.yaw = Vector2(ray.x, ray.z).angle()
		w.sim.pitch = atan2(ray.y, Vector2(ray.x, ray.z).length())
		w.field.keys = {w.field.KEY_MOUSE_FIRE: true}
		tick()
	w.field.keys = {}
	check(w.country.hits.size() == 3, "three distinct prism hits")


func circuit() -> void:
	# One continuous departure on the first morning. No starting bases or nursery bonuses.
	w.journal = Book.blank()
	await begin(A.VALE)
	study(0)
	path(w.route)
	tick(22)
	walk(w.route.back() + Vector2(-1.6, 0.2))
	walk(Vector2(58, 24))
	clear_hostiles()
	await pass_through(1)
	if w.mode != "field":
		return
	path([Vector2(78, 24), Vector2(55, 26)])
	clear_hostiles()
	path([Vector2(40, 34), Vector2(30, 57)])
	for i in 550:
		if w.country.popped:
			break
		tick()
	walk(Vector2(29, 48))
	path([Vector2(42, 31), Vector2(54, 26), Vector2(83, 21)])
	await pass_through(1)
	if w.mode != "field":
		return
	path([Vector2(48, 98), Vector2(64, 88), Vector2(67, 74), Vector2(66.44, 64.16)])
	for i in 330:
		if w.country.smashed or w.mode != "field":
			break
		tick()
	check(w.country.smashed, "split the rock in transit")
	walk(Vector2(61, 56), true)
	path([Vector2(51, 33), Vector2(51, 19)])
	clear_hostiles(35)
	path([Vector2(63, 17), Vector2(73, 18)])
	clear_hostiles()
	await pass_through(1)
	if w.mode != "field":
		return
	path([Vector2(25, 71), Vector2(33, 59), Vector2(40, 60)])
	shoot_prisms()
	walk(w.country.RIDGE)
	clear_hostiles()
	path([Vector2(36, 56), Vector2(26, 65), Vector2(43, 80), Vector2(61, 96)], true)
	finish_run("Four habitats", A.STAPLES)
	check(
		w.journal.bases.size() == 4 and w.journal.lanterns == 4 and w.journal.habitats == [1, 1, 1, 1],
		"four kinds of growth in one return"
	)


func migration() -> void:
	w.journal = Book.blank()
	await begin(A.VALE)
	study(0)
	path(w.route)
	tick(25)
	walk(w.route.back() + Vector2(-1.6, 0.2))
	check(w.PEARL in w.bag, "pearl before crossing")
	var animal = w.wildlife.back()
	for i in 950:
		if w.sim.pos.distance_to(animal.at) < 14 and w.level.line_of_sight(w.sim.pos, animal.at):
			break
		var next = driver._next_waypoint(animal.at)
		w.sim.yaw = w.sim.pos.angle_to_point(next)
		w.field.keys = {KEY_W: true}
		tick()
	study(3)
	walk(Vector2(61, 22))
	clear_hostiles()
	tick(115)
	study(2)
	await pass_through(1)
	if w.mode != "field":
		return
	check(w.calf == "Xe", "Starwhale calf in Fen")
	path([Vector2(98, 41), Vector2(91, 48)])
	clear_hostiles()
	walk(Vector2(88, 48))
	tick(115)
	study(3)
	walk(A.REFUGES[1])
	check(A.GIFTS[0] in w.bag, "calf gift")
	path([Vector2(91, 48), Vector2(95, 31)])
	var survivors = w.sim.enemies.size()
	await pass_through(0)
	if w.mode != "field":
		return
	check(w.led and not w.loot.any(func(item): return item.title == w.PEARL), "pearl never respawns on backtrack")
	await pass_through(1)
	if w.mode != "field":
		return
	check(
		w.sim.enemies.size() == survivors and not w.loot.any(func(item): return item.title == A.GIFTS[0]),
		"taken gift and kills stay cleared"
	)
	path([Vector2(97, 46), Vector2(95, 67)])
	clear_hostiles()
	path([Vector2(96, 78), Vector2(84, 98), Vector2(62, 98)])
	finish_run("Starwhale reunion", [w.PEARL, A.GIFTS[0]])
	check(w.journal.bases == [0, 1] and w.journal.homes.has("Xe"), "new trailhead and visitor")
	w.camp(0)
	if not await wait_for("camp"):
		return
	w.change_start(1)
	if not await wait_for("camp"):
		return
	check(w.zone == 1 and w.camp_pets.size() >= 3, "choose new trailhead and see family")


func crossing_checks() -> void:
	# Each run traverses a pass, then walks back. Test the two ends with the same creature.
	for region in [1, 2, 3]:
		await begin(region)
		if region == 1:
			path([Vector2(84, 99), Vector2(92, 80)])
			clear_hostiles()
			walk(Vector2(91, 78))
			path([Vector2(98, 62), Vector2(94, 47)])
			clear_hostiles()
		elif region == 2:
			path([Vector2(49, 94), Vector2(32, 78), Vector2(19, 58), Vector2(26, 43)])
			clear_hostiles()
			path([Vector2(38, 27), Vector2(51, 19), Vector2(62, 17)])
			clear_hostiles()
		else:
			path([Vector2(77, 98), Vector2(96, 88)])
			clear_hostiles()
			path([Vector2(105, 71), Vector2(99, 56)])
			clear_hostiles()
			walk(Vector2(102, 51))
		await pass_through(1)
		if w.mode != "field":
			continue
		await pass_through(0)
		if w.mode != "field":
			continue
		if region == 1:
			path([Vector2(96, 46), Vector2(96, 73), Vector2(87, 97), Vector2(61, 99)], true)
		elif region == 2:
			path(
				[
					Vector2(64, 17),
					Vector2(45, 23),
					Vector2(26, 42),
					Vector2(17, 57),
					Vector2(31, 78),
					Vector2(51, 92),
					Vector2(61, 98)
				],
				true
			)
		else:
			path([Vector2(97, 43), Vector2(101, 55), Vector2(108, 72), Vector2(97, 88), Vector2(83, 98), Vector2(61, 98)], true)
		finish_run(A.NAMES[region] + " pass", [] if region == 2 else [A.TROPHIES[region]])


func defeat() -> void:
	w.journal = Book.blank()
	await begin(A.VALE)
	study(0)
	path([Vector2(65, 75), Vector2(79, 71), Vector2(88, 69), Vector2(99, 66), Vector2(109, 51), A.NEST], true)
	check(w.STONE in w.bag, "at risk before defeat")
	tick(1000)
	check(w.mode == "lost" and w.sim.state == "dead", "unanswered pursuit is lethal")
	check(
		w.journal.shelf.is_empty() and w.journal.notes.has("Mg") and not w.journal.history.back().safe, "lost pack, kept notes"
	)
	print("DEFEAT Sunstone ambush | %0.1f s | " % w.trip.time, w.bag, " lost, notes ", w.journal.notes)


func journal_checks() -> void:
	var path = OS.get_cache_dir().path_join("chemicality-journal-%d.json" % OS.get_process_id())
	var old = path + ".old"
	var data = Book.blank()
	var example = {
		"places": [0, 1, 2, 3], "bag": A.STAPLES + A.TROPHIES + A.GIFTS + ["Sunstone"], "notes": {"Kr": 0, "Xe": 0}, "kills": 4
	}
	Book.bank(data, example, false, 5, 91.0)
	check(data.shelf.is_empty() and data.bases == [0] and data.notes.size() == 2, "loss preserves notes only")
	Book.bank(data, example, true, 5, 181.7)
	Book.bank(data, example, true, 5, 190.0)
	check(data.habitats == [2, 2, 2, 2] and data.shelf.size() == 13 and data.bases.size() == 4, "full collection and nurseries")
	check(Book.write(data, path), "atomic write")
	var fresh = Book.read(path)
	check(
		(
			fresh.notes == data.notes
			and fresh.shelf == data.shelf
			and fresh.homes == data.homes
			and fresh.lead == 5
			and fresh.habitats == data.habitats
			and fresh.lanterns == 4
			and fresh.history.size() == 3
		),
		"reload"
	)
	DirAccess.remove_absolute(path)
	var before = {"shelf": {"Moon pearl": 1}, "visits": 9, "notes": {"Kr": 3}}
	check(Book.write(before, old), "prototype fixture")
	var saved = FileAccess.get_file_as_string(old)
	var migrated = Book.read(path, old)
	check(migrated.visits == 9 and migrated.homes.has("Kr") and migrated.habitats[0] == 1, "import the old journal")
	check(Book.write(migrated, path) and FileAccess.get_file_as_string(old) == saved, "old journal intact")
	DirAccess.remove_absolute(path)
	DirAccess.remove_absolute(old)
	var all = {}
	for day in 24:
		var present = {}
		for region in 4:
			var id = A.migrant(region, day)
			if id == "":
				continue
			check(not present.has(id) and not id in A.resident_ids(region, day), "migration uniqueness")
			present[id] = true
			all[id] = true
	check(all.size() == 4, "all migrants appear")
	var species = {}
	for region in 4:
		for id in A.RESIDENTS[region] + A.VISITORS[region] + A.HERD + A.MIGRANTS:
			species[id] = true
	for id in species.keys() + A.LEADS:
		check(w.game.models.has(id) and w.Packs.has(w.Packs.family_of(w.game.model(id))), "available model " + id)
	check(species.size() == 30, "thirty species")
	w.journal = fresh
	for region in 4:
		await begin(region)
		check(w.restored and w.camp_pets.size() >= 4, "nursery and visitors")
		check(
			driver._path_length(A.NURSERIES[region]) >= 0 and driver._path_length(A.REFUGES[region]) >= 0,
			"nursery and refuge reachable"
		)
		w.pause_play()
		w.sim.abandon()
		w.finish()
		check(w.mode == "lost" and w.journal.shelf["Moon pearl"] == 2, "retreat")


func run() -> void:
	if not "--playtest-wilds" in OS.get_cmdline_user_args():
		printerr("Use -- --playtest-wilds")
		quit(2)
		return
	original = root.get_node("Game").save.duplicate(true)
	config = root.get_node("Game").scavenge.duplicate(true)
	main = load("res://scenes/main.tscn").instantiate()
	root.add_child(main)
	w = main.current
	await begin(0, true)
	pearl()
	await begin(0)
	check(w.restored, "garden built")
	pearl()
	await begin(1)
	fen()
	await begin(2)
	basin()
	await begin(3)
	shelf()
	await begin(0)
	walk(Vector2(61, 81))
	study(1)
	path(
		[Vector2(76, 70), Vector2(85, 69), Vector2(99, 65), Vector2(108, 60), Vector2(110, 45), Vector2(103, 41), A.NEST], true
	)
	path(
		[
			Vector2(106, 49),
			Vector2(106, 60),
			Vector2(99, 71),
			Vector2(89, 71),
			Vector2(78, 73),
			Vector2(77, 80),
			Vector2(61, 87),
			Vector2(61, 98)
		],
		true
	)
	finish_run("Sunstone theft", [w.STONE])
	check(w.scattered.size() > 0 and w.titan.awake, "herd intervention")
	await migration()
	await crossing_checks()
	await circuit()
	await defeat()
	await journal_checks()
	check(cam_ok, "third person and sparse HUD on every field frame")
	main.queue_free()
	await process_frame
	check(root.get_node("Game").save == original and root.get_node("Game").scavenge == config, "story restored")
	print("WILDS CHECKS ", checks, " failures ", faults)
	OS.delay_msec(600)
	await process_frame
	quit(int(faults > 0))
