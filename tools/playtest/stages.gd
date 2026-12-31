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
	click(Rect2(543, 320, 73, 24))
	check(w.mode == "start" and not w.has_method("story"), "no campaign on the start screen")
	click(ui.PLAY)
	tick(2)
	check(w.squad.fighters.is_empty(), "no hidden starter")
	check(w.mode == "field" and w.field._showing_pilot(), "third person with clean HUD")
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
	click(Rect2(543, 320, 73, 24))
	check(w.mode == "lost" and w.squad.waiting.is_empty() and p.team == ["Li"], "retry stays in Crossing")
	click(ui.PLAY)
	tick(3)
	check(w.squad.fighters.size() == 1, "recruited companion returns")
	w.sim.cells = 42
	w.sim.pos = w.course.goal
	tick(4)
	await ready()
	click(Rect2(24, 332, 184, 20))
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
	click(ui.pet_rect(2))
	click(ui.pet_rect(0))
	click(ui.group_rect(1))
	click(ui.pet_rect(2))
	click(ui.pet_rect(0))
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


func combat():
	await fixture(0)
	w.enter()
	var s = w.sim
	var field = w.field
	s.enemies.clear()
	w.course.packs.clear()
	var foe = s._spawn("titan", s.pos, false)
	foe.height = 3.0
	# Change depth as a close enemy passes through the sight line. Neither
	# the lens nor the reticle should track it, even mid-zoom.
	var view = field.camera.global_basis
	for zoom in [0.0, .5, 1.0]:
		field.aim_zoom = zoom
		for d in [20.0, 2.0, 15.0, 7.0]:
			var point = s.sight_origin() + s.reticle_direction() * (d + s.shoulder_offset.z)
			foe.pos = Vector2(point.x, point.z)
			field._present_camera(DT)
			check(view.is_equal_approx(field.camera.global_basis), "steady camera at %s m zoom %s" % [d, zoom])
			check(field.reticle == field.CROSSHAIR and field._project(point).distance_to(field.reticle) < .1, "center sight")
			var mark = s.trace_shot()
			if d > s.weapon_range.y:
				check(mark.target.is_empty() and mark.surface == "range", "no sniper pistol")
			else:
				check(mark.target == foe, "center shot hits at %s m" % d)
	# Cover between the pilot and the target still stops the shot.
	var terrain = s.static_impact
	s.static_impact = func(origin, _dir, limit): return minf(limit, 1) if origin.is_equal_approx(s.eye_position()) else limit
	check(s.trace_shot().target.is_empty(), "no shooting around cover")
	var home = s.shoulder_offset
	for i in 6:
		field._present_camera(DT)
		check(view.is_equal_approx(field.camera.global_basis), "cover cannot rotate the view")
	check(s.shoulder_offset.distance_to(home) > .5, "cover really moved the lens")
	s.static_impact = terrain
	for i in 20:
		field._present_camera(DT)
		check(view.is_equal_approx(field.camera.global_basis), "camera returns without steering")
	field.shoulder.reset()
	field._present_camera(DT)
	var full = s.trace_shot()
	var hp = foe.hp
	s._hit(full, s.eye_position(), s.cfg.pistol, s.Strike.PISTOL)
	check(is_equal_approx(hp - foe.hp, s.cfg.pistol.damage), "full damage up close")
	var far = s.sight_origin() + s.reticle_direction() * 18
	foe.pos = Vector2(far.x, far.z)
	hp = foe.hp
	s._hit(s.trace_shot(), s.eye_position(), s.cfg.pistol, s.Strike.PISTOL)
	check(hp - foe.hp > 0 and hp - foe.hp < s.cfg.pistol.damage, "power falls with distance")
	field.aim_zoom = 0.0
	field.keys = {MOUSE_BUTTON_RIGHT: true}
	tick(4)
	check(is_equal_approx(field.camera.fov, 44) and field.aim_zoom == 1, "lens settles with zoom")
	field.keys.clear()
	tick(4)
	check(is_equal_approx(field.camera.fov, field.BASE_FOV), "zoom release")
	s.pistol_heat = 1
	s.overheated = true
	s.dash()
	check(s.counters.charged_until == 0, "empty dash has no reward")
	s._hurt(20, foe.pos)
	check(s.hp == s.max_hp and not s.overheated and s.counters.charged_until > s.time, "timed dodge cools and charges")
	foe.pos = s.pos + s.forward() * 7
	var other = s._spawn("brute", foe.pos + Vector2(2, 0), true)
	w.gear.equip(w, 3)
	s.weapon_range = w.RANGES[3]
	s.events.clear()
	s._fire_pistol(s.trace_shot())
	check(s.counters.charged_until == 0 and other.hp < other.max_hp, "counter jumps to a second enemy")
	check(s.events.filter(func(ev): return ev.type == "arc").size() == 1, "only the center pellet chains")
	var slug = s.sight_origin() + s.reticle_direction() * 5
	var at = Vector2(slug.x, slug.z)
	s.projectiles = [{"pos": at, "launch_height": slug.y - w.level.floor_height(at)}]
	s._fire_pistol(s.trace_shot())
	check(s.projectiles.is_empty() and s.detonations.size() == 1, "intercept at reticle")
	# Relative motion puts the projectile on opposite sides of the pilot,
	# outside hit radius at both ends of one low-FPS frame.
	s.walk_delta = Vector2(.8, 0)
	s.counters.dodge_paid = false
	s.projectiles = [{"pos": s.pos, "vel": Vector2(-16, 0), "damage": 10}]
	s._update_projectiles(.05)
	check(s.counters.dodge_paid and s.hp == s.max_hp, "fast crossing dodge")
	s.projectiles.clear()
	field.aim_zoom = 1.0
	field.keys = {MOUSE_BUTTON_RIGHT: true}
	tick()
	check(s.dash_time > 0.0 and is_equal_approx(field.camera.fov, 44), "dash holds aim while zoomed")
	s.abandon()
	tick()
	await ready()


