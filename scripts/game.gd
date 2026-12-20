extends Node
## Autoload "Game": static data tables (from res://data/*.json), the persistent save,
## and campaign rules that live outside a single stage (XP, salvage, discoveries, results).

const VERSION := "0.5.0"
const Perf = preload("res://scripts/performance.gd")
const Schema = preload("res://scripts/creature_schema.gd")
const Evolution = preload("res://scripts/evolution.gd")
const CREATURE_DIR := "res://data/creatures"
const SAVE_PATH := "user://save.json"
const SAVE_VERSION := 3
const RARITY_ORDER = Schema.RARITIES
const RARITY_COLORS := {"common": Color("#b9c7c3"), "uncommon": Color("#77d9c6"), "rare": Color("#ffd166"), "legendary": Color("#ff9866"), "epic": Color("#ff8fd0")}

## After each save is written; the browser build uploads it to the cloud copy (scripts/cloud.gd).
signal saved

var types: Dictionary = {}
var type_order: Array = []
var strong_mult := 1.5
var weak_mult := 0.5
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
var affixes: Dictionary = {}
## What a region's own enemies and each boss do beyond walking (enemies.json "natives", "bosses").
var natives: Dictionary = {}
var native_traits: Dictionary = {}
var boss_mechs: Dictionary = {}
var waves: Dictionary = {}
var cards: Array = []
var upgrades: Dictionary = {}
var reactions: Dictionary = {}
var mutators: Dictionary = {}
var _reaction_by_pair := {}
var regions: Array = []
var stages: Array = []
var econ: Dictionary = {}
## Scavenge run tuning (data/scavenge.json).
var scavenge: Dictionary = {}
var name_pool: Array = []
var data_hash := ""

var save: Dictionary = {}
## Dev runs (autotest / demo / playtest) turn this off so they never touch the real save
## and write their run logs to user://runs_dev instead of user://runs.
var persist := true
var save_path := SAVE_PATH
var rng := RandomNumberGenerator.new()
var _dev_run_counter := 0


func _ready() -> void:
	rng.randomize()
	# Dev modes must never migrate or overwrite the real save, so decide before loading it.
	for a in OS.get_cmdline_user_args():
		if a in ["--autotest", "--demo", "--scavenge-performance", "--navigation-performance"] or a.begins_with("--playtest") or a.begins_with("--screen=") or a.begins_with("--replay=") or a.begins_with("--presentation-test"):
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
	strong_mult = float(t["strong_mult"])
	weak_mult = float(t["weak_mult"])
	var mach: Dictionary = _read_json("res://data/machines.json")
	starters = mach["starters"]
	starter_rules = mach.get("random_starters", {})
	class_defaults = mach.get("class_defaults", {})
	_load_creatures()
	_load_elements()
	for e in creature_errors:
		push_warning("Creature data: " + e)
	var en: Dictionary = _read_json("res://data/enemies.json")
	enemies = en["kinds"]
	affixes = en["affixes"]
	natives = en.get("natives", {})
	native_traits = natives.get("traits", {})
	boss_mechs = en.get("bosses", {})
	waves = _read_json("res://data/waves.json")
	var c: Dictionary = _read_json("res://data/cards.json")
	cards = c["cards"]
	upgrades = _read_json("res://data/upgrades.json")
	reactions = _read_json("res://data/reactions.json")
	mutators = _read_json("res://data/mutators.json")
	_reaction_by_pair.clear()
	for r in reactions["reactions"]:
		_reaction_by_pair[_pair_key(String(r["pair"][0]), String(r["pair"][1]))] = r
	var s: Dictionary = _read_json("res://data/stages.json")
	regions = s["regions"]
	stages = s["stages"]
	econ = _read_json("res://data/economy.json")
	scavenge = _read_json("res://data/scavenge.json")
	scavenge["economy"] = econ
	for kind in scavenge.kinds:
		scavenge.kinds[kind]["xp"] = enemies[kind].xp
	var n: Dictionary = _read_json("res://data/names.json")
	name_pool = n["names"]


func type_color(id: String) -> Color:
	return Color(String(types[id]["color"]))


func type_name(id: String) -> String:
	return String(types[id]["name"])


## Damage multiplier when a creature of type `attacker` hits an enemy of type `defender`.
func type_mult(attacker: String, defender: String) -> float:
	var t: Dictionary = types.get(attacker, {})
	if defender in t.get("strong", []):
		return strong_mult
	if defender in t.get("weak", []):
		return weak_mult
	return 1.0


## Types that deal bonus damage to `type_id` enemies.
func counters_of(type_id: String) -> Array:
	var out := []
	for t in type_order:
		if type_id in types[t]["strong"]:
			out.append(t)
	return out


## Types that deal reduced damage to `type_id` enemies.
func resisted_by(type_id: String) -> Array:
	var out := []
	for t in type_order:
		if type_id in types[t]["weak"]:
			out.append(t)
	return out


func is_playable_type(type_id: String) -> bool:
	return not models_of_class(type_id).is_empty()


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
		var errs := Schema.validate(json.data, path)
		creature_errors.append_array(errs)
		if errs.is_empty():
			creatures[json.data["id"]] = Schema.with_defaults(json.data)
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


func region_index(id: String) -> int:
	for i in regions.size():
		if regions[i]["id"] == id:
			return i
	return 0


func stage_by_id(id: String) -> Dictionary:
	for s in stages:
		if s["id"] == id:
			return s
	return {}


## The wave set a stage uses. Region stages take theirs from the region's tier (economy.json
## "tier_waves"); the finale names its own. Pass `tier` to pin it (replays, balance runs).
func wave_key(stage: Dictionary, tier: int = -1) -> String:
	if String(stage.get("region", "")) == "":
		return String(stage["waves"])
	var keys: Array = econ["tier_waves"]
	var t := tier if tier >= 0 else region_tier(String(stage["region"]))
	return String(keys[clampi(t, 0, keys.size() - 1)])


