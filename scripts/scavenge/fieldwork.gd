extends RefCounted
## Ordered encounters embedded in reachable rooms. Each chapter specifies the equipment,
## actions and radio traffic; the local terrain determines the route between them.
var steps: Array
var sites: Array[Vector2] = []
var readers: Array[PackedVector2Array] = []
var index := 0
var work := 0.0
var entered := false
var cargo := ""
var jammed := false
var link_windows: Array[float] = []
var link_left := 0.0
var needs_restart := false
var fuse_hits := 0

func _init(level, orders: Array) -> void:
	steps = orders
	var previous: Vector2i = level.start
	var unused := []
	for room: Rect2i in level.rooms:
		var cell := room.get_center()
		if cell != level.start and cell != level.exit and level.footprint_open(level.center_of(cell), 0.35):
			unused.append(cell)
	var candidates := unused.duplicate()
	for order in steps:
		if unused.is_empty():
			unused = candidates.duplicate()
		var distances: PackedInt32Array = level.distances(previous)
		var best := -INF
		var chosen: Vector2i = level.exit
		for cell: Vector2i in unused:
			var meters := float(distances[cell.y * level.size + cell.x]) * float(level.cell_size)
			if meters <= 0.0:
				continue
			# Favor substantial journeys without sending the player to the furthest room every time.
			var score := -absf(139.0 - meters)
			if score > best:
				best = score
				chosen = cell
		var center: Vector2 = level.center_of(chosen)
		sites.append(center)
		var distance := float(distances[chosen.y * level.size + chosen.x]) * float(level.cell_size)
		link_windows.append(distance / 4.6 * 1.7 + 18.0)
		var points := PackedVector2Array()
		for offset: Vector2 in [Vector2(-1.6,0),Vector2(0,1.6),Vector2(1.6,0)]:
			var reader := center + offset
			points.append(reader if level.footprint_open(reader, 0.35) else center)
		readers.append(points)
		unused.erase(chosen)
		previous = chosen

func active() -> bool:
	return index < steps.size()

func station() -> Vector2:
	if not active():
		return Vector2.INF
	if needs_restart:
		return sites[index-1]
	if steps[index]["action"] == "decode":
		return readers[index][mini(2, floori(work / 5.0))]
	return sites[index]

func fuse_position(level) -> Vector3:
	return level.on_floor(readers[index][mini(fuse_hits,2)], 1.45)


func hit_fuse(sim, origin: Vector3, ray: Vector3) -> void:
	if not active() or needs_restart or steps[index]["action"] != "isolate":
		return
	var offset := fuse_position(sim.level) - origin
	var along := offset.dot(ray)
	if along <= 0 or along > 18 or (offset - ray * along).length() > 0.34:
		return
	if float(sim._static_stop(origin,ray)["distance"]) + 0.34 < along:
		return
	var trace: Dictionary = sim._enemy_trace(origin,ray,along - 0.34)
	if not trace["target"].is_empty():
		return
	sim.events.append({"type":"fuse_trip", "at":fuse_position(sim.level)})
	fuse_hits += 1
	if fuse_hits == 3:
		complete(sim)


func duration() -> float:
	match steps[index]["action"]:
		"transmit": return 27.0
		"decode": return 15.0
		"align": return 11.0
		"install": return 6.0
	return 0.8

func instruction() -> String:
	if needs_restart:
		return "Link lost · return to " + String(steps[index-1]["site"])
	var name := String(steps[index]["site"])
	match steps[index]["action"]:
		"isolate": return "%s · shoot lit fuse %d/3" % [name,fuse_hits+1]
		"salvage": return "Recover " + name
		"install": return "Deliver %s to %s" % [cargo, name]
		"align": return "Face " + name + " to tune"
		"decode": return "%s · scan strip %d/3" % [name, mini(3,1 + floori(work / 5.0))]
	return "Clear hostiles near " + name if jammed else "Cover " + name

func advance(sim, dt: float) -> void:
	if not active():
		return
	# Equipment is worked from where it stands. For a decode, station() only marks the strip
	# being read, so the waypoint can point at it.
	var site := sites[index - 1] if needs_restart else sites[index]
	var distance: float = sim.pos.distance_to(site)
	if needs_restart:
		if distance < 2.4:
			needs_restart = false
			link_left = link_windows[index]
			sim.events.append({"type":"link_restart"})
		return
	if link_left > 0:
		if distance < 3:
			link_left = 0
		else:
			link_left = maxf(0,link_left-dt)
			if link_left == 0:
				needs_restart = true
				sim.events.append({"type":"link_lost"})
				return
	var action := String(steps[index]["action"])
	if action == "isolate":
		return
	var radius := 6.0 if action == "transmit" else (4.0 if action == "align" else 2.2)
	if distance > radius or not sim.level.line_of_sight(sim.pos, site):
		# The warning must not outlast the hostiles while the operator is away from the set.
		jammed = jammed and sim._hostiles_at(site)
		return
	if not entered:
		entered = true
		sim.events.append({"type":"station_start", "action":action})
		if action == "transmit":
			sim._send_wave(["crawler","skitter"], 0, true)
	if action == "align" and distance > 0.55 and sim.forward().dot(sim.pos.direction_to(site)) < 0.86:
		return
	jammed = action == "transmit" and sim._hostiles_at(site)
	if jammed:
		return
	var old_strip := floori(work / 5.0)
	work += dt
	if action == "decode" and work < duration() and floori(work / 5.0) != old_strip:
		sim.events.append({"type":"scan_strip"})
	if work < duration():
		return
	complete(sim)


func complete(sim) -> void:
	var action := String(steps[index]["action"])
	if action == "salvage":
		cargo = steps[index]["site"]
	elif action == "install":
		cargo = ""
	sim.events.append({"type":"station_done", "site":sites[index], "signal":steps[index]["signal"]})
	# Working field equipment includes emergency medical supplies for the next leg.
	sim.hp = minf(sim.max_hp, sim.hp + 20.0)
	index += 1
	fuse_hits = 0
	link_left = link_windows[index] if active() and steps[index].get("timed_link", false) else 0.0
	work = 0.0
	entered = false
	jammed = false
