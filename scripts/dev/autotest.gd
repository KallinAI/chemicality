extends Node
## Headless test suites. Usually run through tools/test.py, which picks suites from what changed
## and runs balance stages in parallel. Direct use:
##   godot --headless --path . -- --autotest --test=unit,creatures
##   godot --headless --path . -- --autotest --test=creatures --creature=K
##   godot --headless --path . -- --autotest --test=balance --stage=n2 --runs=8 --squad=Na:6,Cu:5,Cl:6
##   godot --headless --path . -- --autotest --test=campaign
##   godot --headless --path . -- --autotest --test=campaign --econ=bench_size:6   (override economy.json numbers)
##
## Suites (each prints its own time):
##   unit      Creature data validation, every attack building block (synthetic test creatures),
##             upgrades, draft timing, unlocks, discoveries, replay determinism, saves, migration,
##             defeat. A few seconds.
##   creatures Every creature, each capstone path, plus its active, in a short fight. Seconds.
##             ("machines" still works as a name for it.)
##   balance   The bot plays full stages (--stage=, --ring=, --runs=, --squad=, --tier=). Slow per stage.
##   campaign  The bot plays the whole campaign, recruiting as it goes. Slowest.
## Never writes the real save; logs go to user://runs_dev.

const Battle = preload("res://scripts/battle/battle.gd")
const Bot = preload("res://scripts/dev/bot.gd")
const RunLog = preload("res://scripts/battle/run_log.gd")
const Replay = preload("res://scripts/dev/replay.gd")
const Schema = preload("res://scripts/creature_schema.gd")
const Evolution = preload("res://scripts/evolution.gd")
const Motion = preload("res://scripts/creature_motion.gd")
const ScavengeSim = preload("res://scripts/scavenge/sim.gd")
const ScavengeBot = preload("res://scripts/dev/scavenge_bot.gd")
const DrawnAnimation = preload("res://scripts/creature_animation.gd")
const WildPacks = preload("res://scripts/scavenge/wild_packs.gd")

const DEFAULT_SUITES := ["unit", "creatures"]
const RUNS := 5
var _scav_runs := 0
var _scav_found := []
const MAX_TICKS := 400000

var fails := 0
var opts := {}


func _ready() -> void:
	Game.persist = false
	var suites: Array = DEFAULT_SUITES.duplicate()
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--test="):
			suites = Array(a.trim_prefix("--test=").split(","))
		elif a.begins_with("--") and a.contains("="):
			opts[a.trim_prefix("--").get_slice("=", 0)] = a.get_slice("=", 1)
	# --econ=bench_size:6,deploy_step:0.4 overrides economy.json numbers for this run (balance experiments).
	for pair in String(opts.get("econ", "")).split(",", false):
		var key := pair.get_slice(":", 0)
		_check(Game.econ.has(key), "--econ: economy.json has '%s'" % key)
		Game.econ[key] = float(pair.get_slice(":", 1))
		print("economy override: %s = %s" % [key, Game.econ[key]])
	# --tier-hp=1,1.1,1.2,... tries another set of per-region health steps (economy.json "tier_hp").
	if opts.has("tier-hp"):
		Game.econ["tier_hp"] = Array(String(opts["tier-hp"]).split(",", false)).map(func(v): return float(v))
		print("economy override: tier_hp = %s" % str(Game.econ["tier_hp"]))
	for suite in suites:
		var t0 := Time.get_ticks_msec()
		print("\n=== %s ===" % suite)
		match suite:
			"unit":
				_suite_unit()
			"creatures", "machines":
				_suite_creatures()
			"balance":
				_suite_balance()
			"campaign":
				_suite_campaign()
			"scavenge":
				_suite_scavenge()
			_:
				_check(false, "unknown suite '%s'" % suite)
		print("--- %s took %.1fs" % [suite, (Time.get_ticks_msec() - t0) / 1000.0])
	print("\nAUTOTEST DONE (%d check failures)" % fails)
	get_tree().quit(1 if fails > 0 else 0)


# --- unit -------------------------------------------------------------------

func _suite_unit() -> void:
	_check_creature_data()
	_check_creature_presentation()
	_check_element_roster()
	_check_drawn_animation()
	_check_building_blocks()
	_check_reactions()
	_check_battle_cleanup()
	_check_grid_lanes_conditions()
	_check_upgrades()
	_check_draft_timing()
	_check_unlocks_and_discoveries()
	_check_free_roam_saves()
	_check_stage_end_banked()
	_check_starters()
	_check_replay()
	_check_save_location()
	_check_save_roundtrip()
	_check_cloud_adopt()
	_check_missing_creature()
	_check_migration()
	_check_discovery_migration()
	_check_defeat()
	_check_natives()
	_check_boss_mechanics()
	_check_relocation()
	_check_pressures()
	_check_salvage_replays()
	_check_daily()
	_check_defense_sound()
	_check_scavenge()
	_check_wild_models()


## Every creature file in data/creatures parses and validates, and the validator catches mistakes.
func _check_creature_data() -> void:
	for e in Game.creature_errors:
		print("    " + String(e))
	_check(Game.creature_errors.is_empty(), "all %d creature files are valid (%d problems)" % [Game.models.size(), Game.creature_errors.size()])
	var bad := {"id": "bad", "class": "plasma", "name": "x", "rarity": "common", "desc": "", "stats": {"damage": "lots"},
		"attack": {"delivery": "laser", "effects": [{"type": "splash", "radius": 10, "size": 3}]},
		"active": {"name": "a", "desc": "", "effects": []},
		"upgrades": [{"name": "p", "tiers": [{"name": "t", "desc": "", "mods": {"splash.size": 1, "dmg": 0.1}}]}]}
	var errs := "\n".join(Schema.validate(bad, "res://data/creatures/bad.json"))
	var caught := true
	for want in ["class: 'plasma'", "stats.damage", "attack.delivery", "attack.effects[0].size", "mods.splash.size", "mods.dmg", "active.effects", "needs exactly 2 paths", "needs exactly 4 tiers"]:
		if not errs.contains(want):
			caught = false
			print("    validator missed: " + want)
	_check(caught, "the validator reports bad classes, deliveries, parameters and modifiers")
	var template = JSON.parse_string(FileAccess.get_file_as_string("res://data/creatures/_TEMPLATE.json"))
	var t_errs := Schema.validate(template, "res://data/creatures/NEW.json") if template is Dictionary else ["unparseable"]
	for e in t_errs:
		print("    " + String(e))
	_check(t_errs.is_empty(), "data/creatures/_TEMPLATE.json is a valid starting point")
	# Card modifiers use the same vocabulary as upgrades.
	var card_errs := []
	for c in Game.cards:
		var dotted := {}
		for k in c["mods"]:
			if String(k).contains(".") or Schema.PERCENT_MODS.has(k) or Schema.FLAT_STAT_MODS.has(k):
				dotted[k] = c["mods"][k]
		Schema.check_mods(dotted, "cards.json: " + String(c["id"]), func(where, msg): card_errs.append("%s: %s" % [where, msg]))
		for i in (c.get("add_effects", []) as Array).size():
			Schema._check_effect(c["add_effects"][i], "cards.json: %s.add_effects[%d]" % [c["id"], i], false, func(where, msg): card_errs.append("%s: %s" % [where, msg]))
	for e in card_errs:
		print("    " + String(e))
	_check(card_errs.is_empty(), "every card modifier and added effect is valid (%d cards)" % Game.cards.size())


func _check_creature_presentation() -> void:
	var styles := {}
	var painted_cells := {}
	var valid_forms := true
	for id in Game.models:
		var cd := Game.model(id)
		if id in DrawnAnimation.ROSTER:
			styles[String(cd["look"].get("attack_style", ""))] = true
		var seen := {}
		var forms := Evolution.forms(cd)
		var fixed: bool = cd["rarity"] in ["rare", "legendary"]
		valid_forms = valid_forms and forms.size() == (1 if fixed else 4)
		for f in forms:
			var look := Evolution.appearance(cd, int(f["level"]))
			seen[look] = true
			var atlas := String(look.get("atlas", ""))
			var slot := "%s:%d" % [atlas, int(look.get("sprite", 0))]
			if DrawnAnimation.available(cd):
				atlas = cd["animation"]["atlas"]
				slot = "%s:row%d" % [atlas, Evolution.tier(cd, int(f["level"]))]
			valid_forms = valid_forms and not atlas.is_empty() and ResourceLoader.exists("res://assets/art/" + atlas)
			valid_forms = valid_forms and not painted_cells.has(slot)
			painted_cells[slot] = true
		valid_forms = valid_forms and seen.size() == forms.size()
	_check(valid_forms, "every creature form has its own available active artwork cell")
	_check(styles.size() == DrawnAnimation.ROSTER.size(), "the original creatures retain their individual attack signatures")
	var boundaries := true
	var evolving := Game.model("Fe")
	for pair in [[1, 0], [24, 0], [25, 1], [49, 1], [50, 2], [74, 2], [75, 3], [99, 3], [100, 3]]:
		boundaries = boundaries and Evolution.tier(evolving, pair[0]) == pair[1]
	_check(boundaries and Evolution.next_level(evolving, 74) == 75 and Evolution.next_level(evolving, 75) == 0 and Evolution.next_level(evolving, 100) == 0, "evolution thresholds are exactly 25, 50 and 75")
	var moving := true
	for motion in Schema.MOTIONS:
		var look := {"motion": motion}
		var idle := Motion.pose(look, Vector2.RIGHT, 0.1, 0, -1, false, 0)
		var winding := Motion.pose(look, Vector2.RIGHT, 0.1, 1, -1, false, 0)
		var striking := Motion.pose(look, Vector2.RIGHT, 0.1, 0, 0.2, false, 0)
		moving = moving and idle != winding and winding != striking
	_check(moving, "procedural fallback rigs preserve distinct idle, windup and strike poses")
	var b = _solo_battle("Fe")
	var u = b.units[0]
	var enemy := Battle.Enemy.new()
	enemy.pos = u.pos + Vector2(25, 0)
	enemy.hp = 10000
	enemy.max_hp = 10000
	enemy.etype = "transition"
	b.enemies.append(enemy)
	u.cooldown = 0
	b._update_unit(u, Battle.STEP)
	_check(u.windup_left > 0 and b.shots.is_empty(), "a creature winds up before releasing its attack")
	for i in 35:
		b._update_unit(u, Battle.STEP)
	_check(u.shot_count == 1 and not b.shots.is_empty() and u.attack_left > 0, "windup releases projectiles and enters recovery")
	u.level = 24
	u.live_xp = 0
	b._gain_xp(u, Game.xp_to_next(24))
	_check(u.level == 25 and u.evolution_flash > 0 and Evolution.form_name(u.cd, u.level) == "Ironcurl", "crossing an evolution level changes form and starts the transformation")
	var old_save := Game.make_machine("Fe", "Old Friend")
	old_save["level"] = 75
	_check(Evolution.form_name(Game.model(old_save["model"]), old_save["level"]) == "Lodestar Guard" and old_save["name"] == "Old Friend", "existing companions evolve from saved levels while keeping their names")
	var invalid := Game.model("Fe").duplicate(true)
	invalid["evolutions"][1]["level"] = 24
	invalid["evolutions"][2]["look"]["sprite"] = 20
	var errors := "\n".join(Schema.validate(invalid, "res://data/creatures/Fe.json"))
	_check(errors.contains("evolutions[1].level") and errors.contains("evolutions[2].look.sprite"), "validation catches incorrect evolution thresholds and atlas cells")


func _check_element_roster() -> void:
	_check(Game.elements.size() == 118 and Game.elements[1]["symbol"] == "H" and Game.elements[118]["symbol"] == "Og"
		and Game.elements_by_model.size() == Game.models.size()
		and Game.elements.values().all(func(entry): return not entry.get("models", []).is_empty()),
		"all 118 elements have a playable species and every build belongs to one element")
	Game.new_game(["Graphite", "Fullerene", "Nanotube", "Diamond"], ["Gr", "Fu", "Nt", "Dm"])
	for m in Game.save["machines"]:
		m["element"] = m["model"]
		m["level"] = 42
		m["xp"] = 3.0
	Game._normalize()
	_check(Game.elements[6]["models"] == ["Gr", "Fu", "Nt", "Dm"]
		and Game.save["machines"].all(func(m):
			return m["element"] == "C" and m["level"] == 42 and m["xp"] == 3.0)
		and Game.bench_machines().map(func(m): return m["model"]) == ["Gr", "Fu", "Nt", "Dm"]
		and Game.bench_machines()[3]["name"] == "Diamond",
		"legacy Carbon companions share element C and retain their builds, names, squad slots and progress")
	var retiered := ["Cs", "Ba", "Au", "Sb", "Dm", "F", "Xe", "Po"]
	_check(retiered.all(func(id): return Game.model(id)["rarity"] == "uncommon" and Evolution.forms(Game.model(id)).size() == 4),
		"the eight former rares are uncommon and retain their four forms")

	for id in ["Tc", "Og"]:
		var b = _solo_battle(id)
		var u = b.units[0]
		u.level = 24
		u.m["level"] = 24
		var before: float = b.stat_damage(u)
		b._gain_xp(u, Game.xp_to_next(24))
		b.charge = 0
		var result := Game.apply_results(b.summary())
		_check(u.level == 25 and u.level_flash > 0 and u.evolution_flash == 0 and b.stat_damage(u) > before
			and u.m["level"] == 25 and result["rows"][0]["levels_gained"] == 1
			and Evolution.form(u.cd, 25) == Evolution.form(u.cd, 1),
			"%s gains power and banks XP across level 25 with a single form" % id)
	_check(Game.model("Tc")["upgrades"].size() == 2 and Game.model("Og")["upgrades"].is_empty(),
		"rare creatures keep upgrade paths and legendary creatures have a fixed kit")

	var scan = _solo_battle("Tc")
	var scout = scan.units[0]
	var ally = Battle.Unit.new()
	ally.uid = 1
	ally.cd = Game.model("Fe")
	ally.cls = "transition"
	var traced := Battle.Enemy.new()
	traced.hp = 1000
	traced.etype = "noble"
	scan._apply_effect(scout, traced, scan._effect(scout, "tracer"))
	traced.tracer["left"] = 0.2
	scan.deal(ally, traced, 10.0, true)
	var dot_did_not_refresh: bool = is_equal_approx(float(traced.tracer["left"]), 0.2)
	var hit: float = scan.deal(ally, traced, 10.0)
	_check(dot_did_not_refresh and is_equal_approx(hit, 11.8) and traced.tracer["left"] == 2.0,
		"Technetium's tracer amplifies damage and only direct allied hits refresh it")

	var beam = _solo_battle("Og")
	var legend = beam.units[0]
	var focus := Battle.Enemy.new()
	focus.hp = 1.0
	focus.etype = "noble"
	focus.pos = legend.pos + Vector2(25, 0)
	beam.enemies.append(focus)
	legend.beam_targets = [focus]
	legend.beam_target = focus
	legend.ramp = 3.0
	beam._update_beam(legend, 0.1)
	_check(not focus.alive and beam._burst_queue.size() == 1
		and is_equal_approx(float(beam._burst_queue[0]["dmg"]), beam.stat_damage(legend) * 0.85 * 3.0)
		and not beam.buy_upgrade(legend, 0),
		"Oganesson releases stored beam power on the focus kill and rejects upgrade purchases")

	var reaches := []
	for armor in [0.0, 2.0]:
		var arc = _solo_battle("Ts")
		var weaver = arc.units[0]
		weaver.cooldown = 0.0
		var first := Battle.Enemy.new()
		first.pos = weaver.pos + Vector2(40, 0)
		first.etype = "halogen"
		first.hp = 1000
		first.armor = armor
		var across := Battle.Enemy.new()
		across.pos = first.pos + Vector2(50, 0)
		across.etype = "halogen"
		across.hp = 1000
		var far := Battle.Enemy.new()
		far.pos = across.pos + Vector2(50, 0)
		far.etype = "halogen"
		far.hp = 1000
		arc.enemies.append(first)
		arc.enemies.append(across)
		arc.enemies.append(far)
		arc._fire_chain(weaver)
		reaches.append([across.hp < 1000, far.hp < 1000])
		first.dots.clear()
		across.dots.clear()
		far.dots.clear()
	_check(reaches == [[false, false], [true, false]], "Tennessine extends only the jump after a hit that stripped armor")