func wave_config(stage: Dictionary, tier: int = -1) -> Dictionary:
	var base: Dictionary = waves[wave_key(stage, tier)]
	if stage.get("boss") != "titan":
		return base
	var patrol := base.duplicate()
	var first := (tier if tier >= 0 else region_tier(String(stage["region"]))) == 0 and not stage.has("requires")
	patrol["count"] = base["opening_count"] if first else base["patrol_count"]
	return patrol


## Enemy health for the Nth region started (economy.json "tier_hp"). The wave sets only change every
## few regions; this gives every region its own step.
func tier_hp(tier: int) -> float:
	var steps: Array = econ.get("tier_hp", [])
	return float(steps[clampi(tier, 0, steps.size() - 1)]) if not steps.is_empty() else 1.0


## The first wave whose natives carry their region's trait, by the wave set's ring.
func native_from(ring: int) -> int:
	return int((natives.get("from", {}) as Dictionary).get(str(ring), 1))



## The ring (1-3) of the wave set a stage uses now; it sets how many conditions roll and the opening
## Charge. 0 for the finale.
func stage_ring(stage: Dictionary, tier: int = -1) -> int:
	return int(wave_config(stage, tier).get("ring", 1))


## The element type of a stage's region ("" for the finale, which mixes every type).
func stage_type(stage: Dictionary) -> String:
	if String(stage.get("region", "")) == "":
		return ""
	return String(region(String(stage["region"])).get("type", ""))


func stage_color(stage: Dictionary) -> Color:
	var t := stage_type(stage)
	return type_color(t) if t != "" else Color("#ffd166")


func stage_place(stage: Dictionary) -> String:
	if String(stage.get("region", "")) == "":
		return "Crash Site"
	return String(region(String(stage["region"])).get("name", ""))


# --- Campaign: one region at a time -------------------------------------------
# You pick a direction, clear that region's 6 stages in order, then pick the next. A region joins
# save["route"] when one of its stages is first cleared; its tier (how many regions came before it)
# picks its wave set. Cleared stages can always be replayed.

func region_stages(rid: String) -> Array:
	return stages.filter(func(s): return String(s.get("region", "")) == rid)


func region_cleared(rid: String) -> int:
	var cleared: Dictionary = save.get("cleared", {})
	return region_stages(rid).filter(func(s): return cleared.has(s["id"])).size()


func region_complete(rid: String) -> bool:
	return save.get("cleared", {}).has(rid + "3b") and save.get("field_missions", {}).has(rid + "2") and save.get("field_missions", {}).has(rid + "3b")


func regions_completed() -> int:
	return regions.filter(func(r): return region_complete(String(r["id"]))).size()


## The region you're partway through, or "" when you're free to pick a direction.
func current_region() -> String:
	for rid in save.get("route", []):
		if not region_complete(String(rid)):
			return String(rid)
	return ""


## How many regions were finished before this one was started (a region not started yet would be
## started now). 0 is the first region.
func region_tier(rid: String) -> int:
	var route: Array = save.get("route", [])
	var i := route.find(rid)
	return i if i >= 0 else regions_completed()


## The next uncleared stage in the active region, otherwise a new direction the squad counters.
## Once every region is secured, point to the beacon (or its replay after the campaign ends).
func recommended_stage() -> Dictionary:
	var cur := current_region()
	if cur != "":
		for suffix in ["2", "3b"]:
			var anchor := stage_by_id(cur + suffix)
			if field_mission_available(anchor):
				return anchor
		for st in region_stages(cur):
			if not save.get("cleared", {}).has(st["id"]) and stage_unlocked(st):
				return st
	if regions_completed() >= regions.size():
		return stage_by_id("beacon")
	var best := {}
	var best_score := -INF
	for r in regions:
		if region_complete(String(r["id"])):
			continue
		var score := 0.0
		for m in bench_machines():
			score += type_mult(String(m["type"]), String(r["type"]))
		# A direction begun before the route existed resumes at its next stage, not its cleared opener.
		var first: Array = region_stages(String(r["id"])).filter(func(s): return not save.get("cleared", {}).has(s["id"]) and stage_unlocked(s))
		if not first.is_empty() and score > best_score:
			best_score = score
			best = first[0]
	return best


## Each region is a chain of 6 stages ("requires" the previous one). While a region is in progress,
## the others stay locked; the finale needs every region.
func stage_unlocked(stage: Dictionary) -> bool:
	var cleared: Dictionary = save.get("cleared", {})
	if cleared.has(stage["id"]):
		return true
	if stage.get("finale", false):
		return regions_completed() >= regions.size()
	var req := String(stage.get("requires", ""))
	if req != "" and not cleared.has(req):
		return false
	if _chapter_after(req) != "":
		return false
	var cur := current_region()
	return cur == "" or cur == String(stage["region"])


# The rescue keeps the original chapter key for saves, even though the signal now
# arrives as soon as the player holds the wreck in their first region.
func _chapter_after(previous: String) -> String:
	if previous == "":
		return ""
	var rid := current_region()
	if rid != "" and previous == rid + "1" and region_tier(rid) == 0:
		previous = rid + "2"
	return previous if field_mission_available(stage_by_id(previous)) else ""


## A field slot identifies one of the two chapters assigned to this region.
func field_slot(stage: Dictionary) -> bool:
	var rid := String(stage.get("region", ""))
	return rid != "" and stage.get("id") in [rid + "2", rid + "3b"]


func field_mission(id: String) -> Dictionary:
	var stage := stage_by_id(id)
	if not field_slot(stage):
		return {}
	var rid := String(stage["region"])
	var index := (save.get("route", []) as Array).find(rid)
	if index < 0:
		return {}
	var chapter := index * 2 + int(id == rid + "3b")
	var mission: Dictionary = scavenge["campaign_missions"][chapter].duplicate()
	mission.merge({"region":rid, "chapter":chapter + 1})
	return mission


