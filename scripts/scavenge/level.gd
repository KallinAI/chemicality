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
var lander_at := Vector2.INF
var lander_bow := Vector2.RIGHT
var lander_cells := {}
var grid := PackedByteArray()
var rooms: Array[Rect2i] = []
var start := Vector2i.ZERO
var exit := Vector2i.ZERO
## [{"room": index, "kinds": [kind, ...], "cells": [Vector2i, ...]}]: enemies waiting in each room.
var packs: Array = []
## [{"kind": "cache" or "medkit", "cell": Vector2i}]
var pickups: Array = []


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


func _index(c: Vector2i) -> int:
	return c.y * size + c.x


func is_open(c: Vector2i) -> bool:
	return c.x >= 0 and c.y >= 0 and c.x < size and c.y < size and grid[c.y * size + c.x] == 1


func cell_at(p: Vector2) -> Vector2i:
	return Vector2i(floori(p.x / cell_size), floori(p.y / cell_size))


## The four corners of the movement footprint must stay on open cells.
func footprint_open(p: Vector2, radius: float) -> bool:
	var extent := Vector2.ONE * radius
	var first := cell_at(p - extent)
	var last := cell_at(p + extent)
	if first.x < 0 or first.y < 0 or last.x >= size or last.y >= size:
		return false
	var top := first.y * size
	var bottom := last.y * size
	return grid[top + first.x] == 1 and grid[top + last.x] == 1 \
		and grid[bottom + first.x] == 1 and grid[bottom + last.x] == 1


## An entirely open rectangle proves the straight sweep through it is clear.
## Near walls or the lander the caller still checks the individual footprints.
func sweep_bounds_open(a: Vector2, b: Vector2, radius: float) -> bool:
	var padding := Vector2.ONE * (radius + 0.0001)
	var low := a.min(b) - padding
	var high := a.max(b) + padding
	if low.x <= lander_at.x + LANDER_BOUND and high.x >= lander_at.x - LANDER_BOUND \
			and low.y <= lander_at.y + LANDER_BOUND and high.y >= lander_at.y - LANDER_BOUND:
		return false
	var first := cell_at(low)
	var last := cell_at(high)
	if first.x < 0 or first.y < 0 or last.x >= size or last.y >= size:
		return false
	for y in range(first.y, last.y + 1):
		var row := y * size
		for x in range(first.x, last.x + 1):
			if grid[row + x] != 1:
				return false
	return true


func center_of(c: Vector2i) -> Vector2:
	return (Vector2(c) + Vector2(0.5, 0.5)) * cell_size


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


func lander_blocks(p: Vector2, radius: float) -> bool:
	var delta := p-lander_at
	if absf(delta.x) > LANDER_BOUND + radius or absf(delta.y) > LANDER_BOUND + radius:
		return false
	var fore := delta.dot(lander_bow)
	var across := absf(delta.cross(lander_bow))
	if fore < -1.37-radius or fore > 1.95+radius:
		return false
	var half_width := lerpf(1.30,0.18,clampf((fore+0.65)/2.5,0.0,1.0))
	return across < half_width+radius


## Level alluvial shelves linked by two continuous ramps. Breaks land on cell edges.
func floor_height(p: Vector2) -> float:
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


## The canyon rim is shared by the wall mesh and the first-person shot trace.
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
	dist[_index(from)] = 0
	var queue: Array[Vector2i] = [from]
	var head := 0
	while head < queue.size():
		var c := queue[head]
		head += 1
		for d in [Vector2i.LEFT, Vector2i.RIGHT, Vector2i.UP, Vector2i.DOWN]:
			var n: Vector2i = c + d
			if is_open(n) and not lander_cells.has(n) and dist[_index(n)] < 0:
				dist[_index(n)] = dist[_index(c)] + 1
				queue.append(n)
	return dist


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
	var d := b - a
	var length := d.length()
	return length < 0.001 or ray_to_wall(a, d / length, length) >= length - 0.01
