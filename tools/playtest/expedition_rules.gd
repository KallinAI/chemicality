extends SceneTree
## Deterministic rule and save regression checks. Never reads a player's progress as a fixture.
const Sim = preload("res://scripts/scavenge/sim.gd")
var game
var failures := 0
var checks := 0


func _initialize() -> void:
	call_deferred("run")


func check(ok: bool, label: String) -> void:
	checks += 1
	if not ok:
		print("FAIL ", label)
		failures += 1


func run() -> void:
	game = root.get_node("Game")
	game.persist = false
	game.new_game(["A", "B", "C"])
	var available := {}
	var signatures := {}
	var ids: Array = game.bonds.roster.keys()
	for i in ids.size():
		var id: String = ids[i]
		var other: String = ids[(i+1)%8]
		var model: Dictionary = game.model(id)
		signatures[game.creature_summary(model)] = true
		check(model.evolutions.map(func(form): return int(form.level)) == [1,5,12,20], "evolution levels")
		var first := Sim.Bonds.offer(game.bonds, id, other, [], 42)
		check(first[0] == game.bonds.roster[id].lead and first[1] == game.bonds.roster[other].support, "signature pair")
		for n in 24:
			var chosen := []
			for sector in 4:
				var draw := Sim.Bonds.offer(game.bonds, id, other, chosen, i * 991 + n * 13 + sector)
				for key in draw:
					available[key] = true
				check(draw.size() == 3 and draw.all(func(key): return key not in chosen), "fresh draw")
				chosen.append(draw[n%3])
	check(signatures.size() == 8 and available.size() == 40, "eight pairings and 40 reachable upgrades")
	check(game.choose_region("n"), "select region")
	var saved: String = game.save_text()
	var party: Array = game.save.machines
	var params := {"field_mission":"n-1","region":"n","seed":2012,"expedition":true}
	var plan: Dictionary = game.plan_scavenge(params)
	var trip = plan.run
	for i in 2:
		var sim := Sim.new(game.scavenge, plan.seed, "alkali", 0, plan.wild, plan.place_pod, plan.order)
		sim.companion = party[0]
		sim.support = party[1]
		trip.enter(sim)
		sim.cells = 44
		sim.companion_xp = 42
		sim.support_xp = 9
		sim.state = "extracted" if i == 0 else "dead"
		var result: Dictionary = trip.collect(game, sim)
		if i == 0:
			check(result.is_empty() and game.save_text() == saved, "crossing cannot bank progress")
			trip.pick(0)
			plan = game.plan_scavenge(trip.depart())
		else:
			check(sim.bond.picks == ["Firebreak"], "first bond carries over")
			game.bank_scavenge(result, "n")
			check(game.cells() == 22 and party[0].xp == 84 and party[1].xp == 18, "partial cells, full XP")
			check(game.cores() == 0 and game.pending_field_id() == "n-1" and game.pending_find().is_empty(), "death leaves region open")
	check(game.plan_scavenge(params).run.picks.is_empty(), "death clears bonds")
	# Legacy class, partial region and training survive the new campaign.
	game.new_game(["Rin","Luz","Kai"], ["Na","Fe","Gr"])
	game.save.machines[0].power = 3
	game.choose_region("n")
	game.bank_scavenge({"state":"extracted","field_mission":"n-1","survivor":true}, "n")
	check(game.adopt_save(game.save_text()) and game.save.machines[0].model=="Na" and game.save.machines[0].power==3, "legacy trained partner")
	check(game.pending_field_id() == "n-2" and not game.plan_scavenge(params).run.info.is_empty(), "partial region playable")
	var win := {"state":"extracted","field_mission":"n-2","expedition":true,"survivor":true}
	game.bank_scavenge(win,"n")
	game.bank_scavenge(win,"n")
	check(game.cores()==1 and game.save.field_missions.size()==2, "idempotent replay")
	check(game.roll_sighting("n", 1, false, true) in ["Li","Ca","Ne","Cu"], "recover missing recruits")
	_records()
	_team()
	_field_actions()
	_combat()
	_echo()
	_rear_guard()
	print("EXPEDITION RULES ", checks, " checks, ", failures, " failures")
	quit(int(failures>0))


