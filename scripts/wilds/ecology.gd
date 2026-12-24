extends RefCounted
## Region-specific behaviours are attached to a single visit. No nodes or timers
## survive leaving a region. Only the small, serializable state below travels.
const A = preload("res://scripts/wilds/atlas.gd")
const Art = preload("res://scripts/wilds/landmarks.gd")
const Wild = preload("res://scripts/scavenge/wild_view.gd")
const Terrain = preload("res://scripts/scavenge/terrain.gd")
const POOLS = [Vector2(29, 48), Vector2(63, 62), Vector2(91, 78)]
const ROCK = Vector2(61, 56)
const RIDGE = Vector2(49, 52)
const SITES = [
	[Vector2.ZERO, Vector2(67, 71), Vector2(60, 19)],
	[Vector2(40, 79), Vector2(70, 32), Vector2(89, 48)],
	[Vector2(48, 87), Vector2(93, 78), Vector2(46, 23)],
	[Vector2(46, 79), Vector2(77, 35), Vector2(101, 84)]
]
const CLUES = [
	["Follow its lights for a moon pearl", "The herd bolts when the Titan wakes"],
	["The flower stays open longer", "The mint flower restores health"],
	["The bull can break the amber rock", "Dash across the charge after it locks on"],
	["Aim above the high trail for three prisms", "A tailwind recharges your dash"]
]
var art = Art.new()
var storm = false
var migration_dir = 1
var blooms = []
var pools = []
var heal = []
var last_wave = -1
var popped = false
var smashed = false
var basalt
var flare = {}
var rain_at = 5.0
var prisms = []
var hits = []
var last_shot = -1.0
var noticed = false
var left_hint = false
var sky_trails = []
var previous_charge = false


func populate(w) -> void:
	storm = A.weather(w.zone, w.phase)
	var memory = w.recalled.ecology
	for i in 3:
		var p = w.route[0] if w.zone == A.VALE and i == 0 else SITES[w.zone][i]
		w.add_wildlife(w.local_ids[i], p, [1.6, 1.65, 1.7][i])
	if w.migrant != "":
		var trail = A.ROAM[w.zone]
		w.add_wildlife(w.migrant, memory.get("roamer", trail[0]), 2.05)
		w.wildlife.back().line = memory.get("next", 1)
		migration_dir = memory.get("dir", 1)
		if w.trip.notes.has(w.migrant) and not w.trip.families.has(w.migrant):
			tracks(w, w.wildlife.back().at, A.PORTS[w.zone][1])
		for p in trail:
			for i in 3:
				var point = p + Vector2(0.22 if i % 2 else -0.22, 0.63 * i)
				w.shard(point, w.SKY, 0.14)
	for a in w.wildlife:
		a.noted = w.trip.notes.has(a.id)
	if w.calf != "":
		refuge(w)
	if not w.titan.is_empty():
		w.titan.awake = w.recalled.get("awake", false)
		if w.recalled.has("horn_at"):
			w.fallen = true
			w.place_find(A.TROPHIES[w.zone], w.recalled.horn_at, w.RED)
	for side in 2:
		art.pass_marker(w, side)
	art.camp(w)
	var guests = w.guests()
	for i in guests.size():
		var at = Vector2(65.0 + 1.9 * i, 90.0 + 0.75 * i)
		pet(w, guests[i], at, 1.4)
		var family = A.MIGRANTS.find(guests[i])
		if family >= 0 and w.journal.shelf.has(A.GIFTS[family]):
			pet(w, guests[i], at + Vector2(0.65, 1.6), 0.82)
			w.shard(at - Vector2(0, 1.5), w.GOLD, 0.67)
	if w.journal.habitats[w.zone] >= 2:
		var nest = A.NURSERIES[w.zone]
		pet(w, w.local_ids[0], nest, 0.91)
		pet(w, w.local_ids[0], nest + Vector2(1.7, 1.1), 0.76)
		for j in 5:
			art.bloom(w, nest + Vector2.from_angle(j * 1.3) * 2.7, A.COLORS[w.zone], 0.75)
	match w.zone:
		A.VALE:
			vale(w)
		A.FEN:
			fen(w, memory)
		A.BASIN:
			basin(w, memory)
		A.SHELF:
			shelf(w, memory)


