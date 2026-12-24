extends RefCounted
## A clearing uses existing study, movement, dash and pistol input. Timed
## attempts restart on leaving. Earned objectives are held until extraction.
const Park = preload("res://scripts/wilds/sanctuary.gd")
const Wild = preload("res://scripts/scavenge/wild_view.gd")
const BLUE = Color("#65dfff")
const GOLD = Color("#ffbe45")
const GREEN = Color("#67f6a9")
const RED = Color("#ff6148")
const INK = Color("#34404d")
const PROMPTS = [
	"Study the stray, then lead it to green",
	"Carry gold pollen to each blue flower",
	"Hold still and study all three from 8–20 m",
	"Collect blue buds between surges",
	"Follow the tracks and study for 3 s",
	"Gold spire first, then the glowing hoops",
	"Watch the flashes, then shoot in order",
	"Shoot all four amber cores",
	"Shoot to flip a light and its neighbors",
	"Dash through the glowing hoops in order",
	"Keep enemies out and hold the ring",
	"Bait a charge into both rocks or beat the Titan",
	"Defeat the pack",
	"Shoot both crystals, then defeat the fliers",
	"Protect the tree from eight red spores"
]
var kind: int
var slot: int
var center: Vector2
var variant: int
var active = false
var done = false
var group = []
var actors = []
var sites = []
var objects = []
var lights = []
var beacon
var tide
var bits = 0
var progress = 0
var pattern = []
var elapsed = 0.0
var left = 0.0
var last_shot = -10.0
var lock = -1
var focus = 0.0
var charge = 0.0
var faults = 0
var flash = -1
var last_pos: Vector2
var stage = 0
var show_until = 0.0


func _init(which: int, column: int, at: Vector2, seed_value: int):
	kind = which
	slot = column
	center = at
	variant = seed_value
	var rng = RandomNumberGenerator.new()
	rng.seed = variant
	for i in 4:
		pattern.append(rng.randi_range(0, 2))
	if pattern[1] == pattern[0]:
		pattern[1] = (pattern[0] + 1) % 3
	if pattern[2] == pattern[1]:
		pattern[2] = (pattern[1] + 2) % 3
	if kind == 8:
		bits = [0, 3, 5, 6, 9, 10, 12][variant % 7]


func spawn(w) -> void:
	var kinds = []
	match kind:
		10:
			kinds = ["skitter", "crawler", "skitter", "crawler"]
		11:
			kinds = ["titan"]
		12:
			kinds = ["brute", "crawler", "skitter", "skitter", "shardwing"]
		13:
			kinds = ["shardwing", "shardwing"]
	if kinds.is_empty():
		return
	var pts = []
	for i in kinds.size():
		var angle = PI * 1.5 + i * TAU / kinds.size()
		pts.append(center + Vector2.from_angle(angle) * (13 if i == 0 or kind == 10 else 9))
	w.pack(kinds, pts)
	group = w.flocks.back()
	if kind == 11:
		var e = group.front()
		e.guardian = true
		e.hp = 690
		e.max_hp = e.hp
		e.damage = 32
		e.speed = 3.85
		e.charge = e.charge.merged({"range": [3.0, 25.0], "every": 3.0, "damage": 33.0, "speed": 21.0, "crash_stun": 2.4}, true)
		e.slam = e.slam.merged({"damage": 27.0, "windup": 0.86}, true)
	if kind == 13:
		for e in group:
			e.channeling = true


func save() -> Dictionary:
	return {"bits": bits, "progress": progress if kind in [0, 14] else 0, "charge": charge, "faults": faults}


func lit(w, p: Vector2, h: float, col: Color, radius: float):
	var node = w.facet(radius, col, w.field.world)
	node.position = w.level.on_floor(p, h)
	objects.append(node)
	return node


func animal(w, r, p: Vector2):
	var actor = Wild.new(w.game.model(r.id), p, w.level)
	w.field.world.add_child(actor)
	actor.rig.scale *= 1.75
	actor.skin.set_shader_parameter("shoulder_view", true)
	actors.append({"view": actor, "at": p, "start": p})