func terrain_combat():
	await fixture(0)
	w.enter()
	var s = w.sim
	var c = w.course
	var flower = c.flowers[0]
	var pack = c.packs[3]
	var inside = pack.filter(func(e): return e.pos.distance_to(flower.at) < flower.RADIUS)
	check(inside.size() == 1 and inside[0].kind == "crawler", "first bloom covers only one gunner")
	var bend = c.path[4]
	s.pos = bend.move_toward(c.path[3], 14)
	s.yaw = s.pos.angle_to_point(flower.at)
	s.pitch = asin(s.eye_position().direction_to(flower.head.position).y)
	w.field.shoulder.reset()
	w.field._present_camera(DT)
	flower.step(w, DT)
	check(flower.aimed, "bloom is shootable from the approaching trail")
	pack[2].pos = flower.at + Vector2(2, 0)
	w.field.keys = {-MOUSE_BUTTON_LEFT: true}
	tick()
	w.field.keys.clear()
	check(flower.spent and flower.caught == 2 and pack[2].stagger > 0, "timed shot catches hunter and gunner")

	var lane = c.Strike.new()
	s.pos = c.start
	var dir = c.start.direction_to(c.path[1])
	lane.lane(w, c.start + dir * 10, s.pos, 1)
	var victim = s._spawn("brute", s.pos + dir * 4, true)
	var flier = s._spawn("shardwing", s.pos + dir * 6, true)
	var bystander = s._spawn("crawler", victim.pos + dir.orthogonal() * 5, true)
	var hp = s.hp
	s.pos += dir.orthogonal() * 5
	lane.step(w, lane.delay + .01)
	check(s.hp == hp and victim.hp < victim.max_hp, "sidestep a ridge gun and lure an enemy onto its strip")
	check(flier.hp == flier.max_hp and bystander.hp == bystander.max_hp, "flying and clear enemies escape the strip")
	var left = victim.hp
	lane.step(w, DT)
	check(left == victim.hp, "one hit per blast")
	s.abandon()
	tick()
	await ready()