func _combat() -> void:
	var sim := Sim.new(game.scavenge, 712)
	sim.enemies.clear()
	sim.companion = game.make_machine("Cu","Wire")
	var source := sim.start_pos()
	var point := sim.level.on_floor(source,0.5)
	for i in 4:
		sim._spawn("brute", source + sim.forward() * (i * 0.56), true)
	var target: Dictionary = sim.enemies[0]
	var trace := {"target":target,"ray":Vector3.RIGHT,"at":point,"crit":true}
	sim.bond.picks = ["Long Circuit"]
	sim._hit(trace, sim.eye_position(), sim.attack)
	check(sim.enemies.all(func(e): return e.hp < e.max_hp) and sim.events.filter(func(e): return e.type == "arc").size() == 3, "three distinct jumps")
	sim.bond.picks = ["Live Wire"]
	sim.events.clear()
	sim._hit(trace, sim.eye_position(), sim.cfg.pistol, Sim.Strike.PISTOL)
	check(sim.events.any(func(e):return e.type == "arc"), "pistol weak spot arcs")
	sim.enemies = [target]
	sim.bond.picks = ["Return Signal"]
	var before := float(target.hp)
	trace.crit = false
	sim._hit(trace, sim.eye_position(), sim.attack)
	check(before - float(target.hp) > sim.attack.damage, "solitary arc repeats")
	sim.bond.picks = ["Rapid Cycle","Field Kit","Cold Snap","Quick Draw","Slip Guard","Long Stride"]
	sim.cfg = sim.cfg.duplicate()
	sim.bond.reset_field(sim)
	sim.pistol_heat = 0.9
	sim.attack_cooldown = 0.5
	sim.dash()
	check(sim.attack_cooldown == 0 and sim.pistol_heat < 0.6 and sim.dash_ready < sim.cfg.player.dash.cooldown, "dash combination")
	check(sim.cfg.pistol.cooldown < game.scavenge.pistol.cooldown and sim.max_hp == game.scavenge.player.hp+30, "local equipment")
	sim = Sim.new(game.scavenge, 712)
	sim.bond.picks = ["Second Wind"]
	sim._hurt(999.0, sim.pos)
	check(sim.hp == 35 and sim.bond.spent, "one rescue")
	sim._untouchable = 0
	sim._hurt(999.0, sim.pos)
	check(sim.state == "dead", "rescue cannot fire twice")


func _echo() -> void:
	for goal in 3:
		var order: Dictionary = game.expeditions[3].approach.duplicate(true)
		order.merge({"goal":"caches","target":1,"pickup_exit":true, "chapter":0, "expedition":{"tier":3,"sector":1,"boss":"","danger":false}})
		var sim := Sim.new(game.scavenge,106900,"metalloid",3,"",false,order)
		sim.companion = game.make_machine("Li","Flint")
		var work = sim.fieldwork
		var fork = work.echo
		sim.enemies = [fork.titan]
		sim.pos = fork.stance
		sim.companion_at = sim.pos
		var taps := 0
		for i in 80:
			var at: Vector3 = sim.level.on_floor(fork.targets[(goal+1)%3 if i < 12 else goal],1.45)
			var eye := sim.eye_position()
			if i in [0,12]:
				check(fork.strike(work, sim, eye, eye.direction_to(at)).is_finite(), "clear sight to vein")
			sim.step(1.0/30.0, Vector2.ZERO)
			for event in sim.events:
				if event.type == "echo_tap": taps += 1
			if fork.decision >= 0:
				break
		check(fork.decision == goal and taps == 3, "change target before third tap")
		check(work.index == (2 if goal == 2 else 1), "root shortcut")
		check(work.steps[2].get("skip",false) == (goal == 0), "caller shortcut")
		check(work.steps[1].has("pursuit") == (goal != 1), "nest removal")


