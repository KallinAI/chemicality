extends Node
## Autoload "Game": static data tables (from res://data/*.json), the persistent save,
## and expedition rules, companion training, discoveries and mission rewards.

const VERSION := "1.0.0"
const GAME_ID := "chemicality"
const Perf = preload("res://scripts/performance.gd")
const Sim = preload("res://scripts/scavenge/sim.gd")
const Evolution = preload("res://scripts/evolution.gd")
const CREATURE_DIR := "res://data/creatures"
const SAVE_PATH := "user://chemicality.json"
const SAVE_VERSION := 3
const RARITY_ORDER := ["common", "uncommon", "rare", "legendary"]
const RARITY_COLORS := {"common": Color("#b9c7c3"), "uncommon": Color("#77d9c6"), "rare": Color("#ffd166"), "legendary": Color("#ff9866"), "epic": Color("#ff8fd0")}

## After each save is written; the browser build uploads it to the cloud copy (scripts/cloud.gd).
signal saved

var types: Dictionary = {}
var type_order: Array = []
## Creatures by id, loaded from data/creatures/*.json with every default filled in.
## (`models` is the same dictionary, kept as the save's term for a creature's design.)
var creatures: Dictionary = {}
var models: Dictionary = {}
## Periodic-table species by atomic number and by playable model ID.
var elements: Dictionary = {}
var elements_by_model: Dictionary = {}
## Problems found while loading creature files; the unit tests fail if this isn't empty.
var creature_errors: Array = []
## The fixed starting trio (tests and dev modes); real new games roll theirs (roll_starters).
var starters: Array = []
var starter_rules: Dictionary = {}
var class_defaults: Dictionary = {}
var enemies: Dictionary = {}
var regions: Array = []
var econ: Dictionary = {}
## Scavenge run tuning (data/scavenge.json).
var scavenge: Dictionary = {}
var name_pool: Array = []
var data_hash := ""

var save: Dictionary = {}
## Dev runs (autotest / demo / playtest) turn this off so they never touch the real save
## Test games live only in memory.
var persist := true
var save_path := SAVE_PATH
var rng := RandomNumberGenerator.new()
var _dev_run_counter := 0


func _ready() -> void:
	rng.randomize()
	# Dev modes must never migrate or overwrite the real save, so decide before loading it.
	for a in OS.get_cmdline_user_args():
		if a in ["--autotest", "--demo", "--scavenge-performance"] or a.begins_with("--playtest") or a.begins_with("--screen=") or a.begins_with("--replay=") or a.begins_with("--presentation-test"):
			persist = false
	var started := Time.get_ticks_usec()
	Perf.mark("boot.data")
	_load_data()
	Perf.elapsed("boot.data_ready", started)
	started = Time.get_ticks_usec()
	load_game()
	Perf.elapsed("boot.save_ready", started)


# --- Data -------------------------------------------------------------------

func _read_json(path: String) -> Variant:
	var f := FileAccess.open(path, FileAccess.READ)
	if f == null:
		push_error("Missing data file: " + path)
		return {}
	var text := f.get_as_text()
	data_hash = str(hash(data_hash + text))
	var data = JSON.parse_string(text)
	if data == null:
		push_error("Bad JSON in " + path)
		return {}
	return data


func _load_data() -> void:
	data_hash = ""
	var t: Dictionary = _read_json("res://data/types.json")
	types = t["types"]
	type_order = t["order"]
	var mach: Dictionary = _read_json("res://data/machines.json")
	starters = mach["starters"]
	starter_rules = mach.get("random_starters", {})
	class_defaults = mach.get("class_defaults", {})
	_load_creatures()
	_load_elements()
	for e in creature_errors:
		push_warning("Creature data: " + e)
	regions = _read_json("res://data/regions.json")
	econ = _read_json("res://data/economy.json")
	scavenge = _read_json("res://data/scavenge.json")
	scavenge["economy"] = econ
	enemies = scavenge.kinds
	var n: Dictionary = _read_json("res://data/names.json")
	name_pool = n["names"]


