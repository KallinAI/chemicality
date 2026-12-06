extends RefCounted
## Exposed banks consist of dipping beds cut by joints. The face and its cap
## share their broken skyline; adjacent faces meet at the same rock column.
const Level = preload("res://scripts/scavenge/level.gd")

# Thickness in metres, dip along X and Z, depth of the softer bed beneath a lip.
const BEDS := [
	Vector4(1.27, 0.04, -0.06, 0.34), # Sandstone
	Vector4(1.82, -0.08, 0.03, 0.17), # Limestone
	Vector4(1.12, 0.29, -0.21, 0.26), # Schist
	Vector4(1.73, -0.07, -0.04, 0.12), # Basalt
]
const BED_ROWS := [0.0, 0.16, 0.68, 0.91]
const RECESS := [0.54, 1.0, 0.08, -0.56]


static func _solid_side(level: Level, vertex: Vector2i, owner: Vector2i) -> Vector2:
	var inside := Vector2.ZERO
	var solid_count := 0
	for offset: Vector2i in [Vector2i(-1,-1), Vector2i(0,-1), Vector2i(-1,0), Vector2i.ZERO]:
		if not level.is_open(vertex + offset):
			solid_count += 1
			inside += Vector2(offset) + Vector2.ONE * 0.5
	# A diagonal contact belongs to two separate rock banks. Bevel each into its own cell.
	if solid_count == 2 and inside == Vector2.ZERO:
		inside = Vector2(owner - vertex) + Vector2.ONE * 0.5
	return inside.normalized()


static func _rim_inset(at: Vector2, phase: float) -> float:
	return 0.60 + 0.14 * sin(at.dot(Vector2(0.37, 0.23)) + phase)


static func crest(level: Level, vertex: Vector2i, owner: Vector2i) -> Vector3:
	var at := Vector2(vertex) * level.cell_size
	var rim := at + _solid_side(level, vertex, owner) * _rim_inset(at, level.cliff_phase)
	return Vector3(rim.x, level.rim_height(vertex), rim.y)


