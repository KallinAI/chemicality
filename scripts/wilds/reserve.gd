extends RefCounted
## A reserve spans three connected sites. Camps, passes and activity clearings
## are generated from the same plan as the collision grid and pause map.
const Park = preload("res://scripts/wilds/sanctuary.gd")
const A = preload("res://scripts/wilds/atlas.gd")
const Art = preload("res://scripts/wilds/landmarks.gd")
const Challenge = preload("res://scripts/wilds/challenge.gd")
const Trail = preload("res://scripts/wilds/trail.gd")
const Bloom = preload("res://scripts/wilds/thunderbloom.gd")
const SIZE = 115
const HOME = Vector2(115, 207)
const START = Vector2(115, 199)
const COLORS = [Color("#83e9b9"), Color("#80dfff"), Color("#ff956a")]
# Three encounters per site in field guide order. Reading, movement and combat
# stay independent so the player can leave one approach alone.
const ACTIVITIES = [
	[[0, 7, 11], [2, 9, 14], [3, 6, 12]],  # Mg
	[[1, 6, 14], [3, 7, 12], [0, 5, 11]],  # Nb
	[[2, 5, 12], [4, 8, 10], [1, 9, 11]],  # Sr
	[[3, 6, 14], [0, 7, 13], [2, 9, 11]],  # Dy
	[[4, 6, 10], [1, 5, 14], [3, 8, 12]],  # Kr
	[[0, 8, 13], [2, 5, 11], [4, 6, 14]],  # Au
	[[1, 9, 12], [3, 8, 13], [0, 6, 11]],  # Rb
	[[2, 8, 10], [4, 9, 11], [1, 5, 12]],  # Ti
	[[3, 8, 14], [0, 6, 13], [2, 5, 10]],  # I
	[[4, 9, 14], [1, 7, 10], [3, 5, 13]],  # Ba
	[[0, 6, 10], [2, 8, 14], [4, 7, 13]],  # Br
	[[1, 7, 11], [3, 9, 13], [0, 5, 14]],  # F
	[[2, 6, 11], [4, 7, 14], [1, 9, 13]],  # Na
	[[3, 7, 13], [0, 9, 14], [2, 6, 10]],  # Tl
	[[4, 9, 12], [1, 5, 11], [3, 6, 13]],  # Th
	[[0, 9, 12], [2, 6, 13], [4, 5, 14]],  # K
	[[1, 5, 13], [3, 7, 10], [0, 9, 11]],  # O
	[[2, 5, 13], [4, 8, 14], [1, 6, 11]],  # S
	[[3, 6, 11], [0, 9, 10], [2, 8, 12]],  # Ga
	[[4, 6, 13], [1, 7, 12], [3, 8, 11]],  # Sm
	[[0, 7, 14], [2, 9, 10], [4, 8, 11]],  # Gd
	[[1, 5, 10], [3, 9, 11], [0, 6, 14]],  # Pr
	[[2, 7, 11], [4, 5, 13], [1, 8, 12]],  # Ag
	[[3, 7, 11], [0, 5, 10], [2, 9, 13]],  # Yb
	[[4, 6, 11], [1, 7, 14], [3, 5, 12]],  # Re
	[[0, 8, 12], [2, 7, 14], [4, 5, 10]],  # Po
	[[1, 8, 11], [3, 6, 10], [0, 5, 12]],  # Xe
	[[2, 8, 11], [4, 7, 10], [1, 9, 14]],  # Ir
	[[3, 5, 11], [0, 7, 12], [2, 8, 13]],  # Og
	[[4, 9, 13], [1, 6, 10], [3, 7, 14]],  # No
]
var id: String
var sector: int
var retry_slot := -1
var index: int
var zone: int
var points = []
var ports = []
var inlets = []
var encounters = []
var art = Art.new()
var seed_value: int
var storm_at = 7.0
var storm = {}
var priority = -1
var order = []
var rewards = []
var spring: Vector2
var shelter: Vector2
var healing = false
var sheltered = false
var pickup_at = Vector2.INF
var pickup_beam
var pickup_time = 0.0
var patrol = []
var tracking = false
var hunt_pending = false
var rest := 0.0
var trail = Trail.new()
var windflowers = []
var blooms = []
var blossoms = []


