extends RefCounted
## A scavenge run's rules, separate from how it's drawn (scripts/screens/scavenge.gd), so tests can
## play it headlessly. The survivor walks a generated map (level.gd), shoots the region's creatures
## with an issued weapon, collects reactor cells, and keeps them by reaching the extraction beacon,
## which a guardian watches over. Dying or abandoning the run keeps only a share (death_keep).
##
## Some runs hold a wild creature (`wild`). Standing beside it for a moment calms it, though the
## noise draws a pack; a calmed creature follows the survivor and comes home only if the run is
## extracted.
##
## Creatures wind up before a melee blow, so stepping back in time dodges it, and some spit slow
## globs that can be sidestepped. Shots knock creatures back a little.
##
## Movement stays on the canyon floor. Shots use the eye position and the full look direction.
## Yaw 0 looks along +x and positive yaw turns toward +z.

const Level = preload("res://scripts/scavenge/level.gd")
## The beacon's footprint, which nothing walks through (well inside extract_radius).
const BEACON_RADIUS := 0.75
const EYE_HEIGHT := 1.15
const MAX_PITCH := PI * 0.29

var cfg: Dictionary
var weapon: Dictionary
var level: Level
var static_impact: Callable
var rng := RandomNumberGenerator.new()
var etype := ""
var hp_mult := 1.0
var damage_mult := 1.0
## Regions taken on later pay more: crates and creature drops scale by tier (tier_cell_step).
var cell_mult := 1.0

var pos := Vector2.ZERO
var yaw := 0.0
var pitch := -0.11
var hp := 100.0
var max_hp := 100.0
var cells := 0
var kills := 0
var time := 0.0
## "playing", then "extracted", "dead" or "abandoned".
var state := "playing"
var extract_progress := 0.0
var velocity := Vector2.ZERO
## Intentional movement after collision, excluding knockback and beacon correction.
var walk_delta := Vector2.ZERO
var shot_cooldown := 0.0
var spool := 0.0
## Player volleys keep their original sight line and the distance to static cover.
var volleys: Array[Dictionary] = []
## The weapon heats with every shot and cools when it rests; at 1.0 it overheats and vents,
## firing nothing until it has cooled all the way.
var heat := 0.0
var overheated := false
var _since_shot := 99.0
var hurt_time := 0.0
## A dash: a quick burst in one direction, untouchable while it lasts (cfg player.dash).
var dash_time := 0.0
var dash_ready := 0.0
var dash_dir := Vector2.ZERO
var _untouchable := 0.0
## The extraction uplink: started by reaching the beacon, charged by holding the area around it
## while waves attack (cfg "extraction"). extract_progress counts up to extract_seconds.
var extracting := false
var waves_sent := 0
var _outside_zone := false
## The region's rule (cfg "region_rules" by type), or empty.
var rule: Dictionary = {}
## Corrosive puddles left by spit: {"id", "pos", "life", "radius"}.
var puddles: Array = []
## Creatures about to burst after falling: {"id", "pos", "fuse"}.
var fuses: Array = []
## How long the survivor has been standing still, for radiation.
var still_time := 0.0
var _hazard_tick := 0.0
## Where the last hit came from, for the HUD's damage direction.
var hurt_from := Vector2.ZERO

## {"id", "kind", "pos", "hp", "max_hp", "awake", "cooldown", "windup", "stagger", "flash", plus the kind's stats}
var enemies: Array = []
## {"id", "kind" ("cache", "medkit" or "cell"), "pos", "amount"}
var pickups: Array = []
## Spit in flight: {"id", "kind", "pos", "launch", "launch_height", "vel", "damage"}
var projectiles: Array = []
## What happened this step, for sounds and effects: {"type": "shot"|"hit"|"kill"|"hurt"|"pickup"|
## "spawn"|"windup"|"strike"|"spit"|"splat"|"miss", ...}
var events: Array = []

## The run's wild creature, or empty: {"model", "pos", "calm" (seconds so far), "calmed", "seen",
## "ambushed"}.
var wild: Dictionary = {}

var _next_id := 0
var _reinforce_timer := 0.0
var _flow := PackedInt32Array()
var _flow_from := Vector2i(-1, -1)


func _init(config: Dictionary, seed_value: int, enemy_type := "", tier := 0, wild_model := "") -> void:
	cfg = config
	rng.seed = seed_value
	# A separate draw keeps all map, creature and loot rolls reproducible.
	var armory_rng := RandomNumberGenerator.new()
	armory_rng.seed = hash("armory/%d" % seed_value)
	weapon = cfg["weapons"][armory_rng.randi_range(0, cfg["weapons"].size() - 1)]
	etype = enemy_type
	hp_mult = 1.0 + float(cfg.get("tier_hp_step", 0.0)) * tier
	damage_mult = 1.0 + float(cfg.get("tier_damage_step", 0.0)) * tier
	cell_mult = 1.0 + float(cfg.get("tier_cell_step", 0.0)) * tier
	rule = (cfg.get("region_rules", {}) as Dictionary).get(enemy_type, {})
	if rule_is("swarm"):
		hp_mult *= float(rule.get("hp_mult", 1.0))
	level = Level.generate(cfg, seed_value, enemy_type)
	max_hp = float(cfg["player"]["hp"])
	hp = max_hp
	pos = level.center_of(level.start)
	# Face the most open direction out of the crash site.
	var best := -1.0
	for a in 8:
		var d := Vector2.from_angle(a * TAU / 8.0)
		var reach: float = level.ray_to_wall(pos, d, 30.0)
		if reach > best:
			best = reach
			yaw = a * TAU / 8.0
	level.place_lander(forward())
	for pack in level.packs:
		for i in pack["kinds"].size():
			_spawn(String(pack["kinds"][i]), level.center_of(pack["cells"][i]) + Vector2(rng.randf_range(-0.4, 0.4), rng.randf_range(-0.4, 0.4)), false)
		if rule_is("swarm") and not pack["cells"].is_empty():
			_spawn(String(rule["extra"]), level.center_of(pack["cells"][0]) + Vector2(rng.randf_range(-0.5, 0.5), rng.randf_range(-0.5, 0.5)), false)
	var guard := String(cfg.get("guardian", ""))
	if guard != "":
		var g := _spawn(guard, exit_pos() + Vector2(1.28, 1.28), false)
		g["guardian"] = true
		# The guardian is a fight of its own already; region shields stay on the smaller creatures.
		g["shield"] = 0.0
		g["max_shield"] = 0.0
	for p in level.pickups:
		var amount := 0
		if p["kind"] == "cache":
			amount = roundi(rng.randi_range(int(cfg["cache_cells"][0]), int(cfg["cache_cells"][1])) * cell_mult)
		else:
			amount = int(cfg["medkit_hp"])
		_add_pickup(String(p["kind"]), level.center_of(p["cell"]), amount)
	if wild_model != "":
		_place_wild(wild_model)


