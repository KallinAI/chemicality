extends Node
## Headless expedition, combat, training and resource checks.
const ScavengeSim = preload("res://scripts/scavenge/sim.gd")
const ScavengeBot = preload("res://scripts/dev/scavenge_bot.gd")
const WildPacks = preload("res://scripts/scavenge/wild_packs.gd")
var fails := 0


func _ready() -> void:
	Game.persist = false
	_check(Game.creature_errors.is_empty() and Game.elements.size() == 118, "every element has companion data")
	_check_scavenge()
	_check_wild_models()
	_check_campaign()
	print("AUTOTEST DONE (%d check failures)" % fails)
	get_tree().quit(int(fails > 0))


func _check_campaign() -> void:
	Game.new_game(["Ace", "Spark", "Luna"])
	var ace: Dictionary = Game.save.machines[0]
	var other: Dictionary = Game.save.machines[1]
	_check(not Game.train_companion(ace.id, "power") and not Game.train_companion(ace.id, "other"), "no free or invalid training")
	Game.save.cells = 1000
	var run := ScavengeSim.new(Game.scavenge, 1234)
	run.companion = ace
	var damage := float(run.attack.damage)
	var delay := run.attack_interval()
	var cost := Game.training_cost(ace, "power")
	_check(Game.train_companion(ace.id, "power") and Game.train_companion(ace.id, "haste") and Game.cells() == 1000 - 2 * cost, "training charges the exact cost")
	_check(Game.adopt_save(Game.save_text()) and not Game.adopt_save('{"game":"chain-reaction","machines":[{}]}'), "saves are game-specific")
	run.companion = Game.machine_by_id(ace.id)
	_check(run.attack.damage > damage and run.attack_interval() < delay, "training persists and applies to the lead")
	run.support = Game.machine_by_id(ace.id)
	_check(run.support_power > 1.0 and Game.machine_by_id(other.id).power == 0, "power works in support without upgrading anyone else")
	for i in 4:
		_check(Game.train_companion(ace.id, "power"), "buy next rank")
	var before := Game.cells()
	_check(not Game.train_companion(ace.id, "power") and Game.cells() == before, "max training cannot spend cells")
	for reg in Game.regions:
		var rid := String(reg.id)
		_check(Game.choose_region(rid) and not Game.choose_region(rid), "one new destination at a time")
		var ids := Game.mission_ids(rid)
		var cores := Game.cores()
		Game.bank_scavenge({"state":"extracted", "field_mission":ids[1]}, rid)
		_check(Game.pending_field_id() == ids[0], "cannot skip the first mission")
		for id in ids:
			Game.bank_scavenge({"state":"dead", "field_mission":id}, rid)
			_check(Game.pending_field_id() == id, "a failed outing keeps the mission open")
			Game.bank_scavenge({"state":"extracted", "field_mission":id, "survivor":Game.field_mission(id).chapter == 1}, rid)
			Game.bank_scavenge({"state":"extracted", "field_mission":id}, rid)
			_check(Game.cores() == cores + int(id == ids[1]), "one core per pair, no duplicate for replay")
		_check(Game.adopt_save(Game.save_text()) and Game.current_region() == "", "route survives reload")
	_check(Game.cores() == 8 and Game.save.departure_pending, "finish with lift-off after sixteen missions")



const TYPE_CYCLE := ["alkali", "alkaline", "transition", "metalloid", "carbon", "halogen", "noble", "radioactive"]


## Scavenge runs (scripts/scavenge): generated maps are connected, shots stop at walls, kills drop
## cells, creatures fight back, and only extraction keeps the whole haul.
func _check_scavenge() -> void:
	var cfg: Dictionary = Game.scavenge
	var escort := ScavengeSim.new(cfg, 42, "transition")
	escort.companion = {"model":"Li", "type":"alkali"}
	escort.companion_at = escort.pos
	escort.enemies.clear()
	var foe := escort._spawn("crawler", escort.pos + escort.forward() * 1.5, true)
	var health := float(foe["hp"])
	escort.static_impact = func(_start, _dir, _limit): return 0.0
	escort._update_companion(0.02)
	_check(foe["hp"] == health, "a companion cannot shoot through cover")
	escort.static_impact = Callable()
	escort._update_companion(1.2)
	_check(foe["hp"] < health and escort.events.any(func(ev):
		return ev["type"] == "companion_shot" and ev["kind"] == "crawler" and not ev["downed"] and not ev["shielded"]),
		"the companion reports the enemy it hit")
	_check(escort.companion_xp == 0, "a nonlethal attack does not award defeat XP")
	escort.events.clear()
	foe["shield"] = 12.0
	escort._update_companion(1.2)
	_check(escort.events.any(func(ev): return ev["type"] == "companion_shot" and ev["shielded"]), "partner feedback identifies shield hits")
	escort.events.clear()
	foe["shield"] = 0.0
	foe["hp"] = 1.0
	escort._update_companion(1.2)
	_check(escort.events.any(func(ev): return ev["type"] == "companion_shot" and ev["downed"])
		and escort.events.any(func(ev): return ev["type"] == "kill" and ev["companion"]), "the partner gets credit for a finishing shot")
	_check(escort.companion_xp == Game.enemies.crawler.xp, "automatic attacks earn the same XP as directed attacks")
	for room in escort.level.rooms:
		escort.pos = escort.level.center_of(room.get_center())
		var flank := escort.companion_flank()
		if flank.is_finite() and (flank - escort.pos).dot(escort.forward().orthogonal()) > 0.0:
			break
	escort.companion_at = escort.pos
	for tick in 60:
		escort._update_companion(1.0 / 60.0)
	var offset := escort.companion_at - escort.pos
	_check(offset.dot(escort.forward()) > 2.2 and offset.dot(escort.forward().orthogonal()) > 1.4,
		"the equipped companion leads in view on the left, clear of center")
	_check(escort._clear_path(escort.pos, escort.companion_at, 0.25), "the companion takes a clear shoulder")
	var old_pos := escort.companion_at
	escort.yaw += PI
	escort._update_companion(1.0 / 60.0)
	_check(escort.companion_at.distance_to(old_pos) < 0.25, "turning around never teleports the companion")
	escort.mission = cfg["campaign_missions"][4]
	escort.mission_id = "nw2"
	escort.pos = escort.exit_pos()
	escort._update_extraction(0.02)
	_check(escort.state == "playing" and not escort.extracting, "the beacon waits for the field objective")
	escort.cells = int(escort.mission["target"])
	escort._update_extraction(0.02)
	_check(escort.state == "extracted", "meeting the courier objective enables pickup")
	var maps_ok := true
	var pack_spacing_ok := true
	var relays_ok := true
	for seed_value in range(1, 41) + [84, 136]:
		var province: String = Game.regions[seed_value % Game.regions.size()]["type"]
		var s = ScavengeSim.new(cfg, seed_value, province, 0)
		var lv = s.level
		var occupied := {lv.exit: true}
		for pickup in lv.pickups:
			occupied[pickup.cell] = true
		for pack in lv.packs:
			for cell in pack.cells:
				pack_spacing_ok = pack_spacing_ok and not occupied.has(cell) and lv.rooms[pack.room].has_point(cell)
				occupied[cell] = true
		var dist: PackedInt32Array = lv.distances(lv.start)
		var reachable: bool = lv.rooms.all(func(r: Rect2i): return dist[r.get_center().y * lv.size + r.get_center().x] >= 0)
		var spread: int = dist[lv.exit.y * lv.size + lv.exit.x]
		if s.relays.size() == 2:
			var first: Vector2i = lv.cell_at(s.relays[0])
			var second: Vector2i = lv.cell_at(s.relays[1])
			var leg: int = lv.distances(first)[second.y * lv.size + second.x]
			relays_ok = relays_ok and dist[first.y * lv.size + first.x] > 0 and leg > 0 \
				and first != lv.exit and second != lv.exit and second != lv.start \
				and s.relay_seconds > leg * lv.cell_size / float(cfg["player"]["speed"])
		else:
			relays_ok = false
		var placed: bool = s.pickups.all(func(p): return lv.is_open(lv.cell_at(p["pos"]))) and s.enemies.all(func(e): return lv.is_open(lv.cell_at(e["pos"])))
		if lv.rooms.size() < 5 or not reachable or spread < 12 or not placed or s.enemies.is_empty():
			print("    seed %d: %d rooms, reachable %s, exit %d steps away, placed %s" % [seed_value, lv.rooms.size(), reachable, spread, placed])
			maps_ok = false
	_check(maps_ok, "42 scavenge maps across all provinces have connected rooms, an open route around the lander, and a distant exit")
	_check(pack_spacing_ok, "room packs start clear of each other, supply cases and the beacon on all 42 maps")
	_check(relays_ok, "both relays are reachable on all 42 maps, with time to cross their actual walking route")
	_check_attack_relays(cfg)
	_check_field_calls(cfg)
	_check_ridge_rescue(cfg)
	_check_scavenge_placement(cfg)
	_check_fieldwork(cfg)
	_check_reinforcements(cfg)

	# Consecutive array indices across a row boundary are not adjacent cells.
	var edges := ScavengeSim.Level.new()
	edges.size = 3
	edges.grid = PackedByteArray([0, 0, 1, 1, 1, 1, 0, 0, 0])
	edges.lander_cells[Vector2i(1, 1)] = true
	_check(edges.distances(Vector2i(2, 0)) == PackedInt32Array([-1, -1, 0, -1, -1, 1, -1, -1, -1]),
		"pursuit cannot wrap across row ends or pass through the lander")

	var apron = ScavengeSim.new(cfg, 7)
	apron.level.grid.fill(1)
	var ship: Vector2 = apron.level.lander_at
	var from := ship - Vector2(4, 0)
	var to := ship + Vector2(4, 0)
	var charge := {"pos": from, "charge_dir": Vector2.RIGHT, "charge_left": 8.0, "radius": 0.5}
	_check(not apron._clear_path(from, to, 0.4) and apron.charge_distance(charge) < 4.0,
		"the lander blocks movement and charge previews even on completely open ground")
	_check(apron._clear_path(from + Vector2.DOWN * 4, to + Vector2.DOWN * 4, 0.4),
		"a creature can pass the same lander on its open apron")

	var corner := ScavengeSim.new(cfg, 7431, "metalloid", 4, "", false, cfg.campaign_missions[9])
	corner.pos = Vector2(50.00041, 28.97965)
	corner.yaw = -0.275625
	var clear_hull := true
	for frame in 15:
		corner._walk(1.0 / 30.0, Vector2.DOWN)
		clear_hull = clear_hull and not corner._blocked(corner.pos, float(cfg.player.radius))
	_check(clear_hull and corner.pos.x > 51.0, "a glancing walk follows the diagonal hull past its corner on chapter 10 seed 7431")

	var s = ScavengeSim.new(cfg, 7, "alkali", 0)
	s.companion = {"type": "transition"}
	s.enemies.clear()
	var f: Vector2 = s.forward()
	var wall: float = s.level.ray_to_wall(s.pos, f, 40.0)
	var near: Dictionary = s._spawn("crawler", s.pos + f * minf(2.5, wall - 0.5), true)
	var far: Dictionary = s._spawn("crawler", s.pos + f * (wall + 1.5), true)
	s.pitch = atan2(s.level.floor_height(near["pos"]) + 0.62 - s.eye_position().y, s.pos.distance_to(near["pos"]))
	s.command_attack()
	s._land_cast()
	_check(near["hp"] < near["max_hp"] and far["hp"] == far["max_hp"], "a shot hits the creature in front and not one behind a wall")
	_check(not s.command_attack(), "the companion needs a moment between attacks")
	_check_scavenge_aim(cfg)
	_check_companion_attacks(cfg)
	_check_arc_pistol(cfg)
	_check_ember_bloom(cfg)
	s.enemies.erase(far)
	for i in 20:
		s.attack_cooldown = 0.0
		s.command_attack()
		s._land_cast()
	_check(s.kills == 1 and s.enemies.is_empty() and s.pickups.any(func(p): return p["kind"] == "cell"), "a defeated creature drops reactor cells")
	var drop: Dictionary = s.pickups.filter(func(p): return p["kind"] == "cell")[0]
	s.pos = drop["pos"]
	s.step(0.05, Vector2.ZERO)
	_check(s.cells == int(cfg["kinds"]["crawler"]["cells"]), "walking over dropped cells collects them")

	var start: Vector2 = s.pos
	for i in 200:
		s.step(0.05, Vector2(0, 1))
	_check(s.level.is_open(s.level.cell_at(s.pos)) and s.pos != start, "walking into a wall stops at it")

	var biter: Dictionary = s._spawn("brute", s.pos + Vector2(0.6, 0), true)
	biter["cooldown"] = 0.0
	var hp_before: float = s.hp
	s.step(0.05, Vector2.ZERO)
	_check(s.hp == hp_before and biter["windup"] > 0.0, "a creature winds up before it strikes")
	for i in 10:
		s.step(0.05, Vector2.ZERO)
	_check(s.hp < hp_before, "a creature in reach hurts the survivor")
	var dodger = ScavengeSim.new(cfg, 7, "alkali", 0)
	dodger.enemies.clear()
	var lunge: Dictionary = dodger._spawn("brute", dodger.pos + dodger.forward() * 1.2, true)
	lunge["cooldown"] = 0.0
	dodger.step(0.05, Vector2.ZERO)
	for i in 10:
		dodger.step(0.05, Vector2(0, -1))
	_check(dodger.hp == dodger.max_hp, "stepping back during a wind-up dodges the blow")
	var spitter = ScavengeSim.new(cfg, 7, "alkali", 0)
	spitter.enemies.clear()
	var wall_s: float = spitter.level.ray_to_wall(spitter.pos, spitter.forward(), 40.0)
	var gob: Dictionary = spitter._spawn("crawler", spitter.pos + spitter.forward() * minf(6.0, wall_s - 0.5), true)
	gob["spit_timer"] = 0.0
	for i in 40:
		spitter.step(0.05, Vector2.ZERO)
	_check(spitter.hp < spitter.max_hp, "crawlers spit at the survivor from a distance")
	s.hp = 1.0
	biter["cooldown"] = 0.0
	for i in 20:
		s.step(0.05, Vector2.ZERO)
	s.cells = 10
	_check(s.state == "dead" and s.result()["kept"] == floori(10 * float(cfg["death_keep"])), "falling ends the run and keeps only a share of the cells")

	var guarded = ScavengeSim.new(cfg, 7, "alkali", 0)
	_check(guarded.enemies.any(func(e): return e["guardian"] and e["pos"].distance_to(guarded.exit_pos()) < 2.0), "a guardian waits at the beacon")
	var x = ScavengeSim.new(cfg, 7, "alkali", 0)
	x.enemies.clear()
	x.cells = 10
	x.pos = x.exit_pos()
	var waves_seen := 0
	for i in ceili(float(cfg["extract_seconds"]) / 0.05) + 1:
		x.enemies.clear()
		x.step(0.05, Vector2.ZERO)
		waves_seen += x.events.filter(func(ev): return ev["type"] == "wave").size()
	_check(x.state == "extracted" and x.result()["kept"] == 10, "holding the beacon through the uplink extracts with every cell")
	_check(waves_seen == (cfg["extraction"]["waves"] as Array).size(), "every extraction wave attacks during the uplink")

	var walker := ScavengeSim.new(cfg, 7, "alkali", 0)
	walker.enemies.clear()
	walker.yaw = 0.0
	# An isolated open strip gives a straight walk and a known wall to lean on.
	walker.level.grid.fill(0)
	walker.level.exit = Vector2i(29, 29)
	for col in range(1, 6):
		walker.level.grid[walker.level.size + col] = 1
	walker.pos = walker.level.center_of(Vector2i(2, 1))
	var speed := float(cfg["player"]["speed"])
	walker.step(1.0 / 60.0, Vector2(0, 1))
	_check(walker.velocity.x > 0.0 and walker.velocity.x < speed, "walking accelerates from rest")
	for i in 12:
		walker.step(1.0 / 60.0, Vector2(0, 1))
	_check(is_equal_approx(walker.velocity.length(), speed), "walking reaches full speed promptly")
	var release := walker.pos
	for i in 10:
		walker.step(1.0 / 60.0, Vector2.ZERO)
	_check(walker.velocity == Vector2.ZERO and walker.pos.distance_to(release) < 0.25, "releasing movement brakes to a stop within a quarter meter")
	walker.pos = Vector2(5.0, 3.697)
	walker.step(1.0 / 60.0, Vector2(1, 1))
	_check(walker.walk_delta.x > 0.0 and is_zero_approx(walker.walk_delta.y) and walker.velocity.y == 0.0,
		"diagonal movement slides along a wall without retaining blocked velocity")

	# These pursuits used to oscillate against a canyon wall or the tip of the ship.
	for chase in [[0, "noble", Vector2(33, 49), 0.9], [33, "alkaline", Vector2(35, 29), -0.9]]:
		var pursuit := ScavengeSim.new(cfg, chase[0], chase[1])
		pursuit.enemies.clear()
		var skitter := pursuit._spawn("skitter", chase[2], true)
		skitter["flank"] = chase[3]
		for tick in 1200:
			pursuit._update_enemies(1.0 / 30.0)
			if skitter["windup"] > 0.0:
				break
		_check(skitter["windup"] > 0.0, "a skitter flanks around cover and reaches the survivor on map %d" % chase[0])

	_check_scavenge_combat(cfg)
	_check_scavenge_rules(cfg)

	var tough = ScavengeSim.new(cfg, 7, "alkali", 3)
	_check(tough.enemies[0]["max_hp"] > ScavengeSim.new(cfg, 7, "alkali", 0).enemies[0]["max_hp"], "regions taken on later have tougher creatures")
	var haul := func(run) -> int:
		var total := 0
		for p in run.pickups:
			if p["kind"] == "cache":
				total += int(p["amount"])
		for e in run.enemies:
			total += int(e["cells"])
		return total
	var rich = ScavengeSim.new(cfg, 7, "alkali", 7)
	_check(haul.call(rich) > haul.call(ScavengeSim.new(cfg, 7, "alkali", 0)), "regions taken on later hold more reactor cells")

	_check_scavenge_xp(cfg)
	_check_field_duo(cfg)
	Game.new_game(["A", "B", "C"])
	var stake := 0
	Game.bank_scavenge(x.result())
	Game.bank_scavenge({"kept": 2})
	var copy = JSON.parse_string(Game.save_text())
	Game.save = copy
	Game._normalize()
	_check(Game.cells() == stake + 12 and typeof(Game.save["cells"]) == TYPE_INT and int(Game.save["scavenges"]) == 2, "banked cells add up and survive a save round trip")


