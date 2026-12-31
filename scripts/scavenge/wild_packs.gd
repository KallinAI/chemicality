extends Node
## The browser build leaves the wild creature models out of the game pack. Each ships as its own
## small pack (tools/web/build.py), fetched here while a field is prepared and mounted beside
## the game pack. Run from source, or from a build that bundles them, the models are simply
## there and nothing is fetched.

## A requested model arrived, or its download was given up. has() tells which.
signal settled

const MODEL := "res://assets/art/scavenge/field/wild-%s.glb"
## Family -> pack file name, written by the web build. Absent when the models are bundled.
const MANIFEST := "res://data/wild_packs.json"
## Milliseconds a model may take to arrive, its one retry included.
const TIMEOUT := 30000
const ATTEMPTS := 2

var _fetching: Dictionary[String, bool] = {}


## The rig a creature wears in the field. Callers can ask before building a view, so the
## browser build can fetch that one model first.
static func family_of(model: Dictionary) -> String:
	return model.family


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