## Puts the wild creature in a room away from the crash site and the beacon (a random one, so finding
## it takes some exploring).
func _place_wild(model_id: String) -> void:
	var options: Array[Rect2i] = []
	for r in level.rooms:
		if not r.has_point(level.start) and not r.has_point(level.exit):
			options.append(r)
	if options.is_empty():
		options = level.rooms.duplicate()
	var room: Rect2i = options[rng.randi_range(0, options.size() - 1)]
	wild = {"model": model_id, "pos": level.center_of(room.get_center()) + Vector2(0.3, -0.2), "calm": 0.0,
		"calmed": false, "seen": false, "ambushed": false}


## Whether this region plays by the named rule ("volatile", "corrosive", ...).
func rule_is(name: String) -> bool:
	return String(rule.get("rule", "")) == name


## The wild creature's discovery settings (data/scavenge.json "discovery").
func _disc(key: String, fallback: Variant) -> Variant:
	return (cfg.get("discovery", {}) as Dictionary).get(key, fallback)


func forward() -> Vector2:
	return Vector2.from_angle(yaw)


func look(turn: float, lift: float) -> void:
	yaw = wrapf(yaw + turn, -PI, PI)
	pitch = clampf(pitch + lift, -MAX_PITCH, MAX_PITCH)


func eye_position() -> Vector3:
	return level.on_floor(pos, EYE_HEIGHT)


func sight_direction() -> Vector3:
	var f := forward() * cos(pitch)
	return Vector3(f.x, sin(pitch), f.y)


static func hit_height(enemy: Dictionary) -> float:
	return float(enemy["height"])


static func hit_radius(enemy: Dictionary) -> float:
	return float(enemy["radius"]) + 0.15


func exit_pos() -> Vector2:
	return level.center_of(level.exit)


func start_pos() -> Vector2:
	return level.center_of(level.start)


func _spawn(kind: String, at: Vector2, awake: bool) -> Dictionary:
	var k: Dictionary = cfg["kinds"][kind]
	_next_id += 1
	var e := {"id": _next_id, "kind": kind, "pos": at, "hp": float(k["hp"]) * hp_mult, "max_hp": float(k["hp"]) * hp_mult,
		"awake": awake, "cooldown": rng.randf_range(0.0, 0.6), "windup": 0.0, "stagger": 0.0, "flash": 0.0,
		"speed": float(k["speed"]), "damage": float(k["damage"]) * damage_mult, "attack_every": float(k["attack_every"]),
		"reach": float(k["reach"]), "cells": roundi(int(k["cells"]) * cell_mult), "height": float(k["height"]), "radius": float(k["radius"]),
		"spit": k.get("spit", {}), "spit_timer": rng.randf_range(0.5, 1.5), "guardian": false,
		# Heavy creatures shrug off shots: no stagger, and a hit doesn't spoil their wind-up.
		"poise": bool(k.get("poise", false)), "slam": k.get("slam", {}), "slamming": false,
		"flank": float(k.get("flank", 0.0)) * (1.0 if rng.randf() < 0.5 else -1.0),
		"rush": k.get("rush", {}), "hits": 0, "rush_time": 0.0, "rush_ready": 0.0,
		"charge": k.get("charge", {}), "charge_state": "", "charge_time": 0.0, "charge_ready": rng.randf_range(1.0, 2.5),
		"charge_dir": Vector2.ZERO, "charge_left": 0.0, "shield": 0.0, "max_shield": 0.0}
	if rule_is("shielded"):
		e["max_shield"] = e["max_hp"] * float(rule["shield"])
		e["shield"] = e["max_shield"]
	enemies.append(e)
	return e


func _add_pickup(kind: String, at: Vector2, amount: int) -> Dictionary:
	_next_id += 1
	var pickup := {"id": _next_id, "kind": kind, "pos": at, "amount": amount}
	pickups.append(pickup)
	return pickup


## `move` is (strafe right, forward). Look and movement apply before a shot in the same step.
func step(dt: float, move: Vector2, turn := 0.0, lift := 0.0, fire := false, request_dash := false) -> void:
	events.clear()
	if state != "playing":
		return
	time += dt
	look(turn, lift)
	if request_dash:
		dash(move)
	shot_cooldown = maxf(0.0, shot_cooldown - dt)
	_cool(dt)
	if weapon.has("spin_up"):
		if fire and not overheated:
			spool = move_toward(spool, 1.0, dt / float(weapon["spin_up"]))
		else:
			spool = move_toward(spool, 0.0, dt / float(weapon["spin_down"]))
	hurt_time = maxf(0.0, hurt_time - dt)
	dash_ready = maxf(0.0, dash_ready - dt)
	_untouchable = maxf(0.0, _untouchable - dt)
	_walk(dt, move.limit_length())
	if not volleys.is_empty():
		_advance_rounds(dt)
	if fire:
		shoot()
	_update_enemies(dt)
	_update_projectiles(dt)
	_update_hazards(dt)
	_collect()
	if not extracting:
		_reinforce(dt)
	_update_wild(dt)
	_update_extraction(dt)


