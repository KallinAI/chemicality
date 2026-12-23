extends "res://scripts/scavenge/crossing.gd"
## Three listening pools, three escalating phrases. The complete phrase stays
## on the HUD, so rhythm, hearing and colour perception are never gates.
const POOLS := [Vector2(0,11),Vector2(-11,1),Vector2(11,-1)]
var phrase := PackedInt32Array()
var cursor := 0
var played := 0
var singing := false
var next_note := 0.0
var held := -1
var call := ""


func prepare() -> void:
	caption = "SINGING HOLLOW"
	for i in 3:
		add("reed", C+Vector2((i-1)*4,-6 if i==1 else -2), 1.7+0.55*i, 0.94, str(i+1))
	for at: Vector2 in POOLS:
		add("pool", C+at, 0.06)


func begin_phrase() -> void:
	cursor = 0
	played = 0
	held = -1
	phrase.clear()
	var last := local_rng.randi_range(0,2)
	for i in 3+count:
		last = (last+local_rng.randi_range(1,2)) % 3
		phrase.append(last)
	singing = true
	next_note = elapsed + 0.35
	call = ""


func tick(sim, _dt: float) -> void:
	if done:
		return
	goal = parts[3+count].at
	target = -1
	var in_pool: bool = sim.pos.distance_to(goal) < 3.3
	for i in 3:
		parts[i].lit = false
		parts[i+3].lit = count==i
	if phrase.is_empty():
		order = "Step into listening pool %d of 3" % (count+1)
		detail = "Watch the three numbered stone chimes"
		if in_pool:
			begin_phrase()
		return
	if singing:
		order = "Listen for the reply"
		if elapsed >= next_note:
			if played < phrase.size():
				var key := phrase[played]
				call += ("   " if played else "") + str(key+1)
				note(sim,key,key, Color("#ffdb76"))
				next_note += 0.65
				played += 1
			else:
				singing = false
				next_note = elapsed
		detail = call
		return
	if not in_pool:
		order = "Return to the glowing pool"
		detail = "The chimes remember your place"
		return
	target = phrase[cursor]
	parts[target].lit = elapsed-next_note > 2.5
	order = "Shoot the chimes in order     %d / %d" % [cursor,phrase.size()]
	detail = ""
	for i in phrase.size():
		var key := str(phrase[i]+1)
		detail += ("·" if i < cursor else ("[ "+key+" ]" if i == cursor else key)) + "    "
	if not sim.firing or not sim.trace_shot().get("contact",-1) == held:
		held = -1


func strike(sim, i: int) -> void:
	if singing or target < 0 or i == held or sim.pos.distance_to(goal) >= 3.3:
		return
	held = i
	if i != target:
		faults += 1
		note(sim,i,-1)
		flank(sim,["skitter","crawler"])
		announce(sim,"A false note woke the nest")
		return
	note(sim,i,i)
	cursor += 1
	next_note = elapsed
	if cursor == phrase.size():
		phrase.clear()
		credit(sim,3+count)
		if not done:
			flank(sim, ["skitter","crawler"] if count==1 else ["crawler","skitter","skitter"])