func pet(w, id: String, p: Vector2, scale: float) -> void:
	var actor = Wild.new(w.game.model(id), p, w.level)
	w.field.world.add_child(actor)
	actor.rig.scale *= scale
	actor.skin.set_shader_parameter("shoulder_view", true)
	w.camp_pets.append({"actor": actor, "at": p})


func remember(w) -> void:
	var state = {"popped": popped, "smashed": smashed, "hits": hits.duplicate(), "last_wave": last_wave}
	if w.migrant != "":
		var a = w.wildlife.back()
		state.merge({"dir": migration_dir, "roamer": a.at, "next": a.line})
	w.recalled.ecology = state


func migrate(w, a, dt: float) -> void:
	var points = A.ROAM[w.zone]
	var gap = a.at.distance_to(w.sim.pos)
	var speed = 2.1 if not storm else 2.85
	if gap < 5 or a.fear > 0:
		speed = 7.8
	elif gap < 18 and w.field._down(MOUSE_BUTTON_RIGHT):
		speed = 0.88
	a.at = a.at.move_toward(points[a.line], dt * speed)
	if a.at == points[a.line]:
		if a.line == 0 or a.line == points.size() - 1:
			migration_dir *= -1
		a.line += migration_dir


func observed(w, a) -> void:
	var title = w.game.model_name(a.id)
	if a.id == w.calf:
		w.trip.families[a.id] = w.zone
		var item = A.GIFTS[A.MIGRANTS.find(a.id)]
		w.place_find(item, a.home, w.GOLD)
		w.say(title + " calf   ·   It left a " + item.to_lower(), w.GOLD)
		pet(w, a.id, a.home + Vector2(1.9, 0), 1.9)
		w.field._burst(w.level.on_floor(a.at, 0.8), w.GOLD, 15, 0.085, 2.4)
	elif a.id == w.migrant:
		w.say(title + "   ·   Calf tracks toward " + A.NAMES[A.neighbor(w.zone, 1)], w.SKY)
		tracks(w, a.at, A.PORTS[w.zone][1])
		w.field._burst(w.level.on_floor(a.at, 1.3), w.SKY, 16, 0.075, 2.4)
	elif a.id == w.local_ids[2]:
		w.say(
			title + "   ·   A new camp visitor" if not w.journal.homes.has(a.id) else title + "   ·   A familiar face", w.GOLD
		)
	else:
		w.say(title + "   ·   " + CLUES[w.zone][w.local_ids.find(a.id)])


func step(w, dt: float) -> void:
	var time = w.sim.time + w.recalled.active
	match w.zone:
		A.FEN:
			tide(w, time, dt)
		A.BASIN:
			crater(w, dt)
		A.SHELF:
			wind(w, time, dt)
	if w.migrant != "" and not noticed and w.hint_left <= 0:
		var a = w.wildlife.back()
		if not a.noted and a.at.distance_to(w.sim.pos) < 23 and w.level.line_of_sight(a.at, w.sim.pos):
			noticed = true
			w.say(w.game.model_name(a.id) + " passing through", w.SKY)


func vale(w) -> void:
	if not w.recalled.guide.is_empty():
		var g = w.recalled.guide
		w.wildlife[0].at = g.at
		w.wildlife[0].line = g.line
		w.led = g.led
		w.took = g.took
		w.pursuit = g.pursuit
		w.charge_index = g.charge
		if w.led:
			w.place_find(w.PEARL, w.route.back() + Vector2(-1.6, 0.2), w.SKY)
		if g.pursuit:
			w.pursuit = false
			w.wake_hunters()
	w.place_find(w.STONE, A.NEST, w.GOLD)
	for p in [Vector2(103, 41), Vector2(40, 28), Vector2(14, 45)]:
		w.tall_crystals(p, w.GOLD if p.x > 80 else w.SKY)
	for p in [Vector2(75, 78), Vector2(86, 66), Vector2(94, 55)]:
		w.shard(p, w.GOLD, 0.38)
	for i in 7:
		var orb = w.facet(0.058, w.MINT, w.field.world)
		orb.hide()
		w.guide_pips.append(orb)
	if w.restored:
		for i in 9:
			var p = Vector2(45, 33).lerp(Vector2(54, 55), i / 8.0)
			art.bloom(w, p + Vector2(2 if i % 2 else -2, 0), A.COLORS[0], 1.1)
			if i in [2, 6]:
				pet(w, "Mg", p, 1.2)