func place(w, r) -> void:
	var a = r.art
	stage = r.sector
	# Later crossings use a longer echo sequence and a steeper orbit.
	if kind == 6:
		if stage == 0:
			pattern.resize(3)
		elif stage == 2:
			pattern.append((pattern.back() + 1 + variant % 2) % 3)
	done = (int(w.trip.work.get(r.sector, 0)) & (1 << slot)) != 0
	if w.recalled.has("tasks"):
		var saved = w.recalled.tasks[slot]
		bits = saved.bits
		progress = saved.progress
		charge = saved.charge
		faults = saved.faults
	var tint = r.COLORS[slot]
	var mark = center + Vector2(0, -16)
	beacon = a.pivot(w, mark)
	a.piece(beacon, "post", Vector3.UP * 3.8, Vector3(.36, 8, .36), INK)
	for hand in [-1, 1]:
		var x = hand * 2.4
		var lean = hand * .38
		a.piece(beacon, "post", Vector3(x, 3.4, 0), Vector3(.84, 9, .84), INK, 0, Vector3(0, 0, lean))
		a.piece(beacon, "post", Vector3(x * 1.07, 3.4, .16), Vector3(.26, 9.36, .26), tint, .54, Vector3(0, 0, lean))
		a.piece(beacon, "bud", Vector3(x * 1.43, 1.13, 0), Vector3(2.4, 3.45, 2.4), a.TRIM, .03)
	for i in slot + 1:
		a.piece(
			beacon, "hoop", Vector3.UP * (8.0 + i * 1.25), Vector3.ONE * (4.4 - i * .83), tint, 1.5, Vector3(.19, i * .5, 0)
		)
	a.piece(beacon, "bud", Vector3.UP * 9, Vector3(1.5, 5.7, 1.5), tint, .55)
	if slot == 0:
		for h in [-1, 1]:
			a.piece(beacon, "bud", Vector3(1.45 * h, 8.65, 0), Vector3(1.65, 6.45, 1.65), tint, .35, Vector3(0, 0, -h * .93))
	elif slot == 1:
		a.piece(beacon, "beam", Vector3.UP * 10, Vector3(3.24, 3.24, .7), INK, .0, Vector3(0, 0, PI / 4))
		a.piece(beacon, "beam", Vector3.UP * 10, Vector3(2.45, 2.45, .86), tint, .52, Vector3(0, 0, PI / 4))
	else:
		for h in [-1, 1]:
			a.piece(beacon, "beam", Vector3(1.15 * h, 9.14, 0), Vector3(.8, 5.4, .7), tint, .51, Vector3(0, 0, h * -.55))
	for i in 6:
		a.bloom(w, mark + Vector2.from_angle(i * TAU / 6) * 1.95, tint, 1.2)
	if done:
		if kind == 13:
			for e in group:
				e.channeling = false
		beacon.scale = Vector3.ONE * .37
		return
	var flip = 1 if variant % 2 else -1
	match kind:
		0:
			sites = [center + Vector2(12 * flip, 11)]
			animal(w, r, center + Vector2(-10 * flip, -6))
			a.arch(w, sites[0], center, GREEN)
			a.ring(w, sites[0], 4, Color(GREEN, .8))
		1, 3:
			if kind == 1:
				for i in 4:
					a.bloom(w, center + Vector2.from_angle(i * PI / 2), GOLD, 2.0)
				a.ring(w, center, 2.5, Color(GOLD, .6))
			else:
				tide = a.ring(w, center, 16, Color(RED, .92))
				tide.hide()
			for i in 3:
				var p = center + Vector2.from_angle(i * TAU / 3 + variant % 12 * .28) * 12
				sites.append(p)
				var bud = a.bloom(w, p, BLUE, 2)
				objects.append(bud)
				bud.visible = (bits & (1 << i)) == 0
				a.ring(w, p, 2.15, Color(BLUE, .52))
		2:
			for i in 3:
				animal(w, r, center + Vector2.from_angle(i * TAU / 3 + variant) * 8.0)
		4:
			animal(w, r, center + Vector2(12, 0))
			for i in 8:
				var p = center + Vector2.from_angle(-i * .19) * 12
				lit(w, p, 0.18, GOLD, .19).scale = Vector3(.85, .54, 1.55)
		5, 9:
			sites = [
				center + Vector2(-12 * flip, 10),
				center + Vector2(11 * flip, 4),
				center + Vector2(-6 * flip, -9),
				center + Vector2(13 * flip, -12)
			]
			if kind == 5:
				w.shard(sites[0], GOLD, 4)
				a.ring(w, sites[0], 2.5, Color(GOLD, .7))
			for i in 4:
				if i > 0:
					for step_index in 6:
						var path_point = sites[i - 1].lerp(sites[i], (step_index + 1) / 7.0)
						w.shard(path_point, BLUE, .37 + .14 * step_index)
				var parent = a.pivot(w, sites[i])
				objects.append(parent)
				if kind == 5 and i == 0:
					continue
				var dir = sites[i] - sites[i - 1] if i else Vector2.UP
				parent.rotation.y = atan2(dir.x, dir.y)
				for col in [INK, GOLD]:
					var hoop = a.piece(
						parent,
						"hoop",
						Vector3.UP * 1.75,
						Vector3.ONE * 4.8,
						col,
						.95 if col == GOLD else 0.0,
						Vector3(PI / 2, 0, 0)
					)
					if col == GOLD:
						hoop.scale *= 1.06
				a.ring(w, sites[i], 2.45, Color(BLUE, .65))
			highlight_gate()
		6, 7, 8, 13:
			var n = 3 if kind == 6 else (2 if kind == 13 else 4)
			for i in n:
				var p = center + Vector2((i - (n - 1) * .5) * 6.3, -3)
				sites.append(p)
				var h = 3 if kind in [6, 8] else 5
				if kind in [6, 8]:
					var pillar = a.pivot(w, p)
					a.piece(pillar, "post", Vector3.UP, Vector3(1.3, 2.1, 1.3), INK)
					a.piece(pillar, "hoop", Vector3.UP * h, Vector3.ONE * 3.26, BLUE, .6, Vector3(PI / 2, 0, 0))
					var glow = w.facet(1.11, GOLD, w.field.world)
					glow.position = w.level.on_floor(p, h)
					glow.visible = kind == 8 and (bits & (1 << i)) != 0
					lights.append(glow)
				var core = lit(w, p, h, BLUE if kind in [6, 8] else GOLD, 1.02)
				# Dark bands keep bright targets legible against the sky.
				if kind in [7, 13]:
					a.piece(core, "hoop", Vector3.ZERO, Vector3.ONE * 2.51, INK, .0, Vector3(.39, 0, .3))
					a.piece(core, "hoop", Vector3.ZERO, Vector3.ONE * 2.52, INK, .0, Vector3(PI / 2, .3, .1))
					a.piece(core, "hoop", Vector3.ZERO, Vector3.ONE * 2.5, INK, .0, Vector3(0, .3, PI / 2))
					core.mesh.material.emission_energy_multiplier = .46
				if kind in [7, 13]:
					core.visible = (bits & (1 << i)) == 0
			if kind == 13 and bits == 3:
				for e in group:
					e.channeling = false
		10:
			a.ring(w, center, 6.5, Color(GREEN, .9))
			for i in 7:
				var p = center + Vector2.from_angle(i * TAU / 7) * 6.4
				lights.append(a.bloom(w, p, GREEN, .82))
				lights.back().hide()
			animal(w, r, center)
		11:
			for i in 2:
				var p = center + Vector2(-4 + 8 * i, -3 + i * 6)
				sites.append(p)
				var spire = a.pivot(w, p)
				a.piece(spire, "bud", Vector3.UP * 1.84, Vector3(3.3, 5.3, 3.3), GOLD, .68)
				a.piece(spire, "hoop", Vector3.UP * 1.05, Vector3.ONE * 3.8, RED, .65, Vector3(.3, 0, .2))
				objects.append(spire)
				spire.visible = (bits & (1 << i)) == 0
		12:
			for i in 5:
				w.shard(center + Vector2.from_angle(i * TAU / 5) * 14.5, RED, 2.5)
		14:
			a.bloom(w, center, GREEN, 3.6)
			a.ring(w, center, 7.2, Color(GREEN, .77))
			for i in 3:
				lit(w, center, 3.6, RED, .84).hide()
				sites.append(-float(i) * 2)
	for actor in actors:
		actor.view.pose(actor.at, w.sim.pos, w.sim.time, .01, 0, 0, false)


