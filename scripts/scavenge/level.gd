extends RefCounted
## A scavenge run's map: rooms joined by corridors on a square grid, generated from a seed.
## Cells are walls (0) or open floor (1). Positions on the map are Vector2(x, z) in meters, one cell
## being cell_size across, so cell (cx, cy) has its center at ((cx + 0.5) * cell_size, (cy + 0.5) * cell_size).

var size := 33
var cell_size := 2.0
var province := ""
var wall_height := 2.6
var cliff_phase := 0.0
var grade_axis := Vector2.RIGHT
var grade_offset := 0
const LANDER_BOUND := 2.4
const STERN := -1.37
const BOW := 1.95
const TAPER_START := -0.65
const TAPER_LENGTH := 2.5
const BEAM_HALF := 1.30
const NOSE_HALF := 0.18
var lander_at := Vector2.INF
var lander_bow := Vector2.RIGHT
var lander_cells := {}
var ridge_pod := Vector2.INF
const POD_RADIUS := 0.94
const NEIGHBORS := [Vector2i.LEFT, Vector2i.RIGHT, Vector2i.UP, Vector2i.DOWN]
var hull_edges: Dictionary[int, int] = {}
var grid := PackedByteArray()
var rooms: Array[Rect2i] = []
var start := Vector2i.ZERO
var exit := Vector2i.ZERO
## [{"room": index, "kinds": [kind, ...], "cells": [Vector2i, ...]}]: enemies waiting in each room.
var packs: Array = []
## [{"kind": "cache" or "medkit", "cell": Vector2i}]
var pickups: Array = []
var mission_layout := ""
var mission_solids: Array[Dictionary] = []
var mission_revision := 0


static func generate(cfg: Dictionary, seed_value: int, region_type := ""):
	var level = new()
	level.province = region_type
	level._build(cfg, seed_value)
	return level


func _build(cfg: Dictionary, seed_value: int) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_value
	size = int(cfg["map_size"])
	cell_size = float(cfg["cell_size"])
	wall_height = float(cfg["wall_height"])
	cliff_phase = float(posmod(seed_value, 887)) * 0.071
	grade_axis = Vector2.RIGHT if posmod(seed_value,2) == 0 else Vector2.DOWN
	grade_offset = posmod(seed_value,24)
	grid.resize(size * size)
	grid.fill(0)
	if cfg.has("crossing"):
		preload("res://scripts/scavenge/crossing_ground.gd").build(self, rng, cfg.crossing)
		return
	var lo := int(cfg["room_min"])
	var hi := int(cfg["room_max"])
	for attempt in 400:
		if rooms.size() >= int(cfg["rooms"]):
			break
		var w := rng.randi_range(lo, hi)
		var h := rng.randi_range(lo, hi)
		var r := Rect2i(rng.randi_range(1, size - w - 1), rng.randi_range(1, size - h - 1), w, h)
		# Keep a wall between rooms so each one reads as its own space.
		if rooms.any(func(o: Rect2i): return o.grow(1).intersects(r)):
			continue
		rooms.append(r)
	for r in rooms:
		for y in range(r.position.y, r.end.y):
			for x in range(r.position.x, r.end.x):
				grid[y * size + x] = 1
	# Give selected chambers a rounded apron beyond the rectangular spawn area.
	for i in rooms.size():
		var room := rooms[i]
		var mid_room := room.get_center()
		var radius := Vector2(room.size) * 0.5 + Vector2(1.9, 1.35)
		if i % 3 == 0:
			radius.x += 1.8
		for y in range(room.position.y - 2, room.end.y + 2):
			for x in range(room.position.x - 4, room.end.x + 4):
				var c := Vector2i(x, y)
				if (Vector2(c - mid_room) / radius).length_squared() < 0.98:
					_carve(c)
	# Join rooms in a chain ordered around the map, then add one shortcut for a loop.
	var order := range(rooms.size())
	var mid := Vector2(size, size) / 2.0
	order.sort_custom(func(a, b): return _angle(rooms[a], mid) < _angle(rooms[b], mid))
	for i in order.size() - 1:
		_corridor(_center(rooms[order[i]]), _center(rooms[order[i + 1]]), rng, i % 4)
	if rooms.size() > 3:
		_corridor(_center(rooms[order[0]]), _center(rooms[order[order.size() / 2]]), rng, 1)
	start = _center(rooms[order[0]])
	# The way out is the room farthest from the crash site on foot.
	var dist := distances(start)
	if cfg.get("mission_layout") == "" and _shorten_detour(dist, seed_value):
		dist = distances(start)
	var far := 0
	for i in rooms.size():
		if dist[_index(_center(rooms[i]))] > dist[_index(_center(rooms[far]))]:
			far = i
	exit = _center(rooms[far])
	var start_room: int = order[0]
	var pack_list: Array = cfg["room_packs"]
	for i in rooms.size():
		if i == start_room:
			continue
		var kinds: Array = pack_list[rng.randi_range(0, pack_list.size() - 1)]
		packs.append({"room": i, "kinds": kinds.duplicate(), "cells": _room_cells(rooms[i], kinds.size(), rng)})
	var others := range(rooms.size()).filter(func(i): return i != start_room)
	for n in int(cfg["caches"]):
		pickups.append({"kind": "cache", "cell": _room_cells(rooms[others[rng.randi_range(0, others.size() - 1)]], 1, rng)[0]})
	for n in int(cfg["medkits"]):
		pickups.append({"kind": "medkit", "cell": _room_cells(rooms[others[rng.randi_range(0, others.size() - 1)]], 1, rng)[0]})
	_clear_beacon_cell(rooms[far])
	if cfg.get("mission_layout", "") == "listening_yard":
		preload("res://scripts/scavenge/listening_yard.gd").build(self)
	else:
		_separate_room_packs()