func type_color(id: String) -> Color:
	return Color(String(types[id]["color"]))


func type_name(id: String) -> String:
	return String(types[id]["name"])


## Damage multiplier when a creature of type `attacker` hits an enemy of type `defender`.
func _load_creatures() -> void:
	creatures = {}
	creature_errors = []
	var dir := DirAccess.open(CREATURE_DIR)
	if dir == null:
		creature_errors.append("%s: folder missing" % CREATURE_DIR)
		return
	var files := Array(dir.get_files()).filter(func(f): return f.ends_with(".json") and not f.begins_with("_"))
	files.sort()
	for f in files:
		var path: String = CREATURE_DIR + "/" + String(f)
		var text := FileAccess.get_file_as_string(path)
		data_hash = str(hash(data_hash + text))
		var json := JSON.new()
		if json.parse(text) != OK:
			creature_errors.append("%s: line %d: %s" % [path, json.get_error_line(), json.get_error_message()])
			continue
		if typeof(json.data) != TYPE_DICTIONARY:
			creature_errors.append("%s: must be a JSON object" % path)
			continue
		var cd: Dictionary = json.data
		if cd.get("id") != f.get_basename() or not types.has(cd.get("class", "")) or not cd.has("look"):
			creature_errors.append("%s: missing companion, element or appearance" % path)
			continue
		cd.look.merge({"body": "orb", "size": 1.0, "eyes": 2, "legs": 0, "spikes": 0, "tail": false, "horns": 0,
	"pattern": "none", "hue": 0.0, "glow": false, "atlas": "", "sprite": 0, "atlas_columns": 4, "atlas_rows": 2,
	"motion": "pounce", "attack_style": "spark", "attack_color": "", "windup": 0.16, "attack_reach": 5.0, "foot_y": 0.8, "faces_right": false})
		creatures[cd.id] = cd
	models = creatures


func _load_elements() -> void:
	elements.clear()
	elements_by_model.clear()
	var entries = _read_json("res://data/elements.json")
	if not entries is Array or entries.size() != 118:
		creature_errors.append("elements.json: expected 118 elements in atomic-number order")
		return
	var symbols := {}
	for number in range(1, 119):
		if not entries[number - 1] is Dictionary:
			creature_errors.append("elements.json: expected an element object at atomic number %d" % number)
			continue
		var entry: Dictionary = entries[number - 1]
		var symbol := String(entry.get("symbol", ""))
		var cls := String(entry.get("class", ""))
		var rarity := String(entry.get("rarity", ""))
		if entry.get("number") != number or symbol.is_empty() or symbols.has(symbol) \
				or not types.has(cls) or not RARITY_ORDER.has(rarity) \
				or String(entry.get("name", "")).is_empty() or String(entry.get("role", "")).is_empty():
			creature_errors.append("elements.json: invalid element at atomic number %d" % number)
			continue
		elements[number] = entry
		symbols[symbol] = true
		var builds: Array = entry.get("models", [])
		for j in builds.size():
			var id := String(builds[j])
			var cd := model(id)
			if cd.is_empty() or elements_by_model.has(id) or cd["class"] != cls or (j == 0 and cd["rarity"] != rarity):
				creature_errors.append("elements.json: invalid model %s for %s" % [id, symbol])
				continue
			elements_by_model[id] = entry
	for id in models:
		if not elements_by_model.has(id):
			creature_errors.append("elements.json: model %s has no element" % id)


func region(id: String) -> Dictionary:
	for r in regions:
		if r["id"] == id:
			return r
	return {}


## Region order chooses the scenery. Each pair of chapters is a single expedition.
func choose_region(rid: String) -> bool:
	if region(rid).is_empty() or save.route.has(rid) or current_region() != "":
		return false
	save.route.append(rid)
	add_log("%s   /   %s" % [region(rid).name, field_mission(pending_field_id()).contact])
	save_game()
	return true


