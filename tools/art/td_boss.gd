extends MeshInstance3D
## Tower-only species. A plate, limb or tusk is built between two contacts,
## using three irregular rings and an exposed crown of fresh cleavage planes.

const ArmorFinish = preload("res://scripts/scavenge/armor_finish.gd")
const DARK := 0x18182a
const IVORY := 0xffe3ac

var rng := RandomNumberGenerator.new()
var surface := SurfaceTool.new()
var phase: float


func pose(kind: String, cycle: float) -> void:
	phase = cycle * TAU
	rng.seed = 167 + kind.hash()
	surface.begin(Mesh.PRIMITIVE_TRIANGLES)
	var material := StandardMaterial3D.new()
	material.roughness = 0.82
	surface.set_material(material)
	match kind:
		"warden": _warden()
		"behemoth": _behemoth()
		"colossus": _colossus()
	mesh = surface.commit()
	ArmorFinish.apply(mesh)


func _facet(a: Vector3, b: Vector3, c: Vector3, color: Color) -> void:
	surface.set_normal((b - a).cross(c - a).normalized())
	surface.set_color(color)
	surface.add_vertex(a)
	surface.add_vertex(c)
	surface.add_vertex(b)


func _crystal(start: Vector3, end: Vector3, width: float, depth: float, pigment: int, tip := false) -> void:
	const SIDES := 7
	var axis := start.direction_to(end)
	var side := axis.cross(Vector3.BACK if absf(axis.z) < 0.95 else Vector3.UP).normalized()
	var front := axis.cross(side)
	var base := Color.hex(pigment * 256 + 255).srgb_to_linear()
	var ring := PackedVector3Array()
	var offset := rng.randf_range(0.0, 0.6)
	for i in SIDES:
		var a := offset + (i + rng.randf_range(-0.12, 0.12)) * TAU / SIDES
		ring.append((side * width * cos(a) + front * depth * sin(a)) * rng.randf_range(0.82, 1.08))
	var foot := start.lerp(end, 0.13)
	var core := start.lerp(end, 0.36 if tip else 0.48)
	var shoulder := start.lerp(end, 0.63 if tip else 0.80)
	for i in SIDES:
		var a := ring[i]
		var b := ring[(i + 1) % SIDES]
		var w := 0.58 if tip else 0.82
		var color := base * rng.randf_range(0.72, 1.19)
		color.a = 0.18
		_facet(start, foot + b * 0.68, foot + a * 0.68, color)
		_facet(foot + a * 0.68, foot + b * 0.68, core + a, color)
		_facet(core + a, foot + b * 0.68, core + b, color)
		_facet(core + a, core + b, shoulder + a * w, color)
		_facet(shoulder + a * w, core + b, shoulder + b * w, color)
		color.a = 0.56
		_facet(shoulder + a * w, shoulder + b * w, end, color)


func _plate(center: Vector3, size: Vector3, pigment: int) -> void:
	var height := Vector3.UP * size.y
	_crystal(center - height, center + height, size.x, size.z, pigment)


func _leg(hip: Vector3, knee: Vector3, toe: Vector3, group: int, width: float, pigment: int) -> void:
	var cycle := fposmod(phase / TAU + group * 0.5, 1.0)
	var swing := smoothstep(0.65, 1.0, cycle)
	var stride := cycle / 0.65 - 0.5 if cycle < 0.65 else 0.5 - swing
	toe += Vector3(0, 0.12 * sin(PI * swing), 0.26 * stride)
	knee += Vector3(0, 0.04 * sin(PI * swing), 0.15 * stride)
	_crystal(hip, knee, width * 1.1, width, pigment)
	_crystal(knee, toe, width * 0.85, width * 0.86, pigment)
	_plate(knee, Vector3(1.12, 1.1, 1.16) * width, pigment)
	_plate(toe, Vector3(1.2, 0.62, 1.53) * width, pigment)
	for side in [-1, 1]:
		var nail := toe + Vector3(side * width * 0.52, 0, -width * 0.78)
		_crystal(nail, nail + Vector3(0, -0.035, -width * 1.38), width * 0.43, width * 0.48, IVORY, true)


