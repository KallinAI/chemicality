extends "res://scripts/scavenge/crossing.gd"
## The transmitter hands over the core. Extraction now moves to a reachable
## landing site, favouring rooms the pilot bypassed on the way in.
const NAMES := ["THE CALLER","LOST CARGO","COLD RELAYS","AFTERSHOCK",
	"THE MIGRATION","SILENCE THE PACK","FINAL APPROACH","CLEAR FOR LIFT"]
const MESSAGES := [
	"MARA  /  The caller knows a way out. Stay close. It waits when it can’t see you.",
	"KESTREL  /  The pack made off with the case. Track the three brass tags.",
	"MARA  /  Dash through the vents for cells, or shoot them to cool the core from here.",
	"MARA  /  The beacon is drawing Titans. Hit the red crystals to turn a charge against them.",
	"MARA  /  The calves remember you. Hit the bells to send them charging through the pack.",
	"KESTREL  /  Those callers are jamming us. Shoot the red nodes above them.",
	"KESTREL  /  Get under the drone and keep that cable charged. I’ll guide you through the storm.",
	"MARA  /  Keep the ramp clear. Shoot the falling shards to feed the engines."
]
var tier := 0
var risk := false
var route := PackedVector2Array()
var pickup := Vector2.ZERO
var path_cursor := 0
var stops := PackedInt32Array()
var prize := 0
var pursued := {}
var grip := 0.0
var next_push := 0.0
var ignition := 0.0
var launched := false
var alert := false
var unbroken := true
var spawn_cycle := 0
var splinter := -1
var deadline := 0.0
var patrol := 0.0
var herd_path := PackedInt32Array()
var ride := 0


func _course(sim) -> void:
	var level = sim.level
	var costs: PackedInt32Array = level.distances(level.exit)
	var end: Vector2i = level.start
	var high := -INF
	for room: Rect2i in level.rooms:
		var center := room.get_center()
		var hops: int = costs[level._index(center)]
		if hops < 7 or not level.footprint_open(level.center_of(center),0.65):
			continue
		var score := -absf(hops*level.cell_size - (124.0 if risk else 100.0))
		if not sim.dynamics.visited.has(center):
			score += 42.0
		if center == level.start:
			score -= 24.0
		if score>high:
			high = score
			end = center
	var cell := end
	route.append(level.center_of(end))
	for step in maxi(0,costs[level._index(end)]):
		var next: Vector2 = level.downhill(cell,costs)
		cell = level.cell_at(next)
		route.append(next)
	route.reverse()
	pickup = route[-1]
	for i in 3:
		stops.append(clampi(roundi((i+1)*(route.size()-1)/4.0),0,route.size()-1))


func depart(sim) -> void:
	started = true
	tier = sim.dynamics.tier
	risk = sim.mission.expedition.get("route","")=="risk"
	caption = NAMES[tier]
	_course(sim)
	goal = pickup
	sim.hp = minf(sim.max_hp,sim.hp+(12.0 if risk else 30.0))
	sim.events.append({"type":"return_call","text":MESSAGES[tier]})
	sim.dynamics.remaining = maxf(sim.dynamics.remaining,32.0)
	match tier:
		0:
			ride = add("calf",route[mini(2,route.size()-1)],1.2,0.0,"FOLLOW")
			path_cursor = mini(3,route.size()-1)
			for i in 3:
				add("pool",route[stops[i]],0.04)
			goal = parts[ride].at
		4:
			for i in 3:
				var start := mini(2-i,stops[0]-1)
				add("calf",route[maxi(0,start)],1.2,0.0)
				herd_path.append(maxi(1,start+1))
			for index in stops:
				add("bell",route[index],2.7,0.0,"CALL")
			goal = parts[3].at
		1,5:
			add("tag",goal,2.85,0.0,"CALLER" if tier==5 else "CARRIER")
			if tier==1:
				add("egg",goal,0.82,0.0,"CASE")
			else:
				add("note",goal,2.5,0.72,"JAMMER")
				add("tether",goal,1.65)
				parts[2].end = sim.level.on_floor(goal,2.5)
			_release_runner(sim)
		2:
			for i in 3:
				var index := stops[i]
				add("vent",route[index],1.25,0.8 if i==0 else 0.0,"VENT")
				parts[i].heading = route[maxi(0,index-1)].direction_to(route[mini(route.size()-1,index+1)])
			goal = parts[0].at
			next_push = 7.0
		6:
			# A moving survey drone trails a cable to the pilot while in range.
			add("drone",route[0],3.25,0,"LINK")
			add("pool",route[0],0.04)
			add("tether",route[0],3.22)
			parts[2].end = sim.eye_position()
			goal = route[0]
			path_cursor = 1
			next_push = 3.5
		3,7:
			# One firing position on each side of the landing pad, verified against the rock.
			for i in 3:
				var at := pickup
				for j in 12:
					var v := Vector2.from_angle((i*4+j)*TAU/12.0)
					var test := pickup + v*(5.2-j*0.25)
					if sim.level.footprint_open(test,0.4) and sim.level.line_of_sight(pickup,test):
						at = test
						break
				add("spire" if tier==3 else "meteor",at,1.6,0.84)
				parts[-1].show = tier==3
			add("eye",pickup,0.06,0,"LIFT")
	add("dock",pickup,0.05,0,"LANDING")
	parts[-1].lit = true
	ambush(sim)