func _check_field_calls(cfg: Dictionary) -> void:
	var sim := ScavengeSim.new(cfg, 42, "transition")
	sim.enemies.clear()
	sim.step(0.02, Vector2.ZERO)
	_check(sim.calls_used == 0, "a run without a partner cannot trigger a call")
	for element: String in Game.type_order:
		_check(ScavengeSim.FIELD_SKILLS.has(ScavengeSim.field_skill(element)), element + " has a field skill")
	sim.companion = {"type":"carbon"}
	sim.companion_at = sim.pos
	sim.dash_ready = 1.5
	sim._update_call(1.0, Vector2.UP)
	_check(sim.calls_used == 0, "a short step back does not waste Rush")
	sim._update_call(1.3, Vector2.DOWN)
	sim._update_call(0.1, Vector2.DOWN)
	_check(sim.active_skill == "Rush" and sim.calls_used == 1 and sim.dash_ready == 0.0, "running refreshes the dash once")
	sim._update_call(7.0)
	sim._update_call(1.5, Vector2.DOWN)
	_check(sim.active_skill == "" and sim.calls_used == 1, "continuous running respects the cooldown")
	sim._update_call(11.0)
	sim.companion.type = "alkaline"
	var hp_before := sim.hp
	sim._hurt(10.0, sim.pos)
	_check(sim.calls_used == 2 and sim.hp == hp_before - 4.0, "Guard protects against the first hit")
	sim._update_call(18.0)
	sim.companion.type = "halogen"
	sim.hp = 90.0
	sim._update_call(1.0)
	_check(sim.calls_used == 2, "Mend waits for a meaningful injury")
	sim.hp = 50.0
	sim._update_call(1.0)
	sim._update_call(6.5)
	_check(sim.hp == 74.0, "Mend heals for at most six seconds across a long frame")
	sim.hp = sim.max_hp
	sim._update_call(18.0)
	sim.companion.type = "noble"
	var enemy := sim._spawn("crawler", sim.pos + sim.forward() * 3.0, true)
	enemy.cooldown = 1.0
	var before := sim.time
	sim.step(0.04, Vector2.ZERO)
	_check(is_equal_approx(enemy.cooldown, 0.98) and is_equal_approx(sim.time - before, 0.04), "Stillness slows hostiles while the mission clock runs normally")