func _warden() -> void:
	var brace := sin(phase) * 0.056
	var center := Vector3(0, 0.41 - absf(brace) * 0.5, 0)
	_plate(center, Vector3(0.49, 0.29, 0.46), 0x1b4134)
	# A layered fan spreads above two independently braced pincers.
	for i in range(-3, 4):
		var root := center + Vector3(i * 0.075, 0, 0.1)
		var top := center + Vector3(i * 0.21, 0.59 - absf(i) * 0.09 + brace, 0.29)
		_crystal(root, top, 0.17, 0.15, 0x4abd78 if i % 2 else 0x21715a)
		_crystal(top.lerp(root, 0.35), top + Vector3(0, 0.11, 0), 0.1, 0.12, 0xc0ef9b, true)
	_plate(center + Vector3(0, 0, -0.39), Vector3(0.27, 0.18, 0.16), DARK)
	for s in [-1, 1]:
		for i in 2:
			_leg(center, Vector3(s * 0.52, 0.35, i * 0.31), Vector3(s * 0.64, 0.06, i * 0.41 - 0.12),
				i + int(s > 0), 0.1, 0x337760)
		_plate(center + Vector3(s * 0.13, 0.04, -0.52), Vector3(0.076, 0.060, 0.07), 0xffcd46)
		var claw := Vector3(s * (0.62 + brace), 0.42, -0.42)
		_crystal(center, claw, 0.17, 0.17, 0x28634c)
		_plate(claw, Vector3(0.24, 0.2, 0.22), 0x61c892)
		_crystal(claw, claw + Vector3(-s * 0.18, 0.33 + brace, -0.15), 0.14, 0.11, 0xd0ef94, true)
		_crystal(claw, claw + Vector3(-s * 0.26, -0.08, -0.23), 0.13, 0.12, 0x83e2a7, true)


func _behemoth() -> void:
	var heave := cos(phase * 2.0) * 0.025
	var center := Vector3(0, 0.45 + heave, 0.12)
	_plate(center, Vector3(0.55, 0.41, 0.75), 0x472236)
	for i in 4:
		var ridge := center + Vector3(0, 0.27 + 0.045 * sin(i + phase), 0.43 - i * 0.29)
		_plate(ridge, Vector3(0.53, 0.16, 0.23), 0x8d4021)
		_plate(ridge + Vector3(0, 0.08, 0.03), Vector3(0.46, 0.15, 0.2), 0xe8871e)
		_crystal(ridge, ridge + Vector3(0, 0.4, 0.2), 0.12, 0.14, 0xffc653, true)
	var head := center + Vector3(0, -0.01, -0.64)
	_plate(head, Vector3(0.41, 0.27, 0.32), 0x843520)
	_plate(head + Vector3(0, 0.17, -0.05), Vector3(0.27, 0.12, 0.24), 0xf9b336)
	for s in [-1, 1]:
		for i in 3:
			var z := 0.55 - i * 0.4
			_leg(center, Vector3(s * 0.53, 0.36, z), Vector3(s * 0.58, 0.085, z - 0.04),
				i + int(s > 0), 0.146, 0xb95828)
		var tusk := head + Vector3(s * 0.3, -0.16, -0.08)
		var bend := tusk + Vector3(s * 0.12, 0.1, -0.33)
		_crystal(tusk, bend, 0.12, 0.12, 0xe6a654)
		_crystal(bend, bend + Vector3(-s * 0.09, 0.4, -0.17), 0.11, 0.1, IVORY, true)
		_plate(head + Vector3(s * 0.21, 0.05, -0.23), Vector3(0.084, 0.05, 0.07), 0xffedab)


func _colossus() -> void:
	var center := Vector3(0.04 * sin(phase), 0.73 + 0.04 * cos(phase * 2), 0)
	_plate(center, Vector3(0.69, 0.59, 0.53), 0x213656)
	for i in range(-2, 3):
		var root := center + Vector3(i * 0.18, 0.25, 0.13)
		var top := root + Vector3(i * 0.16, 0.81 - absf(i) * 0.2, 0.12)
		_crystal(root, top, 0.2, 0.26, 0x3e91bc)
		_crystal(root.lerp(top, 0.65), top + Vector3(i * 0.03, 0.1, 0.04), 0.125, 0.17, 0xc0f1ff, true)
	for s in [-1, 1]:
		_leg(center, Vector3(s * 0.48, 0.44, 0.5), Vector3(s * 0.47, 0.12, 0.55),
			int(s < 0), 0.21, 0x26568b)
		var shoulder := center + Vector3(s * 0.62, 0.14, -0.22)
		_leg(shoulder, Vector3(s * 0.86, 0.58, -0.39), Vector3(s * 0.84, 0.14, -0.58),
			int(s > 0), 0.25, 0x346599)
		_plate(shoulder, Vector3(0.375, 0.3, 0.37), 0x539dd4)
		_crystal(shoulder, shoulder + Vector3(0.46 * s, 0.46, 0), 0.16, 0.17, 0x94d4ef, true)
	var socket := center + Vector3(0, 0.06, -0.5)
	_plate(socket, Vector3(0.38, 0.39, 0.13), DARK)
	_plate(socket - Vector3(0, 0, 0.1), Vector3(0.24, 0.29, 0.1), 0x25c4df)
	_plate(socket - Vector3(0, 0, 0.17), Vector3(0.11, 0.16, 0.1), 0xceffff)
