extends RefCounted
## Survey a habitat before the terrain builder starts. All collisions, paths, spawns and the pause map share this grid.
const A = preload("res://scripts/wilds/atlas.gd")
const HOME = A.HOME
const NEST = A.NEST
const TRAILS = A.TRAILS
var w
var level
var sim


static func build(gameplay) -> void:
	var builder = new()
	builder.w = gameplay
	builder.level = gameplay.level
	builder.sim = gameplay.sim
	builder.survey()


func survey() -> void:
	level.grid.fill(0)
	level.rooms.clear()
	level.packs.clear()
	level.pickups.clear()
	level.lander_cells.clear()
	level.hull_edges.clear()
	level.lander_at = Vector2.INF
	level.grade_axis = Vector2.DOWN
	level.grade_offset = 10
	level.start = Vector2i(30, 48)
	level.exit = level.cell_at(HOME)
	sim.pos = level.center_of(level.start)
	sim.yaw = -PI * 0.5
	sim.pitch = -0.075
	sim.enemies.clear()
	sim.relays.clear()
	sim.pickups.clear()
	if w.reserve:
		w.reserve.build(self)
	else:
		match w.zone:
			A.VALE:
				vale()
			A.FEN:
				fen()
			A.BASIN:
				basin()
			A.SHELF:
				shelf()
		for i in 2:
			path([A.PORTS[w.zone][i], A.INLETS[w.zone][i]], 4.0)
	level.place_lander(sim.forward())
	for e in sim.enemies.duplicate():
		if w.recalled.dead.has(e.id) or (e == w.titan and w.recalled.has("horn_at")):
			e.hp = 0
			sim.enemies.erase(e)
		elif w.recalled.health.has(e.id):
			e.hp = w.recalled.health[e.id]
	for kit in sim.pickups.duplicate():
		if w.recalled.picked.has(kit.pos):
			sim.pickups.erase(kit)
		else:
			w.recalled.picked.append(kit.pos)
	var img = Image.create(level.size, level.size, false, Image.FORMAT_RGBA8)
	img.fill(Color.TRANSPARENT)
	for y in level.size:
		for x in level.size:
			if level.is_open(Vector2i(x, y)):
				img.set_pixel(x, y, Color("#172532").lerp(A.COLORS[w.zone], 0.25 + 0.08 * sin(y * 0.32)))
	w.map_image = ImageTexture.create_from_image(img)


func vale() -> void:
	# A ring of three habitats. Each can be approached from either side.
	for basin in [
		[61, 98, 15, 15],
		[60, 80, 22, 15],
		[25, 64, 14, 16],
		[22, 48, 13, 13],
		[40, 25, 13, 12],
		[61, 20, 17, 12],
		[62, 55, 16, 14],
		[93, 65, 14, 11],
		[97, 43, 15, 15],
		[103, 24, 11, 11]
	]:
		var p = Vector2(basin[0], basin[1])
		oasis(p, Vector2(basin[2], basin[3]))
		level.rooms.append(Rect2i(level.cell_at(p) - Vector2i(4, 4), Vector2i(9, 9)))
	for points in TRAILS:
		path(points, 5.0)
	path([Vector2(61, 95), Vector2(72, 79), Vector2(89, 68), Vector2(96, 52), NEST], 6.0)
	path(
		[
			Vector2(92, 69),
			Vector2(108, 61),
			Vector2(110, 43),
			Vector2(99, 26),
			Vector2(79, 19),
			Vector2(59, 20),
			Vector2(42, 24)
		],
		4.7
	)
	path([Vector2(61, 77), Vector2(73, 63), Vector2(63, 51), Vector2(58, 38), Vector2(63, 19)], 5.2)
	path([Vector2(47, 59), Vector2(61, 51), Vector2(80, 43), NEST], 4.6)
	path([Vector2(69, 55), Vector2(82, 62), Vector2(92, 66)], 4.0)
	for hole in [
		[41, 68, 4, 4],
		[61, 66, 4, 5],
		[70, 78, 3, 4],
		[93, 54, 4, 3],
		[99, 34, 4, 3],
		[83, 48, 3, 2],
		[95, 67, 3, 2],
		[27, 49, 2, 2],
		[52, 22, 3, 3],
		[66, 53, 3, 4],
		[33, 26, 3, 3],
		[48, 89, 3, 3]
	]:
		oasis(Vector2(hole[0], hole[1]), Vector2(hole[2], hole[3]), 0)
	if w.restored:
		path([Vector2(45, 33), Vector2(50, 46), Vector2(54, 55)], 4.5)
	# A lone creature can be skirted. Gunfire alerts its family.
	w.pack(["crawler", "skitter", "skitter"], [Vector2(58, 51), Vector2(57, 48), Vector2(60, 49)])
	w.pack(["brute", "crawler"], [Vector2(75, 18), Vector2(75, 21)])
	w.pack(["crawler", "skitter"], [Vector2(86, 65), Vector2(87, 68)])
	w.pack(["brute", "skitter", "crawler"], [Vector2(105, 25), Vector2(101, 22), Vector2(98, 23)])
	w.pack(["crawler", "skitter"], [Vector2(48, 16), Vector2(43, 15)])
	w.titan = sim._spawn("titan", Vector2(95, 45), false)
	w.titan.guardian = true
	w.titan.hp = 820
	w.titan.max_hp = w.titan.hp
	w.titan.damage = 36
	w.titan.speed = 3.65
	w.titan.charge = w.titan.charge.merged(
		{"range": [3.0, 23.0], "every": 3.1, "damage": 36.0, "speed": 19, "crash_stun": 2.4}, true
	)
	w.titan.slam = w.titan.slam.merged({"damage": 33.0, "windup": 0.78}, true)
	sim._add_pickup("medkit", Vector2(72, 66), 30)
	sim._add_pickup("medkit", Vector2(51, 26), 30)


