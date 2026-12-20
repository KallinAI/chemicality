extends SceneTree
## Seeded first-attempt pacing samples using the chapter driver's usual inputs.
## Runs the simulation directly, without render geometry. No saves, retries or banking.
## godot --headless --script tools/playtest/field_pacing.gd -- 8
## --direct skips optional detours. --turn-limit bounds camera speed.
## --reaction adds a short acquisition delay after turning or a break in firing.
## --unsteady uses a slower response and introduces repeatable aim drift.
const Sim = preload("res://scripts/scavenge/sim.gd")
const Bot = preload("res://scripts/dev/scavenge_bot.gd")
const STEP := 1.0 / 30.0
const ROUTE := ["nw","n","ne","e","se","s","sw","w"]
const PARTNERS := ["alkali","transition","carbon","noble"]


func _initialize() -> void:
	call_deferred("sample")


func sample() -> void:
	var game := root.get_node("Game")
	game.persist = false
	var arguments := OS.get_cmdline_user_args()
	var rounds := int(arguments[0]) if arguments.size() else 4
	for lap in rounds:
		var route := ROUTE.duplicate()
		if lap % 2:
			route.reverse()
		for chapter in range(1, 17):
			var tier := (chapter - 1) / 2
			var region: String = game.region(route[(tier + lap / 2) % 8]).type
			var seed_value: int = [2012, 7301][lap % 2] + (lap / 2) * 1571 + chapter * 13
			var mission: Dictionary = game.scavenge.campaign_missions[chapter - 1]
			var run := Sim.new(game.scavenge, seed_value, region, tier, "Ti" if chapter == 2 else "", chapter == 1, mission)
			run.companion = {"type": PARTNERS[lap % 4], "name":"Pip"}
			var flank := run.companion_flank()
			run.companion_at = flank if flank.is_finite() else run.pos
			var result := measure(run)
			result.merge({"chapter": chapter, "lap": lap, "region": region, "seed": seed_value})
			print("SAMPLE ", JSON.stringify(result))
	quit()


func measure(run) -> Dictionary:
	var bot := Bot.new(run)
	bot.detour_to_pads = not OS.get_cmdline_user_args().has("--direct")
	var unsteady := OS.get_cmdline_user_args().has("--unsteady")
	var turn_limit := unsteady or OS.get_cmdline_user_args().has("--turn-limit")
	var reaction := unsteady or OS.get_cmdline_user_args().has("--reaction")
	var last_aim := -INF
	var trigger_at := 0.0
	var minimum_hp: float = run.hp
	var damage := 0.0
	var walk := 0.0
	var longest_quiet := 0.0
	var quiet := 0.0
	var seconds := {}
	var route := {}
	var overlap := 0
	var visited := 0
	var previous := Vector2i(-1, -1)
	var stalled := 0
	var delays := 0
	var first_contact := -1.0
	var partner_on_flank := 0
	var partner_hits := 0
	var pads := 0.0
	var action := ""
	for tick in 30 * 220:
		if run.state != "playing":
			break
		var order: Dictionary = bot.chapter_controls()
		if reaction and order.fire:
			if run.time - last_aim > 0.2 or absf(order.turn) > 0.55:
				trigger_at = run.time + (0.38 if unsteady else 0.28)
			last_aim = run.time
			order.fire = run.time >= trigger_at
		if turn_limit:
			var rate := (3.0 if unsteady else 4.0) * STEP
			if absf(order.turn) > rate or absf(order.lift) > rate:
				order.fire = false
				order.dash = false
				var turn: float = clampf(order.turn, -rate, rate)
				order.move = order.move.rotated(turn - order.turn)
				order.turn = turn
				order.lift = clampf(order.lift, -rate, rate)
		if unsteady and order.fire:
			order.turn += sin(run.time * 3.9) * 0.043
			order.lift += cos(run.time * 4.2) * 0.031
		var site = run.fieldwork
		if run.extracting:
			action = "hold"
		elif run.working_route():
			action = str(site.index) + "-" + site.steps[site.index].action
		elif run.rescue_mission and run.rescue != Sim.Rescue.EVACUATE:
			action = "rescue"
		else:
			action = "return"
		seconds[action] = float(seconds.get(action, 0.0)) + STEP
		if bot.destination in run.relays:
			pads += STEP
		var before: Vector2 = run.pos
		var progress: float = site.work
		run.step(STEP, order.move, order.turn, order.lift, order.fire, order.dash)
		# Horizontal framing only. Check height, HUD overlap and the center fade in the rendered view.
		var offset: Vector2 = run.companion_at - run.pos
		var ahead: float = offset.dot(run.forward())
		var side: float = absf(offset.dot(run.forward().orthogonal()))
		if ahead > 1.6 and side > ahead * 0.36 and side < ahead * 1.18 and run.level.line_of_sight(run.pos, run.companion_at):
			partner_on_flank += 1
		var cell: Vector2i = run.level.cell_at(run.pos)
		if previous != cell:
			visited += 1
			overlap += int(route.has(cell))
			route[cell] = true
			previous = cell
		walk += run.pos.distance_to(before)
		minimum_hp = minf(minimum_hp, run.hp)
		var busy: bool = order.fire or site.work != progress or run.extracting
		for event: Dictionary in run.events:
			if event.type in ["companion_shot", "hit"]:
				partner_hits += 1
			if event.type == "hurt":
				damage += event.damage
			if event.type in ["hurt", "kill", "hit", "companion_shot", "station_done", "mission_beat"]:
				busy = true
			if event.type in ["hurt", "kill", "hit", "companion_shot"] and first_contact < 0:
				first_contact = run.time
			if event.type == "link_lost":
				delays += 1
		quiet = 0.0 if busy else quiet + STEP
		longest_quiet = maxf(longest_quiet, quiet)
		if not busy and before.distance_squared_to(run.pos) < 0.0001:
			stalled += 1
	for key in seconds:
		seconds[key] = snappedf(seconds[key], 0.1)
	return {"state":run.state, "ended":action, "time":snappedf(run.time, 0.1),
		"min_hp":roundi(minimum_hp), "damage":roundi(damage), "kills":run.kills, "metres":roundi(walk),
		"quiet":snappedf(longest_quiet, 0.1), "stalled":snappedf(stalled * STEP, 0.1), "delays":delays,
		"revisited":roundi(100.0 * overlap / maxi(1, visited)), "contact":snappedf(first_contact, 0.1),
		"partner_flank_pct":roundi(100.0 * partner_on_flank * STEP / run.time), "partner_hits":partner_hits,
		"pads":snappedf(pads, 0.1), "segments":seconds}