func mission_ids(rid: String) -> Array:
	return [rid + "-1", rid + "-2"]


func region_cleared(rid: String) -> int:
	return mission_ids(rid).filter(func(id): return save.field_missions.has(id)).size()


func region_complete(rid: String) -> bool:
	return region_cleared(rid) == 2


func current_region() -> String:
	for rid: String in save.get("route", []):
		if not region_complete(rid):
			return rid
	return ""


func region_tier(rid: String) -> int:
	var route: Array = save.get("route", [])
	return route.find(rid) if route.has(rid) else mini(route.size(), regions.size() - 1)


func field_mission(id: String) -> Dictionary:
	var rid := id.get_slice("-", 0)
	var slot := mission_ids(rid).find(id)
	if slot < 0 or not save.get("route", []).has(rid):
		return {}
	var index := region_tier(rid) * 2 + slot
	var mission: Dictionary = scavenge.campaign_missions[index].duplicate()
	mission.merge({"region": rid, "chapter": index + 1})
	return mission


func pending_field_id() -> String:
	var rid := current_region()
	if rid != "":
		for id: String in mission_ids(rid):
			if not save.field_missions.has(id):
				return id
	return ""


func companion_memory(m: Dictionary) -> String:
	var friend := String(m.get("field_friend", ""))
	if friend == "Mara":
		return "Brought Mara home"
	return "Befriended " + model_name(friend) if models.has(friend) else ""


func field_message(text: String) -> String:
	var partner := machine_by_id(int(save.get("field_companion", -1)))
	return text.replace("{partner}", partner.get("name", "One of the creatures"))


func cores() -> int:
	return (save.get("cores", {}) as Dictionary).size()


func has_core(type_id: String) -> bool:
	return (save.get("cores", {}) as Dictionary).has(type_id)


## Mara’s pod is in the first region the player chooses.
func ridge_region() -> String:
	return str(save.route.front()) if not save.get("route", []).is_empty() else ""


func ridge_waiting(rid: String) -> bool:
	return rid != "" and rid == ridge_region() and not save.get("survivor_home", false)


func mark_camp_seen() -> void:
	var visit := 2 if save.get("survivor_home", false) else int(ridge_region() != "")
	if visit > int(save.get("camp_seen", 0)):
		save["camp_seen"] = visit
		save_game()


# --- Creatures ("models": the unique creatures inside each class) -----------

func model(id: String) -> Dictionary:
	return models.get(id, {})


func element_for_model(id: String) -> Dictionary:
	return elements_by_model.get(id, {})


func element_symbol(id: String) -> String:
	return String(element_for_model(id).get("symbol", id))


func model_name(id: String) -> String:
	return String(models.get(id, {}).get("name", id))


func form_name(id: String, level: int) -> String:
	return Evolution.form_name(model(id), level)


## A class's creatures, commonest first, then by id (a stable order for the field guide).
func models_of_class(cls: String) -> Array:
	var out := []
	for id in models:
		if models[id]["class"] == cls:
			out.append(id)
	out.sort_custom(func(a, b):
		var ra := RARITY_ORDER.find(models[a]["rarity"])
		var rb := RARITY_ORDER.find(models[b]["rarity"])
		return ra < rb if ra != rb else String(a) < String(b))
	return out


## Primary builds of every species in a class (the first build of each element), common first.
func guide_species(cls: String) -> Array:
	return models_of_class(cls).filter(func(id): return String(element_for_model(id).get("models", [id])[0]) == id)


func guide_met_count(ids: Array) -> int:
	var count := 0
	for id in ids:
		var builds: Array = element_for_model(id).get("models", [id])
		if builds.any(func(build): return has_met(build)):
			count += 1
	return count


func creature_summary(cd: Dictionary) -> String:
	return "%s   /   %s" % [Sim.field_attack(scavenge, cd["class"]).name, Sim.field_skill(cd["class"])]


