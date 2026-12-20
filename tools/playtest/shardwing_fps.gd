extends SceneTree
## godot --headless --path . --script tools/playtest/shardwing_fps.gd

const Sim = preload("res://scripts/scavenge/sim.gd")
var cfg: Dictionary
var failures := 0


func _initialize() -> void:
	call_deferred("run")


func check(ok: bool, message: String) -> void:
	if not ok:
		failures += 1
		push_error(message)


func run() -> void:
	cfg = root.get_node("Game").scavenge
	check_placement()
	for rate in [20, 30, 60, 120]:
		check_pass(rate, false)
		check_pass(rate, true)
	check_aim()
	check_cover()
	check_actor()
	print("Shardwing FPS: placement, dodge, altitude, cover, companion and landing. Failures: ", failures)
	quit(int(failures > 0))


func fliers(sim: Sim) -> Array:
	return sim.enemies.filter(func(e): return e.kind == "shardwing")


func check_placement() -> void:
	check(fliers(Sim.new(cfg.merged(cfg.touchdown, true), 197)).is_empty(), "Flier in crash tutorial")
	check(fliers(Sim.new(cfg, 2025, "", 0, "", true)).is_empty(), "Flier in ridge rescue")
	check(fliers(Sim.new(cfg, 2038, "", 0, "", false, {"chapter": 2})).is_empty(), "Flier in Echo Bed")
	var grounded := cfg.merged({"shardwing_roosts": 0}, true)
	for n in 24:
		var sim := Sim.new(cfg, 197 + n)
		var base := Sim.new(grounded, 197 + n)
		var roosts := fliers(sim)
		check(not roosts.is_empty() and roosts.size() <= cfg.shardwing_roosts, "Unexpected flock size")
		check(sim.enemies.size() == base.enemies.size() and sim.pickups == base.pickups, "Placement changed encounter size or loot")
		for i in sim.enemies.size():
			var e: Dictionary = sim.enemies[i]
			var original: Dictionary = base.enemies[i]
			check(e.pos == original.pos, "Changing a pack moved its members")
			if e.kind == "shardwing":
				check(original.kind in ["crawler", "skitter"] and not e.guardian, "A flier replaced a heavy")
				check(e.pos.distance_to(sim.pos) >= 9.4, "Flier too close to start")
		if roosts.size() == 2:
			check(roosts[0].pos.distance_to(roosts[1].pos) > 16.8, "Overlapping roosts")


func clearing() -> Sim:
	var sim := Sim.new(cfg, 77)
	sim.enemies.clear()
	sim.pickups.clear()
	sim.level.grid.fill(1)
	sim.level.grade_axis = Vector2.ZERO
	sim.level.lander_at = Vector2.INF
	sim.level.exit = Vector2i(25, 25)
	sim.pos = Vector2(13, 13)
	sim.yaw = 0
	var e := sim._spawn("shardwing", sim.pos + Vector2(5, 0), true)
	e.cooldown = 0.0
	return sim


func check_pass(rate: int, dodge: bool) -> void:
	var sim := clearing()
	var e: Dictionary = sim.enemies[0]
	var wind := -1.0
	var strike := -1.0
	var hits := 0
	var missed := false
	var low := INF
	for n in rate * 3:
		if dodge and n == int(rate * 0.42):
			sim.pos.y += 0.68
		sim.step(1.0 / rate, Vector2.ZERO)
		low = minf(low, e.altitude)
		for event in sim.events:
			match event.type:
				"windup": wind = sim.time
				"strike": strike = sim.time
				"hurt": hits += 1
				"whiff": missed = true
	check(wind >= 0.0 and strike - wind >= e.strike_delay - 0.001, "Missing or short warning at %d Hz" % rate)
	check(missed == dodge and hits == (0 if dodge else 1), "A committed dive must contact only once or miss")
	check(low < 1.05 and e.altitude > 2.1 and e.pos.x < sim.pos.x, "Expected a low pass and climb past the survivor")


func check_aim() -> void:
	var sim := clearing()
	sim.companion = {"type": "transition"}
	var e: Dictionary = sim.enemies[0]
	var behind := sim._spawn("brute", sim.pos + Vector2(8, 0), false)
	sim.pitch = atan2(0.7 - Sim.EYE_HEIGHT, 8.0)
	check(sim.trace_shot().target == behind, "Gap beneath wings blocked a ground target")
	sim.pitch = atan2(e.altitude - Sim.EYE_HEIGHT, 5.0)
	check(sim.trace_shot().target == e, "Missed airborne body center")
	sim.command_attack()
	sim._land_cast()
	check(sim.events.any(func(ev): return ev.type == "hit" and ev.crit), "Missed the amber eye")
	check(e.hp > 0.0 and e in sim.enemies, "A fresh Shardwing should survive a single Arc critical hit")
	sim.attack_cooldown = 0.0
	sim.pitch = atan2(e.altitude - Sim.EYE_HEIGHT, sim.pos.distance_to(e.pos))
	sim.command_attack()
	sim._land_cast()
	check(e not in sim.enemies, "Two precise Arc hits should still down a Shardwing")
	sim = clearing()
	e = sim.enemies[0]
	sim.companion = {"type": "alkali", "id": 3}
	sim.companion_at = sim.pos
	sim._update_companion(0.05)
	var center := sim.level.on_floor(e.pos, e.altitude)
	check(sim.events.any(func(ev): return ev.type == "companion_shot" and ev.to.is_equal_approx(center)), "Companion aimed below the flier")
	sim._update_enemies(0.01)
	sim.pitch = atan2(e.altitude - 0.32 - Sim.EYE_HEIGHT, 5.0)
	sim.command_attack()
	sim._land_cast()
	check(e.windup == 0.0 and e.dive_dir == Vector2.ZERO, "Stagger did not cancel a dive")


func check_cover() -> void:
	var sim := clearing()
	var e: Dictionary = sim.enemies[0]
	# A rock face just beyond the player stops the follow-through.
	sim.level.grid[6 * sim.level.size + 5] = 0
	for i in 114:
		sim.step(1.0 / 60, Vector2.ZERO)
		check(sim.level.footprint_open(e.pos, 0.32), "A low pass clipped the cliff")
	check(e.pos.x < sim.pos.x and e.flight.recovery > 0.0, "Flier failed to turn at the cliff")
	sim.send_field_wave(["shardwing", "crawler", "shardwing"], sim.pos, 0, 0, true)
	for actor in fliers(sim):
		check(not actor.get("field_saboteur", false), "A flier received a ground sabotage task")


func check_actor() -> void:
	var sim := Sim.new(cfg, 197)
	var e: Dictionary = fliers(sim).front()
	var view = load("res://scripts/scavenge/creature_view.gd")
	var actor = view.new(e, sim.level)
	root.add_child(actor)
	e.pos += Vector2(0.12, -0.17)
	var frustum: Array[Plane] = []
	actor.update_pose(e, 0.25, sim.pos, e.strike_delay, frustum)
	var body := sim.level.on_floor(e.pos, e.altitude)
	check(actor.rig.global_position.is_equal_approx(body), "Visible center separated from the simulation on a slope")
	actor.flash_shield(body, 0.25)
	actor.begin_fall(e.pos, sim.eye_position(), e.id)
	actor.fall(0.0)
	check(actor.rig.global_position.is_equal_approx(body), "Fall started at ground level")
	actor.fall(view.IMPACT_PHASE)
	check(is_equal_approx(actor.rig.position.y, 0.22), "Did not meet the ground on the impact cue")
	actor.free()