static func build(st: SurfaceTool, level: Level, start: Vector2i, end: Vector2i, owner: Vector2i, geology: int) -> PackedVector3Array:
	var direction := Vector2(end - start)
	var normal_a := _solid_side(level, start, owner)
	var normal_b := _solid_side(level, end, owner)
	var at := Vector2(start) * level.cell_size
	var phase := level.cliff_phase
	var rng := RandomNumberGenerator.new()
	rng.seed = hash(Vector3i(start.x + end.x, start.y + end.y, roundi(phase * 1000)))
	var split := rng.randf_range(0.26, 0.72)
	var width := rng.randf_range(0.048, 0.115)
	var gap := 0.04 + 0.37 * pow(rng.randf(), 1.4)
	var lean := rng.randf_range(-0.35, 0.35)
	var slip := rng.randf_range(-0.21, 0.21)
	var debris := rng.randf() < 0.34
	var columns := [0.0, split * 0.46, split - width, split, split + width * 0.85, lerpf(split, 1.0, 0.57), 1.0]
	var bedding: Vector4 = BEDS[geology]
	var toe := PackedVector3Array()
	var crown := PackedVector3Array()
	var shoulder := PackedVector3Array()
	var normals := PackedVector2Array()
	var projection := PackedFloat32Array()
	var datum := PackedFloat32Array()
	var fold := PackedFloat32Array()
	var crest_a := level.rim_height(start)
	var crest_b := level.rim_height(end)
	var min_bed := INF
	var max_bed := -INF
	for j in columns.size():
		var u: float = columns[j]
		var p := at + direction * (level.cell_size * u)
		var bank := normal_a.lerp(normal_b, u).normalized()
		if j == 0:
			bank = normal_a
		elif j == columns.size()-1:
			bank = normal_b
		var envelope := 4.0 * u * (1.0 - u)
		var cleft := gap if j == 3 else 0.0
		var tilt := bank * (_rim_inset(p, phase) + envelope * (cleft * 0.52 - 0.10))
		var flank := 0.0 if u <= split else slip
		var rim := p + tilt + direction * (envelope * lean * 0.36)
		var y := lerpf(crest_a, crest_b, u) + envelope * (flank * 0.64 - cleft * 0.51)
		var foot := p + bank * (0.14 + (0.47 if debris else 0.15) * envelope + cleft * 0.4)
		toe.append(level.on_floor(foot, -0.08))
		if j == 0 or j == columns.size()-1:
			y = crest_a if j == 0 else crest_b
		crown.append(Vector3(rim.x, y, rim.y))
		var wear := 0.115 + 0.065 * sin(p.dot(Vector2(0.61,-0.43)) + phase)
		shoulder.append(crown[j] - Vector3(bank.x * wear, wear * 1.17, bank.y * wear))
		normals.append(bank)
		var weights := (bank * bank) * (bank * bank)
		projection.append(1.0 + weights.x / maxf(0.001, weights.x+weights.y))
		var dip := p.x*bedding.y + p.y*bedding.z + 0.29*sin(p.dot(Vector2(0.18,-0.14)) + phase)
		dip += 0.12 * sin(p.dot(Vector2(0.52,0.37)) + phase) + envelope * flank * 0.84
		datum.append(dip)
		fold.append(p.dot(Vector2(0.48, 0.34)) + phase)
		min_bed = minf(min_bed, (toe[j].y - dip) / bedding.x)
		max_bed = maxf(max_bed, (y - dip) / bedding.x)

	var previous := PackedVector3Array()
	var previous_finish := PackedVector2Array()
	# Bed indices are in world space so a course continues around corners and
	# across a sloping floor. Clamp partial beds exactly onto the foot and cap.
	for bed in range(floori(min_bed - 0.16), ceili(max_bed + 0.16) + 1):
		var bed_bottom := bed + 0.15 * sin(bed * 2.06 + phase)
		var bed_top := bed + 1.0 + 0.15 * sin((bed + 1) * 2.06 + phase)
		for k in BED_ROWS.size():
			var row := PackedVector3Array()
			var finish := PackedVector2Array()
			var height := lerpf(bed_bottom, bed_top, BED_ROWS[k]) * bedding.x
			for j in columns.size():
				var u: float = columns[j]
				var y := clampf(datum[j] + height, toe[j].y, shoulder[j].y)
				if y < toe[j].y + 0.001:
					row.append(toe[j])
					finish.append(Vector2(0.93, projection[j]))
					continue
				if y > shoulder[j].y - 0.001:
					row.append(shoulder[j])
					finish.append(Vector2(0.967, projection[j]))
					continue
				var t := inverse_lerp(toe[j].y, shoulder[j].y, y)
				var envelope := 4.0 * u * (1.0 - u)
				var cleft := gap if j == 3 else 0.0
				var bed_strength := 0.10 + 0.90 * pow(0.5 + 0.5*sin(bed*2.38 + fold[j]*0.84), 1.4)
				var recess: float = RECESS[k] * bedding.w * bed_strength
				# Let a joint widen, kink and die out where the next bed sheared.
				var joint := cleft * (0.64 + 0.36 * sin(y*1.61 + fold[j]))
				var face_plane := slip * (u - split) * envelope + 0.10 * cos(fold[j] + y*0.36)
				var exposed := smoothstep(0.0, 0.38, y-toe[j].y) * smoothstep(0.0, 0.18, shoulder[j].y-y)
				var p := toe[j].lerp(shoulder[j], t)
				var displacement := normals[j] * (recess + joint + face_plane)
				displacement += direction * (envelope * (0.12*sin(y*1.12 + fold[j]) + lean*(t-0.5)))
				p += Vector3(displacement.x, 0.0, displacement.y) * exposed
				p.y = y
				row.append(p)
				var shade := 0.93 + 0.037*t - (0.13*bed_strength*maxf(RECESS[k],0.0) + joint*0.51)*exposed
				finish.append(Vector2(shade, projection[j]))
			if not previous.is_empty():
				for j in range(columns.size()-1):
					# The lip and fracture walls keep a crease. Broad planes share normals.
					st.set_smooth_group(1 + int(k == 0)*2 + int(gap > 0.19 and (j == 2 or j == 3))*4)
					if not row[j+1].is_equal_approx(previous[j+1]):
						_triangle(st, row[j], row[j+1], previous[j+1], finish[j], finish[j+1], previous_finish[j+1])
					if not row[j].is_equal_approx(previous[j]):
						_triangle(st, row[j], previous[j+1], previous[j], finish[j], previous_finish[j+1], previous_finish[j])
			previous = row
			previous_finish = finish
	# A chipped shoulder catches a narrow strip of sky light at the skyline.
	# Round only this bevel, keeping the broad fracture planes below it intact.
	st.set_smooth_group(1)
	for j in range(columns.size()-1):
		var a := Vector2(0.96, projection[j])
		var b := Vector2(0.96, projection[j+1])
		_triangle(st, crown[j], crown[j+1], shoulder[j+1], a, b, b)
		_triangle(st, crown[j], shoulder[j+1], shoulder[j], a, b, a)
	if debris:
		_spalls(st, level, at, direction, split, geology, rng)
	st.set_smooth_group(0)
	return crown


