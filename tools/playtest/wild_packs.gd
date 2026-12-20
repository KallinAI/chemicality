extends SceneTree
## Checks the creature models the browser build ships as separate packs (tools/web/build.py).
## Serve the built site, then start the game from the exported pack and point it at the packs:
##   python3 -m http.server 8123 --bind 127.0.0.1 --directory export/site
##   godot --headless --fixed-fps 60 --path /tmp --main-pack "$PWD/export/web/towers/index.pck"
##       --script "$PWD/tools/playtest/wild_packs.gd" -- --wild-packs=http://127.0.0.1:8123/chemicality/packs/
## Switch lead while a model is on its way, add support alongside the wild creature and play.
## With --absent=Ti,Na the server omits those packs. A missing encounter is optional.
## A missing companion must block launch until the player picks an available one.
const Wild := "Ti"
## Frames a field may take to prepare. The game gives a model up after 30 seconds.
const Patience := 12000
var failures := 0
var absent: PackedStringArray = []
var bundled := {}
var main
var game
var wild_packs
var wild_view

func _initialize() -> void:
	for argument: String in OS.get_cmdline_user_args():
		if argument.begins_with("--absent="):
			absent = argument.trim_prefix("--absent=").split(",", false)
	call_deferred("run")

func run() -> void:
	game = root.get_node("Game")
	game.persist = false
	wild_packs = load("res://scripts/scavenge/wild_packs.gd")
	wild_view = load("res://scripts/scavenge/wild_view.gd")
	main = load("res://scenes/main.tscn").instantiate()
	root.add_child(main)
	await process_frame
	game.new_game(["Pip","Rivet","Moss"], ["Li","Na","Ne"])
	# The second creature, so the companion is a choice and not the first on the list.
	game.save["field_companion"] = game.save["machines"][1]["id"]
	for id: String in [Wild, "Li", "Na", "Ne"]:
		bundled[id] = wild_packs.has(family(id))
	await main.goto("hub")
	check(wild_packs.has(family("Na")) or main.wild_packs.fetching(family("Na")),
		"camp starts the selected partner's download")
	check(not main.wild_packs.fetching(family(Wild)) and not main.wild_packs.fetching(family("Li")),
		"camp leaves other creature packs alone")
	main.goto("scavenge", {"region": "nw", "seed": 99, "wild": Wild})
	var requested_early := false
	while main.navigating:
		var packs = main.wild_packs
		if wild_packs.has(family(Wild)) or packs.fetching(family(Wild)):
			requested_early = true
		await process_frame
	check(requested_early, "the encounter request starts before the briefing opens")
	await process_frame
	var field = main.current
	if await prepared(field, "Na"):
		expect("wild creature", Wild, field.wild_actor, not field.sim.wild.is_empty())
		expect("companion", "Na", field.companion_actor, field.sim.companion.get("model", "") == "Na")
		# Two choices in one frame: the first model is still on its way when the second is asked for.
		for index: int in [0, 2]:
			field.overlay.companions.select(index)
			field.overlay.companions.item_selected.emit(index)
		if field.wild_packs.fetching(family("Ne")):
			check(field.overlay.deploy.disabled, "SET OUT waits while the changed companion's model is on its way")
		await process_frame
		if await prepared(field, "Ne"):
			expect("changed companion", "Ne", field.companion_actor, field.sim.companion.get("model", "") == "Ne")
			var built := 0
			for node: Node in field.world.get_children():
				built += int(node.get_script() == wild_view)
			check(built == int(field.wild_actor != null) + int(field.companion_actor != null), "no creature from an earlier choice is left in the field")
			if not absent.has("Ne"):
				var board = field.overlay
				board.supports.select(2)
				board.supports.item_selected.emit(2)
				if not await prepared(field, "Na", true):
					quit(1)
					return
				if absent.has("Na"):
					check(board.unavailable == "Support" and board.field_status.text.contains("Support"),
						"missing support identifies the slot and offers retry")
					board.supports.select(1)
					board.supports.item_selected.emit(1)
					if not await prepared(field, "Li", true):
						quit(1)
						return
				var selected := "Li" if absent.has("Na") else "Na"
				expect("support", selected, field.support_actor, field.sim.support.get("model", "") == selected)
				check(field.sim.companion.model == "Ne", "support changes leave the lead intact")
				field._begin()
				for frame in 240:
					field.sim.hp = field.sim.max_hp
					field.keys = {KEY_W: frame < 120, KEY_RIGHT: true, field.KEY_MOUSE_FIRE: true}
					await process_frame
				check(field.started and field.sim.state == "playing" and field.sim.time > 0.0, "the run sets out and plays")
	main.queue_free()
	await process_frame
	OS.delay_msec(650) # Let the audio mixer retire the final field voices.
	await process_frame
	# The game keeps each fetched pack as a temporary file for as long as it runs.
	for pack: String in wild_packs.packs().values():
		if FileAccess.file_exists(wild_packs._path(pack)):
			DirAccess.remove_absolute(wild_packs._path(pack))
	print("WILD PACKS: %s" % ("%d FAILED" % failures if failures > 0 else "OK"))
	quit(int(failures > 0))

func family(id: String) -> String:
	return wild_packs.family_of(game.model(id))

## A field that never finishes preparing fails the check instead of hanging it.
func prepared(field, id: String, support := false) -> bool:
	for frame in Patience:
		if not is_instance_valid(field) or not is_instance_valid(field.get("overlay")) or not is_instance_valid(field.overlay.get("deploy")):
			check(false, "the exported field and its briefing load")
			return false
		if field.overlay.field_ready and not field.overlay.unavailable.is_empty():
			check(absent.has(id) and field.overlay.deploy.disabled and field.overlay.retry_button.visible,
				"the briefing offers retry for a missing companion")
			field._begin()
			check(not field.started and (field.sim.support.is_empty() if support else field.sim.attack.is_empty()),
				"an unavailable selection cannot launch")
			return true
		if not field.overlay.deploy.disabled:
			check(not absent.has(id), "SET OUT requires the selected companion")
			return true
		await process_frame
	check(false, "the field finishes preparing and resolves the companion choice")
	return false

## A creature whose model arrived stands in the field. One whose model did not is left out of the run.
func expect(role: String, id: String, actor: Node, in_run: bool) -> void:
	var built: bool = actor != null and actor.is_inside_tree() and actor.family == family(id)
	if absent.has(id):
		check(not built and not in_run, "the %s %s is left out: its model (%s) did not arrive" % [role, id, family(id)])
	else:
		check(built and in_run, "the %s %s stands in the field with its model (%s, %s)" % [role, id, family(id), "bundled" if bundled[id] else "fetched"])

func check(ok: bool, what: String) -> void:
	print("%s  %s" % ["PASS" if ok else "FAIL", what])
	failures += int(not ok)
