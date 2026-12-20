extends RefCounted
## Escape machinery keeps its progress when disabled. Repairs cost attention, never a scarce item.
const ACTIONS := ["restore", "reroute", "escort"]
const REPAIR_RADIUS := 2.6
const RESTART_HEALTH := 60.0
var action: String
var at: Vector2
var integrity := 100.0
var disabled := false
var repairing := false
var companion_repair := false
var resonant := false
var echo_shield := false
var shield_until := -1.0
var blocked := false
var following := false
var power_mode := 0
var switches := PackedVector2Array()
var path := PackedVector2Array()
var path_step := 1
var traveled := 0.0
var length := 0.0
var brake_locked := false
var brake_released := false
var approach := PackedInt32Array()
var approach_cell := Vector2i(-1, -1)
var spawn_retry := 0.0
var range_warning_at := -INF


func _init(level, order: Dictionary, site: Vector2, route: PackedVector2Array, excluded: Array[Vector2]) -> void:
	action = order.action
	resonant = order.get("resonant", false)
	at = site
	if action == "restore":
		integrity = 35.0
		disabled = true
	if action == "escort":
		path = route
		for i in range(1, path.size()):
			length += path[i - 1].distance_to(path[i])
	if action == "reroute":
		var distances: PackedInt32Array = level.distances(level.cell_at(site))
		for side in 2:
			var best := -INF
			var chosen := site
			for cell_index in distances.size():
				var distance := distances[cell_index]
				if distance < 2 or distance > 9:
					continue
				var candidate: Vector2 = level.center_of(Vector2i(cell_index % level.size, cell_index / level.size))
				if not level.footprint_open(candidate, 0.4) or candidate.distance_to(level.center_of(level.exit)) < 4.0:
					continue
				if excluded.any(func(point: Vector2): return point.distance_to(candidate) < 3.6):
					continue
				if not switches.is_empty() and candidate.distance_to(switches[0]) < 5.0:
					continue
				var direction := Vector2.RIGHT if side == 0 else Vector2.LEFT
				var score := -absf(distance * level.cell_size - 8.0) + site.direction_to(candidate).dot(direction) * 3.0
				if score > best:
					best = score
					chosen = candidate
			switches.append(chosen)


func target(level) -> Vector3:
	return level.on_floor(at, 1.35)


func switch_target(level, which: int) -> Vector3:
	return level.on_floor(switches[which], 1.25)


func instruction(entered: bool, partnered := false) -> String:
	if echo_shield:
		return "Echo shield active · stay within 6m of the uplink"
	if brake_locked and not disabled:
		if not following:
			return "Return to the stopped sled"
		return "Target the sled’s gold latch to release the brake"
	if companion_repair:
		return "Companion repairing · core %d%% · stay within 6m" % roundi(integrity)
	if disabled:
		if partnered and not following:
			return "Get within 6m of the sled for repairs" if action == "escort" else "Get within 6m so your companion can repair the core"
		if blocked:
			return "Core disabled · clear hostiles within 3m before repairing"
		if partnered:
			return "Stay within 6m · your companion repairs the core"
		return "Stop attacking and face the core within 2.6m · %d%%" % roundi(integrity)
	if not entered:
		return "Approach sled to start escort" if action == "escort" else "Approach core to start · protect it from saboteurs"
	if repairing:
		return "Repairing core · %d%% · keep facing it without attacking" % roundi(integrity)
	if action == "escort":
		if blocked:
			return "Sled blocked · clear hostiles within 3m · hull %d%%" % roundi(integrity)
		return ("Escort sled within 6m" if not following else "Sled moving · cover its route") + " · hull %d%%" % roundi(integrity)
	if action == "reroute":
		return "Protect the core   ·   Shield active" if power_mode == 0 else "Protect the exposed core   ·   Drive active"
	if partnered:
		return "Protect the transmitter · stay within 6m for repairs" if following else "Return within 6m for companion repairs"
	return "Protect transmitter · core %d%% · face it close, stop attacking to repair" % roundi(integrity)


func _feedback(sim, event: String, message: String) -> void:
	sim.events.append({"type":event, "text":message, "at":sim.level.on_floor(at, 1.35), "integrity":integrity})
	if event == "field_brake":
		sim.events[-1]["locked"] = brake_locked


func strike_equipment(field, sim, origin: Vector3, ray: Vector3) -> Vector3:
	if action == "escort" and brake_locked and field._can_strike(sim, origin, ray, target(sim.level), 0.44):
		brake_locked = false
		brake_released = true
		_feedback(sim, "field_brake", "Brake released. Stay with the sled; its survey data is our safe approach.")
		return target(sim.level)
	if action == "reroute":
		for i in switches.size():
			var point := switch_target(sim.level, i)
			if not field._can_strike(sim, origin, ray, point, 0.44):
				continue
			if sim.pos.distance_to(switches[i]) <= 3.5:
				if power_mode != i:
					power_mode = i
					_feedback(sim, "field_power", "Shield routed: slower charge, 75% less equipment damage." if i == 0 else "Drive routed: triple charge speed. Equipment shield is OFF.")
					sim.events[-1]["mode"] = power_mode
			elif sim.time >= range_warning_at + 3.0:
				range_warning_at = sim.time
				sim.events.append({"type":"field_switch_range", "text":"Relay key is local. Approach within 3.5m, then target its light.", "at":point})
			return point
	return Vector3.INF


func _in_range(sim) -> bool:
	return sim.pos.distance_to(at) <= 6.0 and sim.level.line_of_sight(sim.pos, at)


