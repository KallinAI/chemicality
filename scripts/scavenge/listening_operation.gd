extends RefCounted

const FEED := Vector2(41, 53.2)
const CALLER := Vector2(37, 49)
const SERVICE := Vector2(31, 43)
const BREACH := Vector2(41, 38.2)
const RECORDER := Vector2(41, 31.5)
const UPLINK := Vector2(49, 23.2)
const TITLES := ["SILENCE THE LURE", "OPEN THE COLONY", "RECOVER THE ECHO", "BREAK CONTACT"]
var beat := 0
var choice := ""
var feed_cut := false
var caller_waiting := false
var carrying := false
var entered := false
var service_used := false
var direct_used := false
var alarm_pulses := 0
var alarm_elapsed := 0.0
var baffles_pending := false
var pursuit_started := false
var completed := false


func populate(sim) -> void:
	# Exploration can expose and kill a finite reserve before its cue.
	for post in [["crawler", Vector2(44, 43), "sentry"], ["crawler", Vector2(49, 31), "sentry"],
		["skitter", Vector2(29, 51), "patrol"], ["skitter", Vector2(38, 40), "breach"], ["skitter", Vector2(44, 40), "breach"],
		["crawler", Vector2(55, 27), "alarm0"], ["skitter", Vector2(55, 29), "alarm1"],
		["skitter", Vector2(46.5, 33), "pursuit"], ["crawler", Vector2(41, 25), "pursuit"],
		["brute", Vector2(48, 25), "pursuit"]]:
		var enemy: Dictionary = sim._spawn(post[0], post[1], false)
		enemy["mission_group"] = post[2]
		enemy["mission_reserve"] = post[2] not in ["sentry", "patrol"]
		enemy["field_station"] = 0


func station() -> Vector2:
	match beat:
		0: return FEED + Vector2(0, 1.8)
		1: return CALLER if caller_waiting else SERVICE + Vector2(1.6, 0)
		2: return RECORDER
	return UPLINK + Vector2(0, 1.4)


func target(level) -> Vector3:
	return level.on_floor(FEED, 1.45) if beat == 0 else Vector3.INF


func instruction() -> String:
	match beat:
		0: return "Target the ringing filament to silence the lure"
		1:
			if caller_waiting:
				return "Stand beside the caller to calm it"
			return "Face the west resonator up close without attacking"
		2:
			if choice == "caller":
				return "Use the opening the caller made to reach the shard"
			return "Recover the echo shard through the " + ("west passage" if not direct_used else "front opening")
	return "Carry the echo shard to the north analyser"


func _say(sim, text: String, event := "mission_beat") -> void:
	sim.events.append({"type":event, "text":text, "at":sim.level.on_floor(station(), 1.0), "beat":beat, "choice":choice})


func _wake(sim, group: String) -> void:
	for enemy: Dictionary in sim.enemies:
		if enemy.get("mission_group", "") == group:
			enemy.mission_reserve = false
			enemy.awake = true


func strike_equipment(field, sim, origin: Vector3, ray: Vector3) -> Vector3:
	var feed: Vector3 = sim.level.on_floor(FEED, 1.45)
	if not feed_cut and field._can_strike(sim, origin, ray, feed, 0.3):
		feed_cut = true
		beat = 1
		caller_waiting = not sim.wild.is_empty() and not sim.wild.calmed
		if caller_waiting:
			_say(sim, "MARA  /  Listen. A second voice under the ringing. That little one knows the tune.")
		elif not sim.wild.get("calmed", false):
			_say(sim, "The ringing stopped. Its core is still repeating a voice. We need a piece of it.")
		return feed
	var latch: Vector3 = sim.level.on_floor(BREACH, 1.45)
	if feed_cut and not direct_used and choice != "caller" and field._can_strike(sim, origin, ray, latch, 0.28):
		direct_used = true
		caller_waiting = false
		choice = "direct" if choice == "" else choice
		sim.level.set_mission_solid("south_door", false)
		_refresh_paths(sim)
		beat = maxi(beat, 2)
		_wake(sim, "breach")
		_say(sim, "Shell fractured. The noise woke the eastern nest. The direct approach has no cover.", "mission_choice")
		return latch
	return Vector3.INF


func _refresh_paths(sim) -> void:
	sim._flow_from = Vector2i(-1, -1)


func _operate_service(sim) -> void:
	service_used = true
	caller_waiting = false
	choice = "protected" if choice == "" else choice
	baffles_pending = true
	sim.level.set_mission_solid("west_door", false)
	sim.level.set_mission_solid("north_door", false)
	_refresh_paths(sim)
	beat = maxi(beat, 2)
	_say(sim, "The resonator opened the west and north passages. The stone will cover you.", "mission_choice")


func advance(field, sim, dt: float) -> void:
	if not feed_cut and not entered and sim.pos.y < 60.0:
		entered = true
		field.entered = true
		_say(sim, "MARA  /  That ringing drew the predators here. I can hear them in the rock.")
	if entered and not feed_cut:
		alarm_elapsed += dt
		if alarm_elapsed >= 12.0 and alarm_pulses < 2:
			alarm_elapsed = 0.0
			_wake(sim, "alarm%d" % alarm_pulses)
			alarm_pulses += 1
			_say(sim, "Another predator heard the ringing. Break the filament.")
	if beat == 1 and sim.wild.get("calmed", false):
		choice = "caller"
		caller_waiting = false
		beat = 2
		sim.level.set_mission_solid("south_door", false)
		sim.level.set_mission_solid("north_door", false)
		_refresh_paths(sim)
		_say(sim, "MARA  /  It sang back. Look at the stone opening for it.", "mission_choice")
	if feed_cut and choice != "caller" and not service_used and sim.pos.distance_to(SERVICE) < 2.2 and not sim.firing:
		var toward: Vector3 = sim.level.on_floor(SERVICE, 1.35) - sim.eye_position()
		if sim.sight_direction().dot(toward.normalized()) > 0.9 and sim.level.line_of_sight(sim.pos, SERVICE):
			_operate_service(sim)
	if baffles_pending:
		baffles_pending = false
		for solid: Dictionary in sim.level.mission_solids:
			if not String(solid.id).begins_with("baffle_") or solid.enabled:
				continue
			var area: Rect2 = (solid.rect as Rect2).grow(0.85)
			# A closing mineral plate waits until its movement footprint is clear.
			if area.has_point(sim.pos) or sim.enemies.any(func(enemy): return area.has_point(enemy.pos)):
				baffles_pending = true
			else:
				sim.level.set_mission_solid(solid.id, true)
				_refresh_paths(sim)
	if beat == 2 and sim.pos.distance_to(RECORDER) < 1.4 and sim.level.line_of_sight(sim.pos, RECORDER):
		carrying = true
		pursuit_started = true
		beat = 3
		field.cargo = "Kestrel echo shard"
		_wake(sim, "pursuit")
		_say(sim, "RECORDING  /  This is Kestrel. I can take survivors. Repeat, I can take survivors.")
	if beat == 3 and sim.pos.distance_to(UPLINK) < 1.8 and sim.level.line_of_sight(sim.pos, UPLINK):
		carrying = false
		completed = true
		field.cargo = ""
		field.complete(sim)
