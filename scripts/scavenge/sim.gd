extends RefCounted
## A scavenge run's rules, separate from how it's drawn (scripts/screens/scavenge.gd), so tests can
## play it headlessly. The survivor directs the lead while optional support covers nearby threats.
## Reach the guarded extraction beacon to keep all cells. Dying or turning back keeps a share.
##
## Some runs hold a wild creature (`wild`). Standing beside it for a moment calms it, though the
## noise draws a pack; a calmed creature follows the survivor and comes home only if the run is
## extracted.
##
## Creatures wind up before a melee blow, so stepping back in time dodges it, and some spit slow
## globs that can be sidestepped. Companion strikes knock creatures back a little.
##
## Movement follows the canyon floor. Flight and aim heights are measured above the local grade.
## Yaw 0 looks along +x and positive yaw turns toward +z.

const Evolution = preload("res://scripts/evolution.gd")
const Level = preload("res://scripts/scavenge/level.gd")
const ShardwingFlight = preload("res://scripts/scavenge/shardwing_flight.gd")
## The beacon's footprint, which nothing walks through (well inside extract_radius).
const BEACON_RADIUS := 0.75
const EYE_HEIGHT := 1.15
const MAX_PITCH := PI * 0.29

const Dynamics = preload("res://scripts/scavenge/field_dynamics.gd")
var dynamics: Dynamics
const CoreRun = preload("res://scripts/scavenge/core_run.gd")
var returning: CoreRun
const Bonds = preload("res://scripts/scavenge/bonds.gd")
var bond := Bonds.new()
var cfg: Dictionary
var attack: Dictionary = {}
var attack_rank := 0
## The first companion upgrade lasts for the outing even if the timed leg expires.
var relays: Array[Vector2] = []
var relay_seconds := 0.0
var relay_left := 0.0
var _on_first_relay := false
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
var caches := 0
const Fieldwork = preload("res://scripts/scavenge/fieldwork.gd")
var fieldwork: Fieldwork
var firing := false
var mission_id := ""
var mission: Dictionary = {}
var companion_xp := 0
var starting_level := 1
var companion_power := 1.0
var companion: Dictionary = {}:
	set(partner):
		# Field progress stays local until the outing is banked.
		companion = partner.duplicate()
		companion_xp = 0
		starting_level = int(partner.get("level", 1))
		attack_rank = 0
		if not companion.is_empty():
			companion.merge({"level": 1, "xp": 0.0})
		_refresh_attack()
		attack_cooldown = 0.0
		regroup_until = -1.0
		pending_cast = {}
		companion_target = Vector2.INF
		companion_cooldown = 0.0
		companion_at = pos

enum Strike { DIRECTED, COVER, SUPPORT, PISTOL }
const SUPPORT_INTERVAL := 0.64
const SUPPORT_DAMAGE := 7.0
var support: Dictionary = {}:
	set(member):
		support = member.duplicate()
		if not support.is_empty():
			support.merge({"level": 1, "xp": 0.0})
		support_xp = 0
		support_starting_level = int(member.get("level", 1))
		support_power = _power(support)
		support_at = pos
		support_ready = time + SUPPORT_INTERVAL
		pending_support = {}

var support_at := Vector2.ZERO
var support_ready := 0.0
var support_xp := 0
var support_starting_level := 1
var support_power := 1.0
var pending_support: Dictionary = {}
var companion_at := Vector2.ZERO
var companion_target := Vector2.INF
var companion_cooldown := 0.0
const CALL_DURATION := 6.0
const CALL_COOLDOWN := 18.0
const BONDED_COOLDOWN := 12.0
const FIELD_SKILLS := {
	"Rush": "Run to gain speed and refresh your dash",
	"Guard": "Blocks 60% of damage when you’re hit",
	"Mend": "Heals up to 24 HP when you’re hurt",
	"Stillness": "Slows nearby threats as they approach",
}
var call_left := 0.0
var call_cooldown := 0.0
var calls_used := 0
var active_skill := ""
var running_time := 0.0
var time := 0.0
## "playing", then "extracted", "dead" or "abandoned".
var state := "playing"
var extract_progress := 0.0
var velocity := Vector2.ZERO
## Intentional movement after collision, excluding knockback and beacon correction.
var walk_delta := Vector2.ZERO
var attack_cooldown := 0.0
var last_shot := -10.0
var pistol_heat := 0.0
var pellet_ends: Array[Vector3] = []
var overheated := false
var pending_cast: Dictionary = {}
var regroup_until := -1.0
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
## What happened this step, for sounds and effects: {"type": "companion_attack"|"hit"|"kill"|"hurt"|"pickup"|
## "spawn"|"windup"|"strike"|"spit"|"splat"|"miss", ...}
var events: Array = []

## The run's wild creature, or empty: {"model", "pos", "calm" (seconds so far), "calmed", "seen",
## "ambushed"}.
var wild: Dictionary = {}

## The stranded surveyor starts on the pod roof and joins a run on foot.
enum Rescue {ABSENT, SIGNAL, WAVE, DESCEND, FOLLOW, TRANSMIT, EVACUATE}
enum Boarding {CLEAR, GUARDIAN, PERIMETER}
const POD_ROOF := 1.30
var rescue := Rescue.ABSENT
var rescue_mission := false
var optional_rescue: Dictionary = {}
var radio_at := Vector2.INF
var radio_progress := 0.0
var radio_contested := false
var boarding := Boarding.CLEAR
var _station_approach := PackedInt32Array()
var _last_wave_bearing := Vector2.ZERO
var surveyor_at := Vector2.ZERO
var surveyor_facing := Vector2.RIGHT
var surveyor_lift := 0.0
var surveyor_stride := 0.0
var surveyor_walking := false
var _escort_side := 1.0
var greeting_time := 0.0
var _step_off := Vector2.ZERO

var _next_id := 0
var _reinforce_timer := 0.0
var _flow := PackedInt32Array()
var _flow_from := Vector2i(-1, -1)


func _init(config: Dictionary, seed_value: int, enemy_type := "", tier := 0, wild_model := "", ridge_waiting := false, story: Dictionary = {}, discover_rescue := false) -> void:
	cfg = config
	mission = story
	if story.has("fieldwork"):
		cfg = config.duplicate()
		cfg.merge(config["campaign_field"], true)
		cfg["mission_layout"] = story.get("mission_layout", "")
	if story.has("expedition"):
		dynamics = Dynamics.new(story.expedition, cfg)
	rng.seed = seed_value
	etype = enemy_type
	hp_mult = 1.0 + float(cfg.get("tier_hp_step", 0.0)) * tier
	damage_mult = 1.0 + float(cfg.get("tier_damage_step", 0.0)) * tier
	cell_mult = 1.0 + float(cfg.get("tier_cell_step", 0.0)) * tier
	rule = (cfg.get("region_rules", {}) as Dictionary).get(enemy_type, {})
	if rule_is("swarm"):
		hp_mult *= float(rule.get("hp_mult", 1.0))
	if dynamics != null:
		if dynamics.tier >= 5:
			damage_mult *= 0.88
		hp_mult *= (1.6 if dynamics.danger else 1.3) + tier * 0.055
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
	if ridge_waiting:
		level.place_ridge(forward())
		if level.ridge_pod.is_finite():
			rescue = Rescue.SIGNAL
			surveyor_facing = level.ridge_pod.direction_to(level.lander_at)
			surveyor_at = level.ridge_pod + surveyor_facing * 0.27
			surveyor_lift = POD_ROOF
			var bearing := angle_difference(yaw, pos.angle_to_point(level.ridge_pod))
			yaw += bearing - clampf(bearing, -0.63, 0.63)
	if not ridge_waiting and (story.is_empty() or int(story.get("chapter", 0)) >= 3):
		level.place_shardwings(int(cfg["shardwing_roosts"]))
	for pack in level.packs:
		for i in pack["kinds"].size():
			_spawn(String(pack["kinds"][i]), level.center_of(pack["cells"][i]) + Vector2(rng.randf_range(-0.4, 0.4), rng.randf_range(-0.4, 0.4)), false)
		if rule_is("swarm") and not pack["cells"].is_empty():
			_spawn(String(rule["extra"]), level.center_of(pack["cells"][0]) + Vector2(rng.randf_range(-0.5, 0.5), rng.randf_range(-0.5, 0.5)), false)
	var guard := String(cfg.get("guardian", ""))
	if guard != "" and (not story.get("pickup_exit", false) or story.goal == "guardian" or ridge_waiting):
		var g := _spawn(guard, exit_pos() + Vector2(1.28, 1.28), false)
		g["guardian"] = true
		# The guardian is a fight of its own already; region shields stay on the smaller creatures.
		g["shield"] = 0.0
		g["max_shield"] = 0.0
		if dynamics != null:
			dynamics.crown(g)
	for p in level.pickups:
		var amount := 0
		if p["kind"] == "cache":
			amount = roundi(rng.randi_range(int(cfg["cache_cells"][0]), int(cfg["cache_cells"][1])) * cell_mult)
		else:
			amount = int(cfg["medkit_hp"])
		_add_pickup(String(p["kind"]), level.center_of(p["cell"]), amount)
	if wild_model != "":
		_place_wild(wild_model)
	if dynamics == null:
		_place_relays()
	if rescue == Rescue.SIGNAL:
		_place_field_radio()
		_post_pod_guards()

	if discover_rescue:
		optional_rescue = story
		mission = {}
	elif story.has("fieldwork"):
		_begin_fieldwork(story)


