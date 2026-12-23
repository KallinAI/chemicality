extends RefCounted
## One outing, five fields. Field simulations never own the camp save. Only the
## combined result is banked, including on death or retreat after a route choice.
const Bonds = preload("res://scripts/scavenge/bonds.gd")
const STAGES := ["opening", "approach", "fork", "climax", "ending"]
var info: Dictionary
var tier: int
var region: String
var initial_seed: int
var sector := 0
var branch := ""
var lead := {}
var support := {}
var picks := []
var spent := false
var health := 100.0
var time := 0.0
var splits := []
var counters := 0
var links := 0
var cells := 0
var kills := 0
var calls := 0
var xp := 0
var assist_xp := 0
var start_level := 1
var support_level := 1
var rescued := false
var progress := 0
var reward := 0
var cleared := false
var offers := []
var last_sector := -1


func _init(game, rid: String, seed_value: int) -> void:
	region = rid
	tier = game.region_tier(rid)
	info = game.expeditions[tier]
	initial_seed = seed_value


static func clock(seconds: float) -> String:
	var s := roundi(seconds)
	return "%d:%02d" % [s / 60, s % 60]


func final_field() -> bool:
	return sector == STAGES.size() - 1


func stage(game, number: int) -> Dictionary:
	if number == 0 or number == STAGES.size() - 1:
		return game.field_mission(game.mission_ids(region)[int(number > 0)]).duplicate(true)
	var key: String = branch if number == 2 else STAGES[number]
	return info[key].duplicate(true)


func plan(game, params: Dictionary) -> Dictionary:
	var order := stage(game, sector)
	var boss := String(info.boss) if sector == 3 else ""
	if sector > 0 and not final_field():
		order.merge({"goal":"guardian" if boss != "" else "caches", "target":1, "pickup_exit":true,
			"chapter":0, "purpose":info.goal, "order":info.rule, "brief":order.arrival})
	order["expedition"] = {"tier":tier, "sector":sector, "boss":boss, "danger":sector == 2 and branch == "risk", "route":branch}
	if sector == 0:
		order["brief"] = "%s\n\n%s\n\nFive sectors. Walk onto a bond pad after each crossing. Choose a path before sector 3. Extract for the core. Keep XP and a quarter of your cells if you fall." % [order.brief, info.rule]
		order["purpose"] = info.goal
		order["order"] = "Optional  /  %s for 60 cells" % info.challenge.label
	if final_field():
		order.name = info.name
	# The authored listening yard needs its caller even if the roster is already full.
	params.merge({"run":self, "order":order, "place_pod":order.goal == "surveyor",
		"order_id":game.mission_ids(region)[int(final_field())], "seed":initial_seed + sector * 104729 + (97 if branch == "risk" else 0),
		"wild":"Cu" if order.get("mission_layout") == "listening_yard" else ""}, true)
	if not lead.is_empty():
		params.partner = lead
		params.support = support
	return params


func enter(sim) -> void:
	if sector == 0:
		start_level = sim.starting_level
		support_level = sim.support_starting_level
		health = sim.max_hp
	else:
		# Reload only the local XP copy, never the stored machine.
		sim.companion = lead
		sim.support = support
	sim.bond.picks = picks.duplicate()
	sim.bond.spent = spent
	sim.bond.reset_field(sim)
	sim.hp = minf(sim.max_hp, health)


func score(sim) -> int:
	var value := progress
	match info.challenge.metric:
		"caches": value += sim.caches
		"kills": value += sim.kills
		_: value += int(sim.dynamics.tally.get(info.challenge.metric, 0))
	return value


func collect(game, sim) -> Dictionary:
	assert(last_sector != sector and sim.state != "playing")
	last_sector = sector
	var result: Dictionary = sim.result()
	progress = score(sim)
	lead = sim.companion.duplicate()
	support = sim.support.duplicate()
	health = sim.hp
	spent = sim.bond.spent
	splits.append(result.time)
	counters += int(sim.dynamics.tally.get("counters", 0))
	links += int(sim.dynamics.tally.get("links", 0))
	time += result.time
	kills += result.kills
	cells += result.cells
	calls += sim.calls_used
	xp += result.companion_xp
	assist_xp += result.support_xp
	rescued = rescued or result.survivor
	if result.state == "extracted":
		if sector == 2 and branch == "risk":
			cells += 80
			reward += 80
		if not final_field():
			health = minf(sim.max_hp, health + (45.0 if (sector == 2 and branch == "shelter") or (sector == 3 and info.boss != "") else 22.0))
			var first: String = game.class_defaults[lead.type]
			var other: String = "" if support.is_empty() else game.class_defaults[support.type]
			offers = Bonds.offer(game.bonds, first, other, picks, initial_seed + sector * 313)
			return {}
		cleared = true
		if sim.returning != null:
			reward += sim.returning.prize
		result.record = {"route":branch, "seconds":time, "splits":splits.duplicate(),
			"challenge":progress >= int(info.challenge.target), "counters":counters, "links":links}
		if progress >= int(info.challenge.target):
			cells += 60
			reward += 60
	# A story sighting is independent of recruitment. A replay never duplicates a partner.
	var recruit := String(info.recruit)
	var found := recruit if cleared and recruit != "" and game.owned_count(recruit) == 0 and not game.pending_model(recruit) else ""
	result.merge({"expedition":true, "field_mission":game.mission_ids(region)[1] if cleared else "",
		"survivor":cleared and rescued, "creature":found, "companion_xp":xp, "support_xp":assist_xp,
		"cells":cells, "kept":cells if cleared else floori(cells * float(sim.cfg.death_keep)), "kills":kills, "time":time}, true)
	return result


func pick(index: int) -> void:
	var choice: String = offers[index]
	picks.append(choice)
	offers.clear()
	if choice == "Field Kit":
		health += 30.0


func depart(route := "") -> Dictionary:
	assert(last_sector == sector and picks.size() == sector + 1)
	if sector == 1:
		assert(route in ["risk", "shelter"])
		branch = route
	sector += 1
	return {"run":self, "region":region, "partner_id":lead.id, "support_id":support.get("id", -1)}