## In a long horseshoe two nearby rooms can be a full lap apart. A single
## sheltered cut lets the player take the short way back after clearing the loop.
func _shorten_detour(dist: PackedInt32Array, seed_value: int) -> bool:
	var best := 26.0
	var entrance := Vector2i.ZERO
	var mouth := Vector2i.ZERO
	for room in rooms:
		var end := room.get_center()
		var reach := dist[_index(end)] * cell_size
		if reach < 116.0:
			continue
		for other in rooms:
			var near := other.get_center()
			var span := (near - end).abs()
			var shortcut := (span.x + span.y) * cell_size
			var saving := reach - dist[_index(near)] * cell_size - shortcut
			if saving > best and shortcut <= 44.0:
				best = saving
				entrance = near
				mouth = end
	if entrance == mouth:
		return false
	var cuts := RandomNumberGenerator.new()
	cuts.seed = seed_value + 3989
	_corridor(entrance, mouth, cuts, 1)
	return true


## Replace a light enemy only after the map, loot and starting lane are fixed.
## Spread the roosts out so adjacent packs cannot both dive on the first approach.
func place_shardwings(count: int) -> void:
	var roosts: Array[Vector2] = []
	for _i in count:
		var best := INF
		var chosen: Dictionary = {}
		var index := -1
		for pack: Dictionary in packs:
			var room := rooms[pack.room]
			if room.has_point(exit) or pack.kinds.has("shardwing"):
				continue
			for i in pack.kinds.size():
				if pack.kinds[i] not in ["crawler", "skitter"]:
					continue
				var cell: Vector2i = pack.cells[i]
				var point := center_of(cell)
				var distance := point.distance_to(center_of(start))
				if distance < 10.0 or roosts.any(func(other: Vector2): return point.distance_squared_to(other) < 18.0 * 18.0):
					continue
				# Prefer open air a little inside the edge of a wide room.
				var score := distance + 1.5 * cell.distance_to(room.get_center()) - 0.25 * room.get_area()
				if score < best:
					best = score
					chosen = pack
					index = i
		if chosen.is_empty():
			break
		chosen.kinds[index] = "shardwing"
		roosts.append(center_of(chosen.cells[index]))


func _separate_room_packs() -> void:
	# Preserve the original map and loot rolls. Move only conflicting sleepers
	# to the closest free cell in their own room.
	var occupied := {exit: true}
	for pickup: Dictionary in pickups:
		occupied[pickup.cell] = true
	for pack: Dictionary in packs:
		var room: Rect2i = rooms[pack.room]
		for i in pack.cells.size():
			var at: Vector2i = pack.cells[i]
			if occupied.has(at):
				var best := INF
				for y in range(room.position.y, room.end.y):
					for x in range(room.position.x, room.end.x):
						var cell := Vector2i(x, y)
						var distance := at.distance_squared_to(cell)
						if distance < best and not occupied.has(cell):
							best = distance
							pack.cells[i] = cell
			occupied[pack.cells[i]] = true


static func _angle(r: Rect2i, mid: Vector2) -> float:
	return (Vector2(r.get_center()) - mid).angle()


static func _center(r: Rect2i) -> Vector2i:
	return r.position + r.size / 2


