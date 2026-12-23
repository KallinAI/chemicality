extends "res://scripts/scavenge/crossing.gd"
## Slalom across the basin. Each vane lights on impact, and crossing it
## in a dash refunds that dash. Missing a window never resets the course.
const GATES := [Vector2(-6,13),Vector2(8,10),Vector2(-9,5),Vector2(6,0),
	Vector2(-12,-4),Vector2(-5,-10),Vector2(10,-9),Vector2(0,-16)]
var open := 0.0
var pace := 0.0
var best := 0
var streak := 0


func prepare() -> void:
	total = GATES.size()
	caption = "SLIPSTREAM"
	var previous := ENTRY
	for i in total:
		var at: Vector2 = C + GATES[i]
		add("vane",at,1.45,0.0)
		parts[i].heading = previous.direction_to(at)
		previous = at


func activate(sim) -> void:
	sim.dynamics.remaining = maxf(sim.dynamics.remaining,22.0)
	flank(sim,["crawler","skitter","crawler"])


func tick(sim,dt: float) -> void:
	if done:
		return
	var p := parts[count]
	goal = p.at
	p.lit = true
	pace = maxf(0.0,pace-dt)
	if open > 0.0:
		open = maxf(0.0,open-dt)
		if open<=0:
			faults += 1
			announce(sim,"Light went out   /   Fire to relight")
	target = count if open <= 0.0 else -1
	dash = open > 0.0
	p.tag = "DASH" if dash else "IGNITE"
	p.radius = 0.0 if dash else 1.0
	order = ("Dash through the opening" if dash else "Shoot the centre of the arch") + "   ·   %d / %d" % [count,total]
	detail = ("%.1f s to cross" % open if dash else "Take a step back if you are inside the arch") + "   ·   %d in a row" % streak
	if dash and sim.dash_time>0.0 and crossed(sim,goal,1.85):
		streak = streak+1 if pace>0 else 1
		best = maxi(streak,best)
		pace = 5.0
		open = 0.0
		sim.dash_ready = 0.0
		if sim.dynamics.remaining>0:
			sim.dynamics.tally.gates = int(sim.dynamics.tally.get("gates",0))+1
		sim.dynamics.remaining += 4.0
		p.tag = ""
		p.lit = false
		credit(sim,count)
		if count in [2,5]:
			flank(sim,["shardwing","crawler","skitter"])


func strike(sim, i: int) -> void:
	if i == count and open <= 0.0:
		open = 6.0
		parts[i].radius = 0.0
		note(sim,i,i%3)
