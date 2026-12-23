extends "res://scripts/scavenge/crossing.gd"
## Clip a moving harness, then break off the firefight to collect its cargo.
## An egg hatches only once. Its recording remains recoverable.
var loose := -1
var deadline := 0.0
var bearings := PackedFloat32Array()
var caught := [false,false,false]


func prepare() -> void:
	caption = "THE NURSERY"
	for i in 3:
		bearings.append(local_rng.randf_range(0.0,TAU))
		add("runner", C, 1.35, 0.76, "CLASP")
		_run(i,0.0)
	add("egg",C,0.55,0.0,"CATCH")
	parts[3].show = false


func _run(i: int, dt: float) -> void:
	var direction := 1.0 if i != 1 else -1.0
	bearings[i] += dt*direction*(0.44+0.065*i)
	var radial := Vector2.from_angle(bearings[i])
	parts[i].at = C + radial * (7.0+3.9*i)
	parts[i].heading = radial.orthogonal()*direction


func activate(sim) -> void:
	flank(sim,["crawler","skitter","skitter"])


func tick(sim,dt: float) -> void:
	if done:
		return
	var nearest := INF
	target = -1
	for i in 3:
		if caught[i]:
			continue
		_run(i,dt)
		var d: float = sim.pos.distance_to(parts[i].at)
		if d < nearest:
			nearest = d
			target = i
	if loose >= 0:
		target = -1
		goal = parts[3].at
		order = "Recover the recording   ·   %d / 3" % count
		if deadline > 0.0 and elapsed >= deadline:
			deadline = 0.0
			faults += 1
			parts[3].tag = "RECORDING"
			sim._spawn("skitter",goal,true)
			note(sim,3,-1)
		detail = "Egg hatches in %.1f s" % (deadline-elapsed) if deadline > 0 else "It hatched! The recording is still here"
		if crossed(sim,goal,1.95):
			parts[3].show = false
			credit(sim,loose)
			loose = -1
			if not done:
				flank(sim,["shardwing","crawler"] if count==1 else ["brute","skitter"])
		return
	goal = parts[target].at
	order = "Shoot a runner’s gold clasp    ·    %d / 3" % count
	detail = "Get close first so you can catch the egg"


func strike(sim,i: int) -> void:
	if loose >= 0 or caught[i]:
		return
	loose = i
	caught[i] = true
	parts[i].show = false
	parts[3].at = parts[i].at
	parts[3].tag = "CATCH"
	parts[3].show = true
	deadline = elapsed+4.25
	note(sim,i)
