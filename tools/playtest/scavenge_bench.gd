extends SceneTree
## godot --headless --fixed-fps 60 --script tools/playtest/scavenge_bench.gd
## Headless CPU benchmark and equivalence fingerprints for the 16 Scavenge campaign chapters.
## Use it around a speed-up: the times show what it saved, and identical fingerprints show the
## field and the game state came out the same. It measures script and scene-tree work only;
## nothing is rendered, so GPU cost needs `-- --scavenge-performance` in a window.
##
## Options (after --):
##   3 7 12            only these chapters (default: all 16)
##   --dump=<dir>      write the full fingerprint text per chapter into <dir> for diffing
##   --phases          print how long each deployment phase took
##   --ignore=a,b,c    leave these variable/property names out of every fingerprint (for a
##                     cache variable you added: the rest of the state must still match)
##
## Lines printed per chapter (times in milliseconds of wall clock; with --fixed-fps the engine
## never sleeps, so a frame's wall time is its CPU cost):
##   LOAD  cc ms=…  frames=…                      launch -> SET OUT enabled (the deployment wait)
##   WALK  cc mean=… p50=… p95=… max=…            per frame while walking, turning and firing
##   FIGHT cc mean=… p50=… p95=… max=…            per frame with every extraction pack in the room
##   PRINT cc scene …   world …   hud …   sim …   fingerprints (see below)
##   TOTAL load=… walk=… fight=…                  sums / means over the chapters run
##
## Fingerprints: "scene" is the 3D world when deployment finishes, "world" and "hud" are the 3D
## world and HUD nodes after the scripted run, "sim" is the full simulation state after it.
## Each is split into categories (tree, xform, mesh, mat, pose, anim, other) so that a change
## can be located. Identical prints before and after a change mean the same nodes, transforms,
## meshes, materials and game state were produced.
const Regions := ["nw", "n", "ne", "e", "se", "s", "sw", "w"]
const WALK_FRAMES := 360
const FIGHT_FRAMES := 540
const SKIP := ["script", "resource_local_to_scene", "resource_name", "resource_scene_unique_id",
	"cfg", "static_impact", "name", "owner", "unique_name_in_owner", "scene_file_path",
	"editor_description", "metadata/_custom_type_script"]
const XFORM := ["transform", "visible", "position", "rotation", "scale", "size", "modulate",
	"self_modulate", "rotation_degrees", "quaternion", "basis", "top_level"]
const CATEGORIES := ["tree", "xform", "mesh", "mat", "pose", "anim", "other"]

var main
var game
var chapters: Array[int] = []
var dump_dir := ""
var show_phases := false
var ignored: PackedStringArray = []
var marks: Array = []
var totals := {"load": 0.0, "walk": 0.0, "fight": 0.0, "count": 0}
var _cache := {}


func _initialize() -> void:
	for argument: String in OS.get_cmdline_user_args():
		if argument.begins_with("--dump="):
			dump_dir = argument.get_slice("=", 1)
			DirAccess.make_dir_recursive_absolute(dump_dir)
		elif argument == "--phases":
			show_phases = true
		elif argument.begins_with("--ignore="):
			ignored = argument.get_slice("=", 1).split(",")
		elif argument.is_valid_int():
			chapters.append(int(argument))
	call_deferred("run")


func run() -> void:
	game = root.get_node("Game")
	game.persist = false
	main = load("res://scenes/main.tscn").instantiate()
	root.add_child(main)
	await process_frame
	game.new_game(["Pip", "Rivet", "Moss"], ["Li", "Na", "Ne"])
	for rid: String in Regions:
		for suffix: String in ["1", "1b", "2", "2b", "3", "3b"]:
			var id: String = rid + suffix
			var stage: Dictionary = game.stage_by_id(id)
			game.apply_results({"stage": stage, "victory": true, "rows": [], "leftover": 0,
				"points": {}, "core_hp": 20, "core_max": 20, "waves_cleared": 10, "waves_total": 10})
			if not game.field_slot(stage):
				continue
			var chapter := int(game.field_mission(id)["chapter"])
			if chapters.is_empty() or chapters.has(chapter):
				var passed: bool = await measure(id, rid, chapter, 2012 + chapter * 13)
				if not passed:
					quit(1)
					return
			game.bank_scavenge({"state": "extracted", "field_mission": id, "survivor": chapter == 1}, rid)
	var count := maxi(1, int(totals["count"]))
	print("TOTAL chapters=%d load=%.0f walk=%.3f fight=%.3f" % [int(totals["count"]),
		totals["load"], totals["walk"] / count, totals["fight"] / count])
	main.queue_free()
	await process_frame
	OS.delay_msec(650) # Let the audio mixer retire the final field voices.
	await process_frame
	quit(0)


