extends RefCounted
## Geometry is authored in metres. Large forms remain in the collision mask;
## all walkable deposits are shallower than a boot sole.
const Level = preload("res://scripts/scavenge/level.gd")
const FieldPreparation = preload("res://scripts/scavenge/field_preparation.gd")
const ALLOY = preload("res://assets/art/scavenge/crash-alloy.gdshader")
const WEAR = preload("res://assets/art/scavenge/armor-wear-v1.png")
const PLATING = preload("res://assets/art/scavenge/field/survey-plating.jpg")
const CARDINAL := [Vector2i.LEFT, Vector2i.RIGHT, Vector2i.UP, Vector2i.DOWN]


static func populate(scene: Node3D, level: Level, seed_value: int, rock: Material, prep: FieldPreparation) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_value + 94183
	var sectors := {}
	var fragments: Array[Vector4] = []
	var candidates := 0
	var lodged_slabs := 0
	for y in range(1, level.size - 1):
		if not await prep.checkpoint():
			return
		for x in range(1, level.size - 1):
			var cell := Vector2i(x, y)
			if not level.is_open(cell):
				continue
			var center := level.center_of(cell)
			for side: Vector2i in CARDINAL:
				if level.is_open(cell + side):
					continue
				var inward := Vector2(side)
				var along := inward.orthogonal()
				var edge := center + inward * level.cell_size * 0.5
				var collect := 0.5 + 0.5 * sin(edge.dot(Vector2(0.23, -0.31)) + level.cliff_phase)
				var st := _sector(sectors, edge)
				# Slabs detached from the face still sit entirely behind its mask.
				if collect > 0.42 and (x + y) % 3 == 0 and lodged_slabs < 140:
					var p := edge + inward * 0.42
					var basis := Basis(Vector3.UP, atan2(inward.x, inward.y))
					_stone(st, Transform3D(basis, level.on_floor(p, -0.035)), Vector3(0.78, rng.randf_range(0.28, 0.84), 0.38), rng)
					lodged_slabs += 1
				for i in int(3 + collect * 8):
					var reach := pow(rng.randf(), 2.0) * (0.69 + collect * 0.72)
					var p := edge + along * rng.randf_range(-0.94, 0.94) - inward * reach
					if p.distance_to(level.center_of(level.start)) < 1.5 or p.distance_to(level.center_of(level.exit)) < 1.5:
						continue
					var radius := rng.randf_range(0.066, 0.23) * (1.0 - reach * 0.48)
					candidates += 1
					var deposit := Vector4(p.x,p.y,radius,rng.randf_range(0.45,1.3))
					if fragments.size() < 620:
						fragments.append(deposit)
					else:
						# Reservoir sampling keeps the detail budget spread over the
						# whole map instead of exhausting it before the spawn rows.
						var replace := rng.randi_range(0,candidates-1)
						if replace < fragments.size():
							fragments[replace] = deposit
	for i in fragments.size():
		if i%80 == 0 and not await prep.checkpoint():
			return
		var deposit := fragments[i]
		var p := Vector2(deposit.x,deposit.y)
		var frame := Transform3D(level.floor_basis(p) * Basis(Vector3.UP,rng.randf_range(0.0,TAU)),level.on_floor(p,-0.006))
		_stone(_sector(sectors,p),frame,Vector3(deposit.z,minf(deposit.z*0.40,0.043),deposit.z*deposit.w),rng)
	for st: SurfaceTool in sectors.values():
		if not await prep.checkpoint():
			return
		_commit(scene, st, rock, prep, "TalusAndGravel")
	var wreck := _surface()
	_wreck(wreck, level)
	var lander := Node3D.new()
	lander.name = "GroundedLander"
	lander.position = level.on_floor(level.lander_at,-0.015)
	lander.basis = level.floor_basis(level.lander_at) * Basis.from_euler(Vector3(-0.025,atan2(-level.lander_bow.x,-level.lander_bow.y),-0.025))
	scene.add_child(lander)
	# RidgeView attaches the home relay in the lander's original local frame.
	# Screen preparation traces these children once after that attachment.
	var hull := _commit(lander, wreck, alloy(), prep, "KestrelDescentWreck", false)
	hull.transform = lander.transform.affine_inverse()


