extends RefCounted
## Frame the pilot from behind and keep the shot aligned with the lens.
const Sim = preload("res://scripts/scavenge/sim.gd")
const ARM := Sim.SHOULDER_HOME.z
const SHOULDER := -Sim.SHOULDER_HOME.x
const LIFT := Sim.SHOULDER_HOME.y
const SKIN := 0.25
const MIN_DISTANCE := 0.78
const RETRACT_SPEED := 9.0

var reach := 1.0
var focus: Vector3
var _offset := Vector3.ZERO


func reset() -> void:
	reach = 1.0
	_offset = Vector3.ZERO


func frame(camera: Camera3D, sim: Sim, dt: float) -> void:
	var eye := sim.eye_position()
	var forward := sim.sight_direction()
	var right := forward.cross(Vector3.UP).normalized()
	# Keep the lens independent of whoever crosses the sights. Zoom only
	# changes field of view. Resolve shot depth when the trigger fires.
	camera.position = _shoulder(sim, eye, Basis(right, right.cross(forward), -forward), dt)
	sim.shoulder_offset = _offset
	focus = camera.position + sim.reticle_direction() * Sim.LOCAL_AIM.length()
	camera.look_at(focus)


func _shoulder(sim: Sim, eye: Vector3, axes: Basis, dt: float) -> Vector3:
	# Filtering in view space keeps mouse turns immediate as the arm recovers.
	var previous := axes * _offset
	var target := _find_offset(sim, eye, axes)
	if _offset != Vector3.ZERO and previous.distance_squared_to(target) > 0.0001:
		var next := previous.lerp(target, 1.0 - exp(-dt * 9.0))
		next = previous.move_toward(next, RETRACT_SPEED * dt)
		target = next if _fits(sim, eye, next) else _slide(sim, eye, previous, next, target, dt)
	_offset = axes.transposed() * target
	reach = clampf(_offset.z / ARM, 0.0, 1.0)
	return eye + target


func _slide(sim: Sim, eye: Vector3, previous: Vector3, blocked: Vector3, safe: Vector3, dt: float) -> Vector3:
	# A grazing corner can shorten the ray by metres in a frame. Slide along
	# the wall, or retract only as far as needed to see the target again.
	for axis in [Vector3.AXIS_X, Vector3.AXIS_Z]:
		var slide := blocked
		slide[axis] = move_toward(previous[axis], 0.0, 10.0 * dt)
		if _fits(sim, eye, slide):
			return slide
	for i in 4:
		var middle := blocked.lerp(safe, 0.5)
		if _fits(sim, eye, middle):
			safe = middle
		else:
			blocked = middle
	return safe


func _fits(sim: Sim, eye: Vector3, offset: Vector3) -> bool:
	# The grid sweep gives the arm room to slow down. A corner grazing
	# that margin needn't force a cut while the actual lens still fits.
	var length := offset.length() + 0.10
	var dir := offset.normalized()
	if sim.static_impact.is_valid() and sim.static_impact.call(eye, dir, length) < length:
		return false
	return true


func _find_offset(sim: Sim, eye: Vector3, axes: Basis) -> Vector3:
	# Keep the boom independent of hit depth. A passing creature may cross
	# the eye ray at zero distance for one frame.
	var high := Vector3.UP * 1.48
	for i in 3:
		var amount := 1.0 - 0.5 * i
		var offset := axes * Vector3(-SHOULDER * amount, lerpf(1.20, LIFT, amount), ARM)
		var end := sim.pos + Vector2(offset.x, offset.z)
		offset.y = maxf(offset.y, sim.level.floor_height(end) + 0.46 - eye.y)
		var fit := _clearance(sim, eye, offset)
		if fit < 1.0:
			offset = high.lerp(offset, fit)
			offset *= _clearance(sim, eye, offset)
		if offset.length_squared() >= MIN_DISTANCE * MIN_DISTANCE:
			return offset
	return high * _clearance(sim, eye, high)


func _clearance(sim: Sim, eye: Vector3, offset: Vector3) -> float:
	var level := sim.level
	var length := offset.length()
	if length < 0.001:
		return 0.0
	var direction := offset / length
	var safe := length
	if sim.static_impact.is_valid():
		var contact: float = sim.static_impact.call(eye, direction, length + SKIN)
		safe = clampf(contact - SKIN, 0.0, length)
	var flat := Vector2(direction.x, direction.z)
	if level.sweep_bounds_open(sim.pos, sim.pos + flat * safe, SKIN):
		return safe / length
	# A ray alone can graze a corner while part of the near plane crosses it.
	var samples := ceili(safe / SKIN)
	for i in range(1, samples + 1):
		var at := sim.pos + flat * (safe * i / samples)
		if not level.footprint_open(at, SKIN) or level.lander_blocks(at, SKIN):
			var low := safe * (i - 1) / samples
			var high := safe * i / samples
			for j in 3:
				var mid := (low + high) * 0.5
				at = sim.pos + flat * mid
				if level.footprint_open(at, SKIN) and not level.lander_blocks(at, SKIN):
					low = mid
				else:
					high = mid
			return low / length
	return safe / length
