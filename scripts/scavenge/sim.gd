extends RefCounted
## A single Crossing stage. The course supplies the terrain, packs and gate.
## Movement is in the x/z plane. Heights are relative to the canyon floor.
## Yaw zero faces +x and positive yaw turns toward +z.

const Level = preload("res://scripts/scavenge/level.gd")
const ShardwingFlight = preload("res://scripts/scavenge/shardwing_flight.gd")
const SpitPath = preload("res://scripts/scavenge/spit_path.gd")
const Teamwork = preload("res://scripts/scavenge/teamwork.gd")
const EYE_HEIGHT := 1.15
const FOCUS := 7.0
const SHOULDER_HOME := Vector3(-1.10, 0.62, 2.12)
const LOCAL_AIM := Vector3.FORWARD * FOCUS - SHOULDER_HOME
const MAX_PITCH := PI * 0.29
const SHIELD_BODY_DAMAGE := 0.60

enum Strike { COVER, PISTOL }

var cfg: Dictionary
var level: Level
var etype: String
var rng := RandomNumberGenerator.new()
var static_impact: Callable
var counters := Teamwork.new()
var shoulder_offset := Vector3.ZERO
var weapon_range := Vector2(10, 17) # Full power, then maximum reach in metres.
var state := "playing"
var time := 0.0
var pos := Vector2.ZERO
var velocity := Vector2.ZERO
var walk_delta := Vector2.ZERO
var yaw := 0.0
var pitch := -0.11
var hp: float
var max_hp: float
var cells := 0
var kills := 0
var caches := 0
var firing := false
var last_shot := -10.0
var pistol_heat := 0.0
var overheated := false
var pellet_ends: Array[Vector3] = []
var hurt_time := 0.0
var hurt_from := Vector2.ZERO
var dash_time := 0.0
var dash_ready := 0.0
var dash_dir := Vector2.ZERO
var _untouchable := 0.0

var enemies: Array = []
var pickups: Array = []
var projectiles: Array = []
var detonations: Array[Vector2] = []
var events: Array = []
var _next_id := 0
var _flow: Level.Flow
var _flow_from := Vector2i(-1, -1)


func _init(config: Dictionary, seed_value: int, region_type: String) -> void:
	cfg = config
	rng.seed = seed_value
	etype = region_type
	level = Level.empty(cfg, seed_value, region_type)
	max_hp = float(cfg.player.hp)
	hp = max_hp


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


## Altitude is measured at the center of a flying body. A shot through the
## gap below it must be able to continue to another creature.
static func aim_height(enemy: Dictionary, fraction := 0.5) -> float:
	if enemy.has("altitude"):
		return float(enemy.altitude) + (fraction - 0.5) * hit_height(enemy)
	return hit_height(enemy) * fraction


static func hit_radius(enemy: Dictionary) -> float:
	return float(enemy["radius"]) + 0.15


func exit_pos() -> Vector2:
	return level.center_of(level.exit)


func _spawn(kind: String, at: Vector2, awake: bool) -> Dictionary:
	var k: Dictionary = cfg["kinds"][kind]
	_next_id += 1
	var e := {"id": _next_id, "kind": kind, "pos": at, "hp": float(k["hp"]), "max_hp": float(k["hp"]),
		"awake": awake, "cooldown": rng.randf_range(0.0, 0.6), "windup": 0.0, "stagger": 0.0, "flash": 0.0,
		"stagger_ready": 0.0,
		"speed": float(k["speed"]), "damage": float(k["damage"]), "attack_every": float(k["attack_every"]),
		"strike_delay": float(k.get("windup", cfg["windup"])), "reach": float(k["reach"]), "cells": int(k["cells"]), "height": float(k["height"]), "radius": float(k["radius"]),
		"spit": k.get("spit", {}), "spit_timer": rng.randf_range(0.5, 1.5), "spit_lane": null,
		# Heavy creatures shrug off shots: no stagger, and a hit doesn't spoil their wind-up.
		"poise": bool(k.get("poise", false)), "slam": k.get("slam", {}), "slamming": false,
		"flank": float(k.get("flank", 0.0)) * (1.0 if rng.randf() < 0.5 else -1.0),
		"rush": k.get("rush", {}), "hits": 0, "rush_time": 0.0, "rush_ready": 0.0,
		"charge": k.get("charge", {}), "charge_state": "", "charge_time": 0.0, "charge_ready": rng.randf_range(1.0, 2.5),
		"charge_dir": Vector2.ZERO, "charge_left": 0.0, "shield": 0.0, "max_shield": 0.0}
	if k.has("flight"):
		e["flight"] = ShardwingFlight.new(e, k.flight)
	enemies.append(e)
	return e


