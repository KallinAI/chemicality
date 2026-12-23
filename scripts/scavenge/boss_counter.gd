extends "res://scripts/scavenge/crossing.gd"
## The two breaks between thirds of a guardian's health are playable attacks.
## The guardian is committed to its attack until the player counters it.
var phase := 0
var slot := 0
var deadline := 0.0
var moving := false
var start := Vector2.ZERO
var hit := false
var last_pulse := 0.0
var wave_contact := false
var arc := 0.0
var tether := 0
var resonating := false
var eye := Vector2.ZERO
var load := 0.0
var next_spawn := 0.0
var at_risk := false
const PITS := [Vector2(11,-6),Vector2(-11,-5),Vector2(7,11)]
const CHORD := [Vector2(-12,4),Vector2(11,-5),Vector2(-9,-11),Vector2(8,10)]


func begin(sim, number: int) -> void:
	var boss: Dictionary = sim.dynamics.leader
	phase = number
	started = true
	boss.mission_reserve = true
	boss.channeling = true
	boss.charge_state = ""
	boss.windup = 0.0
	boss.slamming = false
	boss.rush_time = 0.0
	boss.spit_lane = null
	boss.erase("swing_dir")
	boss.erase("lure")
	caption = "BREAK THE GUARD"
	match kind:
		"Brood Matron":
			total = phase + 1
			for i in total:
				var at := C + Vector2.from_angle(i*TAU/total + phase*0.42)*14.0
				add("bud",at,2.15,1.0,"FEEDING")
				parts[i].charges = 2
				parts[i].hatch = 7.5+i*3.3
				parts[i].lit = true
			for i in total:
				add("tether",parts[i].at,2.15)
		"Faultbreaker":
			total = phase-1
			for i in total:
				add("pit",C+PITS[phase-2+i],0.1,0.0,"BAIT")
			add("line",C,0.12)
			parts[-1].show = false
			start = boss.pos
			deadline = 0.0
		"Stormcaller":
			total = phase
			eye = C+CHORD[phase-2]
			add("eye",eye,0.06,0,"GROUND")
			add("tether",eye,0.25)
			add("wave",eye,0.12)
			next_spawn = 4.75
		"The Conductor":
			total = phase+1
			for i in total:
				add("note",C+CHORD[i],2.0,0.9,"")
			add("wave",C,0.13)
			last_pulse = 0.0
			arc = 0.0
	tick(sim,0.0)


func tick(sim,dt: float) -> void:
	if done:
		return
	elapsed += dt
	for p in parts:
		p.flash = maxf(0.0,p.flash-dt)
	var boss: Dictionary = sim.dynamics.leader
	match kind:
		"Brood Matron":
			_feeding(sim,boss)
		"Faultbreaker":
			_plates(sim,boss,dt)
		"Stormcaller":
			_lightning(sim,boss,dt)
		"The Conductor":
			_chord(sim,boss,dt)


func _feeding(sim, boss: Dictionary) -> void:
	var best := INF
	for i in total:
		var egg := parts[i]
		var beam := parts[total+i]
		beam.show = egg.show
		if not egg.show:
			continue
		beam.end = sim.level.on_floor(boss.pos,sim.aim_height(boss))
		if elapsed >= egg.hatch:
			egg.hatch += 12.0
			faults += 1
			flank(sim, ["crawler","skitter"])
			note(sim,i,-1)
		var d: float = sim.pos.distance_to(egg.at)
		egg.lit = d <= 7.5
		egg.radius = 1.0 if egg.lit else 0.0
		egg.tag = ("HIT  ×%d" % egg.charges if egg.lit else "CLOSED") + "   %ds" % ceili(egg.hatch-elapsed)
		if d < best:
			best = d
			target = i
	goal = parts[target].at
	if not parts[target].lit:
		target = -1
	order = "Sever the Matron’s feeding pods   ·   %d / %d" % [count,total]
	detail = "Enter a pod’s ring to open it   ·   The pods hatch reinforcements" if target<0 else "Shoot the open pod   ·   %d / 2" % (2-parts[target].charges)


func _plates(sim, boss: Dictionary, dt: float) -> void:
	var p := parts[count]
	var path := parts[-1]
	goal = p.at
	if not moving:
		order = "Bait a charge from the glowing fault   ·   %d / %d" % [count,total]
		detail = "Stand inside the ring until the red lane appears"
		p.lit = true
		if sim.pos.distance_to(goal)>2.55:
			return
		start = boss.pos
		if start.distance_to(goal)<7.0 and sim._clear_path(start,C,0.72):
			boss.pos = start.move_toward(C,dt*6.2)
			detail = "Stay in the ring while Faultbreaker backs up"
			return
		moving = true
		deadline = elapsed+1.8
		if start.distance_to(goal)<7.0 or not sim._clear_path(start,goal,0.72):
			start = C
			boss.pos = start
			sim.events.append({"type":"resonate","at":start})
		path.show = true
		path.at = start
		path.scale = start.distance_to(goal)
		path.heading = start.direction_to(goal)
		boss.charge_dir = path.heading
		hit = false
	var off: Vector2 = start.direction_to(p.at).orthogonal()
	goal = Vector2(p.at) + off*5.2
	order = "Dodge sideways   ·   The charge is locked"
	detail = "Make Faultbreaker hit the fault"
	if elapsed < deadline:
		return
	if not boss.get("running_fault",false):
		boss.running_fault = true
		sim.events.append({"type":"charge","id":boss.id})
	var before: Vector2 = boss.pos
	boss.pos = before.move_toward(p.at, dt*18.0)
	if not hit and Geometry2D.get_closest_point_to_segment(sim.pos,before,boss.pos).distance_to(sim.pos)<1.65:
		hit = true
		sim._hurt(18.0,boss.pos)
		if not sim.dodging():
			faults += 1
	sim.dynamics.trample(sim,boss)
	if boss.pos.distance_to(p.at)<0.12:
		moving = false
		boss.running_fault = false
		p.show = false
		path.show = false
		sim.events.append({"type":"crash","at":boss.pos,"id":boss.id})
		credit(sim,count)


