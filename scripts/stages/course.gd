extends RefCounted
## One unbroken path to the far gate. Side routes meet the main path again.
const Land = preload("res://scripts/wilds/land.gd")
const Art = preload("res://scripts/wilds/landmarks.gd")
const Strike = preload("res://scripts/wilds/strike.gd")
const Bloom = preload("res://scripts/wilds/thunderbloom.gd")
const Profile = preload("res://scripts/stages/progress.gd")
const NAMES = ["Orchid Pass", "Splitwater", "Shale Run", "White Spires", "The Narrows", "Afterglow", "Iron Gorge", "Skyfall"]
const REGIONS = ["w", "s", "se", "ne", "n", "sw", "nw", "e"]
const NOTES = [
	"Take the high bend for supplies. Watch the side paths.",
	"Dash through a flood wave just as it reaches you.",
	"Let a charge lock on, then cut across its path.",
	"Fliers dive on a straight line. Slip past as they commit.",
	"Ridge guns track your approach. Step off the red line.",
	"Draw a pack close to a violet bloom. Shoot it to stun them.",
	"Aim high on shielded enemies. Get behind cover to split the pack.",
	"Keep moving between the pulses. Save a dash for the gate."
]
const SIZES = [65, 75, 85, 95, 105, 113, 123, 133]
const TINT = [
	Color("#ab9ffe"),
	Color("#79efd1"),
	Color("#ff9861"),
	Color("#80e4ff"),
	Color("#ffd78a"),
	Color("#b7f684"),
	Color("#ffa177"),
	Color("#7cb4ff")
]
# Each pair is a trail bend in world metres, from the south rim to the north.
const PATHS = [
	[[61, 115], [61, 91], [41, 67], [67, 43], [71, 15]],
	[[73, 135], [55, 113], [73, 89], [105, 73], [83, 41], [75, 15]],
	[[81, 155], [81, 129], [113, 107], [109, 77], [61, 67], [51, 37], [81, 15]],
	[[95, 175], [71, 149], [43, 133], [67, 107], [107, 101], [141, 73], [141, 43], [113, 15]],
	[[105, 195], [105, 167], [63, 153], [51, 121], [85, 97], [133, 95], [159, 65], [143, 35], [107, 15]],
	[[113, 211], [147, 187], [171, 155], [125, 145], [85, 137], [47, 115], [71, 83], [125, 77], [143, 45], [113, 15]],
	[
		[123, 231],
		[83, 207],
		[57, 175],
		[105, 169],
		[145, 151],
		[189, 129],
		[159, 103],
		[111, 95],
		[65, 77],
		[77, 43],
		[123, 15]
	],
	[
		[133, 251],
		[173, 231],
		[213, 203],
		[173, 179],
		[131, 173],
		[81, 153],
		[45, 123],
		[85, 101],
		[127, 91],
		[185, 77],
		[157, 39],
		[115, 15]
	]
]
# A bend index, a shoulder route out of the line of fire, then the rejoin index.
const FORKS = [
	[[1, 22, 80, 2]],
	[[1, 32, 68, 4], [2, 123, 101, 3]],
	[[1, 35, 105, 4], [3, 138, 48, 6]],
	[[1, 101, 133, 3], [4, 103, 51, 7]],
	[[1, 169, 148, 5], [5, 105, 61, 7]],
	[[1, 181, 121, 3], [3, 39, 183, 5], [6, 76, 39, 9]],
	[[1, 127, 195, 3], [4, 207, 91, 6], [7, 31, 61, 9]],
	[[1, 225, 171, 3], [4, 39, 181, 6], [7, 61, 49, 11], [9, 211, 33, 11]]
]
const PACKS = [
	["cs", "css", "ccss"],
	["ss", "ccs", "fss", "bcc"],
	["bs", "ccs", "t", "css", "bccs"],
	["fss", "ffcs", "css", "ffss", "bfss", "ffcss"],
	["css", "ccb", "fss", "bcs", "t", "ffc", "bss"],
	["ssss", "bcc", "ffss", "ccss", "bb", "fcsc", "bcss", "tss"],
	["bss", "fcsc", "bcsc", "t", "ffcss", "bcs", "bbss", "ccfc", "tcs"],
	["fcsc", "bbss", "ffcs", "tss", "cscs", "bff", "cccss", "tfc", "bfss", "tfcs"]
]
const TYPES = {"c": "crawler", "s": "skitter", "f": "shardwing", "b": "brute", "t": "titan"}
const MINT = Color("#65f6d6")
const GOLD = Color("#ffca67")
var number: int
var lap: int
var size: int
var path := []
var forks := []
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
	for v in PATHS[number]:
		path.append(Vector2(v[0], v[1]))
	start = path.front()
	goal = path.back()
	for f in FORKS[number]:
		forks.append([path[f[0]], Vector2(f[1], f[2]), path[f[3]]])
	# Fresh discoveries are on the main route. Missed ones can turn up at a fork.
	for i in range(number, -1, -1):
		var id = Profile.ARRIVALS[i]
		if id in p.found:
			continue
		var count = encounters.size()
		if count >= 1 + forks.size():
			break
		if count == 0:
			var bend = [0, 1, 2, 1, 3, 2, 4, 3][number]
			var t = path[bend].direction_to(path[bend + 1])
			var offset = [1.7, -2.2, 4.6, -5.2, 4.8, -5.6, 6.2, -5.5][number]
			encounters[id] = path[bend].lerp(path[bend + 1], .58) + t.orthogonal() * offset
		else:
			encounters[id] = forks[count - 1][1] + Vector2(0, 3)


func cache_value():
	return 24 + number * 2