func _add_pickup(kind: String, at: Vector2, amount: int) -> Dictionary:
	_next_id += 1
	var pickup := {"id": _next_id, "kind": kind, "pos": at, "amount": amount}
	pickups.append(pickup)
	return pickup


## `move` is (strafe right, forward). Look and movement apply before firing in the same step.
func step(dt: float, move: Vector2, turn := 0.0, lift := 0.0, fire := false, request_dash := false) -> void:
	events.clear()
	firing = fire
	if state != "playing":
		return
	time += dt
	look(turn, lift)
	if request_dash:
		dash(move)
	if overheated:
		pistol_heat = maxf(0.0, pistol_heat - float(cfg.pistol.vent_rate) * dt)
		overheated = pistol_heat > 0.0
	elif pistol_heat > 0.0:
		var cooling := clampf(time - last_shot - float(cfg.pistol.cool_delay), 0.0, dt)
		pistol_heat = maxf(0.0, pistol_heat - float(cfg.pistol.cool_rate) * cooling)
	hurt_time = maxf(0.0, hurt_time - dt)
	dash_ready = maxf(0.0, dash_ready - dt)
	_untouchable = maxf(0.0, _untouchable - dt)
	_walk(dt, move.limit_length())
	if fire and not overheated and time - last_shot >= cfg.pistol.cooldown:
		_fire_pistol(trace_shot())
		_alert_nearby()
	_resolve_detonations()
	_update_enemies(dt)
	_update_projectiles(dt)
	if state == "playing":
		_collect()
		if pos.distance_to(exit_pos()) <= float(cfg.extract_radius):
			state = "extracted"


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
	counters.dodge_paid = false
	events.append({"type": "dash", "dir": dash_dir})
	return true


## Untouchable for the length of a dash (and a beat after).
func dodging() -> bool:
	return _untouchable > 0.0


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
	if dt > 0.0 and not walk_delta.is_equal_approx(attempted):
		velocity = walk_delta / dt


## Moves a circle of `radius` by `delta`, sliding along walls one axis at a time.
func _slide(from: Vector2, delta: Vector2, radius: float) -> Vector2:
	var p := from
	# Over open ground both axes move, and one look at the cells under the step proves it.
	if level.sweep_bounds_open(from, from + delta, radius):
		p.x += delta.x
		p.y += delta.y
		return p
	if not _blocked(p + Vector2(delta.x, 0), radius):
		p.x += delta.x
	if not _blocked(p + Vector2(0, delta.y), radius):
		p.y += delta.y
	# Both world axes can point into a sloped hull even on a glancing approach.
	if p == from and delta != Vector2.ZERO and level.lander_blocks(from + delta, radius):
		var along := from + delta.project(level.hull_tangent(from, radius))
		if not _blocked(along, radius):
			return along
	return p


func _blocked(p: Vector2, radius: float) -> bool:
	return not level.footprint_open(p, radius) or level.lander_blocks(p,radius)


## The shoulder offset is local to the player's look direction. Rebuild the
## sight line after movement and mouse input, before the next camera draw.
func sight_origin() -> Vector3:
	return eye_position() + Basis.looking_at(sight_direction()) * shoulder_offset


func reticle_direction() -> Vector3:
	# Cover only moves the lens. Keep its angle independent of the boom.
	return Basis.looking_at(sight_direction()) * LOCAL_AIM.normalized()


## Small interactive targets use the same range and cover as the gun.
func can_shoot(point: Vector3) -> bool:
	var eye := eye_position()
	var distance := eye.distance_to(point)
	if distance > weapon_range.y or (point - eye).dot(sight_direction()) <= 0.0:
		return false
	return _static_stop(eye, eye.direction_to(point), distance).distance >= distance


