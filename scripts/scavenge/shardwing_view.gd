extends Node3D
## The field actor and the tower-defense bake both use this rig. Its rest pose
## faces -Z and the origin stays at the centre of the simulated body.
const FINISH = preload("res://assets/art/scavenge/shardwing.gdshader")
const CARBON := Color("#161429")
const SLATE := Color("#383252")
const RIDGE := Color("#62577e")
const OBSIDIAN := Color("#27243d")
const PATINA := Color("#157b86")
const SEA := Color("#1ebeb5")
const ICE := Color("#72ffe5")
const BRASS := Color("#ba6941")
const GOLD := Color("#ffa32d")
const SUN := Color("#ffdb64")
const SHOULDER := Vector3(0.215, 0.05, -0.06)
const WRIST := Vector3(0.534, 0.145, -0.165)
enum Segment { BODY, ARM, FAN, HIND, TAIL, FOOT }

static var _mesh: ArrayMesh
var _shell := MeshInstance3D.new()
var _finish := ShaderMaterial.new()
var _stroke := Vector4.ZERO
var _pose := Vector3.ZERO


func _init() -> void:
	if _mesh == null:
		_mesh = Sculpt.new().build()
	_shell.mesh = _mesh
	_finish.shader = FINISH
	_shell.material_override = _finish
	# A folded tip can swing above the rest AABB on the upstroke.
	_shell.custom_aabb = AABB(Vector3(-1.25, -1.1, -0.72), Vector3(2.5, 2.3, 2.1))
	add_child(_shell)
	pose(0.0)


func pose(phase: float, bank: float = 0.0, dive: float = 0.0, flash: float = 0.0, warning: float = 0.0) -> void:
	var angle := phase * TAU
	var sweep := angle + 0.12 * sin(angle + 0.8)
	var lift := sin(sweep)
	var strength := 1.0 - 0.89 * dive
	_stroke = Vector4(strength * (0.53 * lift - 0.12) + 0.31 * warning,
		strength * (0.36 * sin(sweep - 1.65) - 0.13) - 0.34 * dive,
		0.18 * cos(sweep + 0.36) * strength, 0.17 * sin(angle - 1.08))
	_pose = Vector3(0.07 * sin(angle - 0.72) - 0.19 * dive + 0.09 * warning, 0, bank)
	_shell.rotation = _pose
	_finish.set_shader_parameter("stroke", _stroke)
	_finish.set_shader_parameter("response", Vector4(dive, warning, flash, 0.0))


# The regular overlay would draw the undeformed wings in their rest pose.
func shield(strength: float) -> void:
	_finish.set_shader_parameter("barrier", strength)


func collapse(progress: float, side: float) -> void:
	var fold := smoothstep(0.0, 0.62, progress)
	var bounce := sin(smoothstep(0.62, 1.0, progress) * PI)
	_finish.set_shader_parameter("stroke", _stroke.lerp(Vector4(-0.42, -0.36, 0.2, 0.0), fold))
	_finish.set_shader_parameter("response", Vector4(0, 0, 0, fold))
	_shell.rotation = _pose.lerp(Vector3(-0.36 + bounce * 0.18, 0, side * (1.9 - bounce * 0.23)), fold)