func _rear_guard() -> void:
	var order: Dictionary = game.expeditions[7].risk.duplicate(true)
	order.merge({"goal":"caches", "target":1, "pickup_exit":true, "chapter":0,
		"expedition":{"tier":7, "sector":2, "boss":"", "danger":true}})
	var sim := Sim.new(game.scavenge, 211938, "noble", 7, "", false, order)
	sim.fieldwork.complete(sim)
	sim.hp = 20.0
	sim.time = 38.0
	sim.fieldwork.complete(sim)
	check(sim.hp == 20.0 + game.scavenge.station_heal + 24.0, "rear guard leaves one medical kit")
	check(sim.dynamics.pulse_at == sim.time + 25.0, "decoy diverts the next stampede")
	check(sim.fieldwork.index == 2 and sim.fieldwork.active(), "transmitter still needs protection")


func _records() -> void:
	game.save.erase("expedition_records")
	check(game.adopt_save(game.save_text()) and game.route_record("n","risk").is_empty(), "load without records")
	var clear := {"state":"extracted","field_mission":"n-2","expedition":true, "record":{
		"route":"shelter","seconds":235.5,"challenge":false,"splits":[50,50,50,50,35.5]}}
	game.bank_scavenge(clear,"n")
	check(clear.new_best and game.Expedition.clock(235.5)=="3:56","first time rounded consistently")
	clear.record.seconds = 301.0
	clear.record.challenge = true
	clear.record.splits[4] = 101.0
	game.bank_scavenge(clear,"n")
	check(not clear.new_best and game.route_record("n","shelter").challenge,"slower optional clear")
	clear.record.route = "risk"
	game.bank_scavenge(clear,"n")
	clear.record.seconds = 40.0
	clear.state = "dead"
	game.bank_scavenge(clear,"n")
	check(game.adopt_save(game.save_text()),"records reload")
	var best: Dictionary = game.route_record("n","shelter")
	check(best.seconds==235.5 and best.splits[4]==35.5 and best.clears==2,"fastest splits survive replay")
	check(game.route_record("n","risk").seconds==301 and game.route_record("n","risk").clears==1,"death cannot set a record")
	check(game.cores()==1,"replaying both paths does not grant extra cores")


func _arena(tier: int) -> Sim:
	var order: Dictionary = game.expeditions[tier].climax.duplicate(true)
	order.merge({"goal":"caches", "target":1,"pickup_exit":true,"chapter":0,
		"expedition":{"tier":tier,"sector":3,"boss":"","danger":false}})
	var sim := Sim.new(game.scavenge, 413, "alkali",tier,"",false,order)
	sim.companion = game.make_machine("Li","Cinder")
	sim.pos = sim.fieldwork.passage.C
	sim.enemies.clear()
	sim.projectiles.clear()
	return sim


