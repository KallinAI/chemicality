extends RefCounted
## Rings follow each limb's axis, from a curved rib to a glass vane.
## Only the thin film across the ribs uses a translucent material.
const FieldPreparation = preload("res://scripts/scavenge/field_preparation.gd")
const SHADER = preload("res://assets/art/scavenge/habitat-growth.gdshader")
const VEIL = preload("res://assets/art/scavenge/habitat-veil.gdshader")
const PORE = preload("res://assets/art/scavenge/field/bedded-shale.jpg")
const NAMES := ["Salt ribs", "Fluted chimneys", "Lantern reefs", "Prismatic kites",
		"Cinder vents", "Siphon bells", "Veilcaps", "Spore shelves"]
const ROOTS := ["773644", "233f8a", "201837", "152348", "171a2d", "0a303f", "351573", "3a1649"]
const TIPS := ["ee7055", "198ce5", "299b9c", "0bbbaa", "a83823", "36b881", "fa3fb5", "ef3677"]
const LIGHTS := ["ffe699", "ffc655", "ff9140", "ffb64f", "ff620c", "ffae48", "49fff4", "ceff40"]
const WEBS := ["ffe1ac", "81f0ff", "38ddd4", "37efff", "ff5b13", "aeed49", "63c2ff", "b5ef22"]
const ROOT := Color(0.0, 0.0, 0.64)
const BARK := Color(0.28, 0.0, 0.90)
const SHELL := Color(0.94, 0.0, 1.0)
const VEIN := Color(0.76, 0.34, 0.96)
const LAMP := Color(0.90, 1.0, 1.0)
var reduced_detail := false
var fringe: Array[Transform3D] = []
var _blooms_at: Array[Transform3D] = []
var _cascades: Array[Transform3D] = []
var _st := SurfaceTool.new()
var _film := SurfaceTool.new()
var _skin := ShaderMaterial.new()
var _veil := ShaderMaterial.new()
var _visitors := Vector4.ZERO


func brush(pilot: Vector2, partner: Vector2) -> void:
	var visitors := Vector4(pilot.x, pilot.y, partner.x, partner.y)
	if visitors != _visitors:
		_visitors = visitors
		_skin.set_shader_parameter("visitors", visitors)
		_veil.set_shader_parameter("visitors", visitors)


static func _radial(angle: float) -> Vector3:
	return Vector3(cos(angle), 0, sin(angle))


func _sweep(path: PackedVector3Array, widths: PackedFloat32Array, pigments: PackedColorArray, sides := 6, flute := 0.0) -> void:
	var previous := PackedVector3Array()
	var right := Vector3.RIGHT
	for i in path.size():
		var axis := (path[mini(i + 1, path.size() - 1)] - path[maxi(i - 1, 0)]).normalized()
		if absf(axis.dot(right)) > 0.99:
			right = Vector3.BACK
		var front := axis.cross(right).normalized()
		right = front.cross(axis)
		var row := PackedVector3Array()
		for j in sides:
			var a := TAU * j / sides
			var r := widths[i] * (1.0 + flute * (1.0 if j % 2 else -1.0))
			row.append(path[i] + (right * cos(a) + front * sin(a)) * r)
		if i:
			for j in sides:
				var k := (j + 1) % sides
				var normal := (previous[k] - previous[j]).cross(row[j] - previous[j]).normalized()
				_st.set_normal(normal)
				_st.set_color(pigments[i - 1])
				_st.add_vertex(previous[j])
				_st.set_color(pigments[i])
				_st.add_vertex(row[j])
				_st.add_vertex(row[k])
				_st.set_color(pigments[i - 1])
				_st.add_vertex(previous[j])
				_st.set_color(pigments[i])
				_st.add_vertex(row[k])
				_st.set_color(pigments[i - 1])
				_st.add_vertex(previous[k])
		previous = row


func _bulb(at: Vector3, radius: float, length: float) -> void:
	var d := Vector3.UP * length
	_sweep([at - d, at - d * 0.25, at + d * 0.56, at + d],
		[0.001, radius, radius * 0.76, 0.001], [VEIN, LAMP, VEIN, BARK], 4)


# The two halves fold along the raised midrib. The thin surface alone is
# translucent so stems, bulbs and the silhouette still write depth.
func _sail(base: Vector3, tip: Vector3, span: Vector3, bow: Vector3) -> void:
	var low := base.lerp(tip, 0.32) + bow
	var high := base.lerp(tip, 0.69) + bow * 0.79
	for side: float in [-1.0, 1.0]:
		var lower := low + span * side * 0.87 - bow * 0.63
		var upper := high + span * side - bow * 0.40
		_film.add_triangle_fan([low, base, lower, upper, high],
			[Vector2(0, 0.32), Vector2.ZERO, Vector2(side, 0.25), Vector2(side, 0.65), Vector2(0, 0.69)])
		_film.add_triangle_fan([high, upper, tip],
			[Vector2(0, 0.69), Vector2(side, 0.65), Vector2(0, 1.0)])