func _check_ridge_rescue(cfg: Dictionary) -> void:
	var before := Game.save
	Game.new_game(["A", "B", "C"])
	_check(Game.ridge_region().is_empty() and ScavengeSim.new(cfg, 7).rescue == ScavengeSim.Rescue.ABSENT,
		"the ridge is quiet before the first region")
	Game.choose_region("nw")
	_check(Game.ridge_waiting("nw") and not Game.ridge_waiting("n"), "the lamp is in the opening region")
	Game.adopt_save(Game.save_text())
	_check(Game.ridge_waiting("nw"), "the signal survives a reload")

	var sites_ok := true
	for seed_value in [3, 7, 20, 52, 87, 99, 136, 174]:
		var run := ScavengeSim.new(cfg, seed_value, "transition", 0, "", true)
		var lv := run.level
		var roof := lv.ridge_pod
		var approach := roof + roof.direction_to(run.pos) * 2.3
		var index := lv._index(lv.cell_at(approach))
		var from := lv.distances(lv.start)
		var onward := lv.distances(lv.exit)
		var radio := lv._index(lv.cell_at(run.radio_at))
		sites_ok = sites_ok and from[radio] > 0 and onward[radio] > 2 and lv.footprint_open(run.radio_at, 0.5)
		sites_ok = sites_ok and run.pod_guards_left() == 3 and roof.distance_to(run.pos) >= 16.0
		for enemy: Dictionary in run.enemies:
			if enemy.get("pod_guard", false):
				sites_ok = sites_ok and from[lv._index(lv.cell_at(enemy["pos"]))] >= 0 and not run._blocked(enemy["pos"], enemy["radius"])
		sites_ok = sites_ok and lv.line_of_sight(run.pos, roof) and lv.line_of_sight(roof, lv.lander_at) \
			and lv.floor_height(roof) - lv.floor_height(lv.lander_at) > 0.8 and not lv.footprint_open(roof, 0.25) \
			and from[index] > 0 and onward[index] > 0 and from[index] + onward[index] >= from[lv._index(lv.exit)] + 4
	_check(sites_ok, "the uphill pod and all three guards occupy a reachable detour across different canyon layouts")

	var sim := ScavengeSim.new(cfg, 87, "transition", 0, "Ti", true)
	var guardian: Dictionary = sim.enemies.filter(func(e): return e["guardian"]).front()
	sim.enemies = sim.enemies.filter(func(e): return e.get("pod_guard", false))
	sim.rescue_mission = true
	sim.pos = sim.exit_pos()
	sim.step(0.04, Vector2.ZERO)
	_check(not sim.extracting, "taking the rescue mission reserves extraction for both travelers")
	sim.pos = sim.level.ridge_pod + sim.level.ridge_pod.direction_to(sim.start_pos()) * 2.4
	sim.step(0.04, Vector2.ZERO)
	_check(sim.rescue == ScavengeSim.Rescue.WAVE and sim.surveyor_lift > 1.0, "the surveyor greets the player from the roof")
	for frame in 60:
		sim._update_survivor(0.04)
	_check(sim.rescue == ScavengeSim.Rescue.WAVE and sim.pod_guards_left() == 3, "rushing to the capsule cannot bypass its defenders")
	for guard: Dictionary in sim.enemies.duplicate():
		sim._kill(guard)
	for frame in 55:
		sim.step(0.04, Vector2.ZERO)
	_check(sim.rescue == ScavengeSim.Rescue.FOLLOW and is_zero_approx(sim.surveyor_lift), "approaching the pod brings the surveyor down onto the trail")
	sim.wild["calmed"] = true
	sim.pos = sim.exit_pos() + Vector2(1.1, 0)
	sim.extract_progress = float(cfg["extract_seconds"]) - 0.01
	sim.step(0.04, Vector2.ZERO)
	_check(not sim.extracting and not sim.result()["survivor"], "reaching the exit cannot bypass the radio")
	# An open room allows the surveyor to step out of the bore even when the player stands still.
	for room in sim.level.rooms:
		var center := sim.level.center_of(room.get_center())
		if center.distance_to(sim.radio_at) < 7.0 or center.distance_to(sim.exit_pos()) < 8.0:
			continue
		if sim._clear_path(center + Vector2.RIGHT, center - Vector2(2.6, 1.3), 0.24):
			sim.pos = center
			sim.yaw = 0
			sim.surveyor_at = center + Vector2.RIGHT
			break
	for frame in 110:
		sim._update_survivor(0.04)
	_check((sim.surveyor_at - sim.pos).dot(sim.forward()) < -1.0 and sim.surveyor_at.distance_to(sim.pos) > 1.6,
		"the escort clears the firing lane and keeps a rear-quarter position")
	sim.pos = sim.radio_at + Vector2.RIGHT
	for frame in 1000:
		if sim.rescue == ScavengeSim.Rescue.TRANSMIT:
			break
		sim._update_survivor(0.04)
	_check(sim.rescue == ScavengeSim.Rescue.TRANSMIT and sim.enemies.size() >= 4, "the surveyor reaches the radio and the call brings interceptors")
	sim.companion = {"type":"alkali"}
	sim.enemies.front()["pos"] = sim.radio_at
	sim._update_survivor(0.5)
	_check(sim.radio_contested and sim.radio_progress == 0.0, "hostiles at the radio interrupt the transmission")
	sim.enemies.clear()
	sim.pos = sim.radio_at + Vector2.RIGHT * 8.0
	sim._update_survivor(0.5)
	_check(sim.radio_progress == 0.0, "leaving radio range cannot advance the rescue")
	sim.pos = sim.radio_at + Vector2.RIGHT
	sim._update_survivor(0.5)
	_check(sim.radio_progress == 0.75, "a companion boosts the radio only while it is safe and in range")
	for frame in 240:
		sim._update_survivor(0.04)
	_check(sim.rescue == ScavengeSim.Rescue.EVACUATE, "covering the radio sends the pickup coordinates")
	sim.pos = sim.exit_pos() + Vector2(1.1, 0)
	for frame in 1000:
		sim._update_survivor(0.04)
	sim.abandon()
	Game.bank_scavenge(sim.result(), "nw")
	sim.state = "dead"
	Game.bank_scavenge(sim.result(), "nw")
	_check(Game.ridge_waiting("nw"), "neither abandoning nor dying banks the surveyor")
	sim.state = "playing"
	sim.enemies.append(guardian)
	sim.extract_progress = 0.0
	sim._update_extraction(0.04)
	var runners := sim.enemies.filter(func(e): return e.get("station", -1) == ScavengeSim.Rescue.EVACUATE)
	_check(sim.extracting and guardian["awake"] and runners.size() == 1, "the guardian engages and a wave runner heads for the landing zone")
	sim.extract_progress = float(cfg["extract_seconds"]) - float(cfg["rescue"]["boarding_seconds"]) - 0.01
	sim._update_extraction(0.04)
	var held := sim.extract_progress
	sim._update_extraction(0.4)
	_check(sim.boarding == ScavengeSim.Boarding.GUARDIAN and sim.extract_progress == held and not sim.result()["survivor"], "the living guardian holds up boarding")
	sim._kill(guardian)
	runners[0]["pos"] = sim.exit_pos() + Vector2.RIGHT * 2.0
	sim._update_extraction(0.4)
	_check(sim.boarding == ScavengeSim.Boarding.PERIMETER and sim.extract_progress == held, "a hostile occupying the landing zone keeps the ship away")
	sim._kill(runners[0])
	sim._update_extraction(0.4)
	_check(sim.boarding == ScavengeSim.Boarding.CLEAR and sim.extract_progress > held, "clearing the landing zone resumes boarding")
	sim.extract_progress = float(cfg["extract_seconds"]) - 0.01
	sim.step(0.04, Vector2.ZERO)
	var res := sim.result()
	Game.bank_scavenge(res, "n")
	_check(res["survivor"] and Game.ridge_waiting("nw"), "the surveyor can navigate to extraction and belongs to their own region")
	Game.bank_scavenge(res, "nw")
	Game.mark_camp_seen()
	Game.adopt_save(Game.save_text())
	_check(Game.save.get("survivor_home", false) and not Game.ridge_waiting("nw") and Game.save.get("camp_seen") == 2 \
		and Game.pending_find().get("model") == "Ti", "the shelter survives reloading and a creature can come home on the same trip")
	Game.save = before


## Everything put on a field can be reached and used. The beacon post, the lander, the pod and the
## walls are solid: nothing may lie inside them or out of reach of every spot the survivor can stand on.
func _check_scavenge_placement(cfg: Dictionary) -> void:
	# Chapter 5 on seed 2077 rolled a medical case onto the beacon's own cell. The post stops the
	# survivor 1.05 m from its center and a case is picked up within 0.9 m, so nobody could take it.
	var cold := ScavengeSim.new(cfg, 2077, "alkaline", 2, "", false, cfg["campaign_missions"][4])
	var beacon := cold.exit_pos()
	var radius := float(cfg["player"]["radius"])
	var kit: Dictionary = {}
	for p: Dictionary in cold.pickups:
		if p["kind"] == "medkit" and (kit.is_empty() or beacon.distance_to(p["pos"]) < beacon.distance_to(kit["pos"])):
			kit = p
	# Walk at it from the neighboring cell that lies farthest from the post.
	var from := Vector2.INF
	for side: Vector2 in [Vector2.LEFT, Vector2.RIGHT, Vector2.UP, Vector2.DOWN]:
		var at: Vector2 = kit["pos"] + side * cold.level.cell_size
		if cold._blocked(at, radius) or at.distance_to(beacon) < ScavengeSim.BEACON_RADIUS + radius:
			continue
		if not from.is_finite() or at.distance_to(beacon) > from.distance_to(beacon):
			from = at
	cold.enemies.clear()
	cold.hp = 1.0
	cold.pos = from
	cold.yaw = from.angle_to_point(kit["pos"])
	for tick in 90:
		if not cold.pickups.has(kit):
			break
		cold.step(1.0 / 60.0, Vector2(0, 1))
	_check(cold.hp > 1.0 and not cold.pickups.has(kit), "walking to the medical case nearest the beacon on chapter 5's seed 2077 picks it up")

	# The same holds for every chapter on the playthrough's seeds along both routes and on a seed
	# that used to roll a pickup under the beacon, and for ordinary runs in every region.
	var route := ["transition", "alkali", "alkaline", "metalloid", "carbon", "halogen", "radioactive", "noble"]
	var rolled := [32, 55, 70, 141, 144, 166, 193, 214, 225, 270, 323, 342, 382, 7366, 7508, 7629]
	var fields := []
	for chapter in range(1, 17):
		var story: Dictionary = cfg["campaign_missions"][chapter - 1]
		# Two chapters to a region, and each region further along the route is a tier tougher.
		var tier := (chapter - 1) / 2
		var runs := [[2012 + chapter * 13, route[tier]], [2055 + chapter * 13, route[tier]],
			[7301 + chapter * 13, route[7 - tier]], [7344 + chapter * 13, route[7 - tier]],
			[rolled[chapter - 1], TYPE_CYCLE[chapter % 8]]]
		for n in runs.size():
			fields.append(["chapter %d, seed %d, %s" % [chapter, runs[n][0], runs[n][1]],
				ScavengeSim.new(cfg, runs[n][0], runs[n][1], tier, "Li" if n % 2 == 1 else "", story["goal"] == "surveyor", story)])
	var plain := [34, 60, 69, 86, 96, 116, 134, 157]
	for i in TYPE_CYCLE.size():
		# Alone, with a wild creature, and with the pod waiting on the ridge.
		fields.append(["ordinary run, seed %d, %s" % [plain[i], TYPE_CYCLE[i]],
			ScavengeSim.new(cfg, plain[i], TYPE_CYCLE[i], [0, 3, 7][i % 3], "Li" if i % 2 == 1 else "", i % 4 >= 2)])
		if i % 2 == 0:
			# With the rescue still to discover, which lays out the campaign's larger field.
			fields.append(["rescue to discover, seed %d, %s" % [rolled[i], TYPE_CYCLE[i]],
				ScavengeSim.new(cfg, rolled[i], TYPE_CYCLE[i], 0, "Li" if i % 4 == 0 else "", true, cfg["campaign_missions"][0], true)])
	var faults := PackedStringArray()
	for field: Array in fields:
		for fault: String in _placement_faults(field[1]):
			faults.append("%s: %s" % [field[0], fault])
	for fault: String in faults:
		print("    " + fault)
	_check(faults.is_empty(), "everything placed on %d campaign and ordinary fields can be reached and used" % fields.size())


## What the survivor could not reach or use on this field, one line per fault.
func _placement_faults(run: ScavengeSim) -> PackedStringArray:
	var faults := PackedStringArray()
	var lv := run.level
	var walk: PackedInt32Array = lv.distances(lv.start)
	var beacon := run.exit_pos()
	# [what, where, reach, use]: within `reach` of it the survivor needs a spot to stand on. A reach
	# of 0 is equipment that only has to be clear of everything solid.
	var things := []
	for p: Dictionary in run.pickups:
		things.append([p["kind"], p["pos"], 0.9, ""])
	for pad: Vector2 in run.relays:
		things.append(["relay pad", pad, float(run.cfg["relays"]["radius"]), ""])
	if run.relays.size() != 2:
		faults.append("%d relay pads" % run.relays.size())
	if not run.wild.is_empty():
		things.append(["wild creature", run.wild["pos"], float(run.cfg["discovery"]["calm_radius"]), ""])
	if run.radio_at.is_finite():
		things.append(["field radio", run.radio_at, 0.6, ""])
	var stations = run.fieldwork
	if stations == null and not run.optional_rescue.is_empty():
		# A rescue found on an ordinary run lays out its route once the surveyor joins.
		stations = ScavengeSim.Fieldwork.new(lv, run.optional_rescue["fieldwork"])
	if stations != null:
		for i in stations.steps.size():
			var step: Dictionary = stations.steps[i]
			var action := String(step["action"])
			var site: Vector2 = stations.sites[i]
			var name := String(step["site"])
			var reused: bool = step.get("reuse_site", false) and i > 0 and site == stations.sites[i - 1]
			if site == beacon or (stations.sites.find(site) != i and not reused):
				faults.append("%s shares its spot with the beacon or an earlier station" % name)
			for pad: Vector2 in run.relays:
				if site.distance_to(pad) < 3.6:
					faults.append("%s is on a bond pad" % name)
			if action == "intercept":
				if stations.patrols[i].size() < 2:
					faults.append(name + " has no patrol")
				for point: Vector2 in stations.patrols[i]:
					things.append([name + " drop", point, 1.8, "sight"])
			if action == "sequence":
				things.append([name + " firing position", stations.readers[i][0], 0.0, ""])
			if action == "isolate":
				# Its three fuses are shot out from a distance; anywhere within 6 m will do.
				things.append([name, site, 0.0, ""])
				for point: Vector2 in stations.readers[i]:
					things.append([name + " fuse", point, 6.0, "shot"])
			else:
				# Worked from near the site's center, in sight of it.
				things.append([name, site, 6.0 if action == "transmit" else (4.0 if action == "align" else 2.2), "sight"])
			if action == "recover":
				if stations.readers[i][0] == stations.readers[i][1]:
					faults.append(name + " shares both search sites")
				for point: Vector2 in stations.readers[i]:
					things.append([name + " cache", point, 1.8, "sight"])
			if action == "decode":
				for point: Vector2 in stations.readers[i]:
					things.append([name + " strip", point, 0.0, ""])
			if step.get("timed_link", false) and i > 0:
				# The link holds within 3 m of the station and restarts within 2.4 m of the one before.
				things.append([name + " link", site, 3.0, ""])
				things.append([name + " link restart", stations.sites[i - 1], 2.4, ""])
	for thing: Array in things:
		var at: Vector2 = thing[1]
		if run._blocked(at, 0.0) or at.distance_to(beacon) < ScavengeSim.BEACON_RADIUS:
			faults.append("%s at %s is inside something solid" % [thing[0], at])
		elif thing[2] > 0.0 and not _placement_spot(run, walk, at, thing[2], thing[3]):
			faults.append("%s at %s has no standing spot within %.1f m" % [thing[0], at, thing[2]])
	# The post and the pod are solid themselves and are used from beside them: the uplink starts
	# within extract_radius, and the surveyor joins from 3 m of the pod, in sight of its roof.
	if not _placement_spot(run, walk, beacon, float(run.cfg["extract_radius"])):
		faults.append("beacon at %s has no standing spot beside it" % [beacon])
	if lv.ridge_pod.is_finite() and not _placement_spot(run, walk, run.surveyor_at, 2.7, "sight"):
		faults.append("pod at %s has no standing spot in sight of its roof" % [lv.ridge_pod])
	return faults


