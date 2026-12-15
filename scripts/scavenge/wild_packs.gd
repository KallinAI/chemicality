extends Node
## The browser build leaves the wild creature models out of the game pack. Each ships as its own
## small pack (tools/web/build.py), fetched here while a field is prepared and mounted beside
## the game pack. Run from source, or from a build that bundles them, the models are simply
## there and nothing is fetched.

## A requested model arrived, or its download was given up. has() tells which.
signal settled

const SCULPTS := {
	"Li": "cinderkit", "Na": "brineback", "Mg": "glimmermoth", "Ti": "anvilwing",
	"Ne": "lanternray", "Cf": "fissionhorn-cf",
	"K": "kettlehorn", "Ca": "chalkshell", "Fe": "lodestone", "B": "prismite",
	"Ge": "echohare", "Si": "glassweaver", "Cs": "sunbelly", "Cl": "mireling",
	"I": "sporefin", "Xe": "starwhale",
	"Sr": "rosemane", "Ba": "bellroot", "Cu": "coppercoil", "Nt": "needletail",
	"Fu": "buckyorb", "Pu": "fissioncub", "Gr": "sootling", "Dm": "crownfang",
	"Kr": "miragefox", "Th": "embercap", "U": "glowmoss", "F": "vipersprig",
	"Au": "auricrow", "Po": "witherwing", "Br": "bogpuffer", "Sb": "hexcap",
	"Ar": "dreamdrift", "H": "puffjack", "Be": "flashquill", "Al": "foilback",
	"He": "floatfin", "N": "frostgill", "O": "cinderlung", "P": "wickspine",
	"S": "sulfurrow", "Sc": "clipclaw", "V": "forkcrest", "Cr": "chrometail",
	"Mn": "rattlelink", "Co": "blueplume", "Ni": "shieldpecker", "Zn": "flakejaw",
	"Ga": "meltmidge", "As": "veiladder", "Se": "sunlens", "Rb": "fusehare",
	"Y": "longfeather", "Zr": "zirconback", "Nb": "arcantler", "Mo": "milljaw",
	"Tc": "tracewing-tc", "Ru": "forkfin", "Rh": "mirrormantle", "Pd": "sievekit",
	"Ag": "silverswift", "Cd": "duskrail", "In": "indiglow", "Sn": "tinskip",
	"Te": "signalspindle", "La": "lensling", "Ce": "sparkplow", "Pr": "prismjay",
	"Nd": "magnetmaw", "Pm": "lanternmold", "Sm": "hammerhoof", "Eu": "redbeacon",
	"Gd": "scanwing", "Tb": "verdantick", "Dy": "dynamoose", "Ho": "coilharp",
	"Er": "fiberfin", "Tm": "threadseer", "Yb": "quickquill", "Lu": "brightfinder",
	"Hf": "platemole", "Ta": "guardhorn", "W": "anvilneedle", "Re": "rhenowl",
	"Os": "gravityshell", "Ir": "splinterlynx", "Pt": "catalyss", "Hg": "mirrorpool",
	"Tl": "veilslug", "Pb": "leadfoot", "Bi": "stepglass", "At": "etchfang",
	"Rn": "mistbell", "Fr": "flashquake-fr", "Ra": "radialume", "Ac": "blueghost",
	"Pa": "thinstreak", "Np": "siltbeast", "Am": "meterling",
	"Cm": "mossrelay", "Bk": "junctioncap", "Es": "afterbolt", "Fm": "cradlegrub",
	"Md": "endcap", "No": "pulsarling", "Lr": "lockflare", "Rf": "railshear",
	"Db": "twinrail", "Sg": "keelspire", "Bh": "shieldchime", "Hs": "crushshell",
	"Mt": "escortbane", "Ds": "deepstrike", "Rg": "raystalk", "Cn": "phaseorb-cn",
	"Nh": "backflash", "Fl": "heavygleam", "Mc": "staggercrag", "Lv": "facetgale",
	"Ts": "etchweaver-ts", "Og": "voidbell-og",
}
const ANATOMY := {"bird": "bird", "jelly": "jelly", "beetle": "beetle", "serpent": "serpent",
	"crystal": "crystal", "orb": "orb", "crawler": "stag", "blob": "slug"}
