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
## Plays like someone who found a safe spot: retreats and directs attacks instead of moving around fights.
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
## Where the chapter route last sent it, for the playtest tools to report when a run stalls.
var destination := Vector2.INF
## Pickups it tried for and could not collect: one can lie inside the beacon or under a wing.
var _out_of_reach := {}
var _wanted := -1
var _wanted_since := 0.0
var _wanted_last := -10.0
var _beside_since := -1.0
var _mission_revision := -1
var listening_route := "protected"
var detour_to_pads := true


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
		var target_pitch := atan2(sim.level.floor_height(target["pos"]) + Sim.aim_height(target, 0.58) - sim.eye_position().y, to.length())
		var lift := clampf(target_pitch - sim.pitch, -TURN_RATE * dt, TURN_RATE * dt)
		on_target = on_target and absf(target_pitch - (sim.pitch + lift)) < 0.10
		var move := Vector2(_strafe * 0.7, 0)
		if camp:
			# Backs away down whatever corridor is behind it and attacks, never closing in.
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
	sim.step(dt, input["move"], input["turn"], input.get("lift", 0.0), input["fire"])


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


## The same on a chapter route, as {"way": a direction on the map or zero, "dash": whether a dash
## now would carry it clear}. A slam is dashed out of at once; a charge is sidestepped, with the
## dash kept until its lane is fixed, and the lane is left alone until the creature has gone by.
func _evade() -> Dictionary:
	var radius := float(sim.cfg["player"]["radius"])
	for e in sim.enemies:
		var off: Vector2 = sim.pos - e["pos"]
		if e["slamming"]:
			if e["windup"] < float(e["slam"]["windup"]) - REACTION and off.length() < float(e["slam"]["radius"]) + 0.8:
				return {"way": off.normalized(), "dash": true}
			continue
		if e["charge_state"] == "":
			continue
		var lane: Vector2 = e["charge_dir"]
		var side := Vector2(-lane.y, lane.x)
		var across := off.dot(side)
		var aiming: bool = e["charge_state"] == "aim"
		if aiming and (e["charge_time"] >= float(e["charge"]["windup"]) - REACTION or off.length() > 15.0):
			continue
		if not aiming and (off.dot(lane) < -1.0 or absf(across) > float(e["radius"]) + radius + 0.6):
			continue
		# Out of the lane on the nearer side; from the middle of it, on the side without a wall.
		if across < 0.0:
			side = -side
		if absf(across) < 0.5 and sim._blocked(sim.pos + side * 1.2, radius) and not sim._blocked(sim.pos - side * 1.2, radius):
			side = -side
		return {"way": side, "dash": not aiming or e["charge_time"] <= float(e["charge"].get("lock", 0.4))}
	return {"way": Vector2.ZERO, "dash": false}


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
		if sim.attack_rank == 1 and sim.relay_left <= 0 and sim._on_first_relay:
			return sim.start_pos()
		return sim.relays[sim.active_relay()]
	if sim.mission.get("goal") == "guardian":
		return sim.exit_pos()
	if sim.relay_left > 0.0:
		return sim.relays[1]
	var best: Vector2 = sim.exit_pos()
	var best_d := INF
	if greedy and sim.attack_rank == 0 and not sim.relays.is_empty():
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
## simulation and the screen playthrough use these same movement and attack inputs.
func chapter_controls() -> Dictionary:
	if _mission_revision != sim.level.mission_revision:
		_mission_revision = sim.level.mission_revision
		_paths.clear()
		_detour = Vector2.INF
	var goal: Vector2 = sim.exit_pos()
	if sim.working_route():
		goal = sim.fieldwork.station()
		var authored = sim.fieldwork.authored_operation()
		if authored != null:
			if authored.beat == 1 and listening_route == "direct":
				goal = authored.BREACH + Vector2(0, 3)
			elif authored.beat == 3:
				goal = authored.UPLINK + Vector2(0, 1.0)
		var operation = sim.fieldwork.operation()
		if operation != null:
			if operation.action == "reroute" and operation.integrity > 75.0 and operation.power_mode == 0 and sim.fieldwork.entered:
				goal = operation.switches[1]
			else:
				for side: Vector2 in [operation.at.direction_to(sim.pos), Vector2.RIGHT, Vector2.DOWN, Vector2.LEFT, Vector2.UP]:
					var stance: Vector2 = operation.at + side * 1.8
					if not sim._blocked(stance, 0.35) and sim.level.line_of_sight(stance, operation.at):
						goal = stance
						break
		if not sim.fieldwork.needs_restart and sim.fieldwork.steps[sim.fieldwork.index].action == "sequence":
			goal = sim.fieldwork.readers[sim.fieldwork.index][0]
	elif (sim.rescue_mission or not sim.optional_rescue.is_empty()) and sim.rescue < Sim.Rescue.EVACUATE:
		goal = sim.level.ridge_pod + sim.level.ridge_pod.direction_to(sim.start_pos()) * 2.1 if sim.rescue <= sim.Rescue.DESCEND else sim.radio_at
	var beacon_next: bool = goal == sim.exit_pos()
	# A guardian that has to die and has wandered off shows on the minimap: go and find it.
	var hunting := false
	if beacon_next and (sim.boarding == Sim.Boarding.GUARDIAN or (sim.mission.get("goal") == "guardian" and not sim.extracting)):
		for e in sim.enemies:
			if e.guardian and e.awake and (sim.pos.distance_to(e.pos) > 12.0 or not sim.level.line_of_sight(sim.pos, e.pos)):
				goal = e.pos
				hunting = true
	if not sim.extracting:
		if detour_to_pads and sim.relay_left > 0 and sim.attack_rank == 1:
			goal = sim.relays[1]
		elif detour_to_pads and sim.attack_rank == 0 and sim.time < 30 and not sim.rescue_mission and sim.optional_rescue.is_empty() and not sim.relays.is_empty():
			goal = sim.relays[0]
		if sim.hp < sim.max_hp * 0.50 and not (sim.working_route() and sim.fieldwork.in_passage()):
			var closest := 14.0
			var kit := {}
			for item in sim.pickups:
				var d: float = sim.pos.distance_to(item.pos)
				if item.kind == "medkit" and d < closest and not _out_of_reach.has(item.id) and sim.level.line_of_sight(sim.pos,item.pos):
					closest = d
					kit = item
			if not kit.is_empty() and _still_trying(kit, closest):
				goal = kit.pos
	var interlude = sim.encounter()
	if interlude != null and interlude.started:
		goal = interlude.goal
	destination = goal
	var waypoint := _chapter_waypoint(goal)
	var move: Vector2 = sim.pos.direction_to(waypoint)
	if sim.pos.distance_to(goal) < 0.6 or (sim.extracting and sim.in_extraction_zone() and not hunting):
		move = Vector2.ZERO
	var direction := move.angle() if move != Vector2.ZERO else float(sim.yaw)
	var pitch := 0.0
	var closest := 18.0
	var fire := false
	var covered := Vector2.INF
	for e in sim.enemies:
		var d: float = sim.pos.distance_to(e.pos)
		if d >= closest or d < 0.01 or not sim.level.line_of_sight(sim.pos,e.pos):
			continue
		# The beacon's guardian sleeps until someone comes close: leave it be while there is work elsewhere.
		if e.get("wait_for_echo", false) or e.get("channeling",false) or (e.guardian and not e.awake and not beacon_next):
			continue
		var aim: Vector3 = sim.level.on_floor(e.pos,Sim.aim_height(e, 0.65)) - sim.eye_position()
		if not _clear_aim(aim):
			if e.awake and d < 12.0 and not covered.is_finite():
				covered = e.pos
			continue
		closest = d
		direction = sim.pos.angle_to_point(e.pos)
		pitch = atan2(aim.y,d)
		fire = true
	if sim.extracting and sim.in_extraction_zone() and closest < 12 and not hunting:
		move = Vector2.from_angle(direction+1.55) if sim.pos.distance_to(goal)<2.3 else sim.pos.direction_to(goal)
	# Nothing to shoot, yet something is close behind the beacon or a wing: step round for a line of fire.
	if not fire and move == Vector2.ZERO and covered.is_finite():
		move = sim.pos.direction_to(covered).orthogonal() * _strafe
		if sim._blocked(sim.pos + move * 0.6, float(sim.cfg.player.radius)):
			_strafe = -_strafe
			move = -move
	if sim.working_route() and sim.fieldwork.steps[sim.fieldwork.index].action == "align" and sim.pos.distance_to(sim.fieldwork.station()) < 4 and closest > 5:
		direction = sim.pos.angle_to_point(sim.fieldwork.station())
		fire = false
	var dash_gate := false
	if sim.returning != null:
		if interlude.dash and sim.pos.distance_to(goal)<2.45:
			move = sim.pos.direction_to(goal) if sim.pos.distance_to(goal)>0.2 else sim.forward()
			direction = move.angle()
			dash_gate = true
		if interlude.tier in [4,5,7] and interlude.target>=0 and closest>3.0:
			var shard: Vector3 = interlude.aim(sim.level) - sim.eye_position()
			var flat := Vector2(shard.x,shard.z)
			if absf(atan2(shard.y,flat.length()))<sim.MAX_PITCH and _clear_aim(shard):
				direction = flat.angle()
				pitch = atan2(shard.y,flat.length())
				fire = true
	elif sim.dynamics != null and sim.dynamics.counter != null:
		var point: Vector3 = interlude.aim(sim.level)
		if point.is_finite() and closest>4.0:
			var aim: Vector3 = point - sim.eye_position()
			var flat := Vector2(aim.x,aim.z)
			var tilt := atan2(aim.y,flat.length())
			if aim.length()<22.0 and _clear_aim(aim) and absf(tilt)<sim.MAX_PITCH:
				direction = flat.angle()
				pitch = tilt
				move = Vector2.ZERO
				fire = true
				# Strafe when the guardian itself is shielding a note.
				var block: Dictionary = sim._enemy_trace(sim.eye_position(),aim.normalized(),aim.length())
				if block.target.get("channeling",false):
					move = flat.normalized().orthogonal()
					fire = false
			elif flat.length()<3.5:
				move = -flat.normalized()
		if interlude.kind=="The Conductor":
			var gap: float = sim.pos.distance_to(interlude.parts[-1].at) - interlude.arc
			if interlude.parts[-1].show and gap>0.25 and gap<1.6:
				move = sim.pos.direction_to(interlude.parts[-1].at)
				dash_gate = true
	elif sim.working_route() and not sim.fieldwork.needs_restart:
		var route = sim.fieldwork
		var action: String = route.steps[route.index].action
		var operation = route.operation()
		var authored = route.authored_operation()
		if route.in_passage() and route.passage.started:
			# Follow the current waypoint and aim at the indicated world object.
			var basin = route.passage
			var point: Vector3 = basin.aim(sim.level)
			var gap: float = goal.distance_to(sim.pos)
			if basin.quiet:
				fire = false
			if point.is_finite() and (closest>3.0 or basin.kind in ["boarding","fault"]):
				var aim: Vector3 = point - sim.eye_position()
				var flat := Vector2(aim.x,aim.z)
				var tilt := atan2(aim.y,flat.length())
				if aim.length() < 26.8 and _clear_aim(aim) and absf(tilt)<sim.MAX_PITCH:
					direction = flat.angle()
					pitch = tilt
					fire = true
					if basin.kind in ["choir","winding","runway","fault"] or (basin.kind=="nursery" and aim.length()<11):
						move = Vector2.ZERO
					if basin.kind=="fault":
						var block: Dictionary = sim._enemy_trace(sim.eye_position(),aim.normalized(),aim.length())
						if block.target.get("channeling",false):
							move = flat.normalized().orthogonal()
							fire = false
				elif flat.length() < 3.5:
					move = -flat.normalized()
			if basin.dash and gap<2.55:
				move = sim.pos.direction_to(goal) if gap>0.2 else sim.forward()
				direction = move.angle()
				dash_gate = true
		elif authored != null and closest > 4.0:
			var point := Vector3.INF
			if authored.beat == 0:
				point = authored.target(sim.level)
				fire = true
			elif authored.beat == 1:
				if listening_route == "direct":
					point = sim.level.on_floor(authored.BREACH, 1.45)
					fire = true
				else:
					point = sim.level.on_floor(authored.SERVICE, 1.35)
					fire = false
			if point.is_finite():
				var aim: Vector3 = point - sim.eye_position()
				direction = Vector2(aim.x, aim.z).angle()
				pitch = atan2(aim.y, Vector2(aim.x, aim.z).length())
				fire = fire and aim.length() < 16.0 and _clear_aim(aim)
				if fire or sim.pos.distance_to(goal) < 0.5:
					move = Vector2.ZERO
		elif operation != null and closest > 4.0:
			var point := Vector3.INF
			if operation.brake_locked:
				point = operation.target(sim.level)
				fire = true
			elif operation.integrity < 95.0 and sim.pos.distance_to(operation.at) <= 2.6 and not operation.blocked:
				point = operation.target(sim.level)
				fire = false
			elif action == "reroute" and goal == operation.switches[1] and sim.pos.distance_to(goal) <= 3.2:
				point = operation.switch_target(sim.level, 1)
				fire = true
			if point.is_finite():
				var aim: Vector3 = point - sim.eye_position()
				direction = Vector2(aim.x, aim.z).angle()
				pitch = atan2(aim.y, Vector2(aim.x, aim.z).length())
				move = Vector2.ZERO
		elif action == "boost" and sim.pos.distance_to(goal) < 2.5:
			move = sim.pos.direction_to(goal)
			# Once inside the gate, dash forward. Aiming at its exact centre can spin
			# a slower player around on every frame as they cross it.
			direction = sim.yaw if sim.pos.distance_to(goal) < 0.85 else move.angle()
			dash_gate = true
		elif action in ["track", "sequence", "intercept", "isolate"] and closest > 4 and route.link_left <= 0.0:
			var point: Vector3 = route.aim_point(sim.level)
			var aim: Vector3 = point - sim.eye_position()
			if point.is_finite() and aim.length() < 14 and _clear_aim(aim):
				direction = Vector2(aim.x,aim.z).angle()
				pitch = atan2(aim.y, Vector2(aim.x,aim.z).length())
				fire = action != "track"
				var stance: Vector2 = route.readers[route.index][0] if action == "sequence" else route.station()
				if absf(pitch) < sim.MAX_PITCH and goal == stance:
					move = Vector2.ZERO
	if sim.radiation() > 0.35 or _hazard_escape() != Vector2.ZERO:
		move = Vector2.from_angle(direction + PI*0.5)
	if sim.dynamics != null:
		for area in sim.dynamics.hazards:
			if area.left < 0.95 and area.at.distance_to(sim.pos) < area.radius + 0.25:
				var away: Vector2 = area.at.direction_to(sim.pos)
				if away.is_zero_approx():
					away = sim.forward()
				for option in [away, away.orthogonal(), -away.orthogonal(), -away]:
					if sim._clear_path(sim.pos, sim.pos + option * 1.5, sim.cfg.player.radius):
						move = option
						dash_gate = area.left < 0.36
						break
				break
	var clear := _keep_clear()
	if clear != Vector2.ZERO:
		move = clear
	# A body about to burst is run from, not merely sidestepped.
	var burst := _burst_escape()
	if burst != Vector2.ZERO:
		move = burst
	# A slam or a charge comes before everything else.
	var evade := _evade()
	if evade.way != Vector2.ZERO:
		move = evade.way
	var turn := angle_difference(sim.yaw, direction)
	var facing := Vector2.from_angle(sim.yaw + turn)
	var forward := move.dot(facing)
	var strafe := move.dot(Vector2(-facing.y, facing.x))
	var movement := Vector2(signf(strafe) if absf(strafe) > 0.38 else 0.0,
		signf(forward) if absf(forward) > 0.38 else 0.0)
	return {"turn": turn, "lift": pitch - sim.pitch, "move": movement,
		"fire": fire, "dash": dash_gate or evade.dash or burst != Vector2.ZERO}