func damage(sim, amount: float) -> void:
	if disabled or (shield_until > sim.time and _in_range(sim)):
		return
	integrity = maxf(0.0, integrity - amount * (0.25 if action == "reroute" and power_mode == 0 else 1.0))
	if integrity <= 0.0:
		disabled = true
		_feedback(sim, "field_disabled", "Core down. Clear the area and stay close for repairs. Your progress is safe.")
	else:
		_feedback(sim, "field_damage", "Equipment hit · %d%% integrity" % roundi(integrity))


func advance(field, sim, dt: float) -> void:
	following = _in_range(sim)
	var close: bool = following and sim.pos.distance_to(at) <= REPAIR_RADIUS
	if not field.entered:
		if not following:
			return
		field.entered = true
		sim.events.append({"type":"station_start", "action":action})
		var cue := "Face the core within 2.6m and stop attacking to repair it. Keep saboteurs away."
		if not sim.companion.is_empty():
			cue = "%s repairs this within 6m. Keep the area clear." % sim.companion.name
			if resonant:
				cue = "MARA  /  %s knows the song. Stay near the uplink and we’ll answer from camp." % sim.companion.name
		_feedback(sim, "field_operation", cue)
	blocked = false
	for enemy: Dictionary in sim.enemies:
		if enemy.awake and enemy.pos.distance_to(at) < 3.0 and sim.level.line_of_sight(enemy.pos, at):
			blocked = true
			break
	var aim: Vector3 = target(sim.level) - sim.eye_position()
	companion_repair = not sim.companion.is_empty() and following and not blocked and integrity < 100.0
	repairing = companion_repair or (close and not blocked and not sim.firing and integrity < 100.0 and sim.sight_direction().dot(aim.normalized()) > 0.9)
	if repairing:
		integrity = minf(100.0, integrity + 24.0 * dt)
		if disabled and integrity >= RESTART_HEALTH:
			disabled = false
			_feedback(sim, "field_repaired", "Core restarted. Progress restored. Cover the machinery.")
	if resonant and following and not disabled and not sim.companion.is_empty() and shield_until < 0.0:
		shield_until = sim.time + sim.CALL_DURATION
		_feedback(sim, "echo_shield", "The creatures at camp are holding the shield.")
	echo_shield = following and sim.time < shield_until
	spawn_retry = maxf(0.0, spawn_retry - dt)
	var progress: float = field.work / field.duration()
	var waves: Array = field.steps[field.index].get("waves", [])
	if field.waves_sent < waves.size() and progress >= float(field.waves_sent) / waves.size() * 0.75 and spawn_retry <= 0.0:
		spawn_retry = 1.5
		if sim.send_field_wave(waves[field.waves_sent], at, field.index, field.waves_sent, true) > 0:
			field.waves_sent += 1
			sim.events.append({"type":"field_wave", "wave":field.waves_sent, "count":waves.size(), "site":field.steps[field.index].site})
	if disabled:
		return
	if action == "escort":
		if not following or blocked or brake_locked:
			return
		if field.steps[field.index].get("brake", false) and not brake_released and traveled >= length * 0.5:
			brake_locked = true
			_feedback(sim, "field_brake", "Sled safety brake locked at the survey boundary. Target its gold latch, then escort it to the dock.")
			return
		if path_step < path.size():
			var next := at.move_toward(path[path_step], 1.7 * dt)
			traveled += at.distance_to(next)
			at = next
			if at == path[path_step]:
				path_step += 1
		field.work = field.duration() * minf(1.0, traveled / maxf(length, 0.01))
	else:
		var rate := (0.6 if power_mode == 0 else 1.8) if action == "reroute" else 1.0
		field.work = minf(field.duration(), field.work + dt * rate)
	if field.work >= field.duration() - 0.001:
		field.complete(sim)


## Only tagged saboteurs divert from player combat. A nearby survivor can intercept them.
func advance_saboteur(sim, enemy: Dictionary, dt: float) -> bool:
	if not enemy.get("field_saboteur", false) or disabled or enemy.charge_state != "":
		return false
	if enemy.pos.distance_to(sim.pos) < 2.6 and sim.level.line_of_sight(enemy.pos, sim.pos):
		if enemy.get("sabotage_windup", 0.0) > 0.0:
			enemy.windup = 0.0
		enemy["sabotage_windup"] = 0.0
		return false
	var gap: float = enemy.pos.distance_to(at)
	if gap <= 1.9 and sim.level.line_of_sight(enemy.pos, at):
		if enemy.cooldown > 0.0:
			return true
		var winding: float = enemy.get("sabotage_windup", 0.0)
		if winding <= 0.0:
			enemy["sabotage_windup"] = 1.1
			sim.events.append({"type":"field_threat", "text":"Saboteur on the core! Interrupt it or intercept at close range.", "at":sim.level.on_floor(enemy.pos, 1.0), "id":enemy.id})
			enemy.windup = 1.1
		else:
			enemy["sabotage_windup"] = maxf(0.0, winding - dt)
			enemy.windup = enemy.sabotage_windup
			if enemy.sabotage_windup <= 0.0:
				enemy.cooldown = 2.0
				damage(sim, 22.0)
		return true
	enemy["sabotage_windup"] = 0.0
	enemy.windup = 0.0
	var cell: Vector2i = sim.level.cell_at(at)
	if cell != approach_cell:
		approach_cell = cell
		approach = sim.level.distances(cell)
	var waypoint := at
	var radius: float = enemy.radius * 0.8
	if not sim._clear_path(enemy.pos, at, radius):
		waypoint = sim.level.downhill(sim.level.cell_at(enemy.pos), approach)
	var delta: Vector2 = enemy.pos.direction_to(waypoint) * minf(enemy.pos.distance_to(waypoint), enemy.speed * dt)
	enemy.pos = sim._slide(enemy.pos, delta, radius)
	return true
