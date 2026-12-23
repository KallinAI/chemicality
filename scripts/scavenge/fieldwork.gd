extends RefCounted
## Ordered encounters embedded in reachable rooms. Each chapter specifies the equipment,
## actions and radio traffic; the local terrain determines the route between them.
var steps: Array
var sites: Array[Vector2] = []
var readers: Array[PackedVector2Array] = []
var index := 0
var work := 0.0
var entered := false
var cargo := ""
var jammed := false
var link_windows: Array[float] = []
var link_left := 0.0
var needs_restart := false
var fuse_hits := 0
const STRIP_SECONDS := 1.5
const CONTACT_RANGE := 18.0
const TRACK_RANGE := 15.0
const LINK_RADIUS := 3.0
const RESTART_RADIUS := 2.4
const INTERACTION_RADIUS := 2.2
var recovered := -1 # Index of the first recovered item in a two-site search.
var search_focus := 0
var patrols: Dictionary[int, PackedVector2Array] = {}
var courier_at := Vector2.INF
var patrol_step := 1
var patrol_direction := 1
var dropped := false
var sweep := 0.0
var locked := false
var strike_blocked := false
var code_step := 0
var last_panel := -1
var code_prompt := ""
var waves_sent := 0
var wave_delay := 0.0
var hostiles_left := 0
var inside_zone := false
const EscapeOperation = preload("res://scripts/scavenge/escape_operation.gd")
var operations := {}
const ListeningOperation = preload("res://scripts/scavenge/listening_operation.gd")
var authored := {}
const EchoChoice = preload("res://scripts/scavenge/echo_choice.gd")
var echo: EchoChoice
const Crossing = preload("res://scripts/scavenge/crossing.gd")
const CROSSINGS := {
	"choir":preload("res://scripts/scavenge/singing_hollow.gd"),
	"nursery":preload("res://scripts/scavenge/egg_thieves.gd"),
	"winding":preload("res://scripts/scavenge/induction_wheel.gd"),
	"fault":preload("res://scripts/scavenge/glass_fault.gd"),
	"herd":preload("res://scripts/scavenge/herd_return.gd"),
	"flock":preload("res://scripts/scavenge/tidal_crossing.gd"),
	"runway":preload("res://scripts/scavenge/slipstream.gd"),
	"boarding":preload("res://scripts/scavenge/last_lift.gd"),
}
var passage: Crossing


func in_passage() -> bool:
	return passage != null and active() and steps[index].action == "passage"


