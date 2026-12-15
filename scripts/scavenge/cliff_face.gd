extends RefCounted
## Cleaved mineral beds share a continuous strike around every bank.
## Fractured shoulders remain inside the same solid cells as the route mask.
const Level = preload("res://scripts/scavenge/level.gd")

# Thickness in metres, dip along X and Z, depth of the softer bed beneath a lip.
const BEDS := [
	Vector4(1.03, 0.16, -0.08, 0.22),
	Vector4(1.58, -0.17, 0.21, 0.39),
	Vector4(1.09, 0.11, -0.17, 0.43),
	Vector4(1.28, 1.31, -0.68, 0.26),
	Vector4(1.07, -0.15, -0.46, 0.29),
	Vector4(1.37, -0.63, -0.31, 0.35),
	Vector4(1.34, 0.75, -0.45, 0.27),
	Vector4(1.28, -0.82, 0.13, 0.37),
]
const BED_ROWS := [0.0, 0.12, 0.82, 0.95]
const RECESS := [0.66, 1.0, 0.03, -0.44]
const COLUMNS := 7
# Baked shade where a course ends at the foot or under the shoulder, and on the chipped bevel.
const FOOT_SHADE := Color(0.58, 0.0, 0.58)
const SHOULDER_SHADE := Color(0.967, 0.967, 0.967)
const BEVEL_SHADE := Color(0.96, 0.96, 0.96)
# Floor shade reads cells this far left of the map and `REACH` rows below it.
const MARGIN := 4
const REACH := 4

var level: Level
## Cells and their top-left corners, surveyed once: every face, cap and floor shade reads the
## same rock. Index `origin + y * row_length + x` holds cell or corner (x, y), with a margin
## around the map so that neighbours need no bounds checks.
var row_length: int
var origin: int
## 1 where a cell is rock, including everything outside the map.
var solid := PackedByteArray()
var rims := PackedFloat64Array()
## Height of each rock cell's rim above its own floor.
var reliefs := PackedFloat64Array()
var sides := PackedVector2Array()
var crests := PackedVector3Array()
## 1 at a corner where two banks touch diagonally: its side depends on the cell asking.
var forked := PackedByteArray()

# One face is built at a time, so its working rows are kept between faces.
var _rng := RandomNumberGenerator.new()
var _columns := PackedFloat64Array()
var bracket := Vector3.INF
var _toe := PackedVector3Array()
var _shoulder := PackedVector3Array()
var _normals := PackedVector2Array()
var _projection := PackedFloat32Array()
var _datum := PackedFloat32Array()
var _fold := PackedFloat32Array()
var _hollows := PackedFloat32Array()
var _envelopes := PackedFloat64Array()
var _planes := PackedFloat64Array()
var _heights := PackedFloat64Array()
var _recesses := PackedFloat64Array()
# The last course of the previous bed, then the four courses of the current one.
var _points := PackedVector3Array()
var _shades := PackedColorArray()
var _quad := PackedVector3Array()
var _quad_shades := PackedColorArray()
var _quad_uvs: Array[PackedVector2Array] = []
var _bevel_shades := PackedColorArray()


func _init(ground: Level) -> void:
	level = ground
	row_length = level.size + MARGIN + 1
	origin = row_length + MARGIN
	var cells := row_length * (level.size + REACH + 2)
	solid.resize(cells)
	solid.fill(0)
	rims.resize(cells)
	reliefs.resize(cells)
	sides.resize(cells)
	crests.resize(cells)
	forked.resize(cells)
	forked.fill(0)
	_columns.resize(COLUMNS)
	_columns[0] = 0.0
	_columns[COLUMNS - 1] = 1.0
	_toe.resize(COLUMNS)
	_shoulder.resize(COLUMNS)
	_normals.resize(COLUMNS)
	_projection.resize(COLUMNS)
	_datum.resize(COLUMNS)
	_fold.resize(COLUMNS)
	_hollows.resize(COLUMNS)
	_envelopes.resize(COLUMNS)
	_planes.resize(COLUMNS)
	_heights.resize(BED_ROWS.size())
	_recesses.resize(BED_ROWS.size())
	_points.resize(COLUMNS * (BED_ROWS.size() + 1))
	_shades.resize(COLUMNS * (BED_ROWS.size() + 1))
	_quad.resize(4)
	_quad_shades.resize(4)
	for j in COLUMNS - 1:
		var uvs := PackedVector2Array()
		uvs.resize(4)
		_quad_uvs.append(uvs)
	_bevel_shades.resize(4)
	_bevel_shades.fill(BEVEL_SHADE)