## Reaching the beacon starts the uplink; from then on it charges while the survivor holds the
## area around it, and the waves arrive as the charge passes their times.
func _update_extraction(dt: float) -> void:
	if state != "playing":
		return
	var d := pos.distance_to(exit_pos())
	var x: Dictionary = cfg.get("extraction", {})
	if not extracting:
		if d > float(cfg["extract_radius"]):
			return
		extracting = true
		events.append({"type": "extract_start"})
	var waves: Array = x.get("waves", [])
	while waves_sent < waves.size() and extract_progress >= float(waves[waves_sent]["at"]):
		_send_wave(waves[waves_sent]["pack"], waves_sent)
		waves_sent += 1
	if d <= float(x.get("hold_radius", cfg["extract_radius"])):
		_outside_zone = false
		extract_progress += dt
		if extract_progress >= float(cfg["extract_seconds"]):
			state = "extracted"
	elif not _outside_zone:
		_outside_zone = true
		events.append({"type": "extract_paused"})


func _send_wave(pack: Array, index: int) -> void:
	var at = _reinforce_spot(cfg.get("extraction", {}).get("spawn_band", [5, 11]))
	if at == null:
		at = exit_pos() + Vector2.from_angle(rng.randf() * TAU) * 4.0
	for kind in pack:
		_spawn(String(kind), at + Vector2(rng.randf_range(-0.6, 0.6), rng.randf_range(-0.6, 0.6)), true)
	events.append({"type": "wave", "index": index, "at": at, "count": (cfg.get("extraction", {}).get("waves", []) as Array).size()})


## Whether the extraction zone holds the survivor (where the uplink charges).
func in_extraction_zone() -> bool:
	return pos.distance_to(exit_pos()) <= float(cfg.get("extraction", {}).get("hold_radius", cfg["extract_radius"]))


## Starts a dash along `move` (strafe right, forward; the facing direction when idle). Returns
## whether it started: it needs its cooldown.
func dash(move := Vector2.ZERO) -> bool:
	var d: Dictionary = cfg["player"].get("dash", {})
	if state != "playing" or d.is_empty() or dash_ready > 0.0 or dash_time > 0.0:
		return false
	var f := forward()
	var dir := f * move.y + Vector2(-f.y, f.x) * move.x
	dash_dir = dir.normalized() if dir.length() > 0.1 else f
	dash_time = float(d["seconds"])
	dash_ready = float(d["cooldown"])
	_untouchable = float(d["seconds"]) + float(d.get("grace", 0.0))
	events.append({"type": "dash", "dir": dash_dir})
	return true


## Untouchable for the length of a dash (and a beat after).
func dodging() -> bool:
	return _untouchable > 0.0


## The region's lingering dangers: burning puddles, bursting bodies and radiation.
func _update_hazards(dt: float) -> void:
	for p in puddles.duplicate():
		p["life"] -= dt
		if p["life"] <= 0.0:
			puddles.erase(p)
			events.append({"type": "puddle_gone", "id": p["id"]})
		elif pos.distance_to(p["pos"]) <= float(p["radius"]) + float(cfg["player"]["radius"]) * 0.5:
			_hurt(float(rule["dps"]) * damage_mult * dt, p["pos"], true)
	for f in fuses.duplicate():
		f["fuse"] -= dt
		if f["fuse"] <= 0.0:
			fuses.erase(f)
			events.append({"type": "burst", "id": f["id"], "at": f["pos"], "radius": float(rule["radius"])})
			if pos.distance_to(f["pos"]) <= float(rule["radius"]) + float(cfg["player"]["radius"]):
				_hurt(float(rule["damage"]) * damage_mult, f["pos"])
	if rule_is("irradiated"):
		if velocity.length() < float(rule["speed"]):
			still_time += dt
			if still_time > float(rule["grace"]):
				_hurt(float(rule["dps"]) * damage_mult * dt, pos, true)
		else:
			still_time = 0.0


## How strongly radiation is building on a survivor standing still, 0..1 (1 = taking damage).
func radiation() -> float:
	if not rule_is("irradiated"):
		return 0.0
	return clampf(still_time / float(rule["grace"]), 0.0, 1.0)


func _walk(dt: float, move: Vector2) -> void:
	var player: Dictionary = cfg["player"]
	var f := forward()
	var right := Vector2(-f.y, f.x)
	var desired := (f * move.y + right * move.x) * float(player["speed"])
	if dash_time > 0.0:
		# A dash overrides steering, then hands back at walking speed.
		dash_time = maxf(0.0, dash_time - dt)
		velocity = dash_dir * (float(player["dash"]["speed"]) if dash_time > 0.0 else float(player["speed"]))
	else:
		var braking := velocity.dot(desired - velocity) < 0.0
		var rate := float(player["braking"] if braking else player["acceleration"])
		velocity = velocity.move_toward(desired, rate * dt)
	var attempted := velocity * dt
	var radius := float(player["radius"])
	var previous := pos
	pos = _slide(pos, attempted, radius)
	walk_delta = pos - previous
	if not is_equal_approx(walk_delta.x, attempted.x):
		velocity.x = 0.0
	if not is_equal_approx(walk_delta.y, attempted.y):
		velocity.y = 0.0
	# Slide around the beacon without adding to the stride or pushing through a wall.
	var off := pos - exit_pos()
	var clear := BEACON_RADIUS + radius
	if off.length() < clear:
		var normal := off.normalized() if off.length_squared() > 0.000001 else Vector2.RIGHT
		var edge := exit_pos() + normal * clear
		if not _blocked(edge, radius):
			pos = edge
		else:
			pos = previous
		if previous.distance_to(exit_pos()) >= clear:
			walk_delta = pos - previous
		velocity = velocity.slide(normal) if velocity.dot(normal) < 0.0 else velocity


## Moves a circle of `radius` by `delta`, sliding along walls one axis at a time.
func _slide(from: Vector2, delta: Vector2, radius: float) -> Vector2:
	var p := from
	if not _blocked(p + Vector2(delta.x, 0), radius):
		p.x += delta.x
	if not _blocked(p + Vector2(0, delta.y), radius):
		p.y += delta.y
	return p