static func alloy(portable := false) -> ShaderMaterial:
	var metal := ShaderMaterial.new()
	metal.shader = ALLOY
	metal.set_shader_parameter("wear", WEAR)
	metal.set_shader_parameter("plates", PLATING)
	metal.set_shader_parameter("portable", portable)
	return metal


static func _surface() -> SurfaceTool:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	return st


static func _sector(sectors: Dictionary, at: Vector2) -> SurfaceTool:
	var key := Vector2i((at / 16.0).floor())
	if not sectors.has(key):
		sectors[key] = _surface()
	return sectors[key]


static func _commit(scene: Node3D, st: SurfaceTool, material: Material, prep: FieldPreparation, label: String, collision := true) -> MeshInstance3D:
	var arrays := st.commit_to_arrays()
	if arrays.is_empty() or arrays[Mesh.ARRAY_VERTEX] == null or arrays[Mesh.ARRAY_VERTEX].is_empty():
		return null
	if collision:
		prep.add_terrain_faces(arrays[Mesh.ARRAY_VERTEX])
	st.index()
	st.set_material(material)
	var mesh := MeshInstance3D.new()
	mesh.name = label
	mesh.set_meta("authored_environment", true)
	mesh.mesh = st.commit()
	scene.add_child(mesh)
	return mesh


static func _tri(st: SurfaceTool, frame: Transform3D, a: Vector3, b: Vector3, c: Vector3, color: Color) -> void:
	var va := frame * a
	var vb := frame * b
	var vc := frame * c
	st.set_color(color)
	st.set_uv(Vector2.ZERO)
	st.set_normal((vc - va).cross(vb - va).normalized())
	st.add_vertex(va)
	st.add_vertex(vb)
	st.add_vertex(vc)


static func _quad(st: SurfaceTool, frame: Transform3D, a: Vector3, b: Vector3, c: Vector3, d: Vector3, color: Color) -> void:
	_tri(st, frame, a, b, c, color)
	_tri(st, frame, a, c, d, color)


static func _box(st: SurfaceTool, frame: Transform3D, at: Vector3, size: Vector3, color: Color) -> void:
	var p := size * 0.5
	var corners := [Vector3(-p.x,-p.y,-p.z), Vector3(p.x,-p.y,-p.z), Vector3(p.x,p.y,-p.z), Vector3(-p.x,p.y,-p.z),
		Vector3(-p.x,-p.y,p.z), Vector3(p.x,-p.y,p.z), Vector3(p.x,p.y,p.z), Vector3(-p.x,p.y,p.z)]
	for ids in [[0,1,2,3],[5,4,7,6],[4,0,3,7],[1,5,6,2],[3,2,6,7],[4,5,1,0]]:
		_quad(st, frame, corners[ids[0]]+at, corners[ids[1]]+at, corners[ids[2]]+at, corners[ids[3]]+at, color)


static func _beam(st: SurfaceTool, frame: Transform3D, a: Vector3, b: Vector3, width: float, color: Color) -> void:
	var axis := b - a
	var pose := frame * Transform3D(Basis(Quaternion(Vector3.UP, axis.normalized())), (a+b)*0.5)
	_box(st, pose, Vector3.ZERO, Vector3(width, axis.length(), width), color)