func default_model(cls: String) -> String:
	var preferred := String(class_defaults.get(cls, ""))
	if models.has(preferred):
		return preferred
	var ids := models_of_class(cls)
	return ids[0] if not ids.is_empty() else ""


func rarity_color(r: String) -> Color:
	return RARITY_COLORS.get(r, Color.WHITE)


# --- Save -------------------------------------------------------------------

func has_save() -> bool:
	return not save.is_empty() and not (save.get("machines", []) as Array).is_empty()


func load_game() -> void:
	save = {}
	if not FileAccess.file_exists(save_path):
		return
	var f := FileAccess.open(save_path, FileAccess.READ)
	if f == null:
		return
	var data = JSON.parse_string(f.get_as_text())
	if typeof(data) != TYPE_DICTIONARY or data.get("game") != GAME_ID:
		push_warning("Unrecognized save file.")
		return
	save = data
	_normalize()


## JSON stores every number as a float; put the ints back.
func _normalize() -> void:
	for key in ["version", "next_id", "cells", "scavenges", "dry_runs", "field_companion", "field_support"]:
		save[key] = int(save.get(key, 0))
	for m in save.get("machines", []):
		for key in ["id", "level", "power", "haste"]:
			m[key] = int(m.get(key, 0))
		if int(save.get("version", 1)) >= 2 and not models.has(String(m.get("model", ""))) and default_model(String(m["type"])) != "":
			m["model"] = default_model(String(m["type"]))
		if models.has(String(m.get("model", ""))):
			m["element"] = element_symbol(String(m["model"]))
		m["xp"] = float(m.get("xp", 0.0))
		# Banked XP past this level's need (e.g. after an XP curve change) becomes levels.
		add_xp(m, 0.0)
	var bench := []
	for id in save.get("bench", []):
		bench.append(int(id))
	save["bench"] = bench
	for key in ["met", "field_missions", "cores"]:
		if not save.get(key) is Dictionary:
			save[key] = {}
	save.route = save.get("route", [])
	save.log = save.get("log", [])
	# Removed creature files must not leave an unusable reveal blocking the map.
	save["finds"] = (save.get("finds", []) as Array).filter(func(f): return models.has(String(f.get("model", ""))))
	for find in save["finds"]:
		save["met"][String(find["model"])] = true
	for m in save.get("machines", []):
		var mid := String(m.get("model", ""))
		if models.has(mid):
			save["met"][mid] = true


func save_game() -> void:
	if persist and _write_save():
		saved.emit()


func _write_save() -> bool:
	if not persist:
		return false
	var f := FileAccess.open(save_path, FileAccess.WRITE)
	if f == null:
		push_error("Could not write save: %s" % FileAccess.get_open_error())
		return false
	f.store_string(JSON.stringify(save, "\t"))
	return true


func save_text() -> String:
	return JSON.stringify(save)


## Replaces this save with one from the cloud. Not a new save, so it isn't uploaded back.
func adopt_save(text: String) -> bool:
	var data = _parse_quietly(text)
	if typeof(data) != TYPE_DICTIONARY or data.get("game") != GAME_ID or not data.get("machines") is Array or data.machines.is_empty():
		return false
	save = data
	_normalize()
	_write_save()
	return true


## Cloud text can be anything, so a bad parse is a normal result, not an engine error.
func _parse_quietly(text: String) -> Variant:
	var json := JSON.new()
	return json.data if json.parse(text) == OK else null


func save_summary(text: String) -> String:
	var data = _parse_quietly(text)
	if typeof(data) != TYPE_DICTIONARY:
		return "no progress"
	return "%d missions cleared, %d companions" % [(data.get("field_missions", {}) as Dictionary).size(), (data.get("machines", []) as Array).size()]


