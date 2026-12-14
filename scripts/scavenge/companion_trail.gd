extends MultiMeshInstance3D
## A single draw follows the minimap's walkable cells, including newly opened passages.

const LIMIT := 5
var waypoints: Array[Transform3D] = []


func _init() -> void:
	cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	multimesh = MultiMesh.new()
	multimesh.transform_format = MultiMesh.TRANSFORM_3D
	multimesh.use_colors = true
	multimesh.mesh = _crystal()
	multimesh.instance_count = LIMIT
	multimesh.visible_instance_count = 0


func _crystal() -> ArrayMesh:
	var surface := SurfaceTool.new()
	surface.begin(Mesh.PRIMITIVE_TRIANGLES)
	var tip := Vector3(0, 0.02, -0.39)
	var notch := Vector3(0, 0, 0.02)
	var crest := Vector3(0, 0.14, -0.15)
	for side in [-1, 1]:
		var wing := Vector3(0.29 * side, 0, 0.24)
		for point in [tip, wing, crest, crest, wing, notch, tip, notch, wing]:
			surface.set_color(Color.WHITE if point == crest or point == tip else Color("#43889a"))
			surface.add_vertex(point)
	var material := StandardMaterial3D.new()
	material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	material.cull_mode = BaseMaterial3D.CULL_DISABLED
	material.vertex_color_use_as_albedo = true
	surface.set_material(material)
	return surface.commit()


func set_route(level, trail: PackedVector2Array, pixels_per_cell: float) -> void:
	waypoints.clear()
	var scale_to_world: float = level.cell_size / pixels_per_cell
	for i in range(1, mini(trail.size(), LIMIT + 1)):
		var point := trail[i] * scale_to_world
		var heading := trail[i - 1].direction_to(trail[i])
		if heading.is_zero_approx():
			continue
		var basis: Basis = level.floor_basis(point) * Basis.looking_at(Vector3(heading.x, 0, heading.y))
		waypoints.append(Transform3D(basis, level.on_floor(point, 0.08)))


func update_trail(elapsed: float, tint: Color) -> void:
	var count := mini(waypoints.size(), ceili(elapsed * 10.0))
	if multimesh.visible_instance_count != count:
		multimesh.visible_instance_count = count
	for i in count:
		var wave := 0.5 + 0.5 * cos(elapsed * 6.0 - i * 0.93)
		var scale_factor := (0.59 + wave * 0.26) * (1.0 - 0.09 * i)
		var marker := waypoints[i].scaled_local(Vector3.ONE * scale_factor)
		marker.origin.y += wave * 0.085
		multimesh.set_instance_transform(i, marker)
		multimesh.set_instance_color(i, tint.lightened(0.14 + 0.28 * wave))
