extends SceneTree
## godot --headless --script tools/playtest/expeditions.gd -- [risk] [matched] [slow] [seed=2012]
## Real movement, sight, dodges, combat, upgrades and saves with persistence off.
const Sim = preload("res://scripts/scavenge/sim.gd")
const Bot = preload("res://scripts/dev/scavenge_bot.gd")
const ROUTE := ["nw","n","ne","e","se","s","sw","w"]
const STEP := 1.0 / 30.0
var game
var failures := 0
var slow := false
var branch := "shelter"
var base_seed := 2012


func _initialize() -> void:
	call_deferred("play")


func check(test: bool, message: String) -> void:
	if not test:
		failures += 1
		print("FAIL ", message)


func play() -> void:
	game = root.get_node("Game")
	game.persist = false
	var args := OS.get_cmdline_user_args()
	slow = args.has("slow")
	branch = "risk" if args.has("risk") else "shelter"
	for arg in args:
		if arg.begins_with("seed="):
			base_seed = int(arg.trim_prefix("seed="))
	var route := ROUTE.duplicate()
	if args.has("reverse"):
		route.reverse()
	game.new_game(["Ash","Chalk","Glow"], game.roll_starters())
	var roster: Array = game.save.machines
	check(roster.map(func(m): return m.model) == ["Li","Ca","Ne"], "fixed starters")
	var seconds := 0.0
	var victories := 0
	var bosses := 0
	for tier in 8:
		var rid: String = route[tier]
		check(game.choose_region(rid), "choose " + rid)
		var lead: Dictionary = roster[tier]
		var support: Dictionary = roster[(tier + 1) % roster.size()]
		if branch == "risk" and not args.has("matched"):
			support = roster[posmod(tier - 1, roster.size())]
		var id: String = game.pending_field_id()
		var start_save: String = game.save_text()
		if args.has("last") and tier < 7:
			game.bank_scavenge({"state":"extracted","field_mission":game.mission_ids(rid)[1],"survivor":true,"expedition":true,"creature":game.expeditions[tier].recruit}, rid)
			if tier < 5:
				game.befriend(game.model_name(game.expeditions[tier].recruit))
			continue
		var success := false
		for attempt in 3:
			var seed_value := base_seed + tier * 53 + attempt * 7919
			var params := {"expedition":true,"region":rid,"field_mission":id,"seed":seed_value,"partner_id":lead.id,"support_id":support.id}
			var stages := []
			var interceptions := 0
			for sector in 5:
				var plan: Dictionary = game.plan_scavenge(params)
				var run = plan.run
				var sim := Sim.new(game.scavenge, plan.seed, game.region(rid).type, tier, plan.wild, plan.place_pod, plan.order)
				sim.mission_id = plan.order_id
				sim.companion = plan.partner
				sim.support = plan.support
				run.enter(sim)
				check(sim.bond.picks.size() == sector and sim.relays.is_empty(), "temporary upgrade count")
				var driver := Bot.new(sim)
				driver.detour_to_pads = false
				driver.listening_route = "direct" if branch == "risk" and not args.has("matched") else "protected"
				var minimum: float = sim.hp
				var last_aim := -INF
				var ready := 0.0
				while sim.state == "playing" and sim.time < 210:
					var c: Dictionary = driver.chapter_controls()
					if slow:
						if c.fire:
							if sim.time - last_aim > 0.2 or absf(c.turn) > 0.55:
								ready = sim.time + 0.38
							last_aim = sim.time
							c.fire = sim.time >= ready
						if absf(c.turn) > 0.1 or absf(c.lift) > 0.1:
							c.fire = false
							c.dash = false
							var turn := clampf(c.turn, -0.1, 0.1)
							c.move = c.move.rotated(turn - c.turn)
							c.turn = turn
							c.lift = clampf(c.lift, -0.1, 0.1)
					sim.step(STEP, c.move, c.turn, c.lift, c.fire, c.dash)
					if tier == 7 and sector == 3 and args.has("trace"):
						for ev in sim.events:
							if ev.type in ["hurt","boss_phase","station_done"]:
								print("TRACE %d %s %s %d / %d in phase %d" % [sim.time,ev.type,ev.get("damage",0),sim.hp,sim.dynamics.leader.hp,sim.dynamics.phase])
					minimum = minf(minimum, sim.hp)
				var work = sim.fieldwork
				print("FIELD %d.%d %s %s %ds  kills %d low %d  seed %d" % [tier+1, sector+1, sim.mission.name, sim.state, sim.time, sim.kills, minimum, plan.seed])
				if sim.state == "playing":
					if sim.encounter()!=null:
						var stuck = sim.encounter()
						print("PASSAGE STALL ",stuck.kind, " ",stuck.count," / ",stuck.total," -> ",stuck.goal," at ",sim.pos," target ",stuck.target," ",stuck.order)
					print("STALL ", work.index, " ", work.instruction(true) if work.active() else "exit", " at ", sim.pos, " -> ", driver.destination, " hp ",sim.hp, " enemies ", sim.enemies.filter(func(e): return e.awake).map(func(e):return [e.kind, e.pos, int(e.hp)]))
					failures += 1
					sim.abandon()
				if not sim.dynamics.boss.is_empty() and sim.state == "extracted":
					check(sim.dynamics.phase == 3 and sim.dynamics.leader.hp <= 0 and sim.dynamics.breaks==2, "boss phases")
					print("BOSS ",sim.dynamics.boss, " ", snappedf(sim.dynamics.boss_seconds,0.1),"s")
					bosses += 1
				stages.append(roundi(sim.time))
				interceptions += int(sim.dynamics.tally.get("interceptions",0))
				var result: Dictionary = run.collect(game, sim)
				check(start_save == game.save_text(), "no intermediate save mutation")
				if result.is_empty():
					check(run.offers.size() == 3, "three pads")
					run.pick((sector + int(branch == "risk" and not args.has("matched"))) % 3)
					params = run.depart(branch)
					continue
				var before: int = game.cells()
				game.bank_scavenge(result, rid)
				print("TIMING ", JSON.stringify({"mission":tier+1, "name":run.info.name, "route":branch,
					"attempt":attempt+1, "state":result.state, "seed":seed_value, "region":rid, "slow":slow,
					"lead":lead.model, "support":support.model, "picks":run.picks, "kills":run.kills,
					"seconds":result.time, "fields":run.splits, "counters":run.counters, "links":run.links, "interceptions":interceptions,
					"goal":run.progress, "target":run.info.challenge.target}))
				check(game.cells() - before == result.kept, "one payout")
				success = result.state == "extracted"
				if success:
					seconds += result.time
					victories += 1
					check(game.cores() == tier + 1 and game.region_complete(rid), "both milestones on clear")
					check(run.picks.size() == 4, "four upgrades")
					if tier < 5:
						check(result.creature == run.info.recruit and game.pending_find().model == result.creature, "guaranteed recruit")
						game.befriend(game.model_name(result.creature))
					print("CLEAR %d %s %s %ds %d kills %d cells %d xp %s picks %s goal %d/%d" % [tier+1,run.info.name,branch,result.time,result.kills,result.kept,run.xp,stages,run.picks,run.progress,run.info.challenge.target])
				else:
					check(game.pending_field_id() == id and game.cores() == tier and game.pending_find().is_empty(), "no unearned unlock")
					check(result.kept == floori(result.cells * game.scavenge.death_keep), "death fraction")
					start_save = game.save_text()
				break
			if success:
				break
		check(success, "all attempts failed, expedition %d" % (tier + 1))
		if not success:
			break
		check(game.adopt_save(game.save_text()), "reload")
		var record: Dictionary = game.route_record(rid,branch)
		check(not record.is_empty() and record.splits.size()==5 and int(record.clears)==1, "stored route and splits")
		roster = game.save.machines
	check(game.cores() == 8 and game.save.get("departure_pending", false) and roster.size() == 8, "all crews home")
	print("TOTAL %s  %d/8  bosses %d  %ds  failures %d" % [branch, victories, bosses, seconds, failures])
	quit(1 if failures else 0)
