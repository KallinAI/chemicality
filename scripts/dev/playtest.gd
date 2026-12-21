extends Node
## Scripted UI playtest: drives the real screens with synthetic mouse clicks and key presses,
## checks that each action had its effect, and saves screenshots. Run (windowed, needs a GPU):
##   godot --path . --fixed-fps 30 -- --playtest=/tmp/towers_shots
## Add --placement-only to stop after Settings and drag/drop checks.
## Uses an in-memory save and user://runs_dev; never touches the real save or run logs.
##
## Covers: persistent Settings, grid drag-and-drop (valid/blocked/overlapping/cancelled/unaffordable),
## new game, hub, squad picker (conditions, reactions), deploying, the squad details card, waves, early calls, speed,
## actives, targeting, relocating a creature, upgrade paths, the field draft (buy, reroll, hide/show, closes when a wave
## starts), reactions, results + salvage, core recovery, and keeping or declining a creature brought back to camp
## (level 1, joins the squad), optional pressures, replaying a cleared stage on salvage, the daily defense, the field guide and its EVOLUTIONS viewer, retreat, a full squad (compact layouts, last hotkey), and replaying
## the UI run from its log.

const Bot = preload("res://scripts/dev/bot.gd")
const RunLog = preload("res://scripts/battle/run_log.gd")
const Replay = preload("res://scripts/dev/replay.gd")
const Battle = preload("res://scripts/battle/battle.gd")
const ReactorView = preload("res://scripts/battle/reactor_view.gd")
const CompanionReveal = preload("res://scripts/screens/companion_reveal.gd")

var main
var out_dir := "/tmp/towers_shots"
var shot_n := 0
var passes := 0
var fails := 0


func _ready() -> void:
	main = get_parent()
	call_deferred("_run")