static func _plate(st: SurfaceTool, frame: Transform3D, size: Vector2, color: Color) -> void:
	var w := size.x*0.5
	var h := size.y*0.5
	var cut := minf(w,h)*0.16
	var outline := [Vector2(-w+cut,-h),Vector2(w-cut,-h),Vector2(w,-h+cut),Vector2(w,h-cut),Vector2(w-cut,h),Vector2(-w+cut,h),Vector2(-w,h-cut),Vector2(-w,-h+cut)]
	for i in 8:
		var a: Vector2 = outline[i]
		var b: Vector2 = outline[(i+1)%8]
		_quad(st,frame,Vector3(a.x,a.y,-0.012),Vector3(b.x,b.y,-0.012),Vector3(b.x,b.y,0.012),Vector3(a.x,a.y,0.012),color.darkened(0.18))
	for i in range(1,7):
		var a: Vector2 = outline[0]
		var b: Vector2 = outline[i]
		var c: Vector2 = outline[i+1]
		_tri(st,frame,Vector3(a.x,a.y,-0.012),Vector3(b.x,b.y,-0.012),Vector3(c.x,c.y,-0.012),color)
		_tri(st,frame,Vector3(a.x,a.y,0.012),Vector3(c.x,c.y,0.012),Vector3(b.x,b.y,0.012),color)


static func _tube(st: SurfaceTool, frame: Transform3D, a: Vector3, b: Vector3, radius: float, color: Color) -> void:
	var axis := (b - a).normalized()
	var u := axis.cross(Vector3.UP if absf(axis.y) < 0.96 else Vector3.RIGHT).normalized()
	var v := axis.cross(u)
	for i in 8:
		var angle := TAU * i / 8.0
		var next := TAU * (i+1) / 8.0
		var p := (u*cos(angle)+v*sin(angle))*radius
		var q := (u*cos(next)+v*sin(next))*radius
		_quad(st, frame, a+p, b+p, b+q, a+q, color)
		_tri(st, frame, a, a+q, a+p, color.darkened(0.24))
		_tri(st, frame, b, b+p, b+q, color)


static func _stone(st: SurfaceTool, frame: Transform3D, size: Vector3, rng: RandomNumberGenerator) -> void:
	var bottom := PackedVector3Array()
	var top := PackedVector3Array()
	var shift := rng.randf_range(-0.20,0.20)
	for i in 5:
		var angle := TAU * i / 5.0
		var radius := rng.randf_range(0.76,1.0)
		bottom.append(Vector3(cos(angle)*size.x, 0, sin(angle)*size.z)*radius)
		top.append(Vector3(cos(angle)*size.x*0.74+size.x*shift, size.y*rng.randf_range(0.65,1.0), sin(angle)*size.z*0.71)*radius)
	var color := Color.WHITE * rng.randf_range(0.72,0.96)
	for i in 5:
		_quad(st, frame, bottom[i], bottom[(i+1)%5], top[(i+1)%5], top[i], color)
	for i in range(1,4):
		_tri(st, frame, top[0], top[i], top[i+1], color)


static func _exhaust(st: SurfaceTool, frame: Transform3D) -> void:
	# The survey ship's single flared exhaust was driven back into the shell.
	# Its outer rim must remain inside the grounded stern (z = -1.37).
	var soot := Color("#110e14")
	var graphite := Color("#303234")
	var steel := Color("#73746a")
	var copper := Color("#d56029")
	var collar := frame.translated_local(Vector3(0.0, 0.758, 0.0))
	var profile := [Vector2(0.51,-1.135), Vector2(0.505,-1.271), Vector2(0.472,-1.326),
		Vector2(0.394,-1.339), Vector2(0.373,-1.316), Vector2(0.289,-1.272), Vector2(0.269,-1.289), Vector2(0.115,-1.274)]
	var finishes := [graphite, steel, graphite, steel, soot, Color("#ad542c", 0.73), soot]
	for j in 16:
		var angle := j * TAU / 16.0
		var a := Vector3(cos(angle), sin(angle), 0)
		var b := Vector3(cos(angle + TAU / 16.0), sin(angle + TAU / 16.0), 0)
		for i in range(profile.size() - 1):
			var p: Vector2 = profile[i]
			var q: Vector2 = profile[i+1]
			var color: Color = finishes[i]
			if i == 1 and j % 4 == 1:
				color = copper
			var v := Vector3.BACK * p.y
			var w := Vector3.BACK * q.y
			_quad(st, collar, v + a * p.x, v + b * p.x, w + b * q.x, w + a * q.x, color)
		var hub := Vector3.FORWARD * 1.274
		_tri(st, collar, hub, hub + b * 0.115, hub + a * 0.115, graphite)
		_tri(st, collar, hub + a * 0.12, hub + b * 0.125, Vector3.FORWARD * 1.295 + b * 0.254, steel.darkened(0.34))
		_beam(st, collar, a * 0.391 + Vector3.FORWARD * 1.34, a * 0.47 + Vector3.FORWARD * 1.33, 0.018, soot)
		_beam(st, collar, a * 0.286 + Vector3.FORWARD * 1.28, a * 0.355 + Vector3.FORWARD * 1.319, 0.017, graphite)
		if j % 2 == 0:
			_beam(st, collar, a * 0.506 + Vector3.FORWARD * 1.16, a * 0.489 + Vector3.FORWARD * 1.29, 0.06, steel)
			var rivet := a * 0.437
			_tube(st, collar, rivet + Vector3.FORWARD * 1.33, rivet + Vector3.FORWARD * 1.356, 0.016, steel)