## Three common companions from different elements.
func roll_starters() -> Array:
	if starter_rules.is_empty():
		return starters.duplicate()
	var rarities: Array = starter_rules.get("rarities", ["common"])
	var eligible: Array = starter_rules.get("pool", models.keys())
	var pool := eligible.filter(func(id): return models.has(id) and rarities.has(String(models[id]["rarity"])))
	var count := int(starter_rules.get("count", 3))
	for attempt in 50:
		for i in range(pool.size() - 1, 0, -1):
			var j := rng.randi_range(0, i)
			var tmp = pool[i]
			pool[i] = pool[j]
			pool[j] = tmp
		var picks := []
		var classes := []
		for id in pool:
			var cd: Dictionary = models[id]
			if bool(starter_rules.get("distinct_classes", true)) and classes.has(cd["class"]):
				continue
			picks.append(String(id))
			classes.append(cd["class"])
			if picks.size() == count:
				return picks
	return starters.duplicate()


## `picks`: the starting creatures (from roll_starters); empty uses the fixed "starters" list.
func new_game(starter_names: Array, picks: Array = []) -> void:
	var trio: Array = picks if not picks.is_empty() else starters
	save = {
		"version": SAVE_VERSION,
		"game": GAME_ID,
		"next_id": 1,
		"machines": [],
		"bench": [],
		"field_missions": {},
		"cores": {},
		"route": [],
		"met": {},
		"finds": [],
		"log": [],
		"cells": 0,
	}
	for i in trio.size():
		var m := make_machine(String(trio[i]), String(starter_names[i]))
		save["machines"].append(m)
		save["bench"].append(m["id"])
		save["met"][String(trio[i])] = true
	var companions := String(starter_names[0])
	if starter_names.size() > 1:
		companions = "%s and %s" % [", ".join(starter_names.slice(0, -1)), starter_names[-1]]
	add_log("Day 1. I followed a distress signal into a canyon and crashed. Three taps woke me. %s pulled me free. My surveyor is missing. We’ll find her and bring eight cores back to power the Beacon." % companions)
	save_game()


func add_log(text: String) -> void:
	var log_lines: Array = save.get("log", [])
	log_lines.append(text)
	save["log"] = log_lines


# --- Owned creatures (stored as "machines" in the save) ------------------------

func make_machine(model_id: String, mname: String) -> Dictionary:
	var md: Dictionary = models[model_id]
	var m := {
		"id": int(save["next_id"]),
		"name": mname,
		"type": String(md["class"]),
		"model": model_id,
		"element": element_symbol(model_id),
		"level": 1,
		"xp": 0.0,
		"power": 0,
		"haste": 0,
	}
	save["next_id"] = int(save["next_id"]) + 1
	return m


func machine_by_id(id: int) -> Dictionary:
	for m in save.get("machines", []):
		if int(m["id"]) == id:
			return m
	return {}


func bench_machines() -> Array:
	var out := []
	for id in save.get("bench", []):
		var m := machine_by_id(int(id))
		if not m.is_empty():
			out.append(m)
	return out


func owned_count(model_id: String) -> int:
	var n := 0
	for m in save.get("machines", []):
		if m.get("model", "") == model_id:
			n += 1
	return n


func random_names(count: int) -> Array:
	var used := {}
	for m in save.get("machines", []):
		used[m["name"]] = true
	var pool := name_pool.filter(func(n): return not used.has(n))
	pool.shuffle()
	var out := []
	for i in count:
		out.append(pool[i] if i < pool.size() else "Unit-%d" % rng.randi_range(100, 999))
	return out


func xp_to_next(level: int) -> float:
	return Evolution.xp_to_next(econ, level)


## Maximum companions visible around the campfire.
func bench_size() -> int:
	return int(econ.get("bench_size", 6))


func xp_fraction(m: Dictionary) -> float:
	return 1.0 if int(m.level) >= int(econ.level_cap) else float(m.xp) / xp_to_next(int(m.level))


func xp_progress(m: Dictionary) -> String:
	if int(m.level) >= int(econ.level_cap):
		return "MAX"
	return "%d/%d XP" % [floori(float(m.xp)), ceili(xp_to_next(int(m.level)))]


func level_growth(level: int) -> float:
	return Evolution.level_growth(econ, level)