func fen(w, memory) -> void:
	popped = memory.get("popped", false)
	last_wave = memory.get("last_wave", -1)
	w.place_find(A.TROPHIES[1], POOLS[2], w.GOLD)
	for p in POOLS:
		var water = Terrain.ground_light(p, 7.0, Color("#3fd4ff70"), false, w.level)
		w.field.world.add_child(water)
		var rim = art.ring(w, p, 7.0, Color(w.SKY, 0.7))
		var danger = art.ring(w, p, 6.65, Color(w.RED, 0.97))
		danger.hide()
		pools.append([water, rim, danger])
		for i in 5:
			blooms.append(art.bloom(w, p + Vector2.from_angle(TAU * i / 5) * 3.18, w.SKY, 1.55))
	if popped:
		w.place_find(A.STAPLES[1], POOLS[0], w.MINT)
	heal = [Vector2(69, 29)]
	if w.restored:
		heal.append_array([Vector2(47, 44), Vector2(27, 73), Vector2(92, 61)])
	for p in heal:
		art.ring(w, p, 2.85, Color(w.MINT, 0.74))
		art.bloom(w, p, w.MINT, 1.8)


func tide(w, time: float, dt: float) -> void:
	var period = 14.0 if storm else 18.0
	var cycle = fmod(time, period)
	var low = cycle < (period * 0.48 + (3.0 if w.wildlife[0].noted else 0.0))
	var warning = cycle >= period - 2.7
	var surge = cycle < 0.55 and time > 1.0 and last_wave != int(time / period)
	for flower in blooms:
		flower.scale.y = move_toward(flower.scale.y, 1.58 if low else 0.25, dt * 2.2)
	for i in POOLS.size():
		var p = POOLS[i]
		pools[i][0].visible = not low
		pools[i][1].visible = not warning
		pools[i][2].visible = warning
		var near = w.sim.pos.distance_to(p)
		if surge and near < 7.0:
			w.sim._hurt(24 if storm else 18, p)
			w.in_danger = 1.6
			for e in w.sim.enemies:
				if e.pos.distance_to(p) < 12:
					e.awake = true
		if warning and near < 9 and w.hint_left <= 0:
			w.say("Surge incoming   ·   Leave the red ring", w.RED)
		if i == 0 and not popped and near < 11:
			if low:
				popped = true
				w.place_find(A.STAPLES[1], p, w.MINT)
				w.say("Low tide   ·   The western seed pod opened")
			elif not left_hint:
				left_hint = true
				w.say("The seed pod opens after the surge", w.SKY)
	if surge:
		last_wave = int(time / period)
	for p in heal:
		if w.sim.pos.distance_to(p) < 2.85:
			w.sim.hp = minf(w.sim.max_hp, w.sim.hp + 9.0 * dt)


func basin(w, memory) -> void:
	smashed = memory.get("smashed", false)
	if smashed:
		w.place_find(A.STAPLES[2], ROCK, w.GOLD)
	else:
		basalt = art.pivot(w, ROCK)
		for i in 6:
			var a = i * TAU / 6
			art.piece(
				basalt,
				"bud",
				Vector3(cos(a), 0.95, sin(a)),
				Vector3(1.15, 2.45, 1.15),
				Art.IRON,
				0,
				Vector3(sin(a) * 0.38, 0, -cos(a) * 0.38)
			)
		art.piece(basalt, "bud", Vector3.UP * 1.1, Vector3(1.65, 2.95, 1.65), w.GOLD, 0.77)
		art.piece(basalt, "hoop", Vector3.UP * 0.14, Vector3.ONE * 5.55, w.GOLD, 0.8)
	if w.restored:
		for i in 8:
			var p = Vector2(36, 81).lerp(ROCK, i / 7.0)
			if i < 7:
				w.shard(p + Vector2(2.7, 2.7), w.SKY, 0.76)
			if i < 7:
				w.shard(p - Vector2(2.7, 2.7), w.SKY, 0.76)


