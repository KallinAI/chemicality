extends RefCounted
## A timed dodge vents the gun and primes a single chain shot.
var dodge_paid := false
var charged_until := 0.0


func evade(sim) -> void:
	# Grace frames and a dash into empty space don't count.
	if dodge_paid or sim.dash_time <= 0.0:
		return
	dodge_paid = true
	sim.pistol_heat = 0.0
	sim.overheated = false
	charged_until = sim.time + 3.0
	sim.events.append({"type":"counter_ready"})
