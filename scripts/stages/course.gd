extends RefCounted
## One unbroken path to the far gate. Side routes meet the main path again.
const Land = preload("res://scripts/stages/land.gd")
const Wayfinding = preload("res://scripts/stages/wayfinding.gd")
const Art = preload("res://scripts/stages/landmarks.gd")
const Strike = preload("res://scripts/stages/strike.gd")
const Bloom = preload("res://scripts/stages/thunderbloom.gd")
const Profile = preload("res://scripts/stages/progress.gd")
const SecondLeg = preload("res://scripts/stages/second_leg.gd")
const NAMES = ["Orchid Pass", "Splitwater", "Shale Run", "White Spires", "The Narrows", "Afterglow", "Iron Gorge", "Skyfall"] + SecondLeg.NAMES
const REGIONS = ["noble", "halogen", "carbon", "alkaline", "alkali", "radioactive", "transition", "metalloid"] + SecondLeg.REGIONS
const NOTES = [
	"Close to 10 m for full power. Shoot incoming spit to burst it near the pack.",
	"Dash through a flood wave just as it reaches you.",
	"Let a charge lock on, then cut across its path.",
	"Fliers dive on a straight line. Slip past as they commit.",
	"Line up a pack with a ridge gun. Step out of the red strip before it fires.",
	"Draw a pack close to a violet bloom. Shoot it to stun them.",
	"Aim high on shielded enemies. Get behind cover to split the pack.",
	"Bait enemies into red strips. Dash through the waves to charge a shot."
] + SecondLeg.NOTES
const SIZES = [65, 81, 95, 101, 111, 125, 137, 149] + SecondLeg.SIZES
const TINT = [
	Color("#ab9ffe"),
	Color("#79efd1"),
	Color("#ff9861"),
	Color("#80e4ff"),
	Color("#ffd78a"),
	Color("#b7f684"),
	Color("#ffa177"),
	Color("#7cb4ff")
] + SecondLeg.TINT
# Each pair is a trail bend in world metres, from the south rim to the north.
const PATHS = [
	[[61, 115], [61, 91], [27, 77], [33, 43], [73, 51], [103, 77], [103, 35], [75, 15]],
	[[73, 147], [55, 125], [73, 101], [115, 115], [137, 77], [103, 55], [61, 65], [25, 53], [37, 19], [79, 15]],
	[
		[81, 175],
		[81, 149],
		[113, 127],
		[109, 97],
		[65, 105],
		[29, 117],
		[21, 73],
		[55, 55],
		[95, 55],
		[139, 73],
		[145, 35],
		[127, 15]
	],
	[
		[95, 187],
		[71, 161],
		[43, 145],
		[61, 113],
		[99, 123],
		[143, 147],
		[177, 115],
		[147, 81],
		[97, 77],
		[63, 53],
		[79, 15]
	],
	[
		[105, 207],
		[105, 179],
		[63, 165],
		[51, 133],
		[85, 109],
		[131, 121],
		[173, 147],
		[193, 113],
		[161, 81],
		[111, 71],
		[73, 67],
		[35, 85],
		[21, 47],
		[67, 15]
	],
	[
		[113, 235],
		[147, 211],
		[171, 179],
		[125, 169],
		[79, 187],
		[33, 177],
		[23, 131],
		[71, 133],
		[113, 117],
		[159, 125],
		[207, 135],
		[223, 93],
		[171, 77],
		[129, 73],
		[83, 83],
		[37, 77],
		[57, 15]
	],
	[
		[123, 259],
		[83, 235],
		[57, 203],
		[105, 197],
		[145, 179],
		[189, 157],
		[233, 171],
		[249, 123],
		[201, 107],
		[153, 125],
		[105, 141],
		[55, 151],
		[21, 119],
		[65, 99],
		[115, 91],
		[159, 73],
		[191, 15]
	],
	[
		[133, 283],
		[173, 263],
		[213, 235],
		[173, 211],
		[131, 205],
		[81, 225],
		[33, 209],
		[43, 167],
		[97, 161],
		[151, 151],
		[203, 169],
		[253, 147],
		[241, 103],
		[193, 89],
		[139, 105],
		[83, 117],
		[37, 93],
		[55, 47],
		[91, 15]
	]
] + SecondLeg.PATHS
# A bend index, a shoulder route out of the line of fire, then the rejoin index.
const FORKS = [
	[[1, 19, 107, 2]],
	[[2, 101, 139, 3], [4, 141, 39, 5]],
	[[1, 141, 151, 3], [5, 17, 47, 7], [9, 169, 57, 10]],
	[[1, 25, 165, 2], [4, 137, 173, 5], [7, 119, 47, 8]],
	[[1, 37, 193, 2], [4, 109, 149, 5], [6, 201, 163, 7], [10, 29, 57, 12]],
	[[1, 201, 211, 2], [4, 47, 215, 5], [10, 229, 147, 11], [12, 153, 43, 13], [15, 17, 35, 16]],
	[[1, 37, 235, 2], [4, 189, 213, 6], [7, 253, 95, 8], [11, 25, 161, 12], [14, 107, 47, 15]],
	[[1, 229, 263, 2], [4, 81, 257, 5], [6, 17, 171, 7], [10, 249, 195, 11], [16, 21, 51, 17]]
] + SecondLeg.FORKS
const PACKS = [
	["cs", "css", "c", "ccs", "scs", "bccs"],
	["cs", "ccs", "fss", "c", "scs", "bc", "css", "bcc"],
	["bs", "ccs", "t", "css", "bc", "s", "ccss", "bcs", "t", "bccs"],
	["fss", "ffcs", "css", "f", "fsc", "ffss", "bfcs", "fc", "ffcss"],
	["css", "ccb", "fss", "bcs", "t", "ccs", "s", "ffc", "bcs", "cs", "bc", "bcss"],
	["scss", "bcc", "ffss", "ccs", "b", "fcs", "bb", "scs", "fcc", "t", "bcss", "fc", "ccss", "bcs", "tss"],
	["bss", "fcsc", "bcsc", "t", "ffcs", "bcs", "c", "bbss", "cf", "fcs", "bcsc", "t", "ccfs", "bs", "tcs"],
	[
		"fcsc",
		"bbss",
		"ffcs",
		"tss",
		"cscs",
		"bff",
		"s",
		"ccs",
		"bcs",
		"t",
		"fcc",
		"bfs",
		"ccss",
		"tfc",
		"fs",
		"bcs",
		"tfcs"
	]
] + SecondLeg.PACKS
const TYPES = {"c": "crawler", "s": "skitter", "f": "shardwing", "b": "brute", "t": "titan"}
const MINT = Color("#65f6d6")
const GOLD = Color("#ffca67")
var number: int
var lap: int
var size: int
var path := []
var forks := []
var lineups := []
var packs := []
var encounters := {}
var strikes := []
var flowers := []
var crates := []
var meds := []
var art = Art.new()
var map: Texture2D
var distance: PackedInt32Array
var start: Vector2
var goal: Vector2