## The way clear of fallen creatures about to burst, as a direction on the map, or zero.
func _burst_escape() -> Vector2:
	var away := Vector2.ZERO
	for f in sim.fuses:
		var off: Vector2 = sim.pos - f["pos"]
		var reach := float(sim.rule["radius"]) + 0.6
		if off.length() < reach and f["fuse"] < float(sim.rule["fuse"]) - REACTION:
			away += off.normalized() * (reach - off.length())
	return away.normalized()


## Brutes and the guardian hit hard: the way to back off before one is in reach, as a
## direction on the map, or zero when none is close. While the beacon is held it circles inside
## the zone instead of backing out of it.
func _keep_clear() -> Vector2:
	var away := Vector2.ZERO
	for e in sim.enemies:
		if not e["awake"] or not e["poise"] or e.get("channeling",false):
			continue
		var off: Vector2 = sim.pos - e["pos"]
		var keep: float = (float(e["slam"]["radius"]) if not e["slam"].is_empty() else float(e["reach"])) + 1.3
		if off.length() < keep and sim.level.line_of_sight(sim.pos, e["pos"]):
			away += off.normalized() * (keep - off.length())
	if away == Vector2.ZERO:
		return away
	var radius := float(sim.cfg["player"]["radius"])
	var hold := float(sim.cfg["extraction"]["hold_radius"]) - 1.0
	for turn: float in [0.0, 0.9, -0.9, 1.7, -1.7]:
		var way := away.normalized().rotated(turn)
		var next: Vector2 = sim.pos + way * 0.9
		if not sim._blocked(next, radius) and not (sim.extracting and next.distance_to(sim.exit_pos()) > hold):
			return way
	return away.normalized()