func defense_story(stage: Dictionary) -> String:
	if stage.is_empty() or save.get("cleared", {}).has(stage.id):
		return ""
	if stage.get("finale", false):
		return "Hold the Beacon until Kestrel lands. Everyone at camp is counting on us."
	var leg := region_tier(stage.region)
	return scavenge.campaign_defenses[leg][_stage_order(stage) - 2]


func defense_contact(stage: Dictionary) -> String:
	if stage.get("finale", false):
		return ""
	var leg := region_tier(stage.region)
	var slot := String(stage.id).trim_prefix(stage.region)
	var first := "1" if leg == 0 else "2"
	if slot != first and slot != "3b":
		return ""
	return scavenge.campaign_missions[leg * 2 + int(slot == "3b")].contact


func companion_memory(m: Dictionary) -> String:
	var friend := String(m.get("field_friend", ""))
	if friend == "Mara":
		return "Brought Mara home"
	return "Befriended " + model_name(friend) if models.has(friend) else ""


func field_message(text: String) -> String:
	var partner := machine_by_id(int(save.get("field_companion", -1)))
	return text.replace("{partner}", partner.get("name", "One of the creatures"))


func field_mission_available(stage: Dictionary) -> bool:
	if not field_slot(stage) or current_region() != stage["region"]:
		return false
	var id := String(stage["id"])
	var done: Dictionary = save.get("field_missions", {})
	var rid := String(stage["region"])
	var anchor := rid + "1" if id == rid + "2" and region_tier(rid) == 0 else id
	return save["cleared"].has(anchor) and not done.has(id) and (id == rid + "2" or done.has(rid + "2"))


func pending_field_id() -> String:
	var rid := current_region()
	if rid != "":
		for suffix in ["2", "3b"]:
			if field_mission_available(stage_by_id(rid + suffix)):
				return rid + suffix
	return ""


func unlock_hint(stage: Dictionary) -> String:
	var previous := _chapter_after(String(stage.get("requires", "")))
	if previous != "":
		return "Complete %s in Scavenge." % field_mission(previous)["name"]
	if stage.get("finale", false):
		return "Secure all 8 regions to power the beacon (%d/8)." % regions_completed()
	var req := String(stage.get("requires", ""))
	if req != "" and not save.get("cleared", {}).has(req):
		return "Clear %s first." % stage_by_id(req).get("name", req)
	var cur := current_region()
	if cur != "" and cur != String(stage.get("region", "")):
		return "Finish %s first (%d/%d stages)." % [region(cur)["name"], region_cleared(cur), region_stages(cur).size()]
	return ""


func has_mastery(type_id: String) -> bool:
	return (save.get("mastery", {}) as Dictionary).has(type_id)


# --- Reactions and conditions -------------------------------------------------

static func _pair_key(a: String, b: String) -> String:
	return a + "+" + b if a < b else b + "+" + a


func reaction_for(a: String, b: String) -> Dictionary:
	return _reaction_by_pair.get(_pair_key(a, b), {})


## Reactions a squad with these classes can trigger.
func reactions_for(classes: Array) -> Array:
	var out := []
	for r in reactions["reactions"]:
		if classes.has(r["pair"][0]) and classes.has(r["pair"][1]):
			out.append(r)
	return out


func mutator(id: String) -> Dictionary:
	for m in mutators["mutators"]:
		if m["id"] == id:
			return m
	for m in pressures():
		if m["id"] == id:
			return m
	return {}


## Conditions a player can add to a defense for more XP and salvage (mutators.json "pressures").
func pressures() -> Array:
	return mutators.get("pressures", [])


func pressure_bonus(ids: Array) -> float:
	var total := 0.0
	for id in ids:
		total += float(mutator(String(id)).get("bonus", 0.0))
	return total


## Pressures open once the squad has won a defense, so a new game's first launch stays simple.
func pressures_open() -> bool:
	return not (save.get("cleared", {}) as Dictionary).is_empty()


## The most pressures a stage has been won under.
func pressure_best(stage_id: String) -> int:
	return int((save.get("pressure", {}) as Dictionary).get(stage_id, 0))


## The conditions for one run of a stage, decided by the run's seed (and the wave set's ring).
func roll_mutators(stage: Dictionary, seed_value: int, tier: int = -1) -> Array:
	var r := RandomNumberGenerator.new()
	r.seed = seed_value * 31 + hash(String(stage["id"]))
	var range_n: Array = mutators["per_ring"].get(str(stage_ring(stage, tier)), [0, 1])
	var n := r.randi_range(int(range_n[0]), int(range_n[1]))
	var pool: Array = (mutators["mutators"] as Array).duplicate()
	var out := []
	for i in n:
		if pool.is_empty():
			break
		var idx := r.randi() % pool.size()
		out.append(String(pool[idx]["id"]))
		pool.remove_at(idx)
	return out


func cores() -> int:
	return (save.get("cores", {}) as Dictionary).size()


func has_core(type_id: String) -> bool:
	return (save.get("cores", {}) as Dictionary).has(type_id)


## The answering light stays in the first Warden's region, even as the campaign moves on.
func ridge_region() -> String:
	return String(save.get("ridge_region", ""))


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


## Level-1 stat text with icon tokens for a creature, e.g. "{dmg}26  {rate}0.6/s  {range}70".
func creature_summary(cd: Dictionary) -> String:
	var st: Dictionary = cd["stats"]
	var atk: Dictionary = cd["attack"]
	var parts := []
	if String(atk["delivery"]) == "beam":
		var top := float(atk["ramp_max"])
		parts.append("{dmg}%d/s%s" % [int(st["damage"]), (" to x%s" % str(snappedf(top, 0.1)).trim_suffix(".0")) if top > 1.0 else ""])
	else:
		var n := int(atk["targets"])
		parts.append("{dmg}%d%s" % [int(st["damage"]), (" x%d" % n) if n > 1 else ""])
		parts.append("{rate}%.1f/s" % float(st["rate"]))
	parts.append("{range}%d" % int(st["range"]))
	return "  ".join(parts)