func _lightning(sim,boss: Dictionary,dt: float) -> void:
	var shelter := parts[0]
	goal = shelter.at
	var sheltered: bool = sim.pos.distance_to(goal)<=3.35
	parts[1].end = sim.level.on_floor(boss.pos,sim.aim_height(boss))
	parts[1].show = sheltered
	parts[2].scale = maxf(0.1,(next_spawn-elapsed)*3.2)
	parts[2].show = not sheltered
	load = minf(2.0,load+dt) if sheltered else maxf(0.0,load-dt*0.35)
	order = "Ground lightning in the blue eye    ·    %d / %d" % [count,total]
	detail = "Hold the eye   %d%%   ·   Strike in %.1f s" % [int(load*50),maxf(0,next_spawn-elapsed)]
	if elapsed >= next_spawn:
		next_spawn = elapsed+5.5
		if not sheltered:
			sim._hurt(7.0,goal)
			if not sim.dodging():
				faults += 1
				sim.events.append({"type":"field_tip","text":"Storm strike   /   Reach the blue ring"})
	if load>=2.0:
		load = 0.0
		credit(sim,0)
		if not done:
			shelter.at = C+CHORD[(count+phase-2)%4]
			parts[1].at = shelter.at
			parts[2].at = shelter.at
			next_spawn = elapsed+6.75
			flank(sim,["skitter","crawler"])


func _chord(sim,boss: Dictionary,dt: float) -> void:
	var wave := parts[-1]
	var origin: Vector2 = boss.pos
	if elapsed >= last_pulse:
		# Even if a pilot kites the boss deep into a side gallery, the expanding
		# pulse must reach the farthest note before the next one starts.
		last_pulse = elapsed + maxf(5.8,(origin.distance_to(C)+18.0)/5.8)
		wave_contact = false
		arc = 0.0
		wave.at = origin
	if wave_contact and arc == 0.0:
		wave.show = false
		target = -1
		order = "Dodge the echo"
		detail = "Get clear of the marked ground"
		return
	var distance: float = sim.pos.distance_to(wave.at)
	var previous := arc
	arc += dt*5.8
	wave.show = arc < maxf(28.0,origin.distance_to(C)+17.0)
	wave.scale = maxf(0.12,arc)
	if not wave_contact and distance >= previous-0.48 and distance<=arc+0.48 and wave.show:
		wave_contact = true
		sim._hurt(8.0,origin)
		if not sim.dodging():
			faults += 1
	# A pulse unlocks just one note. Reaching it late never relocks it.
	var current := (count + phase - 2)%total
	if not resonating and arc >= wave.at.distance_to(parts[current].at):
		resonating = true
		note(sim,current,count%3)
	target = current if resonating else -1
	for i in total:
		var p := parts[i]
		p.lit = current==i
		p.tag = ("BREAK   ×%d" % (3-tether) if resonating else "CHARGING") if p.lit else ""
		p.radius = 0.94 if i==target else 0.0
		p.at = C + CHORD[i] + Vector2.from_angle(i+elapsed*1.7)*1.9
		p.y = 2.3+0.9*sin(elapsed*1.6+i)
	goal = parts[current].at
	order = "Break the red notes    ·    %d / %d" % [count,total]
	detail = "Shoot the note, then dodge its echo" if resonating else "Dash through the pulse   ·   It opens the next note"


func strike(sim,i: int) -> void:
	if kind=="Brood Matron" and i<total and parts[i].lit and parts[i].show:
		parts[i].charges -= 1
		note(sim,i,1)
		if parts[i].charges<=0:
			parts[i].show = false
			parts[i+total].show = false
			credit(sim,i)
	elif kind=="The Conductor" and i==target:
		note(sim,i,count%3)
		tether += 1
		if tether>=3:
			parts[i].show = false
			tether = 0
			resonating = false
			last_pulse = elapsed + 0.65
			arc = 0.0
			wave_contact = true
			sim.dynamics.mark(sim,sim.pos,3.7,1.6,11.0,"bolt")
			credit(sim,i)


func release(sim) -> void:
	var boss: Dictionary = sim.dynamics.leader
	boss.mission_reserve = false
	boss.channeling = false
	boss.stagger = 2.65
	boss.charge_ready = 2.8
	sim.events.append({"type":"field_tip","text":"Guard down   /   Hit the crest!"})
	sim.events.append({"type":"resonate","at":boss.pos})