func _carve(c: Vector2i) -> void:
	if c.x > 0 and c.y > 0 and c.x < size - 1 and c.y < size - 1:
		grid[_index(c)] = 1


func _corridor(a: Vector2i, b: Vector2i, rng: RandomNumberGenerator, profile: int) -> void:
	# Broad salt pans, winding tidal channels and narrow chalk cuts frame
	# different views while retaining the connected corridor spine.
	match province:
		"alkali", "noble": profile = maxi(2,profile)
		"halogen": profile = 3
		"alkaline": profile = mini(1,profile)
	var corner := Vector2i(b.x, a.y) if rng.randf() < 0.5 else Vector2i(a.x, b.y)
	for seg in [[a, corner], [corner, b]]:
		var p: Vector2i = seg[0]
		var q: Vector2i = seg[1]
		var delta := q - p
		var length := absi(delta.x) + absi(delta.y)
		if length == 0:
			continue
		var step := Vector2i(signi(delta.x), signi(delta.y))
		var side := Vector2i(-step.y, step.x)
		for n in length + 1:
			var t := float(n) / length
			var swell := sin(t * PI)
			# Slots stay narrow, washes widen between their mouths, and broad
			# meanders swing sideways so long sightlines break around rock noses.
			var left := 0
			var right := 0
			if profile == 1:
				right = 1
			elif profile == 2:
				left = roundi(swell * 1.6)
				right = 1
			elif profile == 3:
				left = 1
				right = 1 + roundi(swell)
				p += side * roundi(sin(t * TAU) * swell * minf(2.0, length * 0.11))
			for offset in range(-left, right + 1):
				_carve(p + side * offset)
			p = Vector2i(seg[0]) + step * (n + 1)


func _room_cells(r: Rect2i, count: int, rng: RandomNumberGenerator) -> Array:
	var out := []
	for i in count:
		out.append(Vector2i(rng.randi_range(r.position.x, r.end.x - 1), rng.randi_range(r.position.y, r.end.y - 1)))
	return out


## The beacon on the exit cell is solid, so a crate or medical case rolled under it could never
## be collected. Each one moves on through the exit room to the next cell no other pickup holds.
## That adds no draw, so every other roll stays where it was.
func _clear_beacon_cell(r: Rect2i) -> void:
	var area := r.size.x * r.size.y
	var index := (exit.y - r.position.y) * r.size.x + exit.x - r.position.x
	for pickup: Dictionary in pickups:
		if pickup["cell"] != exit:
			continue
		for step in range(1, area):
			var next := (index + step) % area
			var cell := r.position + Vector2i(next % r.size.x, next / r.size.x)
			var free := not pickups.any(func(other: Dictionary) -> bool: return other["cell"] == cell)
			# Should every cell be taken, sharing the next one still beats lying under the post.
			if free or step == 1:
				pickup["cell"] = cell
			if free:
				break


func _index(c: Vector2i) -> int:
	return c.y * size + c.x


func is_open(c: Vector2i) -> bool:
	return c.x >= 0 and c.y >= 0 and c.x < size and c.y < size and grid[c.y * size + c.x] == 1


func cell_at(p: Vector2) -> Vector2i:
	return Vector2i(floori(p.x / cell_size), floori(p.y / cell_size))


## The four corners of the movement footprint must stay on open cells.
func footprint_open(p: Vector2, radius: float) -> bool:
	for solid: Dictionary in mission_solids:
		if solid.enabled and (solid.rect as Rect2).grow(radius).has_point(p):
			return false
	if p.distance_squared_to(ridge_pod) < (POD_RADIUS + radius) ** 2:
		return false
	# cell_at for both corners, written out: every moving body asks this several times a step.
	var extent := Vector2.ONE * radius
	var low := p - extent
	var high := p + extent
	var left := floori(low.x / cell_size)
	var top := floori(low.y / cell_size)
	var right := floori(high.x / cell_size)
	var bottom := floori(high.y / cell_size)
	if left < 0 or top < 0 or right >= size or bottom >= size:
		return false
	top *= size
	bottom *= size
	return grid[top + left] == 1 and grid[top + right] == 1 \
		and grid[bottom + left] == 1 and grid[bottom + right] == 1