func _init(species: String, site: int):
	id = species
	index = Park.SPECIES.find(id)
	zone = Park.home(id)
	sector = site
	seed_value = 22447 + index * 1697 + sector * 4711
	var rng = RandomNumberGenerator.new()
	rng.seed = seed_value
	# Different shorelines for woods, island chains and crater country.
	var clearing = [
		Vector2(rng.randi_range(37, 53), rng.randi_range(85, 145)),
		Vector2(rng.randi_range(92, 137), rng.randi_range(35, 54)),
		Vector2(rng.randi_range(177, 193), rng.randi_range(85, 145))
	]
	for i in 3:
		var k = posmod((i if index % 2 == 0 else -i) + index + sector, 3)
		points.append(clearing[k])
		order.append(k)
	ports = [Vector2(21, 179 if sector != 1 else 41), Vector2(209, 39 if sector != 2 else 179)]
	for p in ports:
		inlets.append(p + Vector2(7 if p.x < 100 else -7, 6 if p.y < 100 else -6))


func neighbor(side: int) -> int:
	return posmod(sector + (1 if side else -1), 3)


func title() -> String:
	return Park.RESERVES[index]


func mask(w) -> int:
	return Park.mask(w.journal, id, sector) | int(w.trip.work.get(sector, 0))


func objective(w):
	var count = Park.bits(mask(w))
	if count < 2:
		var help = "Help in any two clearings" if count == 0 else "Help in one new clearing"
		if Park.restored(w.journal, id) == 0:
			return (
				"Give "
				+ w.game.model_name(id)
				+ " a home   ·   "
				+ ("Any two clearings" if count == 0 else "One new clearing left")
			)
		return help + " to restore this area"
	if mask(w) != Park.mask(w.journal, id, sector):
		return "Stand in a blue beam to save your work"
	return "Area restored   ·   Try the last clearing" if count == 2 else "Area mastered   ·   Explore another area"