func crater(w, dt: float) -> void:
	var e = w.titan
	var player = w.sim.pos
	if (
		e.hp > 0
		and not e.awake
		and (
			e.hp < e.max_hp
			or (player.distance_to(ROCK) < 24 and player.distance_to(e.pos) < 26 and w.level.line_of_sight(e.pos, player))
		)
	):
		e.awake = true
	if not left_hint and player.distance_to(ROCK) < 24 and not smashed:
		left_hint = true
		w.say("Line up the bull with the amber rock", w.GOLD)
	var charging = e.charge_state == "run"
	if not smashed and (e.hp <= 0 or ((charging or previous_charge) and e.pos.distance_to(ROCK) < 2.85)):
		smashed = true
		basalt.queue_free()
		w.field._burst(w.level.on_floor(ROCK, 1.7), w.GOLD, 24, 0.17, 4.0)
		w.place_find(A.STAPLES[2], ROCK, w.GOLD)
		if e.hp > 0:
			w.sim._end_charge(e)
			e.stagger = 3.15
			w.say("Basalt split   ·   The bull is stunned", w.GOLD)
	previous_charge = charging
	if e.hp <= 0 and not w.fallen:
		w.fallen = true
		w.place_find(A.TROPHIES[2], e.pos, w.RED)
		w.say("The bull dropped its crown", w.GOLD)
	var protected = (
		w.restored and player.distance_to(Geometry2D.get_closest_point_to_segment(player, Vector2(36, 81), ROCK)) < 4.2
	)
	if not flare.is_empty():
		flare.delay -= dt
		flare.star.position.y = w.level.floor_height(flare.at) + maxf(0, flare.delay * 7)
		if flare.delay <= 0:
			w.field._burst(w.level.on_floor(flare.at, 0.4), w.RED, 15, 0.2, 3.6)
			if player.distance_to(flare.at) < 3.9 and not protected:
				w.sim._hurt(27 if storm else 19, flare.at)
				w.in_danger = 2
			flare.star.queue_free()
			flare.ring.queue_free()
			flare = {}
	elif not protected and player.distance_to(ROCK) < 30:
		rain_at -= dt
		if rain_at <= 0:
			rain_at = 3.9 if storm else 6.5
			var star = w.facet(0.54, w.RED, w.field.world)
			star.position = w.level.on_floor(player, 11)
			flare = {"at": player, "delay": 1.55, "star": star, "ring": art.ring(w, player, 3.9, Color(w.RED, 0.94))}


func shelf(w, memory) -> void:
	hits = memory.get("hits", []).duplicate()
	w.place_find(A.TROPHIES[3], Vector2(102, 51), w.GOLD)
	w.tall_crystals(Vector2(104, 48), w.GOLD)
	for i in 3:
		if i in hits:
			continue
		var root = art.pivot(w, RIDGE, 5)
		art.piece(root, "beam", Vector3.ZERO, Vector3.ONE * 1.1, Color("#2282cc"), 0.52, Vector3(0, 0, PI / 4))
		for turn in [-0.64, 0.64]:
			art.piece(root, "hoop", Vector3.ZERO, Vector3.ONE * 2.44, w.GOLD, 0.87, Vector3(PI / 2, turn, 0))
		prisms.append({"node": root, "id": i})
	if hits.size() == 3:
		w.place_find(A.STAPLES[3], RIDGE, w.SKY)
	if w.restored:
		for j in 9:
			var p = Vector2(69, 72).lerp(Vector2(76, 28), j / 8.0)
			art.ring(w, p, 2.75, Color(w.SKY, 0.5))
			sky_trails.append(w.facet(0.13, w.SKY, w.field.world))
			sky_trails.back().position = w.level.on_floor(p, 1.2)