func trace_shot() -> Dictionary:
	var eye := eye_position()
	var ray := sight_direction()
	var reach := weapon_range.y
	var lens := sight_origin()
	var view := reticle_direction()
	# Ignore contacts behind the pilot. First pick the visible surface,
	# then check the pilot's line of fire so cover still stops the shot.
	var origin := lens + view * maxf(0.0, shoulder_offset.z / view.dot(ray))
	var depth: float = _static_stop(origin, view).distance
	var visible := _enemy_trace(origin, view, depth)
	var point: Vector3 = visible.at
	if (point - eye).dot(ray) > 0.01:
		ray = eye.direction_to(point)
	var stop := _static_stop(eye, ray, reach)
	var trace := _enemy_trace(eye, ray, stop["distance"])
	if trace["target"].is_empty():
		trace["surface"] = stop["surface"]
		if stop.distance >= reach and not visible.target.is_empty():
			trace.surface = "range"
	return trace


func _static_stop(eye: Vector3, ray: Vector3, limit := 40.0) -> Dictionary:
	var flat := Vector2(ray.x, ray.z)
	var planar_scale := flat.length()
	var distance := limit
	var surface := ""
	if static_impact.is_valid():
		# At runtime trace the displayed bank and plateau meshes.
		distance = static_impact.call(eye, ray, limit)
		if distance < limit:
			var at := eye + ray*distance
			surface = "floor" if absf(level.floor_height(Vector2(at.x,at.z))-at.y) < 0.035 else "wall"
	else:
		if planar_scale > 0.00001:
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
	var from := Vector2(origin.x, origin.z)
	for enemy: Dictionary in enemies:
		# Most creatures stand well off the line of fire. This is _body_entry's own first test,
		# made here to save the call for each of them.
		var delta: Vector2 = enemy["pos"] - from
		var side := delta.cross(forward_dir)
		var radius := hit_radius(enemy)
		if radius * radius - side * side < 0.0:
			continue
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
	var relative_eye := origin.y - level.floor_height(enemy["pos"]) - aim_height(enemy, 0.0)
	if is_zero_approx(rise):
		if relative_eye > height or relative_eye < 0.0:
			return INF
	else:
		var floor_hit := -relative_eye / rise
		var crest_hit := (height - relative_eye) / rise
		entry = maxf(entry, minf(floor_hit, crest_hit))
		exit = minf(exit, maxf(floor_hit, crest_hit))
	return entry if entry <= exit else INF


func _fire_pistol(mark: Dictionary) -> void:
	var pistol: Dictionary = cfg.pistol
	var shot_ray: Vector3 = mark.ray
	last_shot = time
	pistol_heat = minf(1.0, pistol_heat + float(pistol.heat_per_shot))
	events.append({"type": "pistol_shot", "at": mark.at, "short": mark.get("surface") == "range"})
	SpitPath.intercept(self, mark.at)
	if is_equal_approx(pistol_heat, 1.0):
		overheated = true
		events.append({"type": "overheat"})
	if not mark.target.is_empty():
		var origin := eye_position()
		var ray := shot_ray
		var shot := {"at": mark.at, "ray": ray, "target": mark.target, "crit": _weak_spot(mark.target, origin, ray, pistol)}
		if counters.charged_until > time:
			var power := maxf(42.0, pistol.damage * 1.5)
			pistol = pistol.merged({"damage":power, "arc_range":6.0, "arc_share":0.65}, true)
			counters.charged_until = 0.0
			events.append({"type":"counter_hit", "at":mark.at})
		_hit(shot, origin, pistol, Strike.PISTOL)
	elif mark.surface in ["wall", "floor"]:
		events.append({"type": "miss", "surface": mark.surface, "at": mark.at - shot_ray * 0.035, "pistol": true})
	pellet_ends.clear()
	if pistol.has("spread"):
		# The center pellet uses the standard sight trace above. The outer six
		# stop at terrain independently and never consume or repeat a countershot.
		var eye := eye_position()
		var forward_ray := shot_ray
		var right := forward_ray.cross(Vector3.UP).normalized()
		var up := right.cross(forward_ray)
		var pellet := (cfg.pistol as Dictionary).merged({"damage": 10.0, "knockback": 0.08}, true)
		for i in 6:
			var radial := Vector2.from_angle(i * TAU / 6)
			var dir := (forward_ray + (right * radial.x + up * radial.y) * float(pistol.spread)).normalized()
			var extra := _enemy_trace(eye, dir, _static_stop(eye, dir, minf(14.0, weapon_range.y)).distance)
			pellet_ends.append(extra.at)
			if not extra.target.is_empty():
				_hit(extra, eye, pellet, Strike.PISTOL)


