extends "res://tools/playtest/sanctuary.gd"
## Input checks with mistakes and detours. Spawn positioning and specific
## hazard timings are fixtures. These are not player completion times.


func map_and_trail():
	await fixture("Mg", 0)
	var r = w.reserve
	var guide = r.trail
	var board = w.ui.board
	tap_map_key()
	var time = w.sim.time
	click(board.route_row(0).get_center())
	check(guide.goal == r.points[0] and guide.route.size() >= 2, "mark from list")
	tick(15)
	check(time == w.sim.time and guide.age == 0, "mark keeps game paused")
	click(board.pin(r.points[0]))
	check(not guide.goal.is_finite() and guide.route.is_empty(), "unmark from map symbol")
	for point in [r.ports[0], r.HOME, w.gear.cases[0].at, w.gear.cases[1].at]:
		click(board.pin(point))
		check(guide.goal == point, "reroute from map")
	click(board.pin(r.points[0]))
	tap_map_key()
	w.field.keys = {KEY_S: true}
	tick(12)
	check(guide.start.distance_to(w.sim.pos) < 1.3 and guide.moths.any(func(m): return m.visible), "reroute after detour")
	var fast = false
	for i in 1200:
		if w.mode != "field" or not guide.goal.is_finite():
			break
		w.sim.yaw = w.sim.pos.angle_to_point(guide.route[1])
		w.field.keys = {KEY_W: true}
		tick()
		fast = fast or (guide.wind > 0 and w.sim.cfg.player.speed > 2 * w.gear.walk_speed)
	w.field.keys = {}
	check(fast, "windflowers accelerate ordinary running")
	check(r.priority == 0 and not guide.goal.is_finite(), "follow trail to the stray and auto-clear")
	check(guide.moths.all(func(m): return not m.visible), "no guidance in the clearing")
	tick(26)
	check(w.sim.cfg.player.speed == w.gear.walk_speed, "focus speed returns")
	var task = r.encounters[0]
	walk(task.actors[0].at + Vector2(0, 8))
	observe(task, 0)
	check(task.progress == 1, "gain trust")
	w.sim.pos = task.center + Vector2(0, 35)
	tick()
	w.sim.pos = task.center
	tick()
	check(not "right-click" in task.status(w) and w.hint_left <= 0, "resume without original instructions")
	walk(task.center)
	tick(95)
	clear_hostiles(15)
	walk(task.sites[0])
	tick(37)
	check(task.done and r.hunt_pending and not r.tracking, "no instant hunt on completion")
	tick(190)
	check(r.tracking, "patrol actually pursues after recovery")
	print("TRAIL   time ", snappedf(w.sim.time, .1), "   position ", w.sim.pos, "   accelerated ", fast)


func pollen_chain():
	await fixture("Nb", 0)
	var task = w.reserve.encounters[0]
	var s = w.sim
	s.pos = task.center
	tick()
	for i in 3:
		var spot = task.sites[i]
		walk(spot, false, 3.85)
		s.yaw = s.pos.angle_to_point(spot)
		w.field.dash_queued = true
		w.field.keys = {KEY_W: true}
		tick(6)
		w.field.keys = {}
		check(Park.bits(task.bits) == i + 1, "delivery reached by dashing " + str(i))
		if i < 2:
			check(task.left > 0 and task.carried, "dash preserves pollen")
			tap_map_key()
			var left = task.left
			tick(75)
			check(left == task.left, "carry pauses")
			tap_map_key()
	check(task.done and task.left <= 0 and task.warning.is_empty(), "finish with one source pickup")
	print("CHAIN   time ", snappedf(s.time, .1), "   HP ", s.hp)