func ambush(sim) -> void:
	var here: Vector2 = sim.pos
	var packs := [["crawler","skitter"],["skitter","skitter","crawler"],["brute","crawler"],["skitter","crawler","crawler"]]
	var pack: Array = packs[(tier+spawn_cycle)%4].duplicate()
	if tier>2 and spawn_cycle%2==1:
		pack.append("shardwing")
	if risk:
		pack.append("skitter" if tier<4 else "crawler")
	sim.send_field_wave(pack,here,-5,spawn_cycle)
	spawn_cycle+=1


func _earn(sim, bonus: int) -> void:
	count+=1
	prize += bonus
	sim.hp = minf(sim.max_hp,sim.hp + (5.0 if risk else 10.0))
	if bonus>0:
		announce(sim,"Core stable   /   +%d cells" % bonus)
	if count<total or tier>0:
		ambush(sim)
	if count>=total:
		goal = pickup
		target = -1
		dash = false


func _follow_home(sim,dt: float) -> void:
	var leader := parts[ride]
	var dist: float = sim.pos.distance_to(leader.at)
	order = "Follow the caller home   ·   %d / 3" % count
	detail = "Stay within 10 m of the caller"
	goal = leader.at
	if count < total and (dist>10.5 or (dist>5.5 and not sim.level.line_of_sight(leader.at,sim.pos))):
		detail = "The caller is waiting"
		return
	if count < total and path_cursor > stops[count]:
		var station := 1+count
		goal = parts[station].at
		parts[station].lit = true
		leader.tag = "LISTENING"
		if sim.pos.distance_to(goal)<3.3:
			grip += dt
			if sim.firing:
				unbroken = false
		order = "Guard the caller in the pool    ·    %d%%" % mini(100,int(grip*25.0))
		detail = "Hold fire in the pool for +12 cells" if unbroken else "Stay in the ring until the caller finds the trail"
		if grip >= 4.0:
			parts[station].safe = true
			parts[station].lit = false
			note(sim,station,count)
			_earn(sim,12 if unbroken else 0)
			grip = 0.0
			unbroken = true
			leader.tag = "FOLLOW"
		return
	var point_at := route[path_cursor]
	if point_at.distance_to(leader.at)>0.05:
		leader.heading = leader.at.direction_to(point_at)
	leader.at = leader.at.move_toward(point_at,3.6*dt)
	if leader.at==point_at:
		path_cursor = mini(route.size()-1,path_cursor+1)
	goal = route[mini(route.size()-1,path_cursor+2)]


func _migration(sim,dt: float) -> void:
	# The pilot clears the route. Bells release the herd early, or the pilot can
	# walk to a bell to call the calves without firing a shot.
	var leg := mini(2,count)
	var bell := parts[3+leg]
	goal = bell.at
	if count<total and not bell.safe:
		target = 3+leg
		bell.lit = true
		bell.radius = 0.96
		order = "Lead the herd to the next bell   ·   %d / 3" % count
		detail = "Shoot the bell to start a stampede, or walk up to it"
		if sim.pos.distance_to(goal) < 3.0:
			_call_herd(sim,false)
	var arrivals := 0
	# Wait in a line at the bell so all three animals keep their own footing.
	var front := stops[leg] if count<total else route.size()-1
	for i in 3:
		var finish := maxi(1,front-i)
		var calf := parts[i]
		var cursor := herd_path[i]
		if cursor>finish:
			arrivals += 1
			continue
		if i>0 and cursor>=herd_path[i-1]:
			continue
		if not bell.safe and cursor>=maxi(1,finish-4):
			continue
		var next := route[cursor]
		if calf.at.distance_to(next)>0.01:
			calf.heading = calf.at.direction_to(next)
		var pace := (8.5 if bell.safe else 4.2) - i*0.33
		calf.at = calf.at.move_toward(next,pace*dt)
		if calf.at==next:
			herd_path[i] += 1
		if bell.get("rush",false):
			for enemy in sim.enemies.duplicate():
				if enemy.guardian or enemy.get("herd_hit",-1)==leg or enemy.pos.distance_to(calf.at)>2.1:
					continue
				enemy.herd_hit = leg
				enemy.stagger = 1.6
				sim.bond.extra_hit(sim,enemy,70.0,sim.Strike.DIRECTED,sim.level.on_floor(calf.at,0.85))
	if count<total and bell.safe:
		order = "Rally at the bell   ·   %d / 3 calves" % arrivals
		detail = "Meet the herd at the glowing bell"
		if arrivals==3 and sim.pos.distance_to(goal)<4.0:
			bell.lit = false
			bell.tag = ""
			_earn(sim,12 if bell.get("rush", false) else 0)


