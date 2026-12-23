extends "res://scripts/scavenge/crossing.gd"
## Faultbreaker is the same body throughout the charge puzzle and the fight.
## A hit never cancels a charge. The pilot can still bait it through its pack.
const OUTCROPS := [Vector2(-13,7), Vector2(12,7), Vector2(0,-13)]
var rock := -1
var origin := Vector2.ZERO
var clock := 0.0
var broken := [false,false,false]
var clipped := false


func prepare() -> void:
	caption = "GLASS FAULT"
	for i in 3:
		add("spire",C+OUTCROPS[i],1.8,1.08,"LURE")
	add("line",C,0.12)
	parts[3].show = false


func activate(sim) -> void:
	var bull: Dictionary = sim.dynamics.leader
	bull.pos = C
	bull.dormant = false
	bull.awake = true
	bull.channeling = true
	flank(sim,["skitter","skitter","brute"])


func tick(sim,dt: float) -> void:
	if done:
		return
	var bull: Dictionary = sim.dynamics.leader
	if rock < 0:
		clock = maxf(0.0,clock-dt)
		target = -1
		var best := INF
		for i in 3:
			if broken[i]:
				continue
			var d: float = parts[i].at.distance_to(sim.pos)
			if d < best:
				target = i
				best = d
		goal = parts[target].at
		order = "Shoot a fault crystal to bait the charge   ·   %d / 3" % count
		detail = "Put the pack between Faultbreaker and the crystal"
		return
	clock -= dt
	target = -1
	var end: Vector2 = parts[rock].at
	# Guide toward the opposite shoulder of the marked lane.
	var side := origin.direction_to(end).orthogonal()
	goal = C + side * (6.0 if side.dot(sim.pos-C)>0 else -6.0)
	order = "Get clear of the red lane"
	detail = "Faultbreaker locks onto the crystal you hit"
	if clock > 0.0:
		return
	if not bull.get("running_fault",false):
		bull.running_fault = true
		sim.events.append({"type":"charge","id":bull.id})
	var prev: Vector2 = bull.pos
	bull.pos = prev.move_toward(end,dt*17.0)
	sim.dynamics.trample(sim,bull)
	if not clipped and Geometry2D.get_closest_point_to_segment(sim.pos,prev,bull.pos).distance_to(sim.pos)<1.55:
		clipped = true
		sim._hurt(21.0,bull.pos)
		if not sim.dodging():
			faults += 1
	if bull.pos.distance_to(end)<0.08:
		sim.events.append({"type":"crash","at":end,"id":bull.id})
		bull.running_fault = false
		parts[3].show = false
		parts[rock].show = false
		broken[rock] = true
		credit(sim,rock)
		rock = -1
		if done:
			bull.stagger = 2.8
			bull.channeling = false
		else:
			flank(sim,["skitter","brute","crawler"])


func strike(sim,i: int) -> void:
	if rock>=0 or broken[i]:
		return
	rock = i
	clipped = false
	origin = sim.dynamics.leader.pos
	clock = 1.65
	parts[3].show = true
	parts[3].at = origin
	parts[3].heading = origin.direction_to(parts[i].at)
	parts[3].scale = origin.distance_to(parts[i].at)
	sim.dynamics.leader.charge_dir = parts[3].heading
	note(sim,i,0)