func _init(level, orders: Array, upgrade_pads := PackedVector2Array(), occupied := PackedVector2Array()) -> void:
	steps = orders
	var previous: Vector2i = level.start
	var to_exit: PackedInt32Array = level.distances(level.exit)
	var legs := 1
	for order in steps:
		if not order.get("reuse_site", false):
			legs += 2 if order.action == "recover" else 1
	var unused := []
	for room: Rect2i in level.rooms:
		var cell := room.get_center()
		var center: Vector2 = level.center_of(cell)
		if cell == level.start or cell == level.exit or not level.footprint_open(center, 0.35):
			continue
		# A sleeping pack or supply case at the room centre can hide the thing we're looking for.
		var slot := Vector2i(-1, -1)
		for offset: Vector2i in [Vector2i.ZERO, Vector2i(1,0), Vector2i(-1,0), Vector2i(0,1), Vector2i(0,-1), Vector2i(2,0), Vector2i(-2,0), Vector2i(0,2), Vector2i(0,-2)]:
			var spot: Vector2 = level.center_of(cell + offset)
			if not room.has_point(cell + offset) or not level.footprint_open(spot, 0.35) or not _away_from_pads(spot, upgrade_pads):
				continue
			if slot.x < 0:
				slot = cell + offset
			if occupied.is_empty() or not _crowded(spot, occupied):
				slot = cell + offset
				break
		if slot.x >= 0:
			unused.append(slot)
	var candidates := unused.duplicate()
	for order in steps:
		if order.action == "passage":
			passage = CROSSINGS[order.kind].new(order.kind, int(level.cliff_phase*1000))
			sites.append(Crossing.ENTRY)
			readers.append(PackedVector2Array())
			link_windows.append(0.0)
			continue
		if order.action == "listening":
			sites.append(ListeningOperation.FEED)
			readers.append(PackedVector2Array())
			link_windows.append(0.0)
			authored[sites.size() - 1] = ListeningOperation.new()
			continue
		if unused.is_empty():
			unused = candidates.duplicate()
		var distances: PackedInt32Array = level.distances(previous)
		var chosen := previous
		if not order.get("reuse_site", false):
			chosen = _choose_site(level, unused, distances, to_exit, previous, legs, order.action == "escort")
			legs -= 1
		var center: Vector2 = level.center_of(chosen)
		sites.append(center)
		unused.erase(chosen)
		var distance := float(distances[chosen.y * level.size + chosen.x]) * float(level.cell_size)
		link_windows.append(distance / 4.6 * 1.45 + 9.0)
		var points := PackedVector2Array()
		if order.action in ["intercept", "escort"]:
			var path := PackedVector2Array([center])
			var cell := chosen
			for segment in (14 if order.action == "escort" else 8):
				var next: Vector2 = level.downhill(cell, to_exit if order.action == "escort" else distances)
				if next == path[-1] or not level.footprint_open(next, 0.35) or level.cell_at(next) in [level.start, level.exit]:
					break
				if order.action == "escort" and path.size() >= 6 and next.distance_to(level.center_of(level.exit)) < 10.0:
					break
				path.append(next)
				cell = level.cell_at(next)
			if path.size() == 1:
				for side: Vector2i in [Vector2i.UP, Vector2i.DOWN, Vector2i.LEFT, Vector2i.RIGHT]:
					var next: Vector2 = level.center_of(chosen + side)
					if level.footprint_open(next, 0.35) and level.line_of_sight(center, next):
						path.append(next)
						break
			patrols[sites.size() - 1] = path
		elif order.action == "sequence":
			# Guide someone approaching a console to where all three keys are in view.
			for offset: Vector2 in [Vector2.DOWN, Vector2.UP, Vector2.RIGHT, Vector2.LEFT]:
				var stance := center + offset * 2.2
				if level.footprint_open(stance, 0.35) and level.line_of_sight(stance, center):
					points.append(stance)
			if points.is_empty():
				points.append(center)
		elif order.action == "recover":
			var other := _choose_site(level, unused, level.distances(chosen), to_exit, chosen, legs)
			legs -= 1
			points.append(center)
			points.append(level.center_of(other))
			unused.erase(other)
			chosen = other
		else:
			for offset: Vector2 in [Vector2(-1.6,0),Vector2(0,1.6),Vector2(1.6,0)]:
				var reader := center + offset
				points.append(reader if level.footprint_open(reader, 0.35) else center)
		readers.append(points)
		previous = chosen
	var excluded: Array[Vector2] = sites.duplicate()
	for pad: Vector2 in upgrade_pads:
		excluded.append(pad)
	for i in steps.size():
		if steps[i].action in EscapeOperation.ACTIONS:
			operations[i] = EscapeOperation.new(level, steps[i], sites[i], patrols.get(i, PackedVector2Array()), excluded)
	_start_step()


func _away_from_pads(at: Vector2, pads: PackedVector2Array) -> bool:
	for pad in pads:
		if at.distance_squared_to(pad) < 3.6 * 3.6:
			return false
	return true


func _start_step() -> void:
	waves_sent = 0
	wave_delay = 0.0
	hostiles_left = 0
	inside_zone = false
	if patrols.has(index):
		courier_at = patrols[index][0]
		patrol_step = 1
		patrol_direction = 1
	dropped = false
	sweep = 0.0
	locked = false
	code_step = 0
	last_panel = -1
	if active() and steps[index].action == "sequence":
		var keys := PackedStringArray()
		for key in steps[index].code:
			keys.append(str(int(key)))
		code_prompt = " › ".join(keys)


func _crowded(at: Vector2, occupied: PackedVector2Array) -> bool:
	for point in occupied:
		if at.distance_squared_to(point) < 2.25:
			return true
	return false


func _choose_site(level, candidates: Array, distances: PackedInt32Array, to_exit: PackedInt32Array, previous: Vector2i, legs: int, escort := false) -> Vector2i:
	# Share the walk to extraction across remaining locations and penalise dead ends.
	# A little separation lets the previous dispatch play before the next interaction.
	var remaining: float = to_exit[previous.y * level.size + previous.x] * level.cell_size
	var stride := clampf(remaining / legs, 18.0, 38.0)
	var closest := INF
	var chosen: Vector2i = level.exit
	for cell: Vector2i in candidates:
		var idx: int = cell.y * level.size + cell.x
		var meters: float = distances[idx] * level.cell_size
		var onward: float = to_exit[idx] * level.cell_size
		if meters <= 0.0 or onward < 0.0:
			continue
		var detour := maxf(0.0, meters + onward - remaining)
		var score := absf(stride - meters) + detour * 0.85 + maxf(0.0, 14.0 - meters) * 2.0
		if legs == 2:
			score += absf(onward - (34.0 if escort else 22.0)) * 1.4
		if escort:
			score += maxf(0.0, 22.0 - onward) * 5.0
		if score < closest:
			closest = score
			chosen = cell
	return chosen