func _blocked(p: Vector2, radius: float) -> bool:
	return not level.footprint_open(p, radius) or level.lander_blocks(p,radius)


## Heat bleeds off once the weapon has rested a moment; an overheated weapon vents faster but stays
## locked until it is cold.
func _cool(dt: float) -> void:
	_since_shot += dt
	if overheated:
		heat = maxf(0.0, heat - float(weapon.get("vent_rate", 0.6)) * dt)
		if heat <= 0.0:
			overheated = false
			events.append({"type": "vented"})
	elif _since_shot >= float(weapon.get("cool_delay", 0.3)):
		heat = maxf(0.0, heat - float(weapon.get("cool_rate", 0.34)) * dt)


## Whether pulling the trigger now would fire.
func can_fire() -> bool:
	return state == "playing" and shot_cooldown <= 0.0 and not overheated


## The first visible surface or hostile along the same ray the camera uses.
func trace_shot(yaw_offset := 0.0) -> Dictionary:
	var eye := eye_position()
	var ray := sight_direction().rotated(Vector3.UP, -yaw_offset)
	var stop := _static_stop(eye, ray)
	var trace := _enemy_trace(eye, ray, stop["distance"])
	if trace["target"].is_empty():
		trace["surface"] = stop["surface"]
	return trace


## Static scenery cannot move during a shot. Trace it once at launch, even
## for a slow orb that spends several seconds crossing the room.
func _static_stop(eye: Vector3, ray: Vector3) -> Dictionary:
	var flat := Vector2(ray.x, ray.z)
	var planar_scale := flat.length()
	var limit := float(weapon["range"])
	var distance := limit
	var surface := ""
	if static_impact.is_valid():
		# At runtime trace the displayed bank, plateau, and instrument meshes.
		distance = static_impact.call(eye, ray, limit)
		if distance < limit:
			var at := eye + ray*distance
			surface = "floor" if absf(level.floor_height(Vector2(at.x,at.z))-at.y) < 0.035 else "wall"
	else:
		var wall := level.ray_to_wall(Vector2(eye.x, eye.z), flat / planar_scale, limit * planar_scale, eye.y, ray.y / planar_scale)
		if wall < limit * planar_scale:
			distance = wall / planar_scale
			surface = "wall"
		var floor_distance := level.ray_to_floor(eye, ray, distance)
		if floor_distance < distance:
			distance = floor_distance
			surface = "floor"
	return {"distance": distance, "surface": surface}


func _enemy_trace(origin: Vector3, ray: Vector3, distance: float) -> Dictionary:
	var flat := Vector2(ray.x, ray.z)
	var planar_scale := flat.length()
	var forward_dir := flat / planar_scale
	var target := {}
	for enemy: Dictionary in enemies:
		var hit := _body_entry(enemy, origin, forward_dir, planar_scale, ray.y, distance)
		if hit < distance:
			distance = hit
			target = enemy
	return {"at": origin + ray * distance, "surface": "" if target.is_empty() else "creature", "target": target, "ray": ray}


## Intersect the enemy's upright body cylinder. Choose the first surface, including when
## a wide creature is in front of the center of a narrower one.
func _body_entry(enemy: Dictionary, origin: Vector3, forward_dir: Vector2, planar_scale: float, rise: float, limit: float) -> float:
	var delta: Vector2 = enemy["pos"] - Vector2(origin.x, origin.z)
	var side := delta.cross(forward_dir)
	var radius := hit_radius(enemy)
	var disc := radius * radius - side * side
	if disc < 0.0:
		return INF
	var along := delta.dot(forward_dir)
	if along < -radius or along > limit * planar_scale + radius:
		return INF
	var reach := sqrt(disc)
	var entry := maxf(0.0, (along - reach) / planar_scale)
	var exit := (along + reach) / planar_scale
	var height := hit_height(enemy)
	var relative_eye := origin.y - level.floor_height(enemy["pos"])
	if is_zero_approx(rise):
		if relative_eye > height or relative_eye < 0.0:
			return INF
	else:
		var floor_hit := -relative_eye / rise
		var crest_hit := (height - relative_eye) / rise
		entry = maxf(entry, minf(floor_hit, crest_hit))
		exit = minf(exit, maxf(floor_hit, crest_hit))
	return entry if entry <= exit else INF


func shoot() -> bool:
	if not can_fire():
		return false
	shot_cooldown = lerpf(float(weapon.get("cold_cooldown", weapon["cooldown"])), float(weapon["cooldown"]), spool)
	heat = minf(1.0, heat + float(weapon["heat_per_shot"]) * (float(rule["heat_mult"]) if rule_is("magnetic") else 1.0))
	_since_shot = 0.0
	var origin := eye_position()
	var trace := {}
	if weapon.has("round_speed"):
		_launch_volley(origin)
	else:
		trace = trace_shot()
		events.append({"type": "shot", "at": trace["at"]})
	if heat >= 0.999:
		heat = 1.0
		overheated = true
		events.append({"type": "overheat"})
	# Gunfire wakes creatures that can see the survivor.
	for e in enemies:
		if not e["awake"] and pos.distance_to(e["pos"]) < float(cfg["sight"]) * 0.6 and level.line_of_sight(pos, e["pos"]):
			e["awake"] = true
	if not trace.is_empty():
		_resolve_impacts([trace], origin)
	return true


func _launch_volley(origin: Vector3) -> void:
	var directions := [sight_direction()]
	var spread := deg_to_rad(float(weapon.get("spread_degrees", 0.0)))
	if spread > 0.0:
		for offset: float in [-spread, spread]:
			directions.append(sight_direction().rotated(Vector3.UP, offset))
	var rounds: Array[Dictionary] = []
	for ray: Vector3 in directions:
		var terrain := _static_stop(origin, ray)
		rounds.append({"ray": ray, "limit": terrain["distance"], "surface": terrain["surface"], "port": rounds.size()})
	var volley := {"origin": origin, "basis": Basis.looking_at(directions[0]), "distance": 0.0, "rounds": rounds}
	volleys.append(volley)
	events.append({"type": "shot", "at": origin + directions[0] * rounds[0]["limit"]})