func _init(p):
	number = p.stage()
	lap = int(p.clears / Profile.STAGES)
	size = SIZES[number]
	lineups = PACKS[number].duplicate()
	if lap:
		# Retain the opening and final packs, but move the ambushes between
		# them. A replay of a failed stage always uses the same lineups.
		var middle = lineups.slice(1, -1)
		var shift = (lap * 3 + number) % (middle.size() - 1) + 1
		lineups = [lineups.front()] + middle.slice(shift) + middle.slice(0, shift) + [lineups.back()]
	# Later circuits alternate banks and reverse the route. Keep repeat
	# attempts on the same layout and the far gate on the north edge.
	for v in PATHS[number]:
		path.append(_point(v[0], v[1]))
	for f in FORKS[number]:
		forks.append([path[f[0]], _point(f[1], f[2]), path[f[3]]])
	if lap % 4 >= 2:
		path.reverse()
		for fork in forks:
			fork.reverse()
	start = path.front()
	goal = path.back()
	# Fresh discoveries are on the main route. Missed ones can turn up at a fork.
	for i in range(number, -1, -1):
		var id = Profile.ARRIVALS[i]
		if id in p.found:
			continue
		var count = encounters.size()
		if count >= 1 + forks.size():
			break
		if count == 0:
			var bend = [0, 1, 2, 1, 3, 2, 4, 3, 2, 3, 1, 4, 2, 3, 4, 2][number]
			var t = path[bend].direction_to(path[bend + 1])
			var offset = [1.7, -2.2, 4.6, -5.2, 4.8, -5.6, 6.2, -5.5, 4.6, -5.4, -4.5, 5.6, -5.9, 5.5, 4.8, -5.8][number]
			encounters[id] = path[bend].lerp(path[bend + 1], .58) + t.orthogonal() * offset
		else:
			encounters[id] = forks[count - 1][1] + Vector2(0, 3)