func _check_drawn_animation() -> void:
	var classes := {}
	var usable := true
	for id in DrawnAnimation.ROSTER:
		var cd := Game.model(id)
		usable = usable and DrawnAnimation.available(cd)
		classes[cd["class"]] = true
		for level in Evolution.LEVELS:
			var first := DrawnAnimation.region(cd, level, 0)
			var release := DrawnAnimation.region(cd, level, 3)
			usable = usable and first.has_area() and release.has_area() and first != release
			var right := DrawnAnimation.emitter(cd, level, Vector2.RIGHT)
			var left := DrawnAnimation.emitter(cd, level, Vector2.LEFT)
			usable = usable and not right.is_zero_approx() and is_equal_approx(right.x, -left.x) and is_equal_approx(right.y, left.y)
	_check(usable and classes.size() == 8 and DrawnAnimation.ROSTER.size() == 32, "all 32 creatures have drawn attacks in four forms, with mirrored anatomical emitters")
	var bad := Game.model("Na").duplicate(true)
	bad["animation"]["anchors"] = [0.8]
	bad["animation"]["emitters"][3] = ["mouth", 0.5]
	var errors := "\n".join(Schema.validate(bad, "res://data/creatures/Na.json"))
	_check(errors.contains("animation.anchors") and errors.contains("animation.emitters[3][0]"), "animation validation locates invalid pivots and anatomical emitters")
	for id in DrawnAnimation.ROSTER:
		var b = _solo_battle(id)
		var u = b.units[0]
		var enemy := Battle.Enemy.new()
		enemy.pos = u.pos + Vector2(25, 0)
		enemy.hp = 10000
		enemy.max_hp = 10000
		enemy.etype = "transition"
		b.enemies.append(enemy)
		u.cooldown = 0
		b._update_unit(u, Battle.STEP)
		_check(u.windup_left > 0 and b.shots.is_empty() and u.beam_targets.is_empty(), "%s performs its drawn windup before damage is released" % id)
		for i in 24:
			b._update_unit(u, Battle.STEP)
		var delivery := String(u.atk["delivery"])
		if delivery in ["bolt", "lob", "line"]:
			_check(not b.shots.is_empty() and b.shots[0].origin.is_equal_approx(b.attack_origin(u)), "%s releases its projectile from its anatomical emitter" % id)
		elif delivery == "beam":
			_check(not u.beam_targets.is_empty(), "%s starts channeling after its drawn windup" % id)
		else:
			_check(u.shot_count > 0 and enemy.hp < enemy.max_hp and u.attack_left > 0, "%s releases its %s and enters recovery" % [id, delivery])
		u.level = 99
		u.live_xp = 0
		u.evolution_flash = 0
		b._gain_xp(u, Game.xp_to_next(99))
		_check(u.level == 100 and u.evolution_flash == 0 and Evolution.tier(u.cd, u.level) == 3, "%s keeps its fourth form at level 100" % id)
		u.beam_targets.clear()
		u.beam_target = null
		for e in b.enemies:
			e.dots.clear()
			e.damage_by.clear()


func _solo_battle(id: String):
	Game.new_game(["A", "B", "C"])
	var m := Game.make_machine(id, id)
	m["level"] = 4
	Game.save["machines"] = [m]
	Game.save["bench"] = [m["id"]]
	var b = Battle.new()
	b.setup(Game.stage_by_id("nw1"), Game.bench_machines(), 777)
	b.charge = 100000
	b.act("deploy", {"unit": 0, "cell": _cell_args(Bot.best_cell(b, b.units[0]))})
	return b


## Synthetic creatures (not from data/) so every delivery, effect, active target and passive runs at
## least once, whatever the designer's creatures happen to use.
func _check_building_blocks() -> void:
	var effects := []
	for t in Schema.EFFECTS:
		effects.append({"type": t})
	effects[1]["chance"] = 0.5
	effects[2]["every"] = 2
	var tier := func(n: int, mods: Dictionary, extra := {}) -> Dictionary:
		var d := {"name": "T%d" % n, "desc": "test", "mods": mods}
		d.merge(extra)
		return d
	var path := {"name": "Test", "tiers": [
		tier.call(1, {"damage": 0.2, "rate": 0.1}),
		tier.call(2, {"splash.radius": 5, "attack.targets": 1, "dot.dps": 1, "crit": 0.05}),
		tier.call(3, {}, {"add_effects": [{"type": "slow", "amount": 0.2}], "add_passives": [{"type": "income", "charge": 1}]}),
		tier.call(4, {"active.cooldown": -0.5, "range": 0.1, "speed": 0.1, "aura.strength": 0.2, "armor_pierce": 1}),
	]}
	var targets: Array = Schema.ACTIVE_TARGETS
	var ids := []
	var valid := true
	for d in Schema.DELIVERIES:
		var id := "_t_" + String(d)
		var cd := {
			"id": id, "class": Schema.CLASSES[ids.size() % Schema.CLASSES.size()], "name": "Test " + String(d), "rarity": "common", "desc": "test",
			"stats": {"damage": 14, "rate": 1.5, "range": 85, "crit": 0.1},
			"attack": {"delivery": d, "targets": 2, "effects": effects.duplicate(true)},
			"active": {"name": "Test", "desc": "test", "cost": 1, "cooldown": 1.0, "target": targets[ids.size() % targets.size()], "duration": 2.0,
				"effects": [{"type": "damage"}, {"type": "buff", "damage": 0.5, "rate": 0.5, "targets": 1, "jumps": 1, "ramp_full": true, "aura": 1.0},
					{"type": "shards", "count": 4}, {"type": "field", "radius": 0}, {"type": "stun"}, {"type": "nova"}]},
			"passives": [{"type": "aura", "damage": 0.1, "rate": 0.1, "radius": 200}, {"type": "income"}],
			"upgrades": [path.duplicate(true), path.duplicate(true)],
		}
		var errs := Schema.validate(cd, "res://test/%s.json" % id)
		for e in errs:
			print("    " + String(e))
		valid = valid and errs.is_empty()
		Game.models[id] = Schema.with_defaults(cd)
		ids.append(id)
	_check(valid, "a creature using every delivery, effect, active effect and passive validates")

	var bad := []
	var income := 0
	for id in ids:
		var b = _solo_battle(id)
		var u = b.units[0]
		if id == ids[0]:
			var r0: float = b._effect(u, "splash")["radius"]
			var slows: int = u.atk["effects"].filter(func(e): return e["type"] == "slow").size()
			for i in 4:
				b.act("upgrade", {"unit": 0, "path": 0})
			var slows_after: int = u.atk["effects"].filter(func(e): return e["type"] == "slow").size()
			_check(is_equal_approx(float(b._effect(u, "splash")["radius"]), r0 + 5.0) and slows_after == slows + 1 and b._passive(u, "income")["charge"] > 0,
				"upgrades tune effect parameters (splash.radius) and add effects (slow)")
			b._apply_card({"id": "t", "scope": String(u.cls), "rarity": "common", "name": "t", "desc": "t", "mods": {"splash.radius": 9}, "add_effects": [{"type": "stun", "time": 0.1}]})
			_check(is_equal_approx(float(b._effect(u, "splash")["radius"]), r0 + 14.0), "cards tune the same parameters (splash.radius +9)")
		else:
			for i in 4:
				b.act("upgrade", {"unit": 0, "path": 1})
			for i in 2:
				b.act("upgrade", {"unit": 0, "path": 0})
		var fired := false
		var t := 0
		while t < 3600 and not b.over and b.waves_cleared < 3:
			if b.can_call_wave() and b.wave_idx < 3:
				b.act("wave")
			# Hold fire until the active has gone off once: strong test creatures otherwise kill
			# everything the tick it enters range, before a targeted active can find anyone.
			if not fired and _approaching(b, u):
				u.cooldown = maxf(u.cooldown, 0.1)
				fired = b.act("active", {"unit": 0})
			b.update(Battle.STEP)
			t += 1
		income += int(b.earned.get("income", 0))
		if u.damage <= 0.0 or not fired:
			bad.append("%s (%s active): dmg %d, active %s" % [id, u.active["target"], roundi(u.damage), "fired" if fired else "never fired"])
	_check(bad.is_empty(), "every delivery deals damage and every active target type fires%s" % ("" if bad.is_empty() else " " + str(bad)))
	_check(income > 0, "income passives pay out on wave clear")
	for id in ids:
		Game.models.erase(id)


func _check_reactions() -> void:
	Game.new_game(["A", "B", "C"])
	var b = Battle.new()
	b.setup(Game.stage_by_id("nw1"), Game.bench_machines(), 777)
	b.charge = 100000
	# Sodium and Chlorine covering the same stretch should set off Salt Bursts.
	var na_cell: Vector2i = Bot.best_cell(b, b.units[0])
	b.act("deploy", {"unit": 0, "cell": _cell_args(na_cell)})
	b.act("deploy", {"unit": 2, "cell": _cell_args(Bot.best_cell(b, b.units[2]))})
	var t := 0
	while not b.over and b.wave_idx < b.total_waves() and t < 60000 and not b.reaction_counts.has("salt"):
		if b.can_call_wave():
			b.act("wave")
		b.update(Battle.STEP)
		t += 1
	_check(int(b.reaction_counts.get("salt", 0)) > 0, "Sodium + Chlorine trigger Salt Bursts (%s)" % JSON.stringify(b.reaction_counts))
	_check(Game.reaction_for("halogen", "alkali").get("id", "") == "salt" and Game.reaction_for("alkali", "noble").is_empty(), "reaction lookup works both ways; non-reacting pairs return nothing")
	var classes := []
	for t2 in Game.type_order:
		if Game.reactions_for([t2] + Game.type_order).size() > 0:
			classes.append(t2)
	_check(classes.size() == 8, "every class takes part in at least one reaction")


func _check_battle_cleanup() -> void:
	var b = Battle.new()
	b.setup(Game.stage_by_id("nw1"), Game.bench_machines(), 777)
	b.units[0].supporters.append(b.units[1])
	b.units[1].supporters.append(b.units[0])
	var target := Battle.Enemy.new()
	b.units[0].beam_target = target
	b.units[0].beam_targets.append(target)
	target.residue[b.units[0].cls] = {"src": b.units[0]}
	var supporter_ref: WeakRef = weakref(b.units[1])
	var target_ref: WeakRef = weakref(target)
	target = null
	b = null
	_check(supporter_ref.get_ref() == null and target_ref.get_ref() == null, "releasing a battle frees linked supporters and their beam targets")


func _check_grid_lanes_conditions() -> void:
	# A lane that turns straight back along its own road leaves a dead-end stub enemies walk out and back.
	var reversals := []
	for s in Game.stages:
		for lane in [s["path"]] + (s.get("extra_paths", []) as Array):
			for i in range(1, lane.size() - 1):
				var d1 := Vector2(lane[i][0] - lane[i - 1][0], lane[i][1] - lane[i - 1][1])
				var d2 := Vector2(lane[i + 1][0] - lane[i][0], lane[i + 1][1] - lane[i][1])
				if is_zero_approx(d1.cross(d2)) and d1.dot(d2) < 0.0:
					reversals.append("%s at %s" % [s["id"], str(lane[i])])
	_check(reversals.is_empty(), "no stage lane doubles back on itself %s" % str(reversals))
	# Parallel roads one tile apart leave a strip no 2x2 creature fits in. Diagonal maps are exempt.
	var strips := []
	for s in Game.stages:
		var diagonal := false
		for lane in [s["path"]] + (s.get("extra_paths", []) as Array):
			for i in range(1, lane.size()):
				diagonal = diagonal or (lane[i][0] != lane[i - 1][0] and lane[i][1] != lane[i - 1][1])
		if diagonal:
			continue
		var sb = Battle.new()
		sb.setup(s, Game.bench_machines(), 1)
		var usable := {}
		for c in sb.placement_cells:
			for y in Battle.FOOTPRINT.y:
				for x in Battle.FOOTPRINT.x:
					usable[c + Vector2i(x, y)] = true
		for y in Battle.GRID_SIZE.y:
			for x in Battle.GRID_SIZE.x:
				var c := Vector2i(x, y)
				if sb.blocked_cells.has(c) or usable.has(c):
					continue
				var between: bool = (sb.blocked_cells.has(c + Vector2i.LEFT) and sb.blocked_cells.has(c + Vector2i.RIGHT)) \
					or (sb.blocked_cells.has(c + Vector2i.UP) and sb.blocked_cells.has(c + Vector2i.DOWN))
				if between and sb.cell_center([x, y]).distance_to(sb.path[sb.path.size() - 1]) > 60.0:
					strips.append("%s at %s" % [s["id"], str(c)])
	_check(strips.is_empty(), "no stage has a one-tile strip between roads %s" % str(strips))
	# On 3B the second lane is 320 px shorter, so an enemy there can lead while having walked less.
	var lb = Battle.new()
	lb.setup(Game.stage_by_id("sw3b"), Game.bench_machines(), 5)
	var lu = lb.units[0]
	lu.pos = Vector2(200, 200)
	var walked := Battle.Enemy.new()
	walked.lane = 0
	walked.dist = 600.0
	var nearer := Battle.Enemy.new()
	nearer.lane = 1
	nearer.dist = 500.0
	for e in [walked, nearer]:
		e.pos = lu.pos + Vector2(10, 0)
		e.hp = 100
		lb.enemies.append(e)
	lu.target_mode = "first"
	var first_pick = lb.pick_target(lu)
	lu.target_mode = "last"
	var last_pick = lb.pick_target(lu)
	_check(lb.lane_len(1) < lb.lane_len(0) and first_pick == nearer and last_pick == walked, "first and last targeting rank enemies by distance left to the reactor across lanes")
	Game.new_game(["A", "B", "C"])
	var st := Game.stage_by_id("nw1")
	var b = Battle.new()
	b.setup(st, Game.bench_machines(), 99)
	b.charge = 100000
	var u = b.units[0]
	var before: float = b.stat_damage(u)
	var range_before: float = b.stat_range(u)
	var cell: Vector2i = Bot.best_cell(b, u)
	var charge_before: int = b.charge
	var cost: int = b.deploy_cost(u)
	_check(b.act("deploy", {"unit": 0, "cell": _cell_args(cell)}) and u.pos == b.placement_position(cell)
		and b.charge == charge_before - cost, "grid deployment snaps to a footprint and spends Charge once")
	_check(is_equal_approx(b.stat_damage(u), before) and is_equal_approx(b.stat_range(u), range_before), "terrain no longer grants vent damage or range bonuses")
	var rejected := true
	charge_before = b.charge
	for overlap in [cell, cell + Vector2i(1, 0), cell + Vector2i(0, 1), cell + Vector2i(1, 1)]:
		rejected = rejected and not b.act("deploy", {"unit": 1, "cell": _cell_args(overlap)})
	for outside in [Vector2i(-1, 0), Vector2i(23, 4), Vector2i(4, 15), Vector2i(100, 100)]:
		rejected = rejected and not b.act("deploy", {"unit": 1, "cell": _cell_args(outside)})
	var road: Vector2i = b.blocked_cells.keys()[0]
	rejected = rejected and not b.act("deploy", {"unit": 1, "cell": _cell_args(road)})
	_check(rejected and b.charge == charge_before and not b.units[1].deployed and b.occupied_cells.size() == 4,
		"overlapping, path and out-of-bounds placements never spend Charge or occupy cells")
	var next: Vector2i = _cell_near(b, u.pos)
	_check(b.act("deploy", {"unit": 1, "cell": _cell_args(next)}) and b.occupied_cells.size() == 8,
		"neighboring creatures have separate footprints")
	var insufficient = Battle.new()
	insufficient.setup(st, Game.bench_machines(), 99)
	insufficient.charge = 0
	_check(not insufficient.deploy(insufficient.units[0], cell) and insufficient.occupied_cells.is_empty(), "unaffordable drops leave the creature in reserve")
	var all_maps := true
	var full_bench := Game.bench_machines().duplicate(true)
	while full_bench.size() < Game.bench_size():
		full_bench.append(Game.make_machine("Na", "Grid tester"))
	for stage in Game.stages:
		var grid = Battle.new()
		grid.setup(stage, full_bench, 99)
		grid.charge = 1000000
		all_maps = all_maps and grid.placement_cells.size() > 20
		for creature in grid.units:
			var spot: Vector2i = Bot.best_cell(grid, creature)
			all_maps = all_maps and spot.x >= 0 and grid.deploy(creature, spot)
	_check(all_maps, "all 49 maps offer open ground and can fit a full squad of eight")

	var lanes_stage := Game.stage_by_id("n3")
	var b2 = Battle.new()
	b2.setup(lanes_stage, Game.bench_machines(), 5)
	var lane_counts := {}
	for w in b2.waves:
		for g in w["groups"]:
			lane_counts[int(g.get("lane", 0))] = true
	_check(b2.lanes.size() == 2 and lane_counts.size() == 2, "each region's last two stages have two lanes and both get enemies")

	var m1 := Game.roll_mutators(Game.stage_by_id("n2"), 1234, 3)
	var m2 := Game.roll_mutators(Game.stage_by_id("n2"), 1234, 3)
	_check(m1 == m2 and m1.size() >= 1, "conditions are decided by the seed (%s)" % str(m1))

	var b3 = Battle.new()
	b3.setup(st, Game.bench_machines(), 99, 0)
	# Progress elsewhere must never inflate this stage's enemies, traits or Charge economy.
	for done in Game.stages.slice(0, 24):
		Game.save["cleared"][done["id"]] = true
	Game.save["route"] = ["nw"]
	var b4 = Battle.new()
	b4.setup(st, Game.bench_machines(), 99, 0)
	_check(is_equal_approx(b3.hp_mult, b4.hp_mult) and b3.waves == b4.waves and is_equal_approx(b3.econ_f, b4.econ_f) and b3.charge == b4.charge,
		"clearing other stages does not change a replay's HP, enemy traits, waves or Charge economy")
	var later = Battle.new()
	later.setup(Game.stage_by_id("nw1b"), Game.bench_machines(), 99, 0)
	_check(later.hp_mult > b4.hp_mult, "the next stage gets harder through its own settings")
	var late_region = Battle.new()
	late_region.setup(st, Game.bench_machines(), 99, 6)
	_check(late_region.waves.size() > b4.waves.size(), "later regions still use their harder wave sets")


