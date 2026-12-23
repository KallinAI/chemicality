extends "res://scripts/scavenge/crossing.gd"
## Carry charge between two moving systems. The ring is a physical wave.
## A clean crossing instantly restores dash so it can be spent on the vent.
const VENTS := [Vector2(13,5),Vector2(-13,4),Vector2(0,-14)]
var radius := 0.0
var spent := false
var charge := 0.0
var angle := 0.0
var warning := 1.5


func prepare() -> void:
	caption = "INDUCTION WHEEL"
	add("rotor",C,2.15,0.92,"LIVE")
	for socket: Vector2 in VENTS:
		add("vent",C+socket,0.25)
	add("coil",C,0.0)
	add("wave",C,0.08)
	parts[5].show = false


func activate(sim) -> void:
	flank(sim,["crawler","skitter"])


func tick(sim,dt: float) -> void:
	if done:
		return
	angle += dt*(0.8+0.15*count)
	var orbital := Vector2.from_angle(angle)
	parts[0].at = C + orbital*5.6
	parts[0].heading = orbital
	parts[0].y = 2.25+sin(2.0*angle)*0.65
	var before := radius
	warning -= dt
	if warning < 0:
		radius += dt*(5.5+count)
		var distance: float = sim.pos.distance_to(C)
		if not spent and distance > before-0.50 and distance <= radius+0.50:
			spent = true
			sim._hurt(7.0,C)
			if sim.dodging():
				sim.dash_ready = 0.0
				announce(sim,"Clean crossing   /   Dash ready")
			else:
				faults += 1
		if radius > 21.0:
			radius = 0.0
			warning = 1.75
			spent = false
	parts[5].scale = radius
	parts[5].show = radius>0.1
	parts[4].lit = warning > 0
	charge = maxf(0.0,charge-dt)
	parts[0].show = charge <= 0.0
	parts[1+count].lit = charge>0
	if charge <= 0.0:
		dash = false
		goal = C + orbital*8.0
		target = 0
		order = "Shoot the orbiting charge    ·    %d / 3" % count
		detail = "Dash across the expanding red ring"
	else:
		goal = parts[1+count].at
		target = -1
		dash = true
		order = "Dash into the glowing vent    ·    %.1f s" % charge
		detail = "Space to discharge   ·   A missed charge returns to the wheel"
		if sim.dash_time > 0.0 and crossed(sim,goal,1.65):
			parts[1+count].lit = false
			credit(sim,1+count)
			charge = 0.0
			if not done:
				flank(sim,["shardwing","crawler","skitter"])


func strike(sim, i: int) -> void:
	if i == 0 and charge <= 0.0:
		charge = 9.5
		sim.dash_ready = 0.0
		note(sim,i)