## An entirely open rectangle proves the straight sweep through it is clear.
## Near walls or the lander the caller still checks the individual footprints.
func sweep_bounds_open(a: Vector2, b: Vector2, radius: float) -> bool:
	for solid: Dictionary in mission_solids:
		if solid.enabled and (solid.rect as Rect2).grow(radius).intersects(Rect2(a.min(b), (b-a).abs()).grow(0.001)):
			return false
	var padding := Vector2.ONE * (radius + 0.0001)
	var low := a.min(b) - padding
	var high := a.max(b) + padding
	if ridge_pod.x + POD_RADIUS >= low.x and ridge_pod.x - POD_RADIUS <= high.x \
			and ridge_pod.y + POD_RADIUS >= low.y and ridge_pod.y - POD_RADIUS <= high.y:
		return false
	if low.x <= lander_at.x + LANDER_BOUND and high.x >= lander_at.x - LANDER_BOUND \
			and low.y <= lander_at.y + LANDER_BOUND and high.y >= lander_at.y - LANDER_BOUND:
		return false
	var left := floori(low.x / cell_size)
	var top := floori(low.y / cell_size)
	var right := floori(high.x / cell_size)
	var bottom := floori(high.y / cell_size)
	if left < 0 or top < 0 or right >= size or bottom >= size:
		return false
	# A single step and a short stretch of a path cover two cells a side at most: their corners.
	var across := right - left
	var down := bottom - top
	if (across == 0 or across == 1) and (down == 0 or down == 1):
		top *= size
		bottom *= size
		return grid[top + left] == 1 and grid[top + right] == 1 \
			and grid[bottom + left] == 1 and grid[bottom + right] == 1
	for y in range(top, bottom + 1):
		var row := y * size
		for x in range(left, right + 1):
			if grid[row + x] != 1:
				return false
	return true


func center_of(c: Vector2i) -> Vector2:
	return (Vector2(c) + Vector2(0.5, 0.5)) * cell_size


## Cut a short uphill spur off the approach. Keep an open view in both directions
## between the two lamps, including from the ordinary trail out of the landing site.
func place_ridge(heading: Vector2) -> void:
	var spawn := center_of(start)
	var to_exit := distances(exit)
	var trail := PackedVector2Array([spawn])
	var step := start
	while step != exit:
		var next := cell_at(downhill(step, to_exit))
		if next == step:
			break
		trail.append(center_of(next))
		step = next
	var fork := trail[mini(2, trail.size() - 1)]
	var occupied := {exit: true}
	for room in rooms:
		occupied[room.get_center()] = true
	for pack in packs:
		for cell in pack["cells"]:
			occupied[cell] = true
	for pickup in pickups:
		occupied[pickup["cell"]] = true
	var candidates: Array[Dictionary] = []
	for dy in range(-11, 12):
		for dx in range(-11, 12):
			var cell := start + Vector2i(dx, dy)
			if not Rect2i(2, 2, size - 4, size - 4).has_point(cell) or occupied.has(cell):
				continue
			var site := center_of(cell)
			var distance := spawn.distance_to(site)
			# Keep the pod on the high side of the first ridge above the lander.
			var rise := (site - lander_at).abs()
			if distance < 16.0 or distance > 22.0 or site.distance_to(lander_at) < 9.0 or maxf(rise.x, rise.y) > 12.5 * cell_size:
				continue
			var clearance := INF
			for point in trail:
				clearance = minf(clearance, point.distance_to(site))
			var room_gap := INF
			for room in rooms:
				room_gap = minf(room_gap, center_of(room.get_center()).distance_to(site))
			var alignment := spawn.direction_to(site).dot(heading)
			var score := minf(clearance, 11.0) + minf(room_gap, 9.0) + 6.0 * alignment
			score -= absf(distance - 20.0) + 3.0 * int(is_open(cell))
			candidates.append({"at": site, "score": score})
	if candidates.is_empty():
		return
	candidates.sort_custom(func(a, b): return a.score > b.score)
	var original := grid.duplicate()
	var longest := -1
	var chosen: Vector2 = candidates[0].at
	# Carving the sightline can also open a shortcut. Check the finished map,
	# including each side from which someone could approach the capsule.
	var tested: Array[Vector2] = []
	for candidate in candidates:
		var site: Vector2 = candidate.at
		if tested.any(func(other: Vector2): return other.distance_squared_to(site) < 12.0):
			continue
		tested.append(site)
		grid = original.duplicate()
		_cut_ridge(site, fork, spawn)
		var walk_out := distances(start)
		var walk_back := distances(exit)
		var extra := size * size
		var center := cell_at(ridge_pod)
		for y in range(-1, 2):
			for x in range(-1, 2):
				var index := _index(center + Vector2i(x, y))
				if walk_out[index] >= 0 and walk_back[index] >= 0:
					extra = mini(extra, walk_out[index] + walk_back[index] - walk_out[_index(exit)])
		if extra >= 4 and extra < size * size:
			return
		if extra > longest and extra < size * size:
			chosen = ridge_pod
			longest = extra
		if tested.size() >= 16:
			break
	grid = original
	_cut_ridge(chosen, fork, spawn)