func _check_upgrades() -> void:
	Game.new_game(["A", "B", "C"])
	var b = Battle.new()
	b.setup(Game.stage_by_id("nw1"), Game.bench_machines())
	b.charge = 100000
	var u = b.units[0]
	b.act("deploy", {"unit": 0, "cell": _cell_args(Bot.best_cell(b, u))})
	for i in 3:
		b.act("upgrade", {"unit": 0, "path": 0})
	for i in 3:
		b.act("upgrade", {"unit": 0, "path": 1})
	var ok_cross: bool = u.tiers[0] == 3 and u.tiers[1] == 2
	b.act("upgrade", {"unit": 0, "path": 0})
	_check(ok_cross and u.tiers[0] == 4 and u.tiers[1] == 2 and not b.upgrade_info(u, 1)["can"], "upgrade paths: one path to tier 4, the other capped at 2 (%s)" % str(u.tiers))
	var dmg_before: float = b.stat_damage(b.units[1])
	b.act("deploy", {"unit": 1, "cell": _cell_args(Bot.best_cell(b, b.units[1]))})
	b.act("upgrade", {"unit": 1, "path": 0})
	_check(b.stat_damage(b.units[1]) > dmg_before or b.upgrade_tiers(b.units[1]) == 1, "an upgrade is bought and applied")
	var spent: int = int(b.ledger_out.get("upgrade", 0))
	# Each path's own tier costs (or upgrades.json's), scaled by the run's economy factor (econ_f).
	var expected := 0
	for buy in [[0, 0, 0], [0, 0, 1], [0, 0, 2], [0, 1, 0], [0, 1, 1], [0, 0, 3], [1, 0, 0]]:
		var costs: Array = b.upgrade_paths(b.units[buy[0]])[buy[1]].get("costs", Game.upgrades["costs"])
		expected += roundi(float(costs[buy[2]]) * b.econ_f)
	_check(spent == expected, "upgrades charge the listed tier costs (%d spent, %d expected)" % [spent, expected])


func _check_draft_timing() -> void:
	Game.new_game(["A", "B", "C"])
	var b = Battle.new()
	b.setup(Game.stage_by_id("nw1"), Game.bench_machines())
	b.charge = 100000
	for i in 3:
		b.act("deploy", {"unit": i, "cell": _cell_args(Bot.best_cell(b, b.units[i]))})
	var offered_mid_wave := false
	var early_draft := false
	var t := 0
	while b.offer.is_empty() and t < 120000:
		if b.can_call_wave() and b.field_clear():
			b.act("wave")
		b.update(Battle.STEP)
		if not b.offer.is_empty() and not b.field_clear():
			offered_mid_wave = true
		if not b.offer.is_empty() and b.waves_cleared < b.draft_every():
			early_draft = true
		t += 1
	_check(not b.offer.is_empty() and b.field_clear() and not offered_mid_wave and not early_draft and b.waves_cleared == b.draft_every(),
		"the draft opens after wave %d (every %d waves), only once the field is clear" % [b.waves_cleared, b.draft_every()])
	_check(b.offer.size() == int(Game.econ["draft_size"]), "it offers %d cards" % b.offer.size())
	var first_offer: Array = b.offer.map(func(c): return c["id"])
	b.reroll()
	_check(b.offer.all(func(c): return not first_offer.has(c["id"])), "a reroll shows cards you haven't seen this stage")
	var card := func(id: String) -> Dictionary: return Game.cards.filter(func(c): return c["id"] == id)[0]
	var cls: String = b.units[0].cls
	var element_card: Dictionary = Game.cards.filter(func(c): return c["scope"] == cls and not (c.get("add_effects", []) as Array).is_empty())[0]
	_check(b.card_units(card.call("g_overdrive")).size() == b.units.size(), "an every-creature card strengthens the whole squad")
	_check(b.card_units(element_card).all(func(u): return u.cls == cls) and b.card_units(element_card).has(b.units[0]),
		"an element card strengthens only that element's creatures")
	_check(b.card_units(card.call("g_bulk")).is_empty(), "an economy card strengthens no single creature")
	b.act("wave")
	_check(b.offer.is_empty(), "calling the next wave closes the draft")
	var leaked_offer := false
	while b.wave_idx < 3 and t < 120000:
		if b.can_call_wave():
			b.act("wave")
		b.update(Battle.STEP)
		if not b.offer.is_empty() and not b.field_clear():
			leaked_offer = true
		t += 1
	_check(not leaked_offer, "no draft is ever open while enemies are on the field")


## New games start with 3 random companions: commons, different elements, at most one support creature.
func _check_starters() -> void:
	var rules: Dictionary = Game.starter_rules
	var trios := {}
	var bad := []
	for i in 300:
		var t := Game.roll_starters()
		trios[",".join(t)] = true
		var classes := {}
		var support := 0
		for id in t:
			var cd := Game.model(String(id))
			classes[cd["class"]] = true
			if (cd["passives"] as Array).any(func(p): return String(p.get("type", "")) == "aura"):
				support += 1
			if not (rules.get("rarities", ["common"]) as Array).has(String(cd["rarity"])):
				bad.append("%s is %s" % [id, cd["rarity"]])
		if Game.reactions_for(classes.keys()).is_empty():
			bad.append("%s has no reaction" % str(t))
		var late := t.filter(func(id): return (rules.get("late_bloomers", []) as Array).has(id)).size()
		if t.size() != int(rules.get("count", 3)) or classes.size() != t.size() or support > int(rules.get("max_support", 1)) or late > int(rules.get("max_late_bloomers", 99)):
			bad.append(",".join(t))
	_check(bad.is_empty(), "random starters: %d commons of different elements with a reacting pair, at most %d support and %d late bloomer (%s)" % [int(rules.get("count", 3)), int(rules.get("max_support", 1)), int(rules.get("max_late_bloomers", 99)), str(bad.slice(0, 3))])
	_check(trios.size() > 20, "starting trios vary (%d different in 300 rolls)" % trios.size())
	var pick := Game.roll_starters()
	Game.new_game(["A", "B", "C"], pick)
	_check(Game.bench_machines().map(func(m): return String(m["model"])) == pick and pick.all(func(id): return Game.has_met(String(id))),
		"a new game starts with the rolled trio (%s), all met" % ",".join(pick))
	Game.new_game(["A", "B", "C"], ["I", "Fu", "Ca"])
	var rec := Game.recommended_stage()
	var rt := Game.stage_type(rec)
	_check(Game.type_mult("halogen", rt) > 1.0 or Game.type_mult("carbon", rt) > 1.0, "the suggested first stage is one the squad counters (Sporefin, Buckyorb, Chalkshell -> %s)" % rec.get("name", "?"))


## Local sightings still follow their region. Rare and Legendary sightings can come from anywhere.
func _check_discoveries() -> void:
	Game.new_game(["A", "B", "C"], ["Na", "Fe", "Cl"])
	_check(Game.pending_find().is_empty() and Game.has_met("Fe") and not Game.has_met("Au"), "starters are met; no discovery is pending at the start")
	var roamers := Game.models.keys().filter(func(id): return Game.is_roaming(String(Game.model(id)["rarity"])))
	Game.save["dry_runs"] = 10
	var eligible_everywhere := true
	var sightings_everywhere := true
	var repeat_seed := -1
	for reg in Game.regions:
		var rid := String(reg["id"])
		var residents := Game.region_residents(rid)
		var pool := Game.habitat(rid)
		eligible_everywhere = eligible_everywhere and not residents.is_empty()
		for id in residents:
			var creature := Game.model(id)
			eligible_everywhere = eligible_everywhere and creature["class"] == reg["type"] and not roamers.has(id)
		for id in roamers:
			eligible_everywhere = eligible_everywhere and pool.has(id)
		var rare := false
		var legendary := false
		for seed_value in 400:
			var id := Game.roll_sighting(rid, seed_value)
			if id == "":
				continue
			if rid == "nw" and repeat_seed < 0:
				repeat_seed = seed_value
			var creature := Game.model(id)
			var rarity := String(creature["rarity"])
			rare = rare or (rarity == "rare" and creature["class"] != reg["type"])
			legendary = legendary or (rarity == "legendary" and creature["class"] != reg["type"])
			sightings_everywhere = sightings_everywhere and Game.owned_count(id) == 0 and (
				Game.is_roaming(rarity) or (rarity == "common" and creature["class"] == reg["type"]))
		sightings_everywhere = sightings_everywhere and rare and legendary
	_check(eligible_everywhere and not roamers.is_empty(), "every Rare and Legendary build is eligible in every region and excluded from local guide counts")
	_check(sightings_everywhere, "fresh regions roll local Commons and roaming Rares and Legendaries, excluding owned builds")
	_check(repeat_seed >= 0 and Game.roll_sighting("nw", repeat_seed) == Game.roll_sighting("nw", repeat_seed), "a run's wild creature is the same for the same seed")
	var res := _win("nw1")
	_check((res["discovery"] as Dictionary).is_empty() and Game.pending_find().is_empty(), "clearing a stage no longer hands out a creature")
	_win("nw1b")
	var uncommon := Game.habitat("nw").filter(func(id): return Game.model(id)["rarity"] == "uncommon")
	_check(not uncommon.is_empty() and uncommon.all(func(id): return Game.model(id)["class"] == "transition"),
		"two cleared stages still unlock local Uncommon builds")
	Game.save["dry_runs"] = 0
	var hits := 0
	for seed_value in 400:
		if Game.roll_sighting("nw", seed_value) != "":
			hits += 1
	Game.save["dry_runs"] = 2
	var pity_hits := 0
	for seed_value in 400:
		if Game.roll_sighting("nw", seed_value) != "":
			pity_hits += 1
	Game.save["dry_runs"] = 80
	var capped := 0
	for seed_value in 400:
		capped += int(Game.roll_sighting("nw", seed_value) != "")
	_check(hits > 55 and hits < 110 and pity_hits > hits and capped > pity_hits and capped < 235,
		"sightings start near one in five and cap near half after a long dry spell (%d, %d, %d of 400)" % [hits, pity_hits, capped])

	# Bringing one home.
	Game.new_game(["A", "B", "C"], ["Na", "Fe", "Cl"])
	Game.bank_scavenge({"state":"abandoned"}, "nw")
	Game.bank_scavenge({"state":"dead"}, "nw")
	Game.bank_scavenge({"state":"extracted", "kept":3}, "nw")
	_check(int(Game.save["dry_runs"]) == 1 and Game.pending_find().is_empty(), "only a completed dry outing counts toward the next sighting")
	Game.bank_scavenge({"state":"dead", "sighted":true}, "nw")
	Game.bank_scavenge({"state":"abandoned"}, "nw")
	_check(Game.roll_sighting("nw", repeat_seed) == "" and Game.save.sighting_rest, "seeing a creature starts a quiet outing even if the player never brought it home")
	var caller := Game.roll_sighting("nw", 10, true)
	_check(not caller.is_empty() and Game.roll_sighting("nw", 39, true) == caller and Game.owned_count(caller) == 0,
		"the colony has a consistent unowned caller even on a quiet outing")
	Game.bank_scavenge({"state":"extracted"}, "nw")
	_check(not Game.save.sighting_rest and Game.save.dry_runs == 0, "a quiet extraction restores normal sighting odds")
	var first: Dictionary = Game.save.machines[0]
	_win("se1")
	var guaranteed := true
	for seed_value in 12:
		var newcomer := Game.model(Game.roll_sighting("se", seed_value, false, true))
		guaranteed = guaranteed and newcomer.get("class") == Game.region("se").type and newcomer.get("rarity") == "common"
	_check(guaranteed, "a supply trip in an unfamiliar region has a local companion to find")
	Game.bank_scavenge({"state": "extracted", "kept": 3, "creature": "Cu", "partner_id": first.id}, "nw")
	_check(Game.companion_memory(first) == "Befriended " + Game.model_name("Cu") and Game.companion_memory(Game.save.machines[1]).is_empty(),
		"only the companion that helped the newcomer remembers the trip")
	_check(Game.roll_sighting("se", 1, false, true).is_empty(), "the quiet outing after a sighting applies to supply trips too")
	var find := Game.pending_find()
	_check(find.get("model") == "Cu" and find.get("region") == "nw" and bool(find.get("new", false)) and Game.has_met("Cu") and int(Game.save["dry_runs"]) == 0,
		"a calmed creature brought to the beacon waits at camp as a new species")
	Game.save["dry_runs"] = 10
	Game.bank_scavenge({"state":"extracted"}, "nw")
	var again := true
	for seed_value in 200:
		again = again and Game.roll_sighting("nw", seed_value) != "Cu"
	_check(again, "a creature waiting at camp doesn't turn up again")
	Game.let_go()
	Game.bank_scavenge({"kept": 0, "creature": "Cu"}, "nw")
	_check(Game.pending_find().get("model") == "Cu" and not bool(Game.pending_find().get("new", true)), "meeting a let-go creature again isn't called a new species")
	for m in Game.save["machines"]:
		m["level"] = 40
	var m := Game.befriend("Forge")
	_check(m.get("model") == "Cu" and int(m["level"]) == 1 and float(m["xp"]) == 0.0 and (Game.save["bench"] as Array).has(m["id"]), "a named companion starts at level 1 and joins a squad with room")
	while (Game.save["bench"] as Array).size() < Game.bench_size():
		var extra := Game.make_machine("Li", "Bench")
		Game.save["machines"].append(extra)
		Game.save["bench"].append(extra["id"])
	Game.bank_scavenge({"kept": 0, "creature": "Ti"}, "nw")
	m = Game.befriend("Wing")
	_check(Game.owned_count("Ti") == 1 and not (Game.save["bench"] as Array).has(m["id"]) and (Game.save["bench"] as Array).size() == Game.bench_size(), "a full squad still keeps the companion in the roster")

	# In a run: the wild creature sits away from the start, calms when stood beside, and comes home only on extraction.
	var cfg: Dictionary = Game.scavenge
	var x = ScavengeSim.new(cfg, 9, "transition", 0, "Ni")
	_check(not x.wild.is_empty() and x.level.is_open(x.level.cell_at(x.wild["pos"])) and x.wild["pos"].distance_to(x.start_pos()) > 4.0, "the wild creature waits in a room away from the crash site")
	x.enemies.clear()
	x.pos = x.wild["pos"] + Vector2(0.8, 0)
	x.step(0.05, Vector2.ZERO)
	_check(x.wild["ambushed"] and x.enemies.size() == (cfg["discovery"]["ambush_pack"] as Array).size(), "getting close draws a pack out of the dark")
	_check(x.enemies.all(func(enemy): return x.pos.distance_to(enemy.pos) > 5.0 and not x.level.line_of_sight(x.pos, enemy.pos)),
		"wild encounters give the player warning instead of spawning a pack on the creature")
	x.enemies.clear()
	for i in ceili(float(cfg["discovery"]["calm_seconds"]) / 0.05) + 2:
		x.step(0.05, Vector2.ZERO)
	_check(x.wild["calmed"] and x.calm_progress() == 1.0, "standing beside it for a few seconds calms it")
	x.yaw = 0
	x.wild["pos"] = x.pos + x.forward()
	for turn in 2:
		for tick in 120:
			x._update_wild(0.05)
		var offset: Vector2 = x.wild["pos"] - x.pos
		_check(offset.dot(x.forward()) < -2.5, "the bonded creature settles behind the player after turn %d" % turn)
		x.yaw += PI
	var dead = ScavengeSim.new(cfg, 9, "transition", 0, "Ni")
	dead.wild["calmed"] = true
	dead.hp = 1
	dead._hurt(5, dead.pos)
	_check(dead.result()["creature"] == "" and dead.result()["calmed"], "a calmed creature is lost if the survivor falls")
	x.pos = x.exit_pos()
	for i in ceili(float(cfg["extract_seconds"]) / 0.05) + 1:
		# The waves at the beacon are fought off.
		x.enemies.clear()
		x.step(0.05, Vector2.ZERO)
	_check(x.state == "extracted" and x.result()["creature"] == "Ni", "extracting with a calmed creature brings it home")


