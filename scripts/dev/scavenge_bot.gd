extends RefCounted
## Plays a scavenge run (scripts/scavenge/sim.gd) about as well as a decent player, for balance
## numbers: it reacts a beat after a creature appears, aims with a little error, turns no faster
## than a mouse would, strafes while it fights, steps back from wind-ups, picks up what's around,
## then heads for the beacon.

const Sim = preload("res://scripts/scavenge/sim.gd")

const TURN_RATE := 6.0
const REACTION := 0.3
const AIM_ERROR := 0.05

var sim
var greedy := true
## Plays like someone who found a safe spot: retreats and shoots instead of moving around fights.
var camp := false
var rng := RandomNumberGenerator.new()
var _paths := {}
var _last_walk_check := 0.0
var _last_walk_at := Vector2.INF
var _detour := Vector2.INF
var _noticed := {}
var _aim_offset := 0.0
var _aim_timer := 0.0
var _strafe := 1.0
var _strafe_timer := 0.0


func _init(run, collect_everything := true, camper := false) -> void:
	sim = run
	greedy = collect_everything
	camp = camper
	rng.seed = 77


## Steers for one step and returns the input it chose: {"move": Vector2, "turn": float, "fire": bool}.
func think(dt: float) -> Dictionary:
	_aim_timer -= dt
	if _aim_timer <= 0.0:
		_aim_timer = 0.4
		_aim_offset = rng.randf_range(-AIM_ERROR, AIM_ERROR)
	_strafe_timer -= dt
	if _strafe_timer <= 0.0:
		_strafe_timer = rng.randf_range(0.8, 1.6)
		_strafe = -_strafe
	var target = _threat(dt)
	if target != null:
		var to: Vector2 = target["pos"] - sim.pos
		var aim := to.angle() + _aim_offset
		var turn := _turn_toward(aim, dt)
		var off := absf(angle_difference(sim.yaw + turn, to.angle()))
		var on_target := absf(to.cross(Vector2.from_angle(sim.yaw + turn))) < float(target["radius"]) + 0.1 and off < 0.5
		var target_pitch := atan2(sim.level.floor_height(target["pos"]) + Sim.hit_height(target) * 0.58 - sim.eye_position().y, to.length())
		var lift := clampf(target_pitch - sim.pitch, -TURN_RATE * dt, TURN_RATE * dt)
		on_target = on_target and absf(target_pitch - (sim.pitch + lift)) < 0.10
		var move := Vector2(_strafe * 0.7, 0)
		if camp:
			# Backs away down whatever corridor is behind it and shoots, never closing in.
			move = Vector2(0, -1.0 if to.length() < 8.0 else 0.0)
		elif _calming():
			move = Vector2.ZERO
		elif sim.relay_left > 0.0:
			# Keep firing while crossing to the second relay.
			var travel: Vector2 = sim.pos.direction_to(_next_waypoint(sim.relays[1]))
			var facing := Vector2.from_angle(sim.yaw + turn)
			move = Vector2(travel.dot(Vector2(-facing.y, facing.x)), travel.dot(facing))
		if target["windup"] > 0.0 or to.length() < float(target["reach"]) + 0.9:
			move.y = -1.0
		return {"move": move, "turn": turn, "lift": lift, "fire": on_target}
	var goal := _goal()
	if _calming():
		return {"move": Vector2.ZERO, "turn": 0.0, "fire": false}
	var waypoint := _next_waypoint(goal)
	var turn := _turn_toward((waypoint - sim.pos).angle(), dt)
	var facing := absf(angle_difference(sim.yaw + turn, (waypoint - sim.pos).angle()))
	return {"move": Vector2(0, 1.0 if facing < 0.8 else 0.3), "turn": turn, "fire": false}