func _run() -> void:
	DirAccess.make_dir_recursive_absolute(out_dir)
	await frames(10)

	# Title -> intro
	check(_screen() == "title", "boots to title")
	await shot("title")
	await click(Vector2(320, 244))
	check(main.settings_open(), "Settings is reachable from the title after loading")
	await key(KEY_ESCAPE)
	# Real new games roll random starters (checked in the unit suite); this run uses the fixed trio
	# from machines.json so its first stage plays out the same every time.
	Game.starter_rules = {}
	await click(Vector2(320, 192)) # NEW GAME
	await shot("intro")
	var edit: LineEdit = main.current.edits[0]
	await click(edit.position + edit.size / 2.0)
	edit.text = "Sparky"
	await click(Vector2(450, 302)) # BEGIN
	check(_screen() == "scavenge" and main.current.touchdown, "a new game starts in the falling survey ship")
	await _crash_landing()
	var starters := Game.bench_machines()
	var picks: Array = starters.map(func(m): return String(m["model"]))
	var classes := {}
	for id in picks:
		classes[Game.model(id)["class"]] = true
	check(starters.size() == 3 and starters[0]["name"] == "Sparky" and classes.size() == 3, "the 3 random starters have different elements (%s); Sparky is the first" % ",".join(picks))
	await frames(5)
	await shot("hub")

	# Command center: next mission, region route, discovery preview, and a separate story journal.
	var command = main.current
	check(not command.next_stage.is_empty() and command.discovery_region != "" and command.mission_button != null, "command center shows a suggested mission and where to find wild creatures")
	await click(command.journal_button.position + command.journal_button.size / 2.0)
	check(_screen() == "journal", "Journal opens the separate field journal")
	await frames(3)
	await shot("journal")
	await click(main.current.back_button.position + main.current.back_button.size / 2.0)
	check(_screen() == "hub", "journal Back returns to the command center")
	var suggested: String = main.current.next_stage["id"]
	var assemble: Button = main.current.mission_button
	await click(assemble.position + assemble.size / 2.0)
	check(_screen() == "bench" and main.current.stage["id"] == suggested, "ASSEMBLE SQUAD opens the suggested mission")
	await click(Vector2(40, 343))
	check(_screen() == "hub", "squad Back returns to the command center")

	# Hub -> Rust Hollow bench
	await click(_stage_node("nw1"))
	check(_screen() == "bench", "stage node opens bench")
	await shot("bench")
	check(main.current.seed_value > 0, "squad screen rolls the run's seed (conditions: %s)" % str(main.current.mutator_ids))
	await click(Vector2(110, 130))
	check(main.current.bench.size() == 2, "clicking a benched card removes it")
	await click(Vector2(110, 130))
	check(main.current.bench.size() == 3, "clicking it again re-adds it")
	await click(Vector2(586, 343)) # LAUNCH
	check(_screen() == "stage", "LAUNCH opens stage")
	await frames(5)

	var st = main.current
	var b = st.battle
	var first_run: String = b.run_id
	check(b.run_seed > 0 and b.mutator_ids == Game.roll_mutators(b.stage, b.run_seed), "the stage uses the seed the squad screen rolled")
	check(first_run.begins_with("D-"), "run gets an id (%s)" % first_run)
	check(b.charge >= b.deploy_cost(b.units[0]), "stage opens with enough Charge for one deploy")
	check(st.preview_label.get_parsed_text().contains("NEXT"), "next-wave preview shows (%s)" % st.preview_label.get_parsed_text().strip_edges())

	# Settings remain available after loading and pause combat while the player changes them.
	await click(st.settings_button.global_position + st.settings_button.size / 2.0)
	check(main.settings_open() and st.paused and main.sharing_check != null, "in-game Settings exposes log sharing and pauses the stage")
	check(main.cloud_summary != null and main.cloud_summary.text != "", "Settings has a cloud save section")
	var held_tick: int = b.tick
	await frames(5)
	check(b.tick == held_tick, "Settings holds the simulation still")
	await shot("settings")
	await key(KEY_SPACE)
	check(b.wave_idx == 0, "gameplay hotkeys cannot act behind Settings")
	await key(KEY_ESCAPE)
	check(not main.settings_open() and not st.paused, "closing Settings restores the previous pause state")
	await key(KEY_P)
	await click(st.settings_button.global_position + st.settings_button.size / 2.0)
	await key(KEY_ESCAPE)
	check(st.paused, "Settings preserves an already paused game")
	await key(KEY_P)

	# Real mouse drag from a reserve card. Invalid drops must never charge or deploy.
	var first := _best_reserve(b)
	var cell := Bot.best_cell(b, b.units[first])
	var row_start: Vector2 = st.squad[first]["button"].global_position + Vector2(70, 8)
	var charge_before: int = b.charge
	await drag_start(row_start, b.path[1] + Vector2(0, 20))
	check(get_viewport().gui_is_dragging() and st.placing == b.units[first], "dragging a reserve card starts creature placement")
	await shot("blocked_path")
	await drag_end(b.path[1] + Vector2(0, 20))
	check(not b.units[first].deployed and b.charge == charge_before and st.placing == null, "dropping on a path cancels without spending Charge")
	await drag_start(row_start, Vector2(565, 280))
	await drag_end(Vector2(565, 280))
	check(not b.units[first].deployed and b.charge == charge_before, "dropping outside the map leaves the creature in reserve")
	await drag_start(row_start, _cell_screen(b, cell))
	await key(KEY_ESCAPE)
	check(not get_viewport().gui_is_dragging() and st.placing == null and b.charge == charge_before, "Escape cancels a drag without deploying")
	await drag_end(_cell_screen(b, cell))
	await drag_start(row_start, _cell_screen(b, cell) + Vector2(3, 2))
	await shot("placing")
	var cost: int = b.deploy_cost(b.units[first])
	await drag_end(_cell_screen(b, cell) + Vector2(3, 2))
	check(b.units[first].deployed and b.units[first].cell == cell, "dropping on open ground deploys at the snapped grid position")
	check(b.charge == charge_before - cost, "drag deployment spends its cost exactly once")
	var second := _best_reserve(b)
	charge_before = b.charge
	var other_row: Vector2 = st.squad[second]["button"].global_position + Vector2(70, 8)
	await drag_start(other_row, _cell_screen(b, cell) + Vector2(20, 0))
	await shot("blocked_creature")
	await drag_end(_cell_screen(b, cell) + Vector2(20, 0))
	check(not b.units[second].deployed and b.charge == charge_before, "partially overlapping drops leave both creatures and Charge unchanged")
	var open_cell := Bot.best_cell(b, b.units[second])
	await drag_start(other_row, _cell_screen(b, open_cell))
	await drag_end(_cell_screen(b, open_cell))
	check(not b.units[second].deployed and b.charge == charge_before, "unaffordable drops leave the creature in reserve without spending")
	await shot("deployed_grid")
	if "--placement-only" in OS.get_cmdline_user_args():
		print("PLACEMENT TEST: %d passed, %d failed" % [passes, fails])
		get_tree().quit(1 if fails > 0 else 0)
		return

	# Hovering a squad row shows the creature's details card (species, element, matchups, stats, active).
	var row: Button = st.squad[first]["button"]
	await hover(row.global_position + row.size / 2.0)
	check(st.hover_card != null and st.hover_unit == b.units[first], "hovering a squad row shows its details card")
	await shot("squad_hover")
	await hover(Vector2(240, 200))
	check(st.hover_card == null, "the card hides when the mouse leaves")

	# Targeting: button and hotkey.
	await _select(st, b.units[first])
	await click(Vector2(610, 197)) # TGT button
	check(b.units[first].target_mode == "last", "target button cycles first -> last")
	await key(KEY_T)
	check(b.units[first].target_mode == "strong", "T cycles last -> strong")
	await key(KEY_T)
	await key(KEY_T)
	check(b.units[first].target_mode == "first", "and back to first")

	await key(KEY_SPACE)
	check(b.wave_idx == 1, "Space starts wave 1")
	await click(Vector2(481, 10)) # 2x speed button
	await click(Vector2(505, 10)) # 3x
	check(st.speed == 3, "speed buttons work")

	# Play the stage through the UI.
	var called_early := false
	var moved := false
	var used_active := false
	var bought_up := false
	var checked_close := false
	var bought_card := false
	var rerolled := false
	var toggled_draft := false
	var shots_taken := {}
	var guard := 0
	while not b.over and guard < 30 * 60 * 10:
		guard += 1
		await frames(3)
		if b.over:
			break
		# Deploy more creatures when affordable.
		var r := _best_reserve(b)
		if r >= 0 and b.charge >= b.deploy_cost(b.units[r]):
			await key(KEY_1 + r)
			var p := Bot.best_cell(b, b.units[r])
			if p.x >= 0:
				await click(_cell_screen(b, p))
				check(b.units[r].deployed, "deploy %s mid-stage" % b.units[r].m["name"])
		var reserve: int = b.deploy_cost(b.units[r]) if r >= 0 else 0
		# Field draft: open it if hidden, reroll once, then buy the first affordable card.
		if not b.offer.is_empty():
			if st.draft_hidden:
				await key(KEY_D)
			if not shots_taken.has("draft"):
				shots_taken["draft"] = true
				await hover(Vector2(-1, -1))
				await shot("draft")
				# Prefer a card that strengthens specific creatures over a Charge/core card.
				var pick := 0
				for i in b.offer.size():
					if not b.card_units(b.offer[i]).is_empty():
						pick = i
						break
				var card_button: Button = st.draft_cards[pick]["button"]
				await hover(card_button.global_position + card_button.size / 2.0)
				var targets: Array = b.card_units(b.offer[pick])
				var dim_ok := true
				for i in st.squad.size():
					dim_ok = dim_ok and (st.squad[i]["button"].modulate.a == 1.0) == targets.has(b.units[i])
				check(st.map.highlighted == targets and dim_ok, "hovering a draft card highlights the %d creature(s) it strengthens" % targets.size())
				await shot("draft_hover")
				await hover(Vector2(-1, -1))
				check(st.map.highlighted.is_empty() and st.squad.all(func(e): return e["button"].modulate.a == 1.0), "leaving the card clears the highlight")
			if not toggled_draft:
				await key(KEY_D)
				check(st.draft_hidden and st.draft_tab.visible, "D hides the draft and shows the tab")
				await click(st.draft_tab.global_position + st.draft_tab.size / 2.0)
				check(not st.draft_hidden, "the tab reopens the draft")
				toggled_draft = true
			if not rerolled and b.charge >= b.reroll_cost() + 40:
				var before_ids := ",".join(b.offer.map(func(c): return c["id"]))
				await click(st.draft_reroll.global_position + st.draft_reroll.size / 2.0)
				check(b.rerolls == 1, "reroll button rerolls the offer (%s -> %s)" % [before_ids, ",".join(b.offer.map(func(c): return c["id"]))])
				rerolled = true
			for i in b.offer.size():
				if b.charge >= b.card_cost(b.offer[i]) + reserve:
					var n_before: int = b.cards_bought.size()
					var cb: Button = st.draft_cards[i]["button"]
					await click(cb.global_position + cb.size / 2.0)
					if not bought_card:
						check(b.cards_bought.size() == n_before + 1, "clicking a card drafts it (%s)" % b.cards_bought.back())
						bought_card = true
					break
		# Starting the next wave closes an open draft (the between-wave bug fix).
		if not checked_close and not b.offer.is_empty() and b.can_call_wave():
			await key(KEY_SPACE)
			check(b.offer.is_empty(), "starting the next wave closes the draft")
			checked_close = true
		# Call a wave early once, to exercise the bonus.
		if not called_early and b.wave_idx >= 2 and b.can_call_wave() and not b.field_clear():
			var bonus: int = b.early_bonus()
			var c0: int = b.charge
			await key(KEY_SPACE)
			check(b.charge >= c0 + bonus - 1, "early call pays bonus (+%d)" % bonus)
			called_early = true
		elif b.field_clear() and b.can_call_wave():
			await key(KEY_SPACE)
		# Select a deployed creature on the map and use its active with Q.
		for u in b.units:
			if u.deployed and u.active_cd <= 0.0 and b.charge >= b.active_cost(u) + reserve and Bot.active_has_targets(b, u, 3):
				await _select(st, u)
				if not used_active:
					check(st.selected == u, "clicking a creature on the map selects it")
					await shot("selected")
				await key(KEY_Q)
				if not used_active:
					check(u.active_cd > 0.0, "Q fires %s's active" % u.active["name"])
					used_active = true
				break
		# Relocate a deployed creature with M, then send it home with the Move button.
		if r < 0 and not moved:
			for u in b.units:
				if not u.deployed or b.charge < b.move_cost(u) * 2 + 20:
					continue
				var to := Bot.best_cell(b, u)
				if to.x < 0:
					continue
				await _select(st, u)
				if st.selected != u:
					break
				var home: Vector2i = u.cell
				var tiers_before: Array = u.tiers.duplicate()
				var paid_before := int(b.ledger_out.get("move", 0))
				var move_cost: int = b.move_cost(u)
				await key(KEY_M)
				check(st.placing == u, "M starts relocating the selected creature")
				await click(_cell_screen(b, to))
				check(u.cell == to and int(b.ledger_out.get("move", 0)) == paid_before + move_cost, "clicking open ground moves %s for {bolt}%d" % [u.m["name"], move_cost])
				await shot("moved")
				await _select(st, u)
				await click(st.move_button.global_position + st.move_button.size / 2.0)
				await click(_cell_screen(b, home))
				check(u.cell == home and u.tiers == tiers_before, "the Move button sends it back with its upgrades intact")
				moved = true
				break
		# Upgrade through the sidebar path buttons once the squad is out: path A to 4, then B to 2.
		if r < 0:
			for u in b.units:
				var p: int = 0 if int(u.tiers[0]) < 4 else 1
				var info: Dictionary = b.upgrade_info(u, p)
				if info["can"] and b.charge >= int(info["cost"]) + 20:
					await _select(st, u)
					if st.selected != u:
						continue # the map click caught a different creature; try again next frame
					var before: int = int(u.tiers[p])
					var ub: Button = st.path_rows[p]["button"]
					await click(ub.global_position + ub.size / 2.0)
					check(int(u.tiers[p]) == before + 1, "upgrade %s: %s" % [u.m["name"], info["next_name"]])
					bought_up = true
					break
		if b.wave_idx == 6 and not shots_taken.has("mid"):
			shots_taken["mid"] = true
			await _cancel(st)
			await shot("midstage")
		if b.wave_idx >= 5 and _has_elite(b) and not shots_taken.has("elite"):
			shots_taken["elite"] = true
			await _cancel(st)
			await shot("elite")
		if b.wave_idx == b.total_waves() and _has_boss(b) and not shots_taken.has("boss"):
			shots_taken["boss"] = true
			await _cancel(st)
			await shot("boss")
	check(b.over, "stage finished")
	check(b.victory, "won Rust Hollow I through the UI (core %d/%d, %d cards)" % [b.core_hp, b.core_max, b.cards_bought.size()])
	check(used_active and bought_up and bought_card, "used an active, bought upgrades and drafted cards")
	check(moved, "relocated a creature and moved it back")
	var react_total := 0
	for k in b.reaction_counts:
		react_total += int(b.reaction_counts[k])
	check(react_total > 0, "reactions happened in play: %s" % JSON.stringify(b.reaction_counts))
	await shot("stage_end")

	# Results
	await wait_for_screen("results", 240)
	check(_screen() == "results", "results screen appears")
	var res: Dictionary = main.current.res
	var region_pts := int((res["points"] as Dictionary).get("transition", 0))
	check(region_pts > 0, "salvage banked: +%d Transition" % region_pts)
	check(String(res["run_id"]) == first_run, "results show the run id")
	await frames(5)
	await shot("results")
	await click(Vector2(575, 342)) # CONTINUE
	check(_screen() == "hub", "CONTINUE returns to hub")
	check(Game.save["cleared"].has("nw1"), "stage marked cleared")
	await frames(5)
	await shot("hub_after")

	# Stage clears no longer bring creatures; a creature brought back from scavenging opens its reveal.
	var hub = main.current
	check(Game.pending_find().is_empty() and hub.find_keep == null, "clearing a stage brings no creature to camp")
	check(hub.camp.exhibits.size() == 1 and hub.camp.exhibits[0].defenses == PackedStringArray([Game.stage_by_id("nw1").name])
		and hub.map_hint.text.contains("1 defense "), "the first defense appears in the camp record before the first core")
	await click(hub.camp.record_button.global_position + hub.camp.record_button.size / 2.0)
	check(hub.camp.record_panel != null and hub.camp.record_panel.is_visible_in_tree(), "the camp record opens from the vista")
	await click(hub.camp.record_button.global_position + hub.camp.record_button.size / 2.0)
	await _ridge_trip()
	hub = main.current
	hub.camp._process(2.0)
	await click(hub.camp_button.global_position + hub.camp_button.size / 2.0)
	check(hub.guide_buttons.has("nw"), "Rust Hollow shows its creature progress and a guide shortcut")
	Game.bank_scavenge({"kept": 0, "creature": "Cu"}, "nw")
	await main.goto("hub")
	await frames(3)
	hub = main.current
	var machines_before: int = (Game.save["machines"] as Array).size()
	var find := Game.pending_find().duplicate(true)
	check(find.get("model") == "Cu" and find.get("region") == "nw" and hub.find_keep != null, "a creature brought back from scavenging opens its reveal at camp")
	await frames(30)
	hub.find_name.text = "Forge"
	await shot("creature_discovery")
	await click(hub.find_keep.position + hub.find_keep.size / 2.0)
	await frames(3)
	var built: Dictionary = (Game.save["machines"] as Array).back()
	check((Game.save["machines"] as Array).size() == machines_before + 1 and built["name"] == "Forge" and built["model"] == find["model"], "BRING ALONG adds Forge the Coppercoil to the roster")
	check(int(built["level"]) == 1 and (Game.save["bench"] as Array).has(int(built["id"])), "Forge starts at level 1 and joins the squad")
	check(_screen() == "hub" and Game.pending_find().is_empty(), "accepting the creature closes the reveal and returns to the map")
	check(is_instance_valid(main.current.joined_notice), "accepting a creature starts its join animation")
	check(main.current.next_stage.get("id") == "nw1b" and main.current.progress_buttons.has("nw1b"), "after a clear, the mission card and region route point to stage 1B")
	await shot("hub_after_find")

	# Let one go; scavenging can meet it again.
	Game.bank_scavenge({"kept": 0, "creature": "Ti"}, "nw")
	await main.goto("hub")
	await frames(3)
	hub = main.current
	check(Game.pending_find().get("model") == "Ti" and hub.find_release != null, "a second find opens Anvilwing's reveal")
	await click(hub.find_release.position + hub.find_release.size / 2.0)
	check(Game.pending_find().is_empty() and Game.owned_count("Ti") == 0, "Let it go closes the reveal without adding the creature")

	# The wild-creature card sends the survivor scavenging in that region.
	var card_region: String = main.current.discovery_region
	await click(Vector2(474, 291))
	check(_screen() == "scavenge" and main.current.region == card_region, "the wild-creature card's SCAVENGE opens a run in its region")
	await main.goto("hub")
	await frames(3)

	# The map shortcut opens the appropriate family directly.
	hub = main.current
	var local_guide: Button = hub.guide_buttons["nw"]
	await click(local_guide.position + local_guide.size / 2.0)
	check(_screen() == "field_guide" and main.current.cls == "transition", "the region's guide shortcut opens its creature family")
	await click(Vector2(612, 10))

	# Field guide: every species, met ones in full, unmet ones as silhouettes; EVOLUTIONS still works.
	await click(Vector2(536, 10)) # GUIDE
	check(_screen() == "field_guide", "GUIDE opens the field guide")
	await frames(3)
	await shot("field_guide")
	await click(Vector2(100, 42 + Game.type_order.find("transition") * 39 + 18)) # Transition family
	check(main.current.cls == "transition", "picking a family shows its species")
	var metals := Game.guide_species("transition")
	var met_id := String(find["model"]) if Game.model(String(find["model"]))["class"] == "transition" else String(metals[0])
	var idx := metals.find(met_id)
	if Game.has_met(met_id):
		await click(Vector2(212 + (idx % 2) * 212 + 170, 64 + (idx / 2) * 138 + 29)) # EVOLUTIONS
		check(main.current.viewing_model == met_id, "EVOLUTIONS opens the four-form viewer for a met species")
		await shot("evolutions")
		await click(Vector2(568, 59))
		check(main.current.viewing_model == "", "Close returns to the field guide")
	await click(Vector2(612, 10)) # Back
	check(_screen() == "hub", "field guide Back returns to hub")

	# One region at a time: another direction is locked while Rust Hollow is in progress.
	await click(_stage_node("w1"))
	check(_screen() == "hub", "another region's first stage is locked while Rust Hollow is in progress")
	await shot("hub_one_region")
	# Retreat path on the region's next stage, with the new creature on the bench.
	await click(_stage_node("nw1b"))
	check(main.current.bench.size() == 4, "squad picker shows the new creature on the bench")
	# Pressures open after the first clear: switching one on makes this launch harder for more XP and salvage.
	var pressure_id := String(Game.pressures()[0]["id"])
	await click(Vector2(5 + 420.0 / Game.pressures().size() / 2.0, 317))
	await frames(2)
	check(Game.pressures_open() and main.current.pressure_ids == [pressure_id], "a pressure chip on the squad screen switches that condition on")
	await shot("bench_pressure")
	await click(Vector2(586, 343))
	b = main.current.battle
	check(b.units.size() == 4, "new creature is in the stage squad")
	check(b.pressure_ids == [pressure_id], "the stage runs with the chosen pressure")
	await key(KEY_SPACE)
	await frames(20)
	await click(Vector2(608, 10)) # Retreat
	check(b.over and not b.victory, "Retreat ends the stage as a loss")
	check(not Game.save.has("paid") and _screen() == "stage", "the loss and its refund are saved while the end banner still shows")
	await wait_for_screen("results", 240)
	await shot("results_retreat")
	check(int(main.current.res.get("refund", 0)) > 0, "a lost stage hands back some reactor cells")
	await click(Vector2(575, 342))
	check(_screen() == "hub", "back to hub after retreat")

	# Short of cells, the squad picker sends the survivor out to scavenge instead of launching.
	Game.save["points"]["transition"] = 0
	Game.save["cells"] = Game.stage_cost(Game.stage_by_id("nw1")) - 1
	await click(_stage_node("nw1"))
	var launch_ctl := _control_at(main.current, Vector2(586, 343))
	check(launch_ctl is Button and (launch_ctl as Button).text == "SCAVENGE", "without enough cells the launch button becomes SCAVENGE")
	await click(Vector2(586, 343))
	check(_screen() == "scavenge", "SCAVENGE opens a scavenge run")
	await main.goto("hub")
	await frames(2)
	Game.save["cells"] = Game.stage_cost(Game.stage_by_id("nw1"))

	# A cleared stage runs on its region's salvage, so a replay needs no scavenge trip.
	var replay_stage: Dictionary = Game.stage_by_id("nw1")
	Game.save["cells"] = 0
	Game.save["points"]["transition"] = Game.salvage_cost(replay_stage)
	await click(_stage_node("nw1"))
	check(_screen() == "bench" and Game.stage_price(replay_stage)["kind"] == "salvage", "with no cells, a cleared stage offers a replay on salvage")
	await shot("bench_salvage_replay")
	await click(Vector2(586, 343))
	check(_screen() == "stage" and Game.points("transition") == 0 and Game.cells() == 0, "REPLAY launches on salvage and leaves the cells alone")
	await click(Vector2(608, 10)) # Retreat
	await wait_for_screen("results", 240)
	check(String(main.current.res.get("refund_kind", "")) == "salvage" and Game.points("transition") > 0 and Game.cells() == 0, "a lost replay hands salvage back")
	await click(Vector2(575, 342))
	check(_screen() == "hub", "back to hub after the salvage replay")
	Game.save["points"]["transition"] = 0
	Game.save["cells"] = Game.stage_cost(replay_stage)

	# The daily defense: a fixed squad and seed, scored, and nothing in the campaign changes.
	var day := Game.daily_key()
	var save_before := JSON.stringify([Game.save["machines"], Game.save["points"], Game.save["cells"], Game.save["cleared"]])
	await click(Vector2(347, 16)) # Daily defense
	check(main.daily_open(), "the hub's Daily defense button opens today's defense")
	await frames(3)
	await shot("daily")
	await key(KEY_ESCAPE)
	check(not main.daily_open() and _screen() == "hub", "Escape closes it")
	await click(Vector2(347, 16))
	await click(Vector2(428, 323)) # PLAY TODAY'S DEFENSE
	await wait_for_screen("stage", 240)
	b = main.current.battle
	var daily_spec := Game.daily_spec(day)
	check(_screen() == "stage" and b.plain and b.run_seed == int(daily_spec["seed"]) and b.units.size() == (daily_spec["bench"] as Array).size(),
		"PLAY starts the day's stage with its fixed seed and squad of %d" % b.units.size())
	await key(KEY_SPACE)
	await frames(20)
	await shot("daily_stage")
	await click(Vector2(608, 10)) # Retreat
	await wait_for_screen("results", 240)
	check(_screen() == "results" and (main.current.res.get("daily", {}) as Dictionary).has("score") and int(Game.save["daily"]["tries"]) == 1, "the run is scored and counted as one try")
	check(JSON.stringify([Game.save["machines"], Game.save["points"], Game.save["cells"], Game.save["cleared"]]) == save_before, "and leaves the roster, salvage, cells and clears as they were")
	await shot("daily_results")
	await click(Vector2(575, 342)) # DAILY BOARD
	await wait_for_screen("hub", 240)
	check(_screen() == "hub" and main.daily_open(), "DAILY BOARD returns to camp with the day's board open")
	await key(KEY_ESCAPE)

	# A full squad: fill the roster to the squad size, then check the compact layouts and the last hotkey.
	var slots := Game.bench_size()
	var extra := ["Li", "K", "Mg", "Ca", "Cu", "Cl", "Ne", "Si", "Gr"]
	var k := 0
	while (Game.save["machines"] as Array).size() < slots and k < extra.size():
		var m := Game.make_machine(String(extra[k]), Game.random_names(1)[0])
		m["level"] = 20 + k * 9
		Game.save["machines"].append(m)
		k += 1
	Game.save["bench"] = (Game.save["machines"] as Array).slice(0, slots).map(func(m): return int(m["id"]))
	await click(_stage_node("nw1"))
	check(_screen() == "bench" and main.current.bench.size() == slots, "squad picker holds a full squad of %d" % slots)
	await shot("bench_full")
	await click(Vector2(586, 343))
	check(Game.cells() == 0, "launching spends the stage's cells")
	st = main.current
	b = st.battle
	check(b.units.size() == slots and st.squad.size() == slots, "all %d creatures are in the stage sidebar" % slots)
	if slots <= 9:
		await key(KEY_1 + slots - 1)
		check(st.placing == b.units[slots - 1], "hotkey %d selects the last creature" % slots)
	await frames(3)
	await shot("stage_full_squad")
	await key(KEY_ESCAPE)
	await click(Vector2(608, 10)) # Retreat
	await wait_for_screen("results", 240)
	check(_screen() == "results" and (main.current.res["rows"] as Array).size() == slots, "results list all %d creatures" % slots)
	await shot("results_full")
	await click(Vector2(575, 342))
	check(_screen() == "hub", "back to hub after the full-squad stage")
	await _reactor_and_core_recovery()

	# Campaign completion: the same mission card leads to the finale, including with missed species.
	var campaign_before := Game.save.duplicate(true)
	for region in Game.regions:
		for cleared_stage in Game.region_stages(String(region["id"])):
			Game.save["cleared"][cleared_stage["id"]] = true
		Game.save["cores"][region["type"]] = true
		Game.save["field_missions"][String(region["id"]) + "2"] = true
		Game.save["field_missions"][String(region["id"]) + "3b"] = true
	Game.save["route"] = Game.regions.map(func(region): return String(region["id"]))
	await main.goto("hub")
	await frames(3)
	var last_region := String(Game.save["route"].back())
	Game.save["field_missions"].erase(last_region + "3b")
	await main.goto("hub")
	await frames(3)
	check(main.current.mission_button.text == "START FIELD MISSION" and main.current.stage_buttons["beacon"].disabled, "the sixteenth chapter comes before the Beacon")
	main.current._show_camp(true)
	var late_camp = main.current.camp
	check(late_camp.mission_id == last_region + "3b" and late_camp.mission_button.text == "Final Handshake"
		and late_camp.recovered_kit.size() == 15 and late_camp.exhibits.size() == 8
		and late_camp.exhibits.all(func(e): return e.core and e.defenses.size() == 6),
		"reopening an advanced save restores all regional exhibits and exposes the final mission in camp")
	main.current._show_camp(false)
	var chapter_button: Button = main.current.mission_button
	await click(chapter_button.position + chapter_button.size / 2.0)
	await wait_for_screen("scavenge", 90)
	check(main.current.sim.mission.get("chapter") == 16 and main.current.region == last_region, "the map launches Final Handshake in the last chosen region")
	Game.save["field_missions"][last_region + "3b"] = true
	await main.goto("hub")
	await frames(3)
	check(main.current.next_stage.get("id") == "beacon" and not main.current.stage_buttons["beacon"].disabled, "securing all regions makes the beacon the next mission")
	await shot("command_beacon")
	assemble = main.current.mission_button
	await click(assemble.position + assemble.size / 2.0)
	check(_screen() == "bench" and main.current.stage["id"] == "beacon", "the finale mission card opens beacon squad preparation")
	Game.save = campaign_before
	await main.goto("hub")
	await frames(3)
	await _scavenge_run()
	await _scavenge_rescue()

	# The UI-driven run must replay exactly from its log (variable frame timing, speed changes and all).
	var log_path := RunLog.find(first_run)
	check(log_path != "", "run log written for %s" % first_run)
	if log_path != "":
		var r := Replay.run_headless(Replay.load_run(log_path))
		check(r["match"], "replaying %s from its log reproduces the UI run exactly" % first_run)
		if not r["match"]:
			print("      expected %s\n      replayed %s" % [JSON.stringify(r["expected"]), JSON.stringify(r["actual"])])

	# Present the fixed-form profiles and switch between kits in the same battle panel.
	Game.new_game(["Carbon", "Tracer", "Void"], ["Fu", "Tc", "Og"])
	await main.goto("guide", {"class": "carbon"})
	await frames(3)
	var guide = main.current
	check(Game.guide_species("carbon").has("Gr") and not Game.guide_species("carbon").has("Fu") and Game.guide_met_count(["Gr"]) == 1,
		"meeting an alternate Carbon build fills the single Carbon species entry")
	await main.goto("guide", {"class": "noble"})
	await frames(3)
	guide = main.current
	guide._view_forms("Og")
	await frames(3)
	check(guide.viewing_model == "Og", "a single-form Legendary opens its profile")
	await shot("legendary_profile")

	await main.goto("stage", {"stage": Game.stage_by_id("nw1"), "seed": 4201})
	await frames(3)
	st = main.current
	b = st.battle
	st.paused = true
	b.charge = 1000
	var legendary = b.units[2]
	var rare = b.units[1]
	b.deploy(legendary, Bot.best_cell(b, legendary))
	b.deploy(rare, Bot.best_cell(b, rare))
	st.selected = legendary
	st._refresh_info()
	check(st.active_button.visible and st.path_rows.all(func(row): return not row["button"].visible),
		"the Legendary panel shows its active and hides upgrade paths")
	st.selected = rare
	st._refresh_info()
	check(st.path_rows.all(func(row): return row["button"].visible),
		"switching to a Rare restores both upgrade paths")

	print("\nPLAYTEST: %d passed, %d failed.%s" % [passes, fails, "" if headless() else " Screenshots in " + out_dir])
	print("PLAYTEST LOG: " + log_path)
	get_tree().quit(1 if fails > 0 else 0)