func note(message: String) -> void:
	marks.append([Time.get_ticks_usec(), message])


func measure(id: String, rid: String, chapter: int, seed_value: int) -> bool:
	seed(seed_value)
	marks.clear()
	var launch := Time.get_ticks_usec()
	var first_frame := Engine.get_process_frames()
	await main.goto("scavenge", {"region": rid, "seed": seed_value, "field_mission": id})
	var field = main.current
	if field.preparation != null:
		field.preparation.progress.connect(note)
	await process_frame
	while field.overlay.deploy.disabled:
		await process_frame
	var ready := Time.get_ticks_usec()
	var load_ms := (ready - launch) / 1000.0
	print("LOAD  %02d ms=%.0f frames=%d" % [chapter, load_ms, Engine.get_process_frames() - first_frame])
	if show_phases:
		phases(chapter, launch, ready)
	var scene := fingerprint(field.world, "%02d-scene" % chapter)
	seed(seed_value + 1)
	field._begin()
	var walk: PackedFloat64Array = await sample(field, WALK_FRAMES, true)
	for wave: Dictionary in field.sim.cfg.extraction.waves:
		field.sim._send_wave(wave.pack, 0, true)
	var fight: PackedFloat64Array = await sample(field, FIGHT_FRAMES, false)
	if walk.size() != WALK_FRAMES or fight.size() != FIGHT_FRAMES:
		push_error("Chapter %d stopped early: walk %d fight %d frames, state %s" % [chapter,
			walk.size(), fight.size(), field.sim.state])
		return false
	var walk_mean := stats("WALK ", chapter, walk)
	var fight_mean := stats("FIGHT", chapter, fight)
	totals["load"] += load_ms
	totals["walk"] += walk_mean
	totals["fight"] += fight_mean
	totals["count"] += 1
	print("PRINT %02d scene %s" % [chapter, scene])
	print("PRINT %02d world %s" % [chapter, fingerprint(field.world, "%02d-world" % chapter)])
	print("PRINT %02d hud %s" % [chapter, fingerprint(field.hud, "%02d-hud" % chapter)])
	_cache.clear()
	var state := props(field.sim, PROPERTY_USAGE_SCRIPT_VARIABLE, 0)
	if dump_dir != "":
		save("%02d-sim" % chapter, state)
		# Nested rule objects appear in the sim text as one hash each; these files open them up.
		save("%02d-level" % chapter, props(field.sim.level, PROPERTY_USAGE_SCRIPT_VARIABLE, 0))
		if field.sim.fieldwork != null:
			save("%02d-fieldwork" % chapter, props(field.sim.fieldwork, PROPERTY_USAGE_SCRIPT_VARIABLE, 0))
	print("PRINT %02d sim %s  (t=%.2f kills=%d enemies=%d)" % [chapter, state.md5_text().substr(0, 12),
		field.sim.time, field.sim.kills, field.sim.enemies.size()])
	return true


## Scripted play: the same held keys every run, with the player kept alive so every run
## records the same number of frames.
func sample(field, count: int, traverse: bool) -> PackedFloat64Array:
	var samples := PackedFloat64Array()
	var previous := Time.get_ticks_usec()
	for frame in count:
		if field.sim.state != "playing" or field.paused:
			break
		if traverse and frame == count / 2:
			field.sim.pos = field.sim.exit_pos() + Vector2(2, 0)
		field.sim.hp = field.sim.max_hp
		field.keys = {KEY_W: traverse and frame < count / 2, KEY_D: not traverse,
			KEY_RIGHT: true, field.KEY_MOUSE_FIRE: true}
		await process_frame
		var now := Time.get_ticks_usec()
		samples.append((now - previous) / 1000.0)
		previous = now
	return samples


