extends RefCounted
## Builds all of a stage's waves up front from the run's RNG, so the next wave can be previewed
## and a replay regenerates exactly the same waves. Each wave spends a growing budget on weighted
## enemy groups; groups may roll a trait (affix). Every Nth wave adds elites; the last is a boss.
##
## Wave = {number, elite, boss, groups: [{kind, count, interval, affixes, elite, boss, lane, types: [etype...]}]}
## Optional cfg keys set by the battle: budget_mult (Swarm), elite_affixes_add.


static func generate(cfg: Dictionary, rng: RandomNumberGenerator, region_type: String, region_share: float, lanes: int = 1) -> Array:
	var out := []
	var count := int(cfg["count"])
	var kinds_cfg: Dictionary = cfg["kinds"]
	var affix_cfg: Dictionary = cfg["affixes"]
	for w in range(1, count + 1):
		var is_boss: bool = w == count and String(cfg.get("boss", "")) != ""
		var is_elite: bool = not is_boss and int(cfg["elite_every"]) > 0 and w % int(cfg["elite_every"]) == 0
		var budget := float(cfg["budget_base"]) * pow(float(cfg["budget_growth"]), w - 1) * float(cfg.get("budget_mult", 1.0))
		if is_boss:
			budget *= float(cfg["boss_escort_budget"])

		var available := []
		for k in kinds_cfg:
			if int(kinds_cfg[k]["from"]) <= w:
				available.append(k)
		var max_groups := mini(int(cfg["groups_max"]), 1 + (w - 1) / 3)
		var n_groups := rng.randi_range(int(cfg["groups_min"]), maxi(int(cfg["groups_min"]), max_groups))
		var weights := []
		var wsum := 0.0
		for g in n_groups:
			var x := rng.randf_range(0.6, 1.4)
			weights.append(x)
			wsum += x

		var affix_chance := minf(float(cfg["affix_chance_max"]), float(cfg["affix_chance_per_wave"]) * (w - 1))
		var groups := []
		for g in n_groups:
			var kind := _pick_weighted(rng, available, kinds_cfg)
			var share: float = budget * weights[g] / wsum
			var n := maxi(1, roundi(share / float(kinds_cfg[kind]["cost"])))
			var group_affixes := []
			if rng.randf() < affix_chance:
				var a := _pick_affix(rng, affix_cfg, w, [])
				if a != "":
					group_affixes.append(a)
			var g_dict := _group(rng, kind, n, group_affixes, false, false, region_type, region_share)
			g_dict["lane"] = g % lanes
			groups.append(g_dict)

		if is_elite:
			var n_elite := rng.randi_range(int(cfg["elites_min"]), int(cfg["elites_max"]))
			for i in n_elite:
				var kind := _pick_weighted(rng, available, kinds_cfg)
				var elite_affixes := []
				for j in int(Game.econ["elite_affixes"]) + int(cfg.get("elite_affixes_add", 0)):
					var a := _pick_affix(rng, affix_cfg, 99, elite_affixes)
					if a != "":
						elite_affixes.append(a)
				var eg := _group(rng, kind, 1, elite_affixes, true, false, region_type, region_share)
				eg["lane"] = rng.randi() % lanes
				groups.append(eg)
		if is_boss:
			var boss_affix := _pick_affix(rng, affix_cfg, 99, ["splitting"])
			var bg := _group(rng, String(cfg["boss"]), 1, [boss_affix] if boss_affix != "" else [], false, true, region_type, 1.0)
			bg["lane"] = 0
			groups.append(bg)

		out.append({"number": w, "elite": is_elite, "boss": is_boss, "groups": groups})
	return out


static func _group(rng: RandomNumberGenerator, kind: String, n: int, affixes: Array, elite: bool, boss: bool, region_type: String, region_share: float) -> Dictionary:
	var types := []
	for i in n:
		if rng.randf() < region_share:
			types.append(region_type)
		else:
			types.append(String(Game.type_order[rng.randi() % Game.type_order.size()]))
	var base_interval := float(Game.enemies[kind].get("interval", 1.0))
	return {
		"kind": kind,
		"count": n,
		"interval": base_interval * rng.randf_range(0.85, 1.15),
		"affixes": affixes,
		"elite": elite,
		"boss": boss,
		"types": types,
	}


static func _pick_weighted(rng: RandomNumberGenerator, keys: Array, cfg: Dictionary) -> String:
	var total := 0.0
	for k in keys:
		total += float(cfg[k]["weight"])
	var r := rng.randf() * total
	for k in keys:
		r -= float(cfg[k]["weight"])
		if r <= 0.0:
			return String(k)
	return String(keys[keys.size() - 1])


static func _pick_affix(rng: RandomNumberGenerator, cfg: Dictionary, wave: int, exclude: Array) -> String:
	var options := []
	for a in cfg:
		if int(cfg[a]["from"]) <= wave and not exclude.has(a):
			options.append(a)
	if options.is_empty():
		return ""
	return String(options[rng.randi() % options.size()])


## Short human-readable description, e.g. "8 Crawler, 3 Swift Brute + ELITE Armored Regenerating Skitter".
static func describe(wave: Dictionary) -> String:
	var parts := []
	var extra := []
	for g in wave["groups"]:
		var name := String(Game.enemies[g["kind"]]["name"])
		var traits := " ".join((g["affixes"] as Array).map(func(a): return String(Game.affixes[a]["name"])))
		var label := (traits + " " + name).strip_edges()
		if g["boss"]:
			extra.append("BOSS " + label)
		elif g["elite"]:
			extra.append("ELITE " + label)
		else:
			parts.append("%d %s" % [int(g["count"]), label])
	var s := ", ".join(parts)
	if not extra.is_empty():
		s += (" + " if s != "" else "") + ", ".join(extra)
	return s