# --- helpers ----------------------------------------------------------------

func _select(st, u) -> void:
	if not st.draft_hidden and st.draft_root.visible:
		await key(KEY_D)
	await click(u.pos + Vector2(0, 20))


func _cancel(st) -> void:
	if not st.draft_hidden and st.draft_root.visible:
		await key(KEY_D)
	await key(KEY_ESCAPE)
	await hover(Vector2(-1, -1))


func _has_elite(b) -> bool:
	for e in b.enemies:
		if e.elite:
			return true
	return false


func _has_boss(b) -> bool:
	for e in b.enemies:
		if e.boss:
			return true
	return false


func _crash_landing() -> void:
	var run = main.current
	var board = run.overlay
	await _wait_for_deployment(board)
	check(not board.deploy.disabled and board.companion_ready and run.companion_actor != null, "the cockpit waits for its starter companion")
	await click(board.deploy.global_position + board.deploy.size / 2.0)
	var sim = run.sim
	check(run.flight != null and not run.landing_hull.visible and not run.hud.visible, "the opening fall hides the wreck and combat overlays")
	await shot("descent")
	await key(KEY_ESCAPE)
	var stopped: float = run.flight.elapsed
	await frames(4)
	check(stopped == run.flight.elapsed, "pausing freezes the descent")
	await key(KEY_ESCAPE)
	run.set_process(false)
	for i in 120:
		if run.flight == null:
			break
		run._process(1.0 / 30)
	check(run.hud.visible and run.landing_hull.visible and run.objective.text.contains("power pack"), "impact reveals the wreck and first objective")
	await shot("crash")
	var reserve := Game.cells()
	for step in 600:
		if sim.state != "playing":
			break
		var target: Vector2 = run._mission_target()
		if not sim.level.line_of_sight(sim.pos, target):
			target = sim.level.downhill(sim.level.cell_at(sim.pos), sim.level.distances(sim.level.cell_at(target)))
		var turn := angle_difference(sim.yaw, sim.pos.angle_to_point(target))
		if not sim.extracting:
			sim.look(clampf(turn, -0.11, 0.11), 0.0)
		run.keys[KEY_W] = not sim.extracting and absf(turn) < 0.5
		run._process(1.0 / 30)
	check(sim.caches == 1 and sim.state == "extracted" and Game.cells() == reserve + sim.cells, "walking over the pack and staying by the radio restores emergency power")
	check(Game.save.cleared.is_empty() and Game.save.field_missions.is_empty() and Game.save.route.is_empty(), "the landing leaves all eight starting routes open")
	await click(Vector2(396, 252))
	check(_screen() == "hub" and main.current.camp.visible and main.current.camp.defense_button.visible, "the pilot returns to an unpowered camp ready to defend the wreck")
	var camp = main.current.camp
	await click(camp.map_button.global_position + camp.map_button.size / 2.0)