func _advance_rounds(dt: float) -> void:
	var stride := float(weapon["round_speed"]) * dt
	for i in range(volleys.size() - 1, -1, -1):
		var volley := volleys[i]
		var origin: Vector3 = volley["origin"]
		var traveled: float = volley["distance"]
		var rounds: Array = volley["rounds"]
		var impacts := []
		for j in range(rounds.size() - 1, -1, -1):
			var round_data: Dictionary = rounds[j]
			var ray: Vector3 = round_data["ray"]
			var remaining := float(round_data["limit"]) - traveled
			var trace := _enemy_trace(origin + ray * traveled, ray, minf(stride, remaining))
			if trace["target"].is_empty():
				if remaining > stride:
					continue
				trace["surface"] = round_data["surface"]
			rounds.remove_at(j)
			impacts.append(trace)
		volley["distance"] = traveled + stride
		if not impacts.is_empty():
			_resolve_impacts(impacts, origin)
		if rounds.is_empty():
			volleys.remove_at(i)


func _resolve_impacts(traces: Array, origin: Vector3) -> void:
	var hits := {}
	for trace: Dictionary in traces:
		var target: Dictionary = trace["target"]
		if target.is_empty():
			if trace["surface"] != "":
				events.append({"type": "miss", "at": trace["at"] - trace["ray"] * 0.035})
			continue
		if not hits.has(target["id"]):
			hits[target["id"]] = []
		hits[target["id"]].append(trace)
	for group: Array in hits.values():
		if group[0]["target"]["hp"] > 0.0:
			_hit(group, origin)


func _hit(traces: Array, origin: Vector3) -> void:
	var trace: Dictionary = traces[0]
	var target: Dictionary = trace["target"]
	var height := hit_height(target)
	var vital := level.on_floor(target["pos"], height * 0.70) - origin
	var weak_radius := minf(hit_radius(target), height * 0.65) * float(weapon["weak_spot"])
	var base_damage := float(weapon["damage"])
	if rule_is("armored") and Vector2(origin.x, origin.z).distance_to(target["pos"]) > float(rule["range"]):
		base_damage *= float(rule["mult"])
	var crit := false
	var shielded := false
	var dealt := 0.0
	for bolt: Dictionary in traces:
		var ray: Vector3 = bolt["ray"]
		var weak := (vital - ray * maxf(0.0, vital.dot(ray))).length() <= weak_radius
		var damage := base_damage * (float(weapon["weak_mult"]) if weak else 1.0)
		shielded = _damage(target, damage, weak) or shielded
		crit = crit or weak
		dealt += damage
	target["flash"] = 0.1
	target["awake"] = true
	target["hits"] += 1
	# A hit staggers light creatures: knocked back, their wind-up spoiled. Heavy ones barely flinch.
	if not target["poise"]:
		target["stagger"] = float(weapon.get("stagger", 0.15))
		target["windup"] = 0.0
		var ray: Vector3 = trace["ray"]
		var push := Vector2(ray.x, ray.z).normalized()
		target["pos"] = _slide(target["pos"], push * float(weapon.get("knockback", 0.3)) / (target["radius"] / 0.35), target["radius"] * 0.8)
	var rush: Dictionary = target["rush"]
	if not rush.is_empty() and target["hits"] >= int(rush["after_hits"]) and target["rush_ready"] <= 0.0 and target["windup"] <= 0.0:
		target["rush_time"] = float(rush["seconds"])
		target["rush_ready"] = float(rush["every"])
		target["hits"] = 0
		events.append({"type": "rush", "id": target["id"]})
	events.append({"type": "hit", "id": target["id"], "at": trace["at"], "crit": crit, "shielded": shielded})
	if rule_is("conductive"):
		# The arc jumps on to the nearest other creature close by.
		var next = null
		var best := float(rule["range"])
		for e in enemies:
			var gap: float = e["pos"].distance_to(target["pos"])
			if e != target and gap < best and level.line_of_sight(e["pos"], target["pos"]):
				best = gap
				next = e
		if next != null:
			_damage(next, dealt * float(rule["share"]), false)
			next["flash"] = 0.1
			next["awake"] = true
			events.append({"type": "arc", "from": trace["at"], "to": level.on_floor(next["pos"], hit_height(next) * 0.60), "id": next["id"]})
			if next["hp"] <= 0.0:
				_kill(next)
	if target["hp"] <= 0.0:
		_kill(target)


## Takes `amount` off a creature, through its shield first if it has one: a shield shrugs off most of
## an ordinary hit, but a weak-spot hit lands in full. Returns whether a shield took the hit.
func _damage(target: Dictionary, amount: float, crit: bool) -> bool:
	if target["shield"] <= 0.0:
		target["hp"] -= amount
		return false
	var into_shield := amount if crit else amount * float(rule.get("body_hits", 1.0))
	var absorbed := minf(target["shield"], into_shield)
	target["shield"] -= absorbed
	# Whatever the shield couldn't hold passes through at full strength.
	var spill := into_shield - absorbed
	target["hp"] -= spill / (1.0 if crit else float(rule.get("body_hits", 1.0)))
	if target["shield"] <= 0.0:
		events.append({"type": "shield_break", "id": target["id"], "at": target["pos"]})
	return true


func _kill(e: Dictionary) -> void:
	enemies.erase(e)
	kills += 1
	var cell := _add_pickup("cell", _cell_landing(e), int(e["cells"]))
	events.append({"type": "kill", "id": e["id"], "pos": e["pos"], "kind": e["kind"], "drop": cell})
	if rule_is("volatile"):
		fuses.append({"id": e["id"], "pos": e["pos"], "fuse": float(rule["fuse"])})
		events.append({"type": "fuse", "id": e["id"], "at": e["pos"], "radius": float(rule["radius"]), "fuse": float(rule["fuse"])})


