extends RefCounted
## Shared atlas access. Assets stay intact; regions are selected by the renderer.

const Perf = preload("res://scripts/performance.gd")
const ROOT := "res://assets/art/"
const ORDER := ["alkali", "alkaline", "transition", "metalloid", "carbon", "halogen", "noble", "radioactive"]
const GEOLOGY := [0, 1, 0, 2, 3, 3, 2, 3]
const BEDROCK := ["copper-sandstone", "fossil-limestone", "folded-schist", "marsh-basalt"]
const CLIFF := ["sandstone", "limestone", "schist", "basalt"]
static var textures: Dictionary = {}


static func canyon_art(region_slot: int) -> Dictionary:
	var rock: int = GEOLOGY[region_slot]
	return {
		"bedrock": "scavenge/field/%s.jpg" % BEDROCK[rock],
		"cliff": "scavenge/field/cliff-%s.jpg" % CLIFF[rock],
		"relief": "scavenge/field/%s-relief.jpg" % BEDROCK[rock],
	}


static func texture(file: String) -> Texture2D:
	if not textures.has(file):
		var path := ROOT + file
		var started := Time.get_ticks_usec()
		textures[file] = load(path) if ResourceLoader.exists(path) else null
		if Perf.enabled and Time.get_ticks_usec() - started > 4000:
			Perf.elapsed("texture.first_use", started, {"file": file})
	return textures[file]


static func slot(tid: String) -> int:
	return 4 if tid == "" else maxi(0, ORDER.find(tid))