const SHAPES := {
	"voidbell": ["Og"], "phaseorb": ["Cn"], "etchweaver": ["Ts"], "flashquake": ["Fr"], "tracewing": ["Tc"],
	"fox": ["Ir","Pd"], "hare": ["Rb"], "ram": ["Sm","Ta","Np"],
	"stag": ["Dy","Nb"], "ferret": ["O"], "turtle": ["Hf","Pb","Hs"],
	"pangolin": ["Zr","Fm","Mc"], "crab": ["Sc","Ds"],
	"cap": ["Pm","Bk","Md"], "ray": ["He"], "moth": ["Ga"],
}

const MODEL := "res://assets/art/scavenge/field/wild-%s.glb"
## Family -> pack file name, written by the web build. Absent when the models are bundled.
const MANIFEST := "res://data/wild_packs.json"
## Milliseconds a model may take to arrive, its one retry included. The largest pack is about 3 MB.
const TIMEOUT := 30000
const ATTEMPTS := 2

var _fetching: Dictionary[String, bool] = {}


## The rig a creature wears in the field. Callers can ask before building a view, so the
## browser build can fetch that one model first.
static func family_of(model: Dictionary) -> String:
	var id := String(model["id"])
	var shared: String = ANATOMY.get(model["look"]["body"], "beetle")
	for shape: String in SHAPES:
		if id in SHAPES[shape]:
			shared = shape
			break
	return SCULPTS.get(id, shared)


## Whether the family's model can be loaded right now.
static func has(family: String) -> bool:
	return ResourceLoader.exists(MODEL % family)


static func packs() -> Dictionary:
	if not FileAccess.file_exists(MANIFEST):
		return {}
	var listed: Variant = JSON.parse_string(FileAccess.get_file_as_string(MANIFEST))
	return listed if listed is Dictionary else {}


## Where the packs are served: beside the page in a browser, or wherever a test points with
## --wild-packs=http://127.0.0.1:8123/chemicality/packs/. Empty when there is nowhere to ask.
static func source() -> String:
	if OS.has_feature("web"):
		var address: Variant = JavaScriptBridge.eval("new URL('packs/', window.location.href).href", true)
		return address if address is String else ""
	for argument in OS.get_cmdline_user_args():
		if argument.begins_with("--wild-packs="):
			return argument.trim_prefix("--wild-packs=")
	return ""


## Starts fetching the family's model unless it is here or already on its way. A download
## ends with `settled` whether or not the model arrived.
func fetch(family: String) -> void:
	if has(family) or _fetching.has(family):
		return
	var pack := String(packs().get(family, ""))
	var base := source()
	if pack == "" or base == "":
		return
	_fetching[family] = true
	_download(family, pack, base + pack)


func fetching(family: String) -> bool:
	return _fetching.has(family)


func _download(family: String, pack: String, address: String) -> void:
	var request := HTTPRequest.new()
	# The packs are already compressed, and a browser undoes any transfer encoding itself.
	request.accept_gzip = false
	# A whole pack in a few frames, not one small slice per frame.
	request.download_chunk_size = 1 << 20
	add_child(request)
	var deadline := Time.get_ticks_msec() + TIMEOUT
	for attempt in ATTEMPTS:
		var left := deadline - Time.get_ticks_msec()
		if left < 1000:
			break
		request.timeout = left / 1000.0
		# The retry asks under a new address, past a browser cache that kept a bad copy.
		if request.request(address if attempt == 0 else address + "?retry") != OK:
			break
		var reply: Array = await request.request_completed
		if reply[0] == HTTPRequest.RESULT_SUCCESS and reply[1] == 200:
			var path := _store(pack, reply[3])
			if path != "" and ProjectSettings.load_resource_pack(path, false):
				break
	request.queue_free()
	_fetching.erase(family)
	settled.emit()


## Keeps a downloaded pack where the engine can mount it and returns that path, or "" when the
## bytes are not the pack the build named. A damaged pack can hang the engine's pack reader,
## so nothing else may reach it.
static func _store(pack: String, bytes: PackedByteArray) -> String:
	var path := _path(pack)
	var file := FileAccess.open(path, FileAccess.WRITE)
	if file == null:
		return ""
	file.store_buffer(bytes)
	file.close()
	if FileAccess.get_sha256(path).left(12) == pack.get_basename().get_extension():
		return path
	DirAccess.remove_absolute(path)
	return ""


## A temporary file outside user://, which a browser saves. It has to stay for as long as the
## pack is mounted. Other game processes on a desktop keep their own copies.
static func _path(pack: String) -> String:
	if OS.has_feature("web"):
		return "/tmp/" + pack
	return OS.get_temp_dir().path_join("%d-%s" % [OS.get_process_id(), pack])