## Rows -1 to `last_row()` must be surveyed in order before any face is built.
func last_row() -> int:
	return level.size + REACH


func survey_row(y: int) -> void:
	var size := level.size
	var index := origin + y * row_length - MARGIN
	for x in range(-MARGIN, size + 1):
		var cell := Vector2i(x, y)
		if not level.is_open(cell):
			solid[index] = 1
			if y >= 0:
				var rim := _eroded_rim(cell)
				rims[index] = rim
				reliefs[index] = rim - level.floor_height(level.center_of(cell))
		elif solid[index - 1] + solid[index - row_length] + solid[index - row_length - 1] > 0:
			# An open cell's corner still carries the rim of the rock beside it.
			rims[index] = _eroded_rim(cell)
		index += 1
	if y < 0 or y > size:
		return
	var phase := level.cliff_phase
	index = origin + y * row_length
	for x in size + 1:
		var inside := Vector2.ZERO
		var banks := 0
		if solid[index - row_length - 1] == 1:
			banks += 1
			inside += Vector2(-0.5, -0.5)
		if solid[index - row_length] == 1:
			banks += 1
			inside += Vector2(0.5, -0.5)
		if solid[index - 1] == 1:
			banks += 1
			inside += Vector2(-0.5, 0.5)
		if solid[index] == 1:
			banks += 1
			inside += Vector2(0.5, 0.5)
		if banks == 2 and inside == Vector2.ZERO:
			forked[index] = 1
		elif banks > 0:
			var side := inside.normalized()
			sides[index] = side
			var at := Vector2(x, y) * level.cell_size
			var rim := at + side * _rim_inset(at, phase)
			crests[index] = Vector3(rim.x, rims[index], rim.y)
		index += 1


func _solid_side(vertex: Vector2i, owner: Vector2i) -> Vector2:
	var index := origin + vertex.y * row_length + vertex.x
	if forked[index] == 1:
		# A diagonal contact belongs to two separate rock banks. Bevel each into its own cell.
		return (Vector2(owner - vertex) + Vector2.ONE * 0.5).normalized()
	return sides[index]


static func _rim_inset(at: Vector2, phase: float) -> float:
	# Broad gullies cross cell boundaries; corners sample the same weathering field.
	var gully := pow(0.5 + 0.5 * sin(at.dot(Vector2(0.47, 0.32)) + phase), 2.0)
	return 0.24 + gully * 0.62 + 0.10 * sin(at.dot(Vector2(1.31, -0.83)))


func _eroded_rim(cell: Vector2i) -> float:
	var at := Vector2(cell) * level.cell_size
	var joint := absf(sin(at.dot(Vector2(0.48, -0.31)) + level.cliff_phase))
	var bench := sin(at.dot(Vector2(0.17, 0.23)) + level.cliff_phase)
	var fin := smoothstep(0.43, 0.98, joint) * smoothstep(-0.56, 0.86, bench)
	var rim := level.rim_height(cell)
	if level.province == "transition":
		var ramp := sin(at.dot(Vector2(0.77, 0.31)) + level.cliff_phase)
		return rim + 2.2 * fin + 0.91 * smoothstep(0.22, 0.93, ramp) - 0.35
	match level.province:
		"alkali":
			return rim + 0.65 * fin + 0.26 * bench
		"alkaline":
			return rim + 0.74 + 1.82 * smoothstep(0.28, 0.76, bench) + 0.38 * fin
		"metalloid":
			return rim + 2.45 * fin + 0.58 * joint
		"halogen":
			return rim + fin + 0.33 * bench
		"carbon":
			return rim + 1.62 * fin + 0.44 * smoothstep(0.0, 0.85, bench)
	return rim + 1.48 * fin + 0.37 * bench


