extends RefCounted
## Deterministic state checks, not a bot campaign. Invoked by the existing unit suite.
const Sim = preload("res://scripts/scavenge/sim.gd")
const Bot = preload("res://scripts/dev/scavenge_bot.gd")
const View = preload("res://scripts/scavenge/fieldwork_view.gd")


static func _fixture(cfg: Dictionary, action: String, waves: Array = []):
	var story := {"goal":"cells", "fieldwork":[{"action":action, "site":"Escape test", "signal":"Ready",
		"seconds":12.0, "brake":true, "waves":waves}]}
	var sim := Sim.new(cfg, 2038, "transition", 0, "", false, story)
	sim.enemies.clear()
	return sim


static func _face(sim, point: Vector3) -> void:
	var aim: Vector3 = point - sim.eye_position()
	sim.yaw = Vector2(aim.x, aim.z).angle()
	sim.pitch = atan2(aim.y, Vector2(aim.x, aim.z).length())


static func _beside(sim, at: Vector2) -> void:
	for side: Vector2 in [Vector2.RIGHT, Vector2.DOWN, Vector2.LEFT, Vector2.UP]:
		var candidate := at + side * 1.8
		if not sim._blocked(candidate, 0.3) and sim.level.line_of_sight(candidate, at):
			sim.pos = candidate
			return
	sim.pos = at


