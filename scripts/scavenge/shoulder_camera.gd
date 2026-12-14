extends RefCounted
## Shoulder view is presentational. Inputs, strikes, station tracking and
## player visibility all still use the same eye ray in both perspectives.
const Sim = preload("res://scripts/scavenge/sim.gd")
const ARM := 2.12
const SHOULDER := 1.10
const LIFT := 0.62
const SKIN := 0.18
const FOCUS := 7.0

var reach := 1.0
var side := 1.0
var focus: Vector3


func frame(camera: Camera3D, sim: Sim, dt: float) -> bool:
	var eye := sim.eye_position()
	var forward := sim.sight_direction()
	var right := forward.cross(Vector3.UP).normalized()
	var up := right.cross(forward)
	focus = sim.trace_shot().at
	if sim.working_route():
		# Panel lights and couriers are interactive without blocking the ray.
		# Use the plane through that light, without snapping the aim to it.
		var light := sim.fieldwork.aim_point(sim.level)
		if light.is_finite():
			var depth := (light - eye).dot(forward)
			var plane := eye + forward * depth
			if depth > 0.0 and depth <= eye.distance_to(focus) + 0.35 and plane.distance_squared_to(light) < 1.0:
				focus = plane
	# A wall on the left calls for a narrower, higher angle. A wall behind
	# the pilot calls for a shorter arm. Avoid moving the lens through either.
	var length_limit := lerpf(reach, 1.0, 1.0 - exp(-dt * 6.5))
	var lateral := move_toward(side, 1.0, dt * 2.8)
	var best := -1.0
	var score := -INF
	var lens := eye
	var head := eye + Vector3.UP * 0.34
	for i in 3:
		var amount := lateral * (1.0 - i * 0.5)
		var offset := -forward * ARM - right * (SHOULDER * amount) + up * lerpf(1.67, LIFT, amount)
		var end := sim.pos + Vector2(offset.x, offset.z)
		offset.y = maxf(offset.y, sim.level.floor_height(end) + 0.46 - eye.y)
		var extent := minf(_clearance(sim, eye, offset), length_limit)
		var candidate := eye + offset * extent
		var rank := extent + amount * 0.30
		if rank <= score:
			continue
		if extent * ARM >= 0.78 and not _clear_head(head, candidate):
			# Preserve vertical space over the helmet when the boom shortens.
			var raised := candidate + Vector3.UP * 0.68
			if not _clear_head(head, raised) or _clearance(sim, eye, raised - eye) < 0.999:
				continue
			candidate = raised
		if _visible_from(sim, candidate):
			score = rank
			best = extent
			lens = candidate
			side = amount
			if extent >= length_limit * 0.94:
				break
	reach = maxf(best, 0.0)
	if reach * ARM < 0.78:
		return false
	# The camera holds a fixed angle as the reticle crosses edges at different
	# depths. Projecting the actual contact accounts for close-range parallax.
	camera.position = lens
	camera.look_at(eye + forward * FOCUS)
	return true


func _clear_head(head: Vector3, lens: Vector3) -> bool:
	return head.distance_squared_to(Geometry3D.get_closest_point_to_segment(head, lens, focus)) > 0.34 * 0.34


func _visible_from(sim: Sim, lens: Vector3) -> bool:
	var distance := lens.distance_to(focus)
	var toward := lens.direction_to(focus)
	var stop := sim.level.mission_ray(lens, toward, distance)
	if sim.static_impact.is_valid():
		stop = sim.static_impact.call(lens, toward, stop)
	return stop >= distance - 0.20


func _clearance(sim: Sim, eye: Vector3, offset: Vector3) -> float:
	var level := sim.level
	var length := offset.length()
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
			return safe * (i - 1) / (samples * length)
	return safe / length
