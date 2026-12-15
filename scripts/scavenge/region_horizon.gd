extends RefCounted
## Far formations share the ridge material and draw call. Their local X axis
## spans the horizon. Each profile row stores its centre and cross-section radius.
const FieldPreparation = preload("res://scripts/scavenge/field_preparation.gd")
const BEARING := [-0.39, 0.064, 0.0, -0.24, -0.31, -0.31, 0.21, 0.14]
const NUMBER := [6, 7, 0, 5, 5, 7, 6, 6]
const ROCK := ["e7c1a4", "dcf4fc", "ffffff", "474086", "271d34", "154d50", "8335bb", "531e47"]
const LIGHT := ["99f5e1", "a3ecff", "ffffff", "57dffa", "ff5015", "ffd05e", "5bfff1", "c5fd36"]

var _surface: SurfaceTool


func build(st: SurfaceTool, material: ShaderMaterial, slot: int, start: Vector2, view: Vector2, span: float, prep: FieldPreparation) -> void:
	_surface = st
	material.set_shader_parameter("ridge_color", Color(ROCK[slot]))
	material.set_shader_parameter("ridge_light", Color(LIGHT[slot]))
	material.set_shader_parameter("suspended", slot == 6)
	var count: int = NUMBER[slot]
	for i in count:
		if not await prep.checkpoint():
			return
		# Anchor to the initial bearing, not to the moving camera. Keep a full
		# footprint of clear ground outside the furthest traversable cell.
		var ray := view.rotated(BEARING[slot] + i * TAU / count + 0.071 * sin(i * 1.81))
		var far := maxf(span - start.x if ray.x >= 0.0 else start.x, 0.0)
		var side := maxf(span - start.y if ray.y >= 0.0 else start.y, 0.0)
		var distance := minf((far + 19.0) / maxf(0.001, absf(ray.x)), (side + 19.0) / maxf(0.001, absf(ray.y)))
		var at := start + ray * maxf(distance, 42.0)
		var forward := Vector3(ray.x, 0, ray.y)
		var basis := Basis(forward.cross(Vector3.UP), Vector3.UP, -forward)
		var scale := minf(1.18, maxf(distance, 42.0) / 66.0) * (1.0 if i == 0 else 0.86 + 0.18 * sin(i * 4.4))
		var pose := Transform3D(basis.scaled(Vector3.ONE * scale), Vector3(at.x, -0.45, at.y))
		match slot:
			0: _sails(pose)
			1: _islands(pose)
			3: _fault(pose)
			4: _caldera(pose)
			5: _root_bridge(pose)
			6: _drifters(pose)
			7: _springs(pose)


# A single strip of faces can form a hot seam or a cascade along the
# profile. The blue channel distinguishes these formations from the low hills.
func _loft(frame: Transform3D, profile: Array[Vector4], sides: int, depth: float, band := -1, seam := -1, light := 0.0) -> void:
	var last := PackedVector3Array()
	for i in profile.size():
		var row := PackedVector3Array()
		var p := profile[i]
		for j in sides:
			var a := TAU * j / sides + 0.21
			var radius := p.w * (1.0 + 0.069 * sin(j * 2.41 + i * 0.83))
			row.append(frame * Vector3(p.x + cos(a) * radius, p.y, p.z + sin(a) * radius * depth))
		if i > 0:
			var upper := float(i) / (profile.size() - 1)
			var lower := float(i - 1) / (profile.size() - 1)
			for j in sides:
				var k := (j + 1) % sides
				var strength := 1.0 if band == i or j == seam else light
				var shade := 0.53 + upper * 0.31 + 0.14 * cos(j * 2.19 + i * 0.67)
				_surface.set_color(Color(shade, strength, 1.0, 0.0))
				_surface.set_normal((row[k] - last[j]).cross(last[k] - last[j]).normalized())
				_surface.add_triangle_fan([last[j], last[k], row[k], row[j]], [
					Vector2(j, lower), Vector2(j + 1, lower), Vector2(j + 1, upper), Vector2(j, upper)])
		last = row


func _sails(frame: Transform3D) -> void:
	for i in 4:
		var rise := 21.5 - i * 3.4
		var base := frame.translated_local(Vector3(4.5 * i - 7.0, 0, -1.6 * i))
		_loft(base, [Vector4(0,-1,0,3.2),Vector4(-2,5,0,2.3),Vector4(-2.2,rise*0.64,0,3.1),
			Vector4(0.5,rise*0.91,0,2.46),Vector4(2,rise*0.95,0,2.1),Vector4(7,rise,0,0.06)], 7, 0.53, 4)


func _islands(frame: Transform3D) -> void:
	for i in 3:
		var bank := frame.translated_local([Vector3(0,18.0,0), Vector3(-12,14.4,2), Vector3(10,23,-4)][i])
		bank.basis = bank.basis.scaled(Vector3.ONE * [1.0, 0.49, 0.32][i])
		_loft(bank, [Vector4(1,-6,0,0.05),Vector4(-1,-3,0,2.3),Vector4(0,0,0,5.6),
			Vector4(0,2,0,7.5),Vector4(0,2.4,0,7.7),Vector4(-1,3.4,0,6.4),Vector4(-1,4,0,0.03)], 10, 0.71, 4)
		for j in 5:
			var x := (j - 2) * 2.26
			var top := 5.4 + 3.9 * sin(j * 1.7 + i)
			_loft(bank, [Vector4(x,2,0,1.5),Vector4(x+0.3,top,0,1.48),Vector4(x-0.8,top+1.9,0,0.12)], 5, 1.0)
		for j in 3:
			var x := 3.9 - j * 1.07
			_loft(bank,[Vector4(x-0.7,-13+j*2,3.6,0.025),Vector4(x,-3,3.6,0.24),
				Vector4(x,2.4,3.4,0.58)],4,0.36,-1,-1,0.74)