func _alert_nearby() -> void:
	for e in enemies:
		if not e["awake"] and pos.distance_to(e["pos"]) < float(cfg["sight"]) * 0.6 and level.line_of_sight(pos, e["pos"]):
			e["awake"] = true


func _weak_spot(target: Dictionary, origin: Vector3, ray: Vector3, profile: Dictionary) -> bool:
	var vital_height := aim_height(target, 0.7)
	if target.has("flight"):
		vital_height = float(target.altitude) + 0.023 - float(target.dive) * 0.09
	var vital := level.on_floor(target.pos, vital_height) - origin
	var radius := minf(hit_radius(target), hit_height(target) * 0.65) * float(profile.weak_spot)
	return (vital - ray * maxf(0.0, vital.dot(ray))).length() <= radius


func _hit(trace: Dictionary, origin: Vector3, profile: Dictionary, source := Strike.PISTOL) -> void:
	var target: Dictionary = trace.target
	var crit := bool(trace.get("crit", false))
	var base_damage := float(profile.damage)
	if weapon_range.x < weapon_range.y:
		var falloff := smoothstep(weapon_range.x, weapon_range.y, origin.distance_to(trace.at))
		base_damage *= lerpf(1.0, 0.32, falloff)
	var dealt := base_damage * (float(profile.weak_mult) if crit else 1.0)
	var shielded := _damage(target, dealt, crit, source)
	target["flash"] = 0.1
	target["awake"] = true
	target["hits"] += 1
	# A hit staggers light creatures: knocked back, their wind-up spoiled. Heavy ones barely flinch.
	if not target["poise"] and (crit or time >= float(target["stagger_ready"])):
		target["stagger"] = float(profile.get("stagger", 0.15))
		target["stagger_ready"] = time + 0.65
		target["windup"] = 0.0
		if target.has("flight"):
			target.flight.interrupt(target)
		var ray: Vector3 = trace["ray"]
		var push := Vector2(ray.x, ray.z).normalized()
		var bump: float = float(profile.get("knockback", 0.3)) / (target.radius / 0.35)
		var before: Vector2 = target.pos
		target.pos = _slide(before, push * bump, target.radius * 0.8)
	var rush: Dictionary = target["rush"]
	if not rush.is_empty() and target["hits"] >= int(rush["after_hits"]) and target["rush_ready"] <= 0.0 and target["windup"] <= 0.0:
		target["rush_time"] = float(rush["seconds"])
		target["rush_ready"] = float(rush["every"])
		target["hits"] = 0
		events.append({"type": "rush", "id": target["id"]})
	events.append({"type": "hit", "id": target["id"], "at": trace["at"], "crit": crit, "shielded": shielded,
		"pistol": true})
	if profile.has("arc_share"):
		_chain(trace, profile, dealt)
	if target["hp"] <= 0.0:
		_kill(target, source)


## A charged shot or coil hit arcs once, to the closest visible neighbor.
func _chain(trace: Dictionary, profile: Dictionary, damage: float) -> void:
	var current: Dictionary = trace.target
	var closest := float(profile.arc_range)
	var next := {}
	for other: Dictionary in enemies:
		if other.id == current.id:
			continue
		var distance: float = current.pos.distance_to(other.pos)
		if distance < closest and level.line_of_sight(current.pos, other.pos):
			next = other
			closest = distance
	if not next.is_empty():
		_extra_hit(next, damage * float(profile.arc_share), trace.at)


## A shot can intercept spit and still hit a creature. Resolve the blast
## after all pellets so we don't remove a target under a pending shot.
func _resolve_detonations() -> void:
	for at in detonations:
		var center := level.on_floor(at, 0.45)
		events.append({"type": "bloom", "at": center, "radius": 3.35, "ray": Vector3.DOWN, "surface": "floor"})
		for other in enemies.duplicate():
			if other.pos.distance_to(at) < 3.35 and level.line_of_sight(other.pos, at):
				if not other.poise:
					other.stagger = 0.5
				_extra_hit(other, 32.0, center)
	detonations.clear()