func oasis(center: Vector2, radii: Vector2, value := 1) -> void:
	var low = ((center - radii * 1.1) * 0.5).floor()
	var high = ((center + radii * 1.1) * 0.5).ceil()
	for y in range(maxi(2, low.y), mini(level.size - 2, high.y + 1)):
		for x in range(maxi(2, low.x), mini(level.size - 2, high.x + 1)):
			var p = Vector2(x * 2 + 1, y * 2 + 1) - center
			if (p / radii).length() <= 1.0 + 0.043 * sin(p.angle() * 5.0 + center.x):
				level.grid[y * level.size + x] = value


func path(points: Array, width: float) -> void:
	for i in range(1, points.size()):
		var p: Vector2 = points[i - 1]
		while p.distance_to(points[i]) > 0.2:
			oasis(p, Vector2.ONE * width)
			p = p.move_toward(points[i], 3.0)
		oasis(points[i], Vector2.ONE * width)


func island(p: Vector2, x: float, y: float) -> void:
	oasis(p, Vector2(x, y))
	level.rooms.append(Rect2i(level.cell_at(p) - Vector2i(3, 3), Vector2i(7, 7)))


func apron() -> void:
	island(Vector2(61, 98), 16, 15)
	island(Vector2(25, 96), 11, 10)
	island(Vector2(98, 18), 12, 11)
	path([Vector2(23, 99), Vector2(37, 95), Vector2(60, 99)], 5)
	path(A.ROAM[w.zone], 6)
	level.grade_axis = Vector2.RIGHT if w.zone != A.BASIN else Vector2.DOWN
	level.grade_offset = 4 + 3 * w.zone


func fen() -> void:
	apron()
	# Tidal islands are joined by a long dry crescent and shorter flooded cuts.
	for p in [
		Vector2(26, 74), Vector2(29, 48), Vector2(48, 26), Vector2(70, 31), Vector2(91, 48), Vector2(91, 78), Vector2(63, 62)
	]:
		island(p, 13, 13)
	path([Vector2(60, 99), Vector2(63, 78), Vector2(63, 62), Vector2(42, 54), Vector2(29, 48)], 7)
	path([Vector2(26, 74), Vector2(43, 79), Vector2(60, 75), Vector2(80, 83), Vector2(91, 78)], 6)
	path([Vector2(60, 100), Vector2(81, 101), Vector2(94, 83), Vector2(98, 63), Vector2(91, 48), Vector2(100, 19)], 5.6)
	path([Vector2(48, 26), Vector2(68, 28), Vector2(86, 20), Vector2(96, 19)], 6.5)
	path([Vector2(70, 31), Vector2(82, 43), Vector2(91, 48), Vector2(71, 58), Vector2(63, 62)], 5.5)
	path([Vector2(65, 61), Vector2(54, 42), Vector2(70, 31)], 4)
	if w.restored:
		path([Vector2(31, 42), Vector2(50, 44), Vector2(63, 59)], 6)
	w.pack(["crawler", "crawler"], [Vector2(80, 43), Vector2(83, 46)])
	w.pack(["brute", "skitter", "crawler"], [Vector2(88, 73), Vector2(94, 76), Vector2(86, 79)])
	w.pack(["skitter", "skitter"], [Vector2(50, 21), Vector2(53, 24)])
	w.pack(["brute", "crawler"], [Vector2(62, 59), Vector2(65, 55)])
	sim._add_pickup("medkit", Vector2(30, 62), 28)


