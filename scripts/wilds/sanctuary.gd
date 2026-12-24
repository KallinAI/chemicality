extends RefCounted
## The goals, unlocks, field guide and settlement ledger all use the same catalog.
const A = preload("res://scripts/wilds/atlas.gd")
const RANGES = ["Saltwind Flats", "Glowfall Delta", "Rust Hollow", "Glasswood Heights"]
const REGIONS = ["n", "sw", "nw", "e"]
const SECTORS = ["Feeding grounds", "Nesting grounds", "Crossing"]
const SHORT = ["Feeding", "Nesting", "Crossing"]
const REWARDS = [
	"Healing flowers grow at the central fork.",
	"Young arrive. A nest shelters you from storms.",
	"A safe trail links both passes to camp."
]
const SERVICES = ["Trail scouts", "Medicinal reeds", "Heat sinks", "Wind tunnels"]
const PERKS = [
	"Rare finds appear on your map.",
	"Start reserve trips with 20 more HP.",
	"Your pistol cools faster in reserves.",
	"Dashes recharge faster in reserves."
]
const WEATHER = ["Salt squalls", "Flash floods", "Falling embers", "Crosswinds"]
const SPECIES = [
	"Mg",
	"Nb",
	"Sr",
	"Dy",
	"Kr",
	"Au",
	"Rb",
	"Ti",
	"I",
	"Ba",
	"Br",
	"F",
	"Na",
	"Tl",
	"Th",
	"K",
	"O",
	"S",
	"Ga",
	"Sm",
	"Gd",
	"Pr",
	"Ag",
	"Yb",
	"Re",
	"Po",
	"Xe",
	"Ir",
	"Og",
	"No"
]
# Each reserve has a named watershed and a native home. Migrants use the
# habitat in which their family settles, independent of their current route.
const RESERVES = [
	"Moonflower Vale",
	"Forked Ridge",
	"Rosewater",
	"Thunder Run",
	"Mirror Wells",
	"Gilded Mesa",
	"Burrow Bend",
	"Anvil Point",
	"Sporelight",
	"Bellwater",
	"Puffer Pools",
	"Snakewood",
	"Brackish Reach",
	"Veil Islands",
	"Coalflower",
	"Copper Kettle",
	"Smoke Basin",
	"Sulfur Springs",
	"Cinder Creek",
	"Hammer Pass",
	"Silver Spires",
	"Prism Vale",
	"Quicksilver",
	"Quill Lake",
	"Hollow Pine",
	"Frostwing",
	"Starfall Sound",
	"Lynx Cove",
	"Nightfall Caldera",
	"Pulsar Crags"
]
# Each column denotes a different physical interaction. No species repeats
# one of its nine encounters. Each site offers a quiet, skill and combat choice.
const ACTS = [
	"Lead a stray",
	"Pollinate flowers",
	"Study a herd",
	"Gather tide buds",
	"Track a wanderer",
	"Carry a spark",
	"Echo stones",
	"Break the orbs",
	"Match the lights",
	"Dash the gates",
	"Defend the nest",
	"Split the basalt",
	"Hunt the pack",
	"Clear the roost",
	"Stop the swarm"
]
const CLUES = [
	"Hold right-click on the stray. Walk it back to the little green arch. Wait if it falls behind.",
	"Walk through a gold flower, then brush a blue one. Repeat for each flower. Refill if the pollen fades.",
	"Hold right-click on each of three animals from 8–20 m away. Stand still and give them time to settle.",
	"Gather the three blue buds at low water. A red ring warns of a surge. Move out or dash through it.",
	"Follow the gold footprints. Find the wandering animal and keep it in focus for three seconds.",
	"Pick up the spark at the tall gold spire. Run through three hoops in order. Touch gold to restart.",
	"Copy the flashes by shooting the stones in order. A wrong shot replays the sequence.",
	"Shoot the four orbiting amber cores. Aim above the ridge and lead your shots as they move.",
	"Make all four mirrors gold. Shooting a mirror flips it and its two neighbors. Dark mirrors are blue.",
	"Dash through each bright hoop before the last one fades. The next hoop lights up in sequence.",
	"Stand in the nest ring to charge its shield. Drive enemies out of the ring to keep charging.",
	"Lure the Titan through the two amber rocks. Dash out of its line, or defeat it to free the site.",
	"Track the red pack. Defeat the leader and its hunters, including the flankers waiting behind it.",
	"Break the orbiting shield crystals with pistol fire, then bring down the two Shardwings.",
	"Shoot the red spores before they hit the tree. Stop eight. Three impacts restart the defense."
]
const SCORE_LABELS = [
	"Species recorded",
	"Species settled",
	"Areas restored",
	"Nurseries grown",
	"Families reunited",
	"Trophies recovered",
	"Lanterns lit"
]
const TOTALS = [30, 30, 90, 4, 4, 4, 4]
const MILESTONES = ["First shelter", "Wildlife haven", "Flourishing refuge", "Great sanctuary"]
const TROPHY_CLUES = [
	"Defeat the Titan at its eastern nest.",
	"Recover amber in the eastern marsh.",
	"Defeat the Cinder Bull in the crater.",
	"Search the eastern Shardwing roost."
]
const HINTS = [
	["Ahead of camp", "South meadow", "North rim"],
	["West causeway", "North pools", "East marsh"],
	["South fork", "East slope", "North rim"],
	["West fork", "North ridge", "East ledge"]
]