func _reactor_and_core_recovery() -> void:
	var before := Game.save.duplicate(true)
	await main.goto("stage", {"stage": Game.stage_by_id("nw3"), "seed": 904})
	await frames(2)
	var st = main.current
	var b = st.battle
	check(st.map.trail.entrances.size() == b.lanes.size(), "both enemy lanes have entrance signals")

	var attacker := Battle.Enemy.new()
	attacker.lane = 1
	attacker.leak = b.core_max - 3
	b._leak(attacker)
	await frames(2)
	var lane: PackedVector2Array = b.lanes[1]["pts"]
	check(st.map.reactor.status_color() == ReactorView.CRITICAL and st.map.reactor.incoming == lane[-2].direction_to(lane[-1]),
		"a breach signals critical health and recoils along the incoming lane")
	check(st.core_loss_meter.size.x > st.core_meter.size.x, "the reactor meter shows the amount just lost")
	await shot("reactor_breach")
	attacker.leak = b.core_max
	b._leak(attacker)
	b._check_end()
	await frames(6)
	check(b.over and not b.victory and st.map.reactor.remaining == 0 and st.map.reactor.age - st.map.reactor.failed_at < 0.55,
		"a lethal breach starts the reactor shutdown before the loss report")
	await wait_for_screen("results", 90)
	check(_screen() == "results" and main.current.recovery == null, "a loss has no core reward animation")

	var warden := Game.stage_by_id("nw2")
	await main.goto("stage", {"stage": warden, "seed": 904})
	await frames(2)
	main.current.battle.finish(true)
	await wait_for_screen("results", 90)
	var report = main.current
	check(report.res.get("core") == "transition" and report.recovery != null and Game.has_core("transition"),
		"the first Warden victory saves the core and opens its animated recovery report")
	await frames(30)
	await shot("core_reward")
	await click(Vector2(575, 342))
	var survey = main.current.survey
	check(survey.delivery == "transition" and survey.delivery_age < survey.INSTALL_AT, "returning from the report sends the core to the ship")
	var docked := []
	survey.core_docked.connect(func(cls): docked.append(cls))
	await frames(55)
	check(docked == ["transition"] and Game.has_core("transition"), "the ship lights the new socket once the transfer arrives")
	await shot("ship_core_docked")
	main.current._show_camp(true)
	check(main.current.camp.powered and main.current.camp.settled and main.current.camp.exhibits[0].core, "the first core powers the camp where Mara is already waiting")
	await main.goto("stage", {"stage": warden, "seed": 905})
	await frames(2)
	main.current.battle.finish(true)
	await wait_for_screen("results", 90)
	check(main.current.recovery == null and Game.cores() == 1, "a Warden replay does not recover another copy of the core")
	Game.save = before
	await main.goto("hub")
	await frames(2)