func leave(_w):
	active = false
	lock = -1
	focus = 0.0
	elapsed = 0.0
	left = 0.0
	if kind == 3:
		tide.hide()
	if kind in [5, 6, 9]:
		progress = 0
	if kind in [5, 9]:
		highlight_gate()


func prompt() -> String:
	return PROMPTS[kind]


func status() -> String:
	match kind:
		0:
			return "Walk to the green arch" if progress else "Study the stray"
		1:
			return (
				("%d/3   ·   Pollen %ds" % [Park.bits(bits), ceili(left)])
				if left > 0
				else "%d/3   ·   Collect gold pollen" % Park.bits(bits)
			)
		2:
			return "%d/3   ·   Hold still at 8–20 m" % Park.bits(bits)
		3:
			return "%d/3   ·   %s" % [Park.bits(bits), "Surge   ·   Dash" if tide.visible else "Low tide"]
		5, 9:
			return "%d/4   ·   %ds" % [progress, ceili(left)] if progress else ""
		6:
			return "Watch" if elapsed < show_until else "Shoot   ·   %d/%d" % [progress, pattern.size()]
		7, 8:
			return "%d/4" % [Park.bits(bits) + int(bits >= 8)]
		10:
			return "Nest shield   %d%%" % int(charge * 100 / 7)
		11:
			return "Basalt   %d/2" % Park.bits(bits)
		12:
			return "%d left" % group.filter(func(e): return e.hp > 0).size()
		13:
			return "%d/2 crystals" % Park.bits(bits) if bits != 3 else "Defeat the fliers"
		14:
			return "%d/8 stopped   ·   %d/3 hits" % [progress, faults]
	return ""