static func home(id: String) -> int:
	var n = SPECIES.find(id)
	if n >= 26:
		return n - 26
	return 0 if n < 8 else (1 if n < 14 else (2 if n < 20 else 3))


static func group(z: int) -> Array:
	return SPECIES.filter(func(id): return home(id) == z)


static func sightings(j: Dictionary) -> int:
	return SPECIES.filter(func(id): return j.notes.has(id)).size()


static func mask(j: Dictionary, id: String, site: int) -> int:
	return (int(j.plots.get(id, 0)) >> (site * 3)) & 7


static func bits(value: int) -> int:
	return (value & 1) + ((value >> 1) & 1) + ((value >> 2) & 1)


static func repaired(j: Dictionary, id: String, sector: int) -> bool:
	return bits(mask(j, id, sector)) >= 2


static func restored(j: Dictionary, id: String) -> int:
	var count = 0
	for sector in 3:
		count += int(bits(mask(j, id, sector)) >= 2)
	return count


static func residents(j: Dictionary, z: int) -> int:
	return group(z).filter(func(id): return restored(j, id) > 0).size()


static func service(j: Dictionary, z: int) -> bool:
	return residents(j, z) >= 3


static func score(j: Dictionary) -> Array:
	var tally = [sightings(j), 0, 0, 0, 0, 0, j.lanterns]
	for id in j.plots:
		var n = restored(j, id)
		tally[1] += int(n > 0)
		tally[2] += n
	for i in 4:
		tally[3] += int(j.habitats[i] >= 2)
		tally[4] += int(j.shelf.has(A.GIFTS[i]))
		tally[5] += int(j.shelf.has(A.TROPHIES[i]))
	return tally


static func mastery(j: Dictionary) -> int:
	var count = 0
	for id in j.plots:
		for i in 3:
			count += int(mask(j, id, i) == 7)
	return count


static func rank(tally: Array) -> int:
	if tally == TOTALS:
		return 3
	if tally[1] >= 15 and tally[3] >= 3:
		return 2
	if tally[1] >= 3:
		return 1
	return 0


static func unlocked(j: Dictionary, id: String) -> bool:
	if id not in SPECIES or not j.notes.has(id) or j.habitats[home(id)] == 0:
		return false
	return id not in A.MIGRANTS or j.shelf.has(A.GIFTS[A.MIGRANTS.find(id)])


static func lock_reason(j: Dictionary, id: String) -> String:
	if not j.notes.has(id):
		return "Study this species in the wild first."
	if j.habitats[home(id)] == 0:
		return "Bring a " + A.STAPLES[home(id)].to_lower() + " home first."
	if not unlocked(j, id):
		return "Reunite its family and bring home the gift."
	return ""


