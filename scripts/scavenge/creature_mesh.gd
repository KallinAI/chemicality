extends RefCounted
## Reusable hard-surface profiles. Local forward is -Z.

const CARAPACE = preload("res://assets/art/scavenge/carapace.gdshader")
const CHAMFER := [
	Vector2(0.5, 0.32), Vector2(0.32, 0.5), Vector2(-0.32, 0.5), Vector2(-0.5, 0.32),
	Vector2(-0.5, -0.32), Vector2(-0.32, -0.5), Vector2(0.32, -0.5), Vector2(0.5, -0.32),
]

static var meshes := {}
static var rock_material: ShaderMaterial


## One instance batch per room and rock shape keeps the original relief and colors.
static func rock_batch(parent: Node3D, shape: String, parts: Array[Dictionary]) -> void:
	if parts.is_empty():
		return
	var batch := MultiMesh.new()
	batch.transform_format = MultiMesh.TRANSFORM_3D
	batch.use_colors = true
	batch.mesh = _mesh(shape)
	batch.instance_count = parts.size()
	for i in parts.size():
		batch.set_instance_transform(i, parts[i]["transform"])
		batch.set_instance_color(i, parts[i]["color"])
	if rock_material == null:
		rock_material = ShaderMaterial.new()
		rock_material.shader = CARAPACE
	var node := MultiMeshInstance3D.new()
	node.multimesh = batch
	node.material_override = rock_material
	node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(node)


static func _mesh(kind: String) -> ArrayMesh:
	if meshes.has(kind):
		return meshes[kind]
	# The profile is (height, radius X, radius Z, Z offset).
	var bands: Array
	var sides := 8
	var square := false
	var weathered := false
	match kind:
		"armor":
			square = true
			bands = [[-0.50, 0.40, 0.40, 0], [-0.37, 0.50, 0.50, 0], [0.36, 0.50, 0.50, 0], [0.50, 0.39, 0.37, 0]]
		"wedge":
			square = true
			bands = [[-0.50, 0.43, 0.48, 0], [-0.32, 0.50, 0.51, 0], [0.21, 0.44, 0.40, 0.05], [0.50, 0.24, 0.27, 0.17]]
		"blade":
			square = true
			bands = [[-0.50, 0.36, 0.37, -0.10], [-0.13, 0.48, 0.47, -0.11],
				[0.18, 0.35, 0.31, 0.05], [0.52, 0.033, 0.039, 0.32]]
		"lens", "hub":
			sides = 12
			bands = [[-0.50, 0.35, 0.35, 0], [-0.32, 0.50, 0.50, 0], [0.26, 0.50, 0.50, 0], [0.50, 0.38, 0.38, 0]]
		"column":
			sides = 6
			bands = [[-0.52,0.48,0.48,0],[-0.14,0.50,0.50,0],[0.36,0.48,0.48,0],[0.47,0.44,0.44,0.02],[0.51,0.31,0.31,0.04]]
		"crystal":
			sides = 6
			bands = [[-0.50, 0.38, 0.34, 0.04], [-0.15, 0.50, 0.47, 0.03], [0.28, 0.46, 0.44, 0], [0.42, 0.28, 0.30, -0.04], [0.52, 0.072, 0.049, -0.10]]
		"horn":
			sides = 5
			weathered = true
			bands = [[-0.50, 0.45, 0.44, 0.0], [-0.11, 0.35, 0.32, -0.05],
				[0.20, 0.20, 0.18, -0.20], [0.55, 0.025, 0.03, -0.31]]
		_:
			weathered = true
			bands = [[-0.48, 0.36, 0.45, 0.02], [-0.23, 0.52, 0.53, 0.01],
				[0.14, 0.46, 0.52, 0.0], [0.48, 0.24, 0.31, -0.12]]
	var rings: Array[PackedVector3Array] = []
	for j in bands.size():
		var band: Array = bands[j]
		var ring := PackedVector3Array()
		for i in sides:
			var dir: Vector2 = CHAMFER[i] * 2.0 if square else Vector2.from_angle((i + (0.17 if weathered and j % 2 else 0.0)) * TAU / sides)
			var taper := 1.0 + sin(i * 29.0 + j * 12.3) * 0.093 if weathered else 1.0
			ring.append(Vector3(dir.x * float(band[1]) * taper, band[0], dir.y * float(band[2]) * taper + float(band[3])))
		rings.append(ring)
	var surface := SurfaceTool.new()
	surface.begin(Mesh.PRIMITIVE_TRIANGLES)
	for j in range(1, rings.size()):
		for i in sides:
			var next := (i + 1) % sides
			var a := rings[j - 1][i]
			var b := rings[j - 1][next]
			var c := rings[j][next]
			var d := rings[j][i]
			var radial := Vector3(a.x + b.x, 0, a.z + b.z - 2.0 * float(bands[j - 1][3]))
			var tint := 0.82 + 0.13 * absf(sin(i * 9.19 + j * 6.3))
			if square and j != 2:
				tint = 1.0
			_face(surface, a, b, c, radial, tint)
			_face(surface, a, c, d, radial, tint if not weathered else tint * 0.96)
	for i in range(1, sides - 1):
		_face(surface, rings[0][0], rings[0][i], rings[0][i + 1], Vector3.DOWN, 0.75)
		_face(surface, rings[-1][0], rings[-1][i], rings[-1][i + 1], Vector3.UP, 1.0)
	var baked := surface.commit()
	meshes[kind] = baked
	return baked


static func _face(surface: SurfaceTool, a: Vector3, b: Vector3, c: Vector3, outward: Vector3, shade: float) -> void:
	var normal := (c - a).cross(b - a).normalized()
	var flip := normal.dot(outward) < 0.0
	for point in [a, c if flip else b, b if flip else c]:
		surface.set_normal(-normal if flip else normal)
		surface.set_color(Color(shade, shade, shade))
		surface.add_vertex(point)
