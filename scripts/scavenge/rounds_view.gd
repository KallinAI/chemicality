extends MultiMeshInstance3D
## All flying player rounds share one depth-tested draw. The muzzle offset
## converges on the collision ray as each projectile clears the weapon.
var kind: String
var muzzle_offset: Vector2
var occupied := 0


func _init(id: String, offset: Vector2, capacity: int) -> void:
	kind = id
	muzzle_offset = offset
	cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	multimesh = MultiMesh.new()
	multimesh.transform_format = MultiMesh.TRANSFORM_3D
	multimesh.mesh = _mesh()
	multimesh.instance_count = capacity
	multimesh.visible_instance_count = 0


func sync(volleys: Array[Dictionary], scoped: float) -> void:
	if occupied == 0 and volleys.is_empty():
		return
	occupied = 0
	for volley in volleys:
		var d: float = volley["distance"]
		var launch_basis: Basis = volley["basis"]
		for round_data: Dictionary in volley["rounds"]:
			var ray: Vector3 = round_data["ray"]
			var port := muzzle_offset
			if kind == "cinder":
				port.y += -0.048 if round_data["port"] == 1 else 0.048
			var remaining := clampf(1.0 - d / minf(3.8, maxf(0.01, round_data["limit"])), 0.0, 1.0)
			var near_offset := Vector3(port.x, port.y, -0.56) * remaining * (1.0 - scoped)
			var center: Vector3 = volley["origin"] + ray * d + launch_basis * near_offset
			# A scoped shot is born inside the sight. Let it clear the lens.
			if scoped > 0.8 and d < 0.35:
				continue
			var roll := (d * 1.8 + float(round_data["port"]) * 2.1) if kind != "ferrite" else d * 0.38
			var flight := Basis.looking_at(ray) * Basis(Vector3.FORWARD, roll)
			if kind == "cinder":
				flight *= Basis(Vector3.RIGHT, d * 3.7 + float(round_data["port"]))
			var size_factor := lerpf(0.24, 1.0, smoothstep(0.0, 2.4, d))
			multimesh.set_instance_transform(occupied, Transform3D(flight.scaled(Vector3.ONE * size_factor), center))
			occupied += 1
	multimesh.visible_instance_count = occupied


func _mesh() -> ArrayMesh:
	var s := SurfaceTool.new()
	s.begin(Mesh.PRIMITIVE_TRIANGLES)
	match kind:
		"ferrite":
			# A long, faceted iron dart with a brass collar and a hot rear stamp.
			_shell(s, [-0.23, -0.06, 0.08, 0.10, 0.15, 0.16, 0.17], [0.0, 0.052, 0.052, 0.065, 0.065, 0.034, 0.0],
				[Color("#f5f0d4"), Color("#77909a"), Color("#d9a454"), Color("#9e7549"), Color("#ffd17e"), Color("#394851")], 8)
			for i in 4:
				var radial := Vector3.RIGHT.rotated(Vector3.BACK, PI * i / 2.0 + 0.3)
				s.set_color(Color("#c1c9bd"))
				var tip := radial * 0.098 + Vector3.BACK * 0.17
				var base := radial * 0.039
				var side := radial.cross(Vector3.BACK) * 0.020
				for vertex in [base + side, tip, base - side, base - side, tip, base + Vector3.BACK * 0.17]:
					s.add_vertex(vertex)
		"neon":
			_shell(s, [-0.091, -0.062, 0.0, 0.060, 0.090], [0.0, 0.065, 0.091, 0.066, 0.0],
				[Color("#ffa7d8"), Color("#c349aa"), Color("#ff65b8"), Color("#fff1e1")], 12)
			_orbit(s, Vector3(1, 0.4, 0).normalized(), 0.145, 0.95, Color("#ffb0df"))
			_orbit(s, Vector3(-0.5, 1, 0).normalized(), 0.119, 0.86, Color("#94ffe0"))
		"cinder":
			# Irregular hot clinker, wider at the broken face than at the point.
			_shell(s, [-0.122, -0.040, -0.017, 0.016, 0.072], [0.0, 0.058, 0.064, 0.052, 0.0],
				[Color("#ffe6a0"), Color("#913c29"), Color("#fff0a2"), Color("#ff9d45")], 5)
	var material := StandardMaterial3D.new()
	material.vertex_color_use_as_albedo = true
	material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	material.cull_mode = BaseMaterial3D.CULL_DISABLED
	s.set_material(material)
	return s.commit()


static func _shell(s: SurfaceTool, z: Array, radii: Array, colors: Array, sides: int) -> void:
	for band in colors.size():
		for i in sides:
			var a := Vector2.from_angle(i * TAU / sides)
			var b := Vector2.from_angle((i + 1) * TAU / sides)
			var lo_a := Vector3(a.x * radii[band], a.y * radii[band], z[band])
			var lo_b := Vector3(b.x * radii[band], b.y * radii[band], z[band])
			var hi_a := Vector3(a.x * radii[band + 1], a.y * radii[band + 1], z[band + 1])
			var hi_b := Vector3(b.x * radii[band + 1], b.y * radii[band + 1], z[band + 1])
			s.set_color(Color(colors[band]).darkened(0.10 + 0.16 * sin(i * 1.45)))
			for p in [lo_a, hi_a, hi_b, lo_a, hi_b, lo_b]:
				s.add_vertex(p)


static func _orbit(s: SurfaceTool, axis: Vector3, radius: float, tilt: float, col: Color) -> void:
	for i in 24:
		var a := Vector3.RIGHT.rotated(Vector3.BACK, i * TAU / 24).rotated(axis, tilt)
		var b := Vector3.RIGHT.rotated(Vector3.BACK, (i + 1) * TAU / 24).rotated(axis, tilt)
		var inner := radius - 0.015
		s.set_color(col.darkened(0.18 * (1.0 + a.z)))
		for p in [a * inner, a * radius, b * radius, a * inner, b * radius, b * inner]:
			s.add_vertex(p)
