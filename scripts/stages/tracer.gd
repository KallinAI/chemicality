extends MeshInstance3D
## A single depth-tested draw for the muzzle and every pellet. Geometry is
## built only when the weapon fires. The game clock controls its lifetime.
var ribbons := ImmediateMesh.new()
var light := ShaderMaterial.new()
var stamp := -INF


func _init():
	light.shader = preload("res://scripts/stages/tracer.gdshader")
	mesh = ribbons
	cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	hide()


# Hidden until the first shot. The web loading pass collects the material
# and this sample mesh to link the actual firing shader before player input.
func prepare_sample():
	ribbons.surface_begin(Mesh.PRIMITIVE_TRIANGLES, light)
	strip(Vector3.LEFT, Vector3.RIGHT, Vector3.UP, Vector3.UP, 0, 1)
	ribbons.surface_end()


func step(field, gear):
	var sim = field.sim
	var age: float = (sim.time - sim.last_shot) / [.105, .112, .165, .116][gear.gun]
	if age >= 1.0:
		hide()
		return
	light.set_shader_parameter("age", age)
	if stamp == sim.last_shot:
		return
	stamp = sim.last_shot
	var muzzle: Vector3 = field.pilot.port.global_position
	var lens: Vector3 = field.camera.global_position
	var axes: Basis = field.camera.global_basis
	var size: float = [.14, .15, .19, .22][gear.gun]
	var radius: float = [.069, .053, .089, .046][gear.gun]
	light.set_shader_parameter("tint", gear.TINT[gear.gun])
	ribbons.clear_surfaces()
	ribbons.surface_begin(Mesh.PRIMITIVE_TRIANGLES, light)
	strip(muzzle - axes.x * size, muzzle + axes.x * size, axes.y * size, axes.y * size, -3, -1)
	beam(muzzle, field.pistol_target, lens, radius, gear.gun)
	for hit in sim.pellet_ends:
		beam(muzzle, hit, lens, radius * .69, gear.gun)
	ribbons.surface_end()
	show()


func beam(a: Vector3, b: Vector3, lens: Vector3, radius: float, gun: int):
	var side := (b - a).cross(lens - a).normalized()
	if side.is_zero_approx():
		return
	var steps := 13 if gun == 1 else 1
	var prev := a
	var width := side * radius
	for i in range(1, steps + 1):
		var t := float(i) / steps
		var pt := a.lerp(b, t)
		if gun == 1 and i < steps:
			pt += side * sin(i * 49.1 + stamp * 9.7) * sin(t * PI) * .14
		var tip := side * radius * (1.0 + minf(1.7, lens.distance_to(pt) * .15))
		strip(prev, pt, width, tip, float(i - 1) / steps, t)
		prev = pt
		width = tip


func strip(a: Vector3, b: Vector3, left: Vector3, right: Vector3, u: float, v: float):
	vertex(a - left, u, -1)
	vertex(a + left, u, 1)
	vertex(b + right, v, 1)
	vertex(b + right, v, 1)
	vertex(b - right, v, -1)
	vertex(a - left, u, -1)


func vertex(at: Vector3, u: float, v: float):
	ribbons.surface_set_uv(Vector2(u, v))
	ribbons.surface_add_vertex(at)