func _salt_ribs() -> void:
	# Swept, tapering vertebrae from a single half-buried keel.
	for i in 4:
		var root := Vector3(0.036 * i, 0, (i - 1.5) * 0.21)
		var scale := 1.0 - 0.058 * (i - 1.45) ** 2
		var bend := Vector3.RIGHT * scale
		var up := Vector3.UP * scale
		_sweep([root - up * 0.1, root + up * 0.31, root + up * 0.62 - bend * 0.065,
			root + up * 0.88 + bend * 0.08, root + up + bend * 0.36,
			root + up * 0.95 + bend * 0.59, root + up * (0.81 - i * 0.067) + bend * 0.77],
			[0.12, 0.09, 0.073, 0.061, 0.045, 0.031, 0.002],
			[ROOT, BARK, SHELL, SHELL, SHELL, SHELL, VEIN], 7)
		_bulb(root + up * 0.63 - bend * 0.143, 0.036, 0.087)
		_sail(root + up * 0.48, root + up * (0.81 - i * 0.067) + bend * 0.77,
			up * (0.13 - i * 0.024), up * 0.17 - Vector3.BACK * 0.047)
	_sweep([Vector3(0, 0, -0.53), Vector3(0, 0.33, -0.23), Vector3(0.1, 0.3, 0.33),
		Vector3(0.16, 0.05, 0.61)], [0.012, 0.14, 0.13, 0.009], [ROOT, BARK, BARK, ROOT])


func _chimneys() -> void:
	for i in 3:
		var dir := _radial(i * 2.4)
		var tip := dir * (0.16 + i * 0.059) + Vector3.UP * (1.0 - i * 0.172)
		var neck := tip - Vector3.UP * 0.13
		_sweep([dir * 0.11 - Vector3.UP * 0.09, tip * 0.41, neck - dir * 0.055,
			tip - Vector3.UP * 0.034, tip, tip - Vector3.UP * 0.017, neck],
			[0.17, 0.12, 0.086, 0.153, 0.157, 0.116, 0.001],
			[ROOT, BARK, SHELL, SHELL, SHELL, VEIN, ROOT], 12, 0.13)
		for j in 5:
			var side := _radial(j * TAU / 5)
			var source := tip + side * 0.141 - Vector3.UP * 0.02
			_sail(source, source + side * 0.12 + Vector3.UP * 0.125, side.cross(Vector3.UP) * 0.074, side * 0.044)
			_sweep([source, source + side * 0.024 - Vector3.UP * 0.07,
				source - Vector3.UP * (0.22 + 0.04 * j)], [0.016, 0.024, 0.001], [SHELL, VEIN, SHELL], 4)


# Rust Hollow colonies grow up from the iron seams. Each plate folds out
# on a raised spine, then splits into two drooping translucent tips.
func _bract(at: Vector3, arm: Vector3, rise: float, drop: float, breadth: float, lit: float) -> void:
	var cross := Vector3.UP.cross(arm).normalized() * breadth
	var elbow := at + arm * 0.48 + Vector3.UP * rise
	var tip := at + arm + Vector3.DOWN * drop
	var rim := elbow.lerp(tip, 0.71) + Vector3.UP * rise * 0.36
	var spine := elbow + Vector3.UP * breadth * 0.34
	var end := Color(1.0, lit, 1.0, 0.0)
	var base := Color(0.04, 0, 0.48, 0.0)
	var vein := Color(0.78, 0.06, 0.94, 0.0)
	var blade := Color(0.52, 0.0, 0.88, 0.0)
	for sign_x: float in [-1.0, 1.0]:
		var back := elbow + cross * sign_x
		var corner := rim + cross * sign_x * 0.76 - Vector3.UP * breadth * 0.29
		var point := tip + cross * sign_x * 0.32
		_st.set_normal((spine - at).cross(cross).normalized() * sign_x)
		_st.add_triangle_fan([spine, at, back, corner, rim],
			[Vector2(0,0.48),Vector2.ZERO,Vector2(1,0.43),Vector2(1,0.86),Vector2(0,0.82)],
			[vein,base,blade,end,vein])
		_st.set_normal((tip - spine).cross(cross).normalized() * sign_x)
		_st.add_triangle_fan([rim,corner,point,tip],
			[Vector2(0,0.82),Vector2(1,0.86),Vector2(0.72,1.0),Vector2(0,0.92)],
			[vein,end,end,blade])


func _seed_light(at: Vector3, radius: float, length: float, small := false) -> void:
	if not reduced_detail and not small:
		_bulb(at, radius, length)
		return
	var height := Vector3.UP * length
	var seam := at - height * 0.19
	for i in 4:
		var start := seam + _radial(i * PI * 0.5) * radius
		var finish := seam + _radial((i + 1) * PI * 0.5) * radius
		_st.set_normal(((start + finish) * 0.5 - seam).normalized())
		_st.add_triangle_fan([start, at - height, finish, at + height], [], [LAMP, VEIN, LAMP, BARK])


