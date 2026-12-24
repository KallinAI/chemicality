extends SceneTree
## Drive ordinary field inputs. Record deaths as well as clears. Without
## --series these are isolated balance probes with approximate shop loadouts.
const Profile = preload("res://scripts/stages/progress.gd")
const Driver = preload("res://scripts/dev/scavenge_bot.gd")
const DT = 1.0 / 30
var main
var w
var driver
var faults = 0
var checks = 0
var style = "aim"
var series = false
var aimed = -1
var noticed = 0.0
var damage = 0.0
var slower = false


func _initialize():
	call_deferred("run")


func check(ok, reason):
	checks += 1
	if not ok:
		faults += 1
		print("FAIL ", reason)


func ready():
	for frame in 1000:
		if w.mode not in ["loading", "field", "map"]:
			return
		await process_frame
	check(false, "load stalled " + w.mode)


func setup():
	main = load("res://scenes/main.tscn").instantiate()
	root.add_child(main)
	w = main.current
	await ready()


func stop():
	main.queue_free()
	await process_frame
	await process_frame
	print("CROSSING CHECKS ", checks, " failures ", faults)
	quit(1 if faults else 0)


func fixture(n):
	w.profile = Profile.read("")
	var p = w.profile
	p.clears = n
	if style != "solo":
		for previous in n:
			p.recruit(Profile.ARRIVALS[previous])
		p.cells = [0, 60, 148, 232, 345, 455, 588, 715][n]
		spend(p)
	w.retry = false
	w.prepare()
	await ready()


func spend(p):
	for upgrade in [1, 0, 3, 1, 0, 4, 3, 2, 1, 5, 4, 0, 3, 1, 0]:
		if not p.train(upgrade):
			break


func steer(goal):
	var s = w.sim
	var go = s.pos.direction_to(driver._next_waypoint(goal))
	var target = {}
	var nearest = 22.0
	var shoot = false
	var dash = false
	if style == "aim":
		for e in s.enemies:
			var d = e.pos.distance_to(s.pos)
			if d < nearest and (e.awake or d < 17) and w.level.line_of_sight(s.pos, e.pos):
				target = e
				nearest = d
	if not target.is_empty():
		if target.id != aimed:
			aimed = target.id
			noticed = s.time
		var where = target.pos
		var h = w.level.on_floor(where, s.aim_height(target, .56 if slower else .61)) - s.eye_position()
		s.yaw = rotate_toward(
			s.yaw, s.pos.angle_to_point(where) + (.048 if slower else .013) * sin(8.0 * s.time), (4.4 if slower else 6.0) * DT
		)
		s.pitch = move_toward(s.pitch, atan2(h.y, nearest), 3.0 * DT)
		shoot = s.time - noticed > (.35 if slower else .23)
		var retreat = s.pos.direction_to(where)
		go = retreat.orthogonal() * (.8 if fmod(s.time, 2.8) < 1.4 else -.8)
		if nearest < 6:
			go -= retreat
		elif nearest > 12:
			go += retreat * .6
		var evade = driver._evade()
		if evade.way != Vector2.ZERO:
			go = evade.way
			dash = evade.dash
	else:
		s.yaw = go.angle()
		s.pitch = -.09
		shoot = style == "hold"
	if style == "aim":
		for trap in w.course.strikes:
			var strike = trap.attack
			if not strike.mark:
				continue
			if strike.speed > 0:
				var eta = strike.delay + strike.origin.distance_to(s.pos) / strike.speed - strike.age
				if eta > 0 and eta < .15:
					dash = true
			elif strike.in_lane(s.pos) and strike.age > .3:
				var side = strike.axis.orthogonal()
				go = side if (s.pos - strike.origin).dot(side) > 0 else -side
	var dir = driver._local(go.normalized())
	w.field.keys = {KEY_W: dir.y > .35, KEY_S: dir.y < -.35, KEY_A: dir.x < -.35, KEY_D: dir.x > .35, -1: shoot}
	w.field.dash_queued = dash and s.dash_ready <= 0
	var before = s.hp
	w.advance(DT)
	damage += maxf(0, before - s.hp)


func drive():
	var s = w.sim
	var c = w.course
	var squad = w.squad
	var stamp = w.profile.clears
	var way = c.path.slice(1)
	if style == "cut":
		way = [c.goal]
	elif style == "aim" and not c.encounters.is_empty():
		var at = c.encounters.values()[0]
		for j in range(1, c.path.size()):
			if at.distance_to(Geometry2D.get_closest_point_to_segment(at, c.path[j - 1], c.path[j])) < 7:
				way.insert(j - 1, at)
				break
	var i = 0
	print("MAP ", stamp + 1, " distance ", c.distance[w.level.start.y * c.size + w.level.start.x] * 2, "m")
	damage = 0
	aimed = -1
	driver = Driver.new(s, false)
	w.enter()
	for frame in 5400:
		if w.mode != "field":
			break
		if i < way.size() - 1 and s.pos.distance_to(way[i]) < 2.4:
			i += 1
		steer(way[i])
	print(
		"ROUTE ",
		style,
		" ",
		stamp + 1,
		" ",
		s.state,
		" ",
		snappedf(s.time, .1),
		"s damage ",
		roundi(damage),
		" HP ",
		roundi(s.hp),
		" kills ",
		s.kills,
		" cells ",
		s.cells,
		" location ",
		s.pos,
		" target ",
		way[i],
		" squad ",
		squad.fighters.map(func(f): return f.id + ":" + str(f.shots))
	)
	check(s.state != "playing", "route stalled " + str(stamp))
	if s.state == "playing":
		s.abandon()
		w.advance(DT)
	await ready()
	return s.state == "extracted"


func run():
	await setup()
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("style="):
			style = arg.trim_prefix("style=")
		series = series or arg == "--series"
		slower = slower or arg == "--slower"
	for n in Profile.STAGES:
		if not series:
			await fixture(n)
		var passed = await drive()
		if series:
			check(passed, "series stopped on " + str(n + 1))
			if not passed:
				break
			var p = w.profile
			for k in [[1], [0], [3], [1], [0, 4], [3, 0], [0, 1, 2], []][n]:
				p.train(k)
	await stop()