func step(dt: float) -> void:
	if sim.fieldwork != null:
		var controls := chapter_controls()
		sim.look(controls.turn, controls.lift)
		sim.step(dt, controls.move, 0, 0, controls.fire, controls.dash)
		return
	var input := think(dt)
	var dodge := _dodge()
	if dodge != Vector2.ZERO:
		input["move"] = dodge
		# Big attacks get a dash when one is ready.
		if _big_attack_coming():
			sim.dash(dodge)
	else:
		var clear := _hazard_escape()
		if clear != Vector2.ZERO:
			input["move"] = clear
	# Radiation building: keep on the move, side to side.
	if sim.radiation() > 0.5 and input["move"].length() < 0.5:
		input["move"] = Vector2(_strafe, 0.0)
	# Holding the beacon: drift back toward it before leaving the zone.
	if sim.extracting and sim.pos.distance_to(sim.exit_pos()) > float(sim.cfg["extraction"]["hold_radius"]) * 0.7:
		input["move"] = _local((sim.exit_pos() - sim.pos).normalized())
	var close: bool = sim.enemies.any(func(e): return e["awake"] and sim.pos.distance_to(e["pos"]) < 3.0)
	sim.step(dt, input["move"], input["turn"], input.get("lift", 0.0), input["fire"] and (sim.heat < 0.85 or close))


## Getting out of the way of the big attacks, once it has had a moment to react: backing out of a
## slam's reach, and sidestepping a charge.
func _dodge() -> Vector2:
	for e in sim.enemies:
		var d: float = sim.pos.distance_to(e["pos"])
		if e["slamming"] and e["windup"] < float(e["slam"]["windup"]) - REACTION and d < float(e["slam"]["radius"]) + 0.8:
			return _local((sim.pos - e["pos"]).normalized())
		if e["charge_state"] == "aim" and e["charge_time"] < float(e["charge"]["windup"]) - REACTION and d < 15.0:
			# Out of the lane, on whichever side it's already nearer.
			var lane: Vector2 = e["charge_dir"]
			var side := Vector2(-lane.y, lane.x)
			if (sim.pos - e["pos"]).dot(side) < 0.0:
				side = -side
			return _local(side)
	return Vector2.ZERO


func _big_attack_coming() -> bool:
	return sim.enemies.any(func(e): return e["slamming"] or e["charge_state"] == "aim")


## Stepping clear of a body about to burst or a burning puddle underfoot.
func _hazard_escape() -> Vector2:
	for f in sim.fuses:
		if sim.pos.distance_to(f["pos"]) < float(sim.rule["radius"]) + 0.6 and f["fuse"] < float(sim.rule["fuse"]) - REACTION:
			return _local((sim.pos - f["pos"]).normalized())
	for p in sim.puddles:
		if sim.pos.distance_to(p["pos"]) < float(p["radius"]) + 0.3:
			return _local((sim.pos - p["pos"]).normalized())
	return Vector2.ZERO


## A direction on the map as the bot's move input (strafe right, forward).
func _local(dir: Vector2) -> Vector2:
	var f: Vector2 = sim.forward()
	return Vector2(dir.dot(Vector2(-f.y, f.x)), dir.dot(f))


## Standing beside a wild creature that isn't calm yet: hold still and let it settle.
func _calming() -> bool:
	if sim.wild.is_empty() or sim.wild["calmed"]:
		return false
	return sim.pos.distance_to(sim.wild["pos"]) < float(sim.cfg["discovery"]["calm_radius"]) - 0.6


func _turn_toward(angle: float, dt: float) -> float:
	return clampf(angle_difference(sim.yaw, angle), -TURN_RATE * dt, TURN_RATE * dt)


## The closest awake creature that has been in sight long enough to react to.
func _threat(dt: float):
	var best = null
	var best_d := float(sim.cfg["sight"])
	for e in sim.enemies:
		var d: float = sim.pos.distance_to(e["pos"])
		if e["awake"] and d < best_d and sim.level.line_of_sight(sim.pos, e["pos"]):
			_noticed[e["id"]] = float(_noticed.get(e["id"], 0.0)) + dt
			if _noticed[e["id"]] >= REACTION:
				best = e
				best_d = d
	return best


