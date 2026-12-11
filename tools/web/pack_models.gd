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
			failed = failed or packer.add_file(inside, jobs[pack][inside]) != OK
		if failed or packer.flush() != OK:
			push_error("Could not write " + pack)
			quit(1)
			return
	quit(0)
