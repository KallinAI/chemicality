extends RefCounted
## Movement inputs for the automated Crossing pilot.
const REACTION := 0.3
var sim
var _paths := {}


func _init(run):
	sim = run


func _evade() -> Dictionary:
	var radius := float(sim.cfg["player"]["radius"])
	for e in sim.enemies:
		var off: Vector2 = sim.pos - e["pos"]
		if e["slamming"]:
			if e["windup"] < float(e["slam"]["windup"]) - REACTION and off.length() < float(e["slam"]["radius"]) + 0.8:
				return {"way": off.normalized(), "dash": true}
			continue
		if e["charge_state"] == "":
			continue
		var lane: Vector2 = e["charge_dir"]
		var side := Vector2(-lane.y, lane.x)
		var across := off.dot(side)
		var aiming: bool = e["charge_state"] == "aim"
		if aiming and (e["charge_time"] >= float(e["charge"]["windup"]) - REACTION or off.length() > 15.0):
			continue
		if not aiming and (off.dot(lane) < -1.0 or absf(across) > float(e["radius"]) + radius + 0.6):
			continue
		# Out of the lane on the nearer side; from the middle of it, on the side without a wall.
		if across < 0.0:
			side = -side
		if absf(across) < 0.5 and sim._blocked(sim.pos + side * 1.2, radius) and not sim._blocked(sim.pos - side * 1.2, radius):
			side = -side
		return {"way": side, "dash": not aiming or e["charge_time"] <= float(e["charge"].get("lock", 0.4))}
	return {"way": Vector2.ZERO, "dash": false}


func _local(dir: Vector2) -> Vector2:
	var f: Vector2 = sim.forward()
	return Vector2(dir.dot(Vector2(-f.y, f.x)), dir.dot(f))


func _field(goal: Vector2) -> PackedInt32Array:
	var c: Vector2i = sim.level.cell_at(goal)
	if not _paths.has(c):
		_paths[c] = sim.level.distances(c)
	return _paths[c]


## Only cut a corner when the survivor's whole footprint fits.
func _next_waypoint(goal: Vector2) -> Vector2:
	var radius := float(sim.cfg["player"]["radius"])
	if sim._clear_path(sim.pos, goal, radius):
		return goal
	var here: Vector2i = sim.level.cell_at(sim.pos)
	var next: Vector2 = sim.level.downhill(here, _field(goal))
	return next if sim._clear_path(sim.pos, next, radius) else sim.level.center_of(here)
