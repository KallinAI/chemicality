extends RefCounted
## Eroded towers and natural windows. All near formations sit on solid ground behind the rim.
const Level = preload("res://scripts/scavenge/level.gd")
const FieldPreparation = preload("res://scripts/scavenge/field_preparation.gd")


static func populate(ridges: Node3D, level: Level, seed_value: int, material: Material, province: String, prep: FieldPreparation) -> void:
	var sectors: Dictionary[Vector2i, SurfaceTool] = {}
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_value + 18487
	var span := level.size * level.cell_size
	var center := Vector2.ONE * span * 0.5
	var marks: Array[Vector2] = []
	prep.progress.emit("Surveying ridges…")
	for i in 200:
		var cell := Vector2i(rng.randi_range(1,level.size-2),rng.randi_range(1,level.size-2))
		var at := level.center_of(cell)
		if level.is_open(cell) or marks.any(func(p: Vector2): return p.distance_squared_to(at) < 35.0):
			continue
		# Keep overhangs and their feet entirely behind the playable cliff faces.
		var neighbors := 0
		for y in range(-1,2):
			for x in range(-1,2):
				neighbors += int(level.is_open(cell + Vector2i(x,y)))
		if neighbors > 0:
			continue
		if marks.size() >= 11:
			break
		marks.append(at)
		if not await prep.checkpoint():
			return
		var height := rng.randf_range(3.1,7.1) + level.rim_height(cell) * 0.75
		_formation(province, _sector(sectors, at), at, Vector2(rng.randf_range(1.25,2.35),rng.randf_range(1.0,2.0)), height, rng)
	for i in 23:
		prep.progress.emit("Surveying the horizon  %d / 23" % (i + 1))
		if not await prep.checkpoint():
			return
		var angle := (i + rng.randf_range(-0.28,0.28)) * TAU / 23.0
		var radial := Vector2.from_angle(angle)
		var radius := span * 0.5 / maxf(absf(radial.x),absf(radial.y))
		var at := center + radial * (radius + rng.randf_range(6.0,13.0))
		var height := rng.randf_range(6.0,10.0) if i % 4 != 0 else rng.randf_range(13.0,20.0)
		var stone := _sector(sectors, at)
		if (province == "alkaline" and i % 7 == 2) or (province == "transition" and i % 11 == 2):
			_arch(stone, at - radial * 2.8, radial.orthogonal(), rng)
		else:
			_formation(province,stone,at,Vector2(rng.randf_range(5.0,14.5),rng.randf_range(3.9,8.5)),height,rng)
	# Keep the continuous distant skyline together. Each nearer formation belongs
	# to one sector so turning away culls its geometry without splitting its normals.
	var skyline := SurfaceTool.new()
	skyline.begin(Mesh.PRIMITIVE_TRIANGLES)
	for band in 2:
		await _range(skyline,center,span,band,rng.randf_range(0.0,TAU),province,prep)
		if prep.cancelled:
			return
	var surfaces := sectors.values()
	surfaces.append(skyline)
	for surface: SurfaceTool in surfaces:
		if not await prep.checkpoint():
			return
		prep.add_terrain_faces(surface.commit_to_arrays()[Mesh.ARRAY_VERTEX])
		if not await prep.checkpoint():
			return
		surface.generate_normals()
		surface.index()
		surface.set_material(material)
		var ridge := MeshInstance3D.new()
		ridge.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		ridge.mesh = surface.commit()
		ridges.add_child(ridge)


static func _sector(sectors: Dictionary[Vector2i, SurfaceTool], at: Vector2) -> SurfaceTool:
	var key := Vector2i((at / 20.0).floor())
	if not sectors.has(key):
		var surface := SurfaceTool.new()
		surface.begin(Mesh.PRIMITIVE_TRIANGLES)
		sectors[key] = surface
	return sectors[key]


