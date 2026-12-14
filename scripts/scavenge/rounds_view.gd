extends MultiMeshInstance3D
## Rounds of the same style share one depth-tested draw. The muzzle offset
## converges on the collision ray as each projectile clears the weapon.
var kind: String
var rank: int
var muzzle_offset: Vector2
var occupied := 0
static var _material: StandardMaterial3D


func _init(id: String, offset: Vector2, capacity: int, ammo_rank: int) -> void:
	kind = id
	rank = ammo_rank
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
		if volley["rank"] != rank:
			continue
		var d: float = volley["distance"]
		var launch_basis: Basis = volley["basis"]
		for round_data: Dictionary in volley["rounds"]:
			var ray: Vector3 = round_data["ray"]
			var port: Vector2 = volley.get("view_offset", muzzle_offset * (1.0 - scoped))
			if kind == "cinder":
				port.y += -0.048 if int(round_data["port"]) % 2 == 1 else 0.048
			var remaining := clampf(1.0 - d / minf(3.8, maxf(0.01, round_data["limit"])), 0.0, 1.0)
			var near_offset := Vector3(port.x, port.y, -0.56 * (1.0 - scoped)) * remaining
			var center: Vector3 = volley["origin"] + ray * d + launch_basis * near_offset
			# A scoped shot is born inside the sight. Let it clear the lens.
			if scoped > 0.8 and d < 0.35:
				continue
			var roll := (d * 1.8 + float(round_data["port"]) * 2.1) if kind != "ferrite" else d * 0.38
			# Face the wake along the visible approach, including its initial convergence.
			var tangent := ray
			if remaining > 0.0:
				tangent = (ray - launch_basis * Vector3(port.x, port.y, 0.0) / 3.8).normalized()
			var flight := Basis.looking_at(tangent) * Basis(Vector3.FORWARD, roll)
			var size_factor := lerpf(0.24, 1.0, smoothstep(0.0, 2.4, d))
			if round_data["port"] >= 3:
				size_factor *= 0.65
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
			_plume(s, Vector3.BACK * 0.14, 0.081, 1.13 if rank >= 1 else 0.63, Color("#ffac43"))
			if rank == 2:
				_helix(s)
		"neon":
			var cores := [Vector3.ZERO] if rank < 2 else [Vector3.LEFT * 0.095, Vector3.RIGHT * 0.095]
			for core: Vector3 in cores:
				var glow := Color("#9fffea") if core.x > 0.0 else Color("#ff82d1")
				var colors := [Color("#ffa7d8"), Color("#c349aa"), Color("#ff65b8"), Color("#fff1e1")]
				if rank == 2:
					colors = [glow.lightened(0.5), glow.darkened(0.18), glow, Color("#fff1e1")]
				_shell(s, [-0.091, -0.062, 0.0, 0.060, 0.090], [0.0, 0.065, 0.091, 0.066, 0.0],
					colors, 12, core)
				_plume(s, core + Vector3.BACK * 0.04, 0.082, 0.64 if rank >= 1 else 0.39, glow)
			_orbit(s, Vector3(1, 0.4, 0).normalized(), 0.21 if rank == 2 else 0.145, 0.95, Color("#ffb0df"))
			_orbit(s, Vector3(-0.5, 1, 0).normalized(), 0.119, 0.86, Color("#94ffe0"))
		"cinder":
			# Irregular hot clinker, wider at the broken face than at the point.
			_shell(s, [-0.122, -0.040, -0.017, 0.016, 0.072], [0.0, 0.058, 0.064, 0.052, 0.0],
				[Color("#ffe6a0"), Color("#913c29"), Color("#fff0a2"), Color("#ff9d45")], 5)
			_plume(s, Vector3.BACK * 0.03, 0.066, 0.57 if rank >= 1 else 0.32, Color("#ff843b"))
	if _material == null:
		_material = StandardMaterial3D.new()
		_material.vertex_color_use_as_albedo = true
		_material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		_material.cull_mode = BaseMaterial3D.CULL_DISABLED
	s.set_material(_material)
	return s.commit()


static func _shell(s: SurfaceTool, z: Array, radii: Array, colors: Array, sides: int, offset := Vector3.ZERO) -> void:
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
				s.add_vertex(p + offset)


## A tapered wake with a pale core. The radial gradient also reads from directly
## behind a round, the view the shooter gets down the sight.
static func _plume(s: SurfaceTool, at: Vector3, radius: float, length: float, rim: Color) -> void:
	var white_hot := rim.lightened(0.90)
	for i in 3:
		var section := Vector2.from_angle(i * TAU / 3.0) * radius
		var across := Vector3(section.x,section.y,0.0)
		var normal := Vector3(-across.y,across.x,0.0)
		s.set_color(white_hot)
		s.add_vertex(at + across * 0.67)
		s.set_color(rim)
		s.add_vertex(at + across * 1.17 + normal * 0.44 + Vector3.BACK * length * 0.36)
		s.set_color(rim.darkened(0.29))
		s.add_vertex(at + across * 1.38 + normal * 0.90 + Vector3.BACK * length * 0.85)
	for i in 16:
		for j in [i, i + 1]:
			var edge := Vector2.from_angle(j * TAU / 16.0) * radius
			s.set_color(rim)
			s.add_vertex(at + Vector3(edge.x, edge.y, 0.0))
		s.set_color(white_hot)
		s.add_vertex(at + Vector3.BACK * length)


static func _helix(s: SurfaceTool) -> void:
	for i in 24:
		var a := Vector2.from_angle(i * TAU / 16.0) * 0.12
		var b := a.rotated(TAU / 16.0)
		var start := Vector3(a.x, a.y, i * 0.027)
		var end := Vector3(b.x, b.y, (i + 1) * 0.027)
		var width := Vector3.BACK * 0.045
		s.set_color(Color("#fff2b8").lerp(Color("#ef964c"), i / 24.0))
		for p in [start, start + width, end, end, start + width, end + width]:
			s.add_vertex(p)


static func _orbit(s: SurfaceTool, axis: Vector3, radius: float, tilt: float, col: Color) -> void:
	for i in 24:
		var a := Vector3.RIGHT.rotated(Vector3.BACK, i * TAU / 24).rotated(axis, tilt)
		var b := Vector3.RIGHT.rotated(Vector3.BACK, (i + 1) * TAU / 24).rotated(axis, tilt)
		var inner := radius - 0.015
		s.set_color(col.darkened(0.18 * (1.0 + a.z)))
		for p in [a * inner, a * radius, b * radius, a * inner, b * radius, b * inner]:
			s.add_vertex(p)