func watch_stones():
	await fixture("Nb", 0)
	var t = w.reserve.encounters[1]
	var s = w.sim
	s.pos = t.center + Vector2(0, 14)
	s.yaw = PI / 2
	w.field.shoulder.reset()
	tick(175)
	check(t.elapsed > 5 and not t.ready_to_watch and t.elapsed < t.show_until, "cannot miss first sequence from behind")
	aim(t.objects[1].position)
	tick(34)
	check(t.ready_to_watch and t.lights.any(func(o): return o.visible), "start with flash when visible")
	s.yaw = PI / 2
	tick(30)
	check(not t.ready_to_watch and t.lights.all(func(o): return not o.visible), "looking away rests the stones")
	aim(t.objects[1].position)
	tick(130)
	fire_at(t, t.pattern[0])
	check(t.progress == 1, "first correct stone")
	var e = s._spawn("crawler", s.pos + Vector2(6, 0), false)
	e.awake = true
	tick()
	check(t.interrupted and t.progress == 0, "pause sequence while under attack")
	hold_position()
	replay_stones(t)
	replay_stones(t)
	check(t.done and not w.hint.begins_with("Watch"), "resumes both rounds with correct end cue")


func tracking_slip():
	await fixture("Sr", 1)
	var task = w.reserve.encounters[0]
	w.sim.pos = task.center
	w.field.keys = {MOUSE_BUTTON_RIGHT: true}
	for i in 49:
		aim(w.level.on_floor(task.actors[0].at, 1.1))
		tick()
	var held = task.focus
	w.sim.yaw += PI
	tick(4)
	check(held > .3 and task.focus >= held, "forgive brief tracking slip")
	tick(14)
	check(task.focus > 0 and task.focus < held, "long tracking slip costs time")
	w.field.keys = {}
	tick()
	check(task.focus == 0, "deliberate release resets focus")
	observe(task, 0)
	check(task.progress == 1, "recover study after miss")


func tide_test():
	await fixture("Mg", 2)
	var task = w.reserve.encounters[0]
	var s = w.sim
	s.pos = task.center + Vector2(0, 10)
	tick()
	task.elapsed = 3.38
	tick(5)
	check(task.tide.visible and not task.surge_passed and s.hp == s.max_hp, "visible advance warning")
	tick(19)
	var hit = s.hp
	check(hit < s.max_hp and task.surge_passed, "crest hits once at feet")
	tick(15)
	check(s.hp == hit, "safe behind wave")
	s.pos = task.center
	tick(68)
	check(s.hp == hit, "shelter")
	s.pos = task.center + Vector2(0, 10)
	task.elapsed = 3.96
	s.yaw = PI / 2
	w.field.dash_queued = true
	tick(15)
	check(task.surge_passed and s.hp == hit, "dash crosses wave unharmed")


func trap():
	await fixture("Mg", 0)
	var r = w.reserve
	var s = w.sim
	var bloom = r.blooms[0]
	s.pos = bloom.at + Vector2(0, 14)
	aim(bloom.head.position)
	tick(2)
	check(not w.level.line_of_sight(s.pos, bloom.at) and not bloom.aimed, "no preview through cliff")
	s.pos = bloom.at + Vector2(0, 9)
	aim(bloom.head.position)
	w.field.shoulder.reset()
	tick(2)
	check(bloom.aimed and bloom.pulse.visible and not bloom.spent, "preview while aiming")
	var close = s._spawn("skitter", bloom.at + Vector2(2.7, 0), false)
	var outside = s._spawn("brute", bloom.at + Vector2(-9, 0), false)
	w.field.keys = {w.field.KEY_MOUSE_FIRE: true}
	tick()
	w.field.keys = {}
	print(
		"BLOOM   ",
		s.pos,
		"   ",
		bloom.at,
		"   visible ",
		w.level.line_of_sight(s.pos, bloom.at),
		"   hits ",
		bloom.caught,
		"   shot ",
		s.last_shot,
		" ",
		w.field.pistol_target
	)
	check(bloom.spent and bloom.caught >= 2 and close.hp <= 0, "plant catches cluster")
	check(outside.hp == outside.max_hp and outside.stagger == 0, "outside plant radius")
	check(r.patrol.any(func(e): return e.stagger >= 2), "stagger survivor")
	var caught = bloom.caught
	var drop = s.pickups.back()
	check(drop.kind == "cell" and w.field.pickup_nodes.has(drop.id), "trap kill produces visible drop")
	s.pos = drop.pos
	tick(2)
	check(not w.field.pickup_nodes.has(drop.id), "trap loot can be collected")
	tick(16)
	check(not bloom.pulse.visible and bloom.caught == caught, "single burst")
	s.pos = r.ports[1]
	tick(10)
	if await wait_for("field"):
		w.sim.pos = w.reserve.ports[0]
		tick(10)
		if await wait_for("field"):
			check(w.reserve.sector == 0 and w.reserve.blooms[0].spent, "plant stays spent after two passes")