## Clears a stage the way a won battle does (Game.apply_results), without playing it.
func _win(id: String) -> Dictionary:
	return Game.apply_results({"stage": Game.stage_by_id(id), "victory": true, "rows": [], "leftover": 0,
		"points": {}, "core_hp": 20, "core_max": 20, "waves_cleared": 15, "waves_total": 15})


func _first_stage(rid: String) -> Dictionary:
	return Game.region_stages(rid).filter(func(st): return String(st.get("requires", "")) == "")[0]


func _check_unlocks_and_discoveries() -> void:
	Game.new_game(["A", "B", "C"])
	var finale := Game.stage_by_id("beacon")
	var firsts := Game.regions.map(func(r): return _first_stage(String(r["id"])))
	_check(firsts.all(func(st): return Game.stage_unlocked(st)) and not Game.stage_unlocked(Game.stage_by_id("nw1b")) and not Game.stage_unlocked(finale),
		"a new game can head in any of the 8 directions; later stages and the beacon are locked")
	_win("nw1")
	_check(Game.wave_config(Game.stage_by_id("nw1")).count == 8 and Game.wave_config(Game.stage_by_id("nw1b")).count == 12
		and Game.wave_config(Game.stage_by_id("nw2")).count == Game.waves.ring1.count, "opening, patrol and Warden defenses have distinct lengths")
	_check(Game.pending_field_id() == "nw2" and Game.recommended_stage().get("id") == "nw2" and Game.cores() == 0,
		"the first victory opens the rescue before a core is recovered")
	_check(Game.current_region() == "nw" and not Game.stage_unlocked(Game.stage_by_id("nw1b")) and not Game.stage_unlocked(Game.stage_by_id("ne1")) and Game.stage_unlocked(Game.stage_by_id("nw1")),
		"the signal holds the next defense until Mara is safe and keeps cleared defenses replayable")
	_check(Game.unlock_hint(Game.stage_by_id("nw1b")).contains("Ridge Rescue"), "the next defense points to Mara's rescue")
	Game.save.erase("ridge_region")
	Game.adopt_save(Game.save_text())
	_check(Game.ridge_waiting("nw") and Game.pending_field_id() == "nw2", "a pre-core save resumes at the first signal")
	_check(Game.unlock_hint(Game.stage_by_id("ne1")).contains(String(Game.region("nw")["name"])), "a locked direction says which region to finish (%s)" % Game.unlock_hint(Game.stage_by_id("ne1")))
	_check(not Game.stage_unlocked(Game.stage_by_id("nw2")), "stages inside a region still unlock in order")
	var per_region := {}
	for st in Game.stages:
		per_region[st["region"]] = int(per_region.get(st["region"], 0)) + 1
	_check(per_region.size() == 9 and per_region["n"] == 6, "6 stages per region plus the finale (%d stages)" % Game.stages.size())
	var tw: Array = Game.econ["tier_waves"]
	_check(Game.wave_key(Game.stage_by_id("nw3b")) == String(tw[0]) and tw.size() == Game.regions.size(), "the first region uses the first wave set throughout, even its Behemoth stage (%s)" % Game.wave_key(Game.stage_by_id("nw3b")))
	_check(Game.scavenge["campaign_missions"].size() == 16, "two field orders for each campaign region")
	for rid in ["nw", "se", "n", "sw", "e", "w", "s", "ne"]:
		if rid != "nw":
			_win(rid + "1")
			_win(rid + "1b")
		for suffix in ["2", "3b"]:
			if suffix == "3b":
				_win(rid + "2b")
				_win(rid + "3")
			var id: String = rid + suffix
			if id != "nw2":
				_win(id)
			var stage := Game.stage_by_id(id)
			var chapter := Game.field_mission(id)
			var expected := Game.regions_completed() * 2 + (1 if suffix == "2" else 2)
			_check(chapter["chapter"] == expected and Game.field_mission_available(stage) and Game.recommended_stage() == stage, "chapter %d opens after %s" % [expected, id])
			if suffix == "2":
				_check(not Game.stage_unlocked(Game.stage_by_id(rid + "2b")), "field chapter precedes 2B")
			else:
				_check(Game.current_region() == rid and not Game.region_complete(rid) and not Game.stage_unlocked(finale), "3B alone cannot secure the region or open the finale")
			Game.bank_scavenge({"state":"dead", "field_mission":id}, rid)
			_check(Game.field_mission_available(stage), "a failed extraction leaves the chapter pending")
			var result := {"state":"extracted", "field_mission":id, "survivor":expected == 1, "kept":9}
			var before := Game.cells()
			var banked := Game.bank_scavenge(result, rid)
			var reserve := Game.stage_cost(finale) if expected == 16 else 2 * Game.stage_cost(_first_stage(rid))
			_check(banked == 9 + reserve and Game.cells() == before + banked and not Game.field_mission_available(stage), "a chapter banks its cells and signal reserve once")
			_check(Game.bank_scavenge(result, rid) == 9, "replays bank only the cells actually gathered")
			if expected == 1:
				_check(Game.recommended_stage().get("id") == "nw1b" and Game.stage_unlocked(Game.stage_by_id("nw1b")), "rescuing Mara opens stage 1B")
				_win("nw1b")
				_check(Game.stage_unlocked(stage), "the first Warden opens after 1B")
				_win(id)
				_check(Game.pending_field_id().is_empty() and Game.cores() == 1, "the first core does not ask for a second rescue")
		_check(Game.region_complete(rid), "region secured after the post-3B extraction")
	_check(Game.stage_unlocked(finale) and Game.recommended_stage() == finale, "chapter 16 opens the Beacon")
	# A pre-chapter save keeps every region already visited. Its last 3B still needs a field ending.
	Game.save.erase("field_story_version")
	Game._normalize()
	_check(Game.regions_completed() == 7 and Game.field_mission_available(Game.stage_by_id("ne3b")), "old saves resume at their final outstanding chapter")
	Game.save["cleared"]["beacon"] = true
	Game.save.erase("field_story_version")
	Game._normalize()
	_check(Game.regions_completed() == 8, "completed legacy campaigns keep their ending")
	# Saves from before: finished regions plus the one with the most progress make the route.
	Game.new_game(["A", "B", "C"])
	for id in ["n1", "n1b", "n2", "ne1", "sw1"]:
		Game.save["cleared"][id] = true
	Game.save.erase("route")
	Game._normalize()
	_check(Game.save["route"] == ["n"] and Game.current_region() == "n" and not Game.stage_unlocked(Game.stage_by_id("ne1b")),
		"an old save continues its furthest region; the others wait their turn (%s)" % str(Game.save["route"]))
	var playable := Game.type_order.filter(func(t): return Game.is_playable_type(t))
	_check(playable.size() == 8, "every class has at least one creature (%d of 8)" % playable.size())
	_check_discoveries()
	# Level scaling has diminishing returns, and the evolution levels are reachable.
	_check(Game.level_growth(1) == 0.0 and Game.level_growth(50) - Game.level_growth(25) < Game.level_growth(25) - Game.level_growth(1),
		"each level adds less than the one before (level_curve %s)" % str(Game.econ["level_curve"]))
	var to75 := 0.0
	for lv in range(1, 75):
		to75 += Game.xp_to_next(lv)
	_check(to75 < 40000.0, "Lv 75 (the last form) takes %d XP, reachable in a campaign" % roundi(to75))


## A save from before the one-region-at-a-time route can hold stages cleared in regions that never
## joined the route. Once its active region is secured, the command center must still point forward.
func _check_free_roam_saves() -> void:
	Game.new_game(["A", "B", "C"])
	for r in Game.regions:
		Game.save["cleared"][_first_stage(String(r["id"]))["id"]] = true
	for id in ["n1b", "n2", "n2b", "n3"]:
		Game.save["cleared"][id] = true
	Game.save["cores"][String(Game.region("n")["type"])] = true
	for key in ["route", "field_missions", "field_story_version"]:
		Game.save.erase(key)
	Game._normalize()
	_win("n3b")
	Game.bank_scavenge({"state": "extracted", "field_mission": "n3b"}, "n")
	var next := Game.recommended_stage()
	_check(Game.current_region() == "" and Game.regions_completed() == 1 and not Game.save["cleared"].has(next.get("id")) and Game.stage_unlocked(next),
		"with an old save's region secured, the suggested direction is a stage still to clear (%s)" % str(next.get("id")))
	# Following the command center from there reaches the ending.
	var steps := 0
	while not Game.save["cleared"].has("beacon") and steps < 80:
		steps += 1
		next = Game.recommended_stage()
		if Game.field_mission_available(next):
			Game.bank_scavenge({"state": "extracted", "field_mission": next["id"], "survivor": true}, String(next["region"]))
		elif next.is_empty() or Game.save["cleared"].has(next["id"]):
			break
		else:
			_win(String(next["id"]))
	_check(Game.save["cleared"].has("beacon") and Game.regions_completed() == 8,
		"an old save with every direction started finishes the campaign by following the command center (%d/8 regions after %d steps)" % [Game.regions_completed(), steps])
	# An edited or cut-off save can keep the chapter version and lose the chapter record.
	Game.new_game(["A", "B", "C"])
	Game.save.erase("field_missions")
	Game._normalize()
	for id in ["nw1", "nw1b", "nw2"]:
		_win(id)
	Game.bank_scavenge({"state": "extracted", "field_mission": "nw2", "survivor": true}, "nw")
	_check(Game.save.get("field_missions", {}).has("nw2"), "a save missing its chapter record can still bank a finished chapter")


## The stage screen banks a battle as it ends: a tab closed while the end banner shows must not lose
## the clear, or the cells a lost stage hands back.
func _check_stage_end_banked() -> void:
	# Not nw1: the replay checks log that stage, and run logs are shared between test processes.
	var stage := _first_stage("se")
	for victory: bool in [false, true]:
		# A fresh stake each time, so the check holds whatever a stage costs.
		Game.new_game(["A", "B", "C"])
		var paid := Game.pay_stage(stage)
		var spent := Game.cells()
		var screen = load("res://scripts/screens/stage_screen.gd").new()
		screen.main = get_parent()
		screen.params = {"stage": stage}
		add_child(screen)
		screen.battle.finish(victory)
		var banked: bool = paid and not Game.save.has("paid") and (Game.save["cleared"].has(stage["id"]) if victory else Game.cells() > spent)
		screen.free()
		_check(banked, "a %s stage is saved as it ends, before the results screen" % ("won" if victory else "lost"))


func _check_replay() -> void:
	# A bot run cut short with a retreat (also an action) still exercises every logged action type.
	Game.new_game(["A", "B", "C"])
	var log := RunLog.new()
	var id := Game.next_run_id()
	log.open(id, "nw1")
	var b = Battle.new()
	b.setup(Game.stage_by_id("nw1"), Game.bench_machines())
	b.logger = log.write
	b.log_start(id)
	var t := 0
	while not b.over and t < MAX_TICKS:
		Bot.step(b)
		if b.wave_idx >= 7 and b.field_clear():
			b.act("retreat")
			break
		b.update(Battle.STEP)
		t += 1
	log.close({"stage": "nw1", "victory": b.victory})
	var data := Replay.load_run(log.path)
	var r := Replay.run_headless(data)
	_check(r["match"], "replay of %s reproduces the run exactly (%d actions, tick %d)" % [id, (data["actions"] as Array).size(), b.tick])
	if not r["match"]:
		print("      expected %s\n      replayed %s" % [JSON.stringify(r["expected"]), JSON.stringify(r["actual"])])


func _check_save_location() -> void:
	# A branding change must still open the previous desktop/browser save directory.
	var legacy_dir := "godot/app_userdata/Towers" if OS.has_feature("web") or OS.has_feature("linuxbsd") else "Godot/app_userdata/Towers"
	var root := "/userfs" if OS.has_feature("web") else OS.get_data_dir()
	_check(ProjectSettings.globalize_path("user://save.json") == root.path_join(legacy_dir).path_join("save.json"),
		"Chemicality still uses the original Towers save location")
	_check(ProjectSettings.get_setting("application/config/custom_user_dir_name.web") == "godot/app_userdata/Towers",
		"browser saves retain the case-sensitive legacy user directory")


func _check_save_roundtrip() -> void:
	Game.new_game(["A", "B", "C"])
	Game.save["points"]["noble"] = 42
	Game.save["cores"]["alkali"] = true
	Game.bank_scavenge({"kept": 0, "creature": "Cu"}, "nw")
	Game.bank_scavenge({"kept": 0, "creature": "Ti"}, "nw")
	var finds: Array = (Game.save["finds"] as Array).duplicate(true)
	var before: Array = (Game.save["machines"] as Array).duplicate(true)
	Game.persist = true
	Game.save_path = "user://autotest_save.json"
	Game.save_game()
	Game.load_game()
	var after: Array = Game.save["machines"]
	var ok: bool = after.size() == before.size() and Game.points("noble") == 42 and Game.has_core("alkali") and Game.save["finds"] == finds and finds.size() == 2
	for i in mini(before.size(), after.size()):
		for key in ["id", "name", "type", "model", "level", "kills", "mvps"]:
			if before[i][key] != after[i][key] or typeof(before[i][key]) != typeof(after[i][key]):
				ok = false
				print("  mismatch %s.%s: %s vs %s" % [before[i]["name"], key, before[i][key], after[i][key]])
	DirAccess.remove_absolute(ProjectSettings.globalize_path(Game.save_path))
	Game.persist = false
	Game.save_path = Game.SAVE_PATH
	_check(ok, "save round-trip preserves creatures, salvage, cores and the pending reveal queue")


## A cloud save replaces this one on disk without being uploaded back as a new save.
func _check_cloud_adopt() -> void:
	Game.new_game(["A", "B", "C"])
	_win("nw1")
	_win("nw2b")
	var cloud_text := Game.save_text()
	Game.new_game(["D", "E", "F"])
	var uploads := [0]
	var count := func(): uploads[0] += 1
	Game.saved.connect(count)
	Game.persist = true
	Game.save_path = "user://autotest_cloud.json"
	var adopted := Game.adopt_save(cloud_text)
	var on_disk := FileAccess.get_file_as_string(Game.save_path)
	Game.save_game()
	var rejected := not Game.adopt_save("{}") and not Game.adopt_save("not json")
	Game.saved.disconnect(count)
	DirAccess.remove_absolute(ProjectSettings.globalize_path(Game.save_path))
	Game.persist = false
	Game.save_path = Game.SAVE_PATH
	_check(adopted and Game.save["machines"][0]["name"] == "A" and Game.save["machines"][0]["id"] is int and on_disk.contains("\"A\""),
		"a cloud save replaces the local one on disk with numbers restored")
	_check(uploads[0] == 1, "adopting a cloud save doesn't upload it back; a normal save does")
	_check(rejected and Game.save["machines"][0]["name"] == "A", "an empty or unreadable cloud save leaves the current save alone")
	_check(Game.save_summary(cloud_text) == "2 stages cleared, 3 creatures", "a save summary counts cleared stages and creatures (%s)" % Game.save_summary(cloud_text))


