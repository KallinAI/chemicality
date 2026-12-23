extends "res://scripts/scavenge/crossing.gd"
## A timid animal trusts a quiet pilot. The player can gather a group or
## deliver one at a time. Losing sight of one never erases earned trust.
const STRAYS := [Vector2(-12,8),Vector2(14,5),Vector2(-9,-10)]
const HOME := C + Vector2(4,-11)
var startled := [false,false,false]
var trust := [0.0,0.0,0.0]
var wary := [0.0,0.0,0.0]
var trail := PackedVector2Array()
var next_warning := 0.0


func prepare() -> void:
	caption = "HOMECOMING"
	for i in 3:
		add("calf",C+STRAYS[i],1.4,0,"LOST")
		parts[i].heading = STRAYS[i].normalized()
	# The player stands at the pool centre. Leave that spot open, even with
	# the camera directly behind a group of returning calves.
	add("mother",HOME+Vector2(0,-4.8),2.1,0,"HERD")
	parts[3].heading = Vector2.DOWN
	add("pool",HOME,0.04)
	parts[4].lit = true


func activate(sim) -> void:
	trail.append(sim.pos)
	flank(sim,["crawler","skitter"])


func tick(sim,dt: float) -> void:
	if trail[-1].distance_to(sim.pos)>0.4:
		trail.append(sim.pos)
		if trail.size()>24:
			trail.remove_at(0)
	var near := INF
	var lost := -1
	var lagging := -1
	var herd := 0
	quiet = false
	for i in 3:
		var p := parts[i]
		if p.safe:
			var berth := HOME + Vector2(2.1*(i-1),-2.35)
			p.at = p.at.move_toward(berth,3.5*dt)
			p.heading = p.at.direction_to(parts[3].at)
			continue
		var d: float = p.at.distance_to(sim.pos)
		var moving := Vector2.ZERO
		wary[i] = maxf(0.0,wary[i]-dt)
		if trust[i] < 1.0:
			if d < near:
				near = d
				lost = i
			if d < 5.0:
				quiet = true
				if sim.firing and wary[i]<=0.0:
					wary[i] = 1.6
					startled[i] = true
					trust[i] = 0.0
					faults += 1
					if elapsed > next_warning:
						announce(sim,"The calf startled   /   Let go of fire")
						next_warning = elapsed+3.5
				if wary[i]>0.0:
					if d<2.8 and p.at.distance_to(C)<17.0:
						moving = sim.pos.direction_to(p.at)*2.8
				elif d<=3.8:
					trust[i] = minf(1.0, trust[i]+dt*0.72)
					p.heading = p.at.direction_to(sim.pos)
					if trust[i]>=1.0:
						note(sim,i,i)
						if not startled[i]:
							sim.dynamics._count("trust")
						flank(sim,["skitter","crawler"] if i<2 else ["shardwing","skitter"])
			p.tag = "SCARED" if wary[i]>0.0 else ("TRUST  %d%%" % int(100*trust[i]) if d<5.0 else "LOST")
		else:
			herd += 1
			p.tag = "FOLLOWING"
			var destination := trail[maxi(0,trail.size()-4-i*2)]
			if d>13.0:
				lagging = i
				p.tag = "WAITING"
			else:
				if sim.pos.distance_to(HOME)<5:
					destination = HOME+Vector2(i*1.7-1.7,2.0)
				moving = (destination - Vector2(p.at)).limit_length(1.0)*5.25
				if p.at.distance_to(HOME)<3.7:
					credit(sim,i)
					p.tag = ""
					p.heading = p.at.direction_to(HOME)
					parts[3].flash = 0.5
					herd -= 1
					continue
		if moving.length()>0.05:
			p.at = sim._slide(p.at,moving*dt,0.38)
			p.heading = moving.normalized()
	if done:
		return
	var pickup := lagging if lagging >= 0 else lost
	goal = parts[pickup].at if pickup>=0 else HOME
	order = "Find the lost calves    ·    %d home   %d following" % [count,herd]
	detail = "Walk close and stop firing   ·   You can lead several home"
	if lagging>=0:
		order = "Go back for the waiting calf"
		detail = "Keep the herd within 13 m"
	elif lost<0:
		order = "Lead the calves to the blue pool"
		detail = "Keep them close   ·   %d / 3 home" % count
	quiet = quiet or (lost>=0 and near < 6.0)
