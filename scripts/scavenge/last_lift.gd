extends "res://scripts/scavenge/crossing.gd"
## The pods move independently. The pilot can intercept incoming shards,
## or cover a landing and stay close enough for the companion to repair it.
const BERTHS := [Vector2(-12,7),Vector2(13,1),Vector2(-9,-9)]
const RAMP := C + Vector2(4,-15)
var launch := 0.0
var crossing := false
var down := false
var repair := 0.0
var salvo := 0
var next_shard := 0.0
var impacts := 0


func prepare() -> void:
	caption = "LAST LIFT"
	for berth: Vector2 in BERTHS:
		add("pod",C+berth,0.7)
	add("dock",RAMP,0.0)
	add("meteor",C,0.0,1.12)
	parts[4].show = false
	add("pool",C,0.03)
	parts[5].show = false


func tick(sim,dt: float) -> void:
	if done:
		return
	var pod := parts[count]
	var shard := parts[4]
	var lane := parts[5]
	goal = pod.at
	target = -1
	pod.lit = true
	order = "Reach rescue pod %d of 3" % (count+1)
	detail = "Stay close if it needs a repair"
	if not crossing:
		pod.tag = "RESCUE"
		if sim.pos.distance_to(goal)<3.75:
			crossing = true
			launch = 0.0
			next_shard = 1.0
			salvo = 0
			note(sim,count)
			flank(sim,["skitter","crawler"] if count<2 else ["shardwing","skitter","crawler"])
		return
	if down:
		pod.tag = "REPAIR"
		order = "Cover the pod while your companion repairs it"
		detail = "Stay within 4 m    ·    %d%%" % mini(100,int(repair*25.0))
		if sim.pos.distance_to(goal) < 4:
			repair += dt
		if repair>=4.0:
			down = false
			note(sim,count)
		return
	pod.tag = ""
	launch += dt
	var duration := 12.0+count*2.0
	var t := minf(1.0, launch/duration)
	var from: Vector2 = C + BERTHS[count]
	pod.heading = from.direction_to(RAMP)
	pod.at = from.lerp(RAMP,t)
	pod.y = 0.75+1.3*sin(t*PI)
	goal = pod.at
	order = "Protect pod %d    ·    %d%% aboard" % [count+1,roundi(t*100)]
	detail = "Look up and shoot the falling shards"
	if launch>=next_shard and not shard.show and launch+3.5<duration:
		salvo += 1
		next_shard = launch+4.7
		shard.show = true
		shard.lit = true
		shard.ends = launch + 3.4
		lane.at = from.lerp(RAMP,shard.ends/duration)
		lane.show = true
		lane.lit = true
	if shard.show:
		var left: float = shard.ends-launch
		var u := clampf(left/3.4,0.0,1.0)
		shard.at = Vector2(lane.at) + Vector2(8.0 if salvo%2==1 else -8.0,-3.0)*u
		shard.y = pod.y + 0.4+8.0*u
		shard.tag = "%.1f" % maxf(0,left)
		target = 4
		order = "Shoot the falling shard   ·   %.1f s" % maxf(0,left)
		detail = "Step back for a clear shot"
		if left<=0.0:
			note(sim,4,-1)
			down = true
			repair = 0
			target = -1
			faults += 1
			impacts += 1
			shard.show = false
			lane.show = false
			return
	if t>=1.0:
		pod.show = false
		crossing = false
		credit(sim,count)


func strike(sim, i: int) -> void:
	if i==4 and parts[4].show:
		note(sim,4,2)
		sim.dynamics._count("intercepts")
		parts[4].show = false
		parts[5].show = false
		target = -1