func _ridge_trip() -> void:
	var hub = main.current
	check(hub.camp.visible and hub.camp.first_turn and Game.cores() == 0 and not hub.stage_buttons["beacon"].visible,
		"the first successful defense automatically opens the camp signal before any core")
	hub.camp._process(4.8)
	check(Game.save.get("camp_seen") == 1, "the dish has time to turn and receive the answering flashes")
	await click(hub.camp_button.global_position + hub.camp_button.size / 2.0)
	check(not hub.camp.visible and hub.stage_buttons["nw2"].visible and hub.camp_button.text.contains("Mission")
		and hub.progress_buttons["field_nw2"].position.x < hub.progress_buttons["nw1b"].position.x and hub.progress_buttons["nw1b"].disabled,
		"the campaign map keeps the available camp mission visible after viewing it")
	await click(hub.camp_button.global_position + hub.camp_button.size / 2.0)
	await click(hub.camp.mission_button.global_position + hub.camp.mission_button.size / 2.0)
	var run = main.current
	var board = run.overlay
	await _wait_for_deployment(board)
	await click(board.deploy.global_position + board.deploy.size / 2.0)
	var sim = run.sim
	check(run.region == "nw" and sim.rescue_mission and run.ridge.person != null and run.ridge.pod != null and run.objective.text.contains("pod"),
		"launching from the camp image gives directions to the waiting surveyor")
	var pod: Vector2 = sim.level.ridge_pod
	var downhill: Vector2 = pod.direction_to(sim.start_pos())
	var guardian: Dictionary = sim.enemies.filter(func(e): return e["guardian"]).front()
	sim.enemies = sim.enemies.filter(func(e): return e.get("pod_guard", false))
	sim.pos = pod + downhill * 4.2
	sim.yaw = sim.pos.angle_to_point(pod)
	sim.pitch = 0.18
	for frame in 20:
		run._process(0.04)
	check(sim.rescue == sim.Rescue.WAVE and run.ridge.wave_arm.rotation.z > 1.0, "the surveyor lowers the lamp and waves from the roof")
	await shot("ridge_greeting")
	sim.pos = pod + downhill * 2.4
	for frame in 36:
		run._process(0.04)
	check(sim.rescue == sim.Rescue.WAVE and run.objective.text.contains("3 left"), "the pod objective counts the guards keeping the surveyor on the roof")
	for guard: Dictionary in sim.enemies.duplicate():
		_defeat_hostile(run, guard)
	for frame in 40:
		run._process(0.04)
	check(sim.rescue == sim.Rescue.FOLLOW, "stepping closer starts the escort")
	sim.pos = sim.radio_at + Vector2.RIGHT
	for frame in 1000:
		if sim.rescue == sim.Rescue.TRANSMIT:
			break
		sim._update_survivor(0.04)
	run._update_hud()
	check(sim.rescue == sim.Rescue.TRANSMIT and run.objective.text.contains("radio"), "covering the field radio has its own mission objective")
	sim.enemies.clear()
	for frame in 240:
		sim._update_survivor(0.04)
	# Exercise the field HUD transitions here. The chapter playthrough driver covers travel and combat.
	while sim.working_route():
		var station: Vector2 = sim.fieldwork.station()
		sim.pos = station + Vector2.RIGHT * 0.4
		sim.yaw = PI
		sim.fieldwork.advance(sim, 0.1)
		if sim.fieldwork.jammed:
			sim.enemies.clear()
	run._update_hud()
	sim.pos = sim.exit_pos() + Vector2(1.2, 0)
	for frame in 1000:
		sim._update_survivor(0.04)
	sim.enemies.append(guardian)
	run._process(0.04)
	sim.extract_progress = float(sim.cfg["extract_seconds"]) - 0.01
	run._process(0.04)
	check(run.objective.text.contains("GUARDIAN") and run.uplink_paused, "final boarding identifies the guardian holding up the rescue")
	_defeat_hostile(run, guardian)
	var blocker: Dictionary = sim.enemies.filter(func(e): return e.get("station", -1) == sim.Rescue.EVACUATE).front()
	blocker["pos"] = sim.exit_pos() + Vector2.RIGHT * 2.0
	run._process(0.04)
	check(run.objective.text.contains("CLEAR LANDING ZONE") and run.uplink_paused, "the rescue HUD calls out hostiles on the landing zone")
	_defeat_hostile(run, blocker)
	run._process(0.04)
	await click(Vector2(408, 252))
	check(_screen() == "hub" and main.current.camp.visible and main.current.camp.settled and not main.current.camp.mission_button.visible,
		"returning from the joint extraction opens camp with the recovered parachute")
	var camp = main.current.camp
	check(Game.companion_memory(Game.machine_by_id(Game.save.field_companion)) == "Brought Mara home", "the rescuing companion keeps the memory of the ridge")
	var helper: int = camp.vista.crew.find_custom(func(member): return member.m.id == Game.save.field_companion)
	check(helper >= 0, "the companion that returned from the ridge is at the fire")
	if helper >= 0:
		await click(camp.global_position + camp.vista.RESTS[helper] - Vector2(0, 25))
	check(camp.pet_name.visible and camp.pet_name.text.contains("Brought Mara home"), "camp shows the companion's own rescue story")
	check(camp.recovered_kit.size() == 1 and camp.recovered_kit[0].keepsake == "Surveyor’s field pack"
		and camp.exhibits.any(func(e): return e.type == "transition" and not e.core), "the rescue brings home equipment while the Warden core is still missing")
	await click(camp.global_position + camp._kit_position(0) - Vector2(0,4))
	check(camp.record_panel != null and camp.exhibits[camp.record_page].type == "transition", "selecting a recovered item opens its region in the camp record")
	await click(camp.record_button.global_position + camp.record_button.size / 2.0)
	await shot("ridge_shelter")