func _lantern_reef() -> void:
	var heart := Vector3(0.15,0.79,0.04)
	_sweep([Vector3.DOWN * 0.12,Vector3(-0.047,0.14,0),Vector3(-0.065,0.37,0.018),
		Vector3(0.041,0.61,0.052),heart,heart + Vector3.UP * 0.087],
		[0.17,0.11,0.083,0.064,0.139,0.19],[ROOT,BARK,ROOT,BARK,VEIN,ROOT],6 if reduced_detail else 10,0.19)
	for i in (3 if reduced_detail else 5):
		var ray := _radial(i * 2.4)
		_sweep([ray * 0.28 - Vector3.UP * 0.06,ray * 0.19 + Vector3.UP * 0.18,
			ray * 0.083 + Vector3(-0.057,0.34,0.01),heart],
			[0.061,0.048,0.032,0.009],[ROOT,ROOT,BARK,VEIN],4)
	# Offset spirals of seed-bearing plates shade the older collar below.
	var plates := 12 if reduced_detail else 16
	for i in plates:
		var a := i * TAU / plates
		var ray := _radial(a)
		var length := 0.70 + 0.12 * sin(a * 3.0) + 0.083 * cos(a * 7.0)
		var rise := 0.16 + ray.x * 0.066
		var fall := 0.045 + 0.11 * sin(a * 4.0 + 0.43) - ray.x * 0.078
		_bract(heart,ray * length,rise,fall,0.192 if reduced_detail else 0.153,0.27)
		if i % 2 == 0:
			var source := heart + ray * length - Vector3.UP * fall
			var drop := 0.17 + 0.06 * sin(a * 3.0 + 1.4)
			var bulb := source - Vector3.UP * drop + ray * 0.051
			_sweep([source,source + ray * 0.053 - Vector3.UP * drop * 0.55,bulb],
				[0.013,0.008,0.005],[BARK,VEIN,VEIN],3)
			_seed_light(bulb,0.032,0.049)
		else:
			_sail(heart - Vector3.UP * 0.052,heart + ray * length * 0.92 - Vector3.UP * fall,ray.cross(Vector3.UP) * 0.106,Vector3.UP * 0.04)
	for i in (6 if reduced_detail else 9):
		var ray := _radial(i * 2.4)
		_bract(heart + Vector3.UP * 0.07,ray * 0.42,0.105,-0.19 - 0.09 * sin(i * 1.7),0.114,0.39)
	# Smaller lateral plates spiral down the outside of the trunk.
	for i in range(4 if reduced_detail else 0, 8):
		var ray := _radial(2.4 * i)
		var base := Vector3(-0.04 + 0.021 * i,0.43 + 0.04 * i,0.04)
		_bract(base,ray * (0.18 + i * 0.023),0.053,0.021,0.071,0.19)


# Each rooted cluster shares a mesh. Alpha marks leaves for their vein shader.
func _fan_leaf(root: Vector3, tip: Vector3, bow: Vector3, width: Vector3, heat: float) -> void:
	var elbow := root.lerp(tip, 0.59) + bow
	var rib := elbow + bow * 0.31
	var base := Color(0.08, 0.0, 0.52, 0.0)
	var skin := Color(0.51, 0.0, 0.88, 0.0)
	var end := Color(0.97, heat, 0.99, 0.0)
	var stripe := Color(0.93, 0.13, 1.0, 0.0)
	_st.set_normal(width.cross(tip - root).normalized())
	_st.add_triangle_fan([rib, elbow + width, root, elbow - width, tip, elbow + width],
		[Vector2(0,0.61),Vector2(1,0.53),Vector2.ZERO,Vector2(1,0.53),Vector2(0,1),Vector2(1,0.53)],
		[stripe,skin,base,skin,end,skin])


func _fringe() -> ArrayMesh:
	_st.begin(Mesh.PRIMITIVE_TRIANGLES)
	_st.set_uv(Vector2.ZERO)
	for i in (5 if reduced_detail else 8):
		var ray := _radial(i * 2.4)
		var length := 0.24 + (0.107 if reduced_detail else 0.064) * i
		var height := 0.81 - 0.073 * i + 0.18 * cos(i * 1.73)
		var tip := ray * length + Vector3.UP * height
		var width := Vector3.UP.cross(ray) * (0.056 + i * 0.0044)
		_fan_leaf(Vector3.DOWN * 0.086, tip, Vector3.UP * 0.23 - ray * 0.082, width, 0.26)
	_st.set_material(_skin)
	_st.index()
	return _st.commit()


func _cascade() -> ArrayMesh:
	_st.begin(Mesh.PRIMITIVE_TRIANGLES)
	_st.set_uv(Vector2.ZERO)
	for i in 6:
		var spread := (i - 2.5) * 0.23
		var at := Vector3(0.23 * spread, -0.11, -0.12)
		var tip := Vector3(spread, 0.26 + 0.25 * sin(i * 1.67), 0.41 + 0.17 * cos(4.18 * i))
		_fan_leaf(at, tip, Vector3.UP * 0.26, Vector3.UP.cross(tip).normalized() * 0.13, 0.29)
	for i in range(1 if reduced_detail else 0, 6 if reduced_detail else 7):
		var x := (i - 3.0) * (0.25 if reduced_detail else 0.20)
		var tip := Vector3(x, -0.78 + 0.37 * sin(i * 1.78 + 1.8) + absf(x) * 0.43, 0.49 + 0.11 * sin(i * 4.84))
		var stem := Vector3(x * 0.38, -0.061, -0.19)
		var elbow := Vector3(x * 0.71, 0.13, 0.32)
		_fan_leaf(stem, elbow, Vector3.UP * 0.13, Vector3.RIGHT * 0.15, 0.12)
		_fan_leaf(elbow, tip, Vector3.BACK * 0.13, Vector3.RIGHT * 0.125, 0.18)
		if i % 2 == 1 and (i != 3 or not reduced_detail):
			var pendant := tip + Vector3(0.06, -0.24, 0.076)
			_sweep([tip, pendant], [0.017, 0.01], [VEIN, BARK], 3)
			_seed_light(pendant, 0.061, 0.104)
			if not reduced_detail:
				var lateral := 0.22 if i == 3 else signf(x) * 0.19
				_fan_leaf(tip, tip + Vector3(lateral, -0.14, 0.13), Vector3.UP * 0.11, Vector3.BACK * 0.092, 0.3)
	_st.set_material(_skin)
	_st.index()
	return _st.commit()


