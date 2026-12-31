extends RefCounted
## The course sculpts the floor grid before the first simulation step.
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
const NEIGHBORS := [Vector2i.LEFT, Vector2i.RIGHT, Vector2i.UP, Vector2i.DOWN]
var hull_edges: Dictionary[int, int] = {}
var grid := PackedByteArray()
var start := Vector2i.ZERO
var exit := Vector2i.ZERO


static func empty(cfg: Dictionary, seed_value: int, region_type: String):
	var level = new()
	level.province = region_type
	level.size = int(cfg.map_size)
	level.cell_size = float(cfg.cell_size)
	level.wall_height = float(cfg.wall_height)
	level.cliff_phase = float(posmod(seed_value, 887)) * 0.071
	level.grid.resize(level.size * level.size)
	return level


func _carve(c: Vector2i) -> void:
	if c.x > 0 and c.y > 0 and c.x < size - 1 and c.y < size - 1:
		grid[_index(c)] = 1


func _index(c: Vector2i) -> int:
	return c.y * size + c.x


func is_open(c: Vector2i) -> bool:
	return c.x >= 0 and c.y >= 0 and c.x < size and c.y < size and grid[c.y * size + c.x] == 1


func cell_at(p: Vector2) -> Vector2i:
	return Vector2i(floori(p.x / cell_size), floori(p.y / cell_size))


## The four corners of the movement footprint must stay on open cells.
func footprint_open(p: Vector2, radius: float) -> bool:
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
	var padding := Vector2.ONE * (radius + 0.0001)
	var low := a.min(b) - padding
	var high := a.max(b) + padding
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

func place_lander(heading: Vector2) -> void:
	var spawn := center_of(start)
	lander_at = spawn - heading * 3.4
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


## Keep a search frontier so nearby pursuers can share just the part of the
## map they need. Whole-map queries use the same links and tie breaking.
class Flow:
	var dist := PackedInt32Array()
	var unvisited := PackedByteArray()
	var guarded := PackedByteArray()
	var queue := PackedInt32Array()
	var head := 0
	var tail := 0


## Steps from `from` to every open cell (-1 where unreachable).
func distances(from: Vector2i) -> PackedInt32Array:
	var search := start_flow(from)
	expand_flow(search)
	return search.dist


func start_flow(from: Vector2i) -> Flow:
	var search := Flow.new()
	var dist := search.dist
	dist.resize(size * size)
	dist.fill(-1)
	if not is_open(from):
		return search
	# Keep the flood in flat cell indices. It runs while walking, whenever the
	# player's cell changes and a pursuing creature needs a way around cover.
	search.unvisited = grid.duplicate()
	var unvisited := search.unvisited
	for cell: Vector2i in lander_cells:
		if is_open(cell):
			unvisited[_index(cell)] = 0
	var start_index := _index(from)
	dist[start_index] = 0
	unvisited[start_index] = 0
	# A cell away from the map's rim and the hull has all four neighbors and no clipped link,
	# so it can step to them directly. The rest keep the checked steps below.
	var area := unvisited.size()
	var guarded := search.guarded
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
	search.queue.resize(area + 1)
	search.queue[0] = start_index
	search.tail = 1
	return search


## Discovery of a cell means all its lower-distance neighbors are known.
func expand_flow(search: Flow, target := -1) -> void:
	var dist := search.dist
	var guarded := search.guarded
	var unvisited := search.unvisited
	var area := unvisited.size()
	var queue := search.queue
	var offsets := PackedInt32Array([-1, 1, -size, size])
	var head := search.head
	var tail := search.tail
	while head < tail and (target < 0 or dist[target] < 0):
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
	search.head = head
	search.tail = tail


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
