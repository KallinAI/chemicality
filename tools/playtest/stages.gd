extends "res://tools/playtest/crossing_routes.gd"
## State and integration checks. Timed runs live in crossing_routes.gd.
var temp := "user://test-crossing-%d.json" % OS.get_process_id()


func tap(key):
	var e = InputEventKey.new()
	e.keycode = key
	e.pressed = true
	w._input(e)
	e.pressed = false
	w._input(e)


func click(box):
	var e = InputEventMouseButton.new()
	e.position = box.get_center()
	e.button_index = MOUSE_BUTTON_LEFT
	e.pressed = true
	w._input(e)
	e.pressed = false
	w._input(e)


func tick(n = 1):
	for i in n:
		if w.mode != "field":
			break
		w.advance(DT)


func save_checks():
	var p = Profile.read(temp)
	check(p.found == [] and p.team == [] and p.cells == 0 and p.owned == [0], "new pilot")
	check(not p.train(0) and not p.equip(1), "cannot overspend")
	p.cells = 3000
	check(not p.train(3), "no training before first companion")
	for id in Profile.ARRIVALS:
		check(p.recruit(id), "recruit " + id)
		check(not p.recruit(id), "prevent duplicate " + id)
	check(p.team == ["Li"], "slots do not auto-unlock on discovery")
	for i in 6:
		p.clears = i
		p.fill()
		check(p.group(false).size() == (1 if i < 3 else 2), "ground slot progression")
		check(p.group(true).size() == (0 if i < 1 else (1 if i < 5 else 2)), "flight slot progression")
	check(not p.swap("Ti", "Li") and not p.swap("Li", "Ca"), "swap restrictions")
	check(p.swap("Ge", "Li") and p.swap("Ti", "Mg"), "swap both types")
	for i in 4:
		var bank = p.cells
		check(p.equip(i) and p.cells == bank - Profile.PRICES[i], "purchase")
		check(p.equip(i) and p.cells == bank - Profile.PRICES[i], "owned weapons switch for free")
	for i in Profile.MODULES.size():
		for rank in Profile.MODULES[i][3]:
			var cost = p.price(i)
			var bank = p.cells
			check(p.train(i) and p.cells == bank - cost, "module %d rank %d" % [i, rank])
		check(not p.train(i), "cap %d" % i)
	var loaded = Profile.read(temp)
	for key in ["found", "team", "owned", "gun", "clears", "cells", "levels"]:
		check(loaded.get(key) == p.get(key), "saved " + key)
	var f = FileAccess.open(temp, FileAccess.WRITE)
	f.store_string(
		JSON.stringify(
			{
				"found": ["unknown", "Li", "Li", "Ca", "Mg", "Ne", "Ti", "Pu"],
				"team": ["unknown", "Li", "Ca", "Mg", "Ti", "Ne", "Pu"],
				"clears": 5,
				"levels": [100, -7],
				"gun": -2,
				"cells": -500
			}
		)
	)
	f.close()
	loaded = Profile.read(temp)
	check(loaded.group(false) == ["Li", "Ca"] and loaded.group(true) == ["Mg", "Ti"], "defensive slot limits")
	check(loaded.cells == 0 and loaded.gun == 0 and loaded.levels.slice(0, 2) == [4, 0], "invalid ranks, gun and money")
	DirAccess.remove_absolute(ProjectSettings.globalize_path(temp))


func session():
	var ui = w.ui
	var p = w.profile
	p.path = temp
	check(w.mode == "start" and p.team.is_empty(), "solo load")
	click(ui.PLAY)
	tick(2)
	check(w.sim.companion.is_empty() and w.sim.support.is_empty() and w.squad.fighters.is_empty(), "no hidden starter")
	check(w.mode == "field" and w.field._showing_pilot() and not w.field.hud.visible, "third person with clean HUD")
	check(not w.tracer.visible, "no shot on entry")
	w.field.keys = {-MOUSE_BUTTON_LEFT: true}
	tick(2)
	check(w.tracer.visible and w.tracer.stamp == w.sim.last_shot, "shot follows the weapon clock")
	w.field.keys.clear()
	var t = w.sim.time
	tap(KEY_ESCAPE)
	w.advance(1.0)
	check(w.mode == "map" and w.sim.time == t, "Esc pauses immediately")
	check(w.tracer.visible, "pause freezes the shot")
	tap(KEY_ESCAPE)
	check(w.mode == "field", "Esc closes")
	tick(20)
	check(not w.tracer.visible, "shot fades after resuming")
	tap(KEY_M)
	tap(KEY_M)
	check(w.mode == "field", "M toggles")
	w.field.keys = {KEY_W: true}
	tick(46)
	check(w.sim.velocity.length() <= 6.71 and w.sim.velocity.length() > 6 and w.field.pilot.running > .8, "grounded run")
	tick(20)
	check(w.squad.waiting.is_empty() and p.found == ["Li"] and w.squad.fighters.size() == 1, "first field recruit")
	check(Profile.read(temp).found == ["Li"], "immediate save")
	w.sim.cells = 22
	w.sim._hurt(500, w.sim.pos + Vector2(0, 1))
	tick()
	await ready()
	check(w.mode == "lost" and p.cells == 0 and p.clears == 0, "death replays only this stage and drops loose cells")
	check(w.squad.waiting.is_empty() and p.team == ["Li"], "no duplicate on retry")
	click(ui.PLAY)
	tick(3)
	check(w.squad.fighters.size() == 1, "recruited companion returns")
	w.sim.cells = 42
	w.sim.pos = w.course.goal
	tick(4)
	await ready()
	check(w.mode == "shop" and p.cells == 97 and p.clears == 1, "gate clears even with living enemies")
	w.finish()
	check(p.cells == 97 and Profile.read(temp).clears == 1, "one payout, saved immediately")
	click(ui.tab_rect(1))
	click(ui.card(1))
	check(p.cells == 27 and p.gun == 1 and p.owned == [0, 1], "weapon tab")
	click(ui.card(2))
	check(p.cells == 27 and p.gun == 1, "unaffordable offer changes nothing")
	click(ui.NEXT)
	tick(2)
	check(w.gear.gun == 1 and w.sim.cfg.pistol.has("arc_range"), "coil equipped in field")
	w.sim.pos = w.squad.waiting[0].at
	tick()
	check(p.team == ["Li", "Mg"] and w.squad.fighters.size() == 2, "first flyer joins, not granted by slot")
	tap(KEY_ESCAPE)
	click(ui.RESTART)
	check(w.mode == "map" and ui.confirm, "restart confirmation")
	click(ui.RESTART)
	await ready()
	check(w.mode == "lost" and p.cells == 27 and w.squad.waiting.is_empty(), "restart preserves equipment and discoveries")
	click(ui.REOPEN)
	check(w.mode == "shop" and p.clears == 1, "reopen without another payout")
	p.path = ""
	DirAccess.remove_absolute(ProjectSettings.globalize_path(temp))