func _cut_ridge(site: Vector2, fork: Vector2, spawn: Vector2) -> void:
	ridge_pod = site
	var center := cell_at(site)
	for y in range(-1, 2):
		for x in range(-1, 2):
			_carve(center + Vector2i(x, y))
	for origin in [fork, spawn, lander_at]:
		var count := ceili(ridge_pod.distance_to(origin) / (cell_size * 0.4))
		for i in count:
			var at: Vector2 = origin.lerp(ridge_pod, float(i) / count)
			for corner in [Vector2(-0.45, -0.45), Vector2(0.45, -0.45), Vector2(-0.45, 0.45), Vector2(0.45, 0.45)]:
				_carve(cell_at(at + corner))
	var rise := ridge_pod - lander_at
	grade_axis = Vector2(signf(rise.x), 0.0) if absf(rise.x) > absf(rise.y) else Vector2(0.0, signf(rise.y))
	grade_offset = 4 - floori(lander_at.dot(grade_axis) / cell_size)


## The hull and swept wings occupy the same patch in pathfinding, movement and rendering.
func place_lander(heading: Vector2) -> void:
	var spawn := center_of(start)
	var best := INF
	for room in rooms:
		if not room.has_point(start):
			continue
		var bounds := room.grow(3).intersection(Rect2i(2,2,size-4,size-4))
		for y in range(bounds.position.y,bounds.end.y):
			for x in range(bounds.position.x,bounds.end.x):
				var cell := Vector2i(x,y)
				var at := center_of(cell)
				var delta := at-spawn
				if delta.length() < 3.2 or not is_open(cell) or not line_of_sight(spawn,at):
					continue
				if rooms.any(func(other: Rect2i): return other != room and other.grow(1).has_point(cell)):
					continue
				var blocked_neighbors := 0
				for dy in range(-1,2):
					for dx in range(-1,2):
						blocked_neighbors += int(not is_open(cell+Vector2i(dx,dy)))
				var score := blocked_neighbors*8.0 + absf(delta.normalized().dot(heading)-0.77)*10.0 + absf(delta.length()-5.4)
				if score < best:
					best = score
					lander_at = at
		break
	if not lander_at.is_finite():
		lander_at = spawn - heading*3.4
	lander_bow = lander_at.direction_to(spawn).rotated(0.76)
	var center := cell_at(lander_at)
	for y in range(-1,2):
		for x in range(-1,2):
			var cell := center + Vector2i(x,y)
			if lander_blocks(center_of(cell),0.45):
				lander_cells[cell] = true
	# A landing apron around the entire footprint keeps doors and approach paths open.
	for cell: Vector2i in lander_cells:
		for dy in range(-1,2):
			for dx in range(-1,2):
				_carve(cell + Vector2i(dx,dy))

	_index_hull_edges(center)


## Two open cell centers can still have a wing tip between them.
func _index_hull_edges(center: Vector2i) -> void:
	hull_edges.clear()
	var steps := ceili(cell_size / 0.2)
	for y in range(center.y - 2, center.y + 3):
		for x in range(center.x - 2, center.x + 3):
			var cell := Vector2i(x, y)
			if not is_open(cell) or lander_cells.has(cell):
				continue
			for side in [1, 3]: # right and down, with the reverse link marked below
				var neighbor: Vector2i = cell + NEIGHBORS[side]
				if not is_open(neighbor) or lander_cells.has(neighbor):
					continue
				var start_point := center_of(cell)
				var end_point := center_of(neighbor)
				for i in range(1, steps):
					if lander_blocks(start_point.lerp(end_point, float(i) / steps), 0.45):
						var a := _index(cell)
						var b := _index(neighbor)
						hull_edges[a] = hull_edges.get(a, 0) | (1 << side)
						hull_edges[b] = hull_edges.get(b, 0) | (1 << (side - 1))
						break


func lander_blocks(p: Vector2, radius: float) -> bool:
	var delta := p-lander_at
	if absf(delta.x) > LANDER_BOUND + radius or absf(delta.y) > LANDER_BOUND + radius:
		return false
	var fore := delta.dot(lander_bow)
	var across := absf(delta.cross(lander_bow))
	if fore < STERN - radius or fore > BOW + radius:
		return false
	var half_width := lerpf(BEAM_HALF, NOSE_HALF, clampf((fore - TAPER_START) / TAPER_LENGTH, 0.0, 1.0))
	return across < half_width+radius