func _begin_fieldwork(story: Dictionary) -> void:
	mission = story
	var occupied := PackedVector2Array()
	for enemy in enemies:
		occupied.append(enemy.pos)
	for pickup in pickups:
		occupied.append(pickup.pos)
	if not wild.is_empty():
		occupied.append(wild.pos)
	fieldwork = Fieldwork.new(level, story["fieldwork"], PackedVector2Array(relays), occupied)
	if fieldwork.active() and fieldwork.steps[0].get("choice", false):
		fieldwork.echo = Fieldwork.EchoChoice.new(self, fieldwork)
	if fieldwork.authored_operation() != null:
		fieldwork.authored_operation().populate(self)
	rescue_mission = story["goal"] == "surveyor"


## The crawler covers the approach, the skitter starts on the other flank, and the brute holds the pod.
func _post_pod_guards() -> void:
	var pod := level.ridge_pod
	var start := start_pos()
	var forward_lane := pod.direction_to(start)
	var across := forward_lane.orthogonal()
	var walk := level.distances(level.start)
	var sites: Array[Vector2] = []
	var center := level.cell_at(pod)
	for y in range(-4, 5):
		for x in range(-4, 5):
			var cell := center + Vector2i(x, y)
			if not level.is_open(cell) or walk[level._index(cell)] < 0:
				continue
			var at := level.center_of(cell)
			if at.distance_squared_to(pod) <= 64.0 and at.distance_squared_to(start) >= 49.0 and level.line_of_sight(at, pod):
				sites.append(at)
	var posts := {"crawler": Vector2(5, -3), "skitter": Vector2(4, 3), "brute": Vector2(1.8, 0)}
	for kind: String in posts:
		var offset: Vector2 = posts[kind]
		var post := pod + forward_lane * offset.x + across * offset.y
		var best := INF
		var spot := Vector2.INF
		for at in sites:
			var score := at.distance_squared_to(post)
			if score < best and not _blocked(at, float(cfg["kinds"][kind]["radius"])):
				spot = at
				best = score
		if spot.is_finite():
			_spawn(kind, spot, false)["pod_guard"] = true
			sites.erase(spot)


func pod_guards_left() -> int:
	var remaining := 0
	for e: Dictionary in enemies:
		if e.get("pod_guard", false):
			remaining += 1
	return remaining


## Put the radio in open fighting space between the capsule and the exit, away from upgrade pads.
func _place_field_radio() -> void:
	var approach := level.ridge_pod + surveyor_facing * 2.3
	var outbound := level.distances(level.cell_at(approach))
	if outbound[level._index(level.exit)] < 0:
		outbound = level.distances(level.start)
	var inward := level.distances(level.exit)
	var shortest := outbound[level._index(level.exit)]
	var best := INF
	for i in outbound.size():
		if outbound[i] < 3 or inward[i] < 3:
			continue
		var cell := Vector2i(i % level.size, i / level.size)
		var at := level.center_of(cell)
		if _blocked(at, 0.5):
			continue
		var score := absf(outbound[i] - inward[i]) + absf(outbound[i] + inward[i] - shortest - 4) * 1.5
		for side: Vector2i in [Vector2i.RIGHT, Vector2i.DOWN, Vector2i.LEFT, Vector2i.UP]:
			if not level.is_open(cell + side):
				score += 6.0
		for relay in relays:
			score += maxf(0.0, 5.0 - at.distance_to(relay)) * 4.0
		if score < best:
			best = score
			radio_at = at


## Put optional pads earlier on the longer chapter routes, before timed objectives.
func _place_relays() -> void:
	var from := level.distances(level.start)
	var to_exit := level.distances(level.exit)
	var remaining := from[level.exit.y * level.size + level.exit.x]
	var parts := 5.0 if mission.has("fieldwork") and not mission.fieldwork.is_empty() and level.mission_layout != "listening_yard" else 3.0
	for leg in 2:
		var best := INF
		var chosen := Vector2i(-1, -1)
		for room in level.rooms:
			var cell := room.get_center()
			var index := cell.y * level.size + cell.x
			if cell == level.start or cell == level.exit or from[index] <= 0 or to_exit[index] < 0:
				continue
			var detour := from[index] + to_exit[index] - remaining
			var cost := absf(from[index] - remaining / (parts - leg)) + detour
			if cost < best:
				best = cost
				chosen = cell
		if chosen.x < 0:
			relays.clear()
			return
		# Between cell centers so a crate or wild creature can occupy the same room.
		relays.append(level.center_of(chosen) - Vector2.ONE * level.cell_size * 0.42)
		var index := chosen.y * level.size + chosen.x
		if leg == 0:
			from = level.distances(chosen)
			remaining = to_exit[index]
		else:
			var walk_seconds := from[index] * level.cell_size / float(cfg["player"]["speed"])
			relay_seconds = walk_seconds * float(cfg["relays"]["travel_allowance"]) + float(cfg["relays"]["combat_seconds"])


## Puts the wild creature in a room away from the crash site and the beacon (a random one, so finding
## it takes some exploring).
func _place_wild(model_id: String) -> void:
	if level.mission_layout == "listening_yard":
		_wild_at(model_id, Fieldwork.ListeningOperation.CALLER)
		return
	var options: Array[Rect2i] = []
	var reachable := level.distances(level.start)
	for r in level.rooms:
		var cell: Vector2i = r.get_center()
		var at := level.center_of(cell) + Vector2(0.3, -0.2)
		# Discovery should not place a creature behind a mission's locked doors.
		if not r.has_point(level.start) and not r.has_point(level.exit) \
				and reachable[level._index(cell)] >= 0 and not _blocked(at, 0.4):
			options.append(r)
	if options.is_empty():
		return
	var room: Rect2i = options[rng.randi_range(0, options.size() - 1)]
	_wild_at(model_id, level.center_of(room.get_center()) + Vector2(0.3, -0.2))