## Eject the cell clear of the chassis along an open path. Collection uses the
## same landing point the survivor sees, including on ramps and beside walls.
func _cell_landing(e: Dictionary) -> Vector2:
	var at: Vector2 = e["pos"]
	var travel := (pos - at).limit_length(hit_radius(e) + 0.4 * hit_height(e) + 0.2)
	var beacon := exit_pos()
	for angle: float in [0.0, PI * 0.5, -PI * 0.5, PI]:
		var landing := at + travel.rotated(angle)
		if landing.distance_to(beacon) > BEACON_RADIUS + 0.28 and _clear_path(at, landing, 0.28):
			return landing
	return at


## Damage to the survivor. A dash slips past blows and spit; `hazard` damage (puddles, radiation)
## ticks every step regardless, and only flashes the HUD now and then.
func _hurt(amount: float, from: Vector2, hazard := false) -> void:
	if dodging() and not hazard:
		events.append({"type": "dodged", "from": from})
		return
	hp -= amount
	if hazard:
		_hazard_tick -= amount
		if _hazard_tick > 0.0 and hp > 0.0:
			return
		_hazard_tick = 4.0
	# A hit startles a creature that isn't calm yet.
	if not wild.is_empty() and not wild["calmed"]:
		wild["calm"] = float(wild["calm"]) * 0.75
	hurt_time = 0.35
	hurt_from = from
	events.append({"type": "hurt", "from": from, "hazard": hazard})
	if hp <= 0.0:
		hp = 0.0
		state = "dead"


func _update_enemies(dt: float) -> void:
	var here := level.cell_at(pos)
	var player_radius := float(cfg["player"]["radius"])
	for e in enemies:
		if state != "playing":
			return
		e["flash"] = maxf(0.0, e["flash"] - dt)
		e["spit_windup"] = false
		e["cooldown"] = maxf(0.0, e["cooldown"] - dt)
		e["rush_time"] = maxf(0.0, e["rush_time"] - dt)
		e["rush_ready"] = maxf(0.0, e["rush_ready"] - dt)
		e["charge_ready"] = maxf(0.0, e["charge_ready"] - dt)
		var at: Vector2 = e["pos"]
		var to := pos - at
		var dist := to.length()
		if not e["awake"]:
			var wake := float(cfg.get("guardian_wake", 8.0)) if e["guardian"] else float(cfg["sight"])
			if dist < wake and level.line_of_sight(e["pos"], pos):
				e["awake"] = true
			continue
		if e["stagger"] > 0.0:
			e["stagger"] = maxf(0.0, e["stagger"] - dt)
			continue
		if e["charge_state"] != "":
			_charging(e, dt)
			continue
		var reach: float = e["reach"] + player_radius
		var slam: Dictionary = e["slam"]
		# A blow lands after its wind-up only if the survivor is still in reach.
		if e["windup"] > 0.0:
			e["windup"] -= dt
			if e["windup"] <= 0.0:
				e["windup"] = 0.0
				e["cooldown"] = e["attack_every"]
				events.append({"type": "strike", "id": e["id"]})
				if e["slamming"]:
					e["cooldown"] = float(slam.get("every", e["attack_every"]))
					# A slam shakes the whole area around the creature: only getting clear avoids it.
					e["slamming"] = false
					events.append({"type": "slam", "id": e["id"], "at": e["pos"], "radius": float(slam["radius"])})
					if dist <= float(slam["radius"]) + player_radius and level.line_of_sight(at, pos):
						_hurt(float(slam["damage"]) * damage_mult, e["pos"])
				elif dist <= reach + 0.25 and level.line_of_sight(e["pos"], pos):
					_hurt(e["damage"], e["pos"])
				else:
					events.append({"type": "whiff", "id": e["id"]})
			continue
		var sees := level.line_of_sight(at, pos)
		if not slam.is_empty() and dist <= float(slam["radius"]) * 0.8 and sees:
			if e["cooldown"] <= 0.0:
				e["windup"] = float(slam["windup"])
				e["slamming"] = true
				events.append({"type": "slam_windup", "id": e["id"]})
				continue
		elif dist <= reach and sees:
			if e["cooldown"] <= 0.0:
				e["windup"] = float(cfg.get("windup", 0.3))
				events.append({"type": "windup", "id": e["id"], "kind": e["kind"]})
			continue
		var enemy_radius: float = e["radius"]
		var radius := enemy_radius * 0.8
		var charge: Dictionary = e["charge"]
		var can_charge: bool = sees and not charge.is_empty() and e["charge_ready"] <= 0.0 \
			and dist >= float(charge["range"][0]) and dist <= float(charge["range"][1])
		if can_charge and _clear_path(at, pos, radius):
			e["charge_state"] = "aim"
			e["charge_time"] = float(charge["windup"])
			e["charge_dir"] = to / dist
			e["charge_left"] = minf(dist + 2.5, float(charge["range"][1]) + 2.5)
			events.append({"type": "charge_windup", "id": e["id"]})
			continue
		var spit: Dictionary = e["spit"]
		if not spit.is_empty() and sees:
			e["spit_timer"] -= dt
			if dist >= float(spit["range"][0]) and dist <= float(spit["range"][1]):
				e["spit_windup"] = e["spit_timer"] <= 0.38
				if e["spit_timer"] <= 0.0:
					e["spit_windup"] = false
					e["spit_timer"] = float(spit["every"]) * rng.randf_range(0.85, 1.2)
					_next_id += 1
					var launch: Vector2 = e["pos"] + to / dist * (e["radius"] + 0.1)
					var projectile := {"id": _next_id, "kind": e["kind"], "pos": launch, "launch": launch,
						"launch_height": hit_height(e) * 0.49,
						"vel": to / dist * float(spit["speed"]), "damage": float(spit["damage"]) * damage_mult}
					projectiles.append(projectile)
					events.append({"type": "spit", "id": e["id"], "projectile": projectile.duplicate()})
				# Spitters keep their distance instead of closing in.
				if dist < float(spit["range"][1]) * 0.75:
					continue
		# Straight at the survivor only when the whole body fits along the way; otherwise round the
		# corners along the flow field, so wide creatures don't wedge themselves in a doorway.
		# A ranged enemy holding position above does not need a movement sweep.
		var clear: bool = sees and not can_charge and _clear_path(at, pos, radius)
		var goal := pos if clear else _downhill(at, here)
		if not clear and not _clear_path(at, goal, radius):
			goal = level.center_of(level.cell_at(at))
		var dir := (goal - at).normalized()
		# Keep the flank only if the side step and the approach from there
		# both fit. Otherwise it can alternate between a wall and the flow field.
		if clear and e["flank"] != 0.0 and dist > 2.0:
			var flank := dir.rotated(e["flank"] * clampf((dist - 2.0) / 5.0, 0.0, 1.0))
			var ahead := at + flank * 0.8
			if _clear_path(at, ahead, radius) and _clear_path(ahead, pos, radius):
				dir = flank
		# Keep a little space from other creatures so packs spread out.
		for o in enemies:
			var away: Vector2 = at - o["pos"]
			var gap := away.length_squared()
			var spacing: float = enemy_radius + o["radius"]
			if gap > 0.000001 and gap < spacing * spacing:
				dir += away / sqrt(gap) * 0.6
		var advance := dir.normalized()
		var speed: float = e["speed"]
		if e["rush_time"] > 0.0:
			speed *= float(e["rush"]["speed_mult"])
		var next := _slide(at, advance * speed * dt, radius)
		if next.distance_to(at) < speed * dt * 0.32:
			next = _slide(at, at.direction_to(goal) * speed * dt, radius)
		e["pos"] = next