## A save that names a creature whose data file is gone loads with its class's first creature.
func _check_missing_creature() -> void:
	Game.new_game(["A", "B", "C"])
	Game.save["machines"][0]["model"] = "Zz"
	Game.persist = true
	Game.save_path = "user://autotest_missing.json"
	Game.save_game()
	Game.load_game()
	var m: Dictionary = Game.save["machines"][0]
	DirAccess.remove_absolute(ProjectSettings.globalize_path(Game.save_path))
	Game.persist = false
	Game.save_path = Game.SAVE_PATH
	_check(m["model"] == Game.default_model(String(m["type"])), "a removed creature falls back to %s on load" % Game.default_model(String(m["type"])))


func _check_migration() -> void:
	var v1 := {"version": 1, "next_id": 4, "total_stages": 2, "stages_since_drop": 2, "cleared": {"nw1": true}, "log": ["x"],
		"bench": [1, 2, 3], "machines": [
			{"id": 1, "name": "Orla", "type": "alkali", "element": "Na", "level": 6, "xp": 10.0, "kills": 82, "damage": 1.0, "stages_cleared": 2, "mvps": 1, "deployments": 2},
			{"id": 2, "name": "Bramble", "type": "transition", "element": "Cu", "level": 5, "xp": 3.0, "kills": 45, "damage": 1.0, "stages_cleared": 2, "mvps": 0, "deployments": 2},
			{"id": 3, "name": "Odd", "type": "noble", "element": "Zz", "level": 1, "xp": 0.0, "kills": 0, "damage": 0.0, "stages_cleared": 0, "mvps": 0, "deployments": 0}]}
	Game.save_path = "user://autotest_v1.json"
	var f := FileAccess.open(Game.save_path, FileAccess.WRITE)
	f.store_string(JSON.stringify(v1))
	f.close()
	Game.load_game()
	var ms: Array = Game.save["machines"]
	var ok: bool = int(Game.save["version"]) == Game.SAVE_VERSION and ms[0]["model"] == "Na" and ms[1]["model"] == "Cu" \
		and ms[2]["model"] == Game.default_model("noble") and int(ms[0]["level"]) == 6 and not Game.save.has("stages_since_drop") \
		and Game.points("alkali") == 0 and Game.cores() == 0
	DirAccess.remove_absolute(ProjectSettings.globalize_path(Game.save_path))
	Game.save_path = Game.SAVE_PATH
	_check(ok, "v1 save migrates: Na/Cu keep their element, unknown element falls back to %s" % Game.default_model("noble"))


## Existing progress earns its fixed rewards once; preserve any already pending exploration find.
func _check_discovery_migration() -> void:
	Game.new_game(["A", "B", "C"], ["Na", "Fe", "Cl"])
	Game.save["version"] = 2
	Game.save.erase("finds")
	Game.save["explore"] = {"nw": 3}
	Game.save["found"] = {"model": "Ti", "region": "nw", "new": true}
	Game.save["cleared"] = {"nw1": true, "nw1b": true, "nw2b": true, "nw3b": true}
	var original: Array = (Game.save["machines"] as Array).duplicate(true)
	Game.save_path = "user://autotest_discovery_migration.json"
	var f := FileAccess.open(Game.save_path, FileAccess.WRITE)
	f.store_string(JSON.stringify(Game.save))
	f.close()
	Game.load_game()
	var finds: Array = (Game.save["finds"] as Array).duplicate(true)
	_check(Game.save["machines"] == original and finds.map(func(find): return String(find["model"])) == ["Ti", "Cu", "Au"] and not Game.save.has("explore") and not Game.save.has("found"),
		"v2 save keeps owned creatures and the pending find, then queues unowned past rewards without duplicates")
	Game.persist = true
	Game.save_game()
	Game.load_game()
	_check(Game.save["finds"] == finds and int(Game.save["version"]) == Game.SAVE_VERSION, "migration survives a second load without granting rewards twice")
	Game.let_go()
	Game.save_game()
	Game.load_game()
	_check(Game.pending_find().get("model") == "Cu" and (Game.save["finds"] as Array).size() == 2, "letting a migrated reward go stays resolved after reload")
	DirAccess.remove_absolute(ProjectSettings.globalize_path(Game.save_path))
	Game.persist = false
	Game.save_path = Game.SAVE_PATH
	# A deleted creature cannot leave a broken modal in either save format.
	Game.save["finds"].append({"model": "Zz", "region": "nw"})
	Game._normalize()
	_check((Game.save["finds"] as Array).size() == 2, "pending discoveries of removed creatures are discarded safely")


func _check_defeat() -> void:
	# Nobody deployed: waves must leak, drain the core, and end the stage as a loss.
	Game.new_game(["A", "B", "C"])
	var b = Battle.new()
	b.setup(Game.stages[0], Game.bench_machines())
	var t := 0
	while not b.over and t < MAX_TICKS:
		if b.can_call_wave():
			b.act("wave")
		b.update(Battle.STEP)
		t += 1
	var res := Game.apply_results(b.summary())
	_check(b.over and not b.victory and b.core_hp == 0 and not res["victory"], "core-lost path (ended at wave %d)" % b.wave_idx)


# --- creatures --------------------------------------------------------------

## Each creature at level 5 with one path at tier 4 (its capstone) and the other at tier 2, next to an
## ally, through 4 quick waves; fires its active once. Catches broken creatures fast.
## --creature=K (or --model=K) runs just one.
func _suite_creatures() -> void:
	var only := String(opts.get("creature", opts.get("model", "")))
	if only != "" and not Game.models.has(only):
		_check(false, "no creature '%s' (is data/creatures/%s.json valid? see the warnings above)" % [only, only])
	for id in Game.models:
		if only != "" and id != only:
			continue
		var paths: Array = Game.model(String(id))["upgrades"]
		for p in range(-1, 0) if paths.is_empty() else range(paths.size()):
			var r := _machine_scenario(String(id), p)
			var upgraded: bool = r["tiers"] == [0, 0] if p < 0 else r["tiers"][p] == 4
			var ok: bool = r["damage"] > 0.0 and upgraded and r["active"]
			# An aura must reach and buff the ally deployed beside it (support damage needs the ally to land hits).
			if r["aura"]:
				ok = ok and r["ally_buffed"]
			_check(ok, "%-3s %-11s %s: %d dmg, %d kills%s%s" % [id, Game.model_name(String(id)), r["capstone"], roundi(r["damage"]), r["kills"],
				(", %d support" % roundi(r["support"]) if r["support"] > 0.0 else (", aura buffs ally" if r["ally_buffed"] else (", AURA NEVER REACHED ALLY" if r["aura"] else ""))), "" if r["active"] else ", ACTIVE NEVER FIRED"])


func _machine_scenario(model_id: String, path: int) -> Dictionary:
	Game.new_game(["A", "B", "C"])
	Game.save["machines"] = []
	Game.save["bench"] = []
	var ally := Game.default_model("transition") if Game.model(model_id)["class"] != "transition" else Game.default_model("alkali")
	for spec in [[model_id, 5], [ally, 1]]:
		var m := Game.make_machine(String(spec[0]), String(spec[0]))
		m["level"] = int(spec[1])
		Game.save["machines"].append(m)
		Game.save["bench"].append(m["id"])
	var b = Battle.new()
	b.setup(Game.stage_by_id("nw1"), Game.bench_machines(), 4242)
	b.charge = 100000
	var u = b.units[0]
	b.act("deploy", {"unit": 0, "cell": _cell_args(Bot.best_cell(b, u))})
	b.act("deploy", {"unit": 1, "cell": _cell_args(_cell_near(b, u.pos))})
	var capstone := "fixed kit"
	if path >= 0:
		capstone = "capstone " + String(b.upgrade_paths(u)[path]["tiers"][3]["name"])
		for i in 4:
			b.act("upgrade", {"unit": 0, "path": path})
		for i in 2:
			b.act("upgrade", {"unit": 0, "path": 1 - path})
	var used_active := false
	var ally_buffed := false
	var buddy = b.units[1]
	for t in 2700:
		if b.can_call_wave() and b.wave_idx < 4:
			b.act("wave")
		# Strong creatures kill enemies on the tick they enter range, so try as they approach.
		if not used_active and _approaching(b, u):
			used_active = b.act("active", {"unit": 0})
		b.update(Battle.STEP)
		if buddy.supporters.has(u) and buddy.buff_dmg + buddy.buff_range + buddy.buff_rate + buddy.buff_crit > 0.0:
			ally_buffed = true
		if b.over:
			break
	return {"damage": u.damage, "kills": u.kills, "support": u.support, "tiers": u.tiers, "active": used_active, "capstone": capstone,
		"aura": b.has_aura(u), "ally_buffed": ally_buffed}


func _approaching(b, u) -> bool:
	var r: float = b.stat_range(u) + 40.0
	for e in b.enemies:
		if e.alive and u.pos.distance_to(e.pos) <= r:
			return true
	return false


func _cell_args(cell: Vector2i) -> Array:
	return [cell.x, cell.y]


func _cell_near(b, pos: Vector2) -> Vector2i:
	var best := Vector2i(-1, -1)
	var bd := INF
	for cell in b.placement_cells:
		var distance: float = b.placement_position(cell).distance_to(pos)
		if b.can_deploy_at(cell) and distance < bd:
			bd = distance
			best = cell
	return best


# --- natives, bosses, relocation, pressures, salvage replays, the daily ------------------------

const DefenseSfx = preload("res://scripts/battle/defense_sfx.gd")


## A defense in the region of `cls`, as the Nth region started, with one creature deployed.
func _region_battle(cls: String, tier: int, opts := {}):
	Game.new_game(["A", "B", "C"])
	var rid := String(Game.regions.filter(func(r): return r["type"] == cls)[0]["id"])
	var b = Battle.new()
	b.setup(_first_stage(rid), Game.bench_machines(), 777, tier, opts)
	b.charge = 100000
	# Right beside the lane, where natives and bosses can reach it.
	b.act("deploy", {"unit": 0, "cell": _cell_args(_cell_near(b, b.pos_at(b.lane_len(0) * 0.4, 0)))})
	return b


func _spawn_enemy(b, kind: String, etype: String, wave := 6):
	b._spawn({"kind": kind, "wave": wave, "etype": etype, "elite": false, "boss": kind in ["titan", "warden", "behemoth", "colossus"], "affixes": []})
	var e = b.enemies[-1]
	e.max_hp = 1000000.0
	e.hp = e.max_hp
	e.speed = 0.0
	return e


## The lane distance closest to a point, to stand an enemy next to a creature.
func _dist_near(b, pos: Vector2) -> float:
	var best := 0.0
	var bd := INF
	var d := 0.0
	while d < b.lane_len(0):
		var gap: float = b.pos_at(d, 0).distance_to(pos)
		if gap < bd:
			bd = gap
			best = d
		d += 2.0
	return best


func _stand(b, e, pos: Vector2) -> void:
	e.dist = _dist_near(b, pos)
	e.pos = b.pos_at(e.dist, e.lane)


func _check_natives() -> void:
	for t in Game.type_order:
		var nt: Dictionary = Game.native_traits.get(t, {})
		_check(nt.has("id") and nt.has("name") and String(nt.get("desc", "")) != "", "%s natives have a trait with a name and description" % t)
	_check(Game.native_from(1) > Game.native_from(2) and Game.native_from(2) > Game.native_from(3) and Game.native_from(3) > 1, "native traits arrive earlier in later rings")
	var steps: Array = Game.econ["tier_hp"]
	var rising := steps.size() == Game.regions.size() and float(steps[0]) == 1.0
	var keys: Array = Game.econ["tier_waves"]
	for i in range(1, steps.size()):
		var toughness := float(steps[i]) * float(Game.waves[keys[i]]["hp_scale"])
		rising = rising and toughness > float(steps[i - 1]) * float(Game.waves[keys[i - 1]]["hp_scale"])
	_check(rising, "every region started later is tougher than the one before it (tier_hp x wave set)")

	# A save's first region keeps its natives and bosses plain, starting with the opening defense.
	Game.new_game(["A", "B", "C"])
	var opening = Battle.new()
	opening.setup(_first_stage("n"), Game.bench_machines(), 777)
	var plain_native = _spawn_enemy(opening, "crawler", opening.region_type, 12)
	var plain_boss = _spawn_enemy(opening, "titan", opening.region_type, 12)
	_check(opening.gentle and plain_native.trait_id == "" and plain_boss.mech.is_empty(), "the opening defense has no native traits or boss mechanics")

	var b = _region_battle("alkali", 3)
	var u = b.units[0]
	var from: int = b.native_from
	var early = _spawn_enemy(b, "crawler", "alkali", from - 1)
	var native = _spawn_enemy(b, "crawler", "alkali", from)
	var visitor = _spawn_enemy(b, "crawler", "noble", from)
	var boss = _spawn_enemy(b, "warden", "alkali", from)
	_check(not b.gentle and from == Game.native_from(2) and early.trait_id == "" and native.trait_id == "volatile" and visitor.trait_id == ""
		and boss.trait_id == "" and String(boss.mech.get("id", "")) == "rally", "only the region's own natives carry its trait, from the ring's wave; bosses get a mechanic instead")
	# Every stage of a save's first region stays plain, whenever it is played.
	var second = Battle.new()
	second.setup(Game.stage_by_id("n3b"), Game.bench_machines(), 777, 0)
	_check(second.gentle and _spawn_enemy(second, "crawler", second.region_type, 12).trait_id == ""
		and _spawn_enemy(second, "behemoth", second.region_type, 12).mech.is_empty(), "the rest of a save's first region has no native traits or boss mechanics either")
	native.split = 1
	_stand(b, native, u.pos)
	var guard_radius := float(native.trait_def["radius"])
	_check(native.pos.distance_to(u.pos) <= guard_radius, "test setup: the native stands within its burst of the creature")
	b._kill(native, u)
	var child = b.enemies[-1]
	var dazed: float = u.daze_time
	_check(dazed > 0.0 and child.trait_id == "volatile", "a Volatile native dazes creatures near where it dies, and its split young inherit the trait")
	_stand(b, child, u.pos)
	b._kill(child, u)
	_check(is_equal_approx(u.daze_time, dazed), "a creature just dazed shrugs off the next burst")
	var target = _spawn_enemy(b, "crawler", "noble", from)
	_stand(b, target, u.pos)
	var shots: int = u.shot_count
	var hp_before: float = target.hp
	for i in 20:
		b._update_unit(u, Battle.STEP)
	_check(u.shot_count == shots and target.hp == hp_before and not b.use_active(u), "a dazed creature can't attack or use its active")
	for i in 400:
		b.update(Battle.STEP)
	_check(u.daze_time <= 0.0 and target.hp < hp_before, "the daze wears off and the creature attacks again")

	b = _region_battle("alkaline", 3)
	native = _spawn_enemy(b, "crawler", "alkaline")
	native.speed = 30.0
	b._update_enemies(Battle.STEP)
	var calm: float = native.speed
	native.hp = native.max_hp * (float(native.trait_def["threshold"]) + 0.05)
	b._update_enemies(Battle.STEP)
	var still_calm: bool = is_equal_approx(native.speed, calm)
	native.hp = native.max_hp * (float(native.trait_def["threshold"]) - 0.05)
	b._update_enemies(Battle.STEP)
	var flared: float = native.speed
	b._update_enemies(Battle.STEP)
	_check(is_equal_approx(calm, 30.0) and is_equal_approx(flared, 30.0 * (1.0 + float(native.trait_def["speed"]))) and flared > calm and still_calm and is_equal_approx(native.speed, flared), "a Flaring native speeds up once, at low health")

	b = _region_battle("transition", 3)
	u = b.units[0]
	native = _spawn_enemy(b, "crawler", "transition")
	native.max_hp = 100.0
	native.hp = 100.0
	var capped: float = b.deal(u, native, 100000.0)
	_check(is_equal_approx(capped, 100.0 * float(native.trait_def["cap"])) and capped < 100.0 and native.alive, "no single hit takes more than the Tempered cap of a native's health")
	b.deal(u, native, 100000.0, true)
	_check(not native.alive, "damage over time ignores the Tempered cap")

	b = _region_battle("metalloid", 3)
	u = b.units[0]
	u.passives = [{"type": "aura", "radius": 90.0, "damage": 0.5, "range": 0.0, "crit": 0.0, "rate": 0.0, "strength": 1.0}]
	b.act("deploy", {"unit": 1, "cell": _cell_args(_cell_near(b, u.pos + Vector2(40, 0)))})
	native = _spawn_enemy(b, "crawler", "metalloid")
	_stand(b, native, u.pos)
	b.update(Battle.STEP)
	_check(u.jammed and b.units[1].deployed and not b.use_active(u) and b.units[1].buff_dmg == 0.0, "a Jamming native locks nearby actives and silences their auras")
	native.dist = 0.0
	native.pos = b.pos_at(0.0, 0)
	b.update(Battle.STEP)
	_check(not u.jammed and b.units[1].buff_dmg > 0.0, "the jam lifts once the native has moved on")

	b = _region_battle("carbon", 3)
	u = b.units[0]
	var pair_a = _spawn_enemy(b, "crawler", "carbon")
	var pair_b = _spawn_enemy(b, "crawler", "carbon")
	var loner = _spawn_enemy(b, "crawler", "carbon")
	pair_a.dist = 60.0
	pair_b.dist = 70.0
	loner.dist = 200.0
	b._update_enemies(Battle.STEP)
	var sheltered: float = b.deal(u, pair_a, 100.0)
	var exposed: float = b.deal(u, loner, 100.0)
	_check(pair_a.bonded and pair_b.bonded and not loner.bonded and is_equal_approx(sheltered, exposed * 0.7), "Bonded natives take 30% less while another is close")

	b = _region_battle("halogen", 3)
	u = b.units[0]
	var near_one = _spawn_enemy(b, "crawler", "halogen")
	var far_one = _spawn_enemy(b, "crawler", "halogen")
	near_one.pos = u.pos + Vector2(30, 0)
	far_one.pos = u.pos + Vector2(90, 0)
	var close_hit: float = b.deal(u, near_one, 100.0)
	var long_hit: float = b.deal(u, far_one, 100.0)
	_check(is_equal_approx(long_hit, close_hit * 0.65) and is_equal_approx(b.deal(u, far_one, 100.0, true), close_hit), "Shrouded natives shrug off part of a long shot, but not damage over time")

	b = _region_battle("noble", 3)
	u = b.units[0]
	native = _spawn_enemy(b, "crawler", "noble")
	visitor = _spawn_enemy(b, "crawler", "alkali")
	native.dist = 100.0
	for e in [native, visitor]:
		b._slow(e, 0.5, 2.0)
		b._stun(e, 1.0)
		b._apply_effect(u, e, {"type": "knockback", "distance": 30.0})
	_check(native.slow == 0.0 and native.stun_time == 0.0 and is_equal_approx(native.dist, 100.0) and visitor.slow == 0.5 and visitor.stun_time > 0.0, "Inert natives can't be slowed, stunned or knocked back; other enemies still can")

	b = _region_battle("radioactive", 3)
	u = b.units[0]
	native = _spawn_enemy(b, "crawler", "radioactive")
	_stand(b, native, u.pos)
	var rate: float = b.stat_rate(u)
	b._kill(native, u)
	b._update_threats(Battle.STEP)
	var fallout := float(native.trait_def["slow"])
	_check(b.hazards.size() == 1 and fallout > 0.0 and is_equal_approx(u.chill, fallout) and is_equal_approx(b.stat_rate(u), rate * (1.0 - fallout)), "an Irradiating native leaves fallout that slows the attacks of creatures in it")
	b._update_threats(10.0)
	b._update_threats(Battle.STEP)
	_check(b.hazards.is_empty() and u.chill == 0.0, "the fallout fades")
	for i in Battle.MAX_HAZARDS + 10:
		var extra = _spawn_enemy(b, "crawler", "radioactive")
		b._kill(extra, u)
	_check(b.hazards.size() == Battle.MAX_HAZARDS, "fallout patches are capped")

	Game.new_game(["A", "B", "C"])
	var finale = Battle.new()
	finale.setup(Game.stage_by_id("beacon"), Game.bench_machines(), 777)
	var mixed := true
	for t in Game.type_order:
		mixed = mixed and _spawn_enemy(finale, "crawler", String(t), finale.native_from).trait_id == String(Game.native_traits[t]["id"])
	_check(mixed, "at the beacon every enemy carries its own element's trait")


