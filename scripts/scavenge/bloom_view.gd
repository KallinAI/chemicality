extends MeshInstance3D
## A short-lived corolla at the contact point. Petal tips reach the same
## radius as the simulation, leaving the middle clear to see the target.
const DURATION := 0.36
static var flower: ArrayMesh
var radius: float
var light := StandardMaterial3D.new()


func _init(contact: Dictionary) -> void:
	if flower == null:
		flower = _flower()
	mesh = flower
	cast_shadow = SHADOW_CASTING_SETTING_OFF
	light.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	light.vertex_color_use_as_albedo = true
	light.cull_mode = BaseMaterial3D.CULL_DISABLED
	light.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	light.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	material_override = light
	radius = contact.radius
	position = contact.at
	var normal: Vector3 = Vector3.UP if contact.surface == "floor" else -contact.ray
	var guide := Vector3.FORWARD if absf(normal.y) > 0.99 else Vector3.UP
	basis = Basis.looking_at(-normal, guide)
	unfurl(0.0)


func unfurl(age: float) -> void:
	var t := clampf(age / DURATION, 0.0, 1.0)
	var reach := 0.085 + 0.915 * (1.0 - pow(1.0 - t, 3.8))
	scale = Vector3(reach, reach, 0.42 + 0.58 * sin(PI * t)) * radius
	light.albedo_color = Color(1, 1, 1, 1.0 - smoothstep(0.21, 1.0, t))


static func _flower() -> ArrayMesh:
	var surface := SurfaceTool.new()
	surface.begin(Mesh.PRIMITIVE_TRIANGLES)
	for petal in 10:
		var angle := TAU * petal / 10.0
		var span := 1.0 if petal % 2 == 0 else 0.72
		var last: Array[Vector3] = []
		for j in 13:
			var u := j / 12.0
			var radial := Vector3.RIGHT.rotated(Vector3.BACK, angle + u * 0.24)
			var across := radial.cross(Vector3.BACK)
			var arch := sin(PI * u)
			var mid := radial * span * (0.065 + 0.935 * u) + Vector3.BACK * (0.018 + 0.13 * arch + 0.07 * u * u)
			var w := 0.125 * span * arch * (0.6 + u)
			var row: Array[Vector3] = []
			for k: float in [-1.0, -0.82, 0.0, 0.82, 1.0]:
				row.append(mid + across * w * k + Vector3.BACK * arch * 0.038 * (1.0 - absf(k)))
			if j > 0:
				var flame := Color("#ffef8a").lerp(Color("#ff4716"), u)
				for k in 4:
					var edge := k == 0 or k == 3
					surface.set_color(Color(flame, (0.82 if edge else 0.23) * (0.52 + arch * 0.48)))
					for point in [last[k], row[k], row[k+1], last[k], row[k+1], last[k+1]]:
						surface.add_vertex(point)
			last = row
	return surface.commit()
