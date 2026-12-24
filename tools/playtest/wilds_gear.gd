extends "res://tools/playtest/sanctuary.gd"
## Isolated checks for field pickups, saves, weapon behavior and all four loadouts.


func find_and_bank():
	w.journal.shelf[A.STAPLES[0]] = 1
	await fixture("Mg", 0)
	var stand = w.gear.cases[0]
	check(stand.guards.is_empty() and stand.index == 1, "first stand grants Storm Coil")
	walk(stand.at)
	check(w.gear.gun == 1 and w.trip.found == [1] and w.journal.weapons == [0], "walk to equip before banking")
	var before = w.sim.time
	w.sim.pistol_heat = .52
	tap_map_key()
	click(w.ui.board.LOADOUT.get_center())
	check(w.gear.gun == 0 and w.journal.weapons == [0], "switch back without committing found weapon")
	click(w.ui.board.LOADOUT.get_center())
	check(w.gear.gun == 1 and w.journal.weapon == 0, "re-equip find provisionally")
	check(w.sim.time == before and w.sim.pistol_heat == .52, "changing guns preserves heat and clock")
	tap_map_key()
	w.sim.pos = w.reserve.ports[1]
	tick(9)
	if not await wait_for("field"):
		return
	check(w.gear.gun == 1 and w.sim.cfg.pistol.has("arc_share"), "weapon carries through a pass")
	w.sim.abandon()
	tick()
	check(w.journal.weapon == 0 and w.journal.weapons == [0], "retreat loses unbanked gun")
	await fixture("Mg", 0)
	var locked = w.gear.cases[1]
	w.sim.pos = locked.at
	tick()
	check(w.gear.gun == 0 and locked.locked, "guarded stand requires a fight")
	w.sim.pos = locked.at + Vector2(0, 8)
	hold_position()
	walk(locked.at)
	check(w.trip.found.has(2) and w.gear.gun == 2, "clearing guard unlocks rifle")
	walk(w.reserve.shelter + Vector2(3.4, 1))
	walk(w.home())
	tick(45)
	check(w.mode == "home" and w.journal.weapons.size() == 3 and w.journal.weapon == 1, "safe return keeps both weapons")
	var file = OS.get_cache_dir().path_join("chemicality-gear-%d.json" % OS.get_process_id())
	check(Book.write(w.journal, file), "write test journal")
	w.journal = Book.read(file, "")
	DirAccess.remove_absolute(file)
	check(w.journal.weapons == [0, 1, 2] and w.journal.weapon == 1, "owned and equipped weapons survive reload")
	w.camp(0, "Mg", 0)
	await wait_for("camp")
	click(Vector2(131, 232))
	check(w.gear.gun == 2 and w.trip.weapon == 2 and w.gear.cases.is_empty(), "switch stored weapons at camp")
	w.enter()
	tick()
	check(w.sim.cfg.pistol.weak_mult == 3.3, "camp choice changes shots")


func live_rounds():
	var s = w.sim
	s.pos = w.reserve.points[1]
	var origin = s.pos
	var main_target = s._spawn("brute", origin + Vector2(0, -4), false)
	main_target.hp = 1000
	main_target.max_hp = 1000
	var secondary = s._spawn("crawler", origin + Vector2(3, -5), false)
	secondary.hp = 1000
	for gun in 4:
		w.gear.equip(w, gun)
		var before = main_target.hp
		var other = secondary.hp
		aim(w.level.on_floor(main_target.pos, s.aim_height(main_target, .7)))
		s._fire_pistol(s.trace_shot())
		print("WEAPON ", w.gear.NAMES[gun], " primary ", before - main_target.hp, " secondary ", other - secondary.hp)
		check(main_target.hp < before, "live shot connects")
		if gun == 1:
			check(secondary.hp < other, "chain hit")
		if gun == 2:
			check(before - main_target.hp > 100, "rifle rewards precise hit")
		if gun == 3:
			check(s.pellet_ends.size() == 6 and before - main_target.hp > 60, "scattergun pattern at four meters")
	check(w.game.scavenge.pistol.damage == 14, "stock profile unchanged")
	s.abandon()
	tick()


func run():
	if not "--playtest-wilds" in OS.get_cmdline_user_args():
		quit(2)
		return
	main = load("res://scenes/main.tscn").instantiate()
	root.add_child(main)
	w = main.current
	await wait_for("camp")
	await find_and_bank()
	if w.mode == "field":
		live_rounds()
	for gun in 4:
		w.journal = Book.blank()
		w.journal.weapons = [0, 1, 2, 3]
		w.journal.weapon = gun
		w.journal.plots.Mg = 3
		tested.clear()
		print("LOADOUT ", gun)
		await encounters()
		check(w.gear.gun == gun, "same loadout throughout challenge tests")
	check(cam_ok, "third-person view")
	main.queue_free()
	await process_frame
	OS.delay_msec(650)
	await process_frame
	print("GEAR CHECKS ", checks, " failures ", faults)
	quit(int(faults > 0))