func _point(x, y) -> Vector2:
	return Vector2(size * 2 - x if lap % 2 else x, size * 2 - y if lap % 4 >= 2 else y)


func cache_value():
	return 24 + number * 2


func sculpt(w):
	var b = Land.new()
	b.level = w.level
	var level = w.level
	var s = w.sim
	level.grid.fill(0)
	for list in [level.lander_cells, level.hull_edges, s.enemies, s.pickups]:
		list.clear()
	level.lander_at = Vector2.INF
	level.grade_axis = Vector2.RIGHT if number in [2, 4, 6, 9, 11, 12, 15] else Vector2.DOWN
	level.grade_offset = (number * 3 + lap * 7) % 24
	level.start = level.cell_at(start)
	level.exit = level.cell_at(goal)
	s.pos = start
	s.yaw = start.angle_to_point(path[1])
	s.pitch = -.08
	b.path(path, [7.5, 5.4, 7.2, 5.7, 5.0, 8.2, 7.0, 6.7, 6.8, 7.5, 5.4, 7.0, 5.5, 7.5, 6.8, 7.5][number])
	for i in path.size():
		var p = path[i]
		var radius = 12.0 if i in [0, path.size() - 1] else [13, 14, 17, 12, 11, 16, 17, 16, 15, 17, 13, 16, 14, 17, 15, 17][number]
		b.island(p, radius, radius * .94)
		if i > 0 and i < path.size() - 1:
			# Leave a clear middle and recesses beside the cliff for cover.
			var normal = path[i - 1].direction_to(path[i + 1]).orthogonal() * (1 if i % 2 else -1)
			b.oasis(p + normal * 7.8, Vector2(2.6, 3.3), 0)
			if number >= 5:
				b.oasis(p - normal * 10.5, Vector2(3.1, 2.9), 0)
	for f in forks:
		b.path(f, 4.6)
		b.island(f[1], 9, 9)
	for point in encounters.values():
		b.oasis(point, Vector2.ONE * 3.4)
	level.place_lander(s.forward())
	for i in lineups.size():
		var p = path[i + 1]
		var to = p.direction_to(path[i])
		pack(w, p, to, lineups[i], i)
		# Teach the two hazards separately before combining them in Skyfall.
		# Leave a gap after each titan fight on the final approach.
		var respite = number == 7 and i > 0 and "t" in lineups[i - 1]
		if number >= 8:
			# Ridges punish a stationary firing line. Waves reward a well-timed dash.
			# Interleave them with unguarded bends and room to recover after titans.
			var rhythm = ["r.rw.", ".wr.r", "ww.r.", "r.w.w", "wrw.r", "rr.w.", "wr.wr", "rww.rw"][number - 8]
			var beat = rhythm[(i + lap) % rhythm.length()]
			if beat != "." and (i == 0 or "t" not in lineups[i - 1]):
				trap(p + (to * 2 if beat == "w" else to.orthogonal() * 3.6), beat == "w")
		elif (number == 0 and i == 4) or (number == 3 and i in [3, 7]) or (number in [1, 5, 7] and i % 2 == 1):
			trap(p + to * 2, true)
		elif (number == 2 and i in [3, 7]) or (number in [4, 6, 7] and i % 2 == 0 and not respite):
			trap(p + to.orthogonal() * 3.6, false)
		if i % 4 == 2 or (number >= 7 and i in [4, 12]):
			meds.append(p - to * 4)
	for i in forks.size():
		var p = forks[i][1]
		crates.append(p)
		if number > 0 or i > 0 or lap > 0:
			pack(w, p, p.direction_to(forks[i][0]), ["ss", "css", "fss", "fcss", "fcs", "bss", "ffs", "bcs", "ccs", "bbs", "css", "ffc", "fss", "bbcs", "ffcs", "bfcs"][number], i + 9)
		if i % 2 == 0:
			meds.append(p + Vector2(3, -2))
	for p in meds:
		s._add_pickup("medkit", p, 26)
	for p in crates:
		s._add_pickup("cache", p, cache_value())
	distance = level.distances(level.exit)
	var img = Image.create(size, size, false, Image.FORMAT_RGBA8)
	for y in size:
		for x in size:
			if level.is_open(Vector2i(x, y)):
				img.set_pixel(x, y, Color("#284658").lerp(TINT[number], .2))
	map = ImageTexture.create_from_image(img)