func _fault(frame: Transform3D) -> void:
	# A broken octahedron, with matching facets still visible on each piece.
	for side: float in [-1.0, 1.0]:
		var half := frame.translated_local(Vector3(side * 2.4, 17 + side * 1.2, 0))
		_loft(half, [Vector4(-1*side,-10,0,0.08),Vector4(side*3.4,-1,0,1.65),
			Vector4(side*3.8,0,0,1.7),Vector4(side*3.4,0.6,0,1.48),Vector4(-side,10,0,0.06)], 4, 1.68, 3, 1)
		for i in 3:
			var x := side * (8 + 1.8 * i)
			var y := (7 - 3 * i) * side
			_loft(half,[Vector4(x-0.84,y-2,0,0.02),Vector4(x,y,0,1.15-i*0.27),Vector4(x+0.9,y+2.9,0,0.02)],4,0.81,-1,0)
	_loft(frame,[Vector4(0,12,0,0.04),Vector4(0,17,0,2.4),Vector4(0,22,0,0.04)],5,0.69,-1,1,0.41)


func _caldera(frame: Transform3D) -> void:
	_loft(frame,[Vector4(0,-1,0,14),Vector4(-1,6,0,12.1),Vector4(2,12,0,7.5),
		Vector4(2,15,0,6.4),Vector4(1,15.6,0,6.2),Vector4(0,21,0,3.45),
		Vector4(0,21.8,0,3.1),Vector4(0,20.4,0,0.24)], 13,0.68,6,2)
	for j in 5:
		var x := (j-2)*4.8
		var top := 11.6 + 4.2 * cos(j * 1.78)
		_loft(frame,[Vector4(x,-1,5,2.4),Vector4(x+1,top-1,5,1.47),Vector4(x+0.91,top,5,1.6),
			Vector4(x+0.73,top+2,5,0.06)],6,0.76,2)


func _root_bridge(frame: Transform3D) -> void:
	for i in 3:
		var high := 22.0 - 2.4 * i
		for sign_x: float in [-1.0, 1.0]:
			var side := 1.0 + i * 0.31
			var z := (i - 1) * 2.6
			_loft(frame,[Vector4(sign_x*8*side,-1,z,1.8),Vector4(sign_x*7*side,6,z,0.77),
				Vector4(sign_x*6*side,high*0.74,z,1.14),Vector4(sign_x*3,high-1,z*0.5,1.6),
				Vector4(0,high,0,1.02)],5,0.83)
	_loft(frame,[Vector4(0,18,0,1),Vector4(0,21,0,7.5),Vector4(0,22,0,8.7),Vector4(-1,24,0,4.4),
		Vector4(-3,25.8,0,0.04)],11,0.71,2)
	for i in 7:
		var x := (i - 3) * 1.7
		var low := 11.0 + sin(i * 2.38) * 3.1
		_loft(frame,[Vector4(x,low,2,0.03),Vector4(x,low+1.35,2,0.43),
			Vector4(x,low+2.2,2,0.09),Vector4(x-0.68,21.7,1,0.15)],4,1.0,1)


func _drifters(frame: Transform3D) -> void:
	for i in 3:
		var body := frame.translated_local([Vector3(0,18,0),Vector3(-11,13.8,2),Vector3(10,21,0)][i])
		body.basis = body.basis.scaled(Vector3.ONE * [1.0,0.52,0.31][i])
		_loft(body,[Vector4(0,-1,0,0.12),Vector4(0,0,0,5.6),Vector4(0,0.58,0,5.54),
			Vector4(-0.31,2.1,0,4.82),Vector4(-0.78,3.31,0,3.3),Vector4(-1.17,4.05,0,0.04)],12,0.93,2,-1,0.14)
		for j in 7:
			var x := (j-3)*1.28
			var tail := 8.0 + 2.6 * sin(j * 1.64 + i)
			_loft(body,[Vector4(x-2.6,-tail,0,0.02),Vector4(x-0.49,-0.67*tail,0,0.12),
				Vector4(x-1.1,-0.36*tail,0,0.18),Vector4(x,0,1,0.29)],3,0.61,-1,-1,0.82)


func _springs(frame: Transform3D) -> void:
	for i in 4:
		var top := 19.4 + 5.12 * sin(i * 2.41) - 1.8 * i
		var spout := frame.translated_local(Vector3(i * 5.3 - 6.7, 0.0, 4.1 * sin(i*3.7)))
		_loft(spout,[Vector4(0,-1,0,4.8),Vector4(0,7,0,3.1),Vector4(1.45,top-2,0,2.9),
			Vector4(1,top,0,4.45),Vector4(1,top+0.59,0,4.12),Vector4(0,top+2,0,0.01)],8,0.96,4)
		for j in 3:
			var x := (j-1)*1.01 + 0.26 * sin(i * 1.57)
			var thickness := 0.51 + 0.18 * cos(i * 2.16 + j * 0.87)
			_loft(spout,[Vector4(x+1.3,0,5.9,thickness*0.74),Vector4(x+0.07,top*0.48,4.96,thickness*0.89),
				Vector4(x+0.4,top-1,4.16,thickness),Vector4(x+0.16,top+0.5,3.6,thickness)],4,0.37,-1,-1,0.84)