## Join two closed rings of rock with a pair of triangles per side, each wound toward its
## entry in `faces`. The caller sets the shade the band shares. Normals are generated per sector.
static func _band(st: SurfaceTool, lower: PackedVector3Array, upper: PackedVector3Array, faces: PackedVector3Array) -> void:
	var count := lower.size()
	var quad := PackedVector3Array()
	quad.resize(4)
	for i in count:
		var j := (i+1)%count
		var a := lower[i]
		var b := lower[j]
		var c := upper[j]
		var d := upper[i]
		var face := faces[i]
		var diagonal := c-a
		var first := diagonal.cross(b-a).dot(face) < 0
		var second := (d-a).cross(diagonal).dot(face) < 0
		if first or second:
			st.add_vertex(a)
			st.add_vertex(c if first else b)
			st.add_vertex(b if first else c)
			st.add_vertex(a)
			st.add_vertex(d if second else c)
			st.add_vertex(c if second else d)
		else:
			quad[0] = a
			quad[1] = b
			quad[2] = c
			quad[3] = d
			st.add_triangle_fan(quad)


## Close a ring onto one point with triangles wound to face the sky.
static func _cap(st: SurfaceTool, ring: PackedVector3Array, apex: Vector3, value: float) -> void:
	st.set_color(Color(value,value,value))
	var count := ring.size()
	for i in count:
		var a := ring[i]
		var b := ring[(i+1)%count]
		st.add_vertex(a)
		if (apex-a).cross(b-a).dot(Vector3.UP) < 0:
			st.add_vertex(apex)
			st.add_vertex(b)
		else:
			st.add_vertex(b)
			st.add_vertex(apex)


## (Height, radius) sections for the exposed bedrock of each province.
## Returning inward and down at the mouth leaves the volcanic vents hollow.
const SECTIONS := {
	"alkali": [[-.05,1.1],[.19,1.04],[.21,.82],[.49,.78],[.51,.64],[.75,.61],[.77,.42],[.98,.40],[1,.32]],
	"alkaline": [[-.05,1.1],[.12,.78],[.44,.65],[.54,.72],[.72,.45],[.9,.34],[1,.13]],
	"metalloid": [[-.06,1.0],[.12,.88],[.73,.83],[.79,.85],[.81,.81],[1,.045]],
	"carbon": [[-.04,1.0],[.22,.95],[.31,.80],[.52,.79],[.67,.61],[.83,.54],[.94,.43],[1,.22]],
	"halogen": [[-.12,1.08],[.18,1],[.53,.84],[.76,.61],[.94,.34],[1,.14]],
	"noble": [[-.06,1.02],[.15,.82],[.42,.60],[.72,.43],[.91,.31],[1,.18]],
	"radioactive": [[-.04,1.1],[.16,.82],[.39,.58],[.70,.41],[.91,.32],[1,.28],[.96,.21],[.70,.14],[.63,.065]],
}

static func _formation(province: String, st: SurfaceTool, at: Vector2, radii: Vector2, h: float, rng: RandomNumberGenerator) -> void:
	if not SECTIONS.has(province):
		_stack(st,at,radii,h,rng)
		return
	var phase := rng.randf_range(0.0,TAU)
	var spin := phase
	var lean := Vector2.ZERO
	var sides := 27
	match province:
		"alkali": h *= 0.18
		"alkaline":
			h *= 1.16
			radii *= Vector2(.81,.73)
		"metalloid":
			sides = 6
			lean = Vector2.from_angle(0.38+0.6*sin(phase))*radii.x*.59
			st.set_smooth_group(4294967295)
		"carbon":
			spin = 0.57+sin(phase)*0.15
			radii *= Vector2(1.18,0.40)
			lean = Vector2(-.39,.84)*minf(h*.27,radii.x*.72)
		"halogen": h *= 0.21
		"noble": h *= 0.40
		"radioactive": h *= 0.82
	# Every section meets the same erosion along a bearing: work each bearing out once.
	var spreads := PackedVector2Array()
	var scours := PackedFloat64Array()
	var ripples := PackedFloat64Array()
	var lips := PackedFloat64Array()
	for i in sides:
		var a := TAU*i/sides
		spreads.append(Vector2.from_angle(a)*radii)
		scours.append(1.0 + 0.09*cos(3*a+phase))
		ripples.append(7*a+phase)
		lips.append(1.0 + 0.08*cos(a+phase) + 0.04*cos(3*a+phase))
	var previous := PackedVector3Array()
	var faces := PackedVector3Array()
	faces.resize(sides)
	var sections: Array = SECTIONS[province]
	for k in sections.size():
		var t: float = sections[k][0]
		var radius: float = sections[k][1]
		var inner := province == "radioactive" and k>=6
		var twist := t*.38
		var drift := lean*t
		var rise := h*t
		var row := PackedVector3Array()
		row.resize(sides)
		for i in sides:
			var erosion := scours[i] + 0.055*sin(ripples[i]+twist)
			var edge := (spreads[i]*radius*erosion).rotated(spin)+drift
			var point := Vector3(at.x+edge.x,rise*lips[i],at.y+edge.y)
			row[i] = point
			var face := Vector3(point.x-at.x,0,point.z-at.y).normalized()
			if inner: face = Vector3.UP if k==6 else -face
			faces[i] = face
		if k > 0:
			var value := 0.66 if inner else 0.86 + 0.10*t
			st.set_color(Color(value,value,value))
			_band(st,previous,row,faces)
		previous=row
	var center := Vector3.ZERO
	for point in previous: center+=point
	center /= sides
	_cap(st,previous,center,0.88)
	st.set_smooth_group(0)