func build(b) -> void:
	var rng = RandomNumberGenerator.new()
	rng.seed = seed_value
	var level = b.level
	rewards = []
	for i in 3:
		rewards.append(Park.repaired(b.w.journal, id, i))
	level.start = level.cell_at(START)
	level.exit = level.cell_at(HOME)
	level.grade_axis = Vector2.RIGHT if (sector + zone) % 2 else Vector2.DOWN
	level.grade_offset = seed_value % 24
	b.sim.pos = START
	var west = points[order.find(0)]
	var north = points[order.find(1)]
	var east = points[order.find(2)]
	var junction = Vector2(rng.randi_range(92, 138), rng.randi_range(92, 130))
	var fork = Vector2(rng.randi_range(98, 133), rng.randi_range(152, 168))
	spring = junction
	shelter = fork
	var width = [6.0, 5.5, 8.0, 5.0][zone]
	b.island(START, 18, 19)
	b.island(fork, 14, 11)
	b.island(junction, 15, 15)
	for p in points:
		b.island(p, 27, 27)
		for i in 7:
			var angle = rng.randf_range(0, TAU)
			b.oasis(p + Vector2.from_angle(angle) * 24.5, Vector2(rng.randf_range(6, 12), rng.randf_range(6, 11)))
	for side in 2:
		var hub = west if side == 0 else east
		var p = ports[side]
		b.island(p, 11, 11)
		b.path([p, inlets[side], Vector2(hub.x - 10 + 20 * side, (p.y + hub.y) * 0.5), hub], width)
	# A winding outer rim is always open. The interior varies between a delta,
	# two ridges with a saddle, a ring around a caldera, and a split ravine.
	var rim = [
		START,
		fork,
		Vector2(61, 168),
		west,
		Vector2(36, 58),
		Vector2(64, 33),
		north,
		Vector2(163, 31),
		Vector2(190, 63),
		east,
		Vector2(174, 168),
		fork
	]
	for i in [2, 4, 5, 7, 8, 10]:
		rim[i] += Vector2(rng.randf_range(-10, 10), rng.randf_range(-10, 10))
	b.path(rim, width)
	windflowers = [rim[2], rim[5], rim[7], rim[10], START.lerp(fork, .49)]
	match zone:
		0:
			b.path([west, junction, east], width + 1)
			b.path([north, Vector2(93, 77), junction, Vector2(145, 145), fork], width)
		1:
			for i in 7:
				var p = junction + Vector2.from_angle(i * TAU / 7) * 31
				b.island(p, 10, 10)
				b.path([junction, p, [north, east, fork, west][i % 4]], 4.5)
		2:
			var ring = [
				Vector2(77, 83), Vector2(137, 74), Vector2(156, 119), Vector2(121, 149), Vector2(78, 125), Vector2(77, 83)
			]
			b.path(ring, width)
			b.path([west, ring[4], junction, ring[1], north], 5)
			b.path([east, ring[2], ring[3], fork], 6)
		3:
			b.path([west, Vector2(79, 116), Vector2(83, 63), north], 5)
			b.path([fork, Vector2(153, 124), Vector2(145, 69), north], 6)
			b.path([east, junction, Vector2(79, 116)], 5)
	if sector == 0:
		b.path([fork, junction, north], 5)
	elif sector == 1:
		b.path([west, Vector2(114, 140), east], 4.8)
	else:
		b.path([fork, Vector2(74, 116), junction, Vector2(142, 72), north], 6)
	for i in 6:
		var a = rng.randf_range(0, TAU)
		var p = junction + Vector2.from_angle(a) * rng.randf_range(12, 29)
		var radius = rng.randf_range(2.5, 4.5)
		if zone == 1:
			b.oasis(p, Vector2.ONE * radius * 1.6)
		elif (
			p.distance_to(junction) > radius + 7
			and p.distance_to(fork) > radius + 9
			and p.distance_to(west) > 34
			and p.distance_to(east) > 34
		):
			b.oasis(p, Vector2.ONE * radius, 0)
	# Upgrades persist across all three sites of a single species. The
	# shortcut avoids the patrol route and restores the old stream bed.
	if rewards[2]:
		for side in 2:
			b.path([fork, Vector2(51 + 128 * side, 154), inlets[side]], 5.5)
	# Cover on the edges of combat clearings leaves a lane for charging.
	for a in [0.74, 2.4, 3.9, 5.5]:
		b.oasis(points[2] + Vector2.from_angle(a) * 22.7, Vector2(2.8, 3.4), 0)
	b.sim._add_pickup("medkit", fork, 26)
	b.sim._add_pickup("medkit", junction, 32)
	b.sim._add_pickup("medkit", rim[7], 22)
	# This is the same patrol that guards the gun. Clearing it early also
	# keeps it from following the player after the first beacon activates.
	var patrols = [
		["skitter", "crawler", "shardwing"],
		["crawler", "brute", "skitter"],
		["shardwing", "crawler", "crawler"],
		["skitter", "skitter", "brute"]
	]
	b.w.pack(
		patrols[(zone + sector + b.w.phase) % 4],
		[junction + Vector2(-3, 0), junction + Vector2(2, 2), junction + Vector2(0, -4)]
	)
	patrol = b.w.flocks.back()
	for e in patrol:
		e.speed *= 1.15
		e.hp *= 1.25
		e.max_hp = e.hp
	if sector >= 1:
		var p = rim[5 if order[2] != 0 else 7]
		b.w.pack(["skitter", "crawler"], [p, p + Vector2(1, 2)])
	if sector == 2 and not rewards[2]:
		b.w.pack(["shardwing", "brute"], [rim[10], rim[10] + Vector2(2, 1)])
	for slot in 3:
		# Layouts stay familiar. Gates, flower positions and puzzle patterns
		# change at dawn and remain stable when retracing the same outing.
		var task = Challenge.new(ACTIVITIES[index][sector][slot], slot, points[slot], seed_value + 7919 * b.w.phase)
		encounters.append(task)
		task.spawn(b.w)