func _defeat_hostile(run, enemy: Dictionary) -> void:
	run.sim.events.clear()
	run.sim._kill(enemy)
	for ev in run.sim.events:
		run._react(ev)


## A scavenge run from the command center: set out, walk, attack, pause, turn back, bank the share.
func _scavenge_run() -> void:
	var cells_before := Game.cells()
	var cleared: Dictionary = Game.save["cleared"].duplicate()
	Game.save["cleared"]["nw1"] = true
	Game.save["cleared"]["n1"] = true
	var button: Button = main.current.scavenge_button
	await click(button.global_position + button.size / 2.0)
	check(_screen() == "scavenge" and main.current.overlay != null, "SCAVENGE opens a run with its briefing")
	await shot("scavenge_intro")
	var run = main.current
	var board = run.overlay
	check(run.sim.time == 0.0 and board.portrait != null, "the briefing shows a partner before combat starts")
	var old_region: String = run.region
	board.companions.select(1)
	board.companions.item_selected.emit(1)
	var chosen: int = board.companions.get_selected_id()
	board.supports.select(1)
	board.supports.item_selected.emit(1)
	var support: int = board.support_id
	await click(Vector2(550, 46))
	run = main.current
	board = run.overlay
	check(run.region != old_region and board.companions.get_selected_id() == chosen
		and board.support_id == support and chosen != support, "browsing provinces keeps both chosen companions")
	Game.save["cleared"] = cleared
	await _wait_for_deployment(board)
	var attack: Dictionary = run.sim.attack
	check(not board.deploy.disabled and board.attack_name.text == attack.name and run.sim.companion.id == chosen,
		"the preview agrees with the companion who will fight")
	await click(board.deploy.global_position + board.deploy.size / 2.0)
	check(run.started and run.overlay == null and run.sim.support.id == support and run.support_actor != null,
		"SET OUT starts the run with support")
	var sim = run.sim
	var start: Vector2 = sim.pos
	var down := InputEventKey.new()
	down.physical_keycode = KEY_W
	down.keycode = KEY_W
	down.pressed = true
	get_viewport().push_input(down, true)
	await frames(20)
	var up := down.duplicate() as InputEventKey
	up.pressed = false
	get_viewport().push_input(up, true)
	await frames(2)
	check(sim.pos.distance_to(start) > 0.5, "holding W walks forward")
	var before_hitch: float = sim.time
	run._process(0.08)
	check(is_equal_approx(sim.time - before_hitch, 0.08), "an 80 ms render frame keeps the run clock moving at full speed")
	var pitch_before: float = sim.pitch
	await key(KEY_UP)
	check(sim.pitch > pitch_before, "keyboard aim can look up")
	var hit: Vector3 = sim.trace_shot().at
	var screen: Vector2 = run.reticle * run.world_view.get_visible_rect().size / run.SCREEN_SIZE
	var shoulder_ray: Vector3 = run.camera.project_ray_normal(screen)
	check(run._showing_pilot()
		and shoulder_ray.dot(run.camera.position.direction_to(hit)) > 0.99999,
		"the shoulder reticle projects the simulated contact after walking and looking up")
	await key(KEY_V)
	check(run._showing_pilot() and run.view_button == null, "the disabled view shortcut leaves the pilot in view")
	Game.field_first_person_enabled = true
	await key(KEY_V)
	var viewport_center: Vector2 = run.world_view.get_visible_rect().size * 0.5
	var visual_ray: Vector3 = run.camera.project_ray_normal(viewport_center)
	check(not run._showing_pilot() and visual_ray.distance_to(sim.sight_direction()) < 0.001
		and run.camera.project_ray_origin(viewport_center).distance_to(sim.eye_position()) < 0.001,
		"the first-person camera and the target marker use the same origin and direction")
	await key(KEY_V)
	Game.field_first_person_enabled = false
	check(run._showing_pilot(), "V restores the shoulder view before firing")
	var center := Vector2(320, 180)
	await hover(center)
	# A random bend can block the lead's shot even with a clear camera ray.
	if not sim.can_reach(sim.trace_shot().at):
		await _tap_mouse(center)
		check(sim.regroup_until > sim.time and sim.pending_cast.is_empty(), "the lead regroups behind cover")
		await frames(20)
	for i in 16:
		if sim.can_reach(sim.trace_shot().at):
			break
		sim.look(PI / 8.0, 0.0)
	check(sim.can_reach(sim.trace_shot().at), "the lead has a clear path for the command")
	# Both the companion and its target can move during the frames after a click.
	var origin: Vector3 = sim.cast_origin()
	var mark: Vector3 = sim.trace_shot().at
	await _tap_mouse(center)
	var cast: Dictionary = run.companion_cast.event
	check(sim.attack_cooldown > 0.0 and cast.get("type") == "companion_attack" and sim.pistol_heat > 0.0,
		"a click fires the pistol and directs the companion")
	if not cast.is_empty():
		check(cast.from.is_equal_approx(origin) and cast.to.is_equal_approx(mark),
			"the companion casts at the crosshair from its own position")
	await frames(3)
	await shot("scavenge_play")
	await frames(4)
	check(run.call_trail.multimesh.visible_instance_count > 0 and not run.call_label.text.contains("[F]"),
		"the selected partner lights the route without input")
	sim.cells = 9
	await key(KEY_ESCAPE)
	check(run.overlay != null, "Esc pauses the run")
	var held: float = sim.time
	var call_before: float = sim.call_left
	await frames(5)
	check(sim.time == held and sim.call_left == call_before, "pausing holds the run and companion timers")
	await click(Vector2(408, 252)) # RESUME
	check(run.overlay == null and sim.attack == attack and sim.companion.id == chosen, "resuming keeps the chosen partner and attack")
	check(run.pad_label.text.contains("PAD I") and run.map_trail.size() > 1, "the minimap routes to the first bond pad before the player upgrades")
	sim.pos = sim.relays[0]
	await frames(2)
	check(sim.attack_rank == 1 and run.objective.text.contains("Bond pad II") and run.relay_rings.size() == 2 and run.map_trail.size() > 1,
		"crossing the first field pad reveals the timed route in the HUD")
	run._say("Field warning")
	check(run.upgrade_panel.visible and run.upgrade_detail.text == attack["upgrades"][0]["tip"],
		"the companion upgrade and its effect stay readable through other combat alerts")
	var link_before: float = sim.relay_left
	await key(KEY_ESCAPE)
	await frames(5)
	check(sim.relay_left == link_before, "pausing holds the relay clock")
	await click(Vector2(408, 252))
	sim.pos = sim.relays[1]
	await frames(2)
	sim.companion_at = sim.pos
	sim.attack_cooldown = 0.0
	await click(Vector2(320, 180))
	check(sim.attack_rank == 2 and run.companion_cast.event.get("rank") == 2 and run.upgrade_title.text.contains("UPGRADE II") and not run.pad_label.visible,
		"finishing the route announces the final upgrade and clears the pad marker")
	sim.cells = 9
	await key(KEY_ESCAPE)
	await click(Vector2(232, 253)) # Turn back
	check(sim.state == "abandoned" and Game.cells() == cells_before + floori(9 * float(Game.scavenge["death_keep"])), "turning back banks a share of the cells")
	await shot("scavenge_done")
	await click(Vector2(408, 252)) # BACK TO CAMP
	check(_screen() == "hub", "the run returns to the command center")