func _goal() -> Vector2:
	if sim.rescue_mission:
		if sim.rescue <= Sim.Rescue.DESCEND:
			return sim.level.ridge_pod + sim.level.ridge_pod.direction_to(sim.start_pos()) * 2.2
		if sim.rescue < Sim.Rescue.EVACUATE:
			return sim.radio_at
		return sim.exit_pos()
	if sim.extracting or (not sim.mission.is_empty() and sim.mission_ready()):
		return sim.exit_pos()
	if sim.mission.get("goal") == "relays" and not sim.relays.is_empty():
		if sim.weapon_rank == 1 and sim.relay_left <= 0 and sim._on_first_relay:
			return sim.start_pos()
		return sim.relays[sim.active_relay()]
	if sim.mission.get("goal") == "guardian":
		return sim.exit_pos()
	if sim.relay_left > 0.0:
		return sim.relays[1]
	var best: Vector2 = sim.exit_pos()
	var best_d := INF
	if greedy and sim.weapon_rank == 0 and not sim.relays.is_empty():
		best = sim.relays[0]
		best_d = _path_length(best)
	for p in sim.pickups:
		if p["kind"] == "medkit" and sim.hp > sim.max_hp * 0.7:
			continue
		var d: float = _path_length(p["pos"])
		# Without greed, only grab things close to hand.
		if d >= 0 and d < best_d and (greedy or d < 6):
			best = p["pos"]
			best_d = d
	# A wild creature comes before the beacon: walk to it and stand beside it until it's calm.
	if not sim.wild.is_empty() and not sim.wild["calmed"] and best == sim.exit_pos():
		return sim.wild["pos"]
	return best


func _field(goal: Vector2) -> PackedInt32Array:
	var c: Vector2i = sim.level.cell_at(goal)
	if not _paths.has(c):
		_paths[c] = sim.level.distances(c)
	return _paths[c]


func _path_length(goal: Vector2) -> int:
	var here: Vector2i = sim.level.cell_at(sim.pos)
	return _field(goal)[here.y * sim.level.size + here.x]


## Only cut a corner when the survivor's whole footprint fits.
func _next_waypoint(goal: Vector2) -> Vector2:
	var radius := float(sim.cfg["player"]["radius"])
	if sim._clear_path(sim.pos, goal, radius):
		return goal
	var here: Vector2i = sim.level.cell_at(sim.pos)
	var next: Vector2 = sim.level.downhill(here, _field(goal))
	return next if sim._clear_path(sim.pos, next, radius) else sim.level.center_of(here)