func populate(w) -> void:
	trail.build(w, self, windflowers)
	var seeds = [spring + Vector2(-3.6, 3.2)]
	if encounters[2].kind in [10, 12]:
		seeds.append(points[2] + Vector2(4.2 if seed_value % 2 else -4.2, 3.0))
	for p in seeds:
		var flower = Bloom.new()
		flower.plant(w, art, p, p in w.recalled.get("spent", []))
		blooms.append(flower)
	hunt_pending = w.recalled.get("pending", false)
	rest = w.recalled.get("rest", 0.0)
	if w.recalled.get("tracking", false):
		start_hunt()
	if w.recalled.has("beam"):
		open_beam(w, w.recalled.beam)
	for side in 2:
		art.arch(w, ports[side], inlets[side], A.COLORS[(zone + 1 + neighbor(side)) % 4])
	for task in encounters:
		task.place(w, self)
	# Real landmarks and wildlife accompany permanent upgrades. Sites that
	# are restored have a visible colony on subsequent visits.
	if rewards[0]:
		art.ring(w, spring, 5.4, Color(w.MINT, .72))
		for i in 10:
			art.bloom(w, spring + Vector2.from_angle(i * TAU / 10) * 5.15, w.MINT, 1.35 + sin(i) * .43)
	if rewards[1]:
		art.ring(w, shelter, 10.5, Color(w.SKY, .52))
		var nest = art.pivot(w, shelter + Vector2(-4, -2))
		for i in 4:
			art.piece(
				nest, "hoop", Vector3.UP * (.2 + i * .28), Vector3.ONE * (3.3 + .21 * i), art.TRIM, .05, Vector3(.04, i, .09)
			)
		w.country.pet(w, id, shelter + Vector2(-4, -2), 1.07)
		w.country.pet(w, id, shelter + Vector2(-6, -1), .84)
	if rewards[2]:
		for side in 2:
			var turn = Vector2(51 + 128 * side, 154)
			for i in 12:
				var p = shelter.lerp(turn, i / 12.0)
				w.shard(p, w.SKY, .48)
	if rewards[sector]:
		for i in 3:
			var p = points[i] + Vector2(-7, 16)
			w.country.pet(w, id, p, 1.48)
			for k in 5:
				art.bloom(w, p + Vector2.from_angle(k * TAU / 5) * 2.45, A.COLORS[zone], 1.1)
	# A home in the reserve changes from an empty bed to a resident and its young.
	var settled = Park.restored(w.journal, id)
	if settled:
		w.country.pet(w, id, START + Vector2(5, -5), 1.46)
		if rewards[1]:
			w.country.pet(w, id, START + Vector2(7, -4), 0.88)
	if settled == 3:
		for i in 6:
			art.bloom(w, START + Vector2(6, -5) + Vector2.from_angle(i * TAU / 6) * 3.4, A.COLORS[zone], 1.25)


func remember(w):
	w.recalled.spent = blooms.filter(func(f): return f.spent).map(func(f): return f.at)
	w.recalled.tracking = tracking
	w.recalled.pending = hunt_pending
	w.recalled.rest = rest
	if pickup_at.is_finite():
		w.recalled.beam = pickup_at
	var saved = []
	for task in encounters:
		saved.append(task.save())
	w.recalled["tasks"] = saved


func open_beam(w, p):
	pickup_at = p
	pickup_beam = art.pivot(w, p)
	var blue = Color("#4ac5ff")
	art.ring(w, p, 2.65, blue)
	for i in 4:
		art.piece(pickup_beam, "hoop", Vector3.UP * .3, Vector3.ONE * 4.5, blue, 1.15)
	for i in 6:
		var edge = Vector2.from_angle(i * TAU / 6) * 2.14
		art.piece(pickup_beam, "beam", Vector3(edge.x, 3.6, edge.y), Vector3(.075, 7.2, .075), blue, 1.45)
	art.piece(pickup_beam, "bud", Vector3.UP * 6.7, Vector3(1.7, 5.8, 1.7), blue, 1.35)


func beam_step(w, dt):
	for i in 4:
		var ring = pickup_beam.get_child(i)
		var t = fposmod(w.sim.time * .43 + i * .25, 1.0)
		ring.position.y = .12 + 6.7 * t
		ring.scale = Vector3.ONE * (4.8 - 3.9 * t * t)
	if w.sim.pos.distance_to(pickup_at) > 2.65:
		pickup_time = 0.0
		return
	pickup_time += dt
	if pickup_time >= w.sim.cfg.extract_seconds:
		w.sim.state = "extracted"


func start_hunt():
	tracking = true
	for e in patrol:
		if e.hp > 0:
			e.awake = true


func grow(plant, delay):
	blossoms.append({"node": plant, "scale": plant.scale, "age": -delay})
	plant.scale = Vector3.ONE * .01