func _extra_hit(enemy: Dictionary, amount: float, origin: Vector3) -> void:
	_damage(enemy, amount, false, Strike.PISTOL)
	enemy.flash = 0.1
	enemy.awake = true
	events.append({"type": "arc", "from": origin, "to": level.on_floor(enemy.pos, aim_height(enemy)), "id": enemy.id})
	if enemy.hp <= 0:
		_kill(enemy, Strike.PISTOL)


## Takes `amount` off a creature, through its shield first if it has one: a shield shrugs off most of
## an ordinary hit, but a weak-spot hit lands in full. Returns whether a shield took the hit.
func _damage(target: Dictionary, amount: float, crit: bool, _source := Strike.PISTOL) -> bool:
	var shielded: bool = target.shield > 0.0
	var absorbed := 0.0
	if shielded:
		var efficiency := 1.0 if crit else SHIELD_BODY_DAMAGE
		absorbed = minf(target.shield, amount * efficiency)
		target.shield -= absorbed
		# Whatever the shield couldn't hold passes through at full strength.
		amount = (amount * efficiency - absorbed) / efficiency
		if target.shield <= 0.0:
			events.append({"type": "shield_break", "id": target.id, "at": target.pos, "height": target.get("altitude", 0.7)})
	target.hp -= amount
	return shielded


func _kill(e: Dictionary, source := Strike.PISTOL) -> void:
	enemies.erase(e)
	kills += 1
	var cell := _add_pickup("cell", _cell_landing(e), int(e.cells))
	events.append({"type": "kill", "companion": source == Strike.COVER, "automatic": source == Strike.COVER,
		"id": e.id, "pos": e.pos, "kind": e.kind, "altitude": aim_height(e), "drop": cell})


## Eject the cell clear of the chassis along an open path. Collection uses the
## same landing point the pilot sees, including on ramps and beside walls.
func _cell_landing(e: Dictionary) -> Vector2:
	var at: Vector2 = e["pos"]
	var travel := (pos - at).limit_length(hit_radius(e) + 0.4 * hit_height(e) + 0.2)
	for angle: float in [0.0, PI * 0.5, -PI * 0.5, PI]:
		var landing := at + travel.rotated(angle)
		if _clear_path(at, landing, 0.28):
			return landing
	return at


func _hurt(amount: float, from: Vector2) -> void:
	if dodging():
		counters.evade(self)
		events.append({"type": "dodged", "from": from})
		return
	hp = maxf(0.0, hp - amount)
	hurt_time = 0.35
	hurt_from = from
	events.append({"type": "hurt", "from": from, "damage": amount})
	if hp <= 0.0:
		state = "dead"