func _scavenge_rescue() -> void:
	await main.goto("scavenge", {"region": "nw", "seed": 99})
	var brief = main.current.overlay
	check(main.current.world == null and brief.deploy.disabled and brief.field_status.visible,
		"the briefing is interactive while the field is being built")
	await click(brief.deploy.global_position + brief.deploy.size / 2.0)
	check(not main.current.started and main.current.sim.time == 0.0, "field preparation holds deployment and the run clock")
	await click(Vector2(118, 313))
	check(_screen() == "hub", "Back cancels a field while it is being prepared")

	await main.goto("scavenge", {"region": "nw", "seed": 99, "wild": "Ti"})
	var board = main.current.overlay
	await _wait_for_deployment(board)
	await click(board.deploy.global_position + board.deploy.size / 2.0)
	var run = main.current
	var sim = run.sim
	check(run.world.find_children("*","Sprite3D",true,false).is_empty() and run.wild_actor.joints.size() > 0,
		"field creatures and survey equipment hold their shape in 3D")
	var viewport_size := Vector2(run.world_view.size)
	var logical_size: Vector2 = run.world_view.get_parent().scale * viewport_size
	var center_ray: Vector3 = run.camera.project_ray_normal(viewport_size * 0.5)
	check(logical_size.is_equal_approx(Vector2(640,360)) and center_ray.dot(-run.camera.global_basis.z) > 0.999,
		"the higher-resolution world fills the HUD and its center ray meets the sight")
	for frame in 80:
		run._track_frame_pacing(0.030)
	var adapted := Vector2(run.world_view.size)
	check(adapted.x == maxf(640.0, viewport_size.x - 160.0) and
		(run.world_view.get_parent().scale * adapted).is_equal_approx(Vector2(640,360)),
		"sustained slow frames scale the field while its HUD and aiming coordinates stay aligned")
	var hull: Vector3 = sim.level.on_floor(sim.level.lander_at,0.65)
	var start_eye: Vector3 = sim.eye_position()
	check(run._trace_static(start_eye,start_eye.direction_to(hull),start_eye.distance_to(hull)+0.1) < start_eye.distance_to(hull),
		"a shot into the survey lander intersects its hull")
	# Follow a drop through both the simulation and the world view.
	var start: Vector2 = sim.pos
	sim.events.clear()
	sim._kill(sim.enemies.front())
	for event in sim.events:
		run._react(event)
	var drop: Dictionary = sim.pickups.back()
	var cell: Node3D = run.pickup_nodes[drop["id"]]
	check(not cell.visible, "the cartridge waits for the chassis to hit the ground")
	sim.enemies.clear()
	for i in 32:
		run._process(0.05)
	check(cell.visible and cell.position.is_equal_approx(sim.level.on_floor(drop["pos"]))
		and cell.basis.y.is_equal_approx(sim.level.floor_basis(drop["pos"]).y),
		"the ejected cartridge comes to rest on the slope at its collection point")
	sim.pos = drop["pos"]
	run._process(0.016)
	check(not run.pickup_nodes.has(drop["id"]) and cell.is_queued_for_deletion(),
		"walking over the cartridge removes its model")
	sim.pos = start
	sim.wild["pos"] = sim.pos + Vector2(1.0, 0.0)
	sim.wild["ambushed"] = true
	sim.wild["calm"] = float(sim.cfg["discovery"]["calm_seconds"]) - 0.02
	await frames(3)
	check(sim.wild["calmed"] and run.settled_at > 0 and run.wild_ring.visible, "winning the wild creature's trust starts its bond effect")
	sim.pos = sim.exit_pos() + Vector2(1.2, 0)
	sim.wild["pos"] = sim.pos + Vector2(0.9, 0)
	sim.extract_progress = float(sim.cfg["extract_seconds"]) - 0.02
	await frames(3)
	check(sim.state == "extracted" and Game.pending_find().get("model") == "Ti"
		and run.overlay.get_children().any(func(node): return node is CompanionReveal),
		"only a successful rescue opens the animated companion portrait at extraction")
	await shot("rescue")
	await click(Vector2(408, 252))
	check(_screen() == "hub" and main.current.find_keep != null, "the rescue leads to the camp reveal and naming choice")