func pack(w, p, to, roster, index):
	var members = []
	# Higher density and mixed packs carry most of the pressure past Skyfall.
	var tier = mini(number, 7) + maxf(0, number - 7) * .36
	var intensity = tier + minf(9, lap * 4.5)
	if lap > 0 and roster.length() < 5:
		# Both firing positions may already be occupied.
		roster += "s" if index % 2 or roster.count("c") >= 2 else "c"
	var interceptor = true
	var crossfire = roster.count("c") >= 2
	var side = 1 if index % 2 else -1
	for i in roster.length():
		var kind = TYPES[roster[i]]
		var at = p + to.rotated((i + index) * 2.4) * (1.2 + i * .73)
		# A pair can cover both approaches. Break one sight line on a bend,
		# or close on a gunner while the hunters rush down the middle.
		if crossfire and kind == "crawler":
			at = p + to.orthogonal() * (4.8 * side)
			side *= -1
		if not w.level.is_open(w.level.cell_at(at)):
			at = p
		var e = w.sim._spawn(kind, at, false)
		e.hp *= 1.48 + intensity * .112
		if kind == "titan":
			e.hp = 215 + intensity * 27
			# Specials use their own values. Never modify the shared species data.
			e.slam = e.slam.merged({"damage": 28 + intensity * 2}, true)
			e.charge = e.charge.merged({"damage": 26 + intensity * 2}, true)
		e.max_hp = e.hp
		e.damage *= 1.46 + intensity * .108
		e.speed *= 1.12 + minf(.43, intensity * .049)
		if kind == "skitter":
			e.speed *= 1.13
			# The lead hunter commits to a visible interception line. Turning
			# after it locks or dashing through it causes a long recovery.
			if interceptor and (index > 0 or number > 0):
				e.charge = {
					"range": [3.2, 11.5],
					"windup": .63,
					"speed": 18.5,
					"every": 4.35,
					"damage": 15 + intensity * 1.2,
					"crash_stun": 1.12,
					"push": .58,
					"lock": .31
				}
				e.charge_ready = .32
				e.flank *= .25
				e.speed = minf(9.0, 7.9 + intensity * .15)
				interceptor = false
			else:
				e.flank *= .62
				e.speed = maxf(7.6, e.speed)
				e.rush = {"after_hits": 2, "seconds": 1.35, "speed_mult": 1.25, "swing_mult": 1.1, "every": 4.0}
		if kind == "crawler":
			e.spit = e.spit.merged(
				{
					"range": [2.5, 17.5 + tier * .65],
					"damage": 11 + intensity * 1.65,
					"speed": 13.5 + tier * .72,
					"lead": .95 if i % 2 == 0 else .42,
					"every": 1.85 - tier * .075
				},
				true
			)
			# Lone gunners get a second telegraphed shot before a longer
			# recovery. Paired gunners already have two lines of fire.
			if not crossfire and roster.length() > 1 and index > 0:
				e.spit.burst = true
				e.spit.every += .55
			e.spit_timer = .57 + .18 * i
		if number >= 6 and kind in ["brute", "crawler"] and i % 2 == 0:
			e.shield = 28.0 + intensity * 3
			e.max_shield = e.shield
		if kind == "shardwing":
			var swoop = number in [3, 7, 11, 14, 15]
			e.strike_delay = (.49 + i * .065) if swoop else .68
			e.flight.spec = e.flight.spec.merged(
				{"range": (13.0 if swoop else 9.0) + tier * .5, "dive_speed": (15.5 if swoop else 11.5) + tier * .65}, true
			)
		members.append(e)
	packs.append(members)


