extends SceneTree
## Run with godot --headless --fixed-fps 60 --script tools/playtest/camp.gd

var failures := 0


func _initialize() -> void:
	call_deferred("run")


func check(ok: bool, message: String) -> void:
	if not ok:
		failures += 1
		push_error(message)


func run() -> void:
	var game = root.get_node("Game")
	game.persist = false
	var main = load("res://scenes/main.tscn").instantiate()
	root.add_child(main)
	await process_frame
	game.new_game(["Pip", "Rivet", "Moss"], ["Li", "Na", "Ne"])
	game.bank_scavenge({"state": "extracted", "kept": 40}, "", true)
	await main.goto("hub")
	var hub = main.current
	check(hub.camp.visible and hub.camp.route_button.visible, "Choose a region after touchdown")
	hub.camp.train_requested.emit()
	await main.navigation_finished
	var training = main.current
	check(training.picker.item_count == 3, "Every companion is available for training")
	training.picker.select(1)
	training.picker.item_selected.emit(1)
	training.purchases.power.pressed.emit()
	training.purchases.haste.pressed.emit()
	var favorite = game.save.machines[1]
	check(game.cells() == 0 and favorite.power == 1 and favorite.haste == 1, "Two upgrades for the selected companion")
	check(training.purchases.power.disabled and training.purchases.haste.disabled, "Disable unaffordable training")
	training._back()
	await main.navigation_finished
	hub = main.current
	hub.camp.route_button.pressed.emit()
	check(hub.survey.visible and hub.region_buttons.size() == 8, "Choose any region")
	hub.region_buttons["w"].pressed.emit()
	check(hub.focus_region == "w", "The survey follows the selected region")
	game.choose_region("w")
	await main.goto("hub", {"show_camp": false})
	check(main.current.region_buttons["e"].disabled, "Other regions wait for the second clear")
	for id in game.mission_ids("w"):
		game.bank_scavenge({"state": "extracted", "field_mission": id, "survivor": id == "w-1"}, "w")
	await main.goto("hub", {"show_camp": false})
	hub = main.current
	check(not hub.region_buttons["e"].disabled and game.cores() == 1, "One core opens the next choice")
	hub.region_buttons["w"].pressed.emit()
	check(hub.details.get_child_count() > 6, "Completed missions remain on the survey")
	await main.goto("guide", {"class": "alkali"})
	await process_frame
	main.current._view_forms("Li")
	await process_frame
	check(main.current.viewing_model == "Li", "Companion profiles open")
	await main.goto("journal")
	check(main.current.back_button.visible, "The journal opens from camp")
	await main.goto("title")
	await process_frame
	print("CAMP CHECKS failures=", failures)
	quit(int(failures > 0))