## Fallen wedges sit in the recess at the foot of the parent face. Keep the
## whole pile behind the cell boundary so the visible scree preserves clearance.
static func _spalls(st: SurfaceTool, level: Level, at: Vector2, along: Vector2, split: float, geology: int, rng: RandomNumberGenerator) -> void:
	const FOOT := Vector2(0.78, 0.0)
	const BELT := Vector2(0.90, 0.0)
	const TOP := Vector2(0.95, 0.0)
	var inward := Vector2(along.y, -along.x)
	for i in rng.randi_range(2, 5):
		var radius := rng.randf_range(0.19, 0.46) * (1.0 if i == 0 else 0.61)
		var depth := radius * rng.randf_range(0.56, 0.86)
		var length := clampf(split*level.cell_size+rng.randf_range(-0.60,0.60), radius+0.04, level.cell_size-radius-0.04)
		var center := at + along*length + inward*(depth+rng.randf_range(0.024,0.17))
		var height := radius * rng.randf_range(0.59, 1.38) * (0.69 if geology == 2 else 1.0)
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
			bottom.append(Vector3(p.x,grade-0.09,p.y))
			belt.append(Vector3(p.x,grade+height*(0.54 + local.x*pitch),p.y))
			p = center + offset * rng.randf_range(0.61,0.88)
			top.append(Vector3(p.x,grade+height*(0.92 + local.x*pitch + local.y*0.21),p.y))
		for k in count:
			var j := (k+1)%count
			st.set_smooth_group(11+k)
			_triangle(st,bottom[k],belt[j],bottom[j],FOOT,BELT,FOOT)
			_triangle(st,bottom[k],belt[k],belt[j],FOOT,BELT,BELT)
			_triangle(st,belt[k],top[j],belt[j],BELT,TOP,BELT)
			_triangle(st,belt[k],top[k],top[j],BELT,TOP,TOP)
		st.set_smooth_group(20)
		for k in range(1,count-1):
			_triangle(st,top[0],top[k+1],top[k],TOP,TOP,TOP)


# Finish stores the baked shade and the projection axis. A zero axis uses
# triplanar mapping on the unaligned talus. Face axes occupy [1, 2].
static func _vertex(st: SurfaceTool, point: Vector3, finish: Vector2) -> void:
	st.set_color(Color(finish.x, finish.x, finish.x))
	st.set_uv(Vector2(finish.y, 0.0))
	st.add_vertex(point)


static func _triangle(st: SurfaceTool, a: Vector3, b: Vector3, c: Vector3, fa: Vector2, fb: Vector2, fc: Vector2) -> void:
	_vertex(st, a, fa)
	_vertex(st, b, fb)
	_vertex(st, c, fc)