func crest(vertex: Vector2i, owner: Vector2i) -> Vector3:
	var index := origin + vertex.y * row_length + vertex.x
	if forked[index] == 0:
		return crests[index]
	var at := Vector2(vertex) * level.cell_size
	var rim := at + _solid_side(vertex, owner) * _rim_inset(at, level.cliff_phase)
	return Vector3(rim.x, rims[index], rim.y)


func build(st: SurfaceTool, start: Vector2i, end: Vector2i, owner: Vector2i, region: int) -> PackedVector3Array:
	var direction := Vector2(end - start)
	var inward := direction.orthogonal()
	var normal_a := _solid_side(start, owner)
	var normal_b := _solid_side(end, owner)
	var cell_size := level.cell_size
	var at := Vector2(start) * cell_size
	var phase := level.cliff_phase
	var rng := _rng
	rng.seed = hash(Vector3i(start.x + end.x, start.y + end.y, roundi(phase * 1000)))
	var split := rng.randf_range(0.26, 0.72)
	var width := rng.randf_range(0.048, 0.115)
	var gap := 0.045 + 0.88 * pow(rng.randf(), 1.8)
	var lean := rng.randf_range(-0.35, 0.35)
	var slip := rng.randf_range(-0.21, 0.21)
	var debris := rng.randf() < 0.67
	var columns := _columns
	columns[1] = split * 0.46
	columns[2] = split - width
	columns[3] = split
	columns[4] = split + width * 0.85
	columns[5] = lerpf(split, 1.0, 0.57)
	bracket = Vector3.INF
	var closest := 1.0
	var shelf_height := 0.43 + 0.19 * sin(at.x * 3.91 + at.y * 0.78 + phase)
	var bedding: Vector4 = BEDS[region]
	if region == 2:
		gap *= 0.56
	var thickness := bedding.x
	var toe := _toe
	var crown := PackedVector3Array()
	crown.resize(COLUMNS)
	var shoulder := _shoulder
	var normals := _normals
	var projection := _projection
	var datum := _datum
	var fold := _fold
	var hollows := _hollows
	var envelopes := _envelopes
	var planes := _planes
	var crest_a := rims[origin + start.y * row_length + start.x]
	var crest_b := rims[origin + end.y * row_length + end.x]
	var min_bed := INF
	var max_bed := -INF
	# Bed height that lifts a course onto the shoulder of every column.
	var summit := -INF
	for j in COLUMNS:
		var u := columns[j]
		var p := at + direction * (cell_size * u)
		var bank := normal_a.lerp(normal_b, u).normalized()
		if j == 0:
			bank = normal_a
		elif j == COLUMNS - 1:
			bank = normal_b
		var envelope := 4.0 * u * (1.0 - u)
		var cleft := gap if j == 3 else 0.0
		var bend := p.dot(Vector2(0.48, 0.34)) + phase
		# One windward hollow crosses several cells. Its depth and cap line
		# depend only on position at a shared edge, including a diagonal fork.
		var hollow := smoothstep(-0.58, 0.86, sin(bend * 0.71 + 0.52 * sin(p.x * 0.86)))
		var inset := _rim_inset(p, phase) + envelope * (cleft * 0.43 + 0.07 - 0.14 * hollow)
		var flank := 0.0 if u <= split else slip
		var rim := p + bank * inset + direction * (envelope * lean * 0.58)
		var y := lerpf(crest_a, crest_b, u) + envelope * (flank * 0.86 + 0.25 * sin(bend * 2.45) - cleft * 0.89)
		var foot := p + bank * (0.11 + 0.21 * hollow + 0.12 * envelope + cleft * 0.17)
		var base := level.on_floor(foot, -0.14)
		toe[j] = base
		if j == 0 or j == COLUMNS - 1:
			y = crest_a if j == 0 else crest_b
		else:
			y = maxf(y, base.y + 0.36)
		var top := Vector3(rim.x, y, rim.y)
		crown[j] = top
		var wear := minf(inset - 0.045, 0.115 + 0.065 * sin(p.dot(Vector2(0.61, -0.43)) + phase))
		shoulder[j] = top - Vector3(bank.x * wear, wear * 1.17, bank.y * wear)
		normals[j] = bank
		var weights := (bank * bank) * (bank * bank)
		projection[j] = 1.0 + weights.x / maxf(0.001, weights.x+weights.y)
		var dip := p.x*bedding.y + p.y*bedding.z + 0.72*sin(p.dot(Vector2(0.18,-0.14)) + phase)
		dip += 0.12 * sin(p.dot(Vector2(0.52,0.37)) + phase) + envelope * flank * 0.84
		datum[j] = dip
		fold[j] = bend
		hollows[j] = (0.09 + hollow * 0.63) * smoothstep(0.3, 2.5, y - base.y)
		min_bed = minf(min_bed, (base.y - dip) / thickness)
		max_bed = maxf(max_bed, (y - dip) / thickness)
		envelopes[j] = envelope
		planes[j] = slip * (u - split) * envelope
		summit = maxf(summit, shoulder[j].y - datum[j])
	# Finish stores the baked shade and the projection axis. A zero axis uses
	# triplanar mapping on the unaligned talus. Face axes occupy [1, 2].
	for j in COLUMNS - 1:
		var uvs := _quad_uvs[j]
		var near := Vector2(projection[j], datum[j])
		var far := Vector2(projection[j + 1], datum[j + 1])
		uvs[0] = near
		uvs[1] = far
		uvs[2] = far
		uvs[3] = near

	var heights := _heights
	var recesses := _recesses
	for k in BED_ROWS.size():
		recesses[k] = RECESS[k] * bedding.w
	var points := _points
	var shades := _shades
	var quad := _quad
	var quad_shades := _quad_shades
	var wide_joint := gap > 0.19
	var foot_color := Color(0.45, 0.0, 0.0) if region == 2 else FOOT_SHADE
	var group := -1
	var first_course := 2
	# The margin outweighs any rounding in the clamp against the shoulder.
	var clear := summit + 0.000001
	# Bed indices are in world space so a course continues around corners and
	# across a sloping floor. Clamp partial beds exactly onto the foot and cap.
	for bed in range(floori(min_bed - 0.16), ceili(max_bed + 0.16) + 1):
		var bed_bottom := bed + 0.15 * sin(bed * 2.06 + phase)
		var bed_top := bed + 1.0 + 0.15 * sin((bed + 1) * 2.06 + phase)
		# Courses only rise. The first one clear of every shoulder lies along the shoulders,
		# and so would each course after it: none of those would add any rock.
		var courses := BED_ROWS.size()
		for k in BED_ROWS.size():
			heights[k] = lerpf(bed_bottom, bed_top, BED_ROWS[k]) * thickness
			if heights[k] > clear:
				courses = k + 1
				break
		var beat := bed * 2.38
		for j in COLUMNS:
			var foot := toe[j]
			var ridge := shoulder[j]
			var low := foot.y
			var high := ridge.y
			var low_edge := low + 0.001
			var high_edge := high - 0.001
			var level_mark: float = datum[j]
			var slot := COLUMNS + j
			# One strength per bed and column, worked out only where the bed is exposed.
			var bed_strength := -1.0
			var crease := 0.0
			var envelope := 0.0
			var bank := Vector2.ZERO
			for k in courses:
				var y := clampf(level_mark + heights[k], low, high)
				if y < low_edge:
					points[slot] = foot
					shades[slot] = foot_color
				elif y > high_edge:
					points[slot] = ridge
					shades[slot] = SHOULDER_SHADE
				else:
					if bed_strength < 0.0:
						crease = fold[j]
						bed_strength = 0.10 + 0.90 * pow(0.5 + 0.5*sin(beat + crease*0.84), 1.4)
						envelope = envelopes[j]
						bank = normals[j]
					var t := inverse_lerp(low, high, y)
					var recess: float = recesses[k] * bed_strength
					# Let a joint widen, kink and die out where the next bed sheared.
					var joint := 0.0
					if j == 3:
						joint = gap * (0.64 + 0.36 * sin(y*1.61 + crease))
					# A fractured course has a planar setback, rather than a soft
					# continuous wave that rounds the rock into stacked cushions.
					var face_plane := planes[j] + 0.11 * sin(beat + crease)
					var exposed := smoothstep(0.0, 0.38, y-low) * smoothstep(0.0, 0.18, high-y)
					var p := foot.lerp(ridge, t)
					# A narrow hard shelf projects above the wind-cut lower bed.
					var scour := hollows[j] * (1.0 - smoothstep(0.44, 0.76, t))
					var displacement := bank * (recess + joint + face_plane + scour)
					displacement += direction * (envelope * (0.13*sin(y*1.12 + crease) + lean*(t-0.5)*1.35))
					p += Vector3(displacement.x, 0.0, displacement.y) * exposed
					# Measure against the actual cell edge. At a corner, move along
					# the shared bisector so both adjoining faces stay welded.
					var depth := (Vector2(p.x, p.z) - at).dot(inward)
					if depth < 0.025 or depth > cell_size - 0.025:
						var shift := (clampf(depth, 0.025, cell_size - 0.025) - depth) / bank.dot(inward)
						p += Vector3(bank.x, 0.0, bank.y) * shift
					p.y = y
					points[slot] = p
					if j == 1 and absf(t - shelf_height) < closest:
						closest = absf(t - shelf_height)
						bracket = p
					var shade := 0.93 + 0.037*t - (0.23*bed_strength*maxf(RECESS[k],0.0) + joint*0.42 + scour*0.31)*exposed
					shades[slot] = Color(shade, t, shade)
				slot += COLUMNS
		for course in range(first_course, courses + 1):
			# The lip and fracture walls keep a crease. Broad planes share normals.
			var plane_group := 3 if course == 1 else 1
			var slot := course * COLUMNS
			var below := slot - COLUMNS
			var near_moved := not points[slot].is_equal_approx(points[below])
			for j in COLUMNS - 1:
				slot += 1
				below += 1
				var far_moved := not points[slot].is_equal_approx(points[below])
				if near_moved or far_moved:
					var wanted := plane_group + 4 if wide_joint and (j == 2 or j == 3) else plane_group
					if wanted != group:
						st.set_smooth_group(wanted)
						group = wanted
					var uvs := _quad_uvs[j]
					if near_moved and far_moved:
						quad[0] = points[slot - 1]
						quad[1] = points[slot]
						quad[2] = points[below]
						quad[3] = points[below - 1]
						quad_shades[0] = shades[slot - 1]
						quad_shades[1] = shades[slot]
						quad_shades[2] = shades[below]
						quad_shades[3] = shades[below - 1]
						st.add_triangle_fan(quad, uvs, quad_shades)
					elif far_moved:
						st.set_color(shades[slot - 1])
						st.set_uv(uvs[0])
						st.add_vertex(points[slot - 1])
						st.set_color(shades[slot])
						st.set_uv(uvs[1])
						st.add_vertex(points[slot])
						st.set_color(shades[below])
						st.add_vertex(points[below])
					else:
						st.set_color(shades[slot - 1])
						st.set_uv(uvs[0])
						st.add_vertex(points[slot - 1])
						st.set_color(shades[below])
						st.set_uv(uvs[1])
						st.add_vertex(points[below])
						st.set_color(shades[below - 1])
						st.set_uv(uvs[0])
						st.add_vertex(points[below - 1])
				near_moved = far_moved
		if heights[courses - 1] > clear:
			break
		first_course = 1
		var last := BED_ROWS.size() * COLUMNS
		for j in COLUMNS:
			points[j] = points[last + j]
			shades[j] = shades[last + j]
	# A chipped shoulder catches a narrow strip of sky light at the skyline.
	# Round only this bevel, keeping the broad fracture planes below it intact.
	st.set_smooth_group(1)
	for j in COLUMNS - 1:
		quad[0] = crown[j]
		quad[1] = crown[j + 1]
		quad[2] = shoulder[j + 1]
		quad[3] = shoulder[j]
		st.add_triangle_fan(quad, _quad_uvs[j], _bevel_shades)
	if debris:
		_spalls(st, at, direction, split, region)
	st.set_smooth_group(0)
	return crown