func _call_herd(sim, shot: bool) -> void:
	var bell := parts[3+count]
	if bell.safe:
		return
	bell.safe = true
	bell.rush = shot
	bell.tag = "RALLY"
	bell.radius = 0.0
	target = -1
	note(sim,3+count,count)
	if shot:
		announce(sim,"Stampede   /   Draw enemies into the herd")


func _tow(sim,dt: float) -> void:
	var drone := parts[0]
	var delta: float = sim.pos.distance_to(drone.at)
	var linked: bool = delta<=3.3 and sim.level.line_of_sight(sim.pos,drone.at)
	parts[2].show = linked
	parts[2].end = sim.level.on_floor(sim.pos-sim.forward()*0.22,1.15)
	if linked:
		grip += dt
	if delta<8.5 and path_cursor<route.size():
		if drone.at.distance_to(route[path_cursor])>0.05:
			drone.heading = drone.at.direction_to(route[path_cursor])
		drone.at = drone.at.move_toward(route[path_cursor],dt*(4.5 if risk else 3.9))
		if drone.at==route[path_cursor]:
			path_cursor += 1
	parts[2].at = drone.at
	parts[1].at = drone.at
	parts[1].lit = true
	goal = drone.at
	drone.tag = "LINKED" if linked else "REJOIN"
	var needed := 5.5
	order = "Charge the tow cable   ·   %d / 3   ·   %d%%" % [count,mini(100,int(100*grip/needed))]
	detail = "Stay inside the moving ring   ·   Dodge lightning"
	if elapsed >= next_push:
		next_push = elapsed + (4.8 if risk else 5.8)
		sim.dynamics.mark(sim,sim.pos,3.2,1.7,10.0,"bolt")
		sim.dynamics.mark(sim,route[mini(route.size()-1,path_cursor+2)],2.3,2.2,7.0,"bolt")
	if grip>=needed:
		_earn(sim,12 if sim.dynamics.remaining>0 else 0)
		sim.dynamics.remaining += 5.0
		grip = 0.0
		if count==total:
			for i in 3:
				parts[i].show = false


func _release_runner(sim) -> void:
	var at := route[stops[count]]
	var species: String = (["skitter","crawler","brute"] if tier==1 else ["shardwing","brute","shardwing"])[count]
	pursued = sim._spawn(species,at,true)
	pursued.hp *= 2.1
	pursued.max_hp = pursued.hp
	pursued.shield += 48.0 if tier==1 else 85.0
	pursued.max_shield = pursued.shield
	pursued.speed *= 0.68
	parts[0].show = true
	parts[1].show = tier==5
	if tier==5:
		parts[2].show = true
		parts[1].at = at
		parts[1].lit = true
		parts[2].at = at
		parts[2].end = point(sim.level,1)
		next_push = elapsed+6.0
		alert = false
	goal = at
	parts[0].at = at
	parts[0].lit = true


func _hunt(sim) -> void:
	order = ("Recover stolen cases" if tier==1 else "Silence the pack callers") + "   ·   %d / 3" % count
	goal = pursued.pos
	parts[0].at = goal
	parts[0].y = sim.aim_height(pursued)+0.95
	if pursued.hp <= 0.0:
		parts[0].show = false
		target = -1
		if tier==1:
			if not parts[1].show:
				parts[1].show = true
				parts[1].at = goal
				parts[1].lit = true
				deadline = elapsed+5.0
			detail = "Grab the case   ·   %.1fs for +12 cells" % (deadline-elapsed) if elapsed<deadline else "Collect the gold case"
			if sim.pos.distance_to(goal)>2.25 or not sim.level.line_of_sight(sim.pos,goal):
				return
		else:
			parts[2].show = false
		parts[1].show = false
		note(sim,0,count)
		var bonus: bool = elapsed<=deadline if tier==1 else not alert
		_earn(sim,12 if bonus else 0)
		if count<total:
			_release_runner(sim)
		return
	if tier==1:
		detail = "Down the carrier and retrieve the case"
		return
	var jammer := parts[1]
	jammer.at = pursued.pos
	jammer.y = sim.aim_height(pursued)+1.95 + 0.28*sin(3.0*elapsed)
	parts[2].at = goal
	parts[2].y = sim.aim_height(pursued)
	parts[2].end = point(sim.level,1)
	target = 1 if jammer.show else -1
	detail = "Shoot the jammer above the caller to drop its shield" if jammer.show else "Jammer broken   /   Finish the caller"
	if jammer.show and elapsed>=next_push and sim.pos.distance_to(goal)<16.0:
		alert = true
		next_push = elapsed+6.5
		sim.dynamics.mark(sim,sim.pos,2.9,1.7,8.0,"bolt")
		pursued.shield = minf(pursued.max_shield,pursued.shield+25.0)