func basin() -> void:
	apron()
	# A wide crater for stampedes, enclosed by two switchbacks.
	island(Vector2(61, 56), 27, 27)
	for p in [Vector2(29, 75), Vector2(26, 42), Vector2(49, 20), Vector2(93, 72), Vector2(94, 34)]:
		island(p, 13, 12)
	path(
		[
			Vector2(62, 98),
			Vector2(43, 90),
			Vector2(30, 76),
			Vector2(17, 57),
			Vector2(26, 42),
			Vector2(37, 27),
			Vector2(49, 20),
			Vector2(74, 17),
			Vector2(99, 18)
		],
		6
	)
	path([Vector2(65, 96), Vector2(69, 81), Vector2(61, 56), Vector2(51, 31), Vector2(49, 20)], 7)
	path([Vector2(26, 42), Vector2(61, 56), Vector2(94, 34), Vector2(99, 18)], 6)
	path([Vector2(27, 73), Vector2(49, 65), Vector2(93, 72), Vector2(105, 52), Vector2(94, 34)], 5)
	path([Vector2(77, 44), Vector2(91, 56), Vector2(93, 72)], 5)
	if w.restored:
		path([Vector2(36, 81), Vector2(50, 72), Vector2(61, 57)], 7)
	for p in [Vector2(47, 46), Vector2(73, 65), Vector2(47, 68), Vector2(76, 46)]:
		oasis(p, Vector2(2.9, 3.1), 0)
	w.pack(["crawler", "brute"], [Vector2(21, 47), Vector2(27, 48)])
	w.pack(["skitter", "crawler", "crawler"], [Vector2(64, 17), Vector2(69, 16), Vector2(70, 19)])
	w.pack(["brute", "crawler", "skitter"], [Vector2(95, 37), Vector2(99, 37), Vector2(93, 41)])
	w.pack(["skitter", "skitter"], [Vector2(85, 68), Vector2(91, 70)])
	w.titan = sim._spawn("titan", Vector2(53 if w.phase % 2 == 0 else 69, 44), false)
	w.titan.guardian = true
	w.titan.charge = w.titan.charge.merged(
		{"every": 2.7, "range": [3.0, 26.0], "windup": 1.1, "speed": 18, "damage": 34, "crash_stun": 2.7}, true
	)
	w.titan.speed = 3.15
	w.titan.hp = 1040
	w.titan.max_hp = 1040
	sim._add_pickup("medkit", Vector2(50, 18), 35)
	sim._add_pickup("medkit", Vector2(92, 82), 25)


func shelf() -> void:
	apron()
	# Terraces with long open sightlines, split by deep ribs of rock.
	for p in [Vector2(24, 64), Vector2(44, 46), Vector2(69, 72), Vector2(77, 28), Vector2(99, 54), Vector2(97, 86)]:
		island(p, 14, 12)
	path([Vector2(61, 97), Vector2(46, 80), Vector2(24, 64), Vector2(37, 51), Vector2(59, 51), Vector2(76, 28)], 6)
	path(
		[
			Vector2(23, 67),
			Vector2(48, 61),
			Vector2(69, 72),
			Vector2(92, 85),
			Vector2(98, 95),
			Vector2(72, 100),
			Vector2(61, 97)
		],
		6
	)
	path([Vector2(69, 72), Vector2(85, 59), Vector2(99, 54), Vector2(94, 36), Vector2(99, 17)], 7.0)
	path([Vector2(44, 46), Vector2(59, 21), Vector2(77, 28), Vector2(97, 48)], 6)
	path([Vector2(98, 86), Vector2(109, 70), Vector2(99, 54)], 5)
	if w.restored:
		path([Vector2(69, 72), Vector2(73, 53), Vector2(76, 28)], 6)
	w.pack(["shardwing", "crawler"], [Vector2(50, 48), Vector2(43, 49)])
	w.pack(["shardwing", "skitter", "crawler"], [Vector2(95, 52), Vector2(92, 58), Vector2(100, 58)])
	w.pack(["brute", "crawler"], [Vector2(93, 83), Vector2(98, 82)])
	w.pack(["shardwing", "shardwing"], [Vector2(71, 26), Vector2(81, 27)])
	sim._add_pickup("medkit", Vector2(37, 54), 26)
	sim._add_pickup("medkit", Vector2(74, 98), 22)
