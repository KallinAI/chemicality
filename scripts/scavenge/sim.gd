extends RefCounted
## A scavenge run's rules, separate from how it's drawn (scripts/screens/scavenge.gd), so tests can
## play it headlessly. The survivor walks a generated map (level.gd), shoots the region's creatures
## with a hitscan weapon, collects reactor cells, and keeps them by reaching the extraction beacon,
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
var level: Level
var rng := RandomNumberGenerator.new()
var etype := ""
var hp_mult := 1.0
var damage_mult := 1.0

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
var shot_cooldown := 0.0
var hurt_time := 0.0
## Where the last hit came from, for the HUD's damage direction.
var hurt_from := Vector2.ZERO

## {"id", "kind", "pos", "hp", "max_hp", "awake", "cooldown", "windup", "stagger", "flash", plus the kind's stats}
var enemies: Array = []
## {"id", "kind" ("cache", "medkit" or "cell"), "pos", "amount"}
var pickups: Array = []
## Spit globs in flight: {"id", "pos", "vel", "damage"}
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
	etype = enemy_type
	hp_mult = 1.0 + float(cfg.get("tier_hp_step", 0.0)) * tier
	damage_mult = 1.0 + float(cfg.get("tier_damage_step", 0.0)) * tier
	level = Level.generate(cfg, seed_value)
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
	for pack in level.packs:
		for i in pack["kinds"].size():
			_spawn(String(pack["kinds"][i]), level.center_of(pack["cells"][i]) + Vector2(rng.randf_range(-0.4, 0.4), rng.randf_range(-0.4, 0.4)), false)
	var guard := String(cfg.get("guardian", ""))
	if guard != "":
		var g := _spawn(guard, exit_pos() + Vector2(0.5, 0.5), false)
		g["guardian"] = true
	for p in level.pickups:
		var amount := 0
		if p["kind"] == "cache":
			amount = rng.randi_range(int(cfg["cache_cells"][0]), int(cfg["cache_cells"][1]))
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


## The wild creature's discovery settings (data/scavenge.json "discovery").
func _disc(key: String, fallback: Variant) -> Variant:
	return (cfg.get("discovery", {}) as Dictionary).get(key, fallback)


func forward() -> Vector2:
	return Vector2.from_angle(yaw)


func look(turn: float, lift: float) -> void:
	yaw = wrapf(yaw + turn, -PI, PI)
	pitch = clampf(pitch + lift, -MAX_PITCH, MAX_PITCH)


func eye_position() -> Vector3:
	return Vector3(pos.x, EYE_HEIGHT, pos.y)


func sight_direction() -> Vector3:
	var f := forward() * cos(pitch)
	return Vector3(f.x, sin(pitch), f.y)


static func hit_height(enemy: Dictionary) -> float:
	return float(enemy["height"]) * 1.35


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
		"reach": float(k["reach"]), "cells": int(k["cells"]), "height": float(k["height"]), "radius": float(k["radius"]),
		"spit": k.get("spit", {}), "spit_timer": rng.randf_range(0.5, 1.5), "guardian": false}
	enemies.append(e)
	return e


func _add_pickup(kind: String, at: Vector2, amount: int) -> void:
	_next_id += 1
	pickups.append({"id": _next_id, "kind": kind, "pos": at, "amount": amount})


