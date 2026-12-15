extends SceneTree
## Writes the small packs the browser build fetches one creature at a time. Run by
## tools/web/build.py, outside the project, so no game code or save is touched:
##   godot --headless --script tools/web/pack_models.gd -- <jobs.json>
## The job file maps each pack to write to the files it holds:
##   {"<pack file>": {"res://<path inside the pack>": "<file on disk>"}}

func _initialize() -> void:
	var arguments := OS.get_cmdline_user_args()
	var jobs: Variant = null
	if arguments.size() == 1:
		jobs = JSON.parse_string(FileAccess.get_file_as_string(arguments[0]))
	if not jobs is Dictionary:
		push_error("Unreadable job file.")
		quit(1)
		return
	for pack: String in jobs:
		var packer := PCKPacker.new()
		var failed := packer.pck_start(pack) != OK
		for inside: String in jobs[pack]:
			var source: String = jobs[pack][inside]
			if inside.ends_with(".scn"):
				var compact := pack.get_basename() + ".scn"
				if not _save_web_model(source, inside, compact):
					push_error("Could not prepare creature model " + source)
					quit(1)
					return
				source = compact
			failed = failed or packer.add_file(inside, source) != OK
		if failed or packer.flush() != OK:
			push_error("Could not write " + pack)
			quit(1)
			return
	quit(0)


func _save_web_model(source: String, inside: String, dest: String) -> bool:
	var scene := ResourceLoader.load(source) as PackedScene
	if scene == null:
		return false
	# These rigs use the same silhouette in both passes. Godot can cast the
	# shadow from the original mesh instead of downloading a second index set.
	var rig := scene.instantiate()
	for piece: MeshInstance3D in rig.find_children("*", "MeshInstance3D", true, false):
		if piece.mesh is ArrayMesh:
			piece.mesh.shadow_mesh = null
	rig.free()
	# The binary saver includes the resource path in the scene. Use the path
	# inside the pack so the hash is independent of the build machine.
	scene.resource_path = inside
	return ResourceSaver.save(scene, dest, ResourceSaver.FLAG_COMPRESS) == OK