func finish(w, r):
	if done:
		return
	done = true
	active = false
	focus = 0
	beacon.scale = Vector3.ONE * .37
	if kind == 3:
		tide.hide()
	if kind in [7, 11, 13, 14]:
		for obj in objects:
			obj.hide()
	for glow in lights:
		glow.show()
	w.field._burst(w.level.on_floor(w.sim.pos, 1.4), GREEN, 22, .13, 2.8)
	r.complete(w, slot)


func step(w, r, dt: float, gap: float):
	var s = w.sim
	if not active:
		active = true
		last_pos = s.pos
		last_shot = s.last_shot
		if kind == 6:
			show_until = 1.0 + pattern.size() * .9
	elapsed += dt
	left = maxf(0, left - dt)
	match kind:
		0, 2, 4:
			study(w, r, dt)
		1, 3:
			garden(w, r, gap, dt)
		5, 9:
			relay(w, r)
		6, 7, 8:
			shooting(w, r)
		10, 11, 12, 13:
			defend(w, r, gap, dt)
		14:
			swarm(w, r, gap, dt)
	last_shot = s.last_shot
	last_pos = s.pos


func study(w, r, dt):
	var s = w.sim
	var aimed = -1
	var best = 1.0
	for i in actors.size():
		var a = actors[i]
		var gap = s.pos.distance_to(a.at)
		if kind == 0 and progress == 1:
			if gap > 14 and left <= 0:
				w.say("Wait for the stray   ·   Go back a few steps", w.GOLD)
				left = 5
			if gap <= 14.0 and gap > 1.65 and s.pos.distance_to(center) < 23:
				a.at = a.at.move_toward(s.pos, dt * 5.2)
			if a.at.distance_to(sites[0]) < 4.5:
				finish(w, r)
		elif kind == 2:
			a.at = a.start + Vector2.from_angle(elapsed * .61 + i) * 2
		elif kind == 4:
			var angle = elapsed * .38
			a.at = center + Vector2.from_angle(angle) * 12
			for j in objects.size():
				var p = center + Vector2.from_angle(angle - j * .16 - .17) * 12
				objects[j].position = w.level.on_floor(p, .19)
				objects[j].rotation.y = -angle + j * .16
		a.view.pose(a.at, s.pos, s.time, dt, 0, 0, false)
		if done or (kind == 0 and progress == 1) or bits & (1 << i):
			continue
		if gap > 20 or (kind == 2 and (gap < 8 or s.velocity.length() > .4)):
			continue
		var aimed_at = w.level.on_floor(a.at, 1.1)
		if w.field.camera.is_position_behind(aimed_at) or not w.level.line_of_sight(s.pos, a.at):
			continue
		var miss = w.field.reticle.distance_to(w.field._project(aimed_at)) / clampf(470.0 / maxf(1, gap), 28, 100)
		if miss < best:
			best = miss
			aimed = i
	if aimed != lock:
		focus = 0.0
	lock = aimed
	if lock < 0 or not w.field._down(MOUSE_BUTTON_RIGHT) or s.firing:
		focus = 0.0
		return
	focus += dt / (3.0 if kind == 4 else 1.15)
	if focus < 1:
		return
	focus = 0
	bits |= 1 << lock
	w.field._burst(w.level.on_floor(actors[lock].at, 1), GREEN, 12, .15, 1.8)
	if kind == 0:
		progress = 1
		w.say("Stay close   ·   Lead it through the green arch", w.MINT)
	elif kind == 4 or bits == 7:
		finish(w, r)
	else:
		w.say("%d of 3 studied" % Park.bits(bits), w.MINT)


