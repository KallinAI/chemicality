extends RefCounted
## Crossing progress is a checkpoint between stages. An encounter is saved at
## first contact so a death never puts the same creature back on the road.
const SAVE = "user://chemicality-crossing-v1.json"
const STAGES = 16
const GROUND = ["Li", "Ca", "Ge", "Pu", "Rb", "F", "O", "Sr"]
const AIR = ["Mg", "Ne", "Ti", "Tc", "Re", "Tb", "Xe", "Es"]
const ARRIVALS = ["Li", "Mg", "Ca", "Ge", "Ne", "Ti", "Pu", "Tc", "Rb", "Re", "F", "Tb", "Xe", "O", "Sr", "Es"]
const ROLES = {
	"Li": "Bursts at close range",
	"Mg": "Interrupts spitters",
	"Ca": "Stuns nearby attackers",
	"Ge": "Chains to a second target",
	"Ne": "Hunts diving enemies",
	"Ti": "Breaks heavy armor",
	"Pu": "Blasts groups at close range",
	"Tc": "Picks off wounded enemies",
	"Rb": "Hits harder after a dash",
	"Re": "Snipes enemies beyond 10 m",
	"F": "Stops rushing brutes",
	"Tb": "Heals 2 HP every fifth shot",
	"Xe": "Pushes light enemies back",
	"O": "Gains power as your gun heats",
	"Sr": "Guards your back",
	"Es": "Double damage every third shot"
}
const PRICES = [0, 70, 95, 110]
const MODULES = [
	["Plating", "+25 maximum HP", 45, 4],
	["Barrel", "+18% gun damage", 50, 4],
	["Heat sink", "15% less heat per shot", 40, 3],
	["Squad", "+25% companion damage", 45, 4],
	["Reflexes", "10% faster companion attacks", 55, 3],
	["Thrusters", "12% faster dash recovery", 50, 3]
]
var clears := 0
var cells := 0
var gun := 0
var owned := [0]
var levels := [0, 0, 0, 0, 0, 0]
var found := []
var team := []
var last := {}
var saved := true
var path := SAVE


func stage() -> int:
	return clears % STAGES


func slots(flying: bool) -> int:
	return (int(clears >= 1) + int(clears >= 5)) if flying else (1 + int(clears >= 3))


func group(flying: bool) -> Array:
	return team.filter(func(id): return (id in AIR) == flying)


func add(id: String) -> bool:
	var flying = id in AIR
	if id not in found or id in team or group(flying).size() >= slots(flying):
		return false
	team.append(id)
	return true


func fill():
	for id in found:
		add(id)


func recruit(id: String) -> bool:
	if id not in ARRIVALS or id in found:
		return false
	found.append(id)
	add(id)
	write()
	return true


func swap(id: String, previous: String) -> bool:
	if id not in found or id in team or previous not in team or (id in AIR) != (previous in AIR):
		return false
	team[team.find(previous)] = id
	write()
	return true


func price(i: int) -> int:
	return MODULES[i][2] + levels[i] * 30


func train(i: int) -> bool:
	if i not in range(levels.size()) or levels[i] >= MODULES[i][3] or cells < price(i):
		return false
	if i in [3, 4] and found.is_empty():
		return false
	cells -= price(i)
	levels[i] += 1
	write()
	return true


func equip(i: int) -> bool:
	if i not in range(PRICES.size()):
		return false
	if i not in owned:
		if cells < PRICES[i]:
			return false
		owned.append(i)
		cells -= PRICES[i]
	gun = i
	write()
	return true


func finish(s):
	var payout = 55 + 5 * stage() + s.cells
	last = {"stage": stage(), "time": roundi(s.time), "bonus": s.cells, "earned": payout, "kills": s.kills}
	clears += 1
	cells += payout
	fill()
	write()


func write():
	if path.is_empty():
		return
	var file = FileAccess.open(path + ".pending", FileAccess.WRITE)
	saved = false
	if not file:
		return
	var data = {}
	for key in ["clears", "cells", "gun", "owned", "levels", "found", "team", "last"]:
		data[key] = get(key)
	file.store_string(JSON.stringify(data))
	file.flush()
	var ok = file.get_error() == OK
	file.close()
	saved = (
		ok
		and (
			DirAccess.rename_absolute(ProjectSettings.globalize_path(path + ".pending"), ProjectSettings.globalize_path(path))
			== OK
		)
	)


static func read(file_path := SAVE):
	var p = new()
	p.path = file_path
	if file_path.is_empty() or not FileAccess.file_exists(file_path):
		return p
	var raw = JSON.parse_string(FileAccess.get_file_as_string(file_path))
	if not raw is Dictionary:
		return p
	for key in ["clears", "cells"]:
		if typeof(raw.get(key)) in [TYPE_INT, TYPE_FLOAT]:
			p.set(key, clampi(int(raw[key]), 0, 10000000))
	if raw.get("owned") is Array:
		for n in raw.owned:
			if typeof(n) in [TYPE_INT, TYPE_FLOAT] and int(n) in range(1, 4) and int(n) not in p.owned:
				p.owned.append(int(n))
	if typeof(raw.get("gun")) in [TYPE_INT, TYPE_FLOAT] and int(raw.gun) in p.owned:
		p.gun = int(raw.gun)
	if raw.get("levels") is Array:
		for i in mini(raw.levels.size(), MODULES.size()):
			if typeof(raw.levels[i]) in [TYPE_INT, TYPE_FLOAT]:
				p.levels[i] = clampi(int(raw.levels[i]), 0, MODULES[i][3])
	if raw.get("found") is Array:
		for id in raw.found:
			if id in ARRIVALS and id not in p.found:
				p.found.append(id)
	if raw.get("team") is Array:
		for id in raw.team:
			if id in p.found:
				p.add(id)
	p.fill()
	if raw.get("last") is Dictionary and p.clears > 0:
		for k in ["time", "stage", "bonus", "earned", "kills"]:
			if typeof(raw.last.get(k)) in [TYPE_INT, TYPE_FLOAT]:
				p.last[k] = maxi(0, int(raw.last[k]))
		if p.last.size() != 5 or p.last.stage >= STAGES:
			p.last = {}
	return p