## How a creature attacks, in a few words: delivery, then effects and passives ("bolt, splash, burst on kill").
func creature_traits(cd: Dictionary) -> String:
	var out := [String(cd["attack"]["delivery"])]
	for e in cd["attack"]["effects"]:
		var n := String(e["type"]).replace("_", " ")
		if not out.has(n):
			out.append(n)
	for p in cd.get("passives", []):
		out.append(String(p["type"]))
	return ", ".join(out)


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
	if typeof(data) != TYPE_DICTIONARY:
		push_warning("Save file unreadable; starting fresh.")
		return
	save = data
	_normalize()
	if int(save.get("version", 1)) < SAVE_VERSION:
		_migrate()


## JSON stores every number as a float; put the ints back.
func _normalize() -> void:
	for key in ["version", "next_id", "total_stages", "run_counter", "cells", "scavenges", "dry_runs"]:
		save[key] = int(save.get(key, 0))
	if not save.has("sighting_rest"):
		# In older saves, bringing a creature home was the only way to reset dry_runs.
		save["sighting_rest"] = save.scavenges > 0 and save.dry_runs == 0
	for m in save.get("machines", []):
		for key in ["id", "level", "kills", "stages_cleared", "mvps", "deployments"]:
			m[key] = int(m.get(key, 0))
		if int(save.get("version", 1)) >= 2 and not models.has(String(m.get("model", ""))) and default_model(String(m["type"])) != "":
			m["model"] = default_model(String(m["type"]))
		if models.has(String(m.get("model", ""))):
			m["element"] = element_symbol(String(m["model"]))
		m["xp"] = float(m.get("xp", 0.0))
		m["damage"] = float(m.get("damage", 0.0))
		# Banked XP past this level's need (e.g. after an XP curve change) becomes levels.
		add_xp(m, 0.0)
	var bench := []
	for id in save.get("bench", []):
		bench.append(int(id))
	save["bench"] = bench
	var pts: Dictionary = save.get("points", {})
	for t in type_order:
		pts[t] = int(pts.get(t, 0))
	save["points"] = pts
	if not save.has("cleared"):
		save["cleared"] = {}
	if not save.has("cores"):
		save["cores"] = {}
	if not save.has("mastery"):
		save["mastery"] = {}
	if not save.has("log"):
		save["log"] = []
	if not save.has("route"):
		save["route"] = _legacy_route()
	if ridge_region() == "" and cores() > 0:
		var ordered: Array = save["route"].duplicate()
		for r in regions:
			if not ordered.has(r["id"]):
				ordered.append(r["id"])
		for rid in ordered:
			if has_core(String(region(rid).get("type", ""))):
				save["ridge_region"] = rid
				break
	if ridge_region() == "" and not save["route"].is_empty():
		save["ridge_region"] = save["route"][0]
	if not save.has("field_story_version"):
		var done := {}
		for rid: String in save["route"]:
			# Preserve access already earned under the previous route rules.
			if save["cleared"].has(rid + "2b") or (rid == ridge_region() and save.get("survivor_home", false)):
				done[rid + "2"] = true
			if save["cleared"].has(rid + "3b") and (rid != save["route"].back() or save["cleared"].has("beacon")):
				done[rid + "3b"] = true
		save["field_missions"] = done
		save["field_story_version"] = 1
	# An edited or cut-off save can carry the version without the record that banking a chapter writes to.
	if not (save.get("field_missions") is Dictionary):
		save["field_missions"] = {}
	if not save.has("met"):
		save["met"] = {}
	# Stages cost reactor cells now; saves from before that get the same stake a new game starts with.
	if not save.has("cell_grant") and save.has("machines"):
		save["cells"] = int(save["cells"]) + int(scavenge["stage_cost"]["start_cells"])
		save["cell_grant"] = true
	# Best reactor health left after each won stage, in percent; the leaderboard score rewards it.
	var best: Dictionary = save.get("best", {})
	for id in best:
		best[id] = int(best[id])
	save["best"] = best
	# Removed creature files must not leave an unusable reveal blocking the map.
	save["finds"] = (save.get("finds", []) as Array).filter(func(f): return models.has(String(f.get("model", ""))))
	for find in save["finds"]:
		save["met"][String(find["model"])] = true
	for m in save.get("machines", []):
		var mid := String(m.get("model", ""))
		if models.has(mid):
			save["met"][mid] = true


## Saves from before the one-region-at-a-time campaign: finished regions first, then the region with
## the most progress becomes the one in progress. Other started regions wait until it's done.
func _legacy_route() -> Array:
	var route := []
	var best := ""
	for r in regions:
		var rid := String(r["id"])
		if save["cleared"].has(rid + "3b"):
			route.append(rid)
		elif region_cleared(rid) > (region_cleared(best) if best != "" else 0):
			best = rid
	if best != "":
		route.append(best)
	return route


