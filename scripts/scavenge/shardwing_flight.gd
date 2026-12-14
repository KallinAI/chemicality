extends RefCounted
## A Shardwing flares, commits to the line it saw, then has to climb for another pass.
const LOW := 0.97
const OVERFLY := 2.25

var spec: Dictionary
var age := 0.0
var approach := 0.0
var traveled := 0.0
var lift_off := 0.0
var contacted := false
var recovery := 0.0


func _init(e: Dictionary, settings: Dictionary) -> void:
	spec = settings
	age = float(e.id) * 1.73
	e["altitude"] = float(spec.cruise)
	e["dive_dir"] = Vector2.ZERO
	e["dive"] = 0.0
	e["bank"] = 0.0


func interrupt(e: Dictionary) -> void:
	if e.dive_dir != Vector2.ZERO:
		_recover(e)


func _recover(e: Dictionary) -> void:
	e.dive_dir = Vector2.ZERO
	e.windup = 0.0
	e.cooldown = e.attack_every
	recovery = spec.recovery
	lift_off = e.altitude


## Outside a clear attack lane the usual pursuit code routes around walls.
func advance(sim, e: Dictionary, dt: float) -> bool:
	age += dt
	var at: Vector2 = e.pos
	var offset: Vector2 = sim.pos - at
	var distance := offset.length()
	var radius: float = e.radius * 0.8
	if e.windup > 0.0:
		e.windup = maxf(0.0, e.windup - dt)
		var tension: float = 1.0 - float(e.windup) / e.strike_delay
		e.altitude = lift_off + 0.23 * sin(tension * PI)
		if e.windup <= 0.0:
			sim.events.append({"type":"strike", "id":e.id, "kind":e.kind})
		return true
	if e.dive_dir != Vector2.ZERO:
		_swoop(sim, e, at, radius, dt)
		return true

	# In close quarters descend into the player's view, even if the player
	# moved under us during a turn. Keep altitude independent of the camera.
	var cruise := lerpf(1.25, float(spec.cruise), smoothstep(0.8, 3.4, distance))
	cruise += 0.13 * sin(3.5 * age)
	var bank := sin(age * 2.4) * 0.32
	if recovery > 0.0:
		recovery = maxf(0.0, recovery - dt)
		var progress := 1.0 - recovery / float(spec.recovery)
		e.altitude = lerpf(lift_off, cruise, smoothstep(0.34, 1.0, progress))
		e.dive = move_toward(e.dive, 0.0, dt * 4.5)
		e.bank = (1.0 if int(e.id) % 2 else -1.0) * 0.55 * sin(progress * PI)
		return true
	e.altitude = move_toward(e.altitude, cruise, 2.3 * dt)
	e.bank = bank
	if distance > spec.range or not sim.level.line_of_sight(at, sim.pos) or not sim._clear_path(at, sim.pos.move_toward(at, e.reach), radius):
		return false
	var heading: Vector2 = offset / distance if distance > 0.001 else sim.forward()
	if e.cooldown > 0.0:
		# Pull away after a close pass and circle only until the next attack.
		var back := clampf((distance - 4.2) * 0.85, -1.0, 0.4)
		var velocity := (heading * back + heading.orthogonal() * bank * 2.0).limit_length()
		e.pos = sim._slide(at, velocity * float(e.speed) * dt, radius)
		return true
	e.windup = e.strike_delay
	e.dive_dir = heading
	e.bank = 0.0
	approach = maxf(distance, 0.3)
	traveled = 0.0
	lift_off = e.altitude
	contacted = false
	sim.events.append({"type":"windup", "id":e.id, "kind":e.kind})
	return true


func _swoop(sim, e: Dictionary, at: Vector2, radius: float, dt: float) -> void:
	var step := minf(float(spec.dive_speed) * dt, approach + OVERFLY - traveled)
	var next: Vector2 = at + e.dive_dir * step
	var clear: bool = sim._clear_path(at, next, radius)
	if clear:
		traveled += step
		e.pos = next
		e.dive = minf(1.0, traveled / 0.9)
		e.altitude = lerpf(lift_off, LOW, smoothstep(0.0, approach * 0.9, traveled))
		# Sweep a low pass once. A dash through the contact must not get hit
		# when its invulnerability expires on the other side of the flier.
		if not contacted:
			var nearest := Geometry2D.get_closest_point_to_segment(sim.pos, at, next)
			if nearest.distance_to(sim.pos) <= e.reach + sim.cfg.player.radius:
				var low_edge: float = sim.level.floor_height(next) + e.altitude - e.height * 0.5
				if low_edge <= sim.eye_position().y and sim.level.line_of_sight(nearest, sim.pos):
					contacted = true
					sim._hurt(e.damage, at)
	if not clear or traveled >= approach + OVERFLY:
		if not contacted:
			sim.events.append({"type":"whiff", "id":e.id})
		_recover(e)