## Sample the footprint used by movement along a straight segment.
func _clear_path(a: Vector2, b: Vector2, radius: float) -> bool:
	var steps := maxi(1, ceili(a.distance_to(b) / 0.20))
	if steps > 2 and level.sweep_bounds_open(a, b, radius):
		return true
	for i in range(1, steps + 1):
		if _blocked(a.lerp(b, float(i) / steps), radius):
			return false
	return true


## The visible attack stops where the charging creature's footprint meets a wall.
func charge_distance(e: Dictionary) -> float:
	var at: Vector2 = e["pos"]
	var dir: Vector2 = e["charge_dir"]
	var reach: float = e["charge_left"]
	var radius := float(e["radius"]) * 0.8
	var steps := maxi(1, ceili(reach / 0.20))
	if steps > 2 and level.sweep_bounds_open(at, at + dir * reach, radius):
		return reach
	for i in range(1, steps + 1):
		var d := reach * i / steps
		if _blocked(at + dir * d, radius):
			return reach * (i - 1) / steps
	return reach


func _charging(e: Dictionary, dt: float) -> void:
	var c: Dictionary = e["charge"]
	var to: Vector2 = pos - e["pos"]
	if e["charge_state"] == "aim":
		e["charge_time"] -= dt
		if e["charge_time"] > float(c.get("lock", 0.4)) and to.length() > 0.01:
			e["charge_dir"] = to.normalized()
		if e["charge_time"] <= 0.0:
			e["charge_state"] = "run"
			events.append({"type": "charge", "id": e["id"]})
		return
	var step := minf(float(c["speed"]) * dt, float(e["charge_left"]))
	var before: Vector2 = e["pos"]
	var next: Vector2 = before + e["charge_dir"] * step
	if not _clear_path(before, next, float(e["radius"]) * 0.8):
		e["stagger"] = float(c["crash_stun"])
		events.append({"type": "crash", "id": e["id"], "at": before})
		_end_charge(e)
		return
	e["pos"] = next
	e["charge_left"] -= step
	var reach := float(e["radius"]) + float(cfg["player"]["radius"])
	# A dash through the lane lets the charge run past.
	if pos.distance_to(Geometry2D.get_closest_point_to_segment(pos, before, next)) <= reach and level.line_of_sight(next, pos) and not dodging():
		_hurt(float(c["damage"]) * damage_mult, next)
		pos = _slide(pos, e["charge_dir"] * float(c["push"]), float(cfg["player"]["radius"]))
		_end_charge(e)
	elif e["charge_left"] <= 0.0:
		_end_charge(e)


func _end_charge(e: Dictionary) -> void:
	e["charge_state"] = ""
	e["charge_ready"] = float(e["charge"]["every"])
	e["cooldown"] = maxf(e["cooldown"], 0.4)
	e["stagger"] = maxf(e["stagger"], 0.65)


func _update_projectiles(dt: float) -> void:
	for p in projectiles.duplicate():
		var previous: Vector2 = p["pos"]
		var delta: Vector2 = p["vel"] * dt
		var next := previous + delta
		if not level.is_open(level.cell_at(next)) or level.lander_blocks(next, 0.02):
			projectiles.erase(p)
			var travel := delta.normalized()
			var wall := level.ray_to_wall(previous, travel, delta.length())
			_splat(p, previous + travel * maxf(0.0, wall - 0.025))
		elif next.distance_to(pos) < float(cfg["player"]["radius"]) + 0.25 and not dodging():
			projectiles.erase(p)
			_splat(p, next)
			_hurt(p["damage"], previous)
		else:
			p["pos"] = next


func _splat(projectile: Dictionary, at: Vector2) -> void:
	projectile["pos"] = at
	events.append({"type": "splat", "at": at, "projectile": projectile})
	if rule_is("corrosive"):
		# Burning puddles pool on the floor, a little short of any wall it struck.
		var spot := at
		if not level.footprint_open(spot, 0.1):
			spot = projectile["launch"].lerp(at, 0.9)
		_next_id += 1
		var puddle := {"id": _next_id, "pos": spot, "life": float(rule["seconds"]), "radius": float(rule["radius"])}
		puddles.append(puddle)
		events.append({"type": "puddle", "puddle": puddle})


## Pursuit and reinforcements use the same distances from the survivor.
func _distances_from(here: Vector2i) -> PackedInt32Array:
	if here != _flow_from:
		_flow = level.distances(here)
		_flow_from = here
	return _flow