func add_xp(m: Dictionary, amount: float) -> int:
	return Evolution.add_xp(econ, m, amount)


# --- Scavenge runs -----------------------------------------------------------

const PREFS_PATH := "user://prefs.cfg"
var _look_speed := -1.0
## Re-enable the optional eye view and its controls together. No save migration.
var field_first_person_enabled := false
var field_third_person := true


## Mouse look speed for scavenge runs, as a multiple of the default. A device preference, kept apart
## from the save so a new game or a cloud save from another computer leaves it alone.
func look_speed() -> float:
	if _look_speed < 0.0:
		_look_speed = 1.0
		var cf := ConfigFile.new()
		if persist and cf.load(PREFS_PATH) == OK:
			_look_speed = clampf(float(cf.get_value("scavenge", "look_speed", 1.0)), 0.25, 2.5)
	return _look_speed


func set_look_speed(value: float) -> void:
	_look_speed = clampf(value, 0.25, 2.5)
	if persist:
		var cf := ConfigFile.new()
		cf.load(PREFS_PATH)
		cf.set_value("scavenge", "look_speed", _look_speed)
		cf.save(PREFS_PATH)


## Reactor cells banked from scavenge runs.
func cells() -> int:
	return int(save.get("cells", 0))


## Permanent training belongs to an individual, independent of the two field slots.
func training_cost(member: Dictionary, stat: String) -> int:
	if member.is_empty() or stat not in ["power", "haste"]:
		return -1
	var rank := int(member.get(stat, 0))
	var costs: Array = scavenge.training.costs
	return int(costs[rank]) if rank >= 0 and rank < costs.size() else -1


func train_companion(id: int, stat: String) -> bool:
	var member := machine_by_id(id)
	var cost := training_cost(member, stat)
	if cost < 0 or cells() < cost:
		return false
	save.cells = cells() - cost
	member[stat] = int(member.get(stat, 0)) + 1
	save_game()
	return true


func scavenge_region() -> String:
	var active := current_region()
	if active != "":
		return active
	return str(save.route.back()) if not save.get("route", []).is_empty() else str(regions[0].id)


## Banks a finished scavenge run (scripts/scavenge/sim.gd result) and returns the cells kept. A creature
## brought home from `rid` waits at camp for a name. A sighting is followed by one quiet extraction.
func bank_scavenge(result: Dictionary, rid := "", touchdown := false) -> int:
	var partner := machine_by_id(int(result.get("partner_id", -1)))
	var xp := float(result.get("companion_xp", 0))
	if not partner.is_empty() and xp > 0:
		add_xp(partner, xp)
	var support := machine_by_id(int(result.get("support_id", -1)))
	var support_xp := int(result.get("support_xp", 0))
	if not support.is_empty() and support != partner and support_xp > 0:
		add_xp(support, support_xp)
	if touchdown:
		# The crash tutorial doesn't advance discoveries or campaign missions.
		var recovered := int(result.kept)
		save["cells"] = cells() + recovered
		save_game()
		return recovered
	var id := String(result.get("field_mission", ""))
	var found := String(result.get("creature", ""))
	if result.get("state") == "extracted":
		if result.get("survivor", false) and ridge_waiting(rid):
			save["survivor_home"] = true
			if not partner.is_empty():
				partner["field_friend"] = "Mara"
		elif models.has(found) and not partner.is_empty() and not partner.has("field_friend"):
			partner["field_friend"] = found
		var chapter := field_mission(id)
		if not chapter.is_empty() and chapter.region == rid and id == pending_field_id():
			if chapter.goal != "surveyor" or result.get("survivor", false):
				save.field_missions[id] = true
				add_log("Chapter %d · %s. %s" % [chapter.chapter, chapter.name, field_message(chapter.report)])
				if region_complete(rid):
					save.cores[region(rid).type] = true
					add_log("%s core recovered (%d/8)." % [region(rid).name, cores()])
					if cores() == regions.size():
						save.departure_pending = true
				else:
					add_log(field_mission(pending_field_id()).contact)
	if found != "" and models.has(found):
		queue_find(found, rid if rid != "" else String(homes_of(found)[0]))
	if result.get("sighted", false) or found != "":
		save["dry_runs"] = 0
		save["sighting_rest"] = true
	elif result.get("state") == "extracted":
		if save.get("sighting_rest", false):
			save["sighting_rest"] = false
		else:
			save["dry_runs"] = int(save.get("dry_runs", 0)) + 1
	var kept := int(result.get("kept", 0))
	save["cells"] = cells() + kept
	save["scavenges"] = int(save.get("scavenges", 0)) + 1
	save_game()
	return kept