func garden(w, r, gap, dt):
	var s = w.sim
	if kind == 1:
		if gap < 2.6:
			left = 5.5
		if left <= 0:
			return
	else:
		var phase = fposmod(elapsed, 6.0)
		tide.visible = phase >= 3.8
		if phase >= 5.35 and phase - dt < 5.35 and gap < 16 and not s.dodging():
			s._hurt(18, center)
		if phase >= 4.8:
			return
	for i in 3:
		if bits & (1 << i) or s.pos.distance_to(sites[i]) > 2.35:
			continue
		bits |= 1 << i
		objects[i].hide()
		r.art.bloom(w, sites[i], GREEN, 1.6)
		w.field._burst(w.level.on_floor(sites[i], 1), GOLD, 14, .18, 2)
		left = 0
		if bits == 7:
			finish(w, r)


func highlight_gate():
	for i in 4:
		if objects[i].get_child_count():
			objects[i].get_child(1).visible = i == progress


func relay(w, r):
	if kind == 5 and progress > 0 and w.sim.pos.distance_to(sites[0]) < 2.55:
		progress = 1
		highlight_gate()
		left = 12.0
	if left <= 0 and progress > 0:
		progress = 0
		highlight_gate()
		w.say("Time ran out   ·   Try again", w.GOLD)
	var s = w.sim
	if kind == 9 and s.dash_time <= 0:
		return
	var spot = sites[progress]
	if Geometry2D.get_closest_point_to_segment(spot, last_pos, s.pos).distance_to(spot) > 2.55:
		return
	if progress == 0:
		left = 15.0 if kind == 9 else 12.0
	w.field._burst(w.level.on_floor(spot, 1.2), GOLD, 16, .12, 2)
	progress += 1
	highlight_gate()
	if progress == 4:
		finish(w, r)


# Use the same hit ray and occlusion as the pistol. A held button cannot
# retrigger a mirror until a new shot actually leaves the weapon.
func contact(w) -> int:
	var s = w.sim
	if s.last_shot <= last_shot:
		return -1
	var origin = s.eye_position()
	var ray = s.sight_direction()
	var best = minf(origin.distance_to(w.field.pistol_target) + 1.15, 40.0)
	var hit = -1
	for i in objects.size():
		var obj = objects[i]
		if not obj.visible:
			continue
		var delta = obj.position - origin
		var depth = delta.dot(ray)
		if depth <= 0 or depth > best or (delta - ray * depth).length() > 1.2:
			continue
		best = depth
		hit = i
	if hit >= 0:
		w.field.pistol_target = objects[hit].position
		w.field._burst(objects[hit].position, GOLD, 13, .13, 2.5)
	return hit


