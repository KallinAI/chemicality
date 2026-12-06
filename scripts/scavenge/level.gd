extends RefCounted
## A scavenge run's map: rooms joined by corridors on a square grid, generated from a seed.
## Cells are walls (0) or open floor (1). Positions on the map are Vector2(x, z) in meters, one cell
## being cell_size across, so cell (cx, cy) has its center at ((cx + 0.5) * cell_size, (cy + 0.5) * cell_size).

var size := 33
var cell_size := 2.0
var wall_height := 2.6
var cliff_phase := 0.0
var grid := PackedByteArray()
var rooms: Array[Rect2i] = []
var start := Vector2i.ZERO
var exit := Vector2i.ZERO
## [{"room": index, "kinds": [kind, ...], "cells": [Vector2i, ...]}]: enemies waiting in each room.
var packs: Array = []
## [{"kind": "cache" or "medkit", "cell": Vector2i}]
var pickups: Array = []


static func generate(cfg: Dictionary, seed_value: int):
	var level = new()
	level._build(cfg, seed_value)
	return level


func _build(cfg: Dictionary, seed_value: int) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_value
	size = int(cfg["map_size"])
	cell_size = float(cfg["cell_size"])
	wall_height = float(cfg["wall_height"])
	cliff_phase = float(posmod(seed_value, 887)) * 0.071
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
	# Join rooms in a chain ordered around the map, then add one shortcut for a loop.
	var order := range(rooms.size())
	var mid := Vector2(size, size) / 2.0
	order.sort_custom(func(a, b): return _angle(rooms[a], mid) < _angle(rooms[b], mid))
	for i in order.size() - 1:
		_corridor(_center(rooms[order[i]]), _center(rooms[order[i + 1]]), rng)
	if rooms.size() > 3:
		_corridor(_center(rooms[order[0]]), _center(rooms[order[order.size() / 2]]), rng)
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


func _corridor(a: Vector2i, b: Vector2i, rng: RandomNumberGenerator) -> void:
	var corner := Vector2i(b.x, a.y) if rng.randf() < 0.5 else Vector2i(a.x, b.y)
	for seg in [[a, corner], [corner, b]]:
		var p: Vector2i = seg[0]
		var q: Vector2i = seg[1]
		var step := Vector2i(signi(q.x - p.x), signi(q.y - p.y))
		while true:
			grid[_index(p)] = 1
			if p == q:
				break
			p += step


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


func center_of(c: Vector2i) -> Vector2:
	return (Vector2(c) + Vector2(0.5, 0.5)) * cell_size


## The canyon rim is shared by the wall mesh and the first-person shot trace.
func rim_height(vertex: Vector2i) -> float:
	var broad := sin(vertex.x * 0.61 + cliff_phase) * cos(vertex.y * 0.44 - cliff_phase)
	var rough := sin(vertex.x * 1.93 + vertex.y * 1.23 + cliff_phase)
	return wall_height * (1.20 + 0.29 * broad + 0.09 * rough)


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
			if is_open(n) and dist[_index(n)] < 0:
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