# --- Discoveries: wild creatures met while scavenging ---------------------------
# Each region is home to every species of its class (habitat). A scavenge run may hold one of them
# (roll_sighting); calming it and extracting queues its reveal at camp. Rare and Legendary
# creatures roam across all regions.

## Optional expeditions are available anywhere already visited.
func scavenge_regions() -> Array:
	return save.get("route", []).duplicate()


func field_partner(touchdown := false) -> Dictionary:
	var partner := machine_by_id(int(save.get("field_companion", -1)))
	if (touchdown or partner.is_empty()) and not save.get("machines", []).is_empty():
		return save.machines[0]
	return partner


func field_support(partner: Dictionary, id: int) -> Dictionary:
	if id < 0 or partner.is_empty() or id == int(partner.id):
		return {}
	return machine_by_id(id)


## Decide the encounter once so all selected models can load in parallel.
func plan_scavenge(params: Dictionary) -> Dictionary:
	var rid := String(params.get("region", scavenge_region()))
	var run_seed := int(params.get("seed", Time.get_ticks_usec() % 2147483647))
	var order_id := String(params.get("field_mission", ""))
	var order := field_mission(order_id)
	if order.get("region") != rid or (not save.field_missions.has(order_id) and order_id != pending_field_id()):
		order = {}
		order_id = ""
	var place_pod: bool = order.get("goal") == "surveyor"
	var story_encounter: bool = order.get("mission_layout") == "listening_yard" and not save.get("field_missions", {}).has(order_id)
	var touchdown := bool(params.get("touchdown", false))
	var wild := ""
	if touchdown:
		# This stretch is open for 20 m, then turns left to the dish.
		run_seed = 197
	elif params.has("wild"):
		wild = String(params.wild)
	else:
		wild = roll_sighting(rid, run_seed, story_encounter, order.is_empty())
	var partner := machine_by_id(params.partner_id) if params.has("partner_id") else field_partner(touchdown)
	var support_id := int(params.get("support_id", save.get("field_support", -1)))
	var support := {} if touchdown else field_support(partner, support_id)
	return params.merged({"region": rid, "seed": run_seed, "order": order, "order_id": order_id,
		"place_pod": place_pod, "discover_rescue": false, "wild": wild, "partner": partner, "support": support}, true)


