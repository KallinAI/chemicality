extends RefCounted
## One committed attack per clearing. Once announced, it cannot home in,
## turn, or hit twice. World geometry and collision share the same clock.
const RED = Color("#ff5433")
const REACH := 23.0
var mark: MeshInstance3D
var origin: Vector2
var axis: Vector2
var length: float
var width: float
var damage: float
var age: float
var delay: float
var speed: float


func clear():
	if mark:
		mark.queue_free()
		mark = null


func begin(w, source, stage, seconds):
	origin = source
	mark = MeshInstance3D.new()
	var plane = PlaneMesh.new()
	plane.size = Vector2.ONE
	# Keep the edges of danger zones visible across ramp transitions.
	plane.subdivide_width = 64
	plane.subdivide_depth = 64 if speed > 0 else 12
	var material = ShaderMaterial.new()
	material.shader = preload("res://scripts/stages/strike.gdshader")
	material.set_shader_parameter("grade", w.level.grade_parameters())
	material.set_shader_parameter("wave", speed > 0)
	plane.material = material
	mark.mesh = plane
	w.field.world.add_child(mark)
	age = 0.0
	delay = seconds
	damage = 20 + stage * 2
	w.hint_left = 0


func lane(w, source: Vector2, target: Vector2, stage: int):
	if mark:
		return
	axis = source.direction_to(target) if source.distance_to(target) > .5 else w.sim.forward()
	length = source.distance_to(target) + 13.0
	width = 2.65 + .2 * stage
	speed = 0
	begin(w, source - axis * 5, stage, 1.48 - stage * .12)
	mark.position = w.level.on_floor(origin + axis * length * .5, .048)
	mark.rotation.y = -axis.angle()
	mark.scale = Vector3(length, 1, width * 2)
	mark.mesh.material.set_shader_parameter("repeats", maxf(3, roundf(length / 3.4)))


func wave(w, source: Vector2, stage: int):
	if mark:
		return
	speed = 9.5 + stage
	begin(w, source, stage, 1.15 - .08 * stage)
	mark.position = w.level.on_floor(origin, .063)
	mark.scale = Vector3(REACH * 2.1, 1, REACH * 2.1)
	w.field._burst(w.level.on_floor(origin, .55), RED, 18, .18, 3)


func in_lane(at: Vector2):
	var v = at - origin
	return v.dot(axis) >= 0 and v.dot(axis) <= length and absf(v.cross(axis)) < width


func cue(at: Vector2) -> String:
	if not mark:
		return ""
	if speed > 0:
		var gap = origin.distance_to(at)
		var eta = delay + gap / speed - age
		if gap <= REACH and eta <= 1.55:
			return "Space   ·   Dash through the wave   ·   %.1f s" % maxf(.1, eta)
	elif in_lane(at):
		return "Sidestep the red strip   ·   %.1f s" % maxf(.1, delay - age)
	return ""


func step(w, dt: float):
	if not mark:
		return
	age += dt
	var at = w.sim.pos
	if speed > 0:
		var radius = (age - delay) * speed
		mark.mesh.material.set_shader_parameter("radius", maxf(0, radius) / (REACH * 1.05))
		if radius < 0 or (radius < REACH and origin.distance_to(at) > radius):
			return
		if origin.distance_to(at) <= REACH:
			w.sim._hurt(damage, origin)
			w.field._burst(w.level.on_floor(at, .4), RED, 10, .14, 2.5)
	else:
		mark.mesh.material.set_shader_parameter("progress", minf(1, age / delay))
		if age < delay:
			return
		for i in 8:
			var p = origin + axis * length * ((i + .5) / 8)
			w.field._burst(w.level.on_floor(p, .3), RED, 6, .22, 3)
		if in_lane(at):
			w.sim._hurt(damage, origin)
		_hit_pack(w)
	clear()


## The strip locks at the start of the warning. Draw ground enemies onto
## it, then sidestep. The blast samples their feet once, just like the pilot.
func _hit_pack(w):
	var s = w.sim
	var caught = 0
	for e in s.enemies.duplicate():
		if e.has("flight") or not in_lane(e.pos) or not w.level.line_of_sight(origin + axis * 5, e.pos):
			continue
		e.awake = true
		e.flash = .1
		s._damage(e, damage, false, s.Strike.PISTOL)
		w.field._burst(w.level.on_floor(e.pos, .5), RED, 6, .08, 2)
		if e.hp <= 0:
			s._kill(e, s.Strike.PISTOL)
		caught += 1
	if caught:
		w.say("Ridge gun   ·   %d caught" % caught, w.MINT)