func hull_tangent(from: Vector2, radius: float) -> Vector2:
	var offset := from - lander_at
	var fore := offset.dot(lander_bow)
	var lateral := lander_bow.orthogonal()
	if fore < STERN - radius or fore > BOW + radius:
		return lateral
	if fore <= TAPER_START or fore >= TAPER_START + TAPER_LENGTH:
		return lander_bow
	var slope := (NOSE_HALF - BEAM_HALF) / TAPER_LENGTH
	return lander_bow + lateral * signf(offset.dot(lateral)) * slope


## Level alluvial shelves linked by two continuous ramps. Breaks land on cell edges.
func floor_height(p: Vector2) -> float:
	if mission_layout == "listening_yard":
		return 0.25 + clampf((p.y - 57.0) / 12.0, 0.0, 1.0) * 0.65
	var u := fposmod(p.dot(grade_axis) / cell_size + grade_offset, 24.0)
	return 1.9 * clampf(minf((u - 4.0) / 6.0, (20.0 - u) / 5.0), 0.0, 1.0)


## Use both sides of a hoof or landing skid to ease the tilt at the foot of a ramp.
func floor_basis(p: Vector2) -> Basis:
	var grade := (floor_height(p+grade_axis*0.45)-floor_height(p-grade_axis*0.45))/0.9
	var normal := Vector3(-grade_axis.x*grade,1.0,-grade_axis.y*grade).normalized()
	return Basis(Quaternion(Vector3.UP,normal))


func grade_parameters() -> Vector4:
	return Vector4(grade_axis.x, grade_axis.y, grade_offset, cell_size)


func on_floor(p: Vector2, lift := 0.0) -> Vector3:
	return Vector3(p.x, floor_height(p) + lift, p.y)


## On each crossed cell interval both the ray and the floor are straight lines.
func ray_to_floor(origin: Vector3, ray: Vector3, limit: float) -> float:
	var from := Vector2(origin.x,origin.z)
	var heading := Vector2(ray.x,ray.z)
	var speed := heading.dot(grade_axis)
	var coord := from.dot(grade_axis) / cell_size
	var edge := floorf(coord) + 1.0 if speed >= 0.0 else ceilf(coord) - 1.0
	var step := cell_size / maxf(absf(speed),0.000001)
	var next := absf(edge - coord) * step
	var t := 0.0
	var clearance := origin.y - floor_height(from)
	while t < limit:
		var end := minf(limit,next)
		var after := origin.y + ray.y * end - floor_height(from + heading * end)
		if after <= 0.0:
			return lerpf(t,end,clearance / maxf(clearance - after,0.000001))
		clearance = after
		t = end
		next += step
	return INF


## The canyon rim is shared by the wall mesh and the shot trace.
func rim_height(vertex: Vector2i) -> float:
	var swell := sin(vertex.x * 0.213 + cliff_phase) * cos(vertex.y * 0.189 - cliff_phase)
	var bench := smoothstep(-0.53, 0.75, swell + sin((vertex.x + vertex.y) * 0.13) * 0.38)
	var ledge := sin(vertex.x * 0.73 + vertex.y * 0.48 + cliff_phase) * 0.15
	var relief := 0.59 + bench * 1.29 + ledge
	match province:
		"alkali": relief = 0.26 + 0.28*bench + 0.07*ledge
		"alkaline": relief = 1.03 + 1.71*bench + ledge
		"metalloid": relief = 0.49 + 1.16*bench + 0.18*absf(sin(vertex.x*0.44+vertex.y*0.22))
		"carbon": relief = 0.66 + 1.73*pow(absf(sin(vertex.x*0.37-vertex.y*0.24+cliff_phase)),2.3)
		"halogen": relief = 0.24 + 0.42*bench + ledge*0.22
		"noble": relief = 0.28 + 0.57*bench + 0.19*swell
		"radioactive": relief = 0.53 + 0.92*bench + 0.29*absf(ledge)
	return floor_height(Vector2(vertex) * cell_size) + wall_height * relief


