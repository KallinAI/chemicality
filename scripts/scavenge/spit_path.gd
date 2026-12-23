extends RefCounted
## Use the same trajectory for the visible slug and a pistol interception.
const Level = preload("res://scripts/scavenge/level.gd")
const FLIGHT_HEIGHT := 0.75


static func point(projectile: Dictionary, ground: Level = null) -> Vector3:
	var at: Vector2 = projectile["pos"]
	var launch: Vector2 = projectile.get("launch", at)
	var height := lerpf(float(projectile.get("launch_height", FLIGHT_HEIGHT)), FLIGHT_HEIGHT,
		smoothstep(0.0, 1.3, launch.distance_to(at)))
	return ground.on_floor(at,height) if ground != null else Vector3(at.x,height,at.y)


static func intercept(sim, end: Vector3) -> void:
	if sim.projectiles.is_empty():
		return
	var origin: Vector3 = sim.eye_position()
	var ray := origin.direction_to(end)
	var closest := origin.distance_to(end)
	var contact := {}
	var at := Vector3.ZERO
	for shot: Dictionary in sim.projectiles:
		var center := point(shot, sim.level)
		var distance := (center-origin).dot(ray)
		if distance <= 0.0 or distance >= closest:
			continue
		if (origin+ray*distance).distance_squared_to(center) > 0.36*0.36:
			continue
		if not sim.level.line_of_sight(sim.pos, shot.pos):
			continue
		closest = distance
		contact = shot
		at = center
	if contact.is_empty():
		return
	# A slug bursts in place without leaving an acid pool. The round carries on.
	sim.projectiles.erase(contact)
	sim.bond.detonations.append([contact.pos, 3.35, 32.0, sim.Strike.PISTOL])
	sim.dynamics._count("interceptions")
	sim.events.append({"type":"airburst", "at":at})
