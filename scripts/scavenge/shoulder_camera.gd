extends RefCounted
## Shoulder view is presentational. Inputs, strikes, station tracking and
## player visibility all still use the same eye ray in both perspectives.
const Sim = preload("res://scripts/scavenge/sim.gd")
const ARM := 2.12
const SHOULDER := 1.10
const LIFT := 0.62
const SKIN := 0.18
const FOCUS := 7.0
const MIN_DISTANCE := 0.78

var reach := 1.0
## The eye ray determines the reticle pixel. Scenery under that pixel may be
## nearer to the camera than the end of the ray.
var aim_point: Vector3
var focus: Vector3
var _targeted := false
var _offset := Vector3.ZERO
var _hold := 0.0


func reset() -> void:
	reach = 1.0
	_offset = Vector3.ZERO
	_hold = 0.0


func frame(camera: Camera3D, sim: Sim, dt: float, zoom := 0.0) -> void:
	var eye := sim.eye_position()
	var forward := sim.sight_direction()
	var right := forward.cross(Vector3.UP).normalized()
	var trace := sim.trace_shot()
	aim_point = trace.at
	_targeted = not trace.target.is_empty()
	if sim.working_route():
		# Panel lights and couriers are interactive without blocking the ray.
		# Use the plane through that light, without snapping the aim to it.
		var light := sim.fieldwork.aim_point(sim.level)
		if light.is_finite():
			var depth := (light - eye).dot(forward)
			var plane := eye + forward * depth
			if depth > 0.0 and depth <= eye.distance_to(aim_point) + 0.35 and plane.distance_squared_to(light) < 1.0:
				aim_point = plane
				_targeted = true
	var lens := _shoulder(sim, eye, forward, right, dt)
	# Keep the angle stable as the reticle crosses edges at different depths.
	# Only turn in when a close contact would leave the frame or when zooming.
	var view := lens.direction_to(eye + forward * FOCUS)
	var aim := lens.direction_to(aim_point)
	# Aiming past the edge of a rock should not swing the camera sideways
	# just to see empty sky. Focus on the visible surface at the same pixel.
	focus = aim_point if _targeted else lens + aim * _sight_distance(sim, lens)
	var angle := view.angle_to(aim)
	if angle > 0.001:
		view = view.slerp(aim, maxf(zoom, 1.0 - deg_to_rad(camera.fov * 0.42) / angle))
	camera.position = lens
	camera.look_at(lens + view, right.cross(view) if absf(view.y) > 0.999 else Vector3.UP)


func _shoulder(sim: Sim, eye: Vector3, forward: Vector3, right: Vector3, dt: float) -> Vector3:
	# Solve cover independently of the spring. Filtering only the offset in
	# view space keeps mouse turns immediate, even when the arm is recovering.
	var axes := Basis(right, right.cross(forward), -forward)
	var head := eye + Vector3.UP * 0.34
	var previous := axes * _offset
	_hold = maxf(0.0, _hold - dt)
	if _hold > 0.0 and _fits(sim, eye, head, previous):
		return eye + previous
	var target := _find_offset(sim, eye, head, axes)
	if _offset != Vector3.ZERO and previous.distance_squared_to(target) > 0.0001:
		var next := previous.lerp(target, 1.0 - exp(-dt * 9.0))
		if _fits(sim, eye, head, next):
			target = next
		elif previous.distance_squared_to(target) > 0.16:
			# Stay at the safe angle briefly when looking past the edge of a rock.
			_hold = 0.22
	_offset = axes.transposed() * target
	reach = clampf(_offset.z / ARM, 0.0, 1.0)
	return eye + target


func _fits(sim: Sim, eye: Vector3, head: Vector3, offset: Vector3) -> bool:
	return _clear_head(head, eye + offset) and _clearance(sim, eye, offset) >= 0.999 and _visible_from(sim, eye + offset)


func _find_offset(sim: Sim, eye: Vector3, head: Vector3, axes: Basis) -> Vector3:
	# As the arm retracts, lift the lens over the helmet instead of pulling it
	# straight into the suit. Try narrower angles only if the sight is blocked.
	var depth := eye.distance_to(aim_point)
	var high := Vector3.UP * 1.48
	for i in 3:
		var amount := 1.0 - 0.5 * i
		var back := minf(ARM, depth * lerpf(0.58, 1.10, amount))
		var offset := axes * Vector3(-SHOULDER * amount, lerpf(1.20, LIFT, amount), back)
		var end := sim.pos + Vector2(offset.x, offset.z)
		offset.y = maxf(offset.y, sim.level.floor_height(end) + 0.46 - eye.y)
		var fit := _clearance(sim, eye, offset)
		if fit < 1.0:
			offset = high.lerp(offset, fit)
			offset *= _clearance(sim, eye, offset)
		if offset.length_squared() >= MIN_DISTANCE * MIN_DISTANCE and _clear_head(head, eye + offset) and _visible_from(sim, eye + offset):
			return offset
	# Look over the helmet in a corner. Under an overhang the space just
	# beside the pilot can be the only open path to the point of impact.
	var best := Vector3.ZERO
	for offset: Vector3 in [high, axes.x * 0.58, -axes.x * 0.58, Vector3.UP * 0.80]:
		offset *= _clearance(sim, eye, offset)
		if _clear_head(head, eye + offset) and _visible_from(sim, eye + offset):
			return offset
		if offset.length_squared() > best.length_squared():
			best = offset
	return best


func _clear_head(head: Vector3, lens: Vector3) -> bool:
	return head.distance_squared_to(Geometry3D.get_closest_point_to_segment(head, lens, aim_point)) > 0.34 * 0.34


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
