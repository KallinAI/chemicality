extends RefCounted
## The Wilds has its own journal. A trip changes it only on return, defeat or retreat.
const A = preload("res://scripts/wilds/atlas.gd")
const Park = preload("res://scripts/wilds/sanctuary.gd")
const WEAPONS = ["Arc Pistol", "Storm Coil", "Glass Rifle", "Ember Scattergun"]
const PATH = "user://wilds-v3.json"
const V2 = "user://wilds-v2.json"
const OLD = "user://lantern_vale_journal_v1.json"


static func blank() -> Dictionary:
	return {
		"version": 3,
		"weapons": [0],
		"weapon": 0,
		"plots": {},
		"circuits": {},
		"guides": 0,
		"won": false,
		"notes": {},
		"shelf": {},
		"visits": 0,
		"seen": [0],
		"bases": [0],
		"last": 0,
		"lead": 0,
		"history": [],
		"homes": {},
		"best": 0,
		"lanterns": 0,
		"returns": 0,
		"habitats": [0, 0, 0, 0]
	}


static func read(path: String = PATH, old: String = OLD) -> Dictionary:
	var data = blank()
	var take = path if FileAccess.file_exists(path) else old
	if path == PATH and take == OLD and FileAccess.file_exists(V2):
		take = V2
	if path == PATH and old == OLD and OS.get_name() == "macOS" and not FileAccess.file_exists(take):
		take = OS.get_user_data_dir().get_base_dir().path_join("Chemicality Expeditions Playtest/lantern_vale_journal_v1.json")
	if take == "" or not FileAccess.file_exists(take):
		return data
	var raw = JSON.parse_string(FileAccess.get_file_as_string(take))
	if not raw is Dictionary:
		return data
	for k in ["shelf", "notes", "homes"]:
		if raw.get(k) is Dictionary:
			for id in raw[k]:
				if typeof(raw[k][id]) in [TYPE_INT, TYPE_FLOAT]:
					data[k][id] = maxi(0, int(raw[k][id]))
	for k in ["visits", "lead", "last", "best", "returns", "lanterns"]:
		if typeof(raw.get(k)) in [TYPE_INT, TYPE_FLOAT]:
			data[k] = clampi(int(raw[k]), 0, 10000000)
	for k in ["seen", "bases"]:
		if raw.get(k) is Array:
			for n in raw[k]:
				if typeof(n) in [TYPE_INT, TYPE_FLOAT] and int(n) in range(4) and not int(n) in data[k]:
					data[k].append(int(n))
	if not data.last in data.bases:
		data.last = 0
	if raw.get("weapons") is Array:
		for n in raw.weapons:
			if typeof(n) in [TYPE_INT, TYPE_FLOAT] and int(n) in range(1, WEAPONS.size()) and not int(n) in data.weapons:
				data.weapons.append(int(n))
		data.weapons.sort()
	if typeof(raw.get("weapon")) in [TYPE_INT, TYPE_FLOAT] and int(raw.weapon) in data.weapons:
		data.weapon = int(raw.weapon)
	data.lead = clampi(data.lead, 0, 7)
	data.lanterns = clampi(data.lanterns, 0, 4)
	if raw.get("history") is Array:
		for run in raw.history.slice(-12):
			if not run is Dictionary or not run.get("places") is Array or run.places.is_empty():
				continue
			if typeof(run.places[0]) not in [TYPE_INT, TYPE_FLOAT] or not int(run.places[0]) in range(4):
				continue
			if typeof(run.get("seconds")) not in [TYPE_INT, TYPE_FLOAT] or not run.get("safe") is bool:
				continue
			if run.get("items") is Array and run.get("notes") is Array:
				data.history.append(run)
	for i in 4:
		data.habitats[i] = mini(2, int(data.shelf.get(A.STAPLES[i], 0)))
	for id in A.VISITORS[0]:
		if data.notes.has(id) and not data.homes.has(id):
			data.homes[id] = 0
	if raw.get("plots") is Dictionary:
		for id in Park.SPECIES:
			var value = raw.plots.get(id)
			if typeof(value) in [TYPE_INT, TYPE_FLOAT] and Park.unlocked(data, id):
				data.plots[id] = clampi(int(value), 0, 511)
				if Park.restored(data, id) > 0:
					data.homes[id] = Park.home(id)
				if raw.get("circuits") is Dictionary and raw.circuits.get(id) == true:
					data.circuits[id] = true
	if typeof(raw.get("guides")) in [TYPE_INT, TYPE_FLOAT]:
		data.guides = clampi(int(raw.guides), 0, 255)
	data.won = Park.score(data) == Park.TOTALS
	return data


static func write(data: Dictionary, path: String = PATH) -> bool:
	var tmp = path + ".pending"
	var f = FileAccess.open(tmp, FileAccess.WRITE)
	if not f:
		return false
	f.store_string(JSON.stringify(data))
	f.flush()
	var valid = f.get_error() == OK
	f.close()
	return valid and DirAccess.rename_absolute(ProjectSettings.globalize_path(tmp), ProjectSettings.globalize_path(path)) == OK


static func bank(data: Dictionary, trip: Dictionary, safe: bool, lead: int, duration: float) -> Array:
	var changed = []
	for zone in trip.places:
		if not zone in data.seen:
			data.seen.append(zone)
	for id in trip.notes:
		var where = trip.notes[id]
		data.notes[id] = int(data.notes.get(id, 0)) + 1
		if id in A.MIGRANTS or id in A.VISITORS[where]:
			data.homes[id] = where
	if safe:
		data.returns += 1
		for gun in trip.get("found", []):
			if gun not in data.weapons:
				data.weapons.append(gun)
				changed.append(WEAPONS[gun] + " unlocked")
		if trip.get("weapon") in data.weapons:
			data.weapon = trip.weapon
		for zone in trip.places:
			if trip.get("species", "") == "" and not zone in data.bases:
				data.bases.append(zone)
				changed.append(A.NAMES[zone] + " trailhead")
		for item in trip.bag:
			var region = A.origin(item)
			if region < 0:
				continue
			data.shelf[item] = int(data.shelf.get(item, 0)) + 1
			if item in A.GIFTS and data.shelf[item] == 1:
				changed.append(A.MIGRANTS[region] + " family")
			if item == A.STAPLES[region] and data.habitats[region] < 2:
				data.habitats[region] += 1
				changed.append(A.GROWTH[region] if data.habitats[region] == 1 else A.NAMES[region] + " nursery")
		data.best = maxi(int(data.best), trip.bag.size())
		# The lanterns reward taking samples home together. A trip can light all four at once.
		var samples = trip.bag.filter(func(item): return item in A.STAPLES).size()
		if samples >= 2 and samples > data.lanterns:
			data.lanterns = samples
			changed.append("%d camp lanterns" % samples)
	Park.bank(data, trip, safe, lead, changed)
	data.won = Park.score(data) == Park.TOTALS
	data.history.append(
		{
			"safe": safe,
			"species": trip.get("species", ""),
			"plots": trip.get("areas", []).size(),
			"places": trip.places.duplicate(),
			"items": trip.bag.duplicate() if safe else [],
			"seconds": roundi(duration),
			"notes": trip.notes.keys(),
			"kills": trip.kills
		}
	)
	if data.history.size() > 12:
		data.history.pop_front()
	data.visits = maxi(data.visits, trip.get("day", data.visits)) + 1
	data.lead = lead
	if trip.get("species", "") == "":
		data.last = trip.places[0] if trip.places[0] in data.bases else 0
	return changed