# Wave the edge of each fan along its arc. UV.y measures distance from
# the joint so the rings follow the scallops, even on a sloping face.
func _bracket(root: Vector3, radius: float, tilt: float) -> void:
	var last := PackedVector3Array()
	var segments := 6 if reduced_detail else 10
	for i in segments + 1:
		var angle := (float(i) / segments - 0.5) * 3.31
		var run := Vector3(sin(angle), 0.0, cos(angle))
		var flare := 0.98 + 0.071 * sin(angle * 8.0 + tilt) + 0.044 * cos(angle * 13.0)
		var bend := 0.24 + tilt * run.x + 0.134 * sin(angle * 2.71 + tilt)
		var fan := root + run * radius * flare
		var curve := root.lerp(fan, 0.64) + Vector3.UP * radius * (bend * 0.48 - 0.027)
		var edge := fan + Vector3.UP * (radius * bend)
		var foot := root - Vector3.UP * radius * 0.44 - Vector3.BACK * 0.37
		var row := PackedVector3Array([root, curve, edge, edge.lerp(foot, 0.24) - Vector3.UP * radius * 0.12, foot])
		if i > 0:
			const RADII := [0.0, 0.64, 1.0, 0.79, 0.0]
			for j in 4:
				var a := Vector2(float(i - 1) / segments, RADII[j])
				var b := Vector2(float(i) / segments, RADII[j + 1])
				var face := (row[j+1] - last[j]).cross(last[j+1] - last[j])
				_st.set_color(Color(0.23, 0.0, 0.76 if j < 2 else 0.29, 0.70))
				if j == 3:
					face = (row[j] - last[j]).cross(foot - last[j])
					_st.set_normal(face.normalized())
					_st.add_triangle_fan([last[j], foot, row[j]], [a, b, Vector2(b.x,a.y)])
				elif j == 0:
					_st.set_normal(face.normalized())
					_st.add_triangle_fan([root, last[j+1], row[j+1]], [a, Vector2(a.x,b.y), b])
				else:
					_st.set_normal(face.normalized())
					_st.add_triangle_fan([last[j], last[j+1], row[j+1], row[j]], [a, Vector2(a.x,b.y), b, Vector2(b.x,a.y)])
		last = row


func _blooms() -> ArrayMesh:
	_st.begin(Mesh.PRIMITIVE_TRIANGLES)
	_st.set_uv(Vector2.ZERO)
	_bracket(Vector3(-0.09, 0.0, -0.11), 0.91, -0.19)
	_bracket(Vector3(0.22, 0.31, -0.14), 0.61, 0.28)
	if not reduced_detail:
		_bracket(Vector3(0.29, -0.25, -0.11), 0.54, 0.18)
	_st.set_material(_skin)
	_st.index()
	return _st.commit()


func _rim_growth(slot: int) -> ArrayMesh:
	_st.begin(Mesh.PRIMITIVE_TRIANGLES)
	_st.set_uv(Vector2.ZERO)
	var base := Vector3(0, -0.068, -0.22)
	if slot in [1, 5, 6]:
		# Each cord descends from the visible end of a broad leaf.
		var count := 2 if reduced_detail else 3
		for i in count:
			var x := (float(i) / (count - 1) - 0.5) * (0.90 if reduced_detail else 1.13)
			var arm := Vector3(x, 0.12 + 0.11 * cos(i * 2.4), 0.43 + 0.12 * sin(3.86 * i))
			_fan_leaf(base, arm, Vector3.UP * 0.26, Vector3(0.22,0,-x * 0.22), 0.3)
			var tip := arm + Vector3(x * 0.23, -0.89 - 0.28 * sin(i * 2.41) + 0.27 * absf(x), 0.04)
			var bend := arm.lerp(tip, 0.59) + Vector3(0.09 * sin(i * 4.1),0,0.071)
			if slot == 1:
				_sweep([arm, bend, tip, tip + Vector3.UP * 0.13],
					[0.048,0.049,0.19,0.001],[ROOT,BARK,SHELL,LAMP],3 if reduced_detail else 4)
			else:
				_sweep([arm, bend, tip], [0.034,0.018,0.008], [BARK,SHELL,VEIN],3)
				_seed_light(tip, 0.052 if slot == 6 else 0.078, 0.123, true)
			if not reduced_detail and i == 1:
				var width := 0.08 if slot == 6 else 0.14
				for s: float in [-1.0,1.0]:
					var end := bend + Vector3(s * (0.14 + width),-0.142,0.099)
					_fan_leaf(bend,end,Vector3.UP * 0.108,Vector3.BACK * width,0.49)
	elif slot == 7:
		for i in 2:
			var heart := Vector3(0.29 * sin(2.19 * i), 0.23 - 0.26 * i, 0.25)
			var span := 0.34 + 0.16 * sin(2.74 * i)
			_sweep([base + Vector3.DOWN * i * 0.064, heart - Vector3.UP * 0.13, heart,
				heart + Vector3.UP * 0.079, heart + Vector3.UP * 0.151],
				[0.068,span * 0.63,span,span * 0.78,0.011],[ROOT,LAMP,VEIN,SHELL,BARK],4 if reduced_detail else 6)
	else:
		var count := 6 if reduced_detail else 11
		for i in count:
			var a := (float(i) / (count - 1) - 0.5) * 2.64
			var fan := Vector3(sin(a),cos(a),0.0)
			var crossbar := Vector3(cos(a),-sin(a),0)
			var length := 0.62 + 0.16 * sin(2.46 * i)
			var point := fan * length + Vector3.BACK * 0.34
			match slot:
				0: _fan_leaf(base,point,Vector3.BACK * 0.26,crossbar * 0.16,0.37)
				3: _fan_leaf(base,point,Vector3.BACK * 0.109,crossbar * 0.084,0.51)
				4:
					point.y -= 0.43
					_fan_leaf(base,point,Vector3.BACK * 0.29,crossbar * 0.143,0.85)
					if i % 3 == 1:
						_seed_light(point,0.055,0.12,true)
	_st.set_material(_skin)
	_st.index()
	return _st.commit()