static func _stack(st: SurfaceTool, at: Vector2, radii: Vector2, h: float, rng: RandomNumberGenerator) -> void:
	# Asymmetric beds wrap a continuous eroded outline. Distinct shallow grooves
	# across each buttress catch low sunlight, even against the skyline.
	var count := 40
	var phase := rng.randf_range(0.0,TAU)
	var wind := rng.randf_range(0.0,TAU)
	var lean := Vector2.from_angle(wind) * radii * rng.randf_range(0.08,0.38)
	var blunt := rng.randf_range(0.28,0.81)
	var pitch := rng.randf_range(-0.13,0.16)
	var beds := rng.randi_range(3,6)
	# The grooves, buttresses and gullies keep their bearing up the whole stack:
	# work each bearing out once and let every bed reuse it.
	var grooves := PackedFloat64Array()
	var seams := PackedFloat64Array()
	var spreads := PackedVector2Array()
	var tops := PackedFloat64Array()
	for i in count:
		var a := TAU*i/count
		var radial := Vector2.from_angle(a)
		grooves.append(8*a+0.92*sin(3*a+phase))
		var shoulder := 0.94+0.15*sin(3*a+phase)+0.10*cos(5*a-wind)
		seams.append(0.49*cos(2*a+wind))
		spreads.append(radial*radii*shoulder)
		# Dip, cross-cutting gullies, and a rounded crown break up the tabletop.
		tops.append(0.98 + pitch*radial.x + 0.045*sin(3*a+wind) + 0.028*cos(7*a+phase))
	var previous := PackedVector3Array()
	var faces := PackedVector3Array()
	faces.resize(count)
	for k in 31:
		var t := k / 30.0
		var bed_angle := t * beds * TAU
		var bed_width := lerpf(1.0,blunt,pow(t,0.52)) + 0.24*pow(1.0-t,5.0)
		var taper := 1.0 - 0.48*smoothstep(0.90,1.0,t)
		var course := t*0.71
		var drift := lean*t
		var row := PackedVector3Array()
		row.resize(count)
		for i in count:
			var groove := 0.5+0.5*cos(grooves[i]+course)
			var seam := smoothstep(-0.34,0.39,sin(bed_angle+seams[i]))
			var width := (bed_width + (0.049*seam - groove*groove*0.082)) * taper
			var offset := spreads[i]*width+drift
			var top := t*tops[i]
			var point := Vector3(at.x+offset.x,(top-0.035)*h,at.y+offset.y)
			row[i] = point
			faces[i] = Vector3(point.x-at.x,0,point.z-at.y).normalized()
		if k > 0:
			var light := 0.92-0.10*maxf(0.0,cos(bed_angle))
			st.set_color(Color(light,light,light))
			_band(st,previous,row,faces)
		previous = row
	var crown := Vector3(at.x+lean.x,h*1.028,at.y+lean.y)
	_cap(st,previous,crown,1.0)