func stats(label: String, chapter: int, samples: PackedFloat64Array) -> float:
	var total := 0.0
	for value in samples:
		total += value
	var sorted := samples.duplicate()
	sorted.sort()
	var count := sorted.size()
	print("%s %02d mean=%.3f p50=%.3f p95=%.3f max=%.2f" % [label, chapter, total / count,
		sorted[count / 2], sorted[ceili(count * 0.95) - 1], sorted[-1]])
	return total / count


## Deployment phases, from the progress messages the field reports while preparing.
func phases(chapter: int, launch: int, ready: int) -> void:
	var names: Array[String] = []
	var spent := {}
	var previous := launch
	var label := "start"
	var digits := RegEx.create_from_string("[0-9]+")
	for mark: Array in marks:
		spent[label] = float(spent.get(label, 0.0)) + (int(mark[0]) - previous) / 1000.0
		if not names.has(label):
			names.append(label)
		previous = int(mark[0])
		label = digits.sub(String(mark[1]), "#", true).strip_edges()
	spent[label] = float(spent.get(label, 0.0)) + (ready - previous) / 1000.0
	if not names.has(label):
		names.append(label)
	for entry: String in names:
		print("PHASE %02d %7.0f ms  %s" % [chapter, spent[entry], entry])


# --- Fingerprints ---------------------------------------------------------------

func fingerprint(node: Node, label: String) -> String:
	_cache.clear()
	if node == null:
		return "none"
	var lines := {}
	for category: String in CATEGORIES:
		lines[category] = PackedStringArray()
	walk(node, "0", lines)
	var parts := PackedStringArray()
	var text := PackedStringArray()
	for category: String in CATEGORIES:
		var block: String = "\n".join(lines[category])
		parts.append("%s=%s" % [category, block.md5_text().substr(0, 8)])
		if dump_dir != "":
			for line: String in lines[category]:
				text.append(category + " " + line)
	if dump_dir != "":
		save(label, "\n".join(text))
	return " ".join(parts)


func save(label: String, text: String) -> void:
	var file := FileAccess.open(dump_dir.path_join(label + ".txt"), FileAccess.WRITE)
	file.store_string(text + "\n")
	file.close()


func walk(node: Node, path: String, lines: Dictionary) -> void:
	lines["tree"].append(path + " " + node.get_class())
	var animated := node is AnimationMixer
	for property: Dictionary in node.get_property_list():
		if not (int(property["usage"]) & PROPERTY_USAGE_STORAGE):
			continue
		var name := String(property["name"])
		if name in SKIP or name in ignored:
			continue
		var category := "other"
		if animated:
			category = "anim"
		elif name in XFORM:
			category = "xform"
		elif name.begins_with("bones/"):
			category = "pose"
		elif name in ["mesh", "multimesh", "skin"]:
			category = "mesh"
		elif name.contains("material"):
			category = "mat"
		lines[category].append("%s %s=%s" % [path, name, ser(node.get(name), 0)])
	var index := 0
	for child: Node in node.get_children():
		walk(child, "%s/%d" % [path, index], lines)
		index += 1


func props(object: Object, usage: int, depth: int) -> String:
	var parts := PackedStringArray()
	for property: Dictionary in object.get_property_list():
		if not (int(property["usage"]) & usage):
			continue
		var name := String(property["name"])
		if name in SKIP or name in ignored:
			continue
		parts.append(name + "=" + ser(object.get(name), depth + 1))
	return "\n".join(parts)


func f(value: float) -> String:
	return "0.0000" if absf(value) < 0.00005 else "%.4f" % value


func digest(bytes: PackedByteArray) -> String:
	if bytes.is_empty():
		return "0"
	var context := HashingContext.new()
	context.start(HashingContext.HASH_MD5)
	context.update(bytes)
	return "%d:%s" % [bytes.size(), context.finish().hex_encode().substr(0, 12)]


