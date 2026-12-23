extends RefCounted
## The sim, player markers, and test pilot use the same world coordinates.
## No timer advances before the pilot reaches the mouth of the basin.
const Ground = preload("res://scripts/scavenge/crossing_ground.gd")
const C := Ground.CENTER
const ENTRY := Ground.ENTRY
var parts: Array[Dictionary] = []
var kind: String
var started := false
var done := false
var elapsed := 0.0
var goal := ENTRY
var target := -1
var order := "Enter the basin"
var detail := ""
var caption := "PASSAGE"
var dash := false
var quiet := false
var count := 0
var total := 3
var faults := 0
var local_rng := RandomNumberGenerator.new()
var next_allowed := 0.0
var pulse := 0.0
var last_part := -1
var next_wave := 0.0
var wave_id := 0


func _init(mode: String, seed_value: int) -> void:
	kind = mode
	local_rng.seed = seed_value
	prepare()


func prepare() -> void:
	pass


func add(shape: String, at: Vector2, height := 1.45, radius := 0.0, tag := "") -> int:
	parts.append({"shape":shape, "at":at, "y":height, "radius":radius, "tag":tag,
		"lit":false, "safe":false, "show":true, "heading":Vector2.UP, "flash":0.0, "scale":1.0})
	return parts.size()-1


func point(level, i: int) -> Vector3:
	var part := parts[i]
	return level.on_floor(part.at, part.y)


func aim(level) -> Vector3:
	return point(level, target) if started and not done and target >= 0 else Vector3.INF


## Intersect the same visible contact for the Arc Pistol and the lead's cast.
## Terrain and nearer enemies have already clipped the ray.
func trace(level, origin: Vector3, ray: Vector3, clipped: Dictionary) -> Dictionary:
	if not started or done:
		return clipped
	var best := origin.distance_to(clipped.at)
	var found := -1
	for i in parts.size():
		var p := parts[i]
		if not p.show or p.radius <= 0:
			continue
		var rel := point(level, i) - origin
		var depth := rel.dot(ray)
		if depth < 0.1 or depth > 27.0:
			continue
		var square: float = p.radius*p.radius - (rel-ray*depth).length_squared()
		if square < 0.0:
			continue
		var hit := maxf(0.1, depth-sqrt(square))
		if hit < best:
			best = hit
			found = i
	return clipped if found < 0 else {"at":origin+ray*best, "target":{}, "surface":"equipment", "ray":ray, "contact":found}


func fire(sim, index: int) -> void:
	if done or not started or sim.time < next_allowed:
		return
	next_allowed = sim.time + 0.18
	strike(sim, index)


func strike(_sim, _index: int) -> void:
	pass


func note(sim, i: int, tone := 1, color := Color("#85f9e4")) -> void:
	parts[i].flash = 0.4
	sim.events.append({"type":"field_note","at":point(sim.level,i),"tone":tone,"color":color})


func announce(sim, words: String) -> void:
	sim.events.append({"type":"field_tip","text":words})


func flank(sim, pack: Array) -> void:
	# Side galleries hide approaching packs. Never spawn in the player's sight.
	if elapsed < next_wave:
		return
	next_wave = elapsed+3.5
	sim.send_field_wave(pack, C, -4, wave_id)
	wave_id += 1


func credit(sim, i: int) -> void:
	count += 1
	if i >= 0:
		note(sim, i, 2)
		parts[i].safe = true
	sim.hp = minf(sim.max_hp,sim.hp + 6.0)
	if count >= total:
		done = true
		target = -1
		goal = sim.exit_pos()


func crossed(sim, at: Vector2, reach: float) -> bool:
	return Geometry2D.get_closest_point_to_segment(at,sim.pos-sim.walk_delta,sim.pos).distance_to(at) < reach


func advance(field, sim, dt: float) -> void:
	if not started:
		if sim.pos.distance_to(ENTRY) > 5.0 and sim.pos.distance_to(C) > 18.0:
			return
		started = true
		activate(sim)
	elapsed += dt
	for part in parts:
		part.flash = maxf(0.0, part.flash-dt)
	tick(sim,dt)
	if done and sim.state == "playing":
		sim.events.append({"type":"passage_clear", "clean":faults==0})
		field.complete(sim)


func activate(_sim) -> void:
	pass


func tick(_sim, _dt: float) -> void:
	pass
