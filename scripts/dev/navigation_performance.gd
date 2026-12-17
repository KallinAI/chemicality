extends Node
## --navigation-performance exercises real async transitions without persistent saves.
## Add --navigation-menu-only to stop before the field preparation and combat samples.
const Perf = preload("res://scripts/performance.gd")
var main
var failures := 0


func _ready() -> void:
	main = get_parent()
	call_deferred("run")


func check(ok: bool, description: String) -> void:
	print("NAV_CHECK ", "PASS " if ok else "FAIL ", description)
	if not ok:
		failures += 1


func run() -> void:
	Game.new_game(["Pip", "Rivet", "Moss"], ["Li", "Na", "Ne"])
	await main.goto("title")
	check(main.current.get_script().resource_path.ends_with("title.gd"), "title interactive")
	var title = main.current
	main.goto("scavenge", {"region": "nw", "seed": 2038})
	check(not title.visible, "Scavenge stops drawing the previous screen while loading")
	main.cancel_navigation()
	await get_tree().process_frame
	await get_tree().process_frame
	check(main.current == title and title.visible and not main.navigating and title.can_process(), "cancel restores the active screen")
	check(main.last_field_load.is_empty(), "a cancelled entry records no Scavenge time")
	main.goto("guide")
	await main.goto("hub")
	check(main.current.get_script().resource_path.ends_with("hub.gd") and not main.navigating, "newest navigation wins")
	var camp = main.current
	var focus := LineEdit.new()
	camp.add_child(focus)
	focus.grab_focus()
	main.goto("scavenge", {"region": "nw", "seed": 2038})
	await get_tree().process_frame
	check(not camp.visible and not camp.can_process(), "camp is suspended behind the loading screen")
	main.cancel_navigation()
	check(camp.visible and camp.can_process() and focus.has_focus(), "cancel restores camp and keyboard focus")
	focus.queue_free()
	await main.goto("guide")
	main.current._select("transition")
	await frames(12)
	check(main.current.catalog_rows.size() <= 5, "guide builds only nearby rows")
	main.current.catalog_scroll.scroll_vertical = 1700
	await frames(12)
	check(main.current.catalog_rows.size() <= 5, "guide scroll replaces offscreen rows")
	await main.goto("bench", {"stage": Game.stages[0]})
	var cells_before := Game.cells()
	var bench_before: Array = Game.save["bench"].duplicate()
	main.current._launch()
	main.cancel_navigation()
	await frames(3)
	check(Game.cells() == cells_before and Game.save["bench"] == bench_before, "cancelled launch keeps cells and squad")
	await main.goto("stage", {"stage": Game.stages[0], "seed": 4201, "launch_bench": bench_before})
	check(Game.cells() == cells_before - Game.stage_cost(Game.stages[0]), "completed launch charges exactly once")
	var board = main.current
	var tick: int = board.battle.tick
	var settings_start := Time.get_ticks_usec()
	main.open_settings()
	await frames(3)
	check(main.settings_open() and board.battle.tick == tick, "settings pauses tower defense")
	main.close_settings()
	Perf.elapsed("settings.interactive", settings_start)
	if "--navigation-menu-only" not in OS.get_cmdline_user_args():
		board.battle.charge = 100000
		var bot = load("res://scripts/dev/bot.gd")
		for unit in board.battle.units:
			board.battle.deploy(unit, bot.best_cell(board.battle, unit))
		for i in 100:
			board.battle._spawn({"kind": ["crawler", "skitter", "brute", "titan", "warden", "behemoth", "colossus"][i % 7], "wave": 1,
				"etype": "carbon", "elite": i % 5 == 0, "boss": i % 7 >= 3, "affixes": []})
			var enemy = board.battle.enemies[-1]
			enemy.dist = fmod(i * 19.0, board.battle.path_len * 0.8)
			enemy.pos = board.battle.pos_at(enemy.dist)
			enemy.hp = 1000000
			enemy.max_hp = enemy.hp
			enemy.max_shield = 1000000 if i % 4 == 0 else 0
			enemy.shield = enemy.max_shield
			enemy.speed = 1.0
		Perf.mark("td.crowd", {"enemies": board.battle.enemies.size()})
		await sample(300, "td.crowd")
		check(board.battle.enemies.size() == 100 and not board.battle.over, "crowded TD stays occupied through the sample")
		var attacks := 0
		for unit in board.battle.units:
			attacks += unit.shot_count
		check(attacks > 0, "crowded TD includes friendly attacks")
		# The same crowd again with every enemy carrying a region trait and creatures dazed, jammed and
		# chilled in turn, so the cost of what natives do is measured apart from the plain crowd.
		var traits := ["carbon", "metalloid", "radioactive", "halogen", "transition"]
		for i in board.battle.enemies.size():
			var native = board.battle.enemies[i]
			native.trait_def = Game.native_traits[traits[i % traits.size()]]
			native.trait_id = String(native.trait_def["id"])
		for i in 30:
			var fallout = board.battle.Hazard.new()
			fallout.pos = board.battle.pos_at(i * 23.0)
			fallout.time = 1000.0
			fallout.max_time = 1000.0
			fallout.slow = 0.3
			board.battle.hazards.append(fallout)
		Perf.mark("td.crowd_traits", {"enemies": board.battle.enemies.size()})
		await sample(300, "td.crowd_traits")
		check(board.battle.units.any(func(unit): return unit.jammed or unit.chill > 0.0), "natives reach the squad in the trait sample")
		var silent := DisplayServer.get_name() == "headless"
		check(not board.sfx_wait and (board.sfx == null) == silent and (silent or board.sfx.bank != null),
			"defense sound loads in the background after the stage opens")
		main.field_decode_usec = 2_100_000
		await main.goto("scavenge", {"region": "nw", "seed": 2038, "wild": ""})
		var field = main.current
		while field.overlay.deploy.disabled:
			await get_tree().process_frame
		check(field.preparation == null and field.overlay.companion_ready and not field.overlay.wheel.is_processing()
			and field.sim.time == 0.0, "deployment waits for the field, companion and draw without advancing gameplay")
		check(field.world_view.size == Vector2i(640, 360) and field.world_view.msaa_3d == Viewport.MSAA_DISABLED
			and not field.world.get_node("Sun").shadow_enabled, "slow local decoding starts with lighter rendering")
		for frame in 1200:
			field._track_frame_pacing(1.0 / 120)
		check(main.field_decode_usec == 0 and field.world_view.msaa_3d == Viewport.MSAA_2X,
			"sustained fast frames recover quality and clear the next field's slow start")
		if field.prepare_web_draws:
			for frame in 2400:
				field._track_frame_pacing(1.0 / 120)
			check(not field.field_environment.ssao_enabled, "resolution recovery keeps the prepared browser lighting")
		var timing: Dictionary = main.last_field_load
		check(not timing.is_empty() and timing.total > 0.0 and is_equal_approx(
			timing.total, timing.open + timing.field + timing.creatures + timing.draw),
			"the load breakdown counts each interval once")
		main.open_settings()
		check(main.settings_panel.find_children("*", "Label", true, false).any(
			func(line: Label): return line.text.contains("LAST SCAVENGE")), "the last load is visible in Settings")
		main.close_settings()
		field._begin()
		field.sim.hp = 100000
		field.keys = {KEY_RIGHT: true, field.KEY_MOUSE_FIRE: true}
		await sample(240, "scavenge.combat")
		if field.prepare_web_draws:
			await main.goto("scavenge", {"region": "nw", "seed": 198, "wild": ""})
			field = main.current
			while field.overlay.deploy.disabled:
				await get_tree().process_frame
			check(not field.world.get_node("Sun").shadow_enabled and not field.field_environment.ssao_enabled,
				"subsequent fields reuse the prepared browser lighting")
		await main.goto("hub")
	print("NAVIGATION complete failures=", failures)
	main.current.queue_free()
	main.current = null
	await frames(3)
	if DisplayServer.get_name() == "headless" and not OS.get_cmdline_user_args().has("--navigation-menu-only"):
		# Fixed-fps frames can finish before the audio mixer retires the last field voices.
		OS.delay_msec(650)
		await frames(1)
	get_tree().quit(1 if failures else 0)


func frames(count: int) -> void:
	for i in count:
		await get_tree().process_frame


func sample(count: int, phase: String) -> void:
	var samples: Array[float] = []
	var previous := Time.get_ticks_usec()
	for i in count:
		await get_tree().process_frame
		var now := Time.get_ticks_usec()
		samples.append((now - previous) / 1000.0)
		previous = now
	samples.sort()
	Perf.mark(phase + ".sample", {"frames": samples.size(), "p95_ms": samples[floori(samples.size() * 0.95)],
		"max_ms": samples[-1], "over_50ms": samples.filter(func(ms): return ms >= 50.0).size(),
		"headless": DisplayServer.get_name() == "headless"})