func seed_ledge(slot: int, rim: PackedVector3Array, bracket: Vector3, side: Vector2i, clearance: float, phase: float) -> void:
	var p := rim[3]
	var shelter := sin(p.x * 0.82 + p.z * 0.75 + phase)
	var noise := fposmod(sin(p.x * 4.76 + p.z * 8.31) * 119.57, 1.0)
	var outward := Vector3(side.x, 0.0, side.y)
	var basis := Basis(Vector3.UP.cross(outward), Vector3.UP, outward)
	if slot != 2:
		var trails := slot in [1, 5, 6]
		if trails and clearance > 2.6 and bracket.is_finite() and noise > 0.69 and shelter < 0.49:
			var low := 0.51 + 0.28 * noise
			var shape := Vector3(1.51 * low, low, 0.86)
			_cascades.append(Transform3D(basis.scaled_local(shape), bracket))
		var frequency: float = [0.12, 0.31, 0.0, 0.21, 0.22, 0.42, 0.31, 0.26][slot]
		if noise > frequency + 0.21 * shelter:
			return
		var anchor := rim[2] if trails or not bracket.is_finite() else bracket
		var scale := 0.81 + 0.54 * (0.5 + 0.5 * cos(p.x * 3.2 + p.z * 5.7))
		if trails:
			var available := clearance + anchor.y - p.y - 2.17
			if available < 0.64:
				return
			scale = minf(scale, available / 1.38)
		var shape := Vector3(1.43 * scale, scale, 1.03 if trails else 0.88)
		_cascades.append(Transform3D(basis.scaled_local(shape), anchor))
		return
	if clearance > 2.2 and noise < 0.25 and bracket.is_finite():
		var radius := 0.69 + 0.54 * (0.5 + 0.5 * shelter)
		var size := Vector3(radius, radius * (0.84 + noise * 1.41), minf(0.79, radius))
		_blooms_at.append(Transform3D(basis.scaled_local(size), bracket))
	if clearance < 3.35 or shelter + noise * 0.85 < 0.28:
		return
	var height := minf((clearance - 2.48) / 1.50, 0.94 + 0.92 * noise)
	var scale := Vector3(1.23 + 1.08 * noise, height, 1.21)
	var anchor := rim[2 if noise < 0.46 else 4] - outward * 0.032
	_cascades.append(Transform3D(basis.scaled_local(scale), anchor))


func _reef_floor() -> void:
	for i in (6 if reduced_detail else 10):
		var ray := _radial(i * 2.4)
		var tip := ray * (0.26 + 0.05 * i)
		var rise := 0.33 + 0.16 * sin(i * 0.83)
		_bract(Vector3.DOWN * 0.04,tip,rise,-0.49 + i * 0.044,0.098,0.13)
	for i in (2 if reduced_detail else 3):
		var ray := _radial(2.4 * i)
		var end := ray * 0.235 + Vector3.UP * (0.99 - 0.11 * i)
		_sweep([Vector3.DOWN * 0.09, end * 0.51 - ray * 0.11, end],
			[0.037,0.024,0.012],[ROOT,BARK,VEIN],4)
		_seed_light(end,0.05,0.083)
		_sail(end * 0.50,end + ray * 0.109,ray.cross(Vector3.UP) * 0.092,ray * 0.053)


func _kites() -> void:
	for i in 6:
		var side := _radial(i * 2.4)
		var tip := side * (0.044 + i * 0.087) + Vector3.UP * (1.0 - i * 0.085)
		var r := 0.136 - i * 0.009
		_sweep([side * 0.079 - Vector3.UP * 0.07, tip * 0.42, tip * 0.45, tip * 0.81, tip],
			[0.077, r * 0.52, r, r * 0.88, 0.001], [ROOT, BARK, VEIN, SHELL, LAMP], 4)
		_sail(tip * 0.34, tip, side.cross(Vector3.UP) * r * 1.49, side * 0.15)
		var spine := tip * 0.70 + side * 0.17
		_sweep([spine - tip * 0.12, spine, spine + tip * 0.18],
			[0.001, 0.05, 0.001], [VEIN, SHELL, VEIN], 4)