func _check_boss_mechanics() -> void:
	var used := {}
	for key in Game.waves:
		if Game.waves[key] is Dictionary and Game.waves[key].has("boss"):
			used[String(Game.waves[key]["boss"])] = true
	for st in Game.stages:
		if st.has("boss"):
			used[String(st["boss"])] = true
	var ids := {}
	for kind in used:
		var mech: Dictionary = Game.boss_mechs.get(kind, {})
		ids[String(mech.get("id", ""))] = true
		_check(mech.has("id") and String(mech.get("desc", "")) != "", "the %s has a mechanic with a description" % kind)
	_check(ids.size() == used.size(), "every boss has a different mechanic")

	var b = _region_battle("alkali", 1)
	var u = b.units[0]
	var boss = _spawn_enemy(b, "titan", "alkali")
	boss.speed = 10.0
	_stand(b, boss, u.pos)
	boss.mech_cd = 0.0
	b._update_enemies(Battle.STEP)
	var held: float = boss.dist
	_check(boss.mech_windup > 0.0 and u.daze_time == 0.0, "the Titan rears up before it stomps")
	for i in 30:
		b._update_enemies(Battle.STEP)
	_check(is_equal_approx(boss.dist, held), "it holds still while it winds up")
	u.daze_guard = 5.0
	for i in 40:
		b._update_enemies(Battle.STEP)
	_check(u.daze_time > 0.0 and boss.mech_windup < 0.0 and boss.mech_cd > 0.0 and boss.dist > held, "the stomp dazes creatures in reach, even ones that just shook off a daze, then it walks on")
	boss.dist = 0.0
	boss.pos = b.pos_at(0.0, 0)
	boss.mech_cd = 0.0
	b._update_enemies(Battle.STEP)
	_check(boss.mech_windup < 0.0, "it doesn't stomp with nobody in reach")

	b = _region_battle("alkali", 3)
	boss = _spawn_enemy(b, "warden", "alkali", 15)
	b.wave_stats[15] = {"total": 1, "resolved": 0, "killed": 0, "leaked": 0, "done": false}
	b._update_enemies(Battle.STEP)
	_check(b.pending.is_empty(), "the Warden holds its pack back until it is hurt")
	boss.hp = boss.max_hp * 0.6
	b._update_enemies(Battle.STEP)
	var first_pack: int = b.pending.size()
	b._update_enemies(Battle.STEP)
	_check(first_pack >= 3 and first_pack <= 10 and b.pending.size() == first_pack and int(b.wave_stats[15]["total"]) == 1 + first_pack
		and b.pending.all(func(p): return int(p["wave"]) == 15 and not p["boss"]), "at 66% health the Warden calls one pack into its own wave")
	boss.hp = boss.max_hp * 0.1
	b._update_enemies(Battle.STEP)
	b._update_enemies(Battle.STEP)
	_check(b.pending.size() == 2 * first_pack and boss.mech_step == 2, "and a second at 33%, then no more")

	b = _region_battle("alkali", 6)
	u = b.units[0]
	boss = _spawn_enemy(b, "behemoth", "alkali")
	boss.speed = 12.0
	b._slow(boss, 0.5, 5.0)
	b.apply_dot(u, boss, 5.0, 5.0)
	boss.hp = boss.max_hp * 0.7
	var start: float = boss.dist
	b._update_enemies(Battle.STEP)
	_check(boss.charge_time > 0.0 and boss.slow == 0.0 and boss.dots.is_empty() and is_equal_approx(boss.dist - start, 12.0 * float(boss.mech["speed"]) * Battle.STEP) and float(boss.mech["speed"]) > 1.0, "the Behemoth shakes off slows and damage over time and charges")
	b._slow(boss, 0.5, 5.0)
	b._stun(boss, 2.0)
	_check(boss.slow == 0.0 and boss.stun_time == 0.0, "nothing holds it while it charges")
	for i in 200:
		b._update_enemies(Battle.STEP)
	b._slow(boss, 0.5, 5.0)
	_check(boss.charge_time <= 0.0 and boss.slow == 0.5 and boss.mech_step == 1, "the charge ends and it can be slowed again")

	Game.new_game(["A", "B", "C"])
	b = Battle.new()
	b.setup(Game.stage_by_id("beacon"), Game.bench_machines(), 777)
	b.charge = 100000
	for i in 2:
		b.act("deploy", {"unit": i, "cell": _cell_args(Bot.best_cell(b, b.units[i]))})
	boss = _spawn_enemy(b, "colossus", "noble")
	boss.damage_by[0] = 50.0
	boss.damage_by[1] = 900.0
	boss.mech_cd = 0.0
	b._update_enemies(Battle.STEP)
	_check(boss.mech_target == b.units[1] and b.units[1].daze_time == 0.0, "the Colossus marks the creature that has hurt it most")
	for i in 80:
		b._update_enemies(Battle.STEP)
	_check(b.units[1].daze_time > 2.0 and b.units[0].daze_time == 0.0 and boss.mech_target == null, "and knocks that one out")


func _check_relocation() -> void:
	var b = _solo_battle(String(Game.starters[0]))
	var u = b.units[0]
	b.act("upgrade", {"unit": 0, "path": 0})
	var tiers: Array = u.tiers.duplicate()
	var old: Vector2i = u.cell
	var spots: Array = b.placement_cells.filter(func(c): return b.placement_error(c, u) == "" and c != old)
	spots.sort_custom(func(x, y): return Vector2(x - old).length() > Vector2(y - old).length())
	var far: Vector2i = spots[0]
	var cost: int = b.move_cost(u)
	var deploy_price: int = roundi((float(Game.econ["deploy_base"]) + float(Game.econ["deploy_per_level"]) * Game.level_growth(u.level)) * b.econ_f)
	_check(cost > 0 and cost < deploy_price, "moving costs less than deploying (%d vs %d)" % [cost, deploy_price])
	var before: int = b.charge
	var deploys: int = b.deploys
	_check(b.act("move", {"unit": 0, "cell": _cell_args(far)}), "a deployed creature can be moved to open ground")
	_check(u.cell == far and u.pos == b.placement_position(far) and b.charge == before - cost and u.tiers == tiers and b.deploys == deploys
		and u.cooldown >= float(Game.econ["move_settle"]), "it pays the move cost, keeps its upgrades and settles in before attacking")
	_check(b.placement_error(old) == "" and b.placement_error(far) != "" and b.unit_at(u.pos) == u, "its old ground is free and its new ground is taken")
	var nudge: Array = b.placement_cells.filter(func(c): return absi(c.x - far.x) + absi(c.y - far.y) == 1 and b.placement_error(c, u) == "")
	if not nudge.is_empty():
		_check(b.placement_error(nudge[0]) != "" and b.act("move", {"unit": 0, "cell": _cell_args(nudge[0])}), "a creature can shift onto ground its own footprint covers")
	var here: Vector2i = u.cell
	var path_cell := Vector2i(int(b.stage["path"][1][0]), int(b.stage["path"][1][1]))
	_check(not b.act("move", {"unit": 0, "cell": _cell_args(here)}) and not b.act("move", {"unit": 0, "cell": _cell_args(path_cell)}), "it can't move onto its own spot or the path")
	b.charge = cost - 1
	_check(not b.act("move", {"unit": 0, "cell": _cell_args(old)}) and u.cell == here, "it can't move without the Charge")
	Game.new_game(["A", "B", "C"])
	var reserve = Battle.new()
	reserve.setup(Game.stage_by_id("nw1"), Game.bench_machines(), 777)
	reserve.charge = 100000
	_check(not reserve.act("move", {"unit": 0, "cell": _cell_args(Bot.best_cell(reserve, reserve.units[0]))}), "a creature in reserve can't be moved")

	# A logged run with pressures and a move replays exactly.
	Game.new_game(["A", "B", "C"])
	var log := RunLog.new()
	var id := Game.next_run_id()
	log.open(id, "se1")
	var run = Battle.new()
	run.setup(Game.stage_by_id("se1"), Game.bench_machines(), 4242, 3, {"pressures": ["p_hardened", "p_stampede"]})
	run.logger = log.write
	run.log_start(id)
	var moved := false
	var t := 0
	while not run.over and t < MAX_TICKS:
		Bot.step(run)
		if not moved and run.wave_idx >= 2 and run.units[0].deployed:
			var mover = run.units[0]
			var open: Array = run.placement_cells.filter(func(c): return run.placement_error(c, mover) == "" and c != mover.cell)
			run.charge += run.move_cost(mover)
			moved = run.act("move", {"unit": 0, "cell": _cell_args(open[0])})
		if run.wave_idx >= 4 and run.waves_cleared >= 3:
			run.act("retreat")
			break
		run.update(Battle.STEP)
		t += 1
	log.close({"stage": "se1", "victory": run.victory})
	var data := Replay.load_run(log.path)
	# The test hands the mover its fare, which a replay can't know about; give the replay the same.
	var replayed = Battle.new()
	replayed.setup(data["stage"], data["bench"], int(data["seed"]), int(data["tier"]), data["opts"])
	var actions: Array = data["actions"]
	var i := 0
	while not replayed.over and replayed.tick <= run.tick + 5:
		while i < actions.size() and int(actions[i]["tick"]) <= replayed.tick:
			if String(actions[i]["action"]) == "move":
				replayed.charge += replayed.move_cost(replayed.units[0])
			replayed.act(String(actions[i]["action"]), actions[i]["args"])
			i += 1
		if replayed.over:
			break
		replayed.update(Battle.STEP)
	_check(moved and data["opts"]["pressures"] == ["p_hardened", "p_stampede"] and int(data["tier"]) == 3
		and replayed.tick == run.tick and replayed.charge == run.charge and replayed.core_hp == run.core_hp and replayed.waves_cleared == run.waves_cleared
		and replayed.units[0].cell == run.units[0].cell, "a run with pressures and a move replays exactly from its log (tick %d)" % run.tick)


func _check_pressures() -> void:
	var seen := {}
	for m in Game.mutators["mutators"]:
		seen[String(m["id"])] = true
	var sound := true
	for p in Game.pressures():
		sound = sound and not seen.has(String(p["id"])) and float(p.get("bonus", 0.0)) > 0.0 and String(p.get("desc", "")) != "" and Game.mutator(String(p["id"])) == p
		seen[String(p["id"])] = true
	_check(sound and Game.pressures().size() >= 4, "every pressure has its own id, a description and a bonus")
	Game.new_game(["A", "B", "C"])
	_check(not Game.pressures_open(), "pressures stay out of a new game's first launch")
	var stage := Game.stage_by_id("se1")
	var base = Battle.new()
	base.setup(stage, Game.bench_machines(), 99, 2)
	var hard = Battle.new()
	hard.setup(stage, Game.bench_machines(), 99, 2, {"pressures": ["p_hardened", "p_brittle_core", "no_such_pressure"]})
	_check(hard.pressure_ids == ["p_hardened", "p_brittle_core"] and hard.mutator_ids == base.mutator_ids and hard.waves.size() == base.waves.size(), "unknown pressures are dropped and the run's rolled conditions stay the same")
	_check(is_equal_approx(hard.hp_mult, base.hp_mult * 1.3) and hard.core_max == base.core_max / 2, "pressures change the fight: tougher enemies, half a reactor")
	var bonus := Game.pressure_bonus(hard.pressure_ids)
	_check(is_equal_approx(bonus, 0.45) and is_equal_approx(float(hard.rules["xp_mult"]), float(base.rules.get("xp_mult", 1.0)) * 1.45)
		and is_equal_approx(hard._mod_all("points_mult"), base._mod_all("points_mult") + 0.45), "and pay for it in XP and salvage")
	_check(hard.summary()["pressures"] == hard.pressure_ids and is_equal_approx(float(hard.summary()["seconds"]), 0.0), "the summary names the pressures and the run's length")
	var lost := Game.apply_results({"stage": stage, "victory": false, "rows": [], "leftover": 0, "points": {}, "core_hp": 0, "core_max": 10,
		"waves_cleared": 2, "waves_total": 15, "pressures": ["p_hardened"]})
	_check(Game.pressure_best("se1") == 0 and lost["pressures"] == ["p_hardened"], "a loss under pressure sets no record")
	Game.apply_results({"stage": stage, "victory": true, "rows": [], "leftover": 0, "points": {}, "core_hp": 10, "core_max": 10,
		"waves_cleared": 15, "waves_total": 15, "pressures": ["p_hardened", "p_plated"]})
	Game.apply_results({"stage": stage, "victory": true, "rows": [], "leftover": 0, "points": {}, "core_hp": 10, "core_max": 10,
		"waves_cleared": 15, "waves_total": 15, "pressures": ["p_hardened"]})
	_check(Game.pressure_best("se1") == 2 and Game.pressures_open(), "a win records the most pressures a stage was cleared under")
	var kept: Dictionary = JSON.parse_string(Game.save_text())
	Game.save = kept
	Game._normalize()
	_check(Game.pressure_best("se1") == 2, "the record survives a save and load")