func routes():
	var previous = 0
	for i in Profile.STAGES:
		await fixture(i)
		var c = w.course
		var level = w.level
		var dist = c.distance[level.start.y * c.size + level.start.x]
		check(c.PACKS[i].size() == c.path.size() - 2, "pack per bend")
		check(dist * level.cell_size >= [230, 330, 380, 480, 600, 730, 860, 970, 830, 930, 920, 990, 900, 890, 1000, 1050][i], "no straight shortcut %d (%d m)" % [i + 1, dist * level.cell_size])
		if i < 8:
			check(dist > previous, "increasing shortest crossing " + str(i))
		check(c.encounters.has(Profile.ARRIVALS[i]), "new encounter " + str(i))
		# A local chase must stop early, and a later pursuer may need to
		# continue the very same search farther around another bend.
		for bend in [-2, -3, 0]:
			var cell = level.cell_at(c.path[bend])
			check(w.sim._downhill(c.path[bend], level.exit) == level.downhill(cell, c.distance), "shared pursuit " + str(bend))
			if bend == -2:
				check(w.sim._flow.head < w.sim._flow.tail, "local search leaves a frontier")
		check(w.sim._distances_from(level.exit) == c.distance, "resumed search matches the complete map")
		previous = dist
		check(w.sim.exit_pos() == c.goal and w.sim.pos == c.start, "opposite gates " + str(i))
		var gate = w.field.world.get_node_or_null("CrossingGate")
		check(gate and gate.position.is_equal_approx(level.on_floor(c.goal)), "gate at exit " + str(i))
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
		check(w.mode == "shop" and w.profile.clears == i + 1 and w.course.number == (i + 1) % Profile.STAGES, "advance " + str(i))
	check(w.course.lap == 1 and w.fresh_clear, "last stage starts a fresh circuit")
	for pack in w.course.packs:
		var gunners = pack.filter(func(e): return e.kind == "crawler")
		check(gunners.size() <= 2, "later circuits only fill the two firing positions")
		if gunners.size() == 2:
			check(gunners[0].pos.distance_to(gunners[1].pos) > 4, "gunners cover different sides of the bend")


func circuit_checks():
	# Exercise the grid and combatant layout of every route orientation
	# without baking 48 additional sets of terrain and material effects.
	var Course = load("res://scripts/stages/course.gd")
	var Sim = load("res://scripts/scavenge/sim.gd")
	var game = root.get_node("Game")
	var p = Profile.read("")
	check(Profile.ARRIVALS.size() == Profile.STAGES and Course.NAMES.size() == Profile.STAGES, "complete stage list")
	for lap in range(1, 4):
		for i in Profile.STAGES:
			p.clears = lap * Profile.STAGES + i
			var c = Course.new(p)
			var repeat = Course.new(p)
			check(c.path == repeat.path and c.lineups == repeat.lineups, "consistent retry")
			check(c.path.size() == c.lineups.size() + 2 and c.start.y > c.goal.y, "remixed path still leads north")
			var cfg = game.scavenge.merged({"map_size": c.size, "sight": 23})
			var sim = Sim.new(cfg, 101, c.REGIONS[i])
			var level = sim.level
			c.sculpt({"level": level, "sim": sim})
			for at in c.path + c.crates + c.meds + c.encounters.values():
				var cell = level.cell_at(at)
				check(level.is_open(cell) and c.distance[cell.y * c.size + cell.x] >= 0, "blocked point %s" % [str([p.clears, at])])
			for pack in c.packs:
				check(pack.filter(func(e): return e.kind == "crawler").size() <= 2, "at most two firing positions")
			check(c.lineups != c.PACKS[i], "later circuits change the order of packs")


func run():
	save_checks()
	circuit_checks()
	await setup()
	await session()
	await team()
	await combat()
	await terrain_combat()
	await routes()
	await stop()