func ser(value: Variant, depth: int) -> String:
	if depth > 14:
		return "<deep>"
	match typeof(value):
		TYPE_NIL:
			return "nil"
		TYPE_FLOAT:
			return f(value)
		TYPE_VECTOR2:
			return "(%s,%s)" % [f(value.x), f(value.y)]
		TYPE_VECTOR3:
			return "(%s,%s,%s)" % [f(value.x), f(value.y), f(value.z)]
		TYPE_VECTOR4, TYPE_QUATERNION:
			return "(%s,%s,%s,%s)" % [f(value.x), f(value.y), f(value.z), f(value.w)]
		TYPE_COLOR:
			return "c(%s,%s,%s,%s)" % [f(value.r), f(value.g), f(value.b), f(value.a)]
		TYPE_BASIS:
			return ser(value.x, depth) + ser(value.y, depth) + ser(value.z, depth)
		TYPE_TRANSFORM3D:
			return ser(value.basis, depth) + ser(value.origin, depth)
		TYPE_TRANSFORM2D:
			return ser(value.x, depth) + ser(value.y, depth) + ser(value.origin, depth)
		TYPE_AABB, TYPE_RECT2:
			return ser(value.position, depth) + ser(value.size, depth)
		TYPE_ARRAY:
			var items := PackedStringArray()
			for item: Variant in value:
				items.append(ser(item, depth + 1))
			return "[" + ",".join(items) + "]"
		TYPE_DICTIONARY:
			var entries := PackedStringArray()
			for key: Variant in value:
				entries.append(ser(key, depth + 1) + ":" + ser(value[key], depth + 1))
			entries.sort()
			return "{" + ",".join(entries) + "}"
		TYPE_PACKED_BYTE_ARRAY:
			return "bytes:" + digest(value)
		TYPE_PACKED_STRING_ARRAY:
			return "[" + ",".join(value) + "]"
		TYPE_PACKED_INT32_ARRAY, TYPE_PACKED_INT64_ARRAY, TYPE_PACKED_FLOAT32_ARRAY, TYPE_PACKED_FLOAT64_ARRAY, TYPE_PACKED_VECTOR2_ARRAY, TYPE_PACKED_VECTOR3_ARRAY, TYPE_PACKED_COLOR_ARRAY, TYPE_PACKED_VECTOR4_ARRAY:
			return "packed%d:%s" % [value.size(), digest(value.to_byte_array())]
		TYPE_OBJECT:
			return ser_object(value, depth)
		TYPE_CALLABLE, TYPE_SIGNAL, TYPE_RID:
			return "<ref>"
	return str(value)


func ser_object(object: Object, depth: int) -> String:
	if object == null or not is_instance_valid(object):
		return "null"
	if object is Node:
		return "<node %s>" % object.get_class()
	var key := object.get_instance_id()
	if _cache.has(key):
		return _cache[key]
	_cache[key] = "<cycle>"
	var out := ""
	if object is RandomNumberGenerator:
		out = "rng(%d,%d)" % [object.seed, object.state]
	elif object is Shader:
		out = "shader:" + (object.resource_path if object.resource_path != "" else object.code.md5_text().substr(0, 12))
	elif object is Image:
		out = "image:%dx%d:%s" % [object.get_width(), object.get_height(), digest(object.get_data())]
	elif object is Texture2D and object.resource_path != "":
		out = "texture:" + object.resource_path
	elif object is ImageTexture:
		var image: Image = object.get_image()
		out = "texture:%s" % (ser_object(image, depth + 1) if image != null else str(object.get_size()))
	elif object is Mesh and object.resource_path != "":
		out = "mesh:" + object.resource_path
	elif object is Resource:
		out = "%s:%s" % [object.get_class(), props(object, PROPERTY_USAGE_STORAGE, depth).md5_text().substr(0, 12)]
	elif object.get_script() != null:
		out = "object:" + props(object, PROPERTY_USAGE_SCRIPT_VARIABLE, depth).md5_text().substr(0, 12)
	else:
		out = "<%s>" % object.get_class()
	_cache[key] = out
	return out