## Whether the survivor has a spot to stand on within `reach` of `at`: clear of walls, the lander,
## the pod and the beacon post, and a straight walk from the center of a cell the crash site connects
## to. With "sight" the spot also sees `at`; with "shot" it has a clear shot at a fuse hung there.
func _placement_spot(run: ScavengeSim, walk: PackedInt32Array, at: Vector2, reach: float, use := "") -> bool:
	var lv := run.level
	var radius := float(run.cfg["player"]["radius"])
	var beacon := run.exit_pos()
	# Nearest first: rings of a half-meter lattice around the thing itself.
	for ring in floori(reach / 0.5) + 1:
		for dy in range(-ring, ring + 1):
			for dx in range(-ring, ring + 1, 1 if absi(dy) == ring else maxi(1, 2 * ring)):
				var spot := at + Vector2(dx, dy) * 0.5
				if spot.distance_to(at) > reach - 0.02 or run._blocked(spot, radius) or spot.distance_to(beacon) < ScavengeSim.BEACON_RADIUS + radius:
					continue
				# The exit cell's own center is the post, so spots in its corners have no center to walk from.
				var cell := lv.cell_at(spot)
				if cell == lv.exit or walk[lv._index(cell)] < 0 or not run._clear_path(lv.center_of(cell), spot, radius):
					continue
				if use == "sight" and not lv.line_of_sight(spot, at):
					continue
				if use == "shot":
					# A fuse hangs 1.45 m up and a round has to pass within 0.34 m of it (Fieldwork.hit_fuse).
					var eye := lv.on_floor(spot, ScavengeSim.EYE_HEIGHT)
					var aim := lv.on_floor(at, 1.45) - eye
					var along := aim.length()
					if absf(asin(aim.y / along)) > ScavengeSim.MAX_PITCH or float(run._static_stop(eye, aim / along)["distance"]) + 0.34 < along:
						continue
				return true
	return false


## Field stations (scripts/scavenge/fieldwork.gd) are worked from the equipment itself: a decode
## reads all three strips from anywhere within reach of its crate, not only beside the lit strip.
## A jammed transmit says so only while hostiles are actually beside it.
func _check_fieldwork(cfg: Dictionary) -> void:
	# Chapter 3 opens with a decode. Use a field where its crate has open ground on every side.
	var story: Dictionary = cfg["campaign_missions"][2]
	var far_side := Vector2(0, -2.0)
	var out_of_reach := Vector2(0, -2.3)
	var seed_value := 0
	for candidate in range(1, 40):
		var field := ScavengeSim.new(cfg, candidate, "transition", 0, "", false, story)
		var at: Vector2 = field.fieldwork.sites[0]
		var points: PackedVector2Array = field.fieldwork.readers[0]
		if points[0] != at and points[1] != at and points[2] != at and not field._blocked(at + out_of_reach, 0.3) \
				and not field._blocked(at + Vector2(2.0, 0), 0.3) and field.level.line_of_sight(at + out_of_reach, at):
			seed_value = candidate
			break
	_check(seed_value > 0, "a decode station with open ground on every side exists to test against")
	var fresh := ScavengeSim.new(cfg, seed_value, "transition", 0, "", false, story)
	var crate: Vector2 = fresh.fieldwork.sites[0]
	var strips: PackedVector2Array = fresh.fieldwork.readers[0]
	# Stands at `spot`, or follows the marked strip when it is null, until the station is done.
	var scan := func(spot) -> Dictionary:
		var run := ScavengeSim.new(cfg, seed_value, "transition", 0, "", false, story)
		run.enemies.clear()
		var read := 0
		var done := 0
		while run.fieldwork.index == 0 and run.time < 16.0:
			run.pos = spot if spot is Vector2 else run.fieldwork.station()
			run.step(1.0 / 30.0, Vector2.ZERO)
			for ev: Dictionary in run.events:
				read += int(ev["type"] == "scan_strip")
				done += int(ev["type"] == "station_done")
		return {"complete": done == 1 and read == 2 and run.time < 4.7, "work": run.fieldwork.work, "entered": run.fieldwork.entered}
	_check(scan.call(crate)["complete"], "a decode reads all three strips from the equipment itself")
	_check(scan.call(crate + far_side)["complete"], "a decode progresses anywhere within reach of its crate, also on the side away from the lit strip")
	_check(scan.call(strips[0])["complete"] and scan.call(strips[1])["complete"] and scan.call(strips[2])["complete"] and scan.call(null)["complete"],
		"standing at any strip, or following the marked one, still completes the decode")
	var outside: Dictionary = scan.call(crate + out_of_reach)
	_check(outside["work"] == 0.0 and not outside["entered"], "a decode does not progress from beyond the reach of its crate")
	var marker := ScavengeSim.new(cfg, seed_value, "transition", 0, "", false, story)
	marker.enemies.clear()
	marker.pos = crate
	var marked := true
	for strip in 3:
		for tick in 22:
			marker.step(1.0 / 30.0, Vector2.ZERO)
		marked = marked and marker.fieldwork.station() == strips[strip] and marker.fieldwork.instruction().ends_with("scan strip %d/3" % (strip + 1))
		for tick in 23:
			marker.step(1.0 / 30.0, Vector2.ZERO)
	_check(marked, "the waypoint and instruction name each strip in turn while it is read")
	# The first strip is 3.6 m from the east side of the crate, beyond the 3 m that makes a link.
	var linked := ScavengeSim.new(cfg, seed_value, "transition", 0, "", false, story)
	linked.enemies.clear()
	linked.fieldwork.link_left = 1.0
	linked.pos = crate + Vector2(2.0, 0)
	for tick in 60:
		linked.step(1.0 / 30.0, Vector2.ZERO)
	_check(not linked.fieldwork.needs_restart and linked.fieldwork.link_left == 0.0 and linked.fieldwork.work > 1.9,
		"reaching a decode's equipment from any side makes a timed link")
	# Both search routes work. A second visit to the same cache cannot finish the mission.
	var recover_story := {"goal":"caches", "target":2, "pickup_exit":true,
		"fieldwork":[{"action":"recover", "site":"Recording spools", "signal":"Recovered"}]}
	for first in [0, 1]:
		var search := ScavengeSim.new(cfg, seed_value, "transition", 0, "", false, recover_story)
		var items := search.fieldwork.readers[0]
		search.pos = items[first]
		search.fieldwork.advance(search, 0.1)
		search.fieldwork.advance(search, 0.1)
		var half := not search.mission_ready() and search.fieldwork.station() == items[1-first]
		search.pos = items[1-first]
		search.fieldwork.advance(search, 0.1)
		search.pos = search.exit_pos() + Vector2.RIGHT
		search._update_extraction(0.1)
		_check(half and search.state == "extracted" and search.waves_sent == 0, "both distinct caches in either order earn an immediate pickup")
	# Hostiles beside an active transmitter interrupt it.
	var transmit_story: Dictionary = cfg["campaign_missions"][3].duplicate(true)
	transmit_story.fieldwork = [{"action":"transmit", "site":"Test transmitter", "signal":"Sent"}]
	var uplink := ScavengeSim.new(cfg, seed_value, "transition", 0, "", false, transmit_story)
	var relay = uplink.fieldwork
	relay.index = relay.steps.size() - 1
	var transmitter: Vector2 = relay.sites[relay.index]
	uplink.pos = transmitter
	uplink.enemies.clear()
	relay.advance(uplink, 0.1)
	uplink.enemies.clear()
	uplink._spawn("skitter", transmitter + Vector2(0.8, 0), true)
	relay.advance(uplink, 0.1)
	var warned: bool = relay.jammed and relay.work == 0.1 and relay.instruction().begins_with("Clear hostiles near ")
	uplink.pos = transmitter + Vector2(6.5, 0)
	relay.advance(uplink, 0.1)
	warned = warned and relay.jammed
	uplink.enemies.clear()
	relay.advance(uplink, 0.1)
	_check(warned and not relay.jammed and relay.instruction().begins_with("Cover "),
		"the warning to clear a transmitter lasts while hostiles are beside it and ends with them, also while the operator is out of range")
	_check_active_fieldwork(cfg)
	_check_field_encounters(cfg)
	preload("res://scripts/dev/escape_operation_checks.gd").run(cfg, _check)


func _check_field_encounters(cfg: Dictionary) -> void:
	var story := {"goal":"cells", "fieldwork":[{"action":"defend", "site":"Test uplink", "signal":"Held",
		"seconds":4.0, "waves":[["crawler", "skitter"], ["brute"]]}]}
	var run := ScavengeSim.new(cfg, 2038, "transition", 0, "", false, story)
	var route := run.fieldwork
	run.enemies.clear()
	run.pos = route.sites[0]
	route.advance(run, 0.1)
	_check(route.waves_sent == 1 and run.enemies.size() == 2 and route.index == 0,
		"arriving at a defense starts its first wave without completing the objective")
	var reachable := run.level.distances(run.level.cell_at(run.pos))
	var hidden := true
	for enemy: Dictionary in run.enemies:
		var cell := run.level.cell_at(enemy.pos)
		hidden = hidden and not run.level.line_of_sight(run.pos, enemy.pos) and not run._blocked(enemy.pos, enemy.radius)
		hidden = hidden and reachable[cell.y * run.level.size + cell.x] >= 0 and enemy.field_station == 0
	_check(hidden, "objective reinforcements enter on reachable ground out of sight")
	route.advance(run, 12.0)
	_check(route.index == 0 and route.waves_sent == 1, "waiting out a defense cannot bypass living attackers")
	run.enemies.clear()
	var contested := run._spawn("skitter", run.pos + Vector2(0.8, 0), true)
	var before := route.work
	route.advance(run, 0.1)
	_check(route.jammed and route.work == before and route.instruction().contains("Clear nearby hostiles"), "nearby hostiles halt the objective upload and explain the interruption")
	run.enemies.erase(contested)
	route.advance(run, 2.1)
	_check(route.waves_sent == 2 and run.enemies.size() == 1, "clearing a wave allows the next, heavier attack")
	run.enemies.clear()
	run.pos = run.start_pos()
	route.advance(run, 5.0)
	_check(route.index == 0 and route.instruction().begins_with("Return to"), "leaving the defense zone pauses its upload and asks the player to return")
	run.pos = route.sites[0]
	run.hp = 40.0
	route.advance(run, 5.0)
	_check(route.index == 1 and run.hp == 40.0 + cfg.station_heal, "defeating every wave and holding the site completes it once")
	story = {"goal":"cells", "fieldwork":[{"action":"assault", "site":"Guarded cell", "signal":"Secured", "waves":[["brute"]]}]}
	run = ScavengeSim.new(cfg, 2038, "transition", 0, "", false, story)
	route = run.fieldwork
	run.enemies.clear()
	run.pos = route.sites[0]
	route.advance(run, 0.1)
	_check(route.index == 0 and not run.enemies.is_empty(), "assault cargo stays locked until its defenders fall")
	run.enemies.clear()
	route.advance(run, 0.1)
	_check(route.index == 1 and route.cargo == "Guarded cell", "clearing an assault secures its cargo without a passive timer")