func _check_salvage_replays() -> void:
	Game.new_game(["A", "B", "C"])
	var first := Game.stage_by_id("nw1")
	var cls := Game.stage_type(first)
	var cost := Game.stage_cost(first)
	var price := Game.salvage_cost(first)
	var rings: Array = Game.scavenge["stage_cost"]["salvage"]["ring"]
	_check(price > 0 and rings[0] < rings[1] and rings[1] < rings[2], "replaying on salvage costs more in later rings")
	Game.save["points"][cls] = 10 * price
	_check(Game.stage_price(first)["kind"] == "cells", "a stage that hasn't been cleared always takes cells")
	Game.pay_stage(first)
	_win("nw1")
	var cells := Game.cells()
	var offer := Game.stage_price(first)
	_check(offer["kind"] == "salvage" and int(offer["amount"]) == price and String(offer["type"]) == cls and Game.price_text(offer).contains("salvage"), "a cleared stage launches on its region's salvage")
	Game.save["cells"] = 0
	_check(Game.can_afford(first) and Game.pay_stage(first) and Game.points(cls) == 9 * price and Game.cells() == 0, "with no cells at all, and the salvage is spent instead")
	var res := Game.apply_results({"stage": first, "victory": false, "rows": [], "leftover": 0, "points": {}, "core_hp": 0, "core_max": 20,
		"waves_cleared": 0, "waves_total": 10})
	var back := roundi(price * float(Game.scavenge["stage_cost"]["refund_min"]))
	_check(int(res["refund"]) == back and res["refund_kind"] == "salvage" and Game.points(cls) == 9 * price + back and Game.cells() == 0, "a lost replay hands salvage back, not cells")
	Game.save["cells"] = cells
	Game.save["points"][cls] = price - 1
	_check(Game.stage_price(first)["kind"] == "cells" and Game.pay_stage(first) and Game.cells() == cells - cost and Game.points(cls) == price - 1, "short of salvage, the replay takes cells as before")
	res = _win("nw1")
	_check(res["refund_kind"] == "cells" and int(res["refund"]) == 0, "a won replay keeps its price spent")
	var finale := Game.stage_by_id("beacon")
	Game.save["cleared"]["beacon"] = true
	var each := Game.salvage_cost(finale)
	for t in Game.type_order:
		Game.save["points"][t] = each
	Game.save["points"][Game.type_order[0]] = each - 1
	_check(Game.stage_price(finale)["kind"] == "cells", "the finale needs enough of every element to run on salvage")
	Game.save["points"][Game.type_order[0]] = each
	Game.save["cells"] = 0
	var total := 0
	if Game.stage_price(finale)["kind"] == "salvage" and Game.stage_unlocked(finale) and Game.pay_stage(finale):
		for t in Game.type_order:
			total += Game.points(String(t))
	else:
		total = -1
	_check(total == 0 or not Game.stage_unlocked(finale), "and then takes that much of each")


func _check_daily() -> void:
	_check(Game.daily_key(0) == "1970-01-01" and Game.daily_key(1797379200) == "2026-12-16" and Game.daily_key(1797379200 + 86399) == "2026-12-16"
		and Game.daily_key(1797379200 + 86400) == "2026-12-17", "the daily defense changes at midnight UTC")
	Game.new_game(["A", "B", "C"])
	var cfg: Dictionary = Game.econ["daily"]
	var same := JSON.stringify(Game.daily_spec("2026-12-16")) == JSON.stringify(Game.daily_spec("2026-12-16"))
	var valid := true
	var seeds := {}
	var stages := {}
	for day in 40:
		var spec := Game.daily_spec(Game.daily_key(1797379200 + day * 86400))
		var st := Game.stage_by_id(String(spec["stage"]))
		seeds[int(spec["seed"])] = true
		stages[String(spec["stage"])] = true
		var per_class := {}
		for m in spec["bench"]:
			per_class[m["type"]] = int(per_class.get(m["type"], 0)) + 1
			valid = valid and Game.models.has(String(m["model"])) and int(m["level"]) == int(cfg["level_base"]) + int(cfg["level_per_tier"]) * int(spec["tier"]) and int(m["id"]) < 0
		valid = valid and not st.is_empty() and String(st.get("region", "")) != "" and not st.get("boss_stage", false)
		valid = valid and int(spec["tier"]) >= int(cfg["tiers"][0]) and int(spec["tier"]) <= int(cfg["tiers"][1]) and int(spec["seed"]) > 0
		valid = valid and (spec["bench"] as Array).size() == int(cfg["squad"]) and per_class.values().all(func(n): return n <= int(cfg["per_class"]))
		valid = valid and spec["pressures"].size() == 1
		valid = valid and spec["bench"].slice(0, 2).map(func(m): return m["type"]) == Game.counters_of(Game.stage_type(st))
		valid = valid and (spec["pressures"] as Array).all(func(id): return float(Game.mutator(String(id)).get("bonus", 0.0)) > 0.0)
	_check(same and valid and seeds.size() >= 39 and stages.size() >= 10, "each day's defense is the same for everyone, valid, and different from other days (%d stages over 40 days)" % stages.size())

	# Nothing from the save reaches a daily run: mastery, levels and the squad itself.
	var spec := Game.daily_spec("2026-12-16")
	var stage := Game.stage_by_id(String(spec["stage"]))
	var opts := {"pressures": spec["pressures"], "plain": true}
	var fresh = Battle.new()
	fresh.setup(stage, spec["bench"], int(spec["seed"]), int(spec["tier"]), opts)
	for t in Game.type_order:
		Game.save["mastery"][t] = true
	Game.save["route"] = Game.regions.map(func(r): return r["id"])
	var veteran = Battle.new()
	veteran.setup(stage, Game.daily_spec("2026-12-16")["bench"], int(spec["seed"]), int(spec["tier"]), opts)
	var equal: bool = fresh.charge == veteran.charge and fresh.hp_mult == veteran.hp_mult and fresh.tier == veteran.tier and fresh.waves.size() == veteran.waves.size()
	for i in fresh.units.size():
		equal = equal and is_equal_approx(fresh.stat_damage(fresh.units[i]), veteran.stat_damage(veteran.units[i])) and fresh.units[i].model_id == veteran.units[i].model_id
	var campaign = Battle.new()
	campaign.setup(stage, spec["bench"], int(spec["seed"]), int(spec["tier"]))
	_check(equal and veteran.plain and campaign.stat_damage(campaign.units[0]) > veteran.stat_damage(veteran.units[0]), "a veteran's save and a new one start the daily defense identically")

	_check(fresh.mutator_ids.is_empty() and fresh.pressure_ids == spec.pressures and fresh.units.size() == 8,
		"the daily issues a full squad and only the advertised pressure")
	var opening_cost := 0
	for i in 3:
		opening_cost += fresh.deploy_cost(fresh.units[i])
		_check(fresh.deploy(fresh.units[i], Bot.best_cell(fresh, fresh.units[i])), "daily opening can afford deployment %d" % (i + 1))
	_check(opening_cost + fresh.charge == veteran.charge and fresh.deploys == 3, "the three opening placements pay normal costs")
	var expected_hp := float(cfg.max_stage_hp) * float(fresh.wave_cfg.hp_scale) * float(fresh.enemy_mod.hp_mult) * Game.tier_hp(fresh.tier)
	_check(float(stage.hp_mult) > float(cfg.max_stage_hp) and is_equal_approx(fresh.hp_mult, expected_hp),
		"the two-lane daily caps the map's extra health before tier and pressure scaling")
	var s: Dictionary = cfg["score"]
	var run := {"waves_cleared": 15, "waves_total": 15, "victory": true, "core_hp": 20, "core_max": 20, "leftover": 100000, "seconds": 0.0}
	var ceiling := Game.daily_score(run)
	_check(ceiling == 15 * int(s["wave"]) + int(s["win"]) + int(s["core"]) + int(s["charge_cap"]) + int(s["pace"]), "a perfect run scores every part in full (%d)" % ceiling)
	var hurt := run.duplicate()
	hurt["core_hp"] = 5
	var slow := run.duplicate()
	slow["seconds"] = 100000.0
	var loss := {"waves_cleared": 14, "waves_total": 15, "victory": false, "core_hp": 0, "core_max": 20, "leftover": 100000, "seconds": 0.0}
	_check(Game.daily_score(hurt) < ceiling and Game.daily_score(slow) == ceiling - int(s["pace"]) and Game.daily_score(loss) == 14 * int(s["wave"]), "reactor damage, a slow pace and a loss each cost score")

	Game.new_game(["A", "B", "C"])
	var before := Game.save_text()
	var rows := []
	for m in spec["bench"]:
		rows.append({"m": m, "deployed": true, "damage": 100.0, "support": 0.0, "kills": 3, "xp": 500.0})
	var sum := {"run_id": "D-1", "stage": stage, "victory": true, "leftover": 40, "rows": rows, "points": {"alkali": 50}, "cards": [], "reactions": {},
		"mutators": [], "pressures": spec["pressures"], "seconds": 300.0, "core_hp": 18, "core_max": 20, "waves_cleared": 15, "waves_total": 15}
	var res := Game.apply_daily(sum, "2026-12-16")
	var after: Dictionary = JSON.parse_string(Game.save_text())
	var daily: Dictionary = after["daily"]
	after.erase("daily")
	_check(JSON.stringify(after) == JSON.stringify(JSON.parse_string(before)) and (res["rows"] as Array).all(func(r): return int(r["levels_gained"]) == 0 and int(r["m"]["level"]) == int(spec["level"])),
		"a daily run changes nothing in the campaign: no XP, salvage, cells or clears")
	_check(int(daily["best"]) == Game.daily_score(sum) and res["daily"]["improved"] and int(res["daily"]["score"]) == Game.daily_best("2026-12-16"), "it keeps the day's best score")
	sum["core_hp"] = 2
	res = Game.apply_daily(sum, "2026-12-16")
	_check(not res["daily"]["improved"] and int(res["daily"]["best"]) > int(res["daily"]["score"]) and int(Game.save["daily"]["tries"]) == 2, "a worse run doesn't lower it")
	Game.apply_daily(sum, "2026-12-17")
	_check(Game.daily_best("2026-12-16") == 0 and Game.daily_best("2026-12-17") == Game.daily_score(sum) and int(Game.save["daily"]["tries"]) == 1 and int(Game.save["daily"]["days"]) == 2, "a new day starts a new best")

	# The bot lost the original December 16 draw on wave eight. Play through the boss.
	var log := RunLog.new()
	var id := Game.next_run_id()
	log.open(id, String(stage["id"]))
	var b = Battle.new()
	b.setup(stage, spec["bench"], int(spec["seed"]), int(spec["tier"]), opts)
	b.logger = log.write
	b.log_start(id)
	var t := 0
	while not b.over and t < MAX_TICKS:
		if t % 6 == 0:
			Bot.step(b)
		b.update(Battle.STEP)
		t += 1
	_check(b.victory and b.waves_cleared == b.waves.size(), "the issued squad can clear the December 16 daily")
	log.close({"stage": stage["id"], "victory": b.victory})
	var data := Replay.load_run(log.path)
	var r := Replay.run_headless(data)
	_check(r["match"] and data["opts"]["plain"] and Game.daily_score(b.summary()) > b.waves_cleared * int(s["wave"]),
		"a complete daily victory replays exactly from the log and earns a clear bonus")


func _check_defense_sound() -> void:
	var bank = load(DefenseSfx.BANK_PATH)
	var missing := []
	for cue in DefenseSfx.CUES:
		if bank == null or not bank.clips.has(DefenseSfx.CUES[cue][0]):
			missing.append(cue)
	_check(bank != null and missing.is_empty(), "every defense cue has a baked clip %s" % str(missing))
	# The opening waves of a bot run: everything the battle announces must be a cue the player knows.
	Game.new_game(["A", "B", "C"])
	var heard := {}
	var b = Battle.new()
	b.setup(Game.stage_by_id("se1"), Game.bench_machines(), 31, 3)
	b.cue.connect(func(cue_name): heard[cue_name] = true)
	var t := 0
	while not b.over and t < MAX_TICKS:
		Bot.step(b)
		if b.wave_idx >= 5 and b.waves_cleared >= 4:
			b.act("retreat")
			break
		b.update(Battle.STEP)
		t += 1
	var unknown := heard.keys().filter(func(cue_name): return not DefenseSfx.CUES.has(cue_name))
	for r in Game.reactions["reactions"]:
		if not DefenseSfx.CUES.has("reaction_" + String(r["effect"])):
			unknown.append("reaction_" + String(r["effect"]))
	_check(unknown.is_empty() and heard.has("wave") and heard.has("kill") and heard.has("deploy") and heard.has("wave_clear") and heard.has("defeat"),
		"a defense only raises cues the sound player knows %s (heard %s)" % [str(unknown), str(heard.keys())])
	var cf_before := Game.defense_sound()
	Game.set_defense_sound(false)
	var off := not Game.defense_sound()
	Game.set_defense_sound(true)
	_check(cf_before and off and Game.defense_sound(), "defense sound can be switched off and on")


# --- balance ----------------------------------------------------------------

func _suite_balance() -> void:
	var only := String(opts.get("stage", ""))
	var ring := int(opts.get("ring", "0"))
	var squad := String(opts.get("squad", ""))
	var runs := int(opts.get("runs", str(RUNS)))
	print("%s, %d runs per stage, tier %d (%s waves)" % ["Squad " + squad if squad != "" else "Fresh level-1 starters", runs, _balance_tier(), Game.econ["tier_waves"][_balance_tier()]])
	for stage in Game.stages:
		if only != "" and stage["id"] != only:
			continue
		if ring > 0 and int(stage["ring"]) != ring:
			continue
		var wins := 0
		var core_sum := 0
		var waves_sum := 0
		var leftover_sum := 0
		var cards_sum := 0
		var upgrades_sum := 0
		var reactions_sum := 0
		var secs := 0.0
		var died_at := []
		for i in runs:
			Game.new_game(["A", "B", "C"])
			if squad != "":
				_set_squad(squad)
			var b = _play(stage, Game.bench_machines(), _balance_tier())
			if b.victory:
				wins += 1
			else:
				died_at.append(b.waves_cleared + 1)
			core_sum += b.core_hp
			waves_sum += b.waves_cleared
			leftover_sum += b.charge
			cards_sum += b.cards_bought.size()
			for u in b.units:
				upgrades_sum += b.upgrade_tiers(u)
			for k in b.reaction_counts:
				reactions_sum += int(b.reaction_counts[k])
			secs += b.time
		print("%-18s wins %d/%d  core %4.1f  waves %4.1f  left %3.0f  cards %4.1f  upg %4.1f  react %3.0f  %3.0fs%s" % [
			stage["name"], wins, runs, float(core_sum) / runs, float(waves_sum) / runs, float(leftover_sum) / runs,
			float(cards_sum) / runs, float(upgrades_sum) / runs, float(reactions_sum) / runs, secs / runs, ("  lost at wave " + str(died_at)) if not died_at.is_empty() else ""])


## "Na:6,Cu:5,Cl:6" -> replace the bench with those models at those levels.
func _set_squad(spec: String) -> void:
	Game.save["machines"] = []
	Game.save["bench"] = []
	for part in spec.split(","):
		var bits := part.split(":")
		var m := Game.make_machine(bits[0], bits[0])
		m["level"] = int(bits[1]) if bits.size() > 1 else 1
		Game.save["machines"].append(m)
		Game.save["bench"].append(m["id"])


# --- campaign ---------------------------------------------------------------