## `move` is (strafe right, forward). Look and movement apply before a shot in the same step.
func step(dt: float, move: Vector2, turn := 0.0, lift := 0.0, fire := false) -> void:
	events.clear()
	if state != "playing":
		return
	time += dt
	look(turn, lift)
	shot_cooldown = maxf(0.0, shot_cooldown - dt)
	hurt_time = maxf(0.0, hurt_time - dt)
	if move.length() > 1.0:
		move = move.normalized()
	var f := forward()
	var right := Vector2(-f.y, f.x)
	pos = _slide(pos, (f * move.y + right * move.x) * float(cfg["player"]["speed"]) * dt, float(cfg["player"]["radius"]))
	# The beacon is solid: the survivor stands beside it, not inside it.
	var off := pos - exit_pos()
	var clear := BEACON_RADIUS + float(cfg["player"]["radius"])
	if off.length() < clear:
		pos = exit_pos() + (off.normalized() if off.length() > 0.001 else Vector2.RIGHT) * clear
	if fire:
		shoot()
	_update_enemies(dt)
	_update_projectiles(dt)
	_collect()
	_reinforce(dt)
	_update_wild(dt)
	if pos.distance_to(exit_pos()) <= float(cfg["extract_radius"]):
		extract_progress += dt
		if extract_progress >= float(cfg["extract_seconds"]):
			state = "extracted"
	else:
		extract_progress = 0.0


## Moves a circle of `radius` by `delta`, sliding along walls one axis at a time.
func _slide(from: Vector2, delta: Vector2, radius: float) -> Vector2:
	var p := from
	if not _blocked(p + Vector2(delta.x, 0), radius):
		p.x += delta.x
	if not _blocked(p + Vector2(0, delta.y), radius):
		p.y += delta.y
	return p


func _blocked(p: Vector2, radius: float) -> bool:
	for corner in [Vector2(-radius, -radius), Vector2(radius, -radius), Vector2(-radius, radius), Vector2(radius, radius)]:
		if not level.is_open(level.cell_at(p + corner)):
			return true
	return false


## The first visible surface or hostile along the same ray the camera uses.
func trace_shot() -> Dictionary:
	var f := forward()
	var eye := eye_position()
	var ray := sight_direction()
	var planar_scale := cos(pitch)
	var limit := float(cfg["weapon"]["range"])
	var distance := limit
	var surface := ""
	var wall := level.ray_to_wall(pos, f, limit * planar_scale, EYE_HEIGHT, ray.y / planar_scale)
	if wall < limit * planar_scale:
		distance = wall / planar_scale
		surface = "wall"
	if ray.y < 0.0:
		var floor_distance := -EYE_HEIGHT / ray.y
		if floor_distance < distance:
			distance = floor_distance
			surface = "floor"
	var target := {}
	for enemy in enemies:
		var hit := _body_entry(enemy, f, planar_scale, ray.y)
		if hit < distance:
			distance = hit
			target = enemy
	if not target.is_empty():
		surface = "creature"
	return {"at": eye + ray * distance, "surface": surface, "target": target}


## Intersect the enemy's upright body cylinder. Choose the first surface, including when
## a wide creature is in front of the center of a narrower one.
func _body_entry(enemy: Dictionary, forward_dir: Vector2, planar_scale: float, rise: float) -> float:
	var delta: Vector2 = enemy["pos"] - pos
	var side := delta.cross(forward_dir)
	var radius := hit_radius(enemy)
	var disc := radius * radius - side * side
	if disc < 0.0:
		return INF
	var along := delta.dot(forward_dir)
	var reach := sqrt(disc)
	var entry := maxf(0.0, (along - reach) / planar_scale)
	var exit := (along + reach) / planar_scale
	var height := hit_height(enemy)
	if is_zero_approx(rise):
		if EYE_HEIGHT > height:
			return INF
	else:
		var floor_hit := -EYE_HEIGHT / rise
		var crest_hit := (height - EYE_HEIGHT) / rise
		entry = maxf(entry, minf(floor_hit, crest_hit))
		exit = minf(exit, maxf(floor_hit, crest_hit))
	return entry if entry <= exit else INF