func complete(w, slot: int) -> void:
	var before = Park.bits(mask(w))
	var earned = w.trip.work.get(sector, 0) | (1 << slot)
	w.trip.work[sector] = earned
	var count = Park.bits(mask(w))
	rest = maxf(rest, 5.0)
	if count == 1 and count > before:
		trail.restored_at = points[slot]
	if count >= 2:
		hunt_pending = false
	if count >= 2 and not pickup_at.is_finite():
		# Put it across the clearing. A player finishing on the beacon
		# cannot accidentally end a trip by standing still.
		var p = points[slot] + Vector2(0, -16)
		if p.distance_to(w.sim.pos) < 9:
			p = points[slot] + Vector2(0, 16)
		open_beam(w, p)
		w.say(
			"Area ready   ·   Stand in the blue beam to save" if count > before else "Replay complete   ·   Blue beam nearby",
			w.SKY
		)
		return
	if count > before and count == 3:
		w.say("All three complete   ·   Bring your work home", w.GOLD)
	elif count > before and patrol.any(func(e): return e.hp > 0):
		hunt_pending = not tracking
		w.say("One down   ·   Choose another clearing on the map", w.MINT)
	elif count > before:
		w.say("One more challenge to restore this area", w.MINT)
	else:
		w.say("Already saved   ·   " + objective(w), w.MINT)


func step(w, dt: float) -> void:
	var s = w.sim
	for i in range(blossoms.size() - 1, -1, -1):
		var b = blossoms[i]
		b.age += dt
		b.node.scale = b.scale * maxf(.01, smoothstep(0, .72, b.age))
		if b.age >= .72:
			blossoms.remove_at(i)
	for flower in blooms:
		flower.step(w, dt)
	rest = maxf(0.0, rest - dt)
	if s.hurt_time > 0:
		rest = maxf(rest, 3.0)
	if pickup_beam:
		beam_step(w, dt)
		if s.state != "playing":
			return
	var close = -1
	var in_spring = rewards[0] and s.pos.distance_to(spring) < 5.4 and s.hp < s.max_hp
	if in_spring:
		s.hp = minf(s.max_hp, s.hp + dt * 9.0)
		if not healing:
			w.say("Feeding grounds   ·   Healing", w.MINT)
	healing = in_spring
	var in_nest = rewards[1] and s.pos.distance_to(shelter) < 10.5
	if in_nest and not sheltered:
		w.say("Nursery   ·   Sheltered", w.SKY)
	sheltered = in_nest
	for task in encounters:
		var gap = s.pos.distance_to(task.center)
		if gap < 32 and not task.done:
			close = task.slot
			task.step(w, self, dt, gap)
			if s.state != "playing":
				priority = close
				return
		elif task.active:
			task.leave(w)
	if close >= 0 and encounters[close].done:
		close = -1
	priority = close
	trail.step(w, self, dt)
	# The first success draws attention on the trail. Never start a chase
	# while the player is solving a second clearing or recovering from a hit.
	var quiet = close < 0 and rest <= 0 and w.in_danger <= 0 and not sheltered and s.pos.distance_to(HOME) >= 28
	if hunt_pending and quiet and storm.is_empty():
		hunt_pending = false
		if patrol.any(func(e): return e.hp > 0 and not e.awake):
			start_hunt()
			w.say("Patrol approaching   ·   Red dots on the map", w.GOLD)
			rest = 3.0
	if zone == 3:
		if s.velocity.x * (1 if sector % 2 else -1) > 2:
			s.dash_ready = maxf(0, s.dash_ready - dt * 1.35)
		return
	if not storm.is_empty():
		storm.life -= dt
		storm.ring.mesh.material.set_shader_parameter("fuse_remaining", maxf(0.0, storm.life / 1.95))
		storm.rock.position.y = w.level.floor_height(storm.point) + 0.4 + storm.life * 5
		if storm.life <= 0:
			var hit = s.pos.distance_to(storm.point) < storm.radius
			if hit and not sheltered and not s.dodging():
				if zone == 0:
					s.pistol_heat = minf(0.96, s.pistol_heat + 0.44)
				else:
					s._hurt(14 if zone == 1 else 20, storm.point)
			w.field._burst(w.level.on_floor(storm.point, 0.35), A.COLORS[zone], 18, 0.14, 2.0)
			storm.rock.queue_free()
			storm.ring.queue_free()
			storm = {}
	elif quiet and rest <= 0 and s.time >= 1:
		storm_at -= dt
		if storm_at <= 0:
			var p = s.pos
			var radius = [5.0, 6.2, 4.25][zone]
			storm = {
				"life": 1.95,
				"point": p,
				"rock": w.facet(0.35, A.COLORS[zone], w.field.world),
				"ring": art.ring(w, p, radius, Color(w.RED, 0.93)),
				"radius": radius
			}
			storm.rock.position = w.level.on_floor(p, 10)
			storm_at = 12.0 - sector * 2.6