func _team() -> void:
	var sim := _arena(0)
	var team := sim.dynamics.teamwork
	var at := sim.pos + sim.forward()*2.0
	var mark := sim._spawn("brute",at,true)
	var point := sim.level.on_floor(at,sim.aim_height(mark))
	var trace := {"target":mark,"at":point,"surface":"creature"}
	sim.pistol_heat = 0.95
	sim.overheated = true
	sim.dash()
	check(team.charged_until==0 and sim.overheated,"empty dash has no reward")
	sim._hurt(6.0,sim.pos,true)
	check(team.charged_until==0 and sim.hp<sim.max_hp,"hazard bypasses dodge")
	sim._hurt(20.0,at)
	sim._hurt(20.0,at)
	check(not sim.overheated and sim.pistol_heat==0 and sim.events.filter(func(e):return e.type=="counter_ready").size()==1,"one counter per dodge")
	sim._fire_pistol({"at":point,"target":{},"surface":"wall"})
	check(team.charged_until>0,"a miss keeps the counter")
	mark.channeling = true
	sim._fire_pistol(trace)
	check(team.charged_until>0 and mark.hp==mark.max_hp,"no counter spent through a guardian shield")
	mark.channeling = false
	sim._fire_pistol(trace)
	check(team.charged_until==0 and sim.dynamics.tally.counters==1 and mark.hp<mark.max_hp,"counter spent once")
	sim._untouchable = 1.0
	sim.dash_time = 0.0
	team.dodge_paid = false
	sim._hurt(20.0,at)
	check(team.charged_until==0,"revive and grace do not grant a counter")
	var path := preload("res://scripts/scavenge/spit_path.gd")
	var slug := {"id":72,"pos":at,"launch":at,"launch_height":sim.eye_position().y-sim.level.floor_height(at)}
	sim.projectiles = [slug]
	var mid: Vector3 = path.point(slug,sim.level)
	path.intercept(sim, sim.eye_position().lerp(mid,0.5))
	check(sim.projectiles.size()==1,"pistol cannot pop a projectile beyond a wall or nearer enemy")
	path.intercept(sim,mid + (mid-sim.eye_position()))
	check(sim.projectiles.is_empty() and sim.bond.detonations.size()==1,"one intercepted projectile bursts")
	var links := {}
	for model in game.bonds.roster:
		sim = _arena(0)
		sim.support = game.make_machine(model,"Support")
		team = sim.dynamics.teamwork
		mark = sim._spawn("brute",sim.pos+Vector2.LEFT,true)
		var second := sim._spawn("skitter",sim.pos+Vector2.RIGHT,true)
		sim.hp = 50.0
		sim.attack_cooldown = 3.0
		team.mark(sim,mark)
		team.follow_up(sim,second,point)
		check(team.active(sim),"shooting an unmarked enemy keeps the mark")
		team.follow_up(sim,mark,point)
		team.mark(sim,second)
		check(not team.active(sim) and sim.dynamics.tally.links==1,"one support payoff per window")
		links[team.EFFECTS[sim.support.type]] = true
		match model:
			"Li": check(sim.bond.detonations.size()==1,"Cinderkit burst")
			"Ca":
				sim._hurt(10,sim.pos)
				sim._hurt(10,sim.pos)
				check(sim.hp==38,"Chalkshell absorbs one blow")
			"Ne": check(second.stagger>1.5,"Lanternray stun")
			"Cu": check(second.hp<second.max_hp,"Coppercoil extra hit")
			"Cl": check(sim.hp==62,"Mireling heal")
			"Nt": check(mark.hp<mark.max_hp,"Needletail finisher")
			"Ge": check(sim.attack_cooldown==0,"Echohare recharge")
			"Pu":
				team.tick(sim)
				check(sim.bond.detonations.is_empty(),"Fissioncub fuse")
				sim.time=2.0
				team.tick(sim)
				team.tick(sim)
				check(sim.bond.detonations.size()==1,"Fissioncub delayed blast once")
		sim.time=10.0
		team.mark(sim,mark)
		sim.time=14.0
		team.follow_up(sim,mark,point)
		check(sim.dynamics.tally.links==1,"expired support mark")
	check(links.size()==8,"unique support effects")