func _vents() -> void:
	for i in 7:
		var dir := _radial(i * TAU / 7)
		var base := dir * 0.14
		var crest := dir * (0.24 + i * 0.017) + Vector3.UP * (1.0 - i * 0.087)
		var lip := crest - Vector3.UP * 0.08
		_sweep([base - Vector3.UP * 0.1, base * 0.59 + crest * 0.44, lip, crest,
			crest - Vector3.UP * 0.009, lip], [0.165, 0.112, 0.098, 0.114, 0.083, 0.001],
			[ROOT, BARK, ROOT, SHELL, LAMP, LAMP], 6)
		_sail(crest * 0.44, crest, dir.cross(Vector3.UP) * 0.083, dir * 0.18)
		var spill := crest + dir * 0.091
		_sweep([spill, spill + dir * 0.024 - Vector3.UP * 0.036,
			lip + dir * 0.098, lip + dir * 0.066 - Vector3.UP * (0.14 + i * 0.018)],
			[0.024, 0.017, 0.012, 0.002], [LAMP, LAMP, VEIN, BARK], 4)


func _siphons() -> void:
	var heart := Vector3.UP * 0.58
	for i in 6:
		var dir := _radial(i * TAU / 6)
		_sweep([dir * 0.25 - Vector3.UP * 0.08, dir * 0.16 + Vector3.UP * 0.35,
			heart, Vector3.UP * 0.87], [0.032, 0.068, 0.067, 0.041], [ROOT, BARK, ROOT, SHELL], 5)
	_sweep([heart, Vector3.UP * 0.72, Vector3.UP * 0.77, Vector3.UP * 0.84,
		Vector3.UP * 0.99, Vector3.UP * 1.085], [0.07, 0.34, 0.45, 0.46, 0.195, 0.001],
		[ROOT, BARK, LAMP, SHELL, BARK, VEIN], 20, 0.13)
	for i in 10:
		var dir := _radial((i + 0.5) * TAU / 10)
		var top := dir * 0.465 + Vector3.UP * 0.794
		var end := top - dir * 0.062 - Vector3.UP * (0.27 + 0.085 * sin(5.0 * i))
		_sweep([top, top - Vector3.UP * 0.12, end], [0.019, 0.01, 0.004], [VEIN, BARK, SHELL], 4)
		_sail(top, end, dir.cross(Vector3.UP) * 0.072, dir * 0.035)
		if i % 2 == 0:
			_bulb(end, 0.022, 0.048)


func _veilcaps() -> void:
	for i in 5:
		var a := i * TAU / 5
		var tip := _radial(a + 2.1) * (0.23 + 0.10 * sin(i * 3.8))
		tip.y = 0.96 - i * 0.09
		_sweep([_radial(a) * 0.113 - Vector3.UP * 0.09,
			_radial(a + 0.5) * 0.14 + Vector3.UP * tip.y * 0.32,
			_radial(a + 1.5) * 0.115 + Vector3.UP * tip.y * 0.57, tip * 0.81,
			tip, tip + Vector3.UP * 0.16], [0.08, 0.055, 0.032, 0.035, 0.095, 0.001],
			[ROOT, BARK, VEIN, SHELL, LAMP, SHELL], 8, 0.27)
		for side: float in [-1.0, 1.0]:
			var wing := _radial(a + 2.1 + side * 0.8)
			_sail(tip * 0.76, tip + wing * 0.145 + Vector3.UP * 0.09, wing.cross(Vector3.UP) * 0.104, wing * 0.099)
			_sweep([tip * 0.76, tip + wing * 0.092, tip + wing * 0.145 + Vector3.UP * 0.09],
				[0.024, 0.035, 0.001], [ROOT, SHELL, VEIN], 4)


func _shelves() -> void:
	_sweep([Vector3.DOWN * 0.07, Vector3(0.073, 0.41, 0), Vector3(0.04, 0.71, 0), Vector3.UP * 0.92],
		[0.18, 0.115, 0.061, 0.084], [ROOT, BARK, ROOT, VEIN], 9)
	for i in 4:
		var side := _radial(2.4 * i)
		var at := Vector3.UP * (0.88 - 0.15 * i) + side * (0.05 if i == 0 else 0.211)
		var r := 0.395 - 0.044 * i
		var up := Vector3.UP * r + side * r * 0.23
		_sweep([at - up * 0.32, at - up * 0.16, at - up * 0.23, at,
			at + up * 0.22, at + up * 0.36], [0.036, r * 0.74, r, r * 0.93, r * 0.65, 0.001],
			[BARK, LAMP, VEIN, SHELL, BARK, SHELL], 16, 0.067)
		for j in 3:
			var source := at + _radial(j * 2.02) * r * 0.49 + up * 0.24
			_bulb(source, r * 0.082, r * 0.065)
			_sail(source, source + up * (0.36 + j * 0.063), side * r * 0.19, _radial(j * 2.02) * r * 0.19)


