extends RefCounted
## A weapon belongs to the outing until the player brings it home.
const Art = preload("res://scripts/wilds/landmarks.gd")
const NAMES = preload("res://scripts/wilds/journal.gd").WEAPONS
const TIPS = ["Steady fire", "Chains between enemies", "Aim for weak spots", "Seven shots at close range"]
const TINT = [Color("#77dfef"), Color("#55efac"), Color("#ae9bff"), Color("#ff8848")]
const PROFILES = [
	{},
	{
		"damage": 8.0,
		"cooldown": .14,
		"heat_per_shot": .06,
		"stagger": .06,
		"knockback": .09,
		"arc_range": 6.25,
		"arc_share": .8
	},
	{"damage": 34.0, "cooldown": .72, "heat_per_shot": .23, "weak_mult": 3.3, "cool_delay": .58, "knockback": .68},
	{"damage": 16.0, "cooldown": .71, "heat_per_shot": .27, "cool_delay": .59, "spread": .065, "knockback": .48}
]
const IRON = Color("#243743")
const BRASS = Color("#ba8055")
var art = Art.new()
var cases = []
var stock: Dictionary
var walk_speed: float
var acceleration: float
var braking: float
var stride := 0.0
var mount
var muzzle
var gun = 0


func fit_weapon(w, index):
	var s = w.sim
	# The field simulator can share its config with camp. Never alter its defaults.
	s.cfg = s.cfg.duplicate()
	s.cfg.player = s.cfg.player.duplicate()
	walk_speed = s.cfg.player.speed
	acceleration = s.cfg.player.acceleration
	braking = s.cfg.player.braking
	stock = s.cfg.pistol.duplicate()
	muzzle = w.field.pilot.port.position
	equip(w, index)


func prepare(w):
	fit_weapon(w, w.trip.weapon)
	if w.reserve:
		var r = w.reserve
		var offer = (r.index + r.sector) % 3
		# The first case sits beside the fork. The second is behind the central patrol.
		place(w, r.shelter + Vector2(3.4, 1), 1 + offer, [])
		place(w, r.spring, 1 + (offer + 1) % 3, r.patrol)
	else:
		var pack = w.flocks[[2, 0, 0, 0][w.zone]]
		place(w, pack.front().pos, 1 + [0, 1, 2, 1][w.zone], pack)


func equip(w, index):
	gun = index
	w.trip.weapon = index
	w.sim.cfg.pistol = stock.merged(PROFILES[index], true)
	var pilot = w.field.pilot
	if is_instance_valid(mount):
		mount.hide()
		mount.queue_free()
	pilot.port.position = muzzle
	if index == 0:
		return
	mount = Node3D.new()
	pilot.pistol.add_child(mount)
	mount.position = Vector3(0, .078, -.18)
	var length = barrel(mount, index)
	pilot.port.position.z = mount.position.z - length


func cycle(w):
	var options = w.journal.weapons + w.trip.found
	var next = options[(options.find(gun) + 1) % options.size()]
	equip(w, next)
	if w.mode == "camp":
		w.journal.weapon = next
		w.say(NAMES[next] + "   ·   " + TIPS[next], TINT[next])


# Build the same silhouette on the rack and on the pilot's working weapon.
func barrel(parent, index):
	var color = TINT[index]
	var length = [.18, .37, .68, .32][index]
	var axis = Vector3(PI / 2, 0, 0)
	art.piece(parent, "beam", Vector3(0, 0, -.09), Vector3(.16, .15, .28), IRON)
	if index == 1:
		art.piece(parent, "post", Vector3(0, 0, -.23), Vector3(.15, .28, .15), IRON, 0, axis)
		for i in 5:
			art.piece(parent, "hoop", Vector3(0, 0, -.12 - .052 * i), Vector3.ONE * .205, color, 1.1, axis)
	elif index == 2:
		art.piece(parent, "beam", Vector3(0, 0, -.38), Vector3(.1, .1, .59), IRON)
		art.piece(parent, "post", Vector3(0, .12, -.08), Vector3(.106, .29, .106), BRASS, 0, axis)
		art.piece(parent, "post", Vector3(0, .12, .07), Vector3(.089, .015, .089), color, .85, axis)
		for side in [-1, 1]:
			art.piece(parent, "beam", Vector3(.053 * side, 0, -.42), Vector3(.02, .034, .42), color, .8)
	else:
		for side in [-1, 1]:
			art.piece(parent, "post", Vector3(.078 * side, .018, -.15), Vector3(.14, .34, .14), IRON, 0, axis)
			for z in [-.21, -.29]:
				art.piece(parent, "hoop", Vector3(.078 * side, .018, z), Vector3.ONE * .175, color, .96, axis)
		art.piece(parent, "beam", Vector3(0, -.084, -.15), Vector3(.27, .06, .19), BRASS)
	return length