func _suite_campaign() -> void:
	print("One region at a time: the bot heads in the direction its squad counters best, clears that region's")
	print("6 stages in order, then picks again; the beacon last. Pays reactor cells for every stage and")
	print("scavenges (the scavenge bot, for real) whenever it runs short, keeping every creature it brings")
	print("home; replays recent stages when stuck.")
	Game.new_game(["Pip", "Rivet", "Moss"])
	_scav_runs = 0
	_scav_found = []
	var stuck := false
	while Game.regions_completed() < Game.regions.size() and not stuck:
		var rid := Game.current_region()
		if rid == "":
			rid = _pick_region()
			var reg := Game.region(rid)
			print("  -> region %d of 8: %s (%s, %s waves)" % [Game.regions_completed() + 1, reg["name"], Game.type_name(String(reg["type"])), Game.wave_key(_first_stage(rid))])
		for st in _region_chain(rid):
			if Game.save["cleared"].has(st["id"]):
				continue
			if not _campaign_stage(st):
				stuck = true
				break
			for attempt in 5:
				var pending := Game.pending_field_id()
				if pending == "":
					break
				_campaign_scavenge(Game.stage_by_id(pending), pending)
			if Game.pending_field_id() != "":
				stuck = true
				break
	if not stuck:
		stuck = not _campaign_stage(Game.stage_by_id("beacon"))
	_check(not stuck, "all regional chapters and the Beacon finale can be completed in one campaign")
	var pts := {}
	for t in Game.type_order:
		if Game.points(t) > 0:
			pts[t] = Game.points(t)
	print("    %s: regions %d/8, cores %d/8, creatures %d, salvage left: %s" % ["STUCK" if stuck else "DONE", Game.regions_completed(), Game.cores(), (Game.save["machines"] as Array).size(), JSON.stringify(pts)])
	var by_rarity := {}
	for id in _scav_found:
		var r := String(Game.model(String(id))["rarity"])
		by_rarity[r] = int(by_rarity.get(r, 0)) + 1
	print("    scavenge runs %d, creatures found %d %s, cells left %d" % [_scav_runs, _scav_found.size(), JSON.stringify(by_rarity), Game.cells()])


## Up to 3 tries; if they all fail, replay the two most recently cleared stages for XP and salvage,
## then 3 more tries. Returns whether the stage was cleared.
func _campaign_stage(stage: Dictionary) -> bool:
	for round in 2:
		for attempt in 3:
			if _campaign_play(stage, "try %d" % (round * 3 + attempt + 1)):
				return true
		if round == 0:
			var recent: Array = (Game.save["cleared"] as Dictionary).keys().slice(-2)
			for id in recent:
				_campaign_play(Game.stage_by_id(String(id)), "grind")
	return false


func _campaign_play(stage: Dictionary, tag: String) -> bool:
	while not Game.can_afford(stage):
		_campaign_scavenge(stage)
	if not Game.pay_stage(stage):
		return false
	_pick_bench(stage)
	var position := _position(stage, tag) if opts.has("positions") else {}
	var b = _play(stage, Game.bench_machines())
	if opts.has("positions"):
		position["result"] = {"seed": b.run_seed, "win": b.victory, "core": b.core_hp, "core_max": b.core_max,
			"waves": b.waves_cleared, "waves_total": b.waves.size(), "mutators": b.mutator_ids}
		var f := FileAccess.open(String(opts["positions"]), FileAccess.READ_WRITE if FileAccess.file_exists(String(opts["positions"])) else FileAccess.WRITE)
		f.seek_end()
		f.store_line(JSON.stringify(position))
		f.close()
	var res := Game.apply_results(b.summary())
	var squad := []
	for r in res["rows"]:
		squad.append("%s%s L%d" % [r["m"]["model"], "*" if r["mvp"] else "", r["m"]["level"]])
	var career: Array = res["rows"].map(func(r): return _career_xp(r["m"]))
	career.sort()
	var extra := ""
	if res["core"] != "":
		extra = "  CORE %s (%d/8)" % [res["core"], Game.cores()]
	if res["ending"]:
		extra = "  ENDING"
	var react := 0
	for k in res["reactions"]:
		react += int(res["reactions"][k])
	print("%-19s %s %-6s core %2d/%2d  waves %2d/%d  cards %2d  react %4d  xp %5.1fk  [%s]%s" % [
		stage["name"], "WIN " if res["victory"] else "LOSS", tag, res["core_hp"], res["core_max"], res["waves_cleared"], res["waves_total"],
		(res["cards"] as Array).size(), react, float(career[-1]) / 1000.0, " ".join(squad), extra])
	_recruit_all()
	return res["victory"]


## --positions=<file>: each attempt's squad as it starts, for the difficulty lab (tools/balance/lab.py).
func _position(stage: Dictionary, tag: String) -> Dictionary:
	var rid := String(stage.get("region", ""))
	return {"stage": stage["id"], "tag": tag, "tier": Game.region_tier(rid) if rid != "" else 0,
		"regions_done": Game.regions_completed(), "mastery": (Game.save["mastery"] as Dictionary).keys(),
		"bench": Game.bench_machines().map(func(m): return {"model": m["model"], "type": m["type"], "level": m["level"], "xp": m["xp"]})}


## One scavenge run in the region being worked on (or the stage's own), played by the scavenge bot.
func _campaign_scavenge(stage: Dictionary, field_id := "") -> void:
	var rid := Game.current_region()
	if rid == "":
		rid = String(stage.get("region", ""))
	if rid == "":
		rid = Game.scavenge_region()
	var seed_value := 9000 + _scav_runs
	var mission := Game.field_mission(field_id)
	var wild := Game.roll_sighting(rid, seed_value, mission.get("mission_layout") == "listening_yard", mission.is_empty())
	var sim = ScavengeSim.new(Game.scavenge, seed_value, String(Game.region(rid)["type"]),
		Game.region_tier(rid), wild, mission.get("goal") == "surveyor", mission)
	sim.mission_id = field_id
	var partner: Dictionary = Game.save.machines[0]
	if not _scav_found.is_empty():
		for member: Dictionary in Game.save.machines:
			if member.model == _scav_found.back():
				partner = member
				break
	Game.save.field_companion = partner.id
	sim.companion = partner
	var flank: Vector2 = sim.companion_flank()
	sim.companion_at = flank if flank.is_finite() else sim.start_pos()
	var bot = ScavengeBot.new(sim)
	while sim.state == "playing" and sim.time < (480.0 if not mission.is_empty() else 400.0):
		bot.step(1.0 / 30.0)
	if sim.state == "playing":
		sim.abandon()
	var res: Dictionary = sim.result()
	var banked := Game.bank_scavenge(res, rid)
	if not mission.is_empty():
		print("  chapter %02d  %s with %s  %.1fs  %s" % [mission.chapter, mission.name, partner.model, sim.time, res.state])
	_scav_runs += 1
	var found := String(res["creature"])
	if found != "":
		_scav_found.append(found)
	print("  scavenge %-16s %-9s +%3d cells -> %3d%s" % [Game.region(rid)["name"], res["state"], banked, Game.cells(),
		("   found %s (%s)" % [Game.model_name(found), Game.model(found)["rarity"]]) if found != "" else (("   %s got away" % Game.model_name(wild)) if wild != "" else "")])
	_recruit_all()


## The direction a sensible player picks: where their strongest creatures have the best type matchups.
func _pick_region() -> String:
	var mine: Array = (Game.save["machines"] as Array).duplicate()
	mine.sort_custom(func(a, b): return int(a["level"]) > int(b["level"]))
	mine = mine.slice(0, Game.bench_size())
	var best := ""
	var best_score := -1.0
	for r in Game.regions:
		var rid := String(r["id"])
		if Game.region_complete(rid):
			continue
		var score := 0.0
		for m in mine:
			score += Game.type_mult(String(m["type"]), String(r["type"]))
		if score > best_score:
			best_score = score
			best = rid
	return best


## A region's stages in play order, following each stage's "requires".
func _region_chain(rid: String) -> Array:
	var chain := [_first_stage(rid)]
	var rest := Game.region_stages(rid)
	while chain.size() < rest.size():
		var prev := String(chain[-1]["id"])
		var next := rest.filter(func(st): return String(st.get("requires", "")) == prev)
		if next.is_empty():
			break
		chain.append(next[0])
	return chain


## Every XP point a creature has earned (its level's worth plus progress toward the next).
func _career_xp(m: Dictionary) -> float:
	var total := float(m["xp"])
	for lv in range(1, int(m["level"])):
		total += Game.xp_to_next(lv)
	return total


## Best squad for the stage, the way a sensible player picks: level times type advantage, then a nudge
## for machines that complete a reaction with someone already picked.
func _pick_bench(stage: Dictionary) -> void:
	var rt := Game.stage_type(stage)
	var pool: Array = (Game.save["machines"] as Array).duplicate()
	var picked := []
	var classes := []
	while picked.size() < Game.bench_size() and not pool.is_empty():
		var best = null
		var best_score := -1.0
		for m in pool:
			# About 70% of a region's enemies are its element; the rest are mixed.
			var share := float(Game.econ["region_type_share"]) if rt != "" else 0.0
			var mult := share * (Game.type_mult(m["type"], rt) if rt != "" else 1.0) + (1.0 - share)
			# Strength from level (not the raw level number, so any XP curve picks alike), the creature's own
			# damage output, and type advantage.
			var score := (1.0 + float(Game.econ["level_damage"]) * Game.level_growth(int(m["level"]))) * _base_dps(String(m["model"])) * mult
			if Game.reactions_for(classes + [m["type"]]).size() > Game.reactions_for(classes).size():
				score *= 1.25
			if classes.count(m["type"]) >= 2:
				score *= 0.7
			if score > best_score:
				best_score = score
				best = m
		picked.append(best)
		classes.append(best["type"])
		pool.erase(best)
	Game.save["bench"] = picked.map(func(m): return int(m["id"]))


## A creature's damage per second from its file (support creatures count as an average attacker).
func _base_dps(model_id: String) -> float:
	var cd := Game.model(model_id)
	for p in cd.get("passives", []):
		if String(p.get("type", "")) == "aura":
			return 10.0
	var n := float(maxi(1, int(cd["attack"].get("targets", 1))))
	if String(cd["attack"]["delivery"]) == "pulse":
		n = 3.0
	return float(cd["stats"]["damage"]) * float(cd["stats"]["rate"]) * n


## Accept all guaranteed stage rewards before choosing the next squad.
func _recruit_all() -> void:
	while not Game.pending_find().is_empty():
		Game.befriend(Game.random_names(1)[0])


# --- helpers ----------------------------------------------------------------

## The region wave set for balance runs: --tier=N, otherwise the first region.
func _balance_tier() -> int:
	if opts.has("tier"):
		return int(opts["tier"])
	return 0


func _play(stage: Dictionary, bench: Array, tier: int = -1):
	var b = Battle.new()
	b.setup(stage, bench, 0, tier)
	if opts.has("log"):
		var log := RunLog.new()
		var id := Game.next_run_id()
		log.open(id, String(stage["id"]))
		b.logger = log.write
		b.log_start(id)
		b.ended.connect(func(v): log.close({"stage": stage["id"], "victory": v}))
		print("    log: " + log.path)
	var t := 0
	while not b.over and t < MAX_TICKS:
		Bot.step(b)
		b.update(Battle.STEP)
		t += 1
	if not b.over:
		push_error("Stage %s did not finish in time" % stage["id"])
	return b


## Balance numbers for scavenge runs: a bot plays many maps and regions taken on later.
## Options: --runs=N (per tier), --tiers=0,3, --lazy (only grabs pickups near its path), --camp
## (backs off and shoots instead of moving around fights).
func _suite_scavenge() -> void:
	var runs := 20
	var tiers := [0, 2, 4]
	var greedy := true
	var camper := false
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--runs="):
			runs = int(a.get_slice("=", 1))
		elif a.begins_with("--tiers="):
			tiers = Array(a.get_slice("=", 1).split(",")).map(func(t): return int(t))
		elif a == "--lazy":
			greedy = false
		elif a == "--camp":
			camper = true
	for tier in tiers:
		var outcomes := {}
		var kept := 0
		var cells := 0
		var time := 0.0
		var hp_left := 0.0
		var kills := 0
		var by_type := {}
		for i in runs:
			# Every region type in turn, since each plays by its own rule.
			var etype: String = TYPE_CYCLE[i % TYPE_CYCLE.size()]
			var s = ScavengeSim.new(Game.scavenge, 1000 + i, etype, tier)
			s.companion = {"type": TYPE_CYCLE[(i + 1) % TYPE_CYCLE.size()]}
			var bot = ScavengeBot.new(s, greedy, camper)
			while s.state == "playing" and s.time < 400.0:
				bot.step(1.0 / 30.0)
			var r: Dictionary = s.result()
			outcomes[r["state"]] = int(outcomes.get(r["state"], 0)) + 1
			kept += int(r["kept"])
			cells += int(r["cells"])
			time += float(r["time"])
			kills += int(r["kills"])
			hp_left += s.hp
			var t: Array = by_type.get(etype, [0, 0])
			by_type[etype] = [t[0] + (1 if r["state"] == "extracted" else 0), t[1] + 1]
		print("tier %d: %s / avg %.0f cells found, %.0f kept / %.0f kills / %.0fs / %.0f hp left" % [tier, outcomes,
			float(cells) / runs, float(kept) / runs, float(kills) / runs, time / runs, hp_left / runs])
		print("    extracted by region type: %s" % ", ".join(by_type.keys().map(func(k): return "%s %d/%d" % [k, by_type[k][0], by_type[k][1]])))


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
	var stake := int(cfg["stage_cost"]["start_cells"])
	_check(Game.cells() == stake, "a new game starts with a stake of reactor cells")
	Game.bank_scavenge(x.result())
	Game.bank_scavenge({"kept": 2})
	var copy = JSON.parse_string(Game.save_text())
	Game.save = copy
	Game._normalize()
	_check(Game.cells() == stake + 12 and typeof(Game.save["cells"]) == TYPE_INT and int(Game.save["scavenges"]) == 2, "banked cells add up and survive a save round trip")
	_check_stage_costs(stake)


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
		"the ridge is quiet before the first defense")
	_win("nw2")
	_win("n2")
	_win("nw2")
	_check(Game.ridge_waiting("nw") and not Game.ridge_waiting("n"), "later cores and replays leave the lamp in the opening region")
	Game.save.erase("ridge_region")
	Game.adopt_save(Game.save_text())
	_check(Game.ridge_waiting("nw"), "a save from before the encounter finds the signal from its route and installed cores")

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


func _check_stage_costs(stake: int) -> void:
	var first := Game.stage_by_id("nw1")
	var core_stage: Dictionary = Game.stages.filter(func(st): return st.get("boss_stage", false))[0]
	var finale: Dictionary = Game.stages.filter(func(st): return st.get("finale", false))[0]
	var rings: Array = Game.scavenge["stage_cost"]["ring"]
	_check(rings[0] < rings[1] and rings[1] < rings[2] and Game.stage_cost(first) < Game.stage_cost(core_stage) and Game.stage_cost(core_stage) < Game.stage_cost(finale), "later rings, core stages and the finale cost more cells")
	_check(stake >= 2 * Game.stage_cost(first) and stake < 3 * Game.stage_cost(first), "the starting stake covers a couple of first stages, not more")
	Game.new_game(["A", "B", "C"])
	var cost := Game.stage_cost(first)
	_check(Game.pay_stage(first) and Game.cells() == stake - cost, "launching a stage spends its cost")
	# Plenty banked for the rest, so each payment below goes through.
	var banked := 10 * cost
	Game.save["cells"] = banked - cost
	var res := Game.apply_results({"stage": first, "victory": false, "rows": [], "leftover": 0,
		"points": {}, "core_hp": 0, "core_max": 20, "waves_cleared": 0, "waves_total": 10})
	var low := int(res["refund"])
	Game.pay_stage(first)
	res = Game.apply_results({"stage": first, "victory": false, "rows": [], "leftover": 0,
		"points": {}, "core_hp": 0, "core_max": 20, "waves_cleared": 9, "waves_total": 10})
	var high := int(res["refund"])
	_check(low > 0 and high > low and high == cost and Game.cells() == banked - 2 * cost + low + high, "a loss returns part of the stake and a last-wave loss returns it all")
	var before := Game.cells()
	Game.pay_stage(first)
	res = _win("nw1")
	_check(int(res["refund"]) == 0 and Game.cells() == before - cost and not Game.save.has("paid"), "a won stage keeps its cost spent")
	res = Game.apply_results({"stage": first, "victory": false, "rows": [], "leftover": 0,
		"points": {}, "core_hp": 0, "core_max": 20, "waves_cleared": 5, "waves_total": 10})
	_check(int(res["refund"]) == 0, "nothing comes back for a stage that was never paid for")
	Game.save["cells"] = cost - 1
	_check(not Game.can_afford(first) and not Game.pay_stage(first) and Game.cells() == cost - 1, "a stage can't launch without enough cells")
	var old: Dictionary = JSON.parse_string(Game.save_text())
	old.erase("cell_grant")
	old["cells"] = 7
	Game.save = old
	Game._normalize()
	var granted := Game.cells()
	Game._normalize()
	_check(granted == 7 + stake and Game.cells() == granted, "saves from before stage costs get the starting stake once")


## Every creature has a field model. The browser build ships them as separate packs, so there
## the list of packs inside the game pack must name every one instead.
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