class Sculpt:
	var surface := SurfaceTool.new()
	var side := 1.0
	var part := Segment.BODY

	func build() -> ArrayMesh:
		surface.begin(Mesh.PRIMITIVE_TRIANGLES)
		_body()
		for sign_side in [-1.0, 1.0]:
			side = sign_side
			_plates()
			_wing()
			_claws()
			_streamer()
		surface.index()
		return surface.commit()

	func _face(a: Vector3, b: Vector3, c: Vector3, inside: Vector3, dye: Color, light := 0.0) -> void:
		a.x *= side
		b.x *= side
		c.x *= side
		inside.x *= side
		var n := (c - a).cross(b - a).normalized()
		if n.dot(a - inside) < 0.0:
			n = -n
			var swap := b
			b = c
			c = swap
		surface.set_normal(n)
		surface.set_color(dye)
		surface.set_uv(Vector2(part, light))
		surface.add_vertex(a)
		surface.add_vertex(b)
		surface.add_vertex(c)

	# Successive sections of one mineral seam. Different taper and pitch at
	# either end give the plates a broken leading edge and a pointed tail.
	func _gem(at: Vector3, extent: Vector3, dye: Color, light := 0.0, facets := 10) -> void:
		var prev := PackedVector3Array()
		for layer in 4:
			var ring := PackedVector3Array()
			var angle := (float(layer) - 1.5) * 0.77
			for i in facets:
				var phi := TAU * (i + 0.5) / facets
				ring.append(at + extent * Vector3(cos(phi) * cos(angle), sin(phi) * cos(angle), sin(angle)))
			for i in facets:
				var j := (i + 1) % facets
				var color := dye * (0.95 + 0.05 * cos(i * 12.9))
				if layer == 0 or layer == 3:
					var apex := at + Vector3.BACK * extent.z * signf(angle)
					_face(ring[i], ring[j], apex, at, color, light)
				if layer != 0:
					_face(ring[i], ring[j], prev[i], at, color, light)
					_face(ring[j], prev[i], prev[j], at, color, light)
			prev = ring

	func _blade(root: Vector3, ridge: Vector3, tip: Vector3, width: Vector3, depth: Vector3, dye: Color, light := 0.0) -> void:
		var rim := [root, ridge - width, tip, ridge + width]
		for i in 4:
			var j := (i + 1) % 4
			_face(rim[i], rim[j], ridge + depth, ridge, dye * (1.0 - 0.095 * i), light)
			_face(rim[i], rim[j], ridge - depth, ridge, dye * (0.75 + 0.06 * i), light)

	func _spine(a: Vector3, b: Vector3, radius: float, color: Color, light := 0.0) -> void:
		var axis := a.direction_to(b)
		var u := axis.cross(Vector3.UP if absf(axis.y) < 0.91 else Vector3.RIGHT).normalized()
		_blade(a, a.lerp(b, 0.4), b, u * radius, axis.cross(u) * radius, color, light)

	func _body() -> void:
		_gem(Vector3(0, 0, 0.035), Vector3(0.257, 0.211, 0.395), CARBON, 0, 14)
		_gem(Vector3(0, 0.025, -0.202), Vector3(0.226, 0.202, 0.18), SLATE, 0, 14)
		_gem(Vector3(0, 0.024, -0.296), Vector3(0.186, 0.153, 0.118), BRASS, 0, 16)
		_gem(Vector3(0, 0.025, -0.334), Vector3(0.179, 0.139, 0.101), CARBON, 0, 16)
		_gem(Vector3(0, 0.023, -0.36), Vector3(0.155, 0.118, 0.093), GOLD, 0.85, 18)
		_gem(Vector3(0, 0.023, -0.407), Vector3(0.095, 0.09, 0.06), SUN, 0.82, 16)
		_gem(Vector3(0, 0.023, -0.445), Vector3(0.036, 0.084, 0.032), CARBON)
		_gem(Vector3(-0.034, 0.063, -0.466), Vector3(0.022, 0.02, 0.012), Color.WHITE, 0.88, 7)
		_blade(Vector3(0, 0.16, -0.32), Vector3(0, 0.239, -0.1), Vector3(0, 0.215, 0.24),
			Vector3(0.083, 0, 0), Vector3(0, 0.05, 0), RIDGE)
		_spine(Vector3(0, 0.222, -0.16), Vector3(0, 0.348, 0.124), 0.042, SEA, 0.18)

	func _plates() -> void:
		part = Segment.BODY
		for i in 4:
			var z := -0.125 + i * 0.117
			var r := 0.244 - 0.009 * i * i
			var a := Vector3(0.019, 0.192 - i * 0.015, z - 0.15)
			var b := Vector3(r, 0.12, z)
			var c := Vector3(r * 0.90, -0.038, z + 0.219)
			_blade(a, b, c, Vector3(0.006, -0.02, 0.115), Vector3(0.063, 0.09, 0.01), SLATE if i % 2 == 0 else RIDGE)
			_spine(b + Vector3(0.035, 0.047, 0.005), c, 0.019, SEA, 0.38)
		for i in 3:
			var base := Vector3(0.045, 0.20 - 0.035 * i, 0.055 + 0.095 * i)
			var base_tip := Vector3(0.101 - 0.016 * i, 0.154 - 0.09 * i, 0.358 + 0.056 * i)
			var ridge := Vector3(0.116, 0.215 - 0.058 * i, 0.213 + 0.093 * i)
			_blade(base, ridge, base_tip, Vector3(0.071, -0.031, -0.016), Vector3(0, 0.028, 0.036), SLATE)
			_spine(ridge + Vector3(0.005, 0.021, 0.023), base_tip, 0.017, SEA, 0.44)
		_blade(Vector3(0.01, 0.122, -0.405), Vector3(0.181, 0.177, -0.297), Vector3(0.334, 0.327, -0.016),
			Vector3(0.059, -0.088, -0.045), Vector3(0, 0.056, -0.05), SLATE)
		_spine(Vector3(0.024, 0.123, -0.41), Vector3(0.269, 0.182, -0.28), 0.023, PATINA, 0.29)
		_spine(Vector3(0.181, 0.22, -0.30), Vector3(0.335, 0.325, -0.011), 0.013, ICE, 0.41)
		_blade(Vector3(0.24, 0.07, -0.23), Vector3(0.186, -0.065, -0.34), Vector3(0.063, -0.208, -0.407),
			Vector3(0.05, -0.073, 0), Vector3(0.034, 0.021, -0.056), OBSIDIAN)
		_spine(Vector3(0.2, -0.026, -0.388), Vector3(0.065, -0.21, -0.41), 0.025, BRASS)
		_spine(Vector3(0.127, -0.098, -0.313), Vector3(0.084, -0.249, -0.324), 0.04, SUN, 0.06)

	func _wing() -> void:
		part = Segment.ARM
		_gem(SHOULDER, Vector3(0.098, 0.084, 0.112), SLATE, 0.0, 7)
		_blade(SHOULDER, Vector3(0.367, 0.127, -0.146), WRIST, Vector3(0, 0.04, -0.034),
			Vector3(0, 0.03, 0.058), RIDGE)
		_spine(SHOULDER + Vector3(0, 0.018, -0.066), WRIST, 0.025, BRASS)
		_blade(SHOULDER, Vector3(0.408, 0.047, 0.072), Vector3(0.538, -0.124, 0.317),
			Vector3(0.083, 0.087, -0.132), Vector3(-0.022, 0.027, 0.008), PATINA, 0.23)
		_gem(WRIST, Vector3(0.067, 0.055, 0.07), OBSIDIAN, 0.0, 8)
		_gem(WRIST - Vector3(0, 0, 0.055), Vector3(0.031, 0.029, 0.023), GOLD, 0.64, 7)

		part = Segment.FAN
		_spine(WRIST, WRIST + Vector3(-0.091, -0.112, 0.238), 0.044, OBSIDIAN)
		var ends := [Vector3(1.06, 0.469, -0.145), Vector3(1.102, 0.279, 0.065),
			Vector3(1.014, 0.059, 0.249), Vector3(0.873, -0.091, 0.334), Vector3(0.679, -0.148, 0.395)]
		for i in ends.size():
			var tip: Vector3 = ends[i]
			var base := WRIST + Vector3(-0.018 * i, -0.022 * i, 0.043 * i)
			var crown := base.lerp(tip, 0.61) + Vector3(0.011, 0.066, 0.012)
			var arc := Vector3(0.013 - i * 0.023, 0.072, -0.087)
			var face := Vector3(-0.012, 0.019, 0.024)
			_blade(base, crown, tip, arc, face, SEA if i % 2 else PATINA, 0.24)
			_blade(base.lerp(crown, 0.17), crown, tip, arc * 0.51, face * 1.43, ICE, 0.5)
			_spine(base, crown + arc, 0.026, OBSIDIAN)
			_spine(crown + arc, tip, 0.013, ICE, 0.32)
			_spine(base, crown - arc, 0.023, SLATE)
		_spine(WRIST, Vector3(0.86, 0.355, -0.22), 0.043, OBSIDIAN)
		_spine(Vector3(0.76, 0.291, -0.213), ends[0], 0.02, GOLD, 0.25)
		part = Segment.HIND
		for i in 3:
			var tip := Vector3(0.756 - i * 0.148, -0.129 - i * 0.003, 0.412 + i * 0.093)
			var crown := SHOULDER.lerp(tip, 0.61) + Vector3(0.038, 0.038, 0)
			_blade(SHOULDER, crown, tip, Vector3(0.089, 0.025, -0.083),
				Vector3(0.014, 0.055, 0.015), PATINA, 0.22)
			_spine(crown - Vector3(0, 0.043, 0), tip, 0.028, ICE, 0.37)
			_spine(SHOULDER, crown, 0.024, SLATE)

	func _streamer() -> void:
		part = Segment.TAIL
		var root := Vector3(0.079, 0.0, 0.238)
		var knee := Vector3(0.133, -0.122, 0.579)
		var end := Vector3(0.285, -0.194, 0.804)
		var tip := Vector3(0.364, -0.128, 1.019)
		_blade(root, Vector3(0.112, -0.033, 0.408), knee, Vector3(0.056, 0, 0), Vector3(0, 0.044, 0), SLATE)
		_spine(root, end, 0.024, SEA, 0.39)
		_blade(knee, end, tip, Vector3(0.073, 0, -0.032), Vector3(0, 0.055, 0), PATINA, 0.23)
		_gem(end, Vector3(0.041, 0.058, 0.056), GOLD, 0.66, 7)
		_spine(end, tip, 0.032, ICE, 0.54)

	func _claws() -> void:
		part = Segment.FOOT
		var hip := Vector3(0.13, -0.082, -0.078)
		var elbow := Vector3(0.252, -0.23, -0.032)
		var wrist := Vector3(0.158, -0.275, -0.145)
		_spine(hip, elbow, 0.079, SLATE)
		_gem(elbow, Vector3(0.04, 0.04, 0.053), BRASS, 0.0, 6)
		_spine(elbow, wrist, 0.047, OBSIDIAN)
		for i in 2:
			var outer := wrist + Vector3(i * 0.048, -0.074, -0.074)
			_spine(wrist, outer, 0.025, BRASS)
			_spine(outer, outer + Vector3(-0.02, 0.015, -0.081 + i * 0.022), 0.015, SUN, 0.03)