func switch_input():
	await fixture("Sr", 1)
	w.gear.equip(w, 1)
	var t = w.reserve.encounters[1]
	w.sim.pos = t.center + Vector2(0, 13)
	aim(t.objects[0].position)
	w.field.shoulder.reset()
	tick(8)
	check(t.preview.filter(func(o): return o.visible).size() == 3, "preview three affected lamps")
	var initial = t.bits
	w.field.keys = {w.field.KEY_MOUSE_FIRE: true}
	tick()
	var one = t.bits
	var shot = w.sim.last_shot
	tick(21)
	check(initial != one and one == t.bits and w.sim.last_shot > shot, "held automatic fire flips lamp once")
	var release = InputEventMouseButton.new()
	release.button_index = MOUSE_BUTTON_LEFT
	release.pressed = false
	w._input(release)
	fire_at(t, 0)
	check(t.bits == initial, "deliberate repeat click flips lamp again")


func paced_gates():
	# Include a half-second to look for the next target and turn. Exercise
	# each sector, starting from the entrance rather than the central marker.
	for pair in [["Sr", 0], ["Kr", 1], ["Nb", 2], ["Rb", 0], ["Mg", 1], ["Dy", 2]]:
		await fixture(pair[0], pair[1])
		var task = w.reserve.encounters[1]
		var s = w.sim
		s.pos = task.sites[0] + Vector2(0, 6)
		tick(8)
		var started = s.time
		var slack = 0.0
		for p in task.sites:
			tick(15)
			if task.kind == 5:
				walk(p, true, 1.65)
				slack = task.left
			else:
				if task.latch.visible:
					for n in 35:
						aim(task.latch.position)
						w.field.keys = {w.field.KEY_MOUSE_FIRE: true}
						tick()
						if not task.latch.visible:
							break
					w.field.keys = {}
					tick(15)
				walk(p, false, 3.4)
				s.yaw = s.pos.angle_to_point(p)
				w.field.keys = {KEY_W: true}
				w.field.dash_queued = true
				tick(6)
				w.field.keys = {}
				slack = task.left
		if task.kind == 5:
			tick(15)
			walk(task.center, true)
			slack = task.left
		print(
			"PACED ",
			pair,
			"   ",
			task.kind,
			"   elapsed ",
			snappedf(s.time - started, .1),
			"   time left ",
			snappedf(slack, .1),
			"   ",
			task.status(w)
		)
		check(task.done, "paced course with half-second turns " + str(pair))


func run():
	if not "--playtest-wilds" in OS.get_cmdline_user_args():
		quit(2)
		return
	main = load("res://scenes/main.tscn").instantiate()
	root.add_child(main)
	w = main.current
	await wait_for("camp")
	await map_and_trail()
	await pollen_chain()
	await watch_stones()
	await tracking_slip()
	await tide_test()
	await trap()
	await switch_input()
	await paced_gates()
	check(cam_ok, "third person only")
	main.queue_free()
	await process_frame
	OS.delay_msec(600)
	await process_frame
	print("DISCOVERY CHECKS ", checks, " failures ", faults)
	quit(int(faults > 0))