func shooting(w, r):
	if kind == 6:
		if w.sim.pos.distance_to(center) > 22 and progress == 0:
			show_until = elapsed + 1.0 + pattern.size() * .9
			return
		if elapsed < show_until:
			var t = elapsed - show_until + pattern.size() * .9
			var next = pattern[floori(t / .9)] if t >= 0 and t < pattern.size() * .9 and fposmod(t, .9) < .58 else -1
			for i in 3:
				lights[i].visible = i == next
			return
		for i in 3:
			lights[i].visible = i == flash and left > 0
	elif kind in [7, 13]:
		for i in objects.size():
			var angle = elapsed * (.73 + stage * .15 + i * .05) + TAU * i / objects.size()
			var p = center + Vector2(cos(angle) * 9.4, sin(angle) * 5.2)
			objects[i].position = w.level.on_floor(p, 5.6 + sin(angle * 2.1) * (1.72 + stage * .32))
	var index = contact(w)
	if index < 0:
		return
	match kind:
		6:
			if pattern[progress] == index:
				flash = index
				left = .35
				progress += 1
				if progress == pattern.size():
					finish(w, r)
			else:
				w.say("Watch again", w.GOLD)
				progress = 0
				show_until = elapsed + 1.0 + pattern.size() * .9
		8:
			bits ^= (1 << index) | (1 << posmod(index - 1, 4)) | (1 << posmod(index + 1, 4))
			for i in 4:
				lights[i].visible = (bits & (1 << i)) != 0
			if bits == 15:
				finish(w, r)
		7, 13:
			objects[index].hide()
			bits |= 1 << index
			if kind == 7 and bits == 15:
				finish(w, r)
			if kind == 13 and bits == 3:
				for e in group:
					e.channeling = false
					e.awake = true
				w.say("Shield down   ·   Watch the skies", w.GOLD)


func defend(w, r, gap, dt):
	var alive = group.filter(func(e): return e.hp > 0)
	if gap < 19:
		for e in alive:
			e.awake = true
	if kind == 10:
		var clear = alive.all(func(e): return center.distance_to(e.pos) > 6.5)
		if clear and gap < 6.5:
			charge += dt
		for i in 7:
			lights[i].visible = charge >= i + 1
		if charge >= 7:
			finish(w, r)
		return
	if alive.is_empty():
		finish(w, r)
		return
	if kind == 11:
		var bull = alive.front()
		if bull.charge_state != "run":
			return
		for i in 2:
			if bits & (1 << i) or bull.pos.distance_to(sites[i]) > 3.3:
				continue
			objects[i].hide()
			bits |= 1 << i
			w.sim._end_charge(bull)
			bull.stagger = 3.0
			w.field._burst(w.level.on_floor(sites[i], 1.8), GOLD, 24, .24, 5.3)
			if bits == 3:
				finish(w, r)
			else:
				w.say("One rock remains", w.GOLD)
			break
	elif kind == 13 and bits != 3:
		shooting(w, r)


func swarm(w, r, gap, dt):
	if gap > 19 and elapsed < 1.0:
		elapsed = 0.0
		return
	for i in 3:
		sites[i] += dt
		if sites[i] < 0:
			continue
		var t = sites[i] / (6.5 - .65 * stage)
		var angle = variant % 4 + i * TAU / 3 + t * 1.14
		var at = center + Vector2.from_angle(angle) * (1 - t) * 16
		objects[i].visible = true
		objects[i].position = w.level.on_floor(at, 3.5 + (1 - t) * 3.0 + sin(angle * 4) * .65)
		if t >= 1.0:
			w.field._burst(objects[i].position, RED, 14, .27, 3.1)
			objects[i].hide()
			sites[i] = -.85
			faults += 1
			if faults >= 3:
				progress = 0
				faults = 0
				w.say("Tree struck   ·   Defense restarted", w.RED)
	var index = contact(w)
	if index < 0:
		return
	objects[index].hide()
	sites[index] = -1.3
	progress += 1
	if progress == 8:
		finish(w, r)