func _update_enemies(dt: float) -> void:
	var here := level.cell_at(pos)
	var player_radius := float(cfg["player"]["radius"])
	# Most of the map sleeps through most steps, so a sleeping creature's turn is kept short:
	# the pack's settings are read once, and a timer already at zero is not written back.
	var sight := float(cfg["sight"])
	for e in enemies:
		if state != "playing":
			return
		if e["flash"] != 0.0:
			e["flash"] = maxf(0.0, e["flash"] - dt)
		e["spit_windup"] = false
		if e["cooldown"] != 0.0:
			e["cooldown"] = maxf(0.0, e["cooldown"] - dt)
		if e["rush_time"] != 0.0:
			e["rush_time"] = maxf(0.0, e["rush_time"] - dt)
		if e["rush_ready"] != 0.0:
			e["rush_ready"] = maxf(0.0, e["rush_ready"] - dt)
		if e["charge_ready"] != 0.0:
			e["charge_ready"] = maxf(0.0, e["charge_ready"] - dt)
		var at: Vector2 = e["pos"]
		var to := pos - at
		var dist := to.length()
		if not e["awake"]:
			if dist < sight and level.line_of_sight(at, pos):
				e["awake"] = true
			continue
		if e["stagger"] > 0.0:
			e["stagger"] = maxf(0.0, e["stagger"] - dt)
			continue
		if e.has("flight") and e.flight.advance(self, e, dt):
			continue
		if e["charge_state"] != "":
			_charging(e, dt)
			continue
		var reach: float = e["reach"] + player_radius
		var slam: Dictionary = e["slam"]
		# A blow lands after its wind-up only if the pilot is still in reach.
		if e["windup"] > 0.0:
			if e.has("swing_dir"):
				_advance_swing(e, to, player_radius, dt)
				at = e.pos
				dist = at.distance_to(pos)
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
						_hurt(float(slam["damage"]), e["pos"])
				elif dist <= reach + 0.25 and level.line_of_sight(e["pos"], pos):
					_hurt(e["damage"], e["pos"])
				else:
					if e["kind"] == "skitter":
						e["flank"] = -float(e["flank"])
					events.append({"type": "whiff", "id": e["id"]})
			continue
		var sees := level.line_of_sight(at, pos)
		if not slam.is_empty() and dist <= float(slam["radius"]) * 0.8 and sees:
			if e["cooldown"] <= 0.0:
				e["windup"] = float(slam["windup"])
				e["slamming"] = true
				events.append({"type": "slam_windup", "id": e["id"]})
				continue
		elif dist <= reach and sees and not e.has("flight"):
			if e["cooldown"] <= 0.0:
				e["windup"] = e["strike_delay"]
				if not e.rush.is_empty():
					e["swing_dir"] = to.normalized()
				events.append({"type": "windup", "id": e["id"], "kind": e["kind"]})
			continue
		var enemy_radius: float = e["radius"]
		var radius := enemy_radius * 0.8
		var charge: Dictionary = e["charge"]
		# The pilot fits closer to a wall than a heavy creature's center.
		# It only needs an open lane up to contact with the pilot.
		var approach := pos.move_toward(at, enemy_radius + player_radius) if e.poise else pos
		var can_charge: bool = sees and not charge.is_empty() and e["charge_ready"] <= 0.0 \
			and dist >= float(charge["range"][0]) and dist <= float(charge["range"][1])
		if can_charge and _clear_path(at, approach, radius):
			e["charge_state"] = "aim"
			e["charge_time"] = float(charge["windup"])
			_aim_charge(e, to)
			events.append({"type": "charge_windup", "id": e["id"]})
			continue
		var spit: Dictionary = e["spit"]
		if not spit.is_empty():
			if sees:
				e["spit_timer"] -= dt
			if sees and dist >= float(spit["range"][0]) and dist <= float(spit["range"][1]):
				e["spit_windup"] = e["spit_timer"] <= 0.38
				if e["spit_lane"] == null or e["spit_timer"] <= 0.0:
					e["spit_lane"] = _crossfire_spot(e, at)
				if e["spit_timer"] <= 0.0:
					e["spit_windup"] = false
					if spit.get("burst", false) and not e.get("followup", false):
						e.followup = true
						e.spit_timer = .58
					else:
						e.followup = false
						e["spit_timer"] = float(spit["every"]) * rng.randf_range(0.85, 1.2)
					_next_id += 1
					var launch: Vector2 = e["pos"] + to / dist * (e["radius"] + 0.1)
					var lead := velocity.limit_length(float(cfg["player"]["speed"])) * minf(float(spit.get("lead", 0.42)), dist / float(spit["speed"]))
					var aim := pos + lead if level.line_of_sight(at, pos + lead) else pos
					var projectile := {"id": _next_id, "kind": e["kind"], "pos": launch, "launch": launch,
						"launch_height": hit_height(e) * 0.49,
						"vel": launch.direction_to(aim) * float(spit["speed"]), "damage": float(spit["damage"])}
					projectiles.append(projectile)
					events.append({"type": "spit", "id": e["id"], "projectile": projectile.duplicate()})
				# Move between shots and plant again for the visible wind-up.
				var lane: Vector2 = e["spit_lane"]
				if lane.is_finite() and not e["spit_windup"] and lane.distance_to(at) > 0.12:
					var step_to := at.move_toward(lane, float(e["speed"]) * dt)
					e["pos"] = _slide(at, step_to - at, radius)
					continue
				# Spitters keep their distance instead of closing in.
				if dist < float(spit["range"][1]) * 0.75:
					continue
			else:
				e["spit_lane"] = null
		# Straight at the pilot only when the whole body fits along the way; otherwise round the
		# corners along the flow field, so wide creatures don't wedge themselves in a doorway.
		# A ranged enemy holding position above does not need a movement sweep.
		var clear: bool = sees and not can_charge and _clear_path(at, approach, radius)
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
		elif clear and e["kind"] == "skitter":
			# A short pounce as the skitter straightens out of its flanking arc.
			speed *= 1.0 + 0.18 * (1.0 - smoothstep(1.6, 3.6, dist))
		var next := _slide(at, advance * speed * dt, radius)
		if next.distance_to(at) < speed * dt * 0.32:
			next = _slide(at, at.direction_to(goal) * speed * dt, radius)
		e["pos"] = next