func active() -> bool:
	return index < steps.size()

func operation():
	return operations.get(index)

func authored_operation():
	return authored.get(index)

func searching() -> bool:
	return active() and steps[index].action == "recover"

func station() -> Vector2:
	if in_passage():
		return passage.goal
	if not active():
		return Vector2.INF
	if echo != null and index == 0:
		return echo.stance
	if authored.has(index):
		return authored[index].station()
	if needs_restart:
		return sites[index-1]
	if operations.has(index):
		return operations[index].at
	if steps[index]["action"] == "decode":
		return readers[index][mini(2, floori(work / STRIP_SECONDS))]
	if searching():
		return readers[index][search_focus]
	if steps[index].action == "intercept":
		return courier_at
	return sites[index]

func fuse_position(level) -> Vector3:
	return level.on_floor(readers[index][mini(fuse_hits,2)], 1.45)


func panel_position(level, step_index: int, panel: int) -> Vector3:
	return level.on_floor(sites[step_index], 0.82 + panel * 0.87)


## The target used by the rendered instrument and the player's sight ray.
func aim_point(level) -> Vector3:
	if in_passage():
		return passage.aim(level)
	if authored.has(index):
		return authored[index].target(level)
	if operations.has(index):
		return operations[index].target(level)
	match steps[index].action:
		"track":
			var side := Vector2(cos(sweep) * 1.45, sin(sweep) * 1.2)
			return level.on_floor(sites[index], 2.65 + 0.32 * sin(2.0 * sweep)) + Vector3(side.x, 0.0, side.y)
		"intercept":
			if not dropped:
				return level.on_floor(courier_at, 1.7)
		"isolate":
			return fuse_position(level)
		"sequence":
			return panel_position(level, index, int(steps[index].code[code_step]) - 1)
	return Vector3.INF


func _in_sights(sim, origin: Vector3, ray: Vector3, target: Vector3, radius: float) -> bool:
	var offset := target - origin
	var along := offset.dot(ray)
	if along <= 0.0 or along > CONTACT_RANGE or (offset - ray * along).length_squared() > radius * radius:
		return false
	if float(sim._static_stop(origin, ray)["distance"]) + radius < along:
		return false
	return sim._enemy_trace(origin, ray, maxf(0.0, along - radius)).target.is_empty()


func _can_strike(sim, origin: Vector3, ray: Vector3, target: Vector3, radius: float) -> bool:
	if not _in_sights(sim, origin, ray, target, radius):
		return false
	strike_blocked = not sim.can_reach(target, radius)
	return not strike_blocked


func strike_equipment(sim, origin: Vector3, ray: Vector3) -> Vector3:
	strike_blocked = false
	if sim.attack.is_empty() or not active() or needs_restart or link_left > 0.0:
		return Vector3.INF
	var action: String = steps[index].action
	if echo != null and index == 0:
		return echo.strike(self, sim, origin, ray)
	if authored.has(index):
		return authored[index].strike_equipment(self, sim, origin, ray)
	if operations.has(index):
		return operations[index].strike_equipment(self, sim, origin, ray)
	if action == "sequence":
		var nearest := INF
		var hit := -1
		for i in 3:
			var panel := panel_position(sim.level, index, i)
			var distance := origin.distance_to(panel)
			if distance < nearest and _can_strike(sim, origin, ray, panel, 0.43):
				hit = i
				nearest = distance
		if hit < 0:
			return Vector3.INF
		var at := panel_position(sim.level, index, hit)
		if hit != last_panel:
			last_panel = hit
			var correct := hit + 1 == int(steps[index].code[code_step])
			code_step = code_step + 1 if correct else 0
			# Holding the command on an accepted key must not enter it twice.
			if not correct and hit + 1 == int(steps[index].code[0]):
				last_panel = -1
			sim.events.append({"type":"panel_key", "correct":correct, "at":at})
			if code_step == steps[index].code.size():
				complete(sim)
		return at
	if action != "isolate" and (action != "intercept" or dropped):
		return Vector3.INF
	var target := aim_point(sim.level)
	if not _can_strike(sim, origin, ray, target, 0.42 if action == "intercept" else 0.34):
		return Vector3.INF
	if action == "intercept":
		dropped = true
		sim.events.append({"type":"courier_drop", "at":target})
	else:
		sim.events.append({"type":"fuse_trip", "at":target})
		if steps[index].get("chime", false) and sim.dynamics != null:
			sim.dynamics.lure(sim, Vector2(target.x, target.z))
		fuse_hits += 1
		if fuse_hits == 3:
			complete(sim)
	return target