func _check_active_fieldwork(cfg: Dictionary) -> void:
	var courier_story := {"goal":"cells", "fieldwork":[{"action":"intercept", "site":"Receiver coil", "signal":"Recovered"}]}
	var courier := ScavengeSim.new(cfg, 2038, "transition", 0, "", false, courier_story)
	var route := courier.fieldwork
	var start := route.station()
	courier.enemies.clear()
	route.advance(courier, 0.5)
	var latch := route.aim_point(courier.level)
	var eye := latch + Vector3(0, 0, 1.4)
	var aimed := eye.direction_to(latch)
	_check(not route.strike_equipment(courier, eye, aimed).is_finite() and not route.dropped,
		"the pilot alone cannot trip a mission latch")
	courier.companion = {"type": "alkali"}
	courier.companion_at = Vector2(eye.x, eye.z)
	courier.static_impact = func(_from: Vector3, _dir: Vector3, _limit: float): return 0.2
	var blocked := not route.strike_equipment(courier, eye, aimed).is_finite()
	courier.static_impact = Callable()
	var launch := courier.pos
	courier.pos = Vector2(eye.x, eye.z)
	var direction := latch - courier.eye_position()
	courier.yaw = Vector2(direction.x, direction.z).angle()
	courier.pitch = atan2(direction.y, Vector2(direction.x, direction.z).length())
	var partner := courier.cast_origin()
	courier.static_impact = func(origin: Vector3, ray: Vector3, limit: float):
		return 0.2 if origin == partner and ray.dot(partner.direction_to(latch)) > 0.999 else limit
	_check(not courier.command_attack() and route.strike_blocked and courier.pending_cast.is_empty()
		and not route.dropped and courier.companion_flank() == courier.pos,
		"a blocked companion regroups instead of attacking past a visible latch")
	courier.static_impact = Callable()
	courier.attack_cooldown = 0.0
	var hit := courier.command_attack() and route.dropped
	var beside := courier._spawn("brute", Vector2(latch.x + 1.0, latch.z), true)
	var traveling := not courier.pending_cast.is_empty() and not courier.events.any(func(e): return e.type == "bloom")
	courier._land_cast()
	var blooms := courier.events.filter(func(e): return e.type == "bloom")
	_check(traveling and blooms.size() == 1 and blooms[0].at.distance_to(latch) < 0.05 and beside.hp < beside.max_hp,
		"an ember travels to a mission latch and blooms beside the equipment")
	courier.pos = launch
	var drop := route.station()
	route.advance(courier, 1.0)
	_check(blocked and hit and drop != start and route.station() == drop and route.index == 0,
		"the courier moves, cover blocks a latch shot, and released cargo stays where it fell")
	courier.pos = drop
	route.advance(courier, 0.05)
	_check(route.index == 1 and route.cargo == "Receiver coil", "collecting the downed cargo gives the actual coil")

	var bearing := ScavengeSim.new(cfg, 2064, "transition", 0, "", false, cfg.campaign_missions[3])
	route = bearing.fieldwork
	bearing.enemies.clear()
	bearing.pos = route.station()
	bearing.pitch = -0.9
	for frame in 120:
		route.advance(bearing, 1.0 / 30.0)
	var idle := route.index == 0 and route.work == 0.0
	for frame in 85:
		if route.index == 1:
			break
		var aim := route.aim_point(bearing.level) - bearing.eye_position()
		var flat := Vector2(aim.x, aim.z)
		bearing.yaw = flat.angle()
		bearing.pitch = atan2(aim.y, flat.length())
		route.advance(bearing, 1.0 / 30.0)
	_check(idle and route.index == 1 and route.link_left > 0.0, "following the moving light earns a bearing and starts the handoff clock")

	var circuit := ScavengeSim.new(cfg, 2207, "transition", 0, "", false, cfg.campaign_missions[14])
	route = circuit.fieldwork
	circuit.enemies.clear()
	var press := func(key: int) -> void:
		var switch := circuit.fieldwork.panel_position(circuit.level, 0, key - 1)
		var from := switch + Vector3(0, 0, 1.2)
		circuit.companion = {"type": "carbon"}
		circuit.companion_at = Vector2(from.x, from.z)
		circuit.fieldwork.strike_equipment(circuit, from, from.direction_to(switch))
	press.call(2)
	press.call(2)
	var single := route.code_step == 1
	press.call(1)
	var reset := route.code_step == 0
	for key in [2,3,1]:
		press.call(key)
	_check(single and reset and route.index == 1, "held fire enters one key, a wrong key resets the code, and the displayed order opens the circuit")
	circuit.pos = route.station()
	route.advance(circuit, 2.0)
	var waiting := route.index == 1
	circuit.step(1.0 / 60.0, Vector2.UP, 0.0, 0.0, false, true)
	_check(waiting and route.index == 2, "walking to the gate leaves it open until a moving dash carries the charge through")


## Reinforcements scatter around an open cell out of sight (ScavengeSim._reinforce). Beside the
## lander that scatter can reach into the hull, where a creature could never move again: it takes
## the cell's center instead.
func _check_reinforcements(cfg: Dictionary) -> void:
	var fixture := cfg.duplicate(true)
	fixture["campaign_field"]["map_size"] = 47
	fixture["campaign_field"]["rooms"] = 12
	var field := ScavengeSim.new(fixture, 1, "transition", 0, "", false, fixture["campaign_missions"][2])
	var level = field.level
	# An open cell beside the hull, and somewhere out of its sight to stand with the back to it.
	var center: Vector2i = level.cell_at(level.lander_at)
	var beside := Vector2.INF
	for y in range(center.y - 2, center.y + 3):
		for x in range(center.x - 2, center.x + 3):
			var cell := Vector2i(x, y)
			if beside.is_finite() or not level.is_open(cell) or level.lander_cells.has(cell):
				continue
			var at: Vector2 = level.center_of(cell)
			if not (field._blocked(at + Vector2(0.5, 0.5), 0.35) or field._blocked(at + Vector2(-0.5, 0.5), 0.35) \
					or field._blocked(at + Vector2(0.5, -0.5), 0.35) or field._blocked(at + Vector2(-0.5, -0.5), 0.35)):
				continue
			var walk: PackedInt32Array = level.distances(cell)
			for i in walk.size():
				var from: Vector2 = level.center_of(Vector2i(i % level.size, i / level.size))
				if walk[i] >= 6 and walk[i] <= 14 and not level.line_of_sight(at, from):
					beside = at
					field.pos = from
					field.yaw = (from - at).angle()
					# Only cells exactly this far away qualify, so the pack often lands on this one.
					field.cfg["reinforce_behind"] = [walk[i], walk[i]]
					break
	_check(beside.is_finite(), "an open cell beside the lander exists to test reinforcements against")
	var stuck := 0
	var centered := 0
	for trial in 60:
		field.rng.seed = trial
		var before: int = field.enemies.size()
		field._reinforce_timer = float(field.cfg["reinforce_every"])
		field._reinforce(0.0)
		for k in range(before, field.enemies.size()):
			var e: Dictionary = field.enemies[k]
			stuck += int(field._blocked(e["pos"], float(e["radius"]) * 0.8))
			centered += int(e["pos"] == beside)
		field.enemies.resize(before)
	_check(stuck == 0 and centered > 0, "reinforcements that would scatter into the lander's hull stand on the open cell beside it instead")


func _check_scavenge_combat(cfg: Dictionary) -> void:
	var c = ScavengeSim.new(cfg, 7, "alkali", 0)
	c.companion = {"type": "transition"}
	var attack: Dictionary = c.attack
	c.enemies.clear()
	var ahead: float = c.level.ray_to_wall(c.pos, c.forward(), 40.0)
	var dummy: Dictionary = c._spawn("brute", c.pos + c.forward() * minf(3.0, ahead - 0.6), true)
	dummy["windup"] = 0.3
	c.pitch = atan2(c.level.floor_height(dummy["pos"]) + ScavengeSim.hit_height(dummy) * 0.70 - c.eye_position().y, c.pos.distance_to(dummy["pos"]))
	c.command_attack()
	c._land_cast()
	_check(is_equal_approx(dummy["max_hp"] - dummy["hp"], float(attack.damage) * float(attack.weak_mult)), "a companion strike on a weak spot deals extra damage")
	_check(dummy["windup"] == 0.3 and dummy["stagger"] == 0.0, "a heavy creature's wind-up isn't spoiled by a hit")
	_check_light_enemy_pressure(cfg)
	_check_heavy_enemy_pressure(cfg)

	var t: Dictionary = cfg["kinds"]["titan"]
	var s = ScavengeSim.new(cfg, 7, "alkali", 0)
	s.enemies.clear()
	var titan: Dictionary = s._spawn("titan", s.pos + s.forward() * 1.9, true)
	titan["cooldown"] = 0.0
	s.step(0.05, Vector2.ZERO)
	_check(titan["slamming"] and s.hp == s.max_hp, "the guardian winds up a slam when the survivor is close")
	for i in ceili(float(t["slam"]["windup"]) / 0.05) + 1:
		s.step(0.05, Vector2.ZERO)
	_check(s.hp < s.max_hp and not titan["slamming"], "a slam lands on a survivor who stays inside its reach")
	var d = ScavengeSim.new(cfg, 7, "alkali", 0)
	d.enemies.clear()
	var t2: Dictionary = d._spawn("titan", d.pos + d.forward() * 1.9, true)
	t2["cooldown"] = 0.0
	t2["charge"] = {}
	for i in ceili(float(t["slam"]["windup"]) / 0.05) + 2:
		d.step(0.05, Vector2(0, -1))
	_check(d.hp == d.max_hp, "backing out of a slam's reach dodges it")

	var cover = ScavengeSim.new(cfg, 7, "alkali", 0)
	cover.enemies.clear()
	cover.level.grid.fill(0)
	for tile in [Vector2i(1, 1), Vector2i(1, 2), Vector2i(2, 2), Vector2i(3, 2)]:
		cover.level.grid[tile.y * cover.level.size + tile.x] = 1
	var guard: Dictionary = cover._spawn("titan", Vector2(3.35, 3.35), true)
	cover.pos = Vector2(5.625, 4.31)
	guard["slamming"] = true
	guard["windup"] = 0.02
	cover._update_enemies(0.05)
	_check(not cover.level.line_of_sight(guard["pos"], cover.pos) and cover.hp == cover.max_hp,
		"solid cover blocks a slam even inside its radius")

	# A charge down a lane; standing in it gets hit and shoved, while a wall in the way dazes it.
	var ch = ScavengeSim.new(cfg, 7, "alkali", 0)
	ch.enemies.clear()
	var room: float = ch.level.ray_to_wall(ch.pos, ch.forward(), 40.0)
	var bull: Dictionary = ch._spawn("titan", ch.pos + ch.forward() * minf(6.0, room - 1.0), true)
	bull["charge_ready"] = 0.0
	var started := false
	var hit := false
	for i in 80:
		var before: float = ch.hp
		ch.step(0.05, Vector2.ZERO)
		started = started or bull["charge_state"] != ""
		hit = hit or ch.hp < before
	_check(room >= 5.0 and started and hit, "the guardian charges from range and hits a survivor standing in its path")
	var cr = ScavengeSim.new(cfg, 7, "alkali", 0)
	cr.enemies.clear()
	var lane: Vector2 = cr.forward()
	var ram: Dictionary = cr._spawn("titan", cr.pos - lane * 3.0, true)
	ram["charge_state"] = "run"
	ram["charge_dir"] = -lane
	ram["charge_left"] = 30.0
	var crashed := false
	var preview: float = cr.charge_distance(ram)
	for i in 60:
		cr.step(0.05, Vector2.ZERO)
		crashed = crashed or cr.events.any(func(ev): return ev["type"] == "crash")
	_check(preview < 30.0 and crashed and cr.hp == cr.max_hp, "the charge preview stops at cover and a wall collision ends in a crash")

	# Wide creatures follow the survivor into corridors instead of wedging in the doorway.
	var p = ScavengeSim.new(cfg, 7, "alkali", 0)
	p.enemies.clear()
	var lv = p.level
	var target := Vector2i(-1, -1)
	for y in lv.size:
		for x in lv.size:
			var cell := Vector2i(x, y)
			if target.x < 0 and lv.is_open(cell) and not lv.rooms.any(func(r: Rect2i): return r.grow(2).has_point(cell)):
				target = cell
	var flow: PackedInt32Array = lv.distances(target)
	# The nearest room at least a few cells off, so the way there turns corners through a doorway.
	var lair := Vector2.ZERO
	var lair_d := 1 << 30
	for r in lv.rooms:
		var rc: Vector2i = r.get_center()
		var fd: int = flow[rc.y * lv.size + rc.x]
		if fd >= 6 and fd < lair_d:
			lair_d = fd
			lair = lv.center_of(rc)
	p.pos = lv.center_of(target)
	var big: Dictionary = p._spawn("titan", lair, true)
	big["charge"] = {}
	big["slam"] = {}
	var steps_away: int = flow[lv.cell_at(lair).y * lv.size + lv.cell_at(lair).x]
	var reached := false
	for i in 1200:
		p.step(0.05, Vector2.ZERO)
		if big["pos"].distance_to(p.pos) < 2.0:
			reached = true
			break
	_check(target.x >= 0 and steps_away >= 6 and reached, "the guardian follows the survivor down a corridor (%d cells, ends %.1fm away) instead of wedging in a doorway" % [steps_away, big["pos"].distance_to(p.pos)])

	var r = ScavengeSim.new(cfg, 7, "alkali", 0)
	r.enemies.clear()
	r._reinforce_timer = float(cfg["reinforce_every"])
	r.step(0.05, Vector2.ZERO)
	var arrivals: Array = r.enemies
	_check(not arrivals.is_empty() and arrivals.all(func(e): return not r.level.line_of_sight(e["pos"], r.pos)), "reinforcements turn up somewhere out of sight")