func place(w, at, index, guards):
	if index in w.journal.weapons or index in w.trip.found:
		return
	var color = TINT[index]
	var root = art.pivot(w, at)
	art.piece(root, "post", Vector3.UP * .27, Vector3(2.4, .54, 2.4), IRON)
	art.piece(root, "hoop", Vector3.UP * .56, Vector3.ONE * 2.26, color, .85)
	for x in [-1, 1]:
		art.piece(root, "beam", Vector3(x * .94, 1.22, 0), Vector3(.19, 2.45, .3), BRASS)
		art.piece(root, "beam", Vector3(x * .94, 2.02, 0), Vector3(.205, .78, .31), color, 1.1)
	var display = Node3D.new()
	root.add_child(display)
	display.scale = Vector3.ONE * 1.9
	art.piece(display, "beam", Vector3(0, 0, .17), Vector3(.14, .14, .39), BRASS)
	art.piece(display, "beam", Vector3(0, -.12, .25), Vector3(.1, .24, .12), IRON, 0, Vector3(-.35, 0, 0))
	barrel(display, index)
	var ring = art.ring(w, at, 2.15, color)
	cases.append(
		{
			"at": at,
			"index": index,
			"guards": guards,
			"root": root,
			"display": display,
			"ring": ring,
			"near": false,
			"locked": false
		}
	)


func run_trail(w, dt):
	var s = w.sim
	var r = w.reserve
	var clear = r.priority < 0 and w.in_danger <= 0 and not s.firing and not w.field._down(MOUSE_BUTTON_RIGHT)
	if not clear or not w.field._down(KEY_W):
		stride = 0
	elif s.velocity.dot(s.forward()) > 1.0:
		stride = minf(1.9, stride + dt)
	else:
		# Carry speed through a turn but never build it by pushing on a wall.
		stride = maxf(0, stride - dt * 2)
	var approach = 1.0
	if stride > .18:
		for box in cases:
			approach = minf(approach, smoothstep(2.0, 7.5, s.pos.distance_to(box.at)))
		for goal in r.ports + [w.nearest_return()]:
			approach = minf(approach, smoothstep(3.0, 8.5, s.pos.distance_to(goal)))
	var breeze = .76 * smoothstep(0, .75, r.trail.wind)
	var boost = (1.36 + breeze) * smoothstep(.18, 1.9, stride) * approach
	# Preserve the stopping distance and response time on narrow paths.
	var ratio = maxf(1 + boost, s.velocity.length() / walk_speed)
	s.cfg.player.speed = walk_speed * (1.0 + boost)
	s.cfg.player.acceleration = acceleration * ratio
	s.cfg.player.braking = braking * ratio * ratio


func step(w, dt):
	var s = w.sim
	if w.reserve:
		run_trail(w, dt)
	for box in cases:
		box.display.position.y = 1.63 + .13 * sin(s.time * 2)
		box.display.rotation.y = s.time * .88
		var d = box.at.distance_to(s.pos)
		if d > 12:
			box.near = false
			continue
		var blocked = box.guards.any(func(e): return e.hp > 0)
		var index = box.index
		if not box.near or box.locked != blocked:
			box.near = true
			box.locked = blocked
			w.say(
				NAMES[index] + ("   ·   Defeat the guards" if blocked else "   ·   Walk onto the stand to equip"), TINT[index]
			)
		if d > 2.15 or blocked:
			continue
		equip(w, index)
		if w.reserve and w.reserve.trail.goal == box.at:
			w.reserve.trail.clear()
		w.trip.found.append(index)
		s.pistol_heat = 0.0
		s.overheated = false
		w.field._burst(w.level.on_floor(box.at, 1.3), TINT[index], 17, .1, 2.9)
		w.say(NAMES[index] + "   ·   " + TIPS[index] + "   ·   Return safely to keep", TINT[index])
		box.root.queue_free()
		box.ring.queue_free()
		cases.erase(box)
		break


func draw_cases(ui, project: Callable):
	for box in cases:
		var p = project.call(box.at)
		var tint = TINT[box.index]
		ui.draw_circle(p, 5.6, IRON)
		ui.draw_rect(Rect2(p - Vector2(3, 3), Vector2(6, 6)), tint)
		ui.label("Gun", p.x, p.y - 7, 8, tint, 1, true)
