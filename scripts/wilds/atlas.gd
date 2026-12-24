extends RefCounted
## Locations are in metres. The same passes drive the terrain, map, arrivals and transitions.
const VALE = 0
const FEN = 1
const BASIN = 2
const SHELF = 3
const HOME = Vector2(61, 105)
const NEST = Vector2(99, 43)
const NAMES = ["Lantern Vale", "Tideglass Fen", "Ember Basin", "Skybreak Shelf"]
const IDS = ["w", "s", "se", "ne"]
const COLORS = [Color("#cbabff"), Color("#7ef5bf"), Color("#ff9563"), Color("#85e1ff")]
const LEADS = ["Li", "Ca", "Ne", "Cu", "Cl", "Nt", "Ge", "Pu"]
const STAPLES = ["Moon pearl", "Tide seed", "Ember heart", "Sky lens"]
const TROPHIES = ["Titan horn", "Bog amber", "Cinder crown", "Storm glass"]
const GROWTH = ["Moth garden", "Spring house", "Firebreak", "Observatory"]
const EFFECT = [
	"A colony lights the western trail.",
	"Healing springs rise around the fen.",
	"A cool trench cuts across the lava field.",
	"Updrafts return and the sky bridge opens."
]
const CUES = [
	"Follow a Glimmermoth. Or steal the Titan’s sunstone.",
	"Watch the water. Seed pods open at low tide.",
	"Bait the bull into the glowing basalt. Dash aside.",
	"Shoot the drifting prisms above the high trail."
]
const RESTORED = [
	"Young moths have settled along the new garden path.",
	"The springs are safe. Stand in the mint pools to heal.",
	"Cross the cooled trench to reach the crown from behind.",
	"Ride the updraft on the new sky bridge."
]
const RESIDENTS = [["Mg", "Nb"], ["I", "Ba"], ["Th", "K"], ["Gd", "Pr"]]
const HERD = ["Nb", "Sr", "Dy"]
const VISITORS = [["Kr", "Au", "Rb", "Ti"], ["Br", "F", "Na", "Tl"], ["O", "S", "Ga", "Sm"], ["Ag", "Yb", "Re", "Po"]]
const MIGRANTS = ["Xe", "Ir", "Og", "No"]
const GIFTS = ["Star opal", "Lynx amber", "Night bell", "Pulsar shard"]
# A calf waits one pass ahead of the moving adults. Its refuge is off the direct route home.
const REFUGES = [Vector2(103, 30), Vector2(88, 56), Vector2(29, 36), Vector2(84, 32)]
const REFUGE_NAMES = ["East hollow", "Reed bed", "West rim", "Ice caves"]
const WEATHER = [
	["Still night", "Long twilight"], ["Slow tide", "Surge tide"], ["Smouldering", "Fire rain"], ["Tailwind", "Headwind"]
]
const PORTS = [
	[Vector2(109, 69), Vector2(61, 11)],
	[Vector2(21, 99), Vector2(99, 17)],
	[Vector2(21, 99), Vector2(99, 17)],
	[Vector2(21, 99), Vector2(99, 17)]
]
const INLETS = [
	[Vector2(103, 67), Vector2(61, 17)],
	[Vector2(27, 95), Vector2(93, 21)],
	[Vector2(27, 95), Vector2(93, 21)],
	[Vector2(27, 95), Vector2(93, 21)]
]
const NURSERIES = [Vector2(36, 71), Vector2(32, 48), Vector2(93, 78), Vector2(51, 34)]
const ROAM = [
	[Vector2(21, 55), Vector2(24, 41), Vector2(33, 32), Vector2(43, 27), Vector2(54, 26), Vector2(61, 18)],
	[Vector2(31, 91), Vector2(27, 78), Vector2(25, 63), Vector2(32, 48), Vector2(43, 32), Vector2(54, 23)],
	[Vector2(28, 97), Vector2(42, 91), Vector2(60, 83), Vector2(77, 79), Vector2(93, 78), Vector2(102, 63)],
	[Vector2(29, 88), Vector2(23, 70), Vector2(31, 49), Vector2(51, 34), Vector2(71, 27), Vector2(94, 21)]
]
# Two quiet routes share a starting clearing, then part at the saddle.
const TRAILS = [
	[
		Vector2(59, 88),
		Vector2(51, 81),
		Vector2(37, 77),
		Vector2(25, 68),
		Vector2(21, 55),
		Vector2(24, 41),
		Vector2(33, 32),
		Vector2(43, 27)
	],
	[Vector2(59, 88), Vector2(53, 79), Vector2(51, 66), Vector2(43, 59), Vector2(33, 56), Vector2(21, 55), Vector2(15, 48)]
]
const CROSSING = [Vector2(76, 71), Vector2(85, 70), Vector2(94, 71), Vector2(101, 67), Vector2(105, 59), Vector2(104, 53)]


static func neighbor(zone: int, gate: int) -> int:
	return posmod(zone + (1 if gate else -1), 4)


static func migrant(zone: int, day: int) -> String:
	# Two groups move clockwise each dawn. Every third dawn one rests.
	var j = posmod(zone - day, 4)
	if j == 0:
		return MIGRANTS[int(day / 4) % 2]
	if j == 2 and day % 3 != 2:
		return MIGRANTS[2 + int(day / 4) % 2]
	return ""


static func resident_ids(zone: int, day: int) -> Array:
	var a = RESIDENTS[zone].duplicate()
	if zone == VALE:
		a[1] = HERD[day % 3]
	a.append(VISITORS[zone][day % 4])
	return a


static func weather(zone: int, day: int) -> bool:
	return posmod(day + zone, 2) == 1


static func origin(item: String) -> int:
	if item in GIFTS:
		return GIFTS.find(item)
	if item == "Sunstone":
		return VALE
	if item in TROPHIES:
		return TROPHIES.find(item)
	return STAPLES.find(item)