## Stages cost cells to launch; a loss hands some back, a win doesn't, and old saves get a stake.
func _check_scavenge_rules(cfg: Dictionary) -> void:
	# Dash: quick, untouchable, on a cooldown.
	var d = ScavengeSim.new(cfg, 7, "carbon", 0)
	d.enemies.clear()
	var start: Vector2 = d.pos
	var open: float = d.level.ray_to_wall(d.pos, d.forward(), 10.0)
	d.step(0.05, Vector2(0, 1), 0.0, 0.0, false, true)
	_check(d.events.any(func(ev): return ev["type"] == "dash") and not d.dash(Vector2(0, 1)),
		"a queued dash emits the screen cue on its simulation step and starts recharging")
	for i in 5:
		d.step(0.05, Vector2.ZERO)
	var dashed: float = d.pos.distance_to(start)
	_check(open < 3.0 or dashed > 1.8, "a dash covers about two meters in a blink (%.1fm)" % dashed)
	var hp_before: float = d.hp
	d.dash_ready = 0.0
	d.dash()
	d._hurt(20.0, d.pos)
	_check(d.hp == hp_before, "nothing lands on a dashing survivor")

	# Each region type has a rule, and the rules do what they say.
	var types: Array = ["alkali", "alkaline", "transition", "metalloid", "carbon", "halogen", "noble", "radioactive"]
	_check(types.all(func(t): return (cfg["region_rules"] as Dictionary).has(t)), "every region type plays by its own rule")
	var v = ScavengeSim.new(cfg, 7, "alkali", 0)
	v.enemies.clear()
	var pop: Dictionary = v._spawn("skitter", v.pos + Vector2(0.8, 0), true)
	pop["stagger"] = 99.0
	v._kill(pop)
	for i in ceili(float(cfg["region_rules"]["alkali"]["fuse"]) / 0.05) + 1:
		v.step(0.05, Vector2.ZERO)
	_check(v.hp < v.max_hp, "volatile: a creature bursts a moment after it falls, hurting anyone close")
	var n = ScavengeSim.new(cfg, 7, "noble", 0)
	n.enemies.clear()
	var shell: Dictionary = n._spawn("brute", n.pos + Vector2(3, 0), true)
	var hp0: float = shell["hp"]
	n._damage(shell, 20.0, false)
	var body_loss: float = hp0 - shell["hp"]
	var shield_loss: float = shell["max_shield"] - shell["shield"]
	n._damage(shell, 20.0, true)
	_check(shell["max_shield"] > 0.0 and body_loss == 0.0 and shield_loss < 20.0 and shell["max_shield"] - shell["shield"] >= shield_loss + 20.0 - 0.01,
		"shielded: ordinary hits barely scratch a shield, weak-spot hits break it")
	var r = ScavengeSim.new(cfg, 7, "radioactive", 0)
	r.enemies.clear()
	for i in 60:
		r.step(0.05, Vector2.ZERO)
	_check(r.hp < r.max_hp, "irradiated: standing still soaks up radiation")
	var h = ScavengeSim.new(cfg, 7, "halogen", 0)
	h.enemies.clear()
	h._splat({"id": 1, "kind": "crawler", "launch": h.pos, "pos": h.pos}, h.pos)
	for i in 20:
		h.step(0.05, Vector2.ZERO)
	_check(h.puddles.size() == 1 and h.hp < h.max_hp, "corrosive: spit leaves a burning puddle")
	var a = ScavengeSim.new(cfg, 7, "alkaline", 0)
	var c = ScavengeSim.new(cfg, 7, "carbon", 0)
	_check(c.enemies.size() > ScavengeSim.new(cfg, 7, "", 0).enemies.size() and a.rule_is("armored"), "swarming regions field bigger packs")

	# Extraction: reaching the beacon starts the uplink, which only charges inside the zone.
	var x = ScavengeSim.new(cfg, 7, "carbon", 0)
	x.enemies.clear()
	x.pos = x.exit_pos() + Vector2(1.0, 0)
	x.step(0.05, Vector2.ZERO)
	var arrived: int = x.enemies.size()
	_check(x.extracting and arrived > 0, "reaching the beacon starts the uplink, and the first wave comes at once")
	x.enemies.clear()
	var hold: float = cfg["extraction"]["hold_radius"]
	var away := Vector2.ZERO
	for dir in [Vector2.RIGHT, Vector2.LEFT, Vector2.UP, Vector2.DOWN]:
		if x.level.footprint_open(x.exit_pos() + dir * (hold + 1.0), 0.3):
			away = x.exit_pos() + dir * (hold + 1.0)
	x.pos = away
	var held: float = x.extract_progress
	for i in 20:
		x.enemies.clear()
		x.step(0.05, Vector2.ZERO)
	_check(away != Vector2.ZERO and x.extract_progress == held and x.state == "playing", "the uplink pauses while the survivor is out of the zone")


func _check_wild_models() -> void:
	var packs := WildPacks.packs()
	var here := 0
	var listed := 0
	for id: String in Game.models:
		var family := WildPacks.family_of(Game.model(id))
		here += int(WildPacks.has(family))
		listed += int(packs.has(family))
	var count := Game.models.size()
	_check(here == count or (here == 0 and listed == count), "every creature has a field model, in the game or as a pack the browser build fetches")
	var fetcher := WildPacks.new()
	fetcher.fetch("no-such-creature")
	_check(not WildPacks.has("no-such-creature") and not fetcher.fetching("no-such-creature"), "a model that no pack holds is not waited for")
	fetcher.free()
	var bytes := "not a pack".to_utf8_buffer()
	var kept := WildPacks._store("wild-te.st.%s.pck" % "not a pack".sha256_text().left(12), bytes)
	_check(kept != "" and FileAccess.get_file_as_bytes(kept) == bytes, "a download that matches its pack's name is kept for mounting")
	DirAccess.remove_absolute(kept)
	var wrong := "wild-test.000000000000.pck"
	_check(WildPacks._store(wrong, bytes) == "" and not FileAccess.file_exists(WildPacks._path(wrong)), "a download that does not match its pack's name is thrown away")


func _check(ok: bool, what: String) -> void:
	print("%s  %s" % ["PASS" if ok else "FAIL", what])
	if not ok:
		fails += 1


func _check_attack_relays(cfg: Dictionary) -> void:
	for seed_value in [27, 36]:
		var runner := ScavengeSim.new(cfg, seed_value)
		runner.enemies.clear()
		runner.companion = {"type": "alkali"}
		runner.pos = runner.relays[0]
		runner.step(0.05, Vector2.ZERO)
		var bot := ScavengeBot.new(runner)
		while runner.relay_left > 0.0 and runner.state == "playing":
			bot.step(1.0 / 30.0)
		_check(runner.attack_rank == 2, "a walking survivor can round the tight corner on relay route %d" % seed_value)
	var s := ScavengeSim.new(cfg, 42)
	s.enemies.clear()
	s.companion = {"type": "alkali"}
	var base := s.attack
	s.pos = s.relays[1]
	s.step(0.05, Vector2.ZERO)
	_check(s.attack_rank == 0, "crossing the second relay first grants no upgrade")
	s.pos = s.relays[0]
	s.step(0.05, Vector2.ZERO)
	_check(s.attack_rank == 1 and s.relay_left == s.relay_seconds, "the first relay boosts the attack and starts the timed leg")
	s.pos = s.start_pos()
	s.relay_left = 0.02
	s.step(0.05, Vector2.ZERO)
	s.pos = s.relays[1]
	s.step(0.05, Vector2.ZERO)
	_check(s.attack_rank == 1 and s.relay_left == 0.0, "an expired link keeps the first upgrade and closes the second")
	s.pos = s.relays[0]
	s.step(0.05, Vector2.ZERO)
	s.pos = s.relays[1]
	s.step(0.05, Vector2.ZERO)
	s.step(0.05, Vector2.ZERO)
	_check(s.attack_rank == 2 and not s.events.any(func(e): return e["type"] == "attack_upgrade")
		and ScavengeSim.field_attack(cfg, "alkali") == base and s.attack != base,
		"a retry completes once and leaves the next outing’s attack unchanged")

	s.level.grid.fill(1)
	s.level.grade_axis = Vector2.ZERO
	s.level.lander_at = Vector2.INF
	s.pos = Vector2(12, 12)
	s.yaw = 0.0
	for profile: Dictionary in cfg.companion_attacks:
		s.companion = {"type": profile.classes.front()}
		s.enemies.clear()
		s.pitch = 0.0
		var target := s._spawn("brute", s.pos + Vector2(2, 0), true)
		var other := s._spawn("brute", s.pos + Vector2(2, 1.5), true)
		s._upgrade_attack()
		s._upgrade_attack()
		if profile.name == "Star Pulse":
			s.pitch = atan2(0.25 - ScavengeSim.EYE_HEIGHT, 2.0)
		elif profile.name == "Crystal Strike":
			s.pitch = atan2(ScavengeSim.hit_height(target) * 0.7 - ScavengeSim.EYE_HEIGHT, 2.0)
		s.command_attack()
		s._land_cast()
		var dealt := float(target.max_hp) - float(target.hp)
		match profile.name:
			"Spark Arc":
				_check(is_equal_approx(other.max_hp - other.hp, dealt * 0.5) and dealt > 0.0, "Twin Spark jumps once for half the hit")
			"Crystal Strike":
				_check(is_equal_approx(dealt, float(profile.damage) * 2.5), "Split Facet boosts damage on weak spots")
			"Star Pulse":
				_check(dealt == 16.0 and s.attack.weak_spot > profile.weak_spot, "Afterglow widens the weak spot and keeps the first upgrade")
			"Ember Bloom":
				_check(is_equal_approx(dealt, float(profile.damage)) and is_equal_approx(other.max_hp - other.hp, dealt * 0.85),
					"Sunburst raises nearby damage and leaves the direct hit unchanged")
	s.enemies.clear()
	var anchor := s._spawn("crawler", s.pos + Vector2(6, 0), true)
	var mover := s._spawn("crawler", s.pos + Vector2(6, 0.3), true)
	anchor["spit_timer"] = 0.0
	mover["spit_timer"] = 0.0
	for i in 20:
		s._update_enemies(0.05)
	_check(anchor["pos"] == s.pos + Vector2(6, 0) and absf(s.pos.direction_to(mover["pos"]).angle()) > 0.25,
		"one crawler holds its firing angle while its partner moves to a second angle")
	s.level.grid.fill(0)
	for x in range(4, 12):
		s.level.grid[s.level.size * 6 + x] = 1
	mover["pos"] = s.pos + Vector2(6, 0.3)
	_check(not s._crossfire_spot(mover, mover["pos"]).is_finite(), "the flanking crawler stays in its lane when walls block both alternatives")


