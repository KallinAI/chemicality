extends RefCounted
## Only the picks and the once-per-expedition rescue travel between maps.
## Target IDs, streaks, vent echoes and primed shots belong to the current field.
var picks: Array = []
var spent := false
var focus := false
var steady_id := -1
var streak := 0
var burst := {}
var last_pistol := -1
var last_hit := {}
var primed := false
var detonations := []


static func offer(data: Dictionary, lead: String, support: String, chosen: Array, seed_value: int) -> Array:
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_value
	# Keep the lanes distinct. The two signature picks always get first refusal.
	var pools := [data.lanes.lead, data.lanes.support, data.lanes.utility]
	var result := []
	for lane in 3:
		var pool: Array = pools[lane].filter(func(key): return key not in chosen)
		if lane == 1 and support == "":
			pool.erase("Tandem")
			pool.erase("Marking Shot")
		if lane == 0 and support == "":
			pool.erase("Crossfire")
		var signature := ""
		if lane < 2:
			signature = data.roster[lead].lead if lane == 0 else data.roster.get(support, {}).get("support", "")
		if signature != "" and signature not in chosen and (chosen.is_empty() or rng.randf() < 0.42):
			result.append(signature)
		else:
			result.append(pool[rng.randi_range(0, pool.size() - 1)])
	return result


func reset_field(sim) -> void:
	if "Field Kit" in picks:
		sim.max_hp += 30
	sim.cfg.pistol = sim.cfg.pistol.duplicate()
	if "Rapid Cycle" in picks:
		sim.cfg.pistol.cooldown *= 0.8


func interval(sim) -> float:
	var scale := 1.0
	if "Steady Light" in picks:
		scale /= 1.0 + streak * 0.15
	if "Redline" in picks and sim.overheated:
		scale *= 0.5
	if "Overdrive" in picks and sim.active_skill != "":
		scale /= 1.35
	return scale


func dashed(sim) -> void:
	primed = true
	if "Quick Draw" in picks:
		sim.attack_cooldown = 0.0
	if "Cold Snap" in picks:
		sim.pistol_heat = maxf(0.0, sim.pistol_heat - 0.34)
	if "Long Stride" in picks:
		sim.dash_ready *= 0.7
	if "Slip Guard" in picks:
		sim._untouchable += 0.33


func heat(sim, mark: Dictionary) -> float:
	var target: Dictionary = mark.target
	var cost := float(sim.cfg.pistol.heat_per_shot)
	if not target.is_empty():
		if "Deadeye" in picks and sim._weak_spot(target, sim.eye_position(), sim.sight_direction(), sim.cfg.pistol):
			cost = 0.0
		if "Cool Light" in picks and target.id == last_pistol:
			cost *= 0.5
	last_pistol = target.get("id", -1)
	return cost


func after_shot(sim, hit: bool) -> void:
	if hit:
		primed = false
	elif "Slipstream" in picks:
		primed = false
	if sim.overheated and "Flashover" in picks:
		detonations.append([sim.pos, 4.5, 32.0, sim.Strike.PISTOL])


func modify(sim, enemy: Dictionary, damage: float, crit: bool, source: int) -> float:
	if source == sim.Strike.PISTOL:
		if "Marking Shot" in picks:
			enemy.mark_until = sim.time + 3.0
		if "Finisher" in picks and enemy.hp < enemy.max_hp * 0.35:
			damage *= 2.0
		if "Cut Through" in picks and enemy.shield > 0:
			damage += minf(damage, enemy.shield)
	elif source == sim.Strike.SUPPORT:
		if "Crossfire" in picks:
			enemy.link_until = sim.time + 3.0
		if sim.time < enemy.get("mark_until", 0.0):
			damage *= 3.0
	else:
		if sim.time < enemy.get("link_until", 0.0):
			damage *= 1.45
		if "True Aim" in picks and crit:
			damage *= 1.4
		if "Hot Start" in picks and enemy.hp >= enemy.max_hp:
			damage *= 1.5
		if "Fracture" in picks and enemy.stagger > 0.0:
			damage *= 1.6
	return damage