static func _arch(st: SurfaceTool, at: Vector2, across: Vector2, rng: RandomNumberGenerator) -> void:
	var side := across.orthogonal()
	var half_span := rng.randf_range(4.5,7.0)
	var height := rng.randf_range(11.0,16.0)
	var previous := PackedVector3Array()
	var faces := PackedVector3Array()
	faces.resize(9)
	st.set_color(Color(0.87,0.87,0.87))
	for i in 19:
		var angle := PI * i / 18.0
		var along := cos(angle)*half_span + sin(angle*2.0)*1.14 + sin(angle)*1.13
		var crown := pow(maxf(0.0,sin(angle)),0.54)*height*(0.93+0.072*cos(angle*2.0+0.74))
		var thickness := 1.14 + absf(cos(angle))*1.80 + 0.41*cos(angle*3.0+0.3) + 0.16*sin(angle*8.0)
		var ring := PackedVector3Array()
		for j in 9:
			var a := TAU*j/9.0
			var shift := cos(a)*thickness
			var p := at + across*(along+cos(angle)*shift) + side*sin(a)*thickness*1.34
			ring.append(Vector3(p.x,crown+sin(angle)*shift,p.y))
		if i > 0:
			for j in 9:
				var a := TAU*(j+0.5)/9.0
				var horiz := across*cos(angle)*cos(a) + side*sin(a)
				faces[j] = Vector3(horiz.x,sin(angle)*cos(a),horiz.y)
			_band(st,previous,ring,faces)
		previous = ring

static func _range(st: SurfaceTool, center: Vector2, span: float, band: int, phase: float, province: String, prep: FieldPreparation) -> void:
	# Every bearing climbs the same ten steps from the foot of the range to its crest.
	var ribs := PackedFloat64Array()
	var runs := PackedFloat64Array()
	var arcs := PackedFloat64Array()
	var climbs := PackedFloat64Array()
	var grains := PackedFloat64Array()
	for j in 10:
		var t := j/9.0
		ribs.append(t*2.1)
		runs.append(t*14.0)
		arcs.append(sin(PI*t))
		climbs.append(pow(t,0.87))
		grains.append(t*5.1)
	var previous := PackedVector3Array()
	var quad := PackedVector3Array()
	quad.resize(4)
	# The whole range shares one distant shade.
	st.set_color(Color(0.89,0.89,0.15))
	for i in 321:
		if i % 16 == 0:
			if not await prep.checkpoint():
				return
		var a := TAU*(i%320)/320.0
		var ray := Vector2.from_angle(a)
		var fold := a*7.0+sin(a*3.0+phase)*1.9+phase
		var crest := 0.5+0.5*cos(fold)
		var saddle := absf(sin(13.0*a+phase+sin(5.0*a)))
		var tooth := sin(61.0*a+1.3*sin(17.0*a+phase)) + sin(37.0*a-phase)
		var height := (5.5+crest*9.0+3.4*saddle+0.72*tooth)*(1.0+band*0.47)
		match province:
			"alkali": height *= 0.35
			"halogen": height *= 0.27
			"noble": height *= 0.42
			"carbon": height *= 0.52 + 0.68*absf(sin(a*9.0+phase))
			"metalloid": height *= 0.68 + 0.32*absf(sin(13*a+phase))
			"radioactive": height = (7.0+minf(crest*crest,0.81)*9.0+1.1*tooth+saddle)*(1.0+band*.39)
		var foot := span*0.5/maxf(absf(ray.x),absf(ray.y))+18.0+band*14.0
		var rib_at := 25.0*a+phase+1.55*sin(9.0*a)
		var shelf := crest*4.0
		var grain_at := 14.0*a
		var points := PackedVector3Array()
		points.resize(10)
		for j in 10:
			var rib := cos(rib_at+ribs[j])
			var gully := pow(0.5+0.5*rib,3.0)
			var arc := arcs[j]
			var range_at := foot + runs[j] + shelf - gully*arc*5.8
			var relief := height*climbs[j] + arc*(rib*2.6 + sin(grain_at+grains[j]))
			var p := center+ray*range_at
			points[j] = Vector3(p.x,relief,p.y)
		if not previous.is_empty():
			var face := Vector3(-ray.x,0,-ray.y)
			for j in 9:
				var corner := previous[j]
				var b := points[j]
				var c := points[j+1]
				var d := previous[j+1]
				var diagonal := c-corner
				var first := diagonal.cross(b-corner).dot(face) < 0
				var second := (d-corner).cross(diagonal).dot(face) < 0
				if first or second:
					st.add_vertex(corner)
					st.add_vertex(c if first else b)
					st.add_vertex(b if first else c)
					st.add_vertex(corner)
					st.add_vertex(d if second else c)
					st.add_vertex(c if second else d)
				else:
					quad[0] = corner
					quad[1] = b
					quad[2] = c
					quad[3] = d
					st.add_triangle_fan(quad)
		previous = points