## The next cell center toward the survivor along the flow field.
func _downhill(from: Vector2, here: Vector2i) -> Vector2:
	return level.downhill(level.cell_at(from), _distances_from(here))


func _collect() -> void:
	var i := 0
	while i < pickups.size():
		var p: Dictionary = pickups[i]
		if pos.distance_squared_to(p["pos"]) > 0.9 * 0.9 or (p["kind"] == "medkit" and hp >= max_hp):
			i += 1
			continue
		if p["kind"] == "medkit":
			hp = minf(max_hp, hp + p["amount"])
		else:
			cells += int(p["amount"])
		pickups.remove_at(i)
		events.append({"type": "pickup", "id": p["id"], "kind": p["kind"], "amount": p["amount"]})


## The longer a run goes, the more creatures home in on the survivor: out of sight, a short walk
## away, and from behind when they can, so no corridor stays safe for long.
func _reinforce(dt: float) -> void:
	_reinforce_timer += dt
	if _reinforce_timer < float(cfg["reinforce_every"]):
		return
	_reinforce_timer = 0.0
	var at = _reinforce_spot()
	if at == null:
		return
	for kind in cfg["reinforce_pack"]:
		_spawn(String(kind), at + Vector2(rng.randf_range(-0.5, 0.5), rng.randf_range(-0.5, 0.5)), true)
	events.append({"type": "spawn", "at": at})


## Where reinforcements appear: an open cell out of sight and `reinforce_behind` steps away on foot,
## preferring ones behind the survivor; failing that, any far room out of sight.
func _reinforce_spot(walk_band = null):
	var flow := _distances_from(level.cell_at(pos))
	var band: Array = walk_band if walk_band != null else cfg.get("reinforce_behind", [6, 14])
	var behind := []
	var aside := []
	for i in flow.size():
		if flow[i] < int(band[0]) or flow[i] > int(band[1]):
			continue
		var c: Vector2 = level.center_of(Vector2i(i % level.size, i / level.size))
		if level.line_of_sight(c, pos):
			continue
		if forward().dot((c - pos).normalized()) < -0.2:
			behind.append(c)
		else:
			aside.append(c)
	if not behind.is_empty():
		return behind[rng.randi_range(0, behind.size() - 1)]
	if not aside.is_empty():
		return aside[rng.randi_range(0, aside.size() - 1)]
	for r in level.rooms:
		var c: Vector2 = level.center_of(r.get_center())
		if c.distance_to(pos) > float(cfg["sight"]) and not level.line_of_sight(c, pos):
			return c
	return null


## Spotting, calming and then leading the wild creature.
func _update_wild(dt: float) -> void:
	if wild.is_empty():
		return
	var wpos: Vector2 = wild["pos"]
	var d := wpos.distance_to(pos)
	if wild["calmed"]:
		var ahead := forward()
		var side := ahead.orthogonal()
		if side.dot(wpos - pos) < 0.0:
			side = -side
		var goal := pos - ahead * 3.2 + side * 0.85
		# Pass around the shoulder when the player turns to face the companion.
		if ahead.dot(wpos - pos) > 0.0 and absf(side.dot(wpos - pos)) < 1.6:
			goal = pos + side * 2.0
		if not _clear_path(pos, goal, 0.25) or not _clear_path(wpos, goal, 0.25):
			if _clear_path(wpos, pos, 0.25):
				# Hold back in a tight doorway until there's room to follow.
				goal = pos + pos.direction_to(wpos) * minf(d, 3.2)
			else:
				goal = _downhill(wpos, level.cell_at(pos))
				if not _clear_path(wpos, goal, 0.25):
					goal = level.center_of(level.cell_at(wpos))
		var step := wpos.move_toward(goal, float(cfg["player"]["speed"]) * 1.1 * dt)
		wild["pos"] = _slide(wpos, step - wpos, 0.25)
		return
	if not wild["seen"] and d < float(cfg["sight"]) and level.line_of_sight(pos, wpos) and forward().dot((wpos - pos).normalized()) > 0.5:
		wild["seen"] = true
		events.append({"type": "wild_seen"})
	if d <= float(_disc("calm_radius", 2.2)):
		if not wild["ambushed"]:
			# The commotion draws a pack out of the dark beyond the creature.
			wild["ambushed"] = true
			var away := (wpos - pos).normalized() if d > 0.01 else Vector2.RIGHT
			var at := wpos + away * 2.0
			if not level.is_open(level.cell_at(at)):
				at = wpos
			for kind in _disc("ambush_pack", []):
				_spawn(String(kind), at + Vector2(rng.randf_range(-0.6, 0.6), rng.randf_range(-0.6, 0.6)), true)
			events.append({"type": "ambush"})
		wild["calm"] = float(wild["calm"]) + dt
		if float(wild["calm"]) >= float(_disc("calm_seconds", 3.0)):
			wild["calmed"] = true
			events.append({"type": "calmed", "model": wild["model"]})
	else:
		wild["calm"] = maxf(0.0, float(wild["calm"]) - dt * 0.5)


## How far along calming the wild creature is, 0..1 (1 once it follows).
func calm_progress() -> float:
	if wild.is_empty():
		return 0.0
	return 1.0 if wild["calmed"] else clampf(float(wild["calm"]) / float(_disc("calm_seconds", 3.0)), 0.0, 1.0)


func abandon() -> void:
	if state == "playing":
		state = "abandoned"


## How the run ended and what it keeps: everything when extracted, a share otherwise.
func result() -> Dictionary:
	var kept := cells if state == "extracted" else floori(cells * float(cfg["death_keep"]))
	var found := String(wild["model"]) if not wild.is_empty() and wild["calmed"] and state == "extracted" else ""
	return {"state": state, "cells": cells, "kept": kept, "kills": kills, "time": time, "creature": found,
		"wild": String(wild.get("model", "")), "calmed": not wild.is_empty() and bool(wild["calmed"])}