func trap(p, wave):
	strikes.append({"point": p, "wave": wave, "next": 0.0, "attack": Strike.new()})


func decorate(w):
	Wayfinding.new().install(w)
	for trap in strikes:
		var root = art.pivot(w, trap.point)
		art.piece(root, "post", Vector3.UP * .12, Vector3(2.5, .22, 2.5), art.IRON)
		art.piece(root, "hoop", Vector3.UP * .23, Vector3.ONE * 2.4, Color("#ff724e"), 1.6)
		art.piece(root, "bud", Vector3.UP * .62, Vector3(.8, 1, .8), Color("#ff8852"), 1.15)
	for i in range(1, path.size() - 1):
		var first_crossfire = number == 0 and i == 4
		if first_crossfire or (number >= 2 and i % 3 == 0) or number == 5:
			var toward = path[i].direction_to(path[i - 1])
			var at = path[i] + toward * 4.6
			if first_crossfire:
				# One gunner is in reach immediately. The charging hunter
				# runs through the edge of the blast on its approach.
				at = path[i] + toward * 5.5 - toward.orthogonal() * 5.6
			var flower = Bloom.new()
			flower.plant(w, art, at, false)
			flowers.append(flower)


func step(w, dt):
	var s = w.sim
	# A pack only needs to rally once. Stop scanning its members afterward.
	for i in range(packs.size() - 1, -1, -1):
		var members = packs[i]
		if members.any(func(e): return e.awake or e.hp < e.max_hp):
			packs.remove_at(i)
			for e in members:
				if e.hp > 0:
					e.awake = true
	for flower in flowers:
		flower.step(w, dt)
	for trap in strikes:
		var attack = trap.attack
		if attack.mark:
			attack.step(w, dt)
		elif s.time >= trap.next and s.pos.distance_to(trap.point) < 20 and w.level.line_of_sight(trap.point, s.pos):
			if trap.wave:
				attack.wave(w, trap.point, mini(3, number / 2))
			else:
				attack.lane(w, trap.point, s.pos, mini(3, number / 2))
			trap.next = s.time + 6.8 - mini(number, 9) * .28


func cue(w):
	for trap in strikes:
		var text = trap.attack.cue(w.sim.pos)
		if text != "":
			return text
	if flowers.any(func(f): return f.aimed):
		return "Shoot the bloom to stun the pack"
	if number == 0 and not flowers.is_empty() and not flowers[0].spent:
		var at = flowers[0].at
		if w.sim.pos.distance_squared_to(at) < 15 * 15 and w.level.line_of_sight(w.sim.pos, at):
			return "Shoot the violet bloom as the hunter runs past"
	return ""