func shoot() -> bool:
	if state != "playing" or shot_cooldown > 0.0:
		return false
	var w: Dictionary = cfg["weapon"]
	shot_cooldown = float(w["cooldown"])
	var trace := trace_shot()
	var target: Dictionary = trace["target"]
	events.append({"type": "shot", "at": trace["at"]})
	# Gunfire wakes creatures that can see the survivor.
	for e in enemies:
		if not e["awake"] and pos.distance_to(e["pos"]) < float(cfg["sight"]) * 0.6 and level.line_of_sight(pos, e["pos"]):
			e["awake"] = true
	if target.is_empty():
		if trace["surface"] != "":
			events.append({"type": "miss", "at": trace["at"] - sight_direction() * 0.035})
		return true
	target["hp"] -= float(w["damage"])
	target["flash"] = 0.1
	target["awake"] = true
	# A hit staggers the creature and spoils its wind-up.
	target["stagger"] = float(w.get("stagger", 0.15)) / (2.0 if target["guardian"] else 1.0)
	target["windup"] = 0.0
	target["pos"] = _slide(target["pos"], forward() * float(w.get("knockback", 0.3)) / (target["radius"] / 0.35), target["radius"] * 0.8)
	events.append({"type": "hit", "id": target["id"], "at": trace["at"]})
	if target["hp"] <= 0.0:
		_kill(target)
	return true


func _kill(e: Dictionary) -> void:
	enemies.erase(e)
	kills += 1
	events.append({"type": "kill", "id": e["id"], "pos": e["pos"], "kind": e["kind"]})
	_add_pickup("cell", e["pos"], int(e["cells"]))


func _hurt(amount: float, from: Vector2) -> void:
	hp -= amount
	# A hit startles a creature that isn't calm yet.
	if not wild.is_empty() and not wild["calmed"]:
		wild["calm"] = float(wild["calm"]) * 0.75
	hurt_time = 0.35
	hurt_from = from
	events.append({"type": "hurt", "from": from})
	if hp <= 0.0:
		hp = 0.0
		state = "dead"


func _update_enemies(dt: float) -> void:
	var here: Vector2i = level.cell_at(pos)
	if here != _flow_from:
		_flow = level.distances(here)
		_flow_from = here
	for e in enemies.duplicate():
		if state != "playing":
			return
		e["flash"] = maxf(0.0, e["flash"] - dt)
		e["spit_windup"] = false
		e["cooldown"] = maxf(0.0, e["cooldown"] - dt)
		var to: Vector2 = pos - e["pos"]
		var dist := to.length()
		if not e["awake"]:
			var wake := float(cfg.get("guardian_wake", 8.0)) if e["guardian"] else float(cfg["sight"])
			if dist < wake and level.line_of_sight(e["pos"], pos):
				e["awake"] = true
			continue
		if e["stagger"] > 0.0:
			e["stagger"] = maxf(0.0, e["stagger"] - dt)
			continue
		var reach: float = e["reach"] + float(cfg["player"]["radius"])
		# A blow lands after its wind-up only if the survivor is still in reach.
		if e["windup"] > 0.0:
			e["windup"] -= dt
			if e["windup"] <= 0.0:
				e["windup"] = 0.0
				e["cooldown"] = e["attack_every"]
				events.append({"type": "strike", "id": e["id"]})
				if dist <= reach + 0.25:
					_hurt(e["damage"], e["pos"])
				else:
					events.append({"type": "whiff", "id": e["id"]})
			continue
		if dist <= reach:
			if e["cooldown"] <= 0.0:
				e["windup"] = float(cfg.get("windup", 0.3))
				events.append({"type": "windup", "id": e["id"], "kind": e["kind"]})
			continue
		var sees: bool = level.line_of_sight(e["pos"], pos)
		var spit: Dictionary = e["spit"]
		if not spit.is_empty() and sees:
			e["spit_timer"] -= dt
			if dist >= float(spit["range"][0]) and dist <= float(spit["range"][1]):
				e["spit_windup"] = e["spit_timer"] <= 0.38
				if e["spit_timer"] <= 0.0:
					e["spit_windup"] = false
					e["spit_timer"] = float(spit["every"]) * rng.randf_range(0.85, 1.2)
					_next_id += 1
					projectiles.append({"id": _next_id, "pos": e["pos"] + to / dist * (e["radius"] + 0.1),
						"vel": to / dist * float(spit["speed"]), "damage": float(spit["damage"]) * damage_mult})
					events.append({"type": "spit", "id": e["id"]})
				# Spitters keep their distance instead of closing in.
				if dist < float(spit["range"][1]) * 0.75:
					continue
		var goal: Vector2 = pos if sees else _downhill(e["pos"])
		var dir: Vector2 = (goal - e["pos"]).normalized()
		# Keep a little space from other creatures so packs spread out.
		for o in enemies:
			if o != e:
				var away: Vector2 = e["pos"] - o["pos"]
				var gap := away.length()
				if gap > 0.001 and gap < e["radius"] + o["radius"]:
					dir += away / gap * 0.6
		e["pos"] = _slide(e["pos"], dir.normalized() * e["speed"] * dt, e["radius"] * 0.8)