static func run(cfg: Dictionary, check: Callable) -> void:
	var sim = _fixture(cfg, "restore")
	var field = sim.fieldwork
	var op = field.operation()
	_beside(sim, op.at)
	_face(sim, op.target(sim.level))
	sim.firing = true
	field.advance(sim, 1.0)
	check.call(op.disabled and op.integrity == 35.0 and field.work == 0.0, "equipment cannot repair while firing or work while disabled")
	sim.firing = false
	_face(sim, op.target(sim.level) + Vector3.UP * 12.0)
	field.advance(sim, 1.0)
	check.call(op.integrity == 35.0, "repair needs deliberate aim at the core")
	_face(sim, op.target(sim.level))
	field.advance(sim, 1.2)
	check.call(not op.disabled and field.work > 0.0, "facing a damaged core without firing restarts the machine")
	var saved: float = field.work
	op.damage(sim, 200.0)
	sim.pos = sim.start_pos()
	field.advance(sim, 2.0)
	check.call(op.disabled and field.work == saved, "zero integrity pauses and preserves work without losing the mission")
	_beside(sim, op.at)
	_face(sim, op.target(sim.level))
	field.advance(sim, 3.0)
	sim.pos = sim.start_pos()
	saved = field.work
	field.advance(sim, 0.5)
	check.call(not op.disabled and field.work > saved, "repaired machinery runs while the survivor flanks outside the perimeter")
	var attacker: Dictionary = sim._spawn("skitter", op.at + Vector2.RIGHT * 1.0, true)
	attacker.field_station = 0
	attacker.field_saboteur = true
	attacker.cooldown = 0.0
	var health: float = op.integrity
	op.advance_saboteur(sim, attacker, 0.1)
	check.call(op.integrity == health and attacker.sabotage_windup > 0.0, "a saboteur visibly winds up before damaging equipment")
	attacker.stagger = 0.2
	sim._update_enemies(0.1)
	check.call(attacker.sabotage_windup == 0.0 and op.integrity == health, "stagger interrupts a sabotage strike")
	attacker.stagger = 0.0
	op.advance_saboteur(sim, attacker, 0.1)
	op.advance_saboteur(sim, attacker, 1.2)
	check.call(op.integrity < health, "an uninterrupted sabotage strike damages the core")
	sim.enemies.clear()
	sim._spawn("crawler", sim.start_pos(), true)
	field.work = field.duration() - 0.1
	field.advance(sim, 0.2)
	check.call(not field.active() and not sim.enemies.is_empty(), "machine completion uses its work, not a hidden kill-everything requirement")

	sim = _fixture(cfg, "restore")
	field = sim.fieldwork
	op = field.operation()
	sim.companion = {"type":"alkali", "name":"Pip"}
	sim.firing = true
	field.advance(sim, 0.5)
	check.call(op.integrity == 35.0, "standing outside the equipment perimeter cannot repair it")
	check.call(field.instruction(true).begins_with("Get within 6m"), "an out-of-range player is directed toward the disabled core")
	_beside(sim, op.at)
	sim._spawn("crawler", op.at, true)
	field.advance(sim, 0.5)
	check.call(op.blocked and op.integrity == 35.0, "a companion cannot repair a contested core")
	sim.enemies.clear()
	field.advance(sim, 1.2)
	check.call(op.companion_repair and not op.disabled and field.work > 0.0, "a companion can restart cleared equipment while the player defends it")
	health = op.integrity
	op.damage(sim, 10.0)
	check.call(op.integrity == health - 10.0, "ordinary equipment still takes damage during repairs")

	sim = Sim.new(cfg, 2220, "transition", 7, "", false, cfg.campaign_missions[-1])
	sim.companion = {"type":"transition", "name":"Rivet"}
	field = sim.fieldwork
	field.index = field.steps.size() - 1
	op = field.operation()
	_beside(sim, op.at)
	sim.enemies.clear()
	field.advance(sim, 1.2)
	health = op.integrity
	op.damage(sim, 30.0)
	check.call(op.echo_shield and op.integrity == health, "camp answers the companion and protects the working final uplink")
	sim.pos = sim.start_pos()
	op.damage(sim, 10.0)
	check.call(op.integrity == health - 10.0, "moving beyond the signal breaks the shield immediately")
	_beside(sim, op.at)
	field.advance(sim, 0.01)
	check.call(sim.events.filter(func(e): return e.type == "echo_shield").size() == 1, "crossing the perimeter cannot repeat the camp reply")
	sim.time += 6.1
	health = op.integrity
	op.damage(sim, 10.0)
	check.call(op.integrity == health - 10.0, "the final shield expires after six seconds")

	sim = _fixture(cfg, "reroute")
	field = sim.fieldwork
	op = field.operation()
	sim.pos = op.at
	field.advance(sim, 1.0)
	var slow: float = field.work
	op.damage(sim, 20.0)
	check.call(is_equal_approx(op.integrity, 95.0), "shield routing cuts equipment damage by 75 percent")
	var drive: Vector3 = op.switch_target(sim.level, 1)
	var eye := drive + Vector3(0, 0, 1.4)
	sim.pos = op.switches[1] + Vector2(0, 5)
	sim.companion = {"type":"transition", "name":"Rivet"}
	sim.companion_at = Vector2(eye.x, eye.z)
	field.strike_equipment(sim, eye, eye.direction_to(drive))
	field.strike_equipment(sim, eye, eye.direction_to(drive))
	check.call(op.power_mode == 0, "power cannot be routed remotely from outside its key radius")
	check.call(sim.events.filter(func(event): return event.type == "field_switch_range").size() == 1, "held distant relay fire does not flood the radio with range warnings")
	sim.pos = op.switches[1]
	sim.static_impact = func(_from: Vector3, _dir: Vector3, _limit: float): return 0.2
	field.strike_equipment(sim, eye, eye.direction_to(drive))
	check.call(op.power_mode == 0, "cover blocks a relay shot")
	sim.static_impact = Callable()
	field.strike_equipment(sim, eye, eye.direction_to(drive))
	field.strike_equipment(sim, eye, eye.direction_to(drive))
	var before: float = field.work
	field.advance(sim, 1.0)
	op.damage(sim, 20.0)
	check.call(op.power_mode == 1 and is_equal_approx(field.work - before, slow * 3.0) and is_equal_approx(op.integrity, 75.0),
		"drive routing triples charge speed, removes protection and stays selected through held fire")
	var shield: Vector3 = op.switch_target(sim.level, 0)
	sim.pos = op.switches[0]
	eye = shield + Vector3(0, 0, 1.4)
	sim.companion_at = Vector2(eye.x, eye.z)
	field.strike_equipment(sim, eye, eye.direction_to(shield))
	check.call(op.power_mode == 0 and field.work > before, "the survivor can restore shielding without losing charge")

	sim = _fixture(cfg, "escort")
	field = sim.fieldwork
	op = field.operation()
	var start: Vector2 = op.at
	sim.pos = start
	field.advance(sim, 0.4)
	check.call(op.at != start and field.station() == op.at, "the escort moves on its path and exposes a moving objective")
	sim.pos = sim.exit_pos()
	start = op.at
	field.advance(sim, 2.0)
	check.call(op.at == start and not op.following, "a separated escort waits without losing progress")
	sim.pos = op.at
	attacker = sim._spawn("skitter", op.at, true)
	field.advance(sim, 1.0)
	check.call(op.at == start and op.blocked, "a hostile on the survey route stops the sled")
	sim.enemies.clear()
	for tick in 120:
		if op.brake_locked:
			break
		sim.pos = op.at
		field.advance(sim, 0.2)
	check.call(op.brake_locked and field.active(), "the late escort stops at its visible brake checkpoint")
	var latch: Vector3 = op.target(sim.level)
	eye = latch + Vector3(0, 0, 1.4)
	sim.companion = {"type":"transition", "name":"Rivet"}
	field.strike_equipment(sim, eye, eye.direction_to(latch))
	check.call(op.brake_released and not op.brake_locked, "shooting the gold latch releases the sled once")
	for tick in 120:
		if not field.active():
			break
		sim.pos = op.at
		field.advance(sim, 0.2)
	check.call(not field.active() and op.at == op.path[-1], "escort completes at its real dock rather than after an arbitrary hold timer")

	var placements := true
	for seed_value in [2038, 2207, 72]:
		for chapter in [4, 7, 9, 12, 13, 14, 15]:
			for region in ["transition", "alkali", "halogen"]:
				sim = Sim.new(cfg, seed_value, region, 0, "", false, cfg.campaign_missions[chapter])
				for i: int in sim.fieldwork.operations:
					op = sim.fieldwork.operations[i]
					var reachable: PackedInt32Array = sim.level.distances(sim.level.cell_at(op.at))
					for point: Vector2 in op.switches:
						var cell: Vector2i = sim.level.cell_at(point)
						placements = placements and reachable[cell.y * sim.level.size + cell.x] >= 0 and point.distance_to(op.at) >= 3.6
					if op.switches.size() == 2:
						placements = placements and op.switches[0].distance_to(op.switches[1]) >= 5.0
					if op.action == "escort":
						placements = placements and op.length >= 8.0
						for point in op.path.size():
							placements = placements and not sim._blocked(op.path[point], 0.35)
							if point > 0:
								placements = placements and sim._clear_path(op.path[point - 1], op.path[point], 0.35)
	check.call(placements, "escape routes and separate power relays are reachable across randomized regions and seeds")

	for action in ["restore", "reroute", "escort"]:
		sim = _fixture(cfg, action, [["skitter", "crawler"]])
		field = sim.fieldwork
		op = field.operation()
		_beside(sim, op.at)
		var bot := Bot.new(sim, false)
		var controls := bot.chapter_controls()
		sim.look(controls.turn, controls.lift)
		field.advance(sim, 0.1)
		check.call(controls.has("fire") and controls.has("dash") and (action != "restore" or op.integrity > 35.0), action + " bot understands the equipment controls")
		check.call(field.waves_sent == 1 and sim.enemies.any(func(enemy): return enemy.get("field_saboteur", false)), action + " dispatches tagged sabotage attackers")
		var view := View.new(sim)
		view.sync(sim)
		view.free()