## When two crawlers fire from much the same angle, one holds the lane and the
## other looks for a clear lateral move. In a narrow passage both can stay put.
func _crossfire_spot(e: Dictionary, at: Vector2) -> Vector2:
	var offset := at - pos
	for partner: Dictionary in enemies:
		if partner["id"] >= e["id"] or not partner["awake"] or partner["spit"].is_empty():
			continue
		var other: Vector2 = partner["pos"] - pos
		if other.length() > float(partner["spit"]["range"][1]) or not level.line_of_sight(partner["pos"], pos):
			continue
		var gap := other.angle_to(offset)
		if absf(gap) >= 0.5:
			continue
		var turn := 0.58 if gap >= 0.0 else -0.58
		for angle: float in [turn, -turn]:
			var side := offset.rotated(angle)
			var candidate := pos + side
			if absf(other.angle_to(side)) > absf(gap) and level.line_of_sight(candidate, pos) \
					and _clear_path(at, candidate, float(e["radius"]) * 0.8):
				return candidate
	return Vector2.INF


## Sample the footprint used by movement along a straight segment.
func _clear_path(a: Vector2, b: Vector2, radius: float) -> bool:
	var steps := maxi(1, ceili(a.distance_to(b) / 0.20))
	if level.sweep_bounds_open(a, b, radius):
		return true
	# Both enemies and companions sweep paths each step. The far end is the
	# likeliest footprint to be blocked (a flank inside a wall, a pilot against one), so it
	# goes first. The rest are taken a stretch at a time: one over open ground passes whole, and
	# only a short stretch that touches a wall or the hull has each footprint checked.
	if _blocked(a.lerp(b, 1.0), radius):
		return false
	var i := 1
	while i < steps:
		var far := mini(steps - 1, i + 23)
		if far - i < 6 or not level.sweep_bounds_open(a.lerp(b, float(i) / steps), a.lerp(b, float(far) / steps), radius):
			while i <= far:
				var last := mini(far, i + 5)
				if not level.sweep_bounds_open(a.lerp(b, float(i) / steps), a.lerp(b, float(last) / steps), radius):
					for j in range(i, last + 1):
						if _blocked(a.lerp(b, float(j) / steps), radius):
							return false
				i = last + 1
		i = far + 1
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


## The Brute rolls into a swipe along the line it committed to. Stop at
## contact with the pilot or solid cover, even on a long frame.
func _advance_swing(e: Dictionary, to: Vector2, player_radius: float, dt: float) -> void:
	var heading: Vector2 = e.swing_dir
	var gap := to.dot(heading) - float(e.radius) - player_radius
	var speed := float(e.speed) * (float(e.rush.swing_mult) if e.rush_time > 0.0 else 1.0)
	var step := minf(gap, speed * minf(dt, e.windup))
	if step > 0.0 and _clear_path(e.pos, e.pos + heading * step, float(e.radius) * 0.8):
		e.pos += heading * step
	if dt >= e.windup:
		e.erase("swing_dir")


## Show the interception line during the wind-up. A steady strafe is predictable,
## but changing direction or dashing after the lane locks still beats the charge.
func _aim_charge(e: Dictionary, to: Vector2) -> void:
	var charge: Dictionary = e.charge
	var distance := to.length()
	var lead_time := minf(0.9, float(charge.lock) + distance / float(charge.speed))
	var lead := velocity.limit_length(float(cfg.player.speed)) * lead_time
	var aim := to + lead.limit_length(distance * 0.65)
	if not level.line_of_sight(e.pos, e.pos + aim):
		aim = to
	e.charge_dir = aim.normalized()
	e.charge_left = minf(maxf(distance, aim.length()), float(charge.range[1])) + 2.5