func wall_top(at: Vector2) -> float:
	var uv := at / cell_size
	var corner := Vector2i(roundi(uv.x), roundi(uv.y))
	# The grid ray lands on either a vertical or horizontal cell boundary.
	if absf(uv.x - corner.x) <= absf(uv.y - corner.y):
		var a := Vector2i(corner.x, floori(uv.y))
		return lerpf(rim_height(a), rim_height(a + Vector2i.DOWN), uv.y - a.y)
	var a := Vector2i(floori(uv.x), corner.y)
	return lerpf(rim_height(a), rim_height(a + Vector2i.RIGHT), uv.x - a.x)


## Steps from `from` to every open cell (-1 where unreachable), walking between neighboring cells.
func distances(from: Vector2i) -> PackedInt32Array:
	var dist := PackedInt32Array()
	dist.resize(size * size)
	dist.fill(-1)
	if not is_open(from):
		return dist
	# Keep the flood in flat cell indices. It runs while walking, whenever the
	# player's cell changes and a pursuing creature needs a way around cover.
	var unvisited := grid.duplicate()
	for solid: Dictionary in mission_solids:
		if not solid.enabled:
			continue
		var rect: Rect2 = solid.rect
		for y in range(floori(rect.position.y / cell_size), ceili(rect.end.y / cell_size)):
			for x in range(floori(rect.position.x / cell_size), ceili(rect.end.x / cell_size)):
				if x >= 0 and y >= 0 and x < size and y < size:
					unvisited[y * size + x] = 0
	if ridge_pod.is_finite():
		unvisited[_index(cell_at(ridge_pod))] = 0
	for cell: Vector2i in lander_cells:
		if is_open(cell):
			unvisited[_index(cell)] = 0
	var start_index := _index(from)
	dist[start_index] = 0
	unvisited[start_index] = 0
	# A cell away from the map's rim and the hull has all four neighbors and no clipped link,
	# so it can step to them directly. The rest keep the checked steps below.
	var area := unvisited.size()
	var guarded := PackedByteArray()
	guarded.resize(area)
	if area == size * size:
		for i in size:
			guarded[i] = 1
			guarded[area - size + i] = 1
			guarded[i * size] = 1
			guarded[i * size + size - 1] = 1
		for cell: int in hull_edges:
			if cell >= 0 and cell < area:
				guarded[cell] = 1
	else:
		guarded.fill(1)
	# Each cell is queued once at most, so the queue never outgrows the map.
	var queue := PackedInt32Array()
	queue.resize(area + 1)
	queue[0] = start_index
	var offsets := PackedInt32Array([-1, 1, -size, size])
	var head := 0
	var tail := 1
	while head < tail:
		var cell := queue[head]
		head += 1
		var next_distance := dist[cell] + 1
		if guarded[cell] == 0:
			var beside := cell - 1
			if unvisited[beside] == 1:
				unvisited[beside] = 0
				dist[beside] = next_distance
				queue[tail] = beside
				tail += 1
			beside = cell + 1
			if unvisited[beside] == 1:
				unvisited[beside] = 0
				dist[beside] = next_distance
				queue[tail] = beside
				tail += 1
			beside = cell - size
			if unvisited[beside] == 1:
				unvisited[beside] = 0
				dist[beside] = next_distance
				queue[tail] = beside
				tail += 1
			beside = cell + size
			if unvisited[beside] == 1:
				unvisited[beside] = 0
				dist[beside] = next_distance
				queue[tail] = beside
				tail += 1
			continue
		var x := cell % size
		var clipped: int = hull_edges.get(cell, 0)
		for side in 4:
			if clipped & (1 << side):
				continue
			var offset := offsets[side]
			if (offset == -1 and x == 0) or (offset == 1 and x == size - 1):
				continue
			var next := cell + offset
			if next >= 0 and next < area and unvisited[next] == 1:
				unvisited[next] = 0
				dist[next] = next_distance
				queue[tail] = next
				tail += 1
	return dist


## Use the same passable links to follow a field as to build it.
func downhill(cell: Vector2i, field: PackedInt32Array) -> Vector2:
	var index := _index(cell)
	var clipped: int = hull_edges.get(index, 0)
	var best := cell
	var distance := field[index] if is_open(cell) else -1
	for side in 4:
		var neighbor: Vector2i = cell + NEIGHBORS[side]
		# is_open and _index, written out: each pursuing creature follows the field every step.
		if clipped & (1 << side) or neighbor.x < 0 or neighbor.y < 0 or neighbor.x >= size or neighbor.y >= size:
			continue
		var beside := neighbor.y * size + neighbor.x
		if grid[beside] != 1:
			continue
		var steps := field[beside]
		if steps >= 0 and (distance < 0 or steps < distance):
			best = neighbor
			distance = steps
	return center_of(best)