## Cross the chapter's route while aiming independently of travel. Both the balance
## simulation and the screen playthrough use these same movement and weapon inputs.
func chapter_controls() -> Dictionary:
	var goal: Vector2 = sim.exit_pos()
	if sim.working_route():
		goal = sim.fieldwork.station()
	elif (sim.rescue_mission or not sim.optional_rescue.is_empty()) and sim.rescue < Sim.Rescue.EVACUATE:
		goal = sim.level.ridge_pod + sim.level.ridge_pod.direction_to(sim.start_pos()) * 2.1 if sim.rescue <= sim.Rescue.DESCEND else sim.radio_at
	if not sim.extracting:
		if sim.relay_left > 0 and sim.weapon_rank == 1:
			goal = sim.relays[1]
		elif sim.weapon_rank == 0 and sim.time < 30 and not sim.rescue_mission and sim.optional_rescue.is_empty() and not sim.relays.is_empty():
			goal = sim.relays[0]
		if sim.hp < sim.max_hp * 0.50:
			var closest := 14.0
			for item in sim.pickups:
				var d: float = sim.pos.distance_to(item.pos)
				if item.kind == "medkit" and d < closest and sim.level.line_of_sight(sim.pos,item.pos):
					closest = d
					goal = item.pos
	var waypoint := _chapter_waypoint(goal)
	var move: Vector2 = sim.pos.direction_to(waypoint)
	if sim.pos.distance_to(goal) < 0.6 or (sim.extracting and sim.in_extraction_zone()):
		move = Vector2.ZERO
	var direction := move.angle() if move != Vector2.ZERO else float(sim.yaw)
	var pitch := 0.0
	var closest := 18.0
	var fire := false
	for e in sim.enemies:
		var d: float = sim.pos.distance_to(e.pos)
		if d >= closest or d < 0.01 or not sim.level.line_of_sight(sim.pos,e.pos):
			continue
		var aim: Vector3 = sim.level.on_floor(e.pos,sim.hit_height(e)*0.65) - sim.eye_position()
		if not _clear_aim(aim):
			continue
		closest = d
		direction = sim.pos.angle_to_point(e.pos)
		pitch = atan2(aim.y,d)
		fire = true
	if sim.extracting and sim.in_extraction_zone() and closest < 12:
		move = Vector2.from_angle(direction+1.55) if sim.pos.distance_to(goal)<2.3 else sim.pos.direction_to(goal)
	if sim.working_route() and sim.fieldwork.steps[sim.fieldwork.index].action == "align" and sim.pos.distance_to(sim.fieldwork.station()) < 4 and closest > 5:
		direction = sim.pos.angle_to_point(sim.fieldwork.station())
		fire = false
	if sim.working_route() and not sim.fieldwork.needs_restart and sim.fieldwork.steps[sim.fieldwork.index].action == "isolate" and closest > 4:
		var aim: Vector3 = sim.fieldwork.fuse_position(sim.level) - sim.eye_position()
		if aim.length()<15 and _clear_aim(aim):
			direction = Vector2(aim.x,aim.z).angle()
			pitch = atan2(aim.y,Vector2(aim.x,aim.z).length())
			fire = true
	if sim.radiation() > 0.35 or _hazard_escape() != Vector2.ZERO:
		move = Vector2.from_angle(direction + PI*0.5)
	var turn := angle_difference(sim.yaw, direction)
	var facing := Vector2.from_angle(sim.yaw + turn)
	var forward := move.dot(facing)
	var strafe := move.dot(Vector2(-facing.y, facing.x))
	var movement := Vector2(signf(strafe) if absf(strafe) > 0.38 else 0.0,
		signf(forward) if absf(forward) > 0.38 else 0.0)
	return {"turn": turn, "lift": pitch - sim.pitch, "move": movement,
		"fire": fire and (sim.heat < 0.87 or closest < 4), "dash": _big_attack_coming()}


func _clear_aim(aim: Vector3) -> bool:
	var distance := aim.length()
	if sim.static_impact.is_valid():
		return float(sim.static_impact.call(sim.eye_position(), aim.normalized(), distance)) + 0.15 >= distance
	return float(sim._static_stop(sim.eye_position(), aim.normalized()).distance) + 0.15 >= distance


## A shortcut can meet the solid beacon or a wing from the side. Walk around the
## obstruction using a nearby visible cell on the same route.
func _chapter_waypoint(goal: Vector2) -> Vector2:
	if sim.time >= _last_walk_check + 1.5:
		var stalled: bool = _last_walk_at.distance_to(sim.pos) < 0.45 and sim.pos.distance_to(goal) > 3.0
		_last_walk_check = sim.time
		_last_walk_at = sim.pos
		if stalled:
			var field := _field(goal)
			var cell: Vector2i = sim.level.cell_at(sim.pos)
			var best := INF
			for y in range(cell.y - 3, cell.y + 4):
				for x in range(cell.x - 3, cell.x + 4):
					var neighbor := Vector2i(x, y)
					if not sim.level.is_open(neighbor):
						continue
					var steps := field[y * sim.level.size + x]
					var at: Vector2 = sim.level.center_of(neighbor)
					if steps < 0 or at.distance_to(sim.pos) < 1.6 or steps >= best:
						continue
					if Geometry2D.get_closest_point_to_segment(sim.exit_pos(), sim.pos, at).distance_to(sim.exit_pos()) < Sim.BEACON_RADIUS + float(sim.cfg.player.radius) - 0.01:
						continue
					if sim._clear_path(sim.pos, at, float(sim.cfg.player.radius)):
						best = steps
						_detour = at
	if _detour.is_finite():
		if sim.pos.distance_to(_detour) > 0.5:
			return _detour
		_detour = Vector2.INF
	return _next_waypoint(goal)