## v1 -> v2: creature ids and salvage. v2 -> v3: guaranteed discoveries replace exploration rolls.
func _migrate() -> void:
	if persist and FileAccess.file_exists(save_path):
		DirAccess.copy_absolute(ProjectSettings.globalize_path(save_path), ProjectSettings.globalize_path("user://save.v%d.bak.json" % int(save.get("version", 1))))
	if int(save.get("version", 1)) < 2:
		for m in save.get("machines", []):
			var mid := String(m.get("model", m.get("element", "")))
			if not models.has(mid) or models[mid]["class"] != m["type"]:
				mid = default_model(String(m["type"]))
			m["model"] = mid
			m["element"] = element_symbol(mid)
	for m in save.get("machines", []):
		save["met"][String(m["model"])] = true
	# Honor an exploration find already waiting for a decision, then catch up past stage rewards.
	var old_find: Dictionary = save.get("found", {})
	if models.has(String(old_find.get("model", ""))):
		save["finds"].append(old_find)
		save["met"][String(old_find["model"])] = true
	for r in regions:
		var chain := region_stages(String(r["id"]))
		chain.sort_custom(func(a, b): return _stage_order(a) < _stage_order(b))
		for st in chain:
			if save["cleared"].has(st["id"]):
				_queue_stage_find(st)
	save.erase("explore")
	save.erase("found")
	save.erase("stages_since_drop")
	save["version"] = SAVE_VERSION
	add_log("Field note: clearing stages brings new companions to camp. Each region has a companion after its final Behemoth. Past victories count too.")
	save_game()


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
	if typeof(data) != TYPE_DICTIONARY or (data.get("machines", []) as Array).is_empty():
		return false
	save = data
	_normalize()
	if int(save.get("version", 1)) < SAVE_VERSION:
		_migrate()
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
	return "%d stages cleared, %d creatures" % [(data.get("cleared", {}) as Dictionary).size(), (data.get("machines", []) as Array).size()]


## Random companions for a new game, by machines.json "random_starters": `count` creatures of the
## configured pool and rarities, each of a different class if `distinct_classes`, with at most `max_support`
## support (aura) creatures and at most `max_late_bloomers` of the `late_bloomers` (creatures that
## can't carry an early stage). Without rules, the fixed "starters" list.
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
		var support := 0
		var late := 0
		var bloomers: Array = starter_rules.get("late_bloomers", [])
		for id in pool:
			var cd: Dictionary = models[id]
			var is_support := (cd["passives"] as Array).any(func(p): return String(p.get("type", "")) == "aura")
			var is_late := bloomers.has(String(id))
			if bool(starter_rules.get("distinct_classes", true)) and classes.has(cd["class"]):
				continue
			if is_support and support >= int(starter_rules.get("max_support", 1)):
				continue
			if is_late and late >= int(starter_rules.get("max_late_bloomers", 99)):
				continue
			if count > 1 and picks.size() == count - 1 and reactions_for(classes + [cd["class"]]).is_empty():
				continue
			picks.append(String(id))
			classes.append(cd["class"])
			support += 1 if is_support else 0
			late += 1 if is_late else 0
			if picks.size() == count:
				return picks
	return starters.duplicate()