## Distance to a wall, in ground-plane meters. A pitched shot crosses a low rim only when
## it is above the exposed face. Movement and sighting use the ground trace by default.
func ray_to_wall(origin: Vector2, dir: Vector2, max_dist: float, eye_height := -1.0, rise_per_meter := 0.0) -> float:
	# Grid traversal (DDA) in cell units.
	var pos := origin / cell_size
	var c := Vector2i(floori(pos.x), floori(pos.y))
	var step := Vector2i(1 if dir.x >= 0 else -1, 1 if dir.y >= 0 else -1)
	var delta := Vector2(INF if dir.x == 0 else absf(1.0 / dir.x), INF if dir.y == 0 else absf(1.0 / dir.y))
	var side := Vector2(
		((c.x + 1 - pos.x) if dir.x >= 0 else (pos.x - c.x)) * delta.x,
		((c.y + 1 - pos.y) if dir.y >= 0 else (pos.y - c.y)) * delta.y)
	var limit := max_dist / cell_size
	var was_open := is_open(c)
	var t := 0.0
	while t < limit:
		if side.x < side.y:
			t = side.x
			side.x += delta.x
			c.x += step.x
		else:
			t = side.y
			side.y += delta.y
			c.y += step.y
		if t >= limit:
			break
		var open := is_open(c)
		if eye_height < 0.0:
			if not open:
				return t * cell_size
		elif open != was_open:
			var distance := t * cell_size
			if eye_height + distance * rise_per_meter <= wall_top(origin + dir * distance):
				return distance
		was_open = open
	return max_dist


func line_of_sight(a: Vector2, b: Vector2) -> bool:
	if not mission_solids.is_empty() and mission_ray(on_floor(a, 1.0), on_floor(a, 1.0).direction_to(on_floor(b, 1.0)), a.distance_to(b)) < a.distance_to(b) - 0.01:
		return false
	var d := b - a
	var length := d.length()
	if length < 0.001:
		return true
	# ray_to_wall's ground trace, written out here with whole-number cell steps: every awake
	# creature checks its sight of the survivor each step. A wall within the last centimeter
	# still counts as seen, as it does when comparing ray_to_wall's distance.
	var dir := d / length
	var pos := a / cell_size
	var cell_x := floori(pos.x)
	var cell_y := floori(pos.y)
	var step_x := 1 if dir.x >= 0 else -1
	var step_y := 1 if dir.y >= 0 else -1
	var delta := Vector2(INF if dir.x == 0 else absf(1.0 / dir.x), INF if dir.y == 0 else absf(1.0 / dir.y))
	var side := Vector2(
		((cell_x + 1 - pos.x) if dir.x >= 0 else (pos.x - cell_x)) * delta.x,
		((cell_y + 1 - pos.y) if dir.y >= 0 else (pos.y - cell_y)) * delta.y)
	var limit := length / cell_size
	var t := 0.0
	while t < limit:
		if side.x < side.y:
			t = side.x
			side.x += delta.x
			cell_x += step_x
		else:
			t = side.y
			side.y += delta.y
			cell_y += step_y
		if t >= limit:
			break
		if cell_x < 0 or cell_y < 0 or cell_x >= size or cell_y >= size or grid[cell_y * size + cell_x] != 1:
			return t * cell_size >= length - 0.01
	return true


func set_mission_solid(id: String, enabled: bool) -> void:
	for solid: Dictionary in mission_solids:
		if solid.id == id and solid.enabled != enabled:
			solid.enabled = enabled
			mission_revision += 1


func mission_ray(origin: Vector3, direction: Vector3, limit: float) -> float:
	var nearest := limit
	for solid: Dictionary in mission_solids:
		if not solid.enabled:
			continue
		var rect: Rect2 = solid.rect
		var low := Vector3(rect.position.x, floor_height(rect.get_center()) - 0.2, rect.position.y)
		var high := Vector3(rect.end.x, low.y + float(solid.height) + 0.2, rect.end.y)
		var entry := 0.0
		var leave := nearest
		for axis in 3:
			if absf(direction[axis]) < 0.00001:
				if origin[axis] < low[axis] or origin[axis] > high[axis]:
					leave = -1.0
					break
			else:
				var first := (low[axis] - origin[axis]) / direction[axis]
				var second := (high[axis] - origin[axis]) / direction[axis]
				entry = maxf(entry, minf(first, second))
				leave = minf(leave, maxf(first, second))
		if entry <= leave:
			nearest = minf(nearest, entry)
	return nearest
