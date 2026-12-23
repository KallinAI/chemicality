extends RefCounted
## A single charge with three possible outcomes. The first shot starts the
## rhythm. Later shots can redirect it, but never restart the countdown.
const NAMES := ["Caller’s den", "Skitter nest", "Signal root"]
const OUTCOMES := [
	"MARA  /  The caller is free. It found a shortcut past the salvage field.",
	"MARA  /  The nest collapsed. The way to the root is clear.",
	"MARA  /  The signal stopped. Run before the pack catches you."
]
const BEAT := 0.54
var selected := -1
var taps := 0
var started := 0.0
var locked := false
var titan := {}
var decision := -1
var stance := Vector2.ZERO
var targets := PackedVector2Array()


func _init(sim, route) -> void:
	var center: Vector2 = route.sites[0]
	# The approach crosses the three veins first. Keep the Titan on the far
	# side, with a clear lane to every target even in a small generated room.
	var toward: Vector2 = sim.pos.direction_to(center)
	var best := -INF
	var post := center
	for i in 16:
		var dir := Vector2.from_angle(i * TAU / 16)
		for distance: float in [5.4, 4.1, 3.1, 2.4]:
			var spot := center + dir * distance
			var approach := center - dir * 3.1
			if sim._blocked(spot, 0.85) or sim._blocked(approach, 0.4):
				continue
			var veins := PackedVector2Array([center - dir.orthogonal()*2.1, center, center + dir.orthogonal()*2.1])
			var valid := true
			for end in veins:
				if not sim._clear_path(spot, end, 0.7) or not sim.level.line_of_sight(approach, end):
					valid = false
			var score := distance + toward.dot(dir) * 2.0
			if valid and score > best:
				post = spot
				stance = approach
				targets = veins
				best = score
	if targets.is_empty():
		targets = route.readers[0]
		stance = center
		post = center + Vector2.RIGHT
	route.readers[0] = targets
	titan = sim._spawn("titan", post, false)
	titan.mission_reserve = true
	titan.wait_for_echo = true


func strike(field, sim, origin: Vector3, ray: Vector3) -> Vector3:
	if locked:
		return Vector3.INF
	for i in 3:
		var point: Vector3 = sim.level.on_floor(targets[i], 1.45)
		if not field._can_strike(sim, origin, ray, point, 0.45):
			continue
		if selected < 0:
			started = sim.time
		if selected != i:
			selected = i
			sim.events.append({"type":"field_tip", "text":NAMES[i] + "   /   Marked"})
		return point
	return Vector3.INF


func advance(field, sim) -> void:
	if selected < 0:
		return
	if not locked and sim.time >= started + BEAT * taps:
		sim.events.append({"type":"echo_tap", "beat":taps, "at":targets[selected]})
		taps += 1
		if taps == 3:
			locked = true
			titan.wait_for_echo = false
			titan.mission_reserve = false
			titan.awake = true
			titan.charge_state = "run"
			titan.charge_dir = titan.pos.direction_to(targets[selected])
			titan.charge_left = titan.pos.distance_to(targets[selected])
			titan.lure = targets[selected]
			sim.events.append({"type":"charge", "id":titan.id})
	if not locked or (titan.hp > 0 and titan.charge_state != "" and sim.time < started + 2.5):
		return
	decision = selected
	sim.events.append({"type":"crash","id":titan.id,"at":targets[selected]})
	if decision == 0:
		field.steps[2].skip = true
		sim.dynamics.tally.caller = 1
	elif decision == 1:
		field.steps[1].erase("pursuit")
		for other in sim.enemies.duplicate():
			if other != titan and other.pos.distance_to(targets[1]) < 9.0 and not other.guardian:
				sim._kill(other)
	else:
		field.steps[1].skip = true
	if decision != 1:
		sim.send_field_wave(["skitter","skitter","skitter","crawler"], targets[1], -2, 1)
	field.steps[0].signal = OUTCOMES[decision]
	field.complete(sim)
	if decision == 0:
		field.cargo = "the caller’s shard"
