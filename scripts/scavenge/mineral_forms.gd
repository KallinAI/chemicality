extends RefCounted
## Shared fracture anatomy: broad cleaved fans and hollow, accreting mineral shells.
const SHADER = preload("res://assets/art/scavenge/bank-growth.gdshader")
const GRAIN = preload("res://assets/art/scavenge/field/bedded-shale.jpg")
const RELIEF = preload("res://assets/art/scavenge/field/folded-schist-relief.jpg")


static func material(slot: int) -> ShaderMaterial:
	var finish := ShaderMaterial.new()
	finish.shader = SHADER
	finish.set_shader_parameter("grain", GRAIN)
	finish.set_shader_parameter("relief", RELIEF)
	finish.set_shader_parameter("region_tint", Color(["#395659", "#5b5260", "#743f32", "#5b486f", "#3c4751", "#30534a", "#504c69", "#664937"][slot]))
	finish.set_shader_parameter("vein_tint", Color(["#60e6cf", "#8ddbe5", "#ffb25e", "#df9bec", "#ffa154", "#b6e990", "#9ef4cb", "#9adaff"][slot]))
	return finish


static func triangle(st: SurfaceTool, frame: Transform3D, a: Vector3, b: Vector3, c: Vector3, shade: float, inclusion := 0.0, living := 0.0) -> void:
	var va := frame * a
	var vb := frame * b
	var vc := frame * c
	st.set_normal((vc - va).cross(vb - va).normalized())
	st.set_color(Color(shade, inclusion, 0.0, living))
	st.set_uv(Vector2.ZERO)
	st.add_vertex(va)
	st.add_vertex(vb)
	st.add_vertex(vc)


static func quad(st: SurfaceTool, frame: Transform3D, a: Vector3, b: Vector3, c: Vector3, d: Vector3, shade: float, inclusion := 0.0, living := 0.0) -> void:
	triangle(st, frame, a, b, c, shade, inclusion, living)
	triangle(st, frame, a, c, d, shade, inclusion, living)


static func fan(st: SurfaceTool, frame: Transform3D, size: Vector3, rng: RandomNumberGenerator) -> void:
	# Each leaf widens away from a common root, then breaks across its cleavage.
	# The complete fan is bounded by +/-size.x/2 and +/-size.z/2.
	var leaves := rng.randi_range(5, 7)
	var fold := rng.randf_range(-0.09, 0.09)
	for leaf in leaves:
		var fraction := float(leaf) / (leaves - 1)
		var spread := fraction * 2.0 - 1.0
		var height := size.y * (0.61 + 0.39 * sin(fraction * PI)) * rng.randf_range(0.88, 1.0)
		var tip := spread * size.x * 0.29
		var width := size.x * rng.randf_range(0.17, 0.24)
		var root := spread * size.x * 0.065
		var notch := rng.randf_range(0.07, 0.16)
		var profile := PackedVector2Array([
			Vector2(root - width * 0.25, -0.08),
			Vector2(root - width * 0.62, height * 0.19),
			Vector2(tip - width * 0.83, height * 0.72),
			Vector2(tip - width * 0.61, height * 0.96),
			Vector2(tip - width * 0.12, height),
			Vector2(tip + width * 0.24, height * (1.0 - notch)),
			Vector2(tip + width * 0.73, height * (0.96 - notch)),
			Vector2(tip + width * 0.77, height * 0.56),
			Vector2(root + width * 0.29, 0.0)])
		var layer := (fraction - 0.5) * size.z * 0.39
		var thickness := size.z * rng.randf_range(0.10, 0.155)
		var center := Vector3(lerpf(root, tip, 0.54), height * 0.48, layer - thickness * 1.83)
		var front := PackedVector3Array()
		var back := PackedVector3Array()
		for p in profile:
			var t := p.y / height
			var drift := t * size.z * fold + sin(t * PI) * size.z * 0.075
			drift += (p.x - lerpf(root, tip, t)) / width * size.z * 0.11 * spread
			front.append(Vector3(p.x, p.y, layer + drift - thickness))
			back.append(Vector3(p.x, p.y, layer + drift + thickness))
		var shade := rng.randf_range(0.64, 0.95)
		for i in profile.size():
			var j := (i + 1) % profile.size()
			triangle(st, frame, center, front[j], front[i], shade * (0.88 if i % 3 == 0 else 1.0))
			quad(st, frame, front[i], front[j], back[j], back[i], shade * 0.72, 0.64 if i in [3, 4, 5] else 0.0)
		for i in range(1, back.size() - 1):
			triangle(st, frame, back[0], back[i], back[i + 1], shade * 0.87)
		# Nested cleavage flakes share the blade's strike; only a few seams expose quartz.
		for seam in 3:
			var t := 0.25 + seam * 0.19
			var mid := lerpf(root, tip, t)
			var h := height * t
			var w := width * (0.43 + t * 0.35)
			var z := layer - thickness * 1.66 + t * size.z * fold
			var quartz := 0.92 if (leaf + seam) % 3 == 1 else 0.21
			quad(st, frame, Vector3(mid - w,h,z), Vector3(mid + w,h + height * 0.052,z),
				Vector3(mid + w * 0.9,h + height * 0.069,z + thickness * 0.4), Vector3(mid - w,h + height * 0.012,z + thickness * 0.4), shade, quartz)