static func _wreck(st: SurfaceTool, level: Level) -> void:
	var bow := level.lander_bow
	var side := Vector2(bow.y,-bow.x)
	var basis := Basis(Vector3(side.x,0,side.y),Vector3.UP,Vector3(bow.x,0,bow.y))
	var frame := Transform3D(level.floor_basis(level.lander_at)*basis, level.on_floor(level.lander_at))
	var skin := Color("#c5b69d")
	var edge := Color("#4a5351")
	var burnt := Color("#303a3b")
	var ceramic := Color("#efddc2")
	# The crushed cabin follows the same narrowing footprint as lander_blocks.
	var stations := [Vector3(-1.25,1.12,1.15),Vector3(-0.70,1.10,1.52),Vector3(0.42,0.69,1.25),Vector3(1.43,0.24,0.57)]
	for j in range(stations.size()-1):
		var a: Vector3 = stations[j]
		var b: Vector3 = stations[j+1]
		for i in 12:
			if (j == 0 and i in [2,3,4,5,6,7]) or (j == 1 and i in [2,3,4,5,6,7,8]) or (j == 2 and i in [3,4,5]):
				continue
			var theta := PI * i / 12.0
			var theta_next := PI * (i+1) / 12.0
			var p := Vector3(cos(theta)*a.y,0.28+sin(theta)*a.z,a.x)
			var q := Vector3(cos(theta_next)*a.y,0.28+sin(theta_next)*a.z,a.x)
			var r := Vector3(cos(theta_next)*b.y,0.28+sin(theta_next)*b.z,b.x)
			var s := Vector3(cos(theta)*b.y,0.28+sin(theta)*b.z,b.x)
			var panel := ceramic if i > 8 else skin
			if j == 0 and i in [1, 2, 8, 9, 10]:
				panel = Color("#ec621f")
			elif j == 2 and i in [3, 4, 5, 6, 7, 8]:
				panel = Color("#173748")
			_quad(st,frame,p,s,r,q,panel)
			if i % 2 == 0:
				_beam(st,frame,p,s,0.025,edge)
		for i in 16:
			if j == 1 and i in [5,6,7]:
				continue
			var theta := PI*i/16.0
			var next := PI*(i+1)/16.0
			_beam(st,frame,Vector3(cos(theta)*a.y,0.28+sin(theta)*a.z,a.x),Vector3(cos(next)*a.y,0.28+sin(next)*a.z,a.x),0.043,edge)
	_box(st,frame,Vector3(0,0.22,-0.05),Vector3(1.35,0.16,2.4),burnt)
	# The torn pressure shell reveals a real seat, harness rails and rear bulkhead.
	_box(st,frame,Vector3(0,0.82,-0.88),Vector3(0.54,0.92,0.16),burnt)
	_box(st,frame,Vector3(0,0.40,-0.57),Vector3(0.58,0.15,0.56),burnt)
	for x in [-0.23,0.23]:
		_beam(st,frame,Vector3(x,1.23,-0.77),Vector3(x*0.8,0.47,-0.45),0.045,Color("#6f6251"))
		_beam(st,frame,Vector3(x,0.36,-1.05),Vector3(x,1.3,-1.05),0.04,ceramic)
	var bulkhead := frame * Transform3D(Basis.IDENTITY,Vector3(0,0.86,-1.23))
	_plate(st,bulkhead,Vector2(0.82,1.12),skin.darkened(0.17))
	_box(st,frame,Vector3(0,0.68,1.43),Vector3(0.38,0.40,0.045),burnt)
	for x in [-0.20,0.20]:
		_beam(st,frame,Vector3(x,0.49,1.45),Vector3(x*0.7,0.86,1.45),0.025,ceramic)
	for x in [-0.76,0.76]:
		_beam(st,frame,Vector3(x,0.08,-1.2),Vector3(x*0.53,0.09,0.81),0.085,edge)
		_beam(st,frame,Vector3(x,0.08,-0.9),Vector3(x*0.7,0.35,-0.65),0.09,ceramic)
		_tube(st,frame,Vector3(x*0.89,0.32,-1.25),Vector3(x*0.89,0.32,-0.7),0.14,burnt)
		for z in [-0.95,-0.72,-0.49,-0.26]:
			_box(st,frame,Vector3(x*1.32,0.42,z),Vector3(0.025,0.11,0.13),edge)
	# The torn hatch is folded inward, exposing its ribs without enlarging the collider.
	var hatch := frame * Transform3D(Basis.from_euler(Vector3(-0.32,0.20,-0.45)),Vector3(-0.36,1.59,-0.77))
	_box(st,hatch,Vector3.ZERO,Vector3(0.63,0.055,0.74),skin)
	for z in [-0.25,0.0,0.25]:
		_box(st,hatch,Vector3(0,-0.055,z),Vector3(0.52,0.07,0.027),edge)
	for sign_value in [-1.0,1.0]:
		for i in 6:
			var z := -1.10+i*0.20
			var width := lerpf(1.09,0.83,float(i)/6)
			_tube(st,frame,Vector3(sign_value*(width-0.025),0.49,z),Vector3(sign_value*(width+0.005),0.49,z),0.018,ceramic)
	_exhaust(st, frame)
	var canopy := Color("#153646")
	var copper := Color("#e95c1f")
	# Crushed glazing and the matching broken wing roots echo the camp ship.
	for hand: float in [-1.0, 1.0]:
		var corner := Vector3(hand * 0.59, 0.98, 0.43)
		var cheek := Vector3(hand * 0.21, 0.66, 1.48)
		var crest := Vector3(0, 1.56, 0.42)
		var ridge := Vector3(0, 0.89, 1.48)
		var split := corner.lerp(cheek, 0.45)
		var header := crest.lerp(ridge, 0.45)
		_quad(st, frame, split, cheek, ridge, header, canopy)
		if hand > 0:
			_quad(st, frame, corner, split, header, crest, canopy.lightened(0.063))
		else:
			_tri(st, frame, corner, split, split.lerp(header, 0.43), canopy)
		_beam(st, frame, corner, cheek, 0.041, ceramic)
		_beam(st, frame, split, header, 0.031, edge)
		_beam(st, frame, cheek, ridge, 0.034, ceramic)
		var tip := Vector3(hand * 0.143, 0.47, 1.84)
		var keel := Vector3(0, 0.58, 1.84)
		_quad(st, frame, cheek, tip, keel, ridge, copper)
		_quad(st, frame, cheek, tip, tip - Vector3.UP * 0.24, Vector3(hand * 0.215, 0.23, 1.44), skin)
		_tri(st, frame, tip, tip - Vector3.UP * 0.24, keel, burnt)
		var wing := frame * Transform3D(Basis.from_euler(Vector3(-0.24, 0.0, hand * 0.47)), Vector3(hand * 0.793, 0.71, -1.225))
		_plate(st, wing, Vector2(0.40, 0.58), ceramic)
		_box(st, wing, Vector3(0, 0.092, -0.021), Vector3(0.39, 0.123, 0.023), copper)
		for j in 3:
			_box(st, wing, Vector3(0, -0.067 - j * 0.064, -0.028), Vector3(0.27, 0.038, 0.041), burnt)
	_beam(st, frame, Vector3(0, 1.56, 0.42), Vector3(0, 0.89, 1.48), 0.046, ceramic)
	_box(st, frame, Vector3(0, 0.39, 1.817), Vector3(0.25, 0.258, 0.055), burnt)
	_box(st, frame, Vector3(0, 0.407, 1.848), Vector3(0.15, 0.111, 0.014), edge)
	var hot := Color("#ff9b3a", 0.08)
	# The interrupted rescue stripe continues onto the pieces sheared off on impact.
	for hand: float in [-1.0, 1.0]:
		for j in range(stations.size() - 1):
			var a: Vector3 = stations[j]
			var b: Vector3 = stations[j+1]
			var low := Vector3(hand * a.y, 0.34, a.x)
			var high := Vector3(hand * b.y, 0.34, b.x)
			var left := Vector3(hand * (a.y - 0.023), 0.56, a.x)
			var right := Vector3(hand * (b.y - 0.023), 0.56, b.x)
			_quad(st, frame, low, high, right, left, copper)
			_beam(st, frame, left, right, 0.018, ceramic)
		for j in 3:
			var p := Vector3(hand * 1.118, 0.63 + 0.088 * j, -1.01)
			_beam(st, frame, p, p + Vector3(0.0, 0.0, 0.23), 0.054, burnt)
			_beam(st, frame, p + Vector3.RIGHT * hand * 0.027, p + Vector3(hand * 0.027, 0, 0.19), 0.022, hot)
		# Bent conduit drops under the torn lip. Both bends stay within the wreck footprint.
		var cable := Vector3(hand * 0.83, 1.12, -0.56)
		for j in range(1, 8):
			var t := j / 7.0
			var next := Vector3(hand * (0.83 - 0.21*t), 1.12 - 0.43*t - 0.37*sin(PI*t), -0.56 + 0.87*t)
			_tube(st, frame, cable, next, 0.025, copper if hand < 0.0 else burnt)
			cable = next
	# Flat fragments have the same curvature as the tracks in the ground shader.
	for i in 14:
		var d := 1.65 + i * 0.54
		var s := -1.0 if i % 2 else 1.0
		var bend := (d - 1.0) * (d - 1.0) * 0.019
		var p := level.lander_at - bow * d + side * (bend + s * (1.05 + 0.48 * sin(i * 4.1)))
		if not level.is_open(level.cell_at(p)):
			continue
		var pose := Transform3D(level.floor_basis(p) * basis * Basis(Vector3.UP, i * 1.76), level.on_floor(p, 0.011))
		var w := 0.43 if i in [1, 4] else 0.09 + 0.035 * (i % 5)
		var a := Vector3(-w, 0.0, -w * 0.7)
		var b := Vector3(w, 0.0, -w * 0.54)
		var c := Vector3(w * 0.4, 0.013, w * 1.26)
		var torn := Vector3(-w * 0.64, 0.022, w * 0.42)
		_quad(st, pose, a, b, c, torn, ceramic if i % 3 else burnt)
		var stripe := pose.translated_local(Vector3.UP * 0.004)
		_quad(st, stripe, a.lerp(torn, 0.18), b.lerp(c, 0.18), b.lerp(c, 0.44), a.lerp(torn, 0.44), copper)
		_beam(st, pose, a, torn, 0.016, edge)