func _charging(e: Dictionary, dt: float) -> void:
	var c: Dictionary = e["charge"]
	var to: Vector2 = pos - e["pos"]
	if e["charge_state"] == "aim":
		e["charge_time"] -= dt
		if e["charge_time"] > float(c.lock) and to.length_squared() > 0.0001:
			_aim_charge(e, to)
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
	if pos.distance_to(Geometry2D.get_closest_point_to_segment(pos, before, next)) <= reach and level.line_of_sight(next, pos):
		if not dodging():
			_hurt(float(c["damage"]), next)
			pos = _slide(pos, e["charge_dir"] * float(c["push"]), float(cfg["player"]["radius"]))
			_end_charge(e)
			return
		counters.evade(self)
	if e["charge_left"] <= 0.0:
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
			continue
		# Sweep relative motion. On slow frames a dash can pass all the
		# way through a projectile between the two sampled positions.
		var gap := Geometry2D.get_closest_point_to_segment(Vector2.ZERO, previous - pos + walk_delta, next - pos)
		p["pos"] = next
		if gap.length() >= float(cfg["player"]["radius"]) + 0.25:
			continue
		if dodging():
			counters.evade(self)
		else:
			projectiles.erase(p)
			_splat(p, next)
			_hurt(p["damage"], previous)


func _splat(projectile: Dictionary, at: Vector2) -> void:
	projectile["pos"] = at
	events.append({"type": "splat", "at": at, "projectile": projectile})


func _distances_from(here: Vector2i, target := -1) -> PackedInt32Array:
	if _flow == null or here != _flow_from:
		_flow = level.start_flow(here)
		_flow_from = here
	if _flow.head < _flow.tail and (target < 0 or _flow.dist[target] < 0):
		level.expand_flow(_flow, target)
	return _flow.dist


## The next cell center toward the pilot along the flow field.
func _downhill(from: Vector2, here: Vector2i) -> Vector2:
	var cell := level.cell_at(from)
	var target := cell.y * level.size + cell.x if level.is_open(cell) else -1
	return level.downhill(cell, _distances_from(here, target))


func _in_reach(p: Dictionary) -> bool:
	var gap := pos.distance_squared_to(p.pos)
	return gap <= 0.81 or (gap < 16.0 and p.kind == "cell" and level.line_of_sight(pos, p.pos))


func _collect() -> void:
	# Most steps nothing is in reach, and one quick pass over the field shows it.
	var near := false
	for p in pickups:
		if not _in_reach(p):
			continue
		near = true
		break
	if not near:
		return
	var i := 0
	while i < pickups.size():
		var p: Dictionary = pickups[i]
		if not _in_reach(p) or (p["kind"] == "medkit" and hp >= max_hp):
			i += 1
			continue
		if p["kind"] == "medkit":
			hp = minf(max_hp, hp + p["amount"])
		else:
			cells += int(p["amount"])
			if p["kind"] == "cache":
				caches += 1
		pickups.remove_at(i)
		events.append({"type": "pickup", "id": p["id"], "kind": p["kind"], "amount": p["amount"]})


## A companion caught behind cover uses the same flow field as pursuing enemies.
func _follow(wpos: Vector2, dt: float, offset: float) -> Vector2:
	var d := wpos.distance_to(pos)
	var ahead := forward()
	var side := ahead.orthogonal()
	if side.dot(wpos - pos) < 0.0:
		side = -side
	var goal := pos - ahead * 3.2 + side * offset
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
	return _slide(wpos, step - wpos, 0.25)


func _move_partner(at: Vector2, flank: Vector2, dt: float, offset: float) -> Vector2:
	if not flank.is_finite() or not _clear_path(at, flank, 0.25):
		return _follow(at, dt, offset)
	var step := at.move_toward(flank, float(cfg.player.speed) * 1.35 * dt)
	return _slide(at, step - at, 0.25)


func abandon() -> void:
	if state == "playing":
		state = "abandoned"