func on_impact(sim, trace: Dictionary, amount: float, source: int) -> void:
	var enemy: Dictionary = trace.target
	var pistol: bool = source == sim.Strike.PISTOL
	if pistol:
		if "Echo" in picks:
			last_hit = {"enemy":enemy, "amount":amount}
		if primed and "Backdraft" in picks:
			detonations.append([enemy.pos, 3.3, 24.0, source])
	else:
		if "Steady Light" in picks:
			streak = mini(streak + 1, 5) if steady_id == enemy.id else 0
			steady_id = enemy.id
		if "Fresh Targets" in picks:
			for key in burst.keys():
				if sim.time - burst[key] > 3.0:
					burst.erase(key)
			burst[enemy.id] = sim.time
			if burst.size() >= 3:
				sim.hp = minf(sim.max_hp, sim.hp + 6.0)
				burst.clear()
	if (pistol and primed and "Slipstream" in picks) or (not pistol and "Skewer" in picks):
		var ray: Vector3 = trace.ray
		var origin: Vector3 = trace.at
		var targets := []
		for other in sim.enemies:
			if other == enemy:
				continue
			var point: Vector3 = sim.level.on_floor(other.pos, sim.aim_height(other))
			var along := (point - origin).dot(ray)
			if along > 0.0 and along < 28.0 and point.distance_to(origin + ray * along) < other.radius + 0.48 and sim.level.line_of_sight(enemy.pos, other.pos):
				targets.append([along, other])
		targets.sort_custom(func(a, b): return a[0] < b[0])
		for pair in targets:
			extra_hit(sim, pair[1], amount * (1.0 if pistol else 1.5), source, origin)
			if not pistol:
				break


func chain(sim, trace: Dictionary, profile: Dictionary, amount: float, source: int, excluded: Dictionary) -> void:
	var live: bool = source == sim.Strike.PISTOL and trace.get("crit", false) and "Live Wire" in picks
	var arc := profile.has("arc_share")
	if not arc and not live and not sim.rule_is("conductive"):
		return
	var reach := float(profile.get("arc_range", 0.0))
	var share := float(profile.get("arc_share", 0.0))
	if live:
		reach = 5.0
		share = 0.85
	if sim.rule_is("conductive"):
		reach = float(sim.rule.range) + reach * 0.25
		share = maxf(share, float(sim.rule.share))
	var current: Dictionary = trace.target
	var point: Vector3 = trace.at
	var seen := excluded.duplicate()
	seen[current.id] = true
	var long_circuit := arc and "Long Circuit" in picks
	for jump in (3 if long_circuit else 1):
		var closest := reach + (1.6 if long_circuit else 0.0)
		var next := {}
		for other in sim.enemies:
			var distance: float = current.pos.distance_to(other.pos)
			if not other.get("dormant", false) and not seen.has(other.id) and distance < closest and sim.level.line_of_sight(current.pos, other.pos):
				next = other
				closest = distance
		if next.is_empty():
			if jump == 0 and arc and "Return Signal" in picks and current.hp > 0:
				sim._damage(current, amount * 0.7, false, source)
				sim.events.append({"type":"arc", "from":point + Vector3.UP, "to":point, "id":current.id})
			break
		extra_hit(sim, next, amount * share, source, point)
		seen[next.id] = true
		current = next
		point = sim.level.on_floor(current.pos, sim.aim_height(current))


func extra_hit(sim, enemy: Dictionary, amount: float, source: int, origin: Vector3) -> void:
	if enemy.hp <= 0 or enemy not in sim.enemies or enemy.get("dormant", false) or enemy.get("wait_for_echo", false):
		return
	sim._damage(enemy, amount, false, source)
	enemy.flash = 0.1
	enemy.awake = true
	sim.events.append({"type":"arc", "from":origin, "to":sim.level.on_floor(enemy.pos, sim.aim_height(enemy)), "id":enemy.id})
	if enemy.hp <= 0:
		sim._kill(enemy, source)


func resolve(sim) -> void:
	if not last_hit.is_empty() and sim.pistol_heat <= 0.0 and sim.time - sim.last_shot > 0.3:
		if last_hit.get("vent", false):
			extra_hit(sim, last_hit.enemy, last_hit.amount, sim.Strike.PISTOL, sim.eye_position())
		last_hit = {}
	elif sim.overheated and not last_hit.is_empty():
		last_hit.vent = true
	# Resolve queued chains instead of recursing from a kill inside an area hit.
	while not detonations.is_empty():
		var blast: Array = detonations.pop_front()
		var center: Vector3 = sim.level.on_floor(blast[0], 0.45)
		sim.events.append({"type":"bloom", "at":center, "radius":blast[1], "ray":Vector3.DOWN, "surface":"floor"})
		for other in sim.enemies.duplicate():
			if other.pos.distance_to(blast[0]) < blast[1] and sim.level.line_of_sight(other.pos, blast[0]):
				if not other.poise:
					other.stagger = 0.5
				extra_hit(sim, other, blast[2], blast[3], center)