func _screen() -> String:
	return main.current.get_script().resource_path.get_file().get_basename().trim_suffix("_screen")


func _stage_node(id: String) -> Vector2:
	var s := Game.stage_by_id(id)
	return main.current._node_pos(Game.region_index(String(s["region"])), int(s["ring"]), 1 if id.ends_with("b") else 0)


func _cell_screen(b, cell: Vector2i) -> Vector2:
	return b.placement_position(cell) + Vector2(0, 20)


func _best_reserve(b) -> int:
	var best := -1
	var best_mult := -1.0
	for i in b.units.size():
		var u = b.units[i]
		if not u.deployed:
			var m := Game.type_mult(u.cls, b.region_type)
			if m > best_mult:
				best_mult = m
				best = i
	return best


func check(cond: bool, what: String) -> void:
	if cond:
		passes += 1
		print("  PASS  " + what)
	else:
		fails += 1
		print("  FAIL  " + what)


func frames(n: int) -> void:
	for i in n:
		await get_tree().process_frame
	while main.navigating:
		await get_tree().process_frame


func _wait_for_deployment(board: Control) -> void:
	for i in 400:
		if not board.deploy.disabled:
			return
		await get_tree().process_frame


func wait_for_screen(name: String, max_frames: int) -> void:
	for i in max_frames:
		if not main.navigating and _screen() == name:
			return
		# A fixed-fps test can consume the whole frame allowance while a resource
		# is still loading in real time. Let pending navigation finish first.
		await frames(1)


func hover(pos: Vector2) -> void:
	get_viewport().warp_mouse(pos)
	var mm := InputEventMouseMotion.new()
	mm.position = pos
	mm.global_position = pos
	get_viewport().push_input(mm, true)
	await frames(2)


func drag_start(from: Vector2, to: Vector2) -> void:
	await hover(from)
	var down := InputEventMouseButton.new()
	down.button_index = MOUSE_BUTTON_LEFT
	down.button_mask = MOUSE_BUTTON_MASK_LEFT
	down.pressed = true
	down.position = from
	down.global_position = from
	get_viewport().push_input(down, true)
	await frames(2)
	var last := from
	for i in 8:
		var next := from.lerp(to, float(i + 1) / 8.0)
		get_viewport().warp_mouse(next)
		var mm := InputEventMouseMotion.new()
		mm.position = next
		mm.global_position = next
		mm.relative = next - last
		mm.button_mask = MOUSE_BUTTON_MASK_LEFT
		get_viewport().push_input(mm, true)
		last = next
		await frames(2)


func headless() -> bool:
	return DisplayServer.get_name() == "headless"


func drag_end(at: Vector2) -> void:
	# Without a window the mouse never moves (warp_mouse does nothing), and Godot picks the drop
	# target from where it thinks the mouse is. Deliver the drop to the control under `at`, as
	# Godot would in a window, then release to end the drag.
	if headless() and get_viewport().gui_is_dragging():
		var data = get_viewport().gui_get_drag_data()
		var target := _control_at(main, at)
		# Controls without drop handling pass it up to their parents.
		while target != null and not target.has_method("_can_drop_data"):
			target = target.get_parent() as Control
		if target != null:
			var local := target.get_global_transform_with_canvas().affine_inverse() * at
			if target._can_drop_data(local, data):
				target._drop_data(local, data)
	var up := InputEventMouseButton.new()
	up.button_index = MOUSE_BUTTON_LEFT
	up.position = at
	up.global_position = at
	up.pressed = false
	get_viewport().push_input(up, true)
	await frames(3)


## The topmost visible control under `pos` that accepts the mouse, like Godot's own drop lookup.
func _control_at(node: Node, pos: Vector2) -> Control:
	for i in range(node.get_child_count() - 1, -1, -1):
		var child := node.get_child(i)
		if child is CanvasItem and not child.visible:
			continue
		var found := _control_at(child, pos)
		if found != null:
			return found
	if node is Control and node.mouse_filter != Control.MOUSE_FILTER_IGNORE and node.get_global_rect().has_point(pos):
		return node
	return null


func click(pos: Vector2) -> void:
	await hover(pos)
	await _tap_mouse(pos)
	await frames(3)


func _tap_mouse(pos: Vector2) -> void:
	var down := InputEventMouseButton.new()
	down.button_index = MOUSE_BUTTON_LEFT
	down.pressed = true
	down.position = pos
	down.global_position = pos
	get_viewport().push_input(down, true)
	await frames(1)
	var up := down.duplicate() as InputEventMouseButton
	up.pressed = false
	get_viewport().push_input(up, true)


func key(code: int) -> void:
	var k := InputEventKey.new()
	k.keycode = code
	k.physical_keycode = code
	k.pressed = true
	get_viewport().push_input(k, true)
	await frames(1)
	var up := k.duplicate() as InputEventKey
	up.pressed = false
	get_viewport().push_input(up, true)
	await frames(2)


func shot(label: String) -> void:
	if headless():
		return
	# macOS can skip normal draws when the test window is occluded.
	await get_tree().process_frame
	RenderingServer.force_draw()
	var img := get_viewport().get_texture().get_image()
	if img == null or img.is_empty():
		return
	img.resize(1280, 720, Image.INTERPOLATE_NEAREST)
	shot_n += 1
	img.save_png("%s/%02d_%s.png" % [out_dir, shot_n, label])
