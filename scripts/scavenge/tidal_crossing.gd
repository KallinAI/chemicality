extends "res://scripts/scavenge/crossing.gd"
## Each herd crosses a different trail on its own clock. The bell can be
## struck from either bank to give a braking signal before crossing.
const LANES := [11.0,1.0,-9.0]
const BANKS := [Vector2(-8,6),Vector2(8,-4),Vector2(-5,-14)]
const WIDTH := 7
var halted := [0.0,0.0,0.0]
var cooldown := [0.0,0.0,0.0]
var distance := [0.0,14.0,26.0]
var contact := 0.0
var tuning := 0.0


func prepare() -> void:
	caption = "TIDAL CROSSING"
	for i in 3:
		var sign_x := 1.0 if i==1 else -1.0
		add("bell",C+Vector2(6.0*sign_x,LANES[i]),2.4,0.92,"BELL")
	for bank: Vector2 in BANKS:
		add("perch",C+bank,0.4)
	for i in 3:
		for j in WIDTH:
			add("rush",C,0.0)
			parts[-1].show = false


func activate(sim) -> void:
	flank(sim,["shardwing","crawler"])


func tick(sim,dt: float) -> void:
	if done:
		return
	contact = maxf(0.0,contact-dt)
	for i in 3:
		halted[i] = maxf(0.0,halted[i]-dt)
		cooldown[i] = maxf(0.0,cooldown[i]-dt)
		distance[i] = fposmod(distance[i]+dt*(8.5+i),56.0)
		parts[i].lit = i==count and cooldown[i]<=0
		parts[i].tag = "GAP" if halted[i]>0 else ("BELL" if cooldown[i]<=0 else "")
		var side := -1 if i==1 else 1
		for j in WIDTH:
			var p := parts[6+i*WIDTH+j]
			var x := fposmod(distance[i]-2.05*j,56.0)-28.0
			p.at = C+Vector2(x*side,LANES[i]+sin(3.0*j+elapsed*2.0)*0.58)
			p.show = absf(x)<17.0 and sim.level.footprint_open(p.at,0.5)
			p.heading = Vector2(side,0)
			if halted[i]>0.0:
				# Split the living wall to either side of the bell.
				p.show = p.show and absf(x*side-(BANKS[i].x*0.75))>4.5
			if p.show and contact<=0 and crossed(sim,p.at,1.12):
				contact = 1.0
				sim._hurt(10.0,p.at)
				if not sim.dodging():
					faults += 1
					sim.pos = sim._slide(sim.pos,Vector2(side*0.76,0),0.30)
	goal = parts[count+3].at
	parts[count+3].lit = true
	var ahead: bool = sim.pos.y > C.y+LANES[count]-1.0
	target = count if ahead and cooldown[count]<=0.0 else -1
	if halted[count] > 0 and ahead:
		goal = parts[count].at
		dash = true
	else:
		dash = false
	order = "Cross the herd to radio perch %d of 3" % (count+1)
	detail = "Shoot the bell to open a gap, or dash between runners"
	if halted[count]>0:
		detail = "Gap at the bell    ·    %.1f s" % halted[count]
	if sim.pos.distance_to(parts[count+3].at) < 2.75:
		tuning += dt
		order = "Tune the perch    ·    %d%%" % mini(100,int(100*tuning/2.8))
		if tuning>=2.8:
			tuning = 0.0
			parts[count+3].lit = false
			credit(sim,count+3)
			if not done:
				flank(sim,["skitter","crawler","shardwing"])
	else:
		tuning = maxf(0.0,tuning-dt*0.35)


func strike(sim,i: int) -> void:
	if i<3 and cooldown[i]<=0:
		if not parts[i].get("rung", false):
			parts[i].rung = true
			sim.dynamics.tally.bells = int(sim.dynamics.tally.get("bells",0))+1
		halted[i] = 4.5
		cooldown[i] = 6.0
		note(sim,i,i)