## `picks`: the starting creatures (from roll_starters); empty uses the fixed "starters" list.
func new_game(starter_names: Array, picks: Array = []) -> void:
	var trio: Array = picks if not picks.is_empty() else starters
	var pts := {}
	for t in type_order:
		pts[t] = 0
	save = {
		"version": SAVE_VERSION,
		"next_id": 1,
		"machines": [],
		"bench": [],
		"cleared": {},
		"field_missions": {},
		"field_story_version": 1,
		"total_stages": 0,
		"run_counter": 0,
		"points": pts,
		"cores": {},
		"mastery": {},
		"route": [],
		"met": {},
		"best": {},
		"finds": [],
		"log": [],
		"cells": int(scavenge["stage_cost"]["start_cells"]),
		"cell_grant": true,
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
		"kills": 0,
		"damage": 0.0,
		"stages_cleared": 0,
		"mvps": 0,
		"deployments": 0,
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


## How many creatures a squad brings into a stage (economy.json "bench_size").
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


# --- Salvage ----------------------------------------------------------------

## Salvage of one element. Banked from cleared waves; it pays for replays of cleared stages.
func points(type_id: String) -> int:
	return int((save.get("points", {}) as Dictionary).get(type_id, 0))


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


var _defense_sound := -1


## Sound in defenses. A device preference like the look speed.
func defense_sound() -> bool:
	if _defense_sound < 0:
		_defense_sound = 1
		var cf := ConfigFile.new()
		if persist and cf.load(PREFS_PATH) == OK:
			_defense_sound = 1 if bool(cf.get_value("defense", "sound", true)) else 0
	return _defense_sound == 1


func set_defense_sound(on: bool) -> void:
	_defense_sound = 1 if on else 0
	if persist:
		var cf := ConfigFile.new()
		cf.load(PREFS_PATH)
		cf.set_value("defense", "sound", on)
		cf.save(PREFS_PATH)


## Reactor cells banked from scavenge runs.
func cells() -> int:
	return int(save.get("cells", 0))


## The region a scavenge run explores: the one in progress, else the suggested direction.
func scavenge_region() -> String:
	var cur := current_region()
	if cur != "":
		return cur
	var st := recommended_stage()
	return String(st.get("region", "")) if String(st.get("region", "")) != "" else String(regions[0]["id"])


## Reactor cells it takes to launch a stage (data/scavenge.json "stage_cost"): more for outer rings,
## core stages and the finale, rounded to fives.
func stage_cost(stage: Dictionary) -> int:
	var c: Dictionary = scavenge["stage_cost"]
	if stage.get("finale", false):
		return int(c["finale"])
	var rings: Array = c["ring"]
	var cost := float(rings[clampi(stage_ring(stage) - 1, 0, rings.size() - 1)])
	if stage.get("boss_stage", false):
		cost *= float(c["boss_mult"])
	return roundi(cost / 5.0) * 5


## Salvage a replay of a cleared stage takes instead of cells (scavenge.json "stage_cost.salvage"): the
## region's own element, or for the finale that much of every element.
func salvage_cost(stage: Dictionary) -> int:
	var c: Dictionary = scavenge["stage_cost"]
	var s: Dictionary = c.get("salvage", {})
	if s.is_empty():
		return 0
	if stage.get("finale", false):
		return int(s["finale_each"])
	var rings: Array = s["ring"]
	var cost := float(rings[clampi(stage_ring(stage) - 1, 0, rings.size() - 1)])
	if stage.get("boss_stage", false):
		cost *= float(c["boss_mult"])
	return roundi(cost / 5.0) * 5


func _salvage_types(stage: Dictionary) -> Array:
	return [stage_type(stage)] if stage_type(stage) != "" else type_order


## What launching a stage takes right now: {"kind": "cells" or "salvage", "amount", "type"}. A stage
## the squad has already cleared runs on salvage when there is enough of it, so replaying one doesn't
## need a scavenge run first.
func stage_price(stage: Dictionary) -> Dictionary:
	var amount := salvage_cost(stage)
	if amount > 0 and (save.get("cleared", {}) as Dictionary).has(stage["id"]) \
			and _salvage_types(stage).all(func(t): return points(String(t)) >= amount):
		return {"kind": "salvage", "amount": amount, "type": stage_type(stage)}
	return {"kind": "cells", "amount": stage_cost(stage), "type": ""}


func price_text(price: Dictionary) -> String:
	if price["kind"] == "cells":
		return "%d cells" % int(price["amount"])
	if String(price["type"]) == "":
		return "%d of each salvage" % int(price["amount"])
	return "%d %s salvage" % [int(price["amount"]), type_name(String(price["type"]))]


func can_afford(stage: Dictionary) -> bool:
	return stage_price(stage)["kind"] == "salvage" or cells() >= stage_cost(stage)


## Spends a stage's price as it launches. A lost stage hands part of it back (apply_results).
func pay_stage(stage: Dictionary) -> bool:
	if not stage_unlocked(stage) or not can_afford(stage):
		return false
	var price := stage_price(stage)
	var amount := int(price["amount"])
	if price["kind"] == "salvage":
		for t in _salvage_types(stage):
			save["points"][t] = points(String(t)) - amount
	else:
		save["cells"] = cells() - amount
	save["paid"] = {"stage": String(stage["id"]), "cells": amount, "kind": String(price["kind"])}
	save_game()
	return true


## Cells handed back for a lost stage: refund_min of the cost, rising to refund_max with the share of
## waves held. Nothing comes back for a stage that wasn't paid for (dev launches, tests).
func stage_refund(stage: Dictionary, waves_cleared: int, waves_total: int) -> int:
	var paid: Dictionary = save.get("paid", {})
	if String(paid.get("stage", "")) != String(stage["id"]):
		return 0
	var c: Dictionary = scavenge["stage_cost"]
	if waves_total > 1 and waves_cleared >= waves_total - 1:
		return int(paid["cells"])
	var held := clampf(float(waves_cleared) / maxf(1.0, float(waves_total)), 0.0, 1.0)
	return roundi(float(paid["cells"]) * lerpf(float(c["refund_min"]), float(c["refund_max"]), held))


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
	var reserve := 0
	var found := String(result.get("creature", ""))
	if result.get("state") == "extracted":
		if result.get("survivor", false) and ridge_waiting(rid):
			save["survivor_home"] = true
			if not partner.is_empty():
				partner["field_friend"] = "Mara"
		elif models.has(found) and not partner.is_empty() and not partner.has("field_friend"):
			partner["field_friend"] = found
		var stage := stage_by_id(id)
		if stage.get("region") == rid and field_mission_available(stage):
			var chapter := field_mission(id)
			if chapter["goal"] != "surveyor" or result.get("survivor", false):
				save["field_missions"][id] = true
				# Restoring the signal powers the next two regular defenses, or the final launch.
				reserve = stage_cost(stage_by_id("beacon")) if region_complete(rid) and regions_completed() == regions.size() else 2 * stage_cost(stage_by_id(rid + "1"))
				add_log("Chapter %d · %s. %s" % [chapter["chapter"], chapter["name"], field_message(chapter["report"])])
				if region_complete(rid):
					add_log("%s secured (%d/8)." % [region(rid)["name"], regions_completed()])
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
	var kept := int(result.get("kept", 0)) + reserve
	save["cells"] = cells() + kept
	save["scavenges"] = int(save.get("scavenges", 0)) + 1
	save_game()
	return kept


# --- Discoveries: wild creatures met while scavenging ---------------------------
# Each region is home to every species of its class (habitat). A scavenge run may hold one of them
# (roll_sighting); calming it and extracting queues its reveal at camp. Rare and Legendary
# creatures roam across all regions. Old saves keep the stage rewards they already earned.

## Regions open for scavenging: any with a cleared stage, plus the suggested one.
func scavenge_regions() -> Array:
	var out := []
	for r in regions:
		var rid := String(r["id"])
		if region_cleared(rid) > 0 or rid == scavenge_region():
			out.append(rid)
	return out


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
	var camp_rescue := bool(params.get("ridge_mission", false)) and ridge_waiting(rid)
	var order_id := rid + "2" if camp_rescue else String(params.get("field_mission", ""))
	var order := field_mission(order_id)
	if not order.is_empty():
		var available: bool = camp_rescue or save.get("field_missions", {}).has(order_id) or field_mission_available(stage_by_id(order_id))
		if order["region"] != rid or not available:
			order = {}
	var place_pod: bool = (ridge_waiting(rid) and order.is_empty()) or order.get("goal") == "surveyor"
	var discover_rescue: bool = place_pod and order.is_empty() and field_mission_available(stage_by_id(rid + "2"))
	if discover_rescue:
		order_id = rid + "2"
		order = field_mission(order_id)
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
		"place_pod": place_pod, "discover_rescue": discover_rescue, "wild": wild, "partner": partner, "support": support}, true)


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