func team():
	var p = Profile.read("")
	p.clears = 5
	p.cells = 500
	for id in Profile.ARRIVALS:
		p.recruit(id)
	w.profile = p
	w.retry = false
	w.prepare()
	await ready()
	var ui = w.ui
	click(ui.tab_rect(2))
	click(ui.pet_rect(4))
	click(ui.pet_rect(0))
	click(ui.pet_rect(5))
	click(ui.pet_rect(1))
	check(p.team == ["Ge", "Ti", "Ca", "Ne"], "bench swaps replace only the selected fighter")
	click(ui.tab_rect(0))
	for i in 6:
		click(ui.card(i))
	check(p.levels == [1, 1, 1, 1, 1, 1], "all shop modules")
	click(ui.NEXT)
	tick(180)
	check(w.squad.waiting.is_empty() and w.squad.fighters.size() == 4, "four equipped, nobody roaming")
	check(
		(
			w.sim.max_hp == 125
			and is_equal_approx(w.sim.cfg.pistol.damage, 16.52)
			and is_equal_approx(w.sim.cfg.pistol.heat_per_shot, .085)
		),
		"purchased armor, barrel and heat"
	)
	check(is_equal_approx(w.sim.cfg.player.dash.cooldown, 1.144), "dash upgrade")
	for pet in w.squad.fighters:
		var above = pet.actor.position.y - w.level.floor_height(pet.at)
		check(above > 1.55 and above < 2.05 if pet.air else absf(above) < .01, "formation altitude " + pet.id)
		check(w.level.is_open(w.level.cell_at(pet.at)), "walkable formation")
		if pet.air:
			var shadow = pet.actor.shadow.global_position
			check(shadow.distance_to(w.level.on_floor(pet.at)) < .05, "grounded shadow " + pet.id)
	var foe = w.sim.enemies[0]
	var blocked = Vector2.INF
	for j in range(9):
		for i in range(16):
			var q = w.sim.pos + Vector2.from_angle(i * PI / 8) * (j + 9)
			if w.level.is_open(w.level.cell_at(q)) and not w.level.line_of_sight(w.squad.fighters[0].at, q):
				blocked = q
				break
		if blocked.is_finite():
			break
	if blocked.is_finite():
		foe.pos = blocked
		foe.awake = true
		w.squad.shoot(w, w.squad.fighters[0])
		check(w.squad.fighters[0].shots == 0, "terrain blocks attacks")
	foe.pos = w.sim.pos + w.sim.forward() * 6
	foe.awake = true
	foe.hp = 400
	foe.max_hp = 400
	tick(9)
	check(w.squad.fighters.all(func(f): return f.shots > 0) and foe.hp < 360, "all four auto-fire and damage")
	w.sim.abandon()
	tick()
	await ready()


func routes():
	var previous = 0
	for i in 8:
		await fixture(i)
		var c = w.course
		var level = w.level
		var dist = c.distance[level.start.y * c.size + level.start.x]
		check(dist > previous, "increasing shortest crossing " + str(i))
		previous = dist
		check(w.sim.exit_pos() == c.goal and w.sim.pos == c.start, "opposite gates " + str(i))
		var gate = w.field.world.get_node_or_null("CrossingGate")
		check(gate and gate.position.is_equal_approx(level.on_floor(c.goal)), "gate at exit " + str(i))
		check(w.field.beacon_ring == null, "no duplicate extraction beacon")
		check(w.field.world_view.anisotropic_filtering_level >= Viewport.ANISOTROPY_8X, "terrain filtering")
		for pt in c.path + c.encounters.values() + c.crates + c.meds:
			var cell = level.cell_at(pt)
			check(c.distance[cell.y * c.size + cell.x] >= 0, "reachable " + str([i, pt]))
		for pet in w.squad.waiting:
			check(pet.id not in w.profile.found, "known creature suppressed")
		for e in w.sim.enemies:
			check(level.is_open(level.cell_at(e.pos)), "valid enemy spawn")
		w.enter()
		tick(3)
		w.sim.pos = c.goal
		tick(3)
		await ready()
		check(w.mode == "shop" and w.profile.clears == i + 1 and w.course.number == (i + 1) % 8, "advance " + str(i))
	check(w.course.lap == 1 and w.fresh_clear, "last stage starts a fresh circuit")


func run():
	save_checks()
	await setup()
	await session()
	await team()
	await routes()
	await stop()