func _wild_at(model_id: String, at: Vector2) -> void:
	wild = {"model": model_id, "pos": at, "calm": 0.0,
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


func start_pos() -> Vector2:
	return level.center_of(level.start)


func _spawn(kind: String, at: Vector2, awake: bool) -> Dictionary:
	var k: Dictionary = cfg["kinds"][kind]
	_next_id += 1
	var e := {"id": _next_id, "kind": kind, "pos": at, "hp": float(k["hp"]) * hp_mult, "max_hp": float(k["hp"]) * hp_mult,
		"awake": awake, "cooldown": rng.randf_range(0.0, 0.6), "windup": 0.0, "stagger": 0.0, "flash": 0.0,
		"stagger_ready": 0.0,
		"speed": float(k["speed"]), "damage": float(k["damage"]) * damage_mult, "attack_every": float(k["attack_every"]),
		"strike_delay": float(k.get("windup", cfg["windup"])), "reach": float(k["reach"]), "cells": roundi(int(k["cells"]) * cell_mult), "height": float(k["height"]), "radius": float(k["radius"]),
		"spit": k.get("spit", {}), "spit_timer": rng.randf_range(0.5, 1.5), "spit_lane": null, "guardian": false,
		# Heavy creatures shrug off shots: no stagger, and a hit doesn't spoil their wind-up.
		"poise": bool(k.get("poise", false)), "slam": k.get("slam", {}), "slamming": false,
		"flank": float(k.get("flank", 0.0)) * (1.0 if rng.randf() < 0.5 else -1.0),
		"rush": k.get("rush", {}), "hits": 0, "rush_time": 0.0, "rush_ready": 0.0,
		"charge": k.get("charge", {}), "charge_state": "", "charge_time": 0.0, "charge_ready": rng.randf_range(1.0, 2.5),
		"charge_dir": Vector2.ZERO, "charge_left": 0.0, "shield": 0.0, "max_shield": 0.0}
	if k.has("flight"):
		e["flight"] = ShardwingFlight.new(e, k.flight)
	if rule_is("shielded"):
		e["max_shield"] = e["max_hp"] * float(rule["shield"])
		e["shield"] = e["max_shield"]
	if dynamics != null:
		dynamics.configure(e)
	enemies.append(e)
	return e


func _add_pickup(kind: String, at: Vector2, amount: int) -> Dictionary:
	_next_id += 1
	var pickup := {"id": _next_id, "kind": kind, "pos": at, "amount": amount}
	pickups.append(pickup)
	return pickup


## `move` is (strafe right, forward). Look and movement apply before a command in the same step.
func step(dt: float, move: Vector2, turn := 0.0, lift := 0.0, fire := false, request_dash := false) -> void:
	events.clear()
	firing = fire
	if state != "playing":
		return
	time += dt
	look(turn, lift)
	_update_call(dt, move)
	if request_dash:
		dash(move)
	attack_cooldown = maxf(0.0, attack_cooldown - dt)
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
	if not pending_cast.is_empty() and time >= pending_cast.lands:
		_land_cast()
	if not pending_support.is_empty() and time >= pending_support.lands:
		_land_cast(true)
	if fire:
		var directed := command_attack()
		var pistol_ready: bool = not overheated and time - last_shot >= cfg.pistol.cooldown
		if directed or pistol_ready:
			# Resolve one contact even when the pistol and lead fire together.
			var mark: Dictionary = pending_cast.trace if directed else trace_shot()
			if mark.has("contact"):
				encounter().fire(self,mark.contact)
			if pistol_ready:
				_fire_pistol(mark)
				if not directed:
					_alert_nearby()
	if dynamics != null:
		dynamics.teamwork.tick(self)
	bond.resolve(self)
	var hostile_dt := dt * 0.5 if active_skill == "Stillness" else dt
	_update_enemies(hostile_dt)
	if dynamics != null and not dynamics.knocked_out.is_empty():
		dynamics.clear_trampled(self)
	_update_projectiles(hostile_dt)
	_update_hazards(dt)
	_collect()
	if not extracting:
		_reinforce(dt)
	_update_companion(dt)
	if not support.is_empty() and state == "playing":
		_update_support(dt)
	_update_wild(dt)
	_update_survivor(dt)
	if working_route() and state == "playing":
		fieldwork.advance(self, dt)
	if dynamics != null and state == "playing":
		dynamics.advance(self, dt)
	_update_extraction(dt)
	_update_relays(dt)


func active_relay() -> int:
	if attack.is_empty() or relays.is_empty() or attack_rank >= 2 or extracting:
		return -1
	return 1 if relay_left > 0.0 else 0


func _update_relays(dt: float) -> void:
	if attack.is_empty() or relays.is_empty() or attack_rank == 2 or state != "playing" or extracting:
		return
	var settings: Dictionary = cfg["relays"]
	var radius := float(settings["radius"])
	var on_first := pos.distance_to(relays[0]) <= radius
	if relay_left > 0.0:
		if relay_left >= dt and pos.distance_to(relays[1]) <= radius:
			relay_left = 0.0
			_upgrade_attack()
		else:
			relay_left = maxf(0.0, relay_left - dt)
			if relay_left == 0.0:
				events.append({"type": "relay_expired"})
	elif on_first and not _on_first_relay:
		relay_left = relay_seconds
		if attack_rank == 0:
			_upgrade_attack()
		else:
			events.append({"type": "relay_restart"})
		# The transmitter carries around corners. Only the local pack hears it.
		var field := _distances_from(level.cell_at(pos))
		for e: Dictionary in enemies:
			var cell := level.cell_at(e["pos"])
			if e["guardian"] or not level.is_open(cell):
				continue
			var steps := field[cell.y * level.size + cell.x]
			if steps >= 0 and steps <= int(settings["alert_steps"]):
				e["awake"] = true
	_on_first_relay = on_first


func _power(member: Dictionary) -> float:
	if member.is_empty():
		return 1.0
	return Evolution.damage_multiplier(cfg.economy, int(member.level)) * (1.0 + float(cfg.training.power) * int(member.get("power", 0)))


func _refresh_attack() -> void:
	if companion.is_empty():
		attack = {}
		companion_power = 1.0
		return
	# Build a fresh profile so an in-flight cast keeps its original stats.
	companion_power = _power(companion)
	attack = field_attack(cfg, companion.type).duplicate()
	for rank in attack_rank:
		attack.merge(attack.upgrades[rank].stats, true)
	if not attack.is_empty():
		attack.damage = float(attack.damage) * companion_power
		attack.cooldown = float(attack.cooldown) * (1.0 - float(cfg.training.haste) * int(companion.get("haste", 0)))


func _upgrade_attack() -> void:
	attack_rank += 1
	_refresh_attack()
	events.append({"type": "attack_upgrade", "rank": attack_rank})


## Reaching the beacon starts the uplink; from then on it charges while the survivor holds the
## area around it, and the waves arrive as the charge passes their times.
func _update_extraction(dt: float) -> void:
	if state != "playing":
		return
	if returning != null:
		returning.carry(self,dt)
		return
	var d := pos.distance_to(exit_pos())
	var x: Dictionary = cfg.get("extraction", {})
	if not extracting:
		if d > float(cfg["extract_radius"]) or not mission_ready():
			return
		if (rescue_mission or rescue >= Rescue.FOLLOW) and (rescue != Rescue.EVACUATE or waiting_for_escort()):
			return
		if dynamics != null and dynamics.sector == 4:
			returning = CoreRun.new("return",dynamics.tier)
			returning.depart(self)
			return
		if mission.get("pickup_exit", false) and rescue < Rescue.FOLLOW:
			state = "extracted"
			return
		extracting = true
		if rescue == Rescue.EVACUATE:
			_station_approach = level.distances(level.exit)
			for e: Dictionary in enemies:
				if e["guardian"]:
					e["awake"] = true
		relay_left = 0.0
		events.append({"type": "extract_start"})
	var waves: Array = x.get("waves", [])
	while waves_sent < waves.size() and extract_progress >= float(waves[waves_sent]["at"]):
		_send_wave(waves[waves_sent]["pack"], waves_sent)
		waves_sent += 1
	if d <= float(x.get("hold_radius", cfg["extract_radius"])) and not waiting_for_escort():
		_outside_zone = false
		var next := extract_progress + dt
		if rescue == Rescue.EVACUATE:
			var landing := float(cfg["extract_seconds"]) - float(cfg["rescue"]["boarding_seconds"])
			if next >= landing:
				boarding = Boarding.CLEAR
				if enemies.any(func(e): return e["guardian"]):
					boarding = Boarding.GUARDIAN
				elif _hostiles_at(exit_pos()):
					boarding = Boarding.PERIMETER
				if boarding != Boarding.CLEAR:
					extract_progress = maxf(extract_progress, landing)
					return
		extract_progress = next
		if extract_progress >= float(cfg["extract_seconds"]):
			state = "extracted"
	elif not _outside_zone:
		_outside_zone = true
		events.append({"type": "extract_paused"})


func _send_wave(pack: Array, index: int, at_station := false) -> void:
	var at
	if rescue == Rescue.EVACUATE and not at_station:
		var entry := _intercept_site(exit_pos(), _last_wave_bearing)
		if entry.is_finite():
			at = entry
			_last_wave_bearing = exit_pos().direction_to(entry)
	if at == null:
		at = _reinforce_spot(cfg.get("extraction", {}).get("spawn_band", [5, 11]))
	if at == null:
		at = level.center_of(level.exit + Vector2i.RIGHT) if level.is_open(level.exit + Vector2i.RIGHT) else exit_pos()
	var runner := false
	for kind in pack:
		var spot: Vector2 = at + Vector2(rng.randf_range(-0.6, 0.6), rng.randf_range(-0.6, 0.6))
		var hostile := _spawn(String(kind), at if _blocked(spot, float(cfg["kinds"][kind]["radius"])) else spot, true)
		if not at_station and rescue == Rescue.EVACUATE and kind == "skitter" and not runner:
			hostile["station"] = Rescue.EVACUATE
			runner = true
	if at_station:
		return
	events.append({"type": "wave", "index": index, "at": at, "count": (cfg.get("extraction", {}).get("waves", []) as Array).size()})


## Whether the extraction zone holds the survivor (where the uplink charges).
func in_extraction_zone() -> bool:
	return pos.distance_to(exit_pos()) <= float(cfg.get("extraction", {}).get("hold_radius", cfg["extract_radius"]))


func waiting_for_escort() -> bool:
	return rescue == Rescue.EVACUATE and surveyor_at.distance_to(exit_pos()) > float(cfg["extraction"]["hold_radius"])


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
	if dynamics != null:
		dynamics.teamwork.dodge_paid = false
	bond.dashed(self)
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
		if velocity.length() < float(rule["speed"]) and not under_field_shield():
			still_time += dt
			if still_time > float(rule["grace"]):
				_hurt(float(rule["dps"]) * damage_mult * dt, pos, true)
		else:
			still_time = 0.0


## Active mission instruments shelter their immediate work area from radiation.
func under_field_shield() -> bool:
	if returning != null:
		return pos.distance_to(returning.goal)<4.0
	if not working_route():
		return false
	if fieldwork.in_passage():
		return pos.distance_squared_to(fieldwork.station()) < 16.0
	if fieldwork.searching():
		for site: Vector2 in fieldwork.readers[fieldwork.index]:
			if pos.distance_squared_to(site) <= 9.0:
				return true
		return false
	return pos.distance_squared_to(fieldwork.sites[fieldwork.index]) <= 9.0


func radiation() -> float:
	if not rule_is("irradiated"):
		return 0.0
	return clampf(still_time / float(rule["grace"]), 0.0, 1.0)


func _walk(dt: float, move: Vector2) -> void:
	var player: Dictionary = cfg["player"]
	var f := forward()
	var right := Vector2(-f.y, f.x)
	var desired := (f * move.y + right * move.x) * float(player["speed"])
	if active_skill == "Rush":
		desired *= 1.35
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


static func field_attack(config: Dictionary, element_class: String) -> Dictionary:
	for profile: Dictionary in config.companion_attacks:
		if element_class in profile.classes:
			return profile
	return {}


func attack_interval() -> float:
	return float(attack.cooldown) * bond.interval(self) * float(rule.get("cooldown_mult", 1.0))


## The first visible surface or hostile along the same ray the camera uses.
func encounter():
	if returning != null:
		return returning
	if dynamics != null and dynamics.counter != null:
		return dynamics.counter
	if working_route() and fieldwork.in_passage():
		return fieldwork.passage
	return null


func trace_shot() -> Dictionary:
	var eye := eye_position()
	var ray := sight_direction()
	var stop := _static_stop(eye, ray)
	var trace := _enemy_trace(eye, ray, stop["distance"])
	if trace["target"].is_empty():
		trace["surface"] = stop["surface"]
	var active = encounter()
	if active != null:
		return active.trace(level, eye, ray, trace)
	return trace


func _static_stop(eye: Vector3, ray: Vector3, limit := 40.0) -> Dictionary:
	var flat := Vector2(ray.x, ray.z)
	var planar_scale := flat.length()
	var distance := limit
	var surface := ""
	if static_impact.is_valid():
		# At runtime trace the displayed bank, plateau, and instrument meshes.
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
	var machinery := level.mission_ray(eye, ray, distance)
	if machinery < distance:
		distance = machinery
		surface = "wall"
	return {"distance": distance, "surface": surface}


func _enemy_trace(origin: Vector3, ray: Vector3, distance: float) -> Dictionary:
	var flat := Vector2(ray.x, ray.z)
	var planar_scale := flat.length()
	var forward_dir := flat / planar_scale
	var target := {}
	var from := Vector2(origin.x, origin.z)
	for enemy: Dictionary in enemies:
		if enemy.get("dormant", false) or enemy.get("wait_for_echo", false):
			continue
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


func cast_origin() -> Vector3:
	return level.on_floor(companion_at, 0.75)


func can_reach(point: Vector3, tolerance := 0.05) -> bool:
	var origin := cast_origin()
	var distance := origin.distance_to(point)
	return distance <= tolerance or _static_stop(origin, origin.direction_to(point), distance).distance + tolerance >= distance


func _mark_target() -> Dictionary:
	if working_route():
		var contact := fieldwork.strike_equipment(self, eye_position(), sight_direction())
		if contact.is_finite():
			return {"target": {}, "surface": "equipment", "at": contact}
		# A marked switch takes priority over anything behind it, even if
		# only the survivor can see it from the current angle.
		if fieldwork.strike_blocked:
			return {}
	var trace := trace_shot()
	return trace if can_reach(trace.at) else {}


## The survivor marks a point with the reticle. The companion must have its own
## clear path, even when the survivor can see around a corner.
func command_attack() -> bool:
	if state != "playing" or attack.is_empty() or attack_cooldown > 0.0 or not pending_cast.is_empty():
		return false
	var trace := _mark_target()
	if trace.is_empty():
		regroup_until = time + 0.8
		attack_cooldown = 0.1
		events.append({"type": "command_blocked"})
		return false
	var origin := cast_origin()
	var at: Vector3 = trace.at
	var target: Dictionary = trace.target
	var delay := clampf(0.10 + origin.distance_to(at) * 0.007, 0.12, 0.20)
	var event := {"type": "companion_attack", "from": origin, "to": at, "contact": delay,
		"id": target.get("id", -1), "kind": target.get("kind", ""), "rank": attack_rank}
	if not target.is_empty():
		trace.crit = _weak_spot(target, eye_position(), sight_direction(), attack)
		trace.offset = at - level.on_floor(target.pos, aim_height(target))
	trace.ray = origin.direction_to(at)
	pending_cast = {"trace": trace, "event": event, "profile": attack, "lands": time + delay}
	events.append(event)
	companion_target = Vector2(at.x, at.z)
	attack_cooldown = attack_interval()
	companion_cooldown = attack_cooldown + 0.35
	_alert_nearby()
	return true


func _fire_pistol(mark: Dictionary) -> void:
	var pistol: Dictionary = cfg.pistol
	last_shot = time
	if dynamics != null:
		preload("res://scripts/scavenge/spit_path.gd").intercept(self, mark.at)
	pistol_heat = minf(1.0, pistol_heat + bond.heat(self, mark))
	events.append({"type": "pistol_shot", "at": mark.at})
	if is_equal_approx(pistol_heat, 1.0):
		overheated = true
		events.append({"type": "overheat"})
	if not mark.target.is_empty():
		var origin := eye_position()
		var ray := sight_direction()
		var shot := {"at": mark.at, "ray": ray, "target": mark.target, "crit": _weak_spot(mark.target, origin, ray, pistol)}
		var vulnerable: bool = not mark.target.get("channeling", false) and not mark.target.get("dormant", false) and not mark.target.get("wait_for_echo", false)
		if dynamics != null and vulnerable and dynamics.teamwork.charged_until > time:
			pistol = pistol.merged({"damage":42.0, "arc_range":6.0, "arc_share":0.65}, true)
			dynamics.teamwork.charged_until = 0.0
			dynamics._count("counters")
			events.append({"type":"counter_hit", "at":mark.at})
		_hit(shot, origin, pistol, Strike.PISTOL)
		if dynamics != null and vulnerable:
			dynamics.teamwork.follow_up(self, mark.target, mark.at)
	elif mark.surface in ["wall", "floor"]:
		events.append({"type": "miss", "surface": mark.surface, "at": mark.at - sight_direction() * 0.035, "pistol": true})
	pellet_ends.clear()
	if pistol.has("spread"):
		# The center pellet uses the standard sight trace above. The outer six
		# stop at terrain independently and never retrigger a companion attack.
		var eye := eye_position()
		var forward_ray := sight_direction()
		var right := forward_ray.cross(Vector3.UP).normalized()
		var up := right.cross(forward_ray)
		var pellet := pistol.merged({"damage": 10.0, "knockback": 0.08}, true)
		for i in 6:
			var radial := Vector2.from_angle(i * TAU / 6)
			var dir := (forward_ray + (right * radial.x + up * radial.y) * float(pistol.spread)).normalized()
			var extra := _enemy_trace(eye, dir, _static_stop(eye, dir, 14.0).distance)
			pellet_ends.append(extra.at)
			if not extra.target.is_empty():
				_hit(extra, eye, pellet, Strike.PISTOL)
	bond.after_shot(self, not mark.target.is_empty())


func _alert_nearby() -> void:
	for e in enemies:
		if not e["awake"] and not e.get("mission_reserve", false) and pos.distance_to(e["pos"]) < float(cfg["sight"]) * 0.6 and level.line_of_sight(pos, e["pos"]):
			e["awake"] = true


func _land_cast(from_support := false) -> void:
	var cast := pending_support if from_support else pending_cast
	if from_support:
		pending_support = {}
	else:
		pending_cast = {}
	var trace: Dictionary = cast.trace
	var target: Dictionary = trace.target
	var origin: Vector3 = cast.event.from
	if not target.is_empty():
		if target not in enemies:
			# A pistol finisher still leaves a point for the incoming bloom to burst.
			if from_support or not cast.profile.has("bloom_radius"):
				return
			trace.target = {}
		else:
			# Track a moving body, including a diving Shardwing, but stop at new cover.
			trace.at = level.on_floor(target.pos, aim_height(target)) + trace.offset
		trace.ray = origin.direction_to(trace.at)
		var distance := origin.distance_to(trace.at)
		var stop := _static_stop(origin, trace.ray, distance)
		if stop.distance + 0.05 < distance:
			trace = {"at": origin + trace.ray * stop.distance, "surface": stop.surface, "target": {}, "ray": trace.ray}
		cast.event.to = trace.at
	if from_support:
		if not trace.target.is_empty():
			var shielded := _damage(target, _ranged_damage(origin, target, cast.damage), false, Strike.SUPPORT)
			target.flash = 0.1
			if dynamics != null:
				dynamics.teamwork.mark(self, target)
			events.append({"type": "support_hit", "id": target.id, "at": trace.at, "shielded": shielded})
			if target.hp <= 0.0:
				_kill(target, Strike.SUPPORT)
	else:
		_resolve_impact(trace, origin, cast.profile)


func _resolve_impact(trace: Dictionary, origin: Vector3, profile: Dictionary) -> void:
	if trace.surface == "":
		return
	if trace.surface in ["wall", "floor"]:
		events.append({"type": "miss", "surface": trace.surface, "at": trace.at - trace.ray * 0.035})
	if not profile.has("bloom_radius"):
		if not trace.target.is_empty():
			_hit(trace, origin, profile)
		return
	# Start just outside the struck surface so a floor or wall doesn't occlude
	# its own bloom. A range expiry in open space has no surface to bloom on.
	var center: Vector3 = trace.at - trace.ray * 0.035
	var radius: float = profile.bloom_radius
	if "Firebreak" in bond.picks and trace.surface == "floor":
		radius *= 2.0
	if "Meltdown" in bond.picks:
		radius *= 1.0 + (1.0 if overheated else pistol_heat)
	events.append({"type": "bloom", "at": center, "radius": radius, "ray": trace.ray, "surface": trace.surface})
	# Snapshot everyone before applying knockback or removing defeated creatures.
	var nearby := {}
	for enemy in enemies:
		if enemy == trace.target or (enemy.guardian and enemy.get("mission_reserve", false) and not enemy.awake):
			continue
		var point := level.on_floor(enemy.pos, aim_height(enemy))
		var delta := point - center
		# Count contact with the creature's body even if its center is just outside the petals.
		var reach: float = radius + enemy.radius
		if delta.length_squared() > reach * reach:
			continue
		var distance := delta.length()
		var direction := delta.normalized()
		if distance > 0.01 and _static_stop(center, direction, distance).distance < distance - 0.01:
			continue
		nearby[enemy.id] = {"target": enemy, "at": point, "ray": direction, "splash": true}
	if not trace.target.is_empty():
		_hit(trace, origin, profile, Strike.DIRECTED, nearby)
	for secondary: Dictionary in nearby.values():
		_hit(secondary, origin, profile)


func _weak_spot(target: Dictionary, origin: Vector3, ray: Vector3, profile: Dictionary) -> bool:
	var vital_height := aim_height(target, 0.7)
	if target.has("flight"):
		vital_height = float(target.altitude) + 0.023 - float(target.dive) * 0.09
	var vital := level.on_floor(target.pos, vital_height) - origin
	var radius := minf(hit_radius(target), hit_height(target) * 0.65) * float(profile.weak_spot)
	return (vital - ray * maxf(0.0, vital.dot(ray))).length() <= radius


func _ranged_damage(origin: Vector3, target: Dictionary, amount: float) -> float:
	if rule_is("armored") and Vector2(origin.x, origin.z).distance_to(target.pos) > float(rule.range):
		return amount * float(rule.mult)
	return amount


func _hit(trace: Dictionary, origin: Vector3, profile: Dictionary, source := Strike.DIRECTED, nearby := {}) -> void:
	var target: Dictionary = trace.target
	var crit := bool(trace.get("crit", false))
	var base_damage := _ranged_damage(origin, target, float(profile.damage))
	var splash: bool = trace.get("splash", false)
	var dealt := base_damage * (float(profile.weak_mult) if crit else 1.0)
	if splash:
		dealt *= float(profile.bloom_share)
	if target not in enemies or target.get("dormant", false) or target.get("wait_for_echo", false):
		return
	if not splash and "Firebreak" in bond.picks and profile.has("bloom_radius"):
		dealt *= 0.75
	var shielded := _damage(target, dealt, crit, source)
	if not splash and not bond.picks.is_empty():
		bond.on_impact(self, trace, dealt, source)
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
		var shell := source == Strike.DIRECTED and "Shell Shock" in bond.picks
		if shell:
			bump *= 2.0
		var before: Vector2 = target.pos
		target.pos = _slide(before, push * bump, target.radius * 0.8)
		if shell and target.hp > 0 and before.distance_to(target.pos) < bump * 0.85:
			_damage(target, dealt, false, source)
	var rush: Dictionary = target["rush"]
	if not rush.is_empty() and target["hits"] >= int(rush["after_hits"]) and target["rush_ready"] <= 0.0 and target["windup"] <= 0.0:
		target["rush_time"] = float(rush["seconds"])
		target["rush_ready"] = float(rush["every"])
		target["hits"] = 0
		events.append({"type": "rush", "id": target["id"]})
	events.append({"type": "hit", "id": target["id"], "at": trace["at"], "crit": crit, "shielded": shielded,
		"splash": splash, "pistol": source == Strike.PISTOL})
	if not splash:
		bond.chain(self, trace, profile, dealt, source, nearby)
	if target["hp"] <= 0.0:
		_kill(target, source)


## Takes `amount` off a creature, through its shield first if it has one: a shield shrugs off most of
## an ordinary hit, but a weak-spot hit lands in full. Returns whether a shield took the hit.
func _damage(target: Dictionary, amount: float, crit: bool, source := Strike.DIRECTED) -> bool:
	if target.get("dormant", false) or target.get("wait_for_echo", false) or target.get("channeling",false):
		return true
	if target.get("role") == "Faultbreaker" and target.stagger <= 0.0 and not crit:
		amount *= 0.4
	if not bond.picks.is_empty():
		amount = bond.modify(self, target, amount, crit, source)
	var shielded: bool = target.shield > 0.0
	var absorbed := 0.0
	if shielded:
		var efficiency := 1.0 if crit else float(rule.get("body_hits", 1.0))
		if source == Strike.PISTOL and "Cut Through" in bond.picks:
			efficiency = lerpf(efficiency, 1.0, 0.5)
		absorbed = minf(target.shield, amount * efficiency)
		target.shield -= absorbed
		# Whatever the shield couldn't hold passes through at full strength.
		amount = (amount * efficiency - absorbed) / efficiency
		if target.shield <= 0.0:
			events.append({"type": "shield_break", "id": target.id, "at": target.pos, "height": target.get("altitude", 0.7)})
	if target.guardian and dynamics != null and not dynamics.leader.is_empty():
		amount = dynamics.limit_hit(amount)
	if not support.is_empty() and source != Strike.PISTOL:
		# Count only shield and health actually removed, excluding overkill.
		var key := "support_damage" if source == Strike.SUPPORT else "lead_damage"
		target[key] = float(target.get(key, 0.0)) + absorbed + minf(amount, target.hp)
	target.hp -= amount
	return shielded


func _award_xp(enemy: Dictionary) -> void:
	if companion.is_empty():
		return
	var cap := int(cfg.economy.level_cap)
	var total := int(cfg.kinds[enemy.kind].xp)
	var share := 0
	if not support.is_empty() and support.level < cap:
		if companion.level >= cap:
			share = total
		else:
			var assist := float(enemy.get("support_damage", 0.0))
			var damage := assist + float(enemy.get("lead_damage", 0.0))
			# Even a one-shot trains both partners, without creating extra XP.
			var fraction := assist / damage if damage > 0.0 else 0.5
			share = clampi(roundi(total * fraction), 1, total - 1)
	if companion.level < cap:
		companion_xp += total - share
		if Evolution.add_xp(cfg.economy, companion, total - share) > 0:
			_refresh_attack()
			events.append({"type": "level_up", "level": companion.level, "support": false})
	if share > 0:
		support_xp += share
		if Evolution.add_xp(cfg.economy, support, share) > 0:
			support_power = _power(support)
			events.append({"type": "level_up", "level": support.level, "support": true})


func _kill(e: Dictionary, source := Strike.DIRECTED) -> void:
	enemies.erase(e)
	if e.guardian and dynamics != null and dynamics.boss_at >= 0.0:
		dynamics.boss_seconds = time-dynamics.boss_at
	kills += 1
	if "Hot Swap" in bond.picks:
		call_cooldown = maxf(0.0, call_cooldown - 1.0)
	if source in [Strike.COVER, Strike.DIRECTED] and "Aftershock" in bond.picks:
		bond.detonations.append([e.pos, 3.5, 18.0, source])
	_award_xp(e)
	var cell := _add_pickup("cell", _cell_landing(e), int(e["cells"]))
	events.append({"type": "kill", "companion": source != Strike.PISTOL, "automatic": source in [Strike.COVER, Strike.SUPPORT], "support": source == Strike.SUPPORT,
		"id": e.id, "pos": e.pos, "kind": e.kind, "altitude": aim_height(e), "drop": cell})
	if e.get("role") == "Spark":
		dynamics.mark(self, e.pos, 2.35, 1.2, 9.0, "spark")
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
		if dynamics != null:
			dynamics.teamwork.evade(self)
		events.append({"type": "dodged", "from": from})
		return
	if not hazard and dynamics != null and dynamics.teamwork.guard_until > time:
		dynamics.teamwork.guard_until = 0.0
		amount *= 0.2
	if not companion.is_empty() and call_cooldown <= 0.0 and field_skill(companion.type) == "Guard":
		_start_skill("Guard")
	if active_skill == "Guard":
		amount *= 0.4
	if bond.focus and walk_delta.is_zero_approx() and "Dig In" in bond.picks:
		amount *= 0.6
	hp -= amount
	if hp <= 0.0 and "Second Wind" in bond.picks and not bond.spent:
		bond.spent = true
		hp = 35.0
		_untouchable = 2.0
		events.append({"type":"field_tip", "text":"Second Wind  /  35 HP"})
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
	events.append({"type": "hurt", "from": from, "hazard": hazard, "damage": amount})
	if hp <= 0.0:
		hp = 0.0
		state = "dead"


func _update_enemies(dt: float) -> void:
	var operation = fieldwork.operation() if working_route() and fieldwork.entered else null
	var here := level.cell_at(pos)
	var player_radius := float(cfg["player"]["radius"])
	# Most of the map sleeps through most steps, so a sleeping creature's turn is kept short:
	# the pack's settings are read once, and a timer already at zero is not written back.
	var sight := float(cfg["sight"])
	var guardian_wake := float(cfg.get("guardian_wake", 8.0))
	var farthest_wake := maxf(sight, guardian_wake)
	var near_pod := pos.distance_squared_to(level.ridge_pod) < 100.0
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
			if e.get("mission_reserve", false):
				continue
			if near_pod and e.get("pod_guard", false):
				e["awake"] = true
			elif dist < farthest_wake and dist < (guardian_wake if e["guardian"] else sight) and level.line_of_sight(at, pos):
				e["awake"] = true
			continue
		if e.get("channeling",false):
			continue
		if e["stagger"] > 0.0:
			e["stagger"] = maxf(0.0, e["stagger"] - dt)
			if e.get("sabotage_windup", 0.0) > 0.0:
				e.sabotage_windup = 0.0
				e.windup = 0.0
			continue
		if operation != null and e.get("field_station", -1) == fieldwork.index and operation.advance_saboteur(self, e, dt):
			continue
		if e.has("flight") and e.flight.advance(self, e, dt):
			continue
		if e["charge_state"] != "":
			_charging(e, dt)
			# A charge that lands shoves the survivor.
			near_pod = pos.distance_squared_to(level.ridge_pod) < 100.0
			continue
		var reach: float = e["reach"] + player_radius
		var slam: Dictionary = e["slam"]
		# A blow lands after its wind-up only if the survivor is still in reach.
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
						_hurt(float(slam["damage"]) * damage_mult, e["pos"])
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
		if e.get("station", -1) == rescue:
			var station := radio_at if rescue == Rescue.TRANSMIT else exit_pos()
			if at.distance_squared_to(station) > 1.0:
				var waypoint := station
				if not _clear_path(at, station, radius):
					waypoint = level.downhill(level.cell_at(at), _station_approach)
					if not _clear_path(at, waypoint, radius):
						waypoint = level.center_of(level.cell_at(at))
				var advance_to := at.move_toward(waypoint, float(e["speed"]) * dt)
				e["pos"] = _slide(at, advance_to - at, radius)
			continue
		var charge: Dictionary = e["charge"]
		# The survivor fits closer to a wall than a heavy creature's center.
		# It only needs an open lane up to contact with the survivor.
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
					e["spit_timer"] = float(spit["every"]) * rng.randf_range(0.85, 1.2)
					_next_id += 1
					var launch: Vector2 = e["pos"] + to / dist * (e["radius"] + 0.1)
					var lead := velocity.limit_length(float(cfg["player"]["speed"])) * minf(0.42, dist / float(spit["speed"]))
					var aim := pos + lead if level.line_of_sight(at, pos + lead) else pos
					var projectile := {"id": _next_id, "kind": e["kind"], "pos": launch, "launch": launch,
						"launch_height": hit_height(e) * 0.49,
						"vel": launch.direction_to(aim) * float(spit["speed"]), "damage": float(spit["damage"]) * damage_mult}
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
		# Straight at the survivor only when the whole body fits along the way; otherwise round the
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
	# Every creature, the companion and the escort sweep paths each step. The far end is the
	# likeliest footprint to be blocked (a flank inside a wall, a survivor against one), so it
	# goes first. The rest are taken a stretch at a time: one over open ground passes whole, and
	# only a short stretch that touches a wall, the pod or the hull has each footprint checked.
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
## contact with the survivor or solid cover, even on a long frame.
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
		if not e.has("lure") and e["charge_time"] > float(c.lock) and to.length_squared() > 0.0001:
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
	if e.has("lure"):
		dynamics.trample(self, e)
	var reach := float(e["radius"]) + float(cfg["player"]["radius"])
	# A dash through the lane lets the charge run past.
	if pos.distance_to(Geometry2D.get_closest_point_to_segment(pos, before, next)) <= reach and level.line_of_sight(next, pos):
		if not dodging():
			_hurt(float(c["damage"]) * damage_mult, next)
			pos = _slide(pos, e["charge_dir"] * float(c["push"]), float(cfg["player"]["radius"]))
			_end_charge(e)
			return
		if dynamics != null:
			dynamics.teamwork.evade(self)
	if e["charge_left"] <= 0.0:
		_end_charge(e)


func _end_charge(e: Dictionary) -> void:
	if e.has("lure"):
		e.erase("lure")
		e.stagger = 2.6
		_damage(e, minf(180.0, maxf(0.0, e.hp - 1.0)), false)
		events.append({"type":"crash", "id":e.id, "at":e.pos})
	e["charge_state"] = ""
	e["charge_ready"] = float(e["charge"]["every"])
	e["cooldown"] = maxf(e["cooldown"], 0.4)
	e["stagger"] = maxf(e["stagger"], 0.65)


func _update_projectiles(dt: float) -> void:
	for p in projectiles.duplicate():
		var previous: Vector2 = p["pos"]
		var delta: Vector2 = p["vel"] * dt
		var next := previous + delta
		if not level.is_open(level.cell_at(next)) or level.lander_blocks(next, 0.02) or level.mission_ray(level.on_floor(previous, 1.0), Vector3(delta.x, 0, delta.y).normalized(), delta.length()) < delta.length():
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
			if dynamics != null and dodging() and next.distance_to(pos) < float(cfg["player"]["radius"]) + 0.25:
				dynamics.teamwork.evade(self)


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


func _in_reach(p: Dictionary) -> bool:
	var gap := pos.distance_squared_to(p.pos)
	return gap <= 0.81 or (gap < 16.0 and p.kind == "cell" and "Magnet" in bond.picks and level.line_of_sight(pos, p.pos))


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
				if "Deep Pockets" in bond.picks:
					hp = minf(max_hp, hp + 20.0)
					cells += 12
			elif "Forager" in bond.picks:
				hp = minf(max_hp, hp + 2.0)
		pickups.remove_at(i)
		events.append({"type": "pickup", "id": p["id"], "kind": p["kind"], "amount": p["amount"]})


## The longer a run goes, the more creatures home in on the survivor: out of sight, a short walk
## away, and from behind when they can, so no corridor stays safe for long.
func _reinforce(dt: float) -> void:
	if level.mission_layout == "listening_yard":
		return
	if enemies.size() + cfg["reinforce_pack"].size() > int(cfg["enemy_limit"]) or (working_route() and fieldwork.entered and fieldwork.steps[fieldwork.index].has("waves")):
		return
	_reinforce_timer += dt
	if _reinforce_timer < float(cfg["reinforce_every"]):
		return
	_reinforce_timer = 0.0
	var at = _reinforce_spot()
	if at == null:
		return
	for kind in cfg["reinforce_pack"]:
		# Beside the lander the scatter can land inside its hull, where a creature never moves again.
		var spot: Vector2 = at + Vector2(rng.randf_range(-0.5, 0.5), rng.randf_range(-0.5, 0.5))
		_spawn(String(kind), at if _blocked(spot, float(cfg["kinds"][kind]["radius"])) else spot, true)
	events.append({"type": "spawn", "at": at})


func send_field_wave(pack: Array, station: Vector2, station_index: int, wave_index: int, saboteurs := false) -> int:
	if enemies.size() + pack.size() > int(cfg["enemy_limit"]):
		return 0
	var approach := level.distances(level.cell_at(station))
	var entry := Vector2.INF
	var best := -INF
	var second := Vector2.INF
	var second_best := -INF
	var previous := Vector2.from_angle(float(wave_index) * PI)
	for cell_index in approach.size():
		var distance := approach[cell_index]
		if distance < 3 or distance > 18:
			continue
		var candidate := level.center_of(Vector2i(cell_index % level.size, cell_index / level.size))
		if candidate.distance_to(pos) < 6.0 or _blocked(candidate, 0.6) or level.line_of_sight(pos, candidate):
			continue
		var bearing := previous.dot(station.direction_to(candidate))
		var score := -absf(distance - 5) + bearing * 3.0
		if score > best:
			best = score
			entry = candidate
		# Let the faster flank arrive a little later, without appearing in the player's view.
		var reverse := -absf(distance - 7) - bearing * 4.0
		if reverse > second_best:
			second_best = reverse
			second = candidate
	if not entry.is_finite() and dynamics != null:
		# A large open station can see every spawn point within the normal
		# band. Let a required wave approach from a more distant room.
		var fallback = _reinforce_spot([5, 40])
		if fallback != null:
			entry = fallback
			second = fallback
	if not entry.is_finite():
		return 0
	for i in pack.size():
		var kind: String = pack[i]
		var origin := second if i == pack.size() - 1 and i > 0 else entry
		var offset := Vector2(rng.randf_range(-0.4, 0.4), rng.randf_range(-0.4, 0.4))
		var at := origin + offset
		if _blocked(at, float(cfg.kinds[kind].radius)) or level.line_of_sight(pos, at):
			at = origin
		var hostile := _spawn(kind, at, true)
		hostile["field_station"] = station_index
		if saboteurs and not hostile.has("flight"):
			hostile["field_saboteur"] = (enemies.size() % 2 == 0) or pack.size() == 1
	return pack.size()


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


## Keep the companion in view on the left. An obstructed partner closes in to
## share the survivor’s sightline before moving back out to the flank.
func companion_flank() -> Vector2:
	if time < regroup_until:
		return pos
	var ahead := forward()
	var left := ahead.orthogonal()
	var work := companion_work()
	if work.is_finite():
		var beside := work + left * 1.45
		if (beside - pos).dot(left) > 1.25 and _clear_path(pos, beside, 0.25) and _clear_path(beside, work, 0.1):
			return beside
	var lead := 3.35 if call_left > 0.0 else 3.05
	var front := pos + ahead * lead
	var spot := front + left * 1.68
	if _clear_path(pos, spot, 0.25):
		return spot
	spot = pos + ahead * 2.55 + left * 1.43
	if _clear_path(pos, spot, 0.25):
		return spot
	spot = front - left * 2.3
	return spot if _clear_path(pos, spot, 0.25) else Vector2.INF


func companion_work() -> Vector2:
	if fieldwork != null:
		var op = fieldwork.operation()
		if op != null and op.companion_repair:
			return op.at
	return Vector2.INF


static func field_skill(element_class: String) -> String:
	match element_class:
		"alkali", "carbon": return "Rush"
		"alkaline", "transition": return "Guard"
		"metalloid", "halogen": return "Mend"
		"noble", "radioactive": return "Stillness"
	return ""


func _start_skill(skill: String) -> void:
	active_skill = skill
	call_left = CALL_DURATION
	call_cooldown = BONDED_COOLDOWN if wild.get("calmed", false) else CALL_COOLDOWN
	if "Instinct" in bond.picks:
		call_cooldown -= 6.0
	calls_used += 1
	if skill == "Rush":
		dash_ready = 0.0
	events.append({"type":"companion_call", "skill":skill})


func _update_call(dt: float, move := Vector2.ZERO) -> void:
	if companion.is_empty():
		return
	call_cooldown = maxf(0.0, call_cooldown - dt)
	if call_cooldown <= 0.0 and call_left <= 0.0:
		var skill := field_skill(companion.type)
		match skill:
			"Rush":
				running_time = running_time + dt if move.y > 0.5 and not firing else 0.0
				if running_time >= 1.25:
					_start_skill(skill)
					running_time = 0.0
			"Mend":
				if hp <= max_hp - 16.0:
					_start_skill(skill)
			"Stillness":
				for enemy: Dictionary in enemies:
					if enemy.awake and enemy.pos.distance_squared_to(pos) < 64.0 and level.line_of_sight(pos, enemy.pos):
						_start_skill(skill)
						break
	if active_skill == "Mend":
		hp = minf(max_hp, hp + 4.0 * minf(dt, call_left))
	call_left = maxf(0.0, call_left - dt)
	if call_left <= 0.0:
		active_skill = ""


func _move_partner(at: Vector2, flank: Vector2, dt: float, offset: float) -> Vector2:
	if not flank.is_finite() or not _clear_path(at, flank, 0.25):
		return _follow(at, dt, offset)
	var step := at.move_toward(flank, float(cfg.player.speed) * 1.35 * dt)
	return _slide(at, step - at, 0.25)


func _update_companion(dt: float) -> void:
	if companion.is_empty() or state != "playing":
		return
	companion_at = _move_partner(companion_at, companion_flank(), dt, 1.45)
	companion_cooldown -= dt
	if firing or companion_cooldown > 0.0 or not pending_cast.is_empty():
		return
	companion_target = Vector2.INF
	companion_cooldown = 0.2
	var muzzle := cast_origin()
	var target := _cover_target(companion_at, muzzle)
	if target.is_empty():
		return
	companion_target = target["pos"]
	companion_cooldown = 1.1
	var impact := level.on_floor(companion_target, aim_height(target))
	var shielded := _damage(target, 6.0 * companion_power, false)
	var downed: bool = target["hp"] <= 0
	events.append({"type":"companion_shot", "id":target["id"], "from":muzzle, "to":impact, "kind":target["kind"],
		"shielded":shielded, "downed":downed})
	if downed:
		_kill(target, Strike.COVER)


func _cover_target(at: Vector2, muzzle: Vector3) -> Dictionary:
	var best := 12.0
	var target := {}
	for enemy: Dictionary in enemies:
		if not enemy.awake or enemy.get("mission_reserve", false):
			continue
		var distance := at.distance_to(enemy.pos)
		if distance >= best or distance < 0.01 or not level.line_of_sight(at, enemy.pos):
			continue
		var aim := level.on_floor(enemy.pos, aim_height(enemy))
		var reach := muzzle.distance_to(aim)
		if _static_stop(muzzle, muzzle.direction_to(aim), reach).distance < reach:
			continue
		best = distance
		target = enemy
	return target


func support_flank() -> Vector2:
	var ahead := forward()
	var left := ahead.orthogonal()
	var spot := pos + ahead * 1.85 + left * 2.62
	if spot.distance_squared_to(companion_at) >= 1.0 and _clear_path(pos, spot, 0.25):
		return spot
	spot = pos + ahead * 1.14 + left * 1.2
	if spot.distance_squared_to(companion_at) < 1.0:
		spot = pos + left * 1.35
	return spot if _clear_path(pos, spot, 0.25) else Vector2.INF


func _update_support(dt: float) -> void:
	support_at = _move_partner(support_at, support_flank(), dt, 2.0)
	if time < support_ready or not pending_support.is_empty():
		return
	var muzzle := level.on_floor(support_at, 0.75)
	var target := _cover_target(support_at, muzzle)
	if target.is_empty():
		support_ready = time + 0.2
		return
	var point := level.on_floor(target.pos, aim_height(target))
	var delay := 0.16 + muzzle.distance_to(point) * 0.012
	var event := {"type": "support_attack", "id": target.id, "from": muzzle, "to": point, "contact": delay}
	var trace := {"target": target, "offset": Vector3.ZERO, "at": point}
	pending_support = {"trace": trace, "event": event, "damage": SUPPORT_DAMAGE * support_power, "lands": time + delay}
	support_ready = time + SUPPORT_INTERVAL * float(rule.get("cooldown_mult", 1.0))
	if "Tandem" in bond.picks and active_skill != "":
		support_ready -= SUPPORT_INTERVAL * 0.5
	events.append(event)


func mission_progress() -> int:
	match mission.get("goal", ""):
		"relays": return attack_rank
		"cells": return cells
		"kills": return kills
		"caches": return caches
		"surveyor": return int(rescue == Rescue.EVACUATE)
		"guardian": return int(not enemies.any(func(e): return e["guardian"]))
	return 0


func working_route() -> bool:
	return fieldwork != null and fieldwork.active() and (not rescue_mission or rescue == Rescue.EVACUATE)


func mission_ready() -> bool:
	if fieldwork != null:
		return not fieldwork.active() and (mission["goal"] != "guardian" or mission_progress() >= 1) and (not rescue_mission or rescue == Rescue.EVACUATE)
	return mission.is_empty() or mission_progress() >= int(mission["target"])


func _update_wild(dt: float) -> void:
	if wild.is_empty():
		return
	var wpos: Vector2 = wild["pos"]
	var d := wpos.distance_to(pos)
	if wild["calmed"]:
		wild["pos"] = _follow(wpos, dt, 0.85)
		return
	if not wild["seen"] and d < float(cfg["sight"]) and level.line_of_sight(pos, wpos) and forward().dot((wpos - pos).normalized()) > 0.5:
		wild["seen"] = true
		events.append({"type": "wild_seen"})
	if d <= float(_disc("calm_radius", 2.2)) and level.line_of_sight(pos, wpos):
		# The colony already has a finite set of defenders around the trapped caller.
		if not wild["ambushed"] and level.mission_layout != "listening_yard":
			wild["ambushed"] = true
			if send_field_wave(_disc("ambush_pack", []), wpos, -1, 0) > 0:
				events.append({"type": "ambush"})
		wild["calm"] = float(wild["calm"]) + dt * (2.0 if not companion.is_empty() else 1.0)
		if float(wild["calm"]) >= float(_disc("calm_seconds", 3.0)):
			wild["calmed"] = true
			call_cooldown = call_left
			wild["seen"] = true
			events.append({"type": "calmed", "model": wild["model"]})
	else:
		wild["calm"] = maxf(0.0, float(wild["calm"]) - dt * 0.5)


## How far along calming the wild creature is, 0..1 (1 once it follows).
func calm_progress() -> float:
	if wild.is_empty():
		return 0.0
	return 1.0 if wild["calmed"] else clampf(float(wild["calm"]) / float(_disc("calm_seconds", 3.0)), 0.0, 1.0)


func _update_survivor(dt: float) -> void:
	surveyor_walking = false
	match rescue:
		Rescue.SIGNAL:
			if not extracting and surveyor_at.distance_to(pos) < 6.0 and level.line_of_sight(surveyor_at, pos):
				rescue = Rescue.WAVE
		Rescue.WAVE:
			greeting_time += dt
			surveyor_facing = surveyor_at.direction_to(pos)
			if greeting_time >= 1.2 and level.ridge_pod.distance_to(pos) <= 3.0 and pod_guards_left() == 0 and level.line_of_sight(surveyor_at, pos):
				_step_off = level.ridge_pod + level.ridge_pod.direction_to(pos) * 1.52
				greeting_time = 0.0
				rescue = Rescue.DESCEND
		Rescue.DESCEND:
			greeting_time += dt
			var t := clampf(greeting_time / 0.65, 0.0, 1.0)
			var roof := level.ridge_pod + level.ridge_pod.direction_to(level.lander_at) * 0.27
			surveyor_at = roof.lerp(_step_off, t)
			surveyor_lift = POD_ROOF * (1.0 - t * t) + 0.18 * sin(t * PI)
			if t >= 1.0:
				rescue = Rescue.FOLLOW
				if not optional_rescue.is_empty():
					_begin_fieldwork(optional_rescue)
					optional_rescue = {}
				events.append({"type": "escort_joined"})
		Rescue.FOLLOW, Rescue.EVACUATE:
			if rescue == Rescue.FOLLOW and pos.distance_to(radio_at) < float(cfg["rescue"]["cover_radius"]):
				_walk_surveyor(radio_at, dt)
				if surveyor_at.distance_to(radio_at) < 0.65:
					rescue = Rescue.TRANSMIT
					surveyor_facing = Vector2.UP
					_radio_intercept()
					events.append({"type": "radio_start"})
			elif rescue == Rescue.EVACUATE and in_extraction_zone():
				# Take cover beside the beacon for the final defense.
				_walk_surveyor(exit_pos() + Vector2(1.3, 0.0), dt)
			else:
				_walk_surveyor(_escort_position(), dt)
		Rescue.TRANSMIT:
			radio_contested = _hostiles_at(radio_at)
			if not radio_contested and pos.distance_to(radio_at) <= float(cfg["rescue"]["cover_radius"]):
				radio_progress += dt * (1.5 if not companion.is_empty() else 1.0)
				if radio_progress >= float(cfg["rescue"]["transmit_seconds"]):
					rescue = Rescue.EVACUATE
					events.append({"type": "radio_sent"})


func _hostiles_at(station: Vector2) -> bool:
	var radius := float(cfg["rescue"]["contested_radius"])
	for e: Dictionary in enemies:
		if e["awake"] and station.distance_squared_to(e["pos"]) <= radius * radius and level.line_of_sight(station, e["pos"]):
			return true
	return false


func _escort_position() -> Vector2:
	var gap := surveyor_at.distance_to(pos)
	if gap > 5.0:
		return pos
	var ahead := forward()
	var side := ahead.orthogonal()
	for hand: float in [_escort_side, -_escort_side]:
		var quarter := pos - ahead * 2.5 + side * hand * 1.25
		if _clear_path(pos, quarter, 0.24):
			_escort_side = hand
			if gap < 3.0 and (surveyor_at - pos).dot(ahead) > 0.3:
				var aside := pos + side * hand * 1.3
				if _clear_path(surveyor_at, aside, 0.24):
					return aside
			return quarter
	for distance: float in [2.5, 1.4]:
		var behind := pos - ahead * distance
		if _clear_path(pos, behind, 0.24):
			return behind
	return surveyor_at if gap <= 2.0 else pos


func _walk_surveyor(target: Vector2, dt: float) -> void:
	if surveyor_at.distance_squared_to(target) < 0.10:
		return
	if not _clear_path(surveyor_at, target, 0.24):
		target = _downhill(surveyor_at, level.cell_at(target))
		if not _clear_path(surveyor_at, target, 0.24):
			target = level.center_of(level.cell_at(surveyor_at))
	var travel := minf(surveyor_at.distance_to(target), float(cfg["player"]["speed"]) * 1.18 * dt)
	var next := _slide(surveyor_at, surveyor_at.direction_to(target) * travel, 0.24)
	if not surveyor_at.is_equal_approx(next):
		surveyor_walking = true
		surveyor_facing = surveyor_at.direction_to(next)
		surveyor_stride += surveyor_at.distance_to(next) * 4.4
		surveyor_at = next


## The call draws two approaches. Pick reachable cells and favor cover and opposing bearings.
func _radio_intercept() -> void:
	_station_approach = level.distances(level.cell_at(radio_at))
	var first := Vector2.ZERO
	for pack: Array in cfg["rescue"]["intercept"]:
		var at := _intercept_site(radio_at, first)
		if at.is_finite():
			for j in pack.size():
				var spot := at + Vector2(0.42 * j, 0.0)
				var hostile := _spawn(String(pack[j]), at if _blocked(spot, 0.5) else spot, true)
				if pack[j] == "skitter":
					hostile["station"] = Rescue.TRANSMIT
			first = radio_at.direction_to(at)


func _intercept_site(station: Vector2, previous: Vector2) -> Vector2:
	var best := -INF
	var at := Vector2.INF
	for i in _station_approach.size():
		if _station_approach[i] < 3 or _station_approach[i] > 8:
			continue
		var site := level.center_of(Vector2i(i % level.size, i / level.size))
		if site.distance_to(pos) < 4.0 or _blocked(site, 0.55):
			continue
		var score := -absf(_station_approach[i] - 4) - previous.dot(station.direction_to(site)) * 4.0
		if not level.line_of_sight(pos, site):
			score += 3.0
		if score > best:
			at = site
			best = score
	return at


func abandon() -> void:
	if state == "playing":
		state = "abandoned"


## How the run ended and what it keeps: everything when extracted, a share otherwise.
func result() -> Dictionary:
	var kept := cells if state == "extracted" else floori(cells * float(cfg["death_keep"]))
	var found := String(wild["model"]) if not wild.is_empty() and wild["calmed"] and state == "extracted" else ""
	var home := state == "extracted" and rescue == Rescue.EVACUATE and surveyor_at.distance_to(exit_pos()) <= float(cfg["extraction"]["hold_radius"]) + 1.5
	return {"partner_id": int(companion.get("id", -1)), "companion_xp": companion_xp,
		"support_id": int(support.get("id", -1)), "support_xp": support_xp,
		"field_mission": mission_id if state == "extracted" and not mission.is_empty() and mission_ready() else "", "state": state, "cells": cells, "kept": kept, "kills": kills, "time": time, "creature": found, "survivor": home,
		"wild": String(wild.get("model", "")), "sighted": bool(wild.get("seen", false)), "calmed": bool(wild.get("calmed", false))}