func _stage_order(stage: Dictionary) -> int:
	return int(stage.get("ring", 0)) * 2 + (1 if String(stage["id"]).ends_with("b") else 0)


func stage_creature(stage: Dictionary) -> String:
	var id := String(stage.get("creature", ""))
	return id if models.has(id) else ""


func discovery_stages(model_id: String) -> Array:
	return stages.filter(func(st): return stage_creature(st) == model_id)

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


func _queue_stage_find(stage: Dictionary) -> Dictionary:
	var pick := stage_creature(stage)
	var finds: Array = save["finds"]
	if pick == "" or owned_count(pick) > 0 or finds.any(func(f): return String(f["model"]) == pick):
		return {}
	var find := {"model": pick, "region": String(stage.get("region", "")), "stage": String(stage["id"]), "new": not has_met(pick)}
	save["met"][pick] = true
	finds.append(find)
	return find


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


# --- Runs and logs ----------------------------------------------------------

func runs_dir() -> String:
	return "user://runs" if persist else "user://runs_dev"


func next_run_id() -> String:
	if not persist:
		# Unique across dev processes so logs from different test runs never share an id.
		_dev_run_counter += 1
		return "D-%s%02d" % [Time.get_time_string_from_system().replace(":", ""), _dev_run_counter]
	save["run_counter"] = int(save.get("run_counter", 0)) + 1
	save_game()
	return "R-%04d" % int(save["run_counter"])


# --- Stage results ----------------------------------------------------------

## Applies a finished battle's summary to the save and returns what the results screen shows.
func apply_results(sum: Dictionary) -> Dictionary:
	var stage: Dictionary = sum["stage"]
	var victory: bool = sum["victory"]
	var rows: Array = sum["rows"]
	var leftover := int(sum["leftover"])
	var share := float(leftover) * float(econ["leftover_xp_per_charge"]) / maxf(1.0, rows.size())

	var mvp_idx := -1
	var best := 0.0
	for i in rows.size():
		if rows[i]["deployed"] and float(rows[i]["damage"]) > best:
			best = float(rows[i]["damage"])
			mvp_idx = i

	# A shorter patrol still needs to prepare the squad for the full Warden fight.
	var training := 1.0
	if victory and stage.get("boss") == "titan":
		training = float(waves[wave_key(stage)]["count"]) / float(wave_config(stage)["count"])
	var out_rows := []
	for i in rows.size():
		var r: Dictionary = rows[i]
		var m: Dictionary = r["m"]
		var before := int(m["level"])
		var xp := (float(r["xp"]) + share) * training
		var gained := add_xp(m, xp)
		m["kills"] = int(m["kills"]) + int(r["kills"])
		m["damage"] = float(m["damage"]) + float(r["damage"])
		if r["deployed"]:
			m["deployments"] = int(m["deployments"]) + 1
			if victory:
				m["stages_cleared"] = int(m["stages_cleared"]) + 1
		if i == mvp_idx:
			m["mvps"] = int(m["mvps"]) + 1
		out_rows.append({
			"m": m,
			"level_before": before,
			"levels_gained": gained,
			"xp": xp,
			"damage": float(r["damage"]),
			"kills": int(r["kills"]),
			"deployed": r["deployed"],
			"mvp": i == mvp_idx,
		})

	var earned: Dictionary = sum["points"]
	var pts: Dictionary = save["points"]
	for t in earned:
		pts[t] = int(pts.get(t, 0)) + int(earned[t])

	save["total_stages"] = int(save["total_stages"]) + 1
	var first_clear := false
	if victory and not save["cleared"].has(stage["id"]):
		first_clear = true
		save["cleared"][stage["id"]] = true
		add_log(String(stage.get("log", "")))
		var rid := String(stage.get("region", ""))
		if rid != "" and not (save.get("route", []) as Array).has(rid):
			save["route"] = save.get("route", []) + [rid]
			if ridge_region() == "":
				save["ridge_region"] = rid
		if rid != "" and region_complete(rid):
			add_log("%s is secured (%d/8). Choose the next direction." % [region(rid)["name"], regions_completed()])
	if victory:
		var health := clampi(roundi(100.0 * float(sum["core_hp"]) / maxf(1.0, float(sum["core_max"]))), 0, 100)
		save["best"][stage["id"]] = maxi(int(save["best"].get(stage["id"], 0)), health)
	var core := ""
	if victory and stage.get("boss_stage", false) and not has_core(stage_type(stage)):
		core = stage_type(stage)
		save["cores"][core] = true
	var ending: bool = victory and stage.get("finale", false) and first_clear
	var mastery := ""
	if victory and stage.get("mastery", false) and not has_mastery(stage_type(stage)):
		mastery = stage_type(stage)
		save["mastery"][mastery] = true
	# Creatures come from scavenging now; a stage clear opens rarer finds in its region instead.
	var discovery := {}
	var refund := 0 if victory else stage_refund(stage, int(sum["waves_cleared"]), int(sum["waves_total"]))
	var refund_kind := String((save.get("paid", {}) as Dictionary).get("kind", "cells"))
	if refund_kind == "salvage":
		for t in _salvage_types(stage):
			save["points"][t] = points(String(t)) + refund
	else:
		save["cells"] = cells() + refund
	save.erase("paid")
	var used: Array = sum.get("pressures", [])
	if victory and not used.is_empty():
		if not save.has("pressure"):
			save["pressure"] = {}
		save["pressure"][stage["id"]] = maxi(pressure_best(String(stage["id"])), used.size())

	save_game()
	return {
		"run_id": sum.get("run_id", ""),
		"stage": stage,
		"victory": victory,
		"rows": out_rows,
		"leftover": leftover,
		"leftover_share": share,
		"points": earned,
		"cards": sum.get("cards", []),
		"first_clear": first_clear,
		"core": core,
		"mastery": mastery,
		"ending": ending,
		"discovery": discovery,
		"reactions": sum.get("reactions", {}),
		"mutators": sum.get("mutators", []),
		"pressures": used,
		"core_hp": sum["core_hp"],
		"core_max": sum["core_max"],
		"waves_cleared": sum["waves_cleared"],
		"waves_total": sum["waves_total"],
		"refund": refund,
		"refund_kind": refund_kind,
	}


