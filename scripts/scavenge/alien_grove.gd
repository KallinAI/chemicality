extends RefCounted
## Rings follow each limb's axis, from a curved rib to a glass vane.
## Only the thin film across the ribs uses a translucent material.
const FieldPreparation = preload("res://scripts/scavenge/field_preparation.gd")
const SHADER = preload("res://assets/art/scavenge/habitat-growth.gdshader")
const VEIL = preload("res://assets/art/scavenge/habitat-veil.gdshader")
const PORE = preload("res://assets/art/scavenge/field/bedded-shale.jpg")
const NAMES := ["Salt ribs", "Fluted chimneys", "Ferric croziers", "Prismatic kites",
		"Cinder vents", "Siphon bells", "Veilcaps", "Spore shelves"]
const ROOTS := ["ac8067", "447786", "4b2c40", "282856", "242032", "173d4b", "29214d", "492a50"]
const TIPS := ["d8bb91", "b5e1d4", "ea7041", "7aabeb", "674351", "46b4a0", "ca58f8", "af2751"]
const LIGHTS := ["a0ffff", "61f8e6", "ffab32", "77fcff", "ff4e10", "c8ff63", "43fff4", "aee932"]
const WEBS := ["45b9c4", "59aa97", "26969b", "a767dc", "c13821", "52a576", "7261e4", "70b638"]
const ROOT := Color(0.0, 0.0, 0.64)
const BARK := Color(0.28, 0.0, 0.90)
const SHELL := Color(0.94, 0.0, 1.0)
const VEIN := Color(0.76, 0.34, 0.96)
const LAMP := Color(0.90, 1.0, 1.0)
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


func _croziers() -> void:
	# A curled ferric spine shelters a lantern beneath its paired copper fins.
	for i in 3:
		var dir := _radial(2.51 * i)
		var side := dir.cross(Vector3.UP)
		var up := Vector3.UP * (1.0 - i * 0.171)
		var joint := up * 0.52 + dir * 0.114
		var heel := up * 0.81 + dir * 0.155
		var hook := up * 0.86 + dir * 0.54
		var neck := hook - dir * 0.071 - up * 0.074
		_sweep([dir * 0.066 - up * 0.12, up * 0.31 + dir * 0.02, joint, heel,
			up * 0.955 + dir * 0.27, up + dir * 0.41, up * 0.95 + dir * 0.52, hook, neck],
			[0.15, 0.096, 0.071, 0.056, 0.069, 0.055, 0.041, 0.027, 0.012],
			[ROOT, BARK, ROOT, BARK, SHELL, SHELL, BARK, BARK, VEIN], 7)
		var pod := neck - up * 0.085
		_sweep([pod - up * 0.12, pod - up * 0.038, pod + up * 0.055, neck],
			[0.002, 0.046, 0.065, 0.029], [VEIN, LAMP, VEIN, ROOT], 8, 0.17)
		for sign_x: float in [-1.0, 1.0]:
			var fin := side * sign_x
			_sail(heel, hook, up * 0.123, fin * 0.12 + up * 0.067)
			_sail(neck, pod - up * 0.13 + fin * 0.078, dir * 0.064, fin * 0.08)
		for j in 3:
			var root := joint + up * j * 0.071 + dir * j * 0.013
			var spur := dir * (0.206 - j * 0.036) + up * (0.08 + j * 0.02)
			_sweep([root, root + spur * 0.5, root + spur], [0.026, 0.021, 0.001], [BARK, SHELL, VEIN], 4)
			_sail(root, root + spur, up * 0.049, side * 0.033)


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


func _juvenile(slot: int) -> void:
	# The small colony is a single instanced mesh. Outer vanes share a root
	# with a pair of seed stalks that echo the adult's growing habit.
	for i in 6:
		var dir := _radial(i * 2.4)
		var side := dir.cross(Vector3.UP)
		var height := 0.92 - i * 0.107
		var base := dir * 0.066 - Vector3.UP * 0.105
		var tip := dir * (0.11 + i * 0.091) + Vector3.UP * height
		var reach := dir * 0.11 + Vector3.UP * 0.09
		if slot in [0, 3, 4]:
			_sail(base, tip, side * 0.14, reach)
			_sweep([base, tip * 0.49 + reach, tip], [0.086, 0.058, 0.002], [ROOT, SHELL, VEIN], 3)
		elif i < 2:
			var stem := tip - Vector3.UP * 0.13
			if slot in [1, 5, 7]:
				_sweep([base, stem, tip - Vector3.UP * 0.074, tip],
					[0.072, 0.034, 0.167, 0.005], [ROOT, BARK, LAMP, SHELL], 5)
			else:
				_sweep([base, stem * 0.63 - dir * 0.14, stem - Vector3.UP * 0.063, stem, tip],
					[0.052, 0.032, 0.036, 0.091, 0.003], [ROOT, BARK, VEIN, LAMP, VEIN], 6)
		else:
			_sail(base, tip, side * (0.15 + i * 0.014), reach + Vector3.UP * 0.12)
			_sweep([base, tip * 0.36, tip], [0.086, 0.067, 0.004], [ROOT, BARK, SHELL], 3)


func _seed_bed(slot: int) -> ArrayMesh:
	_st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var spiked := slot in [0, 3, 4]
	for i in 4:
		var dir := _radial(i * 2.4)
		var tip := dir * (0.085 + 0.124 * i) + Vector3.UP * (0.96 - 0.17 * i)
		var radius := 0.09 if spiked else 0.118
		_sweep([dir * 0.11 + Vector3.DOWN * 0.14, tip * 0.57 - dir * 0.09, tip * 0.75, tip],
			[0.086, radius, radius * (0.72 if spiked else 1.09), 0.008],
			[ROOT, BARK, VEIN, LAMP], 5)
	_st.set_material(_skin)
	_st.index()
	return _st.commit()


func _mesh(slot: int, juvenile: bool) -> ArrayMesh:
	_st.begin(Mesh.PRIMITIVE_TRIANGLES)
	_film.begin(Mesh.PRIMITIVE_TRIANGLES)
	if juvenile:
		_juvenile(slot)
	else:
		match slot:
			0: _salt_ribs()
			1: _chimneys()
			2: _croziers()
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
	_quadrants(grove, _seed_bed(slot), buds, span, false)
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_value + 12239
	var skyline: Array[Transform3D] = []
	for i in 7:
		var angle := TAU * (i + rng.randf_range(-0.29, 0.29)) / 7.0
		var ray := Vector2.from_angle(angle)
		var distance_to_edge := span * 0.5 / maxf(absf(ray.x), absf(ray.y))
		var at := Vector2.ONE * span * 0.5 + ray * (distance_to_edge + rng.randf_range(12.0, 23.0))
		var height := rng.randf_range(13.5, 30.0)
		var width := height * rng.randf_range(0.67, 1.13)
		var pose := Basis(Vector3.UP, -angle + rng.randf_range(0.97, 2.16))
		skyline.append(Transform3D(pose.scaled_local(Vector3(width, height, width)), Vector3(at.x, -0.30, at.y)))
	_place(grove, adult, skyline, false)