## Fallen wedges sit in the recess at the foot of the parent face. Keep the
## whole pile behind the cell boundary so the visible scree preserves clearance.
func _spalls(st: SurfaceTool, at: Vector2, along: Vector2, split: float, region: int) -> void:
	const FOOT := Color(0.50, 0.50, 0.50)
	const BELT := Color(0.90, 0.90, 0.90)
	const TOP := Color(0.95, 0.95, 0.95)
	var rng := _rng
	var cell_size := level.cell_size
	var inward := Vector2(along.y, -along.x)
	# Talus is unaligned: a zero projection axis for every vertex of the pile.
	st.set_uv(Vector2.ZERO)
	for i in rng.randi_range(3, 5):
		var radius := rng.randf_range(0.31, 0.62) * (1.0 if i == 0 else 0.45)
		var depth := radius * rng.randf_range(0.43, 0.73)
		var length := clampf(split*cell_size+rng.randf_range(-0.85,0.85), radius+0.04, cell_size-radius-0.04)
		var center := at + along*length + inward*(depth+rng.randf_range(0.008,0.065))
		var height := radius * rng.randf_range(0.59, 1.38) * (0.69 if region in [3, 6] else 1.0)
		var grade := level.floor_height(center)
		var bottom := PackedVector3Array()
		var belt := PackedVector3Array()
		var top := PackedVector3Array()
		var pitch := rng.randf_range(-0.29,0.34)
		var spin := rng.randf_range(0.0,TAU)
		var count := rng.randi_range(5,7)
		for k in count:
			var angle := spin + (k + rng.randf_range(-0.18,0.18))*TAU/count
			var local := Vector2.from_angle(angle)*rng.randf_range(0.72,1.0)
			var offset := along*local.x*radius + inward*local.y*depth
			var p := center + offset
			bottom.append(Vector3(p.x,grade-0.17,p.y))
			belt.append(Vector3(p.x,grade+height*(0.54 + local.x*pitch),p.y))
			p = center + offset * rng.randf_range(0.61,0.88)
			top.append(Vector3(p.x,grade+height*(0.92 + local.x*pitch + local.y*0.21),p.y))
		for k in count:
			var j := (k+1)%count
			st.set_smooth_group(11+k)
			st.set_color(FOOT)
			st.add_vertex(bottom[k])
			st.set_color(BELT)
			st.add_vertex(belt[j])
			st.set_color(FOOT)
			st.add_vertex(bottom[j])
			st.add_vertex(bottom[k])
			st.set_color(BELT)
			st.add_vertex(belt[k])
			st.add_vertex(belt[j])
			st.add_vertex(belt[k])
			st.set_color(TOP)
			st.add_vertex(top[j])
			st.set_color(BELT)
			st.add_vertex(belt[j])
			st.add_vertex(belt[k])
			st.set_color(TOP)
			st.add_vertex(top[k])
			st.add_vertex(top[j])
		st.set_smooth_group(20)
		for k in range(1,count-1):
			st.add_vertex(top[0])
			st.add_vertex(top[k+1])
			st.add_vertex(top[k])