func _check_heavy_enemy_pressure(cfg: Dictionary) -> void:
	# A flat lane with room to keep running. Check both sides of the dodge
	# window at the largest simulation step and at a normal frame rate.
	for rate in [20, 60]:
		for kind in ["titan", "brute"]:
			for evade in [false, true]:
				var run := ScavengeSim.new(cfg, 7)
				run.enemies.clear()
				run.pickups.clear()
				run.level.grid.fill(1)
				run.level.grade_axis = Vector2.ZERO
				run.level.lander_at = Vector2.INF
				run.level.exit = Vector2i(1, 1)
				run.pos = Vector2(28, 28)
				run.yaw = 0.0
				var tank: bool = kind == "brute"
				var e := run._spawn(kind, run.pos + Vector2.RIGHT * (3.5 if tank else 8.0), true)
				e.charge_ready = 0.0
				e.cooldown = 0.0
				if tank:
					run.companion = {"type":"transition"}
					run.pitch = atan2(0.7 - ScavengeSim.EYE_HEIGHT, 3.5)
					run.command_attack()
					run._land_cast()
					run.attack_cooldown = 0.0
					run.command_attack()
					run._land_cast()
					_check(e.rush_time > 0.0, "two hits trigger a Brute rush")
				var committed := false
				var lane := Vector2.ZERO
				var movement := Vector2(0, -1) if tank else Vector2.RIGHT
				for tick in rate * 2:
					var dash := false
					if not committed and (e.windup > 0.0 or (e.charge_state == "aim" and e.charge_time <= e.charge.lock)):
						committed = true
						lane = e.charge_dir
						if evade:
							movement = Vector2.LEFT
							dash = tank
					run.step(1.0 / rate, movement, 0.0, 0.0, false, dash)
					if committed and not lane.is_equal_approx(e.charge_dir):
						_check(false, "the Titan cannot steer after its warning lane locks")
						break
				_check(committed and (run.hp == run.max_hp) == evade,
					"%s at %d Hz catches steady movement but allows a timed dodge (evade=%s)" % [kind, rate, evade])


func _check_light_enemy_pressure(cfg: Dictionary) -> void:
	var run := ScavengeSim.new(cfg, 7, "alkali", 0)
	run.enemies.clear()
	run.level.grid.fill(1)
	run.level.grade_axis = Vector2.ZERO
	run.pos = Vector2(12, 12)
	run.rule = {}
	var profile := ScavengeSim.field_attack(cfg, "transition").duplicate(true)
	profile["damage"] = 1.0
	profile["knockback"] = 0.0
	var target := run._spawn("crawler", Vector2(18, 12), true)
	var origin := run.eye_position()
	var impact := run.level.on_floor(target.pos, ScavengeSim.hit_height(target) * 0.2)
	var trace := {"target": target, "at": impact, "ray": origin.direction_to(impact)}
	target.windup = 0.3
	run._hit(trace, origin, profile)
	_check(target.stagger > 0.0 and target.windup == 0.0, "the first body hit interrupts a light enemy")
	target.stagger = 0.0
	target.windup = 0.3
	run.time = 0.2
	run._hit(trace, origin, profile)
	_check(target.stagger == 0.0 and target.windup == 0.3, "rapid body hits cannot permanently interrupt light enemies")
	impact = run.level.on_floor(target.pos, ScavengeSim.hit_height(target) * 0.7)
	var ray := origin.direction_to(impact)
	run._hit({"target": target, "at": impact, "ray": ray, "crit": run._weak_spot(target, origin, ray, profile)}, origin, profile)
	_check(target.stagger > 0.0 and target.windup == 0.0, "weak-point hits still interrupt during body-hit recovery")
	target.stagger = 0.0
	target.windup = 0.0
	target.spit_timer = 0.0
	run.velocity = Vector2(0, 4.6)
	run._update_enemies(0.01)
	_check(run.projectiles.size() == 1 and run.projectiles[0].vel.y > 0.0,
		"crawler shots lead lateral movement instead of trailing the player's previous position")
	run.enemies.clear()
	var skitter := run._spawn("skitter", run.pos + Vector2.RIGHT, true)
	var flank: float = skitter.flank
	skitter.cooldown = 0.0
	run._update_enemies(0.01)
	var pounce: float = skitter.windup
	run.pos -= Vector2(3, 0)
	run._update_enemies(pounce + 0.01)
	_check(pounce > 0.0 and pounce < cfg.windup and skitter.flank == -flank, "a skitter that misses its quick pounce tries the other flank")
	var gap := run.pos.distance_to(skitter.pos)
	skitter.hp = 1.0
	run._update_enemies(0.02)
	_check(run.pos.distance_to(skitter.pos) < gap, "an injured skitter keeps closing the distance")
	run.enemies.clear()
	var brute := run._spawn("brute", run.pos + Vector2.RIGHT, true)
	brute.cooldown = 0.0
	run._update_enemies(0.01)
	_check(brute.windup > cfg.windup, "a heavy swipe gives the player more warning than a quick pounce")


func _check_scavenge_xp(cfg: Dictionary) -> void:
	Game.new_game(["Pip", "Rivet", "Moss"], ["Li", "Ti", "Ne"])
	var partner: Dictionary = Game.save.machines[1]
	var reward := int(Game.enemies.crawler.xp)
	var before := Game.xp_to_next(1) - 1.0
	partner.xp = before
	var run := ScavengeSim.new(cfg, 42)
	run.companion = partner
	run.enemies.clear()
	run._upgrade_attack()
	var damage := float(run.attack.damage)
	var foe := run._spawn("crawler", run.pos + run.forward() * 1.5, true)
	foe.hp = 1.0
	run._update_companion(0.02)
	_check(run.companion.level == 2 and run.companion.xp == reward - 1 and run.events.any(func(ev): return ev.type == "level_up"),
		"field XP levels the companion immediately and keeps the remainder")
	_check(run.attack_rank == 1 and is_equal_approx(run.attack.damage, damage * (1.0 + Game.econ.level_damage)),
		"leveling in the field strengthens the current bond pad upgrade")
	_check(partner.level == 1 and partner.xp == before, "a running simulation leaves the roster untouched")
	run.abandon()
	Game.bank_scavenge(run.result(), "nw")
	Game.save = JSON.parse_string(Game.save_text())
	Game._normalize()
	partner = Game.machine_by_id(partner.id)
	_check(partner.level == 2 and partner.xp == reward - 1 and Game.save.machines[0].xp == 0,
		"turning back banks XP only for the selected companion and survives reloading")
	var next := ScavengeSim.new(cfg, 42)
	next.companion = partner
	_check(next.companion.level == 2 and next.companion_xp == 0 and next.attack_rank == 0
		and next.attack.damage > ScavengeSim.field_attack(cfg, partner.type).damage,
		"the next run keeps level damage and starts with no temporary upgrades")
	for outcome in ["dead", "extracted"]:
		var xp := float(partner.xp)
		Game.bank_scavenge({"state": outcome, "partner_id": partner.id, "companion_xp": reward})
		_check(partner.xp == xp + reward, "%s runs retain the full XP reward" % outcome)
	var outings := int(Game.save.scavenges)
	var total := float(partner.xp)
	Game.bank_scavenge({"state": "extracted", "partner_id": partner.id, "companion_xp": reward, "kept": 0}, "nw", true)
	_check(partner.xp == total + reward and Game.save.scavenges == outings, "touchdown grants XP without counting as a regular outing")
	partner.level = Game.econ.level_cap
	next.companion = partner
	next._kill(next.enemies.front())
	_check(next.companion_xp == 0 and next.companion.level == Game.econ.level_cap and Game.xp_progress(next.companion) == "MAX",
		"a max-level companion has no further XP requirement")


func _check_field_duo(cfg: Dictionary) -> void:
	Game.new_game(["Scout", "Nova", "Pip"], ["Ge", "Xe", "Li"])
	var lead: Dictionary = Game.save.machines[0]
	var support: Dictionary = Game.save.machines[1]
	Game.save.field_support = support.id
	_check(Game.plan_scavenge({"touchdown": true}).support.is_empty(), "the crash is always a solo lesson")
	for id: int in [-1, lead.id, 9999]:
		_check(Game.plan_scavenge({"support_id": id}).support.is_empty(), "empty, duplicate or missing support becomes solo")
	var run := ScavengeSim.new(cfg, 144)
	run.level.grid.fill(1)
	run.level.grade_axis = Vector2.ZERO
	run.level.lander_at = Vector2.INF
	run.pos = Vector2(10, 10)
	run.yaw = 0.0
	run.enemies.clear()
	lead.xp = Game.xp_to_next(1) - 1
	support.xp = lead.xp
	run.companion = lead
	run.support = support
	var foe := run._spawn("crawler", Vector2(15, 10), false)
	run.time = 1
	run._update_support(0.1)
	_check(run.pending_support.is_empty(), "support leaves sleeping packs alone")
	run.time += 1
	foe.awake = true
	foe.hp = 1.0
	run.firing = true
	run._update_support(0.1)
	_check(not run.pending_support.is_empty() and run.pending_cast.is_empty() and run.kills == 0,
		"support can fire during an aim command and waits for contact")
	run.static_impact = func(_at, _ray, _limit): return 0.2
	run._land_cast(true)
	run.time += 1
	run._update_support(0.1)
	_check(foe.hp == 1.0 and run.pending_support.is_empty(), "new cover stops support at impact and blocks the next shot")
	run.static_impact = Callable()
	run.time += 1
	run._update_support(0.1)
	run._land_cast(true)
	_check(run.kills == 1 and run.support_xp == int(Game.enemies.crawler.xp) - 1 and run.companion_xp == 1,
		"a support-only kill trains both companions from one reward")
	_check(run.companion.level == 2 and run.support.level == 2 and run.support_power == run.companion_power
		and run.events.filter(func(e): return e.type == "level_up").size() == 2,
		"both can level and gain damage on the same defeat")
	_check(lead.level == 1 and support.level == 1, "duo progress stays in the field until return")
	var brute := run._spawn("brute", Vector2(15, 10), true)
	brute.hp = 60.0
	brute.shield = 20.0
	run._damage(brute, 20.0, true, ScavengeSim.Strike.SUPPORT)
	run._damage(brute, 300.0, true)
	run._kill(brute)
	_check(run.support_xp == int(Game.enemies.crawler.xp) - 1 + roundi(Game.enemies.brute.xp * 0.25),
		"damage credit includes shields but excludes overkill")
	run.state = "dead"
	Game.bank_scavenge(run.result(), "nw")
	Game.save = JSON.parse_string(Game.save_text())
	Game._normalize()
	var plan := Game.plan_scavenge({"region": "nw", "wild": ""})
	_check(plan.partner.id == lead.id and plan.partner.xp == run.companion.xp and plan.partner.level == 2
		and plan.support.id == support.id and plan.support.xp == run.support.xp and plan.support.level == 2
		and Game.save.machines[2].xp == 0.0, "overrun banks both shares and reloads the right pair")
	for maxed in [lead, support]:
		lead.level = 1
		support.level = 1
		maxed.level = Game.econ.level_cap
		run.companion = lead
		run.support = support
		run._kill(run._spawn("crawler", Vector2(15, 10), true))
		_check(run.companion_xp + run.support_xp == Game.enemies.crawler.xp
			and (run.companion_xp if maxed == lead else run.support_xp) == 0,
			"the uncapped partner receives the full reward in either slot")