static func fronds(st: SurfaceTool, frame: Transform3D, height: float) -> void:
	# Four folded vanes grow from the crevice below a shell. Keep the tips inside the bank.
	for i in 4:
		var side := -1.0 if i % 2 == 0 else 1.0
		var reach := height * (0.48 + i * 0.15)
		var root := Vector3(0, -0.18, 0)
		var left := Vector3(side * reach * 0.14 - 0.12, reach * 0.4, -0.13)
		var right := left + Vector3(0.24, 0.09, 0.05)
		var fold := (left + right) * 0.5 + Vector3(0, 0.06, -0.16)
		var tip := Vector3(side * (0.54 - i * 0.10), reach, i * 0.09 - 0.16)
		triangle(st, frame, root, left, fold, 0.61, 0.14, 0.3)
		triangle(st, frame, root, fold, right, 0.73, 0.3, 0.3)
		triangle(st, frame, left, tip, fold, 0.86, 0.72, 0.75)
		triangle(st, frame, fold, tip, right, 0.94, 0.46, 0.75)


static func geode(st: SurfaceTool, frame: Transform3D, size: Vector3, rng: RandomNumberGenerator, living := 1.0) -> void:
	# A through-cavity, not a dark decal. Two irregular rims join around a
	# thick porous wall, exposing sparse pale growth along the inner fracture.
	var sides := 18
	var phase := rng.randf_range(0.0, TAU)
	var outer_front := PackedVector3Array()
	var outer_back := PackedVector3Array()
	var inner_front := PackedVector3Array()
	var inner_back := PackedVector3Array()
	for i in sides:
		var angle := TAU * i / sides
		var outline := 0.83 + 0.12 * sin(angle * 3.0 + phase) + 0.045 * cos(angle * 7.0 - phase)
		var p := Vector2(cos(angle) * size.x * 0.5, (sin(angle) * 0.5 + 0.5) * size.y)
		var center := Vector2(0.065 * size.x, size.y * 0.53)
		var inset := center + (p - center) * (0.47 + 0.12 * sin(angle * 2.0 + phase))
		var depth := size.z * (0.37 + 0.12 * sin(angle * 3.0 + phase))
		outer_front.append(Vector3(p.x * outline, p.y * outline, -depth))
		outer_back.append(Vector3(p.x * outline * 0.87, p.y * outline * 0.96, size.z * 0.41))
		inner_front.append(Vector3(inset.x, inset.y, -depth * 0.84))
		inner_back.append(Vector3(inset.x * 0.86, inset.y, size.z * 0.37))
	for i in sides:
		var j := (i + 1) % sides
		var shade := 0.72 + 0.12 * sin(i * 2.31 + phase)
		quad(st, frame, outer_front[i], outer_front[j], inner_front[j], inner_front[i], shade, 0.03, living * 0.35)
		quad(st, frame, outer_front[i], outer_front[j], outer_back[j], outer_back[i], shade * 0.86)
		quad(st, frame, outer_back[i], inner_back[i], inner_back[j], outer_back[j], shade * 0.81)
		quad(st, frame, inner_front[i], inner_back[i], inner_back[j], inner_front[j], shade * 0.63, 0.20, living)
		if i % 3 == 0:
			var tip := inner_front[i].lerp(inner_front[j], 0.57)
			tip += Vector3(-tip.x * 0.12, (size.y * 0.53 - tip.y) * 0.14, size.z * 0.13)
			triangle(st, frame, inner_front[i], tip, inner_front[j], 0.86, 0.72, living)


static func colony(st: SurfaceTool, frame: Transform3D, size: Vector3, rng: RandomNumberGenerator) -> void:
	geode(st, frame, size, rng)
	for sign_value in [-1.0, 1.0]:
		var child := frame * Transform3D(Basis(Vector3.FORWARD, sign_value * 0.26), Vector3(sign_value * size.x * 0.31, size.y * 0.11, size.z * 0.15))
		geode(st, child, size * Vector3(0.41, rng.randf_range(0.34, 0.50), 0.63), rng)