# --- Daily defense ----------------------------------------------------------
# One stage a day with the same seed, squad and conditions for everyone (economy.json "daily"). It
# costs nothing and changes nothing in the campaign: only the day's best score is kept.

func daily_key(unix: int = -1) -> String:
	var d := Time.get_date_dict_from_unix_time(unix if unix >= 0 else int(Time.get_unix_time_from_system()))
	return "%04d-%02d-%02d" % [int(d["year"]), int(d["month"]), int(d["day"])]


func daily_spec(key: String) -> Dictionary:
	var cfg: Dictionary = econ["daily"]
	var r := RandomNumberGenerator.new()
	r.seed = hash("daily:" + key)
	var pool := stages.filter(func(s): return String(s.get("region", "")) != "" and not s.get("boss_stage", false))
	var stage: Dictionary = pool[r.randi() % pool.size()]
	var tiers: Array = cfg["tiers"]
	var tier := r.randi_range(int(tiers[0]), int(tiers[1]))
	var level := int(cfg["level_base"]) + int(cfg["level_per_tier"]) * tier
	var ids := models.keys()
	ids.sort()
	var counters := counters_of(stage_type(stage))
	var per_class := {}
	var bench := []
	while bench.size() < int(cfg["squad"]) and not ids.is_empty():
		# Each native type has two counters. Issue one of each before filling the other slots.
		var eligible := ids
		if bench.size() < counters.size():
			var counter: String = counters[bench.size()]
			eligible = ids.filter(func(id): return models[id]["class"] == counter)
		var id := String(eligible[r.randi() % eligible.size()])
		ids.erase(id)
		var cls := String(models[id]["class"])
		if int(per_class.get(cls, 0)) >= int(cfg["per_class"]):
			continue
		per_class[cls] = int(per_class.get(cls, 0)) + 1
		bench.append({"id": -1 - bench.size(), "name": model_name(id), "type": cls, "model": id, "element": element_symbol(id),
			"level": level, "xp": 0.0, "kills": 0, "damage": 0.0, "stages_cleared": 0, "mvps": 0, "deployments": 0})
	var choices: Array = pressures().map(func(p): return String(p["id"]))
	var picked := []
	var count: Array = cfg["pressures"]
	for i in r.randi_range(int(count[0]), int(count[1])):
		if not choices.is_empty():
			picked.append(choices.pop_at(r.randi() % choices.size()))
	return {"key": key, "stage": String(stage["id"]), "tier": tier, "seed": (r.randi() % 2000000000) + 1, "level": level,
		"bench": bench, "pressures": picked}


## Skill only: waves held, reactor health, Charge left unspent and pace. Nothing carries in from the save.
func daily_score(sum: Dictionary) -> int:
	var s: Dictionary = econ["daily"]["score"]
	var score := int(sum["waves_cleared"]) * int(s["wave"])
	if sum["victory"]:
		score += int(s["win"])
		score += roundi(float(s["core"]) * float(sum["core_hp"]) / maxf(1.0, float(sum["core_max"])))
		score += mini(int(sum["leftover"]), int(s["charge_cap"]))
		var par := float(s["par_per_wave"]) * float(sum["waves_total"])
		score += roundi(float(s["pace"]) * clampf(1.0 - float(sum.get("seconds", par)) / par, 0.0, 1.0))
	return score


func daily_best(key: String) -> int:
	var d: Dictionary = save.get("daily", {})
	return int(d.get("best", 0)) if String(d.get("key", "")) == key else 0


## Records a finished daily run and returns what the results screen shows. Creatures gain nothing.
func apply_daily(sum: Dictionary, key: String) -> Dictionary:
	var score := daily_score(sum)
	var before := daily_best(key)
	var d: Dictionary = save.get("daily", {})
	var tries := int(d.get("tries", 0)) + 1 if String(d.get("key", "")) == key else 1
	var days := int(d.get("days", 0)) + (0 if String(d.get("key", "")) == key else 1)
	save["daily"] = {"key": key, "best": maxi(before, score), "tries": tries, "days": days}
	save_game()
	var mvp_idx := -1
	var top := 0.0
	var rows: Array = sum["rows"]
	for i in rows.size():
		if rows[i]["deployed"] and float(rows[i]["damage"]) > top:
			top = float(rows[i]["damage"])
			mvp_idx = i
	var out_rows := []
	for i in rows.size():
		var r: Dictionary = rows[i]
		out_rows.append({"m": r["m"], "level_before": int(r["m"]["level"]), "levels_gained": 0, "xp": 0.0, "damage": float(r["damage"]),
			"kills": int(r["kills"]), "deployed": r["deployed"], "mvp": i == mvp_idx})
	return {
		"run_id": sum.get("run_id", ""), "stage": sum["stage"], "victory": sum["victory"], "rows": out_rows,
		"leftover": int(sum["leftover"]), "leftover_share": 0.0, "points": {}, "cards": sum.get("cards", []),
		"first_clear": false, "core": "", "mastery": "", "ending": false, "discovery": {},
		"reactions": sum.get("reactions", {}), "mutators": sum.get("mutators", []), "pressures": sum.get("pressures", []),
		"core_hp": sum["core_hp"], "core_max": sum["core_max"], "waves_cleared": sum["waves_cleared"],
		"waves_total": sum["waves_total"], "refund": 0, "refund_kind": "cells",
		"daily": {"key": key, "score": score, "best": maxi(before, score), "improved": score > before, "tries": tries},
	}
