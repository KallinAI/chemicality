extends RefCounted
## Frame the pilot from behind. Project the combat ray onto this camera to keep
## the reticle on the actual target as the shoulder boom compresses near cover.
const Sim = preload("res://scripts/scavenge/sim.gd")
const ARM := 2.12
const SHOULDER := 1.10
const LIFT := 0.62
const SKIN := 0.25
const FOCUS := 7.0
const MIN_DISTANCE := 0.78
const RECENTER_SPEED := 2.0
const RETRACT_SPEED := 9.0
const NEAR_ANGLE := deg_to_rad(26.0)
const MAX_TILT := deg_to_rad(18.0)

var reach := 1.0
## The eye ray determines the reticle pixel. Scenery under that pixel may be
## nearer to the camera than the end of the ray.
var aim_point: Vector3
var focus: Vector3
var _targeted := false
var _offset := Vector3.ZERO
var _view := Vector3.ZERO


func reset() -> void:
	reach = 1.0
	_offset = Vector3.ZERO
	_view = Vector3.ZERO


func frame(camera: Camera3D, sim: Sim, dt: float, zoom := 0.0) -> void:
	var eye := sim.eye_position()
	var forward := sim.sight_direction()
	var right := forward.cross(Vector3.UP).normalized()
	var trace := sim.trace_shot()
	aim_point = trace.at
	_targeted = not trace.target.is_empty() or trace.has("contact")
	if sim.working_route() and not sim.fieldwork.in_passage():
		# Panel lights and couriers are interactive without blocking the ray.
		# Use the plane through that light, without snapping the aim to it.
		var light := sim.fieldwork.aim_point(sim.level)
		if light.is_finite():
			var depth := (light - eye).dot(forward)
			var plane := eye + forward * depth
			if depth > 0.0 and depth <= eye.distance_to(aim_point) + 0.35 and plane.distance_squared_to(light) < 1.0:
				aim_point = plane
				_targeted = true
	var axes := Basis(right, right.cross(forward), -forward)
	var lens := _shoulder(sim, eye, axes, dt)
	var view := lens.direction_to(eye + forward * FOCUS)
	var aim := lens.direction_to(aim_point)
	# Aiming past the edge of a rock should not swing the camera sideways
	# just to see empty sky. Focus on the visible surface at the same pixel.
	focus = aim_point if _targeted else lens + aim * _sight_distance(sim, lens)
	# As cover lifts the arm, leave room for a contact at the eye before
	# it crosses the reticle. Never filter the player's turn itself.
	var near := lens.direction_to(eye)
	var arc := view.angle_to(near)
	if arc > NEAR_ANGLE:
		view = view.slerp(near, minf(arc - NEAR_ANGLE, MAX_TILT) / arc)
	if _view != Vector3.ZERO and dt > 0.0 and zoom == 0.0:
		var previous := axes * _view
		var change := previous.angle_to(view)
		if change > RECENTER_SPEED * dt:
			view = previous.slerp(view, RECENTER_SPEED * dt / change)
	var angle := view.angle_to(aim)
	if angle > 0.001:
		view = view.slerp(aim, maxf(zoom, 1.0 - deg_to_rad(camera.fov * 0.46) / angle))
	_view = axes.transposed() * view
	camera.position = lens
	camera.look_at(lens + view, right.cross(view) if absf(view.y) > 0.999 else Vector3.UP)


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
	return sim.level.mission_ray(eye, dir, length) >= length and _visible_from(sim, eye + offset)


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
		if offset.length_squared() >= MIN_DISTANCE * MIN_DISTANCE and _visible_from(sim, eye + offset):
			return offset
	var best := Vector3.ZERO
	for offset: Vector3 in [high, -axes.x * 0.58, axes.x * 0.58, Vector3.UP * 0.80]:
		offset *= _clearance(sim, eye, offset)
		if _visible_from(sim, eye + offset):
			return offset
		if offset.length_squared() > best.length_squared():
			best = offset
	return best


func _visible_from(sim: Sim, lens: Vector3) -> bool:
	return not _targeted or _sight_distance(sim, lens) >= lens.distance_to(aim_point) - 0.20


func _sight_distance(sim: Sim, lens: Vector3) -> float:
	var distance := lens.distance_to(aim_point)
	var toward := lens.direction_to(aim_point)
	var stop := sim.level.mission_ray(lens, toward, distance)
	if sim.static_impact.is_valid():
		stop = sim.static_impact.call(lens, toward, stop)
	return stop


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