# The small, opaque offshoots also form the fringe around the older
# two-surface plants. Each silhouette comes from the way its colony grows.
func _shoots(slot: int) -> void:
	var root := Vector3.DOWN * 0.07
	var count := 5 if reduced_detail else 8
	for i in count:
		var u := float(i) / (count - 1)
		var dir := _radial(i * 2.4)
		var side := dir.cross(Vector3.UP)
		var lean := sin(i * 3.57)
		match slot:
			0:
				var angle := (u - 0.5) * 2.48
				var ray := Vector3(sin(angle), cos(angle), lean * 0.22)
				var length := 0.69 + 0.18 * sin(PI * u)
				_fan_leaf(root, ray * length, Vector3.BACK * 0.14, Vector3(ray.y,-ray.x,0) * 0.17, 0.31)
			1:
				var tip := dir * (0.29 + u * 0.19) + Vector3.UP * (0.26 + 0.32 * absf(lean))
				_fan_leaf(root, tip, Vector3.UP * 0.22, side * 0.19, 0.63)
			3:
				var tip := dir * (0.17 + 0.42 * u) + Vector3.UP * (0.26 + 0.64 * (1.0 - u))
				_fan_leaf(root, tip, dir * 0.096, side * (0.13 - 0.054 * u), 0.49)
			4:
				var tip := dir * (0.15 + 0.42 * u) + Vector3.UP * (0.18 + 0.31 * absf(lean))
				_fan_leaf(root, tip, dir * 0.19 + Vector3.UP * 0.051, side * 0.135, 0.89)
			5:
				var tip := dir * (0.28 + u * 0.42) + Vector3.UP * (0.58 - 0.44 * u)
				_fan_leaf(root, tip, Vector3.UP * 0.12 + side * 0.14, side * 0.18, 0.23)
			6:
				var tip := dir * (0.26 + 0.36 * u) + Vector3.UP * (0.5 + 0.27 * lean)
				_fan_leaf(root, tip, side * 0.19 + Vector3.UP * 0.14, side * 0.066, 0.86)
			7:
				var tip := dir * (0.38 + 0.21 * lean) + Vector3.UP * (0.43 - u * 0.29)
				_fan_leaf(root, tip, Vector3.UP * 0.24, side * 0.24, 0.42)


func _juvenile(slot: int) -> void:
	_shoots(slot)
	var root := Vector3.DOWN * 0.08
	match slot:
		0:
			for i in 3:
				var tip := Vector3((i - 1.0) * 0.4, 0.87 - 0.19 * absf(i - 1.0), 0.15)
				_sweep([root,tip * 0.56,tip], [0.071,0.036,0.014], [ROOT,BARK,SHELL], 4)
				_seed_light(tip, 0.079, 0.099)
				_sail(root,tip,Vector3.RIGHT * 0.26,Vector3.FORWARD * 0.21)
		1:
			for i in (2 if reduced_detail else 3):
				var dir := _radial(i * 2.4)
				var tip := dir * 0.26 + Vector3.UP * (0.96 - i * 0.14)
				var neck := tip - Vector3.UP * 0.19
				_sweep([root,neck * 0.61,neck,tip,tip - Vector3.UP * 0.036,neck],
					[0.074,0.063,0.067,0.18,0.134,0.01],[ROOT,BARK,SHELL,SHELL,LAMP,VEIN],5)
				_sail(neck * 0.53,tip,dir.cross(Vector3.UP) * 0.22,dir * 0.14)
		3:
			for i in 4:
				var dir := _radial(i * 2.4)
				var tip := dir * (0.16 + i * 0.082) + Vector3.UP * (0.99 - i * 0.15)
				_sweep([root,tip * 0.37,tip * 0.57,tip],
					[0.064,0.092,0.144,0.001],[ROOT,BARK,SHELL,VEIN],4)
				_sail(tip * 0.29,tip,dir.cross(Vector3.UP) * 0.22,dir * 0.158)
		4:
			for i in 5:
				var dir := _radial(i * 2.4)
				var tip := dir * 0.136 + Vector3.UP * (0.93 - 0.105 * i)
				var stem := tip * 0.57 + dir * 0.24
				_sweep([root,stem,tip-dir * 0.04,tip],
					[0.11,0.084,0.038,0.001],[ROOT,BARK,VEIN,LAMP],3)
				_sail(root,tip,dir.cross(Vector3.UP) * 0.14,dir * 0.14)
			_seed_light(Vector3.UP * 0.47, 0.122, 0.27)
		5:
			for i in (2 if reduced_detail else 3):
				var dir := _radial(i * 2.4)
				var stem := dir * 0.26 + Vector3.UP * (0.83 - 0.14 * i)
				_sweep([root,stem * 0.5 - dir * 0.15,stem,stem+Vector3.UP * 0.092,stem+Vector3.UP * 0.18],
					[0.063,0.032,0.082,0.159,0.014],[ROOT,BARK,VEIN,LAMP,SHELL],5)
				_sail(stem - Vector3.UP * 0.12,stem + dir * 0.37,dir.cross(Vector3.UP) * 0.19,Vector3.UP * 0.16)
		6:
			for i in (3 if reduced_detail else 5):
				var dir := _radial(i * 2.4)
				var tip := dir * (0.14 + i * 0.09) + Vector3.UP * (1.04 - 0.10 * i)
				var elbow := tip * 0.58 + dir.cross(Vector3.UP) * 0.23
				_sweep([root,elbow,tip - Vector3.UP * 0.077,tip],
					[0.032,0.018,0.082,0.002],[ROOT,SHELL,LAMP,VEIN],3)
				_sail(elbow,tip,dir * 0.13,dir.cross(Vector3.UP) * 0.098)
		7:
			for i in (2 if reduced_detail else 3):
				var dir := _radial(i * 2.4)
				var tip := dir * 0.29 + Vector3.UP * (0.82 - 0.19 * i)
				_sweep([root,tip * 0.72,tip - Vector3.UP * 0.11,tip,tip + Vector3.UP * 0.18],
					[0.093,0.049,0.26,0.23,0.002],[ROOT,BARK,LAMP,SHELL,SHELL],6)
				_sail(tip,tip + dir * 0.14 + Vector3.UP * 0.27,dir.cross(Vector3.UP) * 0.126,dir * 0.11)