func _cool(sim) -> void:
	parts[count].radius = 0.8
	goal = parts[count].at
	target = count
	dash = true
	parts[count].lit = true
	order = "Stabilise the core    ·    %d / 3" % count
	detail = "Dash through for +15 cells, or shoot to vent safely"
	if elapsed>=next_push:
		next_push = elapsed+7.0
		sim.dynamics.mark(sim,sim.pos,2.8,1.65,9.0,"bolt")
	if sim.dash_time>0.0 and crossed(sim,goal,1.65):
		_close_vent(sim,15)


func _close_vent(sim,bonus: int) -> void:
	note(sim,count,count)
	parts[count].show = false
	sim.dash_ready = 0.0
	sim.dynamics.remaining += 7.0
	_earn(sim,bonus)


func _lift(sim,dt: float) -> void:
	goal = pickup
	var near: bool = sim.pos.distance_to(pickup)<4.2
	if not launched:
		order = "Bring the core to the landing site"
		detail = "Stay in the ring to power the ship"
		if not near:
			return
		launched = true
		next_push = 0.0
		deadline = 1.6
	if near:
		ignition += dt
	var required := 28.0 if tier==3 else 36.0
	var percent := int(100*minf(1,ignition/required))
	count = mini(2,int(float(percent)*0.03))
	order = "Power the ship   ·   %d%%" % percent if near else "Return to the landing ring   ·   %d%%" % percent
	detail = "Shoot a crystal to pull a Titan off the pad" if tier==3 else "Shoot incoming shards for +4 s of launch power"
	if elapsed >= next_push:
		ambush(sim)
		next_push = elapsed+9.5
		if tier==3:
			var spot = sim._reinforce_spot([5,18])
			if spot!=null:
				sim._spawn("titan",spot,true)
	if tier==7:
		if splinter<0 and elapsed>=deadline:
			splinter = (pulses_fired() + 1)%3
			deadline = elapsed+4.4
			parts[splinter].show = true
			parts[splinter].lit = true
			target = splinter
		if splinter>=0:
			var shard := parts[splinter]
			var left := maxf(0.0,deadline-elapsed)
			shard.y = 0.4 + left*1.75
			shard.tag = "%.1f s" % left
			if left<=0.0:
				sim.dynamics.mark(sim,pickup,4.4,1.25,12.0,"bolt")
				_fall()
	if ignition>=required:
		count = total
		target = -1
		sim.events.append({"type":"field_tip","text":"Ramp clear!"})


func pulses_fired() -> int:
	return int(elapsed*0.83)


func _fall() -> void:
	parts[splinter].show = false
	deadline = elapsed+2.7
	splinter = -1
	target = -1


func strike(sim, i: int) -> void:
	if count>=total:
		return
	if tier==4 and i==3+count:
		_call_herd(sim,true)
	elif tier==5 and i==1 and parts[1].show:
		parts[1].show = false
		parts[2].show = false
		target = -1
		pursued.shield = 0.0
		pursued.stagger = 1.5
		pursued.windup = 0.0
		note(sim,i,count)
		sim.bond.detonations.append([pursued.pos,3.6,25.0,sim.Strike.PISTOL])
	elif tier==2 and i==count:
		_close_vent(sim,0)
	elif tier==3 and i<3 and sim.time>=patrol:
		patrol = sim.time+2.5
		sim.dynamics.lure(sim,parts[i].at)
		note(sim,i,i)
	elif tier==7 and i==splinter:
		note(sim,i,i)
		ignition += 4.0
		prize += 8
		_fall()


func carry(sim,dt: float) -> void:
	elapsed += dt
	for p in parts:
		p.flash = maxf(0.0,p.flash-dt)
	if count<total:
		match tier:
			0: _follow_home(sim,dt)
			4: _migration(sim,dt)
			1,5: _hunt(sim)
			2: _cool(sim)
			6: _tow(sim,dt)
			3,7: _lift(sim,dt)
	elif tier==0:
		_follow_home(sim,dt)
	elif tier==4:
		_migration(sim,dt)
	if count>=total:
		goal = pickup
		order = "Board with the core"
		detail = "Reach the landing light   ·   +%d cells earned" % prize
		if sim.pos.distance_to(pickup)<3.6 and sim.level.line_of_sight(sim.pos,pickup):
			sim.cells += prize
			sim.state = "extracted"
			done = true