## Roll a sighting, then a rarity and eligible build. Picking a rarity first keeps the size of
## the roaming pool from making Rare and Legendary sightings more common than intended.
func roll_sighting(rid: String, seed_value: int, story_encounter := false, supply := false) -> String:
	if not story_encounter and save.get("sighting_rest", false):
		return ""
	var d: Dictionary = scavenge["discovery"]
	var r := RandomNumberGenerator.new()
	# The caller waiting in the colony is the same individual on a retry.
	r.seed = hash([rid, "echo"]) if story_encounter else hash([seed_value, "wild"])
	var chance := float(d["chance"]) + float(d["pity_step"]) * int(save.get("dry_runs", 0))
	chance = minf(chance, float(d["max_chance"]))
	# The shorter route leaves fewer supply trips. Reserve the first encounter
	# in an unfamiliar habitat for a local species before rolling roamers.
	var local_intro := supply and region_cleared(rid) > 0 and guide_met_count(region_residents(rid)) == 0
	if supply:
		chance = 1.0 if local_intro else maxf(chance, float(d["supply_chance"]))
	if not story_encounter and r.randf() >= chance:
		return ""
	var waiting: Array = (save.get("finds", []) as Array).map(func(f): return String(f["model"]))
	var pools := {}
	for id in habitat(rid):
		var rarity := String(model(id)["rarity"])
		if owned_count(id) == 0 and not waiting.has(id):
			if not pools.has(rarity):
				pools[rarity] = []
			pools[rarity].append(id)
	var choices := []
	var weights := PackedFloat32Array()
	for rarity in RARITY_ORDER:
		if (story_encounter or local_intro) and is_roaming(rarity) and (pools.has("common") or pools.has("uncommon")):
			continue
		var weight := float(d["weights"].get(rarity, 0.0))
		if pools.has(rarity) and weight > 0.0:
			choices.append(rarity)
			weights.append(weight)
	if choices.is_empty():
		return ""
	var candidates: Array = pools[choices[r.rand_weighted(weights)]]
	var build_weights := PackedFloat32Array()
	for id in candidates:
		build_weights.append(1.0 if has_met(id) else float(d["unmet_bonus"]))
	return String(candidates[r.rand_weighted(build_weights)])


## Queues a creature's reveal at camp (befriend / let_go decide), marking its species as met.
func queue_find(model_id: String, rid: String) -> Dictionary:
	var find := {"model": model_id, "region": rid, "stage": "", "source": "scavenge", "new": not has_met(model_id)}
	save["met"][model_id] = true
	(save["finds"] as Array).append(find)
	return find


## Regional species for the local guide counts. Roaming creatures count in the full guide.
func region_residents(rid: String) -> Array:
	return guide_species(String(region(rid).get("type", ""))).filter(func(id): return not is_roaming(String(model(id)["rarity"])))


func is_roaming(rarity: String) -> bool:
	return rarity == "rare" or rarity == "legendary"


## Eligible builds for a run, before filtering out owned and pending companions.
func habitat(rid: String) -> Array:
	var cls := String(region(rid).get("type", ""))
	if cls == "":
		return []
	var cleared := region_cleared(rid)
	var eligible := models.keys().filter(func(id):
		var creature: Dictionary = models[id]
		var rarity := String(creature["rarity"])
		return is_roaming(rarity) or (creature["class"] == cls and cleared >= rarity_gate(rarity)))
	eligible.sort()
	return eligible


## Stages a region needs to unlock one of its local rarities.
func rarity_gate(rarity: String) -> int:
	return int(scavenge["discovery"]["open_after"].get(rarity, 99))


## Region associated with the build's class, also used if an old find has no region.
func homes_of(model_id: String) -> Array:
	var cls := String(model(model_id).get("class", ""))
	return regions.filter(func(r): return String(r["type"]) == cls).map(func(r): return String(r["id"]))


func has_met(model_id: String) -> bool:
	return (save.get("met", {}) as Dictionary).has(model_id)


## The next saved reveal: {"model", "region", "stage", "new"}; legacy finds may have no stage.
func pending_find() -> Dictionary:
	var finds: Array = save.get("finds", [])
	return finds[0] if not finds.is_empty() else {}


## Keeps the pending find under a name, at level 1. It joins the squad if there's room.
func befriend(mname: String) -> Dictionary:
	var find := pending_find()
	if find.is_empty():
		return {}
	var model_id := String(find["model"])
	var m := make_machine(model_id, mname)
	save["machines"].append(m)
	if (save["bench"] as Array).size() < bench_size():
		save["bench"].append(m["id"])
	save["finds"].pop_front()
	add_log("Met %s, a %s, in %s. %s" % [mname, model_name(model_id), region(String(find["region"])).get("name", ""), String(models[model_id]["desc"])])
	save_game()
	return m


func let_go() -> void:
	if not pending_find().is_empty():
		save["finds"].pop_front()
	save_game()
