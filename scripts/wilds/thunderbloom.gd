extends RefCounted
## A plant in the habitat is also a trap. The pilot can spend one shot
## now or wait for pursuers to cluster. It never detonates on proximity.
const VIOLET := Color("#af71ff")
const PLUM := Color("#46265a")
const RADIUS := 7.0
var at: Vector2
var core
var head
var pulse
var firing := false
var spent := false
var age := 0.0
var last_shot := -1.0
var aimed := false
var caught := 0


func plant(w, a, p, used):
	at = p
	spent = used
	var root = a.pivot(w, at)
	for i in 6:
		var dir = Vector2.from_angle(i * PI / 3)
		var blade = a.piece(root, "bud", Vector3(dir.x, .38, dir.y) * .77, Vector3(.73, 2.12, .46), PLUM)
		blade.basis = Basis(Vector3.UP, atan2(dir.x, dir.y)) * blade.basis
		blade.rotate_object_local(Vector3.RIGHT, 1.08)
	if spent:
		return
	a.piece(root, "post", Vector3.UP * .65, Vector3(.21, 1.3, .21), PLUM)
	head = a.pivot(w, at, 1.58)
	core = w.facet(.79, VIOLET, head)
	core.mesh.material.emission_energy_multiplier = .48
	for i in 6:
		var rad = i * PI / 3
		var petal = a.piece(head, "bud", Vector3(cos(rad) * .61, -.34, sin(rad) * .61), Vector3(.44, 1.14, .31), PLUM)
		petal.basis = Basis(Vector3.UP, PI / 2 - rad) * petal.basis
		petal.rotate_object_local(Vector3.RIGHT, .52)
	for i in [-1, 1]:
		a.piece(head, "hoop", Vector3.ZERO, Vector3.ONE * 2.15, VIOLET, .9, Vector3(i * .72, 0, .18))
	pulse = a.ring(w, at, RADIUS, Color(VIOLET, .86))
	pulse.hide()
	last_shot = w.sim.last_shot


func step(w, dt):
	var s = w.sim
	if spent:
		aimed = false
		if firing:
			age += dt
			pulse.mesh.material.set_shader_parameter("fuse_remaining", minf(1, age / .33))
			if age >= .46:
				firing = false
				pulse.hide()
		return
	var shot = s.last_shot > last_shot
	last_shot = s.last_shot
	aimed = false
	pulse.hide()
	if s.pos.distance_squared_to(at) > 32 * 32:
		return
	head.rotation.y = s.time * 1.2
	var eye = s.eye_position()
	var delta = head.position - eye
	var ray = s.sight_direction()
	var depth = ray.dot(delta)
	if depth <= 0 or (delta - ray * depth).length() > 1.04 or not w.level.line_of_sight(s.pos, at):
		return
	aimed = true
	pulse.show()
	if not shot or depth > eye.distance_to(w.field.pistol_target) + .8:
		return
	w.field.pistol_target = head.position
	spent = true
	firing = true
	aimed = false
	head.hide()
	w.field._burst(head.position, VIOLET, 32, .2, 5.5)
	# Sample once at the moment of the shot. The wave is just feedback.
	for e in s.enemies.duplicate():
		if e.hp <= 0 or e.guardian or e.get("dormant", false) or e.get("channeling", false):
			continue
		if e.pos.distance_to(at) > RADIUS or not w.level.line_of_sight(e.pos, at):
			continue
		e.awake = true
		e.stagger = maxf(2.4, e.stagger)
		e.windup = 0.0
		e.flash = .2
		if e.charge_state != "":
			s._end_charge(e)
		s._damage(e, 35.0, false, s.Strike.PISTOL)
		w.field._burst(w.level.on_floor(e.pos, s.aim_height(e)), VIOLET, 12, .13, 3)
		if e.hp <= 0:
			s._kill(e, s.Strike.PISTOL)
		caught += 1
	if caught:
		w.say("Thunderbloom   ·   %d caught" % caught, w.SKY)
	else:
		w.say("Thunderbloom   ·   No enemies in range", w.GOLD)