func _field_actions() -> void:
	var sim := _arena(0)
	var song = sim.fieldwork.passage
	song.started = true
	sim.pos = song.parts[3].at
	song.tick(sim,0.1)
	song.elapsed = 5.0
	for i in 5:
		song.tick(sim,0.0)
	var key: int = song.target
	check(key>=0 and song.phrase.size()==3,"readable musical prompt")
	song.strike(sim,(key+1)%3)
	check(song.faults==1 and song.cursor==0,"wrong note is recoverable")
	song.strike(sim,key)
	check(song.cursor==1,"correct note after miss")
	var start := sim.eye_position()
	var center: Vector3 = song.point(sim.level,key)
	var ray := start.direction_to(center)
	var wall := {"at":start.lerp(center,0.4),"target":{}}
	check(not song.trace(sim.level,start,ray,wall).has("contact"),"no musical hits through cover")
	check(song.trace(sim.level,start,ray,{"at":center+ray*5}).get("contact")==key,"open shot intersects visible chime")
	sim = _arena(7)
	var pods = sim.fieldwork.passage
	sim.pos = pods.parts[0].at
	pods.tick(sim,0.03)
	pods.tick(sim,1.2)
	pods.tick(sim,3.5)
	check(pods.down and pods.count==0,"missed shard grounds pod")
	sim.pos=pods.parts[0].at
	pods.tick(sim,4.1)
	check(not pods.down and pods.count==0 and pods.crossing,"companion gets the pod moving again")
	var boss: Dictionary = sim._spawn("titan",sim.pos+Vector2.UP*6.0,true)
	boss.guardian=true
	sim.dynamics.leader=boss
	sim.dynamics.phase=1
	sim._damage(boss,1000000.0,true)
	check(is_equal_approx(boss.hp,0.66*boss.max_hp),"an oversized hit cannot skip the first guard break")
	sim.dynamics.counter = sim.dynamics.BossCounter.new("The Conductor",2)
	sim._damage(boss,1000000.0,true)
	check(is_equal_approx(boss.hp,0.66*boss.max_hp),"an active guard break blocks further damage")
	# A long chase before the phase change used to put the far note outside
	# the maximum wave radius. Test the guarded phase from the side passage.
	boss.pos = sim.pos + Vector2(0,32)
	var chord := sim.dynamics.counter
	chord.begin(sim,2)
	for frame in 300:
		chord.tick(sim, 1.0 / 30)
		if chord.target>=0:
			break
	check(chord.target>=0,"a distant pulse always opens the note")
	_return_paths()


func _return_paths() -> void:
	for tier in [0,1,2,4,5,6]:
		var sim := _arena(tier)
		sim.pos = sim.exit_pos()
		var trip := Sim.CoreRun.new("return",tier)
		trip.depart(sim)
		sim.returning = trip
		check(trip.route.size()>3 and trip.pickup != sim.pos,"landing is a reachable destination")
		match tier:
			0:
				sim.pos = trip.parts[0].at + Vector2(13,0)
				var start: Vector2 = trip.parts[0].at
				trip.carry(sim,1.0)
				check(start==trip.parts[0].at,"the guide waits for the pilot")
			1:
				trip.pursued.hp=0
				sim.pos=trip.pursued.pos+Vector2(6,0)
				trip.carry(sim,0.1)
				trip.carry(sim,6.0)
				check(trip.count==0 and trip.parts[1].show,"a missed speed bonus does not lose the case")
				sim.pos=trip.pursued.pos
				trip.carry(sim,0.1)
				check(trip.count==1 and trip.prize==0,"late case recovered without extra cells")
			2:
				trip.carry(sim,0.01)
				trip.strike(sim,1)
				check(trip.count==0,"future vents cannot be skipped")
				trip.strike(sim,0)
				check(trip.count==1 and trip.prize==0,"ranged cooling is safe")
				sim.pos=trip.parts[1].at
				sim.dash()
				trip.carry(sim,0.01)
				check(trip.count==2 and trip.prize==15,"dash cooling earns a bonus")
			4:
				sim.pos=trip.parts[3].at
				for frame in 900:
					trip.carry(sim,1.0/30)
					if trip.count>0:
						break
				check(trip.count==1 and trip.prize==0,"the herd can cross without shooting")
			5:
				trip.strike(sim,1)
				trip.strike(sim,1)
				check(trip.pursued.shield==0.0 and sim.bond.detonations.size()==1,"jammer removes the shield once")
			6:
				trip.carry(sim,0.25)
				var earned := trip.grip
				sim.pos=trip.parts[0].at + Vector2(18,0)
				var where: Vector2 = trip.parts[0].at
				trip.carry(sim,1.0)
				check(earned>0 and trip.grip==earned and trip.parts[0].at==where and not trip.parts[2].show,"drone waits and preserves charge")
				sim.pos=where
				trip.carry(sim,0.15)
				check(trip.parts[2].show and trip.grip>earned,"drone reconnects")