func duration() -> float:
	if steps[index].has("seconds"):
		return float(steps[index].seconds)
	match steps[index]["action"]:
		"track": return 2.4
		"transmit": return 6.0
		"decode": return 3.0 * STRIP_SECONDS
		"align": return 2.5
		"install": return 1.2
	return 0.8

func instruction(partnered := false) -> String:
	if in_passage():
		return passage.order
	if authored.has(index):
		return authored[index].instruction()
	if needs_restart:
		return "Link lost · return to " + String(steps[index-1]["site"])
	var name := String(steps[index]["site"])
	if operations.has(index):
		return operations[index].instruction(entered, partnered)
	match steps[index]["action"]:
		"assault", "defend":
			if not entered:
				return ("Secure " if steps[index].action == "assault" else "Activate and defend ") + name
			if not inside_zone:
				return "Return to " + name + " · inside the marked perimeter"
			var status := "Clear %d hostiles" % hostiles_left if hostiles_left > 0 else "Hold position"
			if jammed and hostiles_left == 0:
				status = "Clear nearby hostiles"
			return "%s · %s · wave %d/%d" % [name, status, waves_sent, steps[index].waves.size()]
		"intercept": return ("Collect dropped " + name) if dropped else ("Target the courier’s gold latch · " + name)
		"track": return "Track the moving light with your crosshair"
		"boost": return "Dash through %s · Space" % name
		"sequence": return "Target %s · %s · %d/%d" % [name, code_prompt, code_step, steps[index].code.size()]
		"isolate": return "%s · target lit fuse %d/3" % [name,fuse_hits+1]
		"salvage": return "Recover " + name
		"recover": return "%s · recover %d/2" % [name, int(recovered >= 0)]
		"install": return "Deliver %s to %s" % [cargo, name]
		"align": return "Face " + name + " to tune"
		"decode": return "%s · scan strip %d/3" % [name, mini(3,1 + floori(work / STRIP_SECONDS))]
	return "Clear hostiles near " + name if jammed else "Cover " + name

func advance(sim, dt: float) -> void:
	if in_passage():
		passage.advance(self,sim,dt)
		return
	if not active():
		return
	if echo != null and index == 0:
		echo.advance(self, sim)
		return
	if authored.has(index):
		authored[index].advance(self, sim, dt)
		return
	# Equipment is worked from where it stands. For a decode, station() only marks the strip
	# being read, so the waypoint can point at it.
	var site := sites[index - 1] if needs_restart else sites[index]
	var distance: float = sim.pos.distance_to(site)
	if needs_restart:
		if distance < RESTART_RADIUS:
			needs_restart = false
			link_left = link_windows[index]
			sim.events.append({"type":"link_restart"})
		return
	if link_left > 0:
		if distance < LINK_RADIUS:
			link_left = 0
		else:
			link_left = maxf(0,link_left-dt)
			if link_left == 0:
				needs_restart = true
				sim.events.append({"type":"link_lost"})
			return
	var action := String(steps[index]["action"])
	if operations.has(index):
		operations[index].advance(self, sim, dt)
		return
	if action in ["assault", "defend"]:
		_encounter(sim, dt, site, distance)
		return
	if action in ["isolate", "sequence"]:
		return
	if action == "intercept":
		if dropped:
			if sim.pos.distance_to(courier_at) <= 1.8 and sim.level.line_of_sight(sim.pos, courier_at):
				complete(sim)
		else:
			var path := patrols[index]
			if path.size() > 1:
				courier_at = courier_at.move_toward(path[patrol_step], 2.5 * dt)
				if courier_at == path[patrol_step]:
					if patrol_step == path.size() - 1 or patrol_step == 0:
						patrol_direction *= -1
					patrol_step += patrol_direction
		return
	if action == "track":
		sweep = fmod(sweep + dt * 0.95, TAU)
		locked = distance < TRACK_RANGE and _in_sights(sim, sim.eye_position(), sim.sight_direction(), aim_point(sim.level), 0.43)
		work = minf(duration(), work + dt) if locked else maxf(0.0, work - dt * 0.22)
		if work >= duration():
			complete(sim)
		return
	if action == "boost":
		if sim.dash_time > 0.0 and sim.walk_delta.length_squared() > 0.0001:
			var crossing := Geometry2D.get_closest_point_to_segment(site, sim.pos - sim.walk_delta, sim.pos)
			if crossing.distance_to(site) <= 1.0 and sim.level.line_of_sight(crossing, site):
				complete(sim)
		return
	if action == "recover":
		var points := readers[index]
		if recovered < 0:
			search_focus = int(sim.pos.distance_squared_to(points[1]) < sim.pos.distance_squared_to(points[0]))
		var target := points[search_focus]
		if sim.pos.distance_to(target) <= 1.8 and sim.level.line_of_sight(sim.pos, target):
			if recovered < 0:
				recovered = search_focus
				search_focus = 1 - recovered
				sim.events.append({"type":"field_pickup", "site":steps[index].site})
			else:
				complete(sim)
		return
	var radius := 6.0 if action == "transmit" else (4.0 if action == "align" else INTERACTION_RADIUS)
	if distance > radius or not sim.level.line_of_sight(sim.pos, site):
		# The warning must not outlast the hostiles while the operator is away from the set.
		jammed = jammed and sim._hostiles_at(site)
		return
	if not entered:
		entered = true
		sim.events.append({"type":"station_start", "action":action})
	if action == "align" and distance > 0.55 and sim.forward().dot(sim.pos.direction_to(site)) < 0.86:
		return
	jammed = action == "transmit" and sim._hostiles_at(site)
	if jammed:
		return
	var old_strip := floori(work / STRIP_SECONDS)
	work += dt
	if action == "decode" and work < duration() and floori(work / STRIP_SECONDS) != old_strip:
		sim.events.append({"type":"scan_strip"})
	if work < duration():
		return
	complete(sim)