func _update_projectiles(dt: float) -> void:
	for p in projectiles.duplicate():
		var next: Vector2 = p["pos"] + p["vel"] * dt
		if not level.is_open(level.cell_at(next)):
			projectiles.erase(p)
			events.append({"type": "splat", "at": p["pos"]})
		elif next.distance_to(pos) < float(cfg["player"]["radius"]) + 0.25:
			projectiles.erase(p)
			_hurt(p["damage"], p["pos"])
		else:
			p["pos"] = next


## The next cell center toward the survivor along the flow field.
func _downhill(from: Vector2) -> Vector2:
	var c: Vector2i = level.cell_at(from)
	var best := c
	var best_d: int = _flow[c.y * level.size + c.x] if level.is_open(c) else 1 << 30
	for d in [Vector2i.LEFT, Vector2i.RIGHT, Vector2i.UP, Vector2i.DOWN]:
		var n: Vector2i = c + d
		if level.is_open(n):
			var nd: int = _flow[n.y * level.size + n.x]
			if nd >= 0 and (best_d < 0 or nd < best_d):
				best = n
				best_d = nd
	return level.center_of(best)


func _collect() -> void:
	for p in pickups.duplicate():
		if pos.distance_to(p["pos"]) > 0.9:
			continue
		if p["kind"] == "medkit":
			if hp >= max_hp:
				continue
			hp = minf(max_hp, hp + p["amount"])
		else:
			cells += int(p["amount"])
		pickups.erase(p)
		events.append({"type": "pickup", "kind": p["kind"], "amount": p["amount"]})


## The longer a run goes, the more creatures home in on the survivor, from somewhere out of sight.
func _reinforce(dt: float) -> void:
	_reinforce_timer += dt
	if _reinforce_timer < float(cfg["reinforce_every"]):
		return
	_reinforce_timer = 0.0
	var far := []
	for r in level.rooms:
		var c: Vector2 = level.center_of(r.get_center())
		if c.distance_to(pos) > float(cfg["sight"]) and not level.line_of_sight(c, pos):
			far.append(c)
	if far.is_empty():
		return
	var at: Vector2 = far[rng.randi_range(0, far.size() - 1)]
	for kind in cfg["reinforce_pack"]:
		_spawn(String(kind), at + Vector2(rng.randf_range(-0.5, 0.5), rng.randf_range(-0.5, 0.5)), true)
	events.append({"type": "spawn"})


## Spotting, calming and then leading the wild creature.
func _update_wild(dt: float) -> void:
	if wild.is_empty():
		return
	var wpos: Vector2 = wild["pos"]
	var d := wpos.distance_to(pos)
	if wild["calmed"]:
		# Follows a step behind.
		if d > 1.4:
			wild["pos"] = _slide(wpos, (pos - wpos).normalized() * minf(d - 1.2, float(cfg["player"]["speed"]) * 1.1 * dt), 0.25)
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