func wind(w, time: float, dt: float) -> void:
	var s = w.sim
	for i in sky_trails.size():
		var orb = sky_trails[i]
		orb.position.y = w.level.floor_height(Vector2(orb.position.x, orb.position.z)) + fposmod(time * 2.2 + i * 0.61, 3.0)
	var on_bridge = (
		w.restored and s.pos.distance_to(Geometry2D.get_closest_point_to_segment(s.pos, Vector2(69, 72), Vector2(76, 28))) < 4.3
	)
	if on_bridge or ((s.velocity.y > 2.5 if storm else s.velocity.y < -2.5) and s.pos.y < 89):
		s.dash_ready = maxf(0, s.dash_ready - dt * (2.8 if on_bridge else 0.68))
	if not left_hint and s.pos.distance_to(RIDGE) < 23 and hits.size() < 3:
		left_hint = true
		w.say("Look up   ·   Shoot the three drifting prisms", w.SKY)
	var shot = s.last_shot > last_shot
	last_shot = s.last_shot
	var origin = s.eye_position()
	var ray = s.sight_direction()
	var nearest = 40.0
	var struck = {}
	for prism in prisms:
		var node = prism.node
		var i = prism.id
		var angle = time * (0.66 if storm else 0.42) + i * 2.1
		var point = RIDGE + Vector2((i - 1) * 6.6 + sin(angle) * 2.4, cos(angle) * 2.1)
		node.position = w.level.on_floor(point, 5.4 + 1.25 * sin(angle * 1.7))
		node.rotation.y = angle
		if not shot:
			continue
		var span = node.position - origin
		var depth = ray.dot(span)
		if depth < 0 or depth > nearest or (span - ray * depth).length() > 1.19:
			continue
		if origin.distance_to(w.field.pistol_target) + 0.62 < depth or not w.level.line_of_sight(s.pos, point):
			continue
		nearest = depth
		struck = prism
	if struck.is_empty():
		return
	hits.append(struck.id)
	prisms.erase(struck)
	w.field.pistol_target = struck.node.position
	w.field._burst(struck.node.position, w.SKY, 22, 0.1, 3.1)
	struck.node.queue_free()
	if hits.size() == 3:
		w.place_find(A.STAPLES[3], RIDGE, w.SKY)
		w.say("Sky lens   ·   Landed beneath the prisms", w.SKY)
	else:
		w.say("Prisms   ·   %d of 3" % hits.size(), w.SKY)


func tracks(w, start: Vector2, end: Vector2) -> void:
	# Use the actual collision links, including the lander. A track must never point into a cliff.
	var path = w.level.distances(w.level.cell_at(end))
	var here = w.level.cell_at(start)
	var step = 0
	while here != w.level.cell_at(end) and step < 165:
		var p = w.level.downhill(here, path)
		var next = w.level.cell_at(p)
		if next == here:
			break
		if step % 3 == 0:
			var dir = Vector2(next - here)
			for signum in [-1, 1]:
				var at = p + signum * (dir.orthogonal() * 0.3 + dir * 0.22)
				var pebble = w.facet(0.125, w.GOLD, w.field.world)
				pebble.position = w.level.on_floor(at, 0.09)
				pebble.scale = Vector3(1.0, 0.6, 1.65)
				pebble.rotation.y = atan2(dir.x, dir.y)
		here = next
		step += 1


func refuge(w) -> void:
	var p = A.REFUGES[w.zone]
	w.add_wildlife(w.calf, p, 1.02)
	var calf = w.wildlife.back()
	calf.noted = w.trip.families.has(w.calf)
	if calf.noted:
		w.place_find(A.GIFTS[A.MIGRANTS.find(w.calf)], p, w.GOLD)
		pet(w, w.calf, p + Vector2(1.9, 0), 1.9)
	else:
		tracks(w, A.INLETS[w.zone][0], p)
	for i in 4:
		art.bloom(w, p + Vector2.from_angle(0.78 + i * 1.57) * 2.6, w.GOLD, 0.69)


func young(w, a, dt: float) -> void:
	var target = a.home
	var gap = w.sim.pos.distance_to(a.at)
	if a.fear > 0 or gap < 2.5:
		target = a.home + w.sim.pos.direction_to(a.home) * 3.5
	elif not a.noted and not w.field._down(MOUSE_BUTTON_RIGHT):
		target = a.home + Vector2.from_angle(w.sim.time * 0.6) * 1.85
	var next = a.at.move_toward(target, dt * (4.3 if a.fear > 0 else 1.4))
	if w.level.is_open(w.level.cell_at(next)):
		a.at = next
	if gap < 16 and not noticed and not a.noted:
		noticed = true
		w.say("A calf   ·   Approach quietly and hold still", w.GOLD)