func _encounter(sim, dt: float, site: Vector2, distance: float) -> void:
	var order: Dictionary = steps[index]
	inside_zone = distance <= 6.0 and sim.level.line_of_sight(sim.pos, site)
	if not entered:
		if not inside_zone:
			return
		entered = true
		sim.events.append({"type":"station_start", "action":order.action})
		for enemy: Dictionary in sim.enemies:
			if not enemy.guardian and enemy.pos.distance_to(site) < 12.0:
				enemy.awake = true
	hostiles_left = 0
	for enemy: Dictionary in sim.enemies:
		if enemy.get("field_station", -1) == index:
			hostiles_left += 1
	if hostiles_left == 0 and waves_sent < order.waves.size():
		wave_delay = maxf(0.0, wave_delay - dt)
		if inside_zone and wave_delay <= 0.0:
			var spawned: int = sim.send_field_wave(order.waves[waves_sent], site, index, waves_sent)
			wave_delay = 2.0
			if spawned > 0:
				waves_sent += 1
				hostiles_left = spawned
				sim.events.append({"type":"field_wave", "wave":waves_sent, "count":order.waves.size(), "site":order.site})
	jammed = sim._hostiles_at(site)
	if order.action == "defend" and inside_zone and not jammed:
		work = minf(duration(), work + dt)
	if hostiles_left == 0 and waves_sent == order.waves.size() and inside_zone and not jammed:
		if order.action == "assault" or work >= duration():
			complete(sim)


func complete(sim) -> void:
	var action := String(steps[index]["action"])
	if action in ["salvage", "recover", "intercept", "assault", "escort"]:
		cargo = steps[index]["site"]
	elif action == "install":
		cargo = ""
	sim.events.append({"type":"station_done", "site":station(), "signal":steps[index]["signal"], "step":index})
	# The return circuit still has a deadline. Pursuers can be outrun, unlike site defenders.
	if steps[index].has("pursuit"):
		sim.send_field_wave(steps[index].pursuit, sim.pos, index, waves_sent)
	# Working field equipment includes emergency medical supplies for the next leg.
	var repair := float(sim.cfg["station_heal"]) + float(steps[index].get("medkit", 0.0))
	sim.hp = minf(sim.max_hp, sim.hp + repair + (10.0 if "Reprieve" in sim.bond.picks else 0.0))
	# The rear guard keeps the decoy running while the pilot moves to the transmitter.
	if steps[index].has("decoy_seconds"):
		sim.dynamics.pulse_at = maxf(sim.dynamics.pulse_at, sim.time + steps[index].decoy_seconds)
	index += 1
	while active() and steps[index].get("skip", false):
		index += 1
	if not active() and sim.mission.get("goal") == "guardian":
		for enemy: Dictionary in sim.enemies:
			if enemy.guardian:
				enemy.awake = true
	_start_step()
	fuse_hits = 0
	recovered = -1
	search_focus = 0
	link_left = link_windows[index] if active() and steps[index].get("timed_link", false) else 0.0
	work = 0.0
	entered = false
	jammed = false