func sculpt(w):
	var b = Land.new()
	b.w = w
	b.level = w.level
	b.sim = w.sim
	var level = w.level
	var s = w.sim
	level.grid.fill(0)
	for list in [level.rooms, level.packs, level.pickups, level.lander_cells, level.hull_edges, s.enemies, s.relays, s.pickups]:
		list.clear()
	level.lander_at = Vector2.INF
	level.grade_axis = Vector2.RIGHT if number in [2, 4, 6] else Vector2.DOWN
	level.grade_offset = number * 3.0
	level.start = level.cell_at(start)
	level.exit = level.cell_at(goal)
	s.pos = start
	s.yaw = start.angle_to_point(path[1])
	s.pitch = -.08
	b.path(path, [7.5, 5.4, 7.2, 5.7, 5.0, 8.2, 7.0, 6.7][number])
	for i in path.size():
		var p = path[i]
		var radius = 12.0 if i in [0, path.size() - 1] else [13, 14, 17, 12, 11, 16, 17, 16][number]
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
	for i in PACKS[number].size():
		var p = path[i + 1]
		var to = p.direction_to(path[i])
		pack(w, p, to, PACKS[number][i], i)
		if number in [1, 5, 7] and i % 2 == 1:
			trap(p + to * 2, true)
		elif number in [4, 6, 7] and i % 2 == 0:
			trap(p + to.orthogonal() * 3.6, false)
		if i % 3 == 1:
			meds.append(p - to * 4)
	for i in forks.size():
		var p = forks[i][1]
		crates.append(p)
		if number > 0:
			pack(w, p, p.direction_to(forks[i][0]), ["ss", "css", "fss", "fcss", "fcs", "bss", "ffs", "bcs"][number], i + 9)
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
	var intensity = number + minf(6, lap * 1.8)
	var interceptor = true
	for i in roster.length():
		var kind = TYPES[roster[i]]
		var at = p + to.rotated((i + index) * 2.4) * (1.2 + i * .73)
		if not w.level.is_open(w.level.cell_at(at)):
			at = p
		var e = w.sim._spawn(kind, at, false)
		e.hp *= 1.48 + intensity * .112
		if kind == "titan":
			e.hp = 215 + intensity * 27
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
					"range": [2.5, 17.5 + number * .65],
					"damage": 11 + intensity * 1.65,
					"speed": 11.5 + number * .7,
					"every": 1.85 - number * .075
				},
				true
			)
			e.spit_timer = .65 + .24 * i
		if number >= 6 and kind in ["brute", "crawler"] and i % 2 == 0:
			e.shield = 28.0 + intensity * 3
		if kind == "shardwing":
			var swoop = number == 3 or number == 7
			e.strike_delay = (.49 + i * .065) if swoop else .68
			e.flight.spec = e.flight.spec.merged(
				{"range": (13.0 if swoop else 9.0) + number * .5, "dive_speed": (15.5 if swoop else 11.5) + number * .65}, true
			)
		members.append(e)
	packs.append(members)


func trap(p, wave):
	strikes.append({"point": p, "wave": wave, "next": 0.0, "attack": Strike.new()})


func decorate(w):
	art.arch(w, goal, path[-2], MINT)
	# White and mint trail posts point toward the gate on both branches.
	for line in [path] + forks:
		for i in range(1, line.size()):
			var from = line[i - 1]
			var toward = line[i]
			var forward = from.direction_to(toward)
			var length = from.distance_to(toward)
			for j in ceili(length / 18.0):
				var p = from + forward * (5.0 + j * 16.0) - forward.orthogonal() * (3.5 if line == path else 2.8)
				if w.level.is_open(w.level.cell_at(p)):
					post(w, p, forward, MINT if line == path else GOLD)
	for trap in strikes:
		var root = art.pivot(w, trap.point)
		art.piece(root, "post", Vector3.UP * .12, Vector3(2.5, .22, 2.5), art.IRON)
		art.piece(root, "hoop", Vector3.UP * .23, Vector3.ONE * 2.4, Color("#ff724e"), 1.6)
		art.piece(root, "bud", Vector3.UP * .62, Vector3(.8, 1, .8), Color("#ff8852"), 1.15)
	for i in range(1, path.size() - 1):
		if (number >= 2 and i % 3 == 0) or number == 5:
			var at = path[i] + path[i].direction_to(path[i - 1]) * 4.6
			var flower = Bloom.new()
			flower.plant(w, art, at, false)
			flowers.append(flower)


func post(w, at, toward, color):
	var pivot = art.pivot(w, at)
	pivot.rotation.y = atan2(toward.x, toward.y)
	art.piece(pivot, "beam", Vector3.UP * .67, Vector3(.23, 1.4, .22), art.IRON)
	var ink = Color("#09d78d") if color == MINT else Color("#ff9e16")
	art.piece(pivot, "beam", Vector3.UP * 1.31, Vector3(.32, .36, .27), ink, .52)
	art.piece(pivot, "beam", Vector3.UP * .95, Vector3(.28, .09, .26), ink, .33)
	for side in [-1, 1]:
		art.piece(pivot, "beam", Vector3(.24 * side, .09, 0), Vector3(.14, .085, .9), ink, .45, Vector3(0, -side * .58, 0))


func step(w, dt):
	var s = w.sim
	for members in packs:
		if members.any(func(e): return e.awake or e.hp < e.max_hp):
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
			trap.next = s.time + 6.8 - number * .28


func cue(w):
	for trap in strikes:
		var text = trap.attack.cue(w.sim.pos)
		if text != "":
			return text
	if flowers.any(func(f): return f.aimed):
		return "Shoot the bloom to stun the pack"
	return ""