func _check_companion_attacks(cfg: Dictionary) -> void:
	var s := ScavengeSim.new(cfg, 144)
	s.level.grid.fill(1)
	s.level.grade_axis = Vector2.ZERO
	s.level.lander_at = Vector2.INF
	s.pos = Vector2(10, 10)
	s.yaw = 0.0
	s.pitch = 0.0
	s.enemies.clear()
	var target := s._spawn("brute", s.pos + Vector2(6, 0), true)
	s.step(0.05, Vector2.ZERO, 0, 0, true)
	_check(not s.command_attack() and s.pending_cast.is_empty() and target.hp < target.max_hp,
		"the pilot can fire the Arc Pistol independently of a special")
	target.hp = target.max_hp
	for element in TYPE_CYCLE:
		s.companion = {"type": element}
		s.companion_at = s.pos + Vector2(1, -2)
		s.events.clear()
		var health: float = target.hp
		_check(s.command_attack() and s.attack.classes.has(element) and s.events.front().from == s.cast_origin()
			and s.events.front().id == target.id and target.hp == health, "%s directs a cast from the companion to the marked creature" % element)
		s._land_cast()
		_check(target.hp < health and not s.command_attack(), "%s deals damage once on contact and respects the cooldown" % element)
		target.hp = target.max_hp
	s.companion = {"type": "transition"}
	s.companion_at = s.pos + Vector2(1, -2)
	s.static_impact = func(origin: Vector3, _ray: Vector3, limit: float):
		return 0.5 if origin.z < 9.0 else limit
	_check(s.trace_shot().target == target and not s.command_attack() and s.companion_flank() == s.pos,
		"cover between companion and target makes the companion regroup even when the pilot can see")
	s.static_impact = Callable()
	s.attack_cooldown = 0.0
	s.command_attack()
	target.pos.y += 1.0
	s.yaw = PI
	s._land_cast()
	_check(target.hp < target.max_hp, "the cast follows its marked creature after the pilot turns away")
	s.yaw = 0.0
	target.pos.y -= 1.0
	s.attack_cooldown = 0.0
	s.command_attack()
	s.static_impact = func(_origin, _ray, _limit): return 0.5
	var health: float = target.hp
	s._land_cast()
	_check(target.hp == health, "new cover stops an incoming cast")
	s.static_impact = Callable()
	s.companion = {"type": "noble"}
	s.enemies.clear()
	var casts := 0
	for i in 60:
		s.step(1.0 / 60.0, Vector2.ZERO, 0, 0, true)
		casts += s.events.filter(func(ev): return ev.type == "companion_attack").size()
	_check(casts == 4, "holding the command repeats Star Pulse at its own cadence")
	s.rule = cfg.region_rules.transition
	_check(is_equal_approx(s.attack_interval(), s.attack.cooldown * 1.2), "magnetic fields slow the companion's cadence")


func _check_arc_pistol(cfg: Dictionary) -> void:
	var s := ScavengeSim.new(cfg, 144)
	s.level.grid.fill(1)
	s.level.grade_axis = Vector2.ZERO
	s.level.lander_at = Vector2.INF
	s.pos = Vector2(10, 10)
	s.yaw = 0.0
	s.pitch = 0.0
	s.enemies.clear()
	s.companion = {"type": "alkali"}
	s.support = {"type": "noble"}
	var target := s._spawn("brute", Vector2(16, 10), true)
	var nearby := s._spawn("brute", Vector2(16, 11.5), true)
	target.hp = 1.0
	s.step(1.0 / 60.0, Vector2.ZERO, 0, 0, true)
	_check(s.pending_cast.event.id == target.id and s.kills == 1 and not target.has("lead_damage")
		and s.events.any(func(e): return e.type == "kill" and not e.companion and not e.automatic),
		"the pistol can finish the marked enemy before its special lands")
	s._land_cast()
	_check(nearby.hp < nearby.max_hp and s.kills == 1 and s.companion_xp + s.support_xp == cfg.kinds.brute.xp
		and absi(s.companion_xp - s.support_xp) <= 1, "a pistol-only kill splits one reward and preserves the incoming bloom")
	s.enemies.clear()
	var shots := 1
	var casts_while_venting := 0
	for i in 260:
		s.step(1.0 / 60.0, Vector2.ZERO, 0, 0, true)
		for event in s.events:
			if event.type == "pistol_shot":
				shots += 1
			if event.type == "companion_attack" and s.overheated:
				casts_while_venting += 1
		if shots == 11:
			break
	_check(shots == 11 and casts_while_venting > 0 and not s.overheated and is_equal_approx(s.pistol_heat, cfg.pistol.heat_per_shot),
		"holding fires ten pistol pulses, keeps casting through venting and resumes fire automatically")
	for i in 60:
		s.step(1.0 / 60.0, Vector2.ZERO)
	_check(s.pistol_heat == 0.0, "the pistol cools while released")


func _check_ember_bloom(cfg: Dictionary) -> void:
	var s := ScavengeSim.new(cfg, 7)
	s.level.grid.fill(1)
	s.level.grade_axis = Vector2.ZERO
	s.level.lander_at = Vector2.INF
	s.enemies.clear()
	s.rule = {}
	s.pos = Vector2(12, 12)
	s.yaw = 0.0
	s.pitch = atan2(-ScavengeSim.EYE_HEIGHT, 6.0)
	s.companion = {"type":"alkali"}
	var center := s.pos + Vector2(6, 0)
	var near := s._spawn("crawler", center + Vector2(0, 1.2), true)
	var edge := s._spawn("crawler", center - Vector2(0, 2.15), true)
	var far := s._spawn("brute", center + Vector2(0, 2.9), true)
	var flyer := s._spawn("shardwing", center, true)
	flyer.altitude = 2.65
	s.command_attack()
	_check(not s.pending_cast.is_empty() and not s.events.any(func(e): return e.type == "bloom"),
		"the companion launches one ember and the bloom waits for impact")
	s._upgrade_attack()
	s._land_cast()
	var flowers := s.events.filter(func(e): return e.type == "bloom")
	var share := float(s.attack.damage) * float(s.attack.bloom_share)
	_check(flowers.size() == 1 and flowers[0].surface == "floor" and is_equal_approx(near.max_hp - near.hp, share)
		and is_equal_approx(edge.max_hp - edge.hp, share), "a ground bloom reaches both sides, including a body touching the edge")
	_check(far.hp == far.max_hp and flyer.hp == flyer.max_hp, "an ember in flight keeps its original radius and checks altitude")
	s.events.clear()
	s.attack_cooldown = 0.0
	s.command_attack()
	s._land_cast()
	_check(is_equal_approx(far.max_hp - far.hp, share) and is_equal_approx(flyer.max_hp - flyer.hp, share),
		"Full Bloom reaches farther along the ground and up to the low-flying Shardwing")
	var defeats := s.events.filter(func(e): return e.type == "kill")
	_check(s.kills == 2 and defeats.size() == 2 and defeats.all(func(e): return e.companion and not e.automatic),
		"both kills from a directed bloom belong to the companion and each grants one reward")
	_check(s.companion_xp == 2 * Game.enemies.crawler.xp, "each enemy defeated by an area attack pays XP once")
	s.enemies.clear()
	s.events.clear()
	s.attack_cooldown = 0.0
	s.pitch = 0.7
	s.command_attack()
	s._land_cast()
	_check(s.pending_cast.is_empty() and not s.events.any(func(e): return e.type == "bloom"), "an ember that expires in the sky never blooms")


func _check_scavenge_aim(cfg: Dictionary) -> void:
	var s := ScavengeSim.new(cfg, 42, "transition")
	s.companion = {"type": "transition"}
	s.enemies.clear()
	# This lane isolates wall and body intersections on a flat shelf. First exercise
	# a real uphill shot against the grade used by the generated floor mesh.
	s.level.grade_axis = Vector2.RIGHT
	s.level.grade_offset = 0
	var origin: Vector3 = s.level.on_floor(Vector2(8,18),0.95)
	var grade_hit: float = s.level.ray_to_floor(origin,Vector3.RIGHT,16.0)
	_check(is_equal_approx(grade_hit,6.0) and is_equal_approx(s.level.on_floor(Vector2(8+grade_hit,18)).y,origin.y),
		"a level shot meets the uphill shelf at its rendered height")
	s.level.grade_axis = Vector2.ZERO
	s.level.grid.fill(0)
	for y in range(8, 11):
		for x in range(8, 18):
			if x != 15:
				s.level.grid[y * s.level.size + x] = 1
	s.pos = s.level.center_of(Vector2i(9, 9))
	s.companion_at = s.pos
	s.yaw = 0.0
	var skitter := s._spawn("skitter", s.pos + Vector2(4, 0), true)
	s.pitch = 0.05
	_check(s.trace_shot()["surface"] == "wall", "looking slightly over a skitter puts the shot into the cliff behind it")
	s.pitch = atan2(s.level.floor_height(skitter["pos"]) + 0.52 - s.eye_position().y, 4.0)
	var trace := s.trace_shot()
	var impact: Vector3 = trace["at"]
	var sight := (impact - s.eye_position()).normalized()
	_check(trace["target"] == skitter and sight.distance_to(s.sight_direction()) < 0.0001
		and impact.y > s.level.floor_height(skitter["pos"]) and impact.y < s.level.floor_height(skitter["pos"]) + ScavengeSim.hit_height(skitter),
		"the target height above the grade and the sight ray determine the impact")
	s.pitch = -0.75
	_check(s.trace_shot()["surface"] == "floor", "aiming down strikes the floor ahead of the creature")
	s.pitch = 0.75
	_check(s.trace_shot()["surface"] == "", "aiming over the cliff sends the shot into open sky")

	s.enemies.clear()
	var hidden := s._spawn("brute", s.level.center_of(Vector2i(16, 9)), true)
	s.pitch = 0.0
	s.command_attack()
	s._land_cast()
	var wall_hit: Dictionary = s.events.back()
	_check(wall_hit["type"] == "miss" and absf(wall_hit["at"].x - 15 * s.level.cell_size) < 0.04
		and hidden["hp"] == hidden["max_hp"], "a wall blocks both the shot and its visible impact")

	s.enemies.clear()
	s.attack_cooldown = 0.0
	var target := s._spawn("brute", s.pos + Vector2.from_angle(0.6) * 4.0, false)
	s.step(0.016, Vector2.ZERO, 0.6, 0.0, true)
	s._land_cast()
	_check(target["hp"] < target["max_hp"] and s.events.filter(func(ev): return ev["type"] == "companion_attack").size() == 1,
		"turning and commanding in the same step sends one cast to the new target")
