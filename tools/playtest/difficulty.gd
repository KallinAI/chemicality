extends "res://tools/playtest/sanctuary.gd"
## Paired trials use fixed starting positions. All evasion, aim, firing,
## pauses, and retries use ordinary game actions. Times are simulation time.


func position_at(t, offset = 12.0):
	w.sim.pos = t.center + Vector2(0, offset)
	w.sim.yaw = -PI / 2
	w.field.shoulder.reset()
	tick(5)


func mirror_strip(dodge):
	await fixture("Sr", 1)
	var t = w.reserve.encounters[1]
	var s = w.sim
	position_at(t)
	var hp = s.hp
	solve_mirrors(t, 15)
	check(t.round_index == 1 and t.strike.mark != null, "lighting all mirrors commits a strip")
	check("Sidestep" in t.strike.cue(s.pos), "visible advice while inside")
	var when = t.strike.age
	tap_map_key()
	tick(90)
	check(w.mode == "map" and t.strike.age == when, "map freezes strike")
	tap_map_key()
	fire_at(t, 0)
	check(t.bits == 15 and t.marked_lights.all(func(o): return not o.visible), "no guessing through transition")
	if dodge:
		s.yaw = -PI / 2
		w.field.keys = {KEY_D: true}
		tick(25)
		w.field.keys = {}
		check(t.strike.cue(s.pos) == "", "no false alarm after sidestep")
	tick(65)
	check(not t.strike.mark and (hp - s.hp == (0 if dodge else 22)), "one hit or safe step")
	check(t.marked_lights.filter(func(o): return o.visible).size() == 2, "pair revealed after impact")
	print("STRIP ", "sidestep" if dodge else "hold", "  HP lost ", hp - s.hp)
	solve_mirrors(t, t.light_goal)
	check(t.done and t.warning.is_empty(), "finish removes pending follow-up")


func tree_wave(dodge):
	await fixture("Nb", 0)
	var t = w.reserve.encounters[2]
	var s = w.sim
	position_at(t)
	var hp = s.hp
	for n in 200:
		if t.strike.mark:
			break
		var i = t.sites.find(t.sites.max())
		if t.objects[i].visible:
			fire_at(t, i)
		else:
			tick()
	check(t.progress == 2 and t.strike.mark != null and t.green_spore >= 0, "wave and healing spore on second hit")
	check(t.strike.cue(s.pos) == "", "keep spore goal visible while wave is distant")
	var before = t.strike.origin
	var landing = t.strike.delay + s.pos.distance_to(before) / t.strike.speed
	tick(floori((landing - t.strike.age - .12) / DT))
	check("Dash" in t.strike.cue(s.pos), "wave teaches existing dodge")
	check(hp == s.hp and t.strike.mark != null, "no damage ahead of rim")
	if dodge:
		s.yaw = s.pos.angle_to_point(before)
		w.field.keys = {KEY_W: true}
		w.field.dash_queued = true
	tick(7)
	w.field.keys = {}
	tick(14)
	check(hp - s.hp == (0 if dodge else 20) and not t.strike.mark, "single impact on crossing")
	print("WAVE ", "dash" if dodge else "hold", "  HP lost ", hp - s.hp)
	t.strike.wave(w, t.center, t.stage)
	s.pos = t.center + Vector2(0, 34)
	tick()
	check(not t.strike.mark and not t.active, "leaving cancels attack")


func chase():
	await fixture("Sr", 1)
	var s = w.sim
	var t = w.reserve.encounters[0]
	position_at(t, 0)
	observe(t, 0)
	check(t.progress == 1 and t.left > 0 and t.destination(w) == t.sites[0], "watching reveals timed route")
	tick(ceili(t.left / DT) + 2)
	check(t.progress == 2 and t.bits == 1 and not t.done and not t.pads[0].visible, "missing den keeps the observation")
	for i in 250:
		if t.progress == 1:
			break
		s.yaw = s.pos.angle_to_point(t.actors[0].at)
		w.field.keys = {KEY_W: true}
		tick()
	w.field.keys = {}
	check(t.progress == 1 and t.left > 0, "rejoin without studying again")
	walk(t.sites[0], true, 1.5)
	tick(120)
	check(t.done, "second chase reaches den")


func echo():
	await fixture("Nb", 0)
	var t = w.reserve.encounters[1]
	position_at(t, 14)
	aim(t.objects[1].position)
	replay_stones(t)
	aim(t.objects[1].position)
	tick(220)
	check(t.round_index == 1 and t.echo_until == 0 and t.elapsed > t.show_until, "time to think before reverse")
	var pattern = t.pattern.duplicate()
	fire_at(t, pattern.back())
	check(t.progress == 1 and t.echo_until > t.elapsed, "reverse clock begins on first correct shot")
	tick(ceili((t.echo_until - t.elapsed) / DT) + 1)
	check(t.progress == 0 and t.round_index == 1 and t.pattern == pattern and t.show_until > t.elapsed, "repeat only reverse")
	replay_stones(t)
	check(t.done, "finish after timeout")


func rescue():
	w.journal.plots.Mg = 1
	await fixture("Mg", 1)
	var t = w.reserve.encounters[2]
	position_at(t, 8)
	w.trip.work[1] = 1
	w.sim.hp = 1
	t.strike.wave(w, t.center, t.stage)
	tick(90)
	check(w.mode == "lost" and w.ui.retry_area() and w.ui.suggested == "Mg", "rescue offers exact retry")
	check(Park.mask(w.journal, "Mg", 0) == 1 and Park.mask(w.journal, "Mg", 1) == 0, "keep banked work only")
	check(Park.next_sector(w.journal, "Mg") != 1, "ordinary recommendation would go elsewhere")
	click(w.ui.RESERVE_TRIP.get_center())
	if not await wait_for("camp"):
		return
	check(w.reserve.id == "Mg" and w.reserve.sector == 1, "retry lands in same area")
	w.enter()
	tick(5)
	check(w.reserve.trail.goal == w.reserve.points[2] and w.reserve.trail.route.size() > 1, "moths lead to failed clearing")
	check(w.sim.hp == w.sim.max_hp and w.trip.work.is_empty(), "new trip, healthy and empty")
	check(w.sim.cfg.kinds.crawler.spit.range[1] == 10, "reserve changes don't leak to base settings")


func run():
	if not "--playtest-wilds" in OS.get_cmdline_user_args():
		quit(2)
		return
	main = load("res://scenes/main.tscn").instantiate()
	root.add_child(main)
	w = main.current
	await wait_for("camp")
	for dodge in [false, true]:
		await mirror_strip(dodge)
		await tree_wave(dodge)
	await chase()
	await echo()
	await rescue()
	check(cam_ok, "third person throughout")
	main.queue_free()
	await process_frame
	OS.delay_msec(600)
	await process_frame
	print("DIFFICULTY CHECKS ", checks, " failures ", faults)
	quit(int(faults > 0))