static func forecast(id: String, day: int) -> Dictionary:
	for offset in 24:
		if id in A.MIGRANTS:
			for z in 4:
				if A.migrant(z, day + offset) == id:
					return {"day": day + offset, "zone": z, "where": "Blue trail"}
		else:
			var z = home(id)
			var pos = A.resident_ids(z, day + offset).find(id)
			if pos >= 0:
				return {"day": day + offset, "zone": z, "where": HINTS[z][pos]}
	return {}


static func next_sector(j: Dictionary, id: String) -> int:
	for threshold in [2, 3]:
		for i in 3:
			if bits(mask(j, id, i)) < threshold:
				return i
	return 0


static func advice(j: Dictionary, game) -> String:
	if j.habitats[0] == 0:
		return "Study the moth. Follow it west. Bring the pearl home."
	if not j.notes.has("Mg"):
		return "Study the moth just ahead of the Vale trailhead."
	if restored(j, "Mg") == 0:
		return "Restore one area in Moonflower Vale for the moth."
	var z = j.last
	if j.habitats[z] == 1:
		return "Bring back another " + A.STAPLES[z].to_lower() + " for a nursery."
	for i in 4:
		if j.habitats[i] == 0:
			return "Find a " + A.STAPLES[i].to_lower() + " in " + A.NAMES[i] + "."
	for id in SPECIES:
		if not j.notes.has(id) and forecast(id, j.visits).day == j.visits:
			return "Look for " + game.model_name(id) + " in " + A.NAMES[forecast(id, j.visits).zone] + "."
	for i in 4:
		if j.habitats[i] < 2:
			return "Bring another " + A.STAPLES[i].to_lower() + " home."
		if not j.shelf.has(A.GIFTS[i]):
			return "Follow the " + game.model_name(A.MIGRANTS[i]) + " family trail."
		if not j.shelf.has(A.TROPHIES[i]):
			return TROPHY_CLUES[i]
	for id in SPECIES:
		if not j.notes.has(id):
			return "Use Wildlife to plan a " + game.model_name(id) + " sighting."
		if restored(j, id) < 3:
			return "Restore " + RESERVES[SPECIES.find(id)] + " for " + game.model_name(id) + "."
	if j.lanterns < 4:
		return "Bring all four regional samples home in one outing."
	return "Sanctuary complete. Master any remaining challenges."


static func recommend(j: Dictionary) -> String:
	for stage in [0, 1, 2]:
		for id in SPECIES:
			if unlocked(j, id) and restored(j, id) == stage:
				return id
	for id in SPECIES:
		if not j.notes.has(id) or not unlocked(j, id) or j.plots.get(id, 0) != 511:
			return id
	return "Mg"


static func bank(j: Dictionary, trip: Dictionary, safe: bool, lead: int, changes: Array) -> void:
	var id = trip.get("species", "")
	if not safe or not unlocked(j, id):
		return
	var past = restored(j, id)
	var already = service(j, home(id))
	var combined = int(j.plots.get(id, 0))
	for i in 3:
		var before = bits((combined >> (i * 3)) & 7)
		var added = int(trip.work.get(i, 0)) & 7
		combined |= added << (i * 3)
		var after = bits((combined >> (i * 3)) & 7)
		if after <= before:
			continue
		if after == 3:
			changes.append(SHORT[i] + " mastered")
		elif after >= 2:
			changes.append(SHORT[i] + " restored")
		else:
			changes.append(SHORT[i] + " progress saved")
	if combined == 0:
		return
	j.plots[id] = combined
	if past == 0 and restored(j, id) > 0:
		j.homes[id] = home(id)
		changes.push_front("A new resident")
	if not already and service(j, home(id)):
		changes.append(SERVICES[home(id)])
	if trip.work.values().any(func(n): return n != 0):
		j.guides |= 1 << lead
	if trip.work.size() == 3 and trip.work.values().all(func(x): return bits(x) >= 2):
		if not j.circuits.has(id):
			changes.append("First full circuit")
		j.circuits[id] = true