## A pickup that stays just out of reach, or takes far too long to get to, is left where it lies.
func _still_trying(item: Dictionary, distance: float) -> bool:
	if item.id != _wanted or sim.time - _wanted_last > 1.0:
		_wanted = item.id
		_wanted_since = sim.time
		_beside_since = -1.0
	_wanted_last = sim.time
	if distance > 1.8:
		_beside_since = -1.0
	elif _beside_since < 0.0:
		_beside_since = sim.time
	if sim.time - _wanted_since > 10.0 or (_beside_since >= 0.0 and sim.time - _beside_since > 2.0):
		_out_of_reach[item.id] = true
		return false
	return true


func _clear_aim(aim: Vector3) -> bool:
	var distance := aim.length()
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
	return _past_beacon(goal, _next_waypoint(goal))


## The beacon is solid and stands on a cell center, where a route to somewhere else can lead
## straight into it: bend that leg round whichever side lies nearer the way on.
func _past_beacon(goal: Vector2, waypoint: Vector2) -> Vector2:
	var beacon: Vector2 = sim.exit_pos()
	var clear := Sim.BEACON_RADIUS + float(sim.cfg.player.radius)
	if goal == beacon or Geometry2D.get_closest_point_to_segment(beacon, sim.pos, waypoint).distance_to(beacon) >= clear:
		return waypoint
	var onward: Vector2 = waypoint if waypoint != beacon else sim.level.downhill(sim.level.exit, _field(goal))
	var out: Vector2 = (sim.pos - beacon).normalized()
	var near := beacon + out.rotated(1.0) * (clear + 0.4)
	var far := beacon + out.rotated(-1.0) * (clear + 0.4)
	if far.distance_to(onward) < near.distance_to(onward):
		var swap := near
		near = far
		far = swap
	return far if sim._blocked(near, float(sim.cfg.player.radius)) and not sim._blocked(far, float(sim.cfg.player.radius)) else near