func _seed_bed(slot: int) -> ArrayMesh:
	if slot == 2:
		return _fringe()
	_st.begin(Mesh.PRIMITIVE_TRIANGLES)
	_st.set_uv(Vector2.ZERO)
	_shoots(slot)
	_st.set_material(_skin)
	_st.index()
	return _st.commit()


func _mesh(slot: int, juvenile: bool) -> ArrayMesh:
	_st.begin(Mesh.PRIMITIVE_TRIANGLES)
	_film.begin(Mesh.PRIMITIVE_TRIANGLES)
	_st.set_uv(Vector2.ZERO)
	if slot == 2 and juvenile:
		_reef_floor()
	elif juvenile:
		_juvenile(slot)
	else:
		match slot:
			0: _salt_ribs()
			1: _chimneys()
			2: _lantern_reef()
			3: _kites()
			4: _vents()
			5: _siphons()
			6: _veilcaps()
			7: _shelves()
	_st.set_material(_skin)
	_st.index()
	var mesh := _st.commit()
	_film.set_material(_veil)
	_film.index()
	return _film.commit(mesh)


static func _place(root: Node3D, mesh: ArrayMesh, frames: Array[Transform3D], shadows: bool) -> void:
	if frames.is_empty():
		return
	var instances := MultiMesh.new()
	instances.transform_format = MultiMesh.TRANSFORM_3D
	instances.mesh = mesh
	instances.instance_count = frames.size()
	var bend_margin := 0.0
	for i in frames.size():
		instances.set_instance_transform(i, frames[i])
		bend_margin = maxf(bend_margin, frames[i].basis.x.length() * 0.20)
	var colony := MultiMeshInstance3D.new()
	colony.multimesh = instances
	colony.extra_cull_margin = maxf(bend_margin, 0.66)
	if not shadows:
		colony.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	root.add_child(colony)


static func _quadrants(root: Node3D, mesh: ArrayMesh, frames: Array[Transform3D], span: float, shadows: bool) -> void:
	# MultiMesh culling uses the bounds of the entire batch. Split nearby
	# colonies so a turn into a narrow ravine drops unseen valleys.
	for i in 4:
		var section: Array[Transform3D] = []
		for xform in frames:
			var index := int(xform.origin.x >= span * 0.5) + 2 * int(xform.origin.z >= span * 0.5)
			if index == i:
				section.append(xform)
		_place(root, mesh, section, shadows)


func populate(parent: Node3D, slot: int, crowns: Array[Transform3D], shore: Array[Transform3D], span: float, seed_value: int, prep: FieldPreparation) -> void:
	_skin.shader = SHADER
	_skin.set_shader_parameter("grain", PORE)
	_skin.set_shader_parameter("root_color", Color(ROOTS[slot]))
	_skin.set_shader_parameter("shell_color", Color(TIPS[slot]))
	_veil.shader = VEIL
	_veil.set_shader_parameter("web_color", Color(WEBS[slot]))
	for material: ShaderMaterial in [_skin, _veil]:
		material.set_shader_parameter("light_color", Color(LIGHTS[slot]))
		material.set_shader_parameter("pliable", slot in [2, 5, 6, 7])
		material.set_shader_parameter("reef", slot == 2)
		material.set_shader_parameter("glass", slot in [3, 6])
	var grove := Node3D.new()
	grove.name = NAMES[slot]
	parent.add_child(grove)
	var adult := _mesh(slot, false)
	if not await prep.checkpoint():
		return
	_quadrants(grove, adult, crowns, span, true)
	var young := _mesh(slot, true)
	if not await prep.checkpoint():
		return
	var rosettes: Array[Transform3D] = []
	var buds: Array[Transform3D] = []
	for frame in shore:
		if frame.basis.y.y < 0.61:
			buds.append(frame)
		else:
			rosettes.append(frame)
	_quadrants(grove, young, rosettes, span, false)
	buds.append_array(fringe)
	if slot == 2:
		if reduced_detail:
			_place(grove, _cascade(), _cascades, false)
			_place(grove, _blooms(), _blooms_at, false)
		else:
			_quadrants(grove, _cascade(), _cascades, span, false)
			_quadrants(grove, _blooms(), _blooms_at, span, false)
	elif not _cascades.is_empty():
		if reduced_detail:
			_place(grove, _rim_growth(slot), _cascades, false)
		else:
			_quadrants(grove, _rim_growth(slot), _cascades, span, false)
	_quadrants(grove, _seed_bed(slot), buds, span, false)
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_value + 12239
	var skyline: Array[Transform3D] = []
	for i in 7:
		var angle := TAU * (i + rng.randf_range(-0.29, 0.29)) / 7.0
		var ray := Vector2.from_angle(angle)
		var distance_to_edge := span * 0.5 / maxf(absf(ray.x), absf(ray.y))
		var at := Vector2.ONE * span * 0.5 + ray * (distance_to_edge + rng.randf_range(12.0, 23.0))
		var height: float = rng.randf_range(11.5, 21.0) * [0.74, 0.87, 1.0, 0.69, 0.62, 1.04, 0.78, 0.98][slot]
		var width := height * rng.randf_range(0.67, 1.13)
		var pose := Basis(Vector3.UP, -angle + rng.randf_range(0.97, 2.16))
		if slot == 2:
			pose = pose * Basis(Vector3.FORWARD, 0.32 * sin(i * 1.58 + seed_value))
		skyline.append(Transform3D(pose.scaled_local(Vector3(width, height, width)), Vector3(at.x, -0.30, at.y)))
	_place(grove, adult, skyline, false)
