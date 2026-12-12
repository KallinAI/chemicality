extends Node3D

const Mission = preload("res://scripts/scavenge/listening_operation.gd")
const SLATE := Color("#92938e")
const CLEAVE := Color("#b3ab98")
const ROOT := Color("#858175")
const QUARTZ := Color("#aeb7a8")
const STRESS := Color("#c9ac76")
const ECHO := Color("#91b0a1")
var moving := {}
var feed: Node3D
var broken_feed: Node3D
var recorder: Node3D
var resonator: Node3D
var analyser_light: Node3D
var floor_y := 0.25
var last_time := 0.0
var materials := {}
var stone_shader: Shader


func _init(sim) -> void:
	stone_shader = Shader.new()
	stone_shader.code = """shader_type spatial;
render_mode cull_disabled;
uniform vec4 mineral : source_color;
uniform sampler2D strata : source_color, filter_linear_mipmap, repeat_enable;
uniform sampler2D roughness_scan : filter_linear_mipmap, repeat_enable;
varying vec3 local_stone;
varying vec3 stone_normal;
void vertex() {
	local_stone = VERTEX;
	stone_normal = abs(NORMAL);
}
void fragment() {
	vec3 w = pow(stone_normal, vec3(5.0));
	w /= max(w.x + w.y + w.z, 0.001);
	vec3 scan = texture(strata, local_stone.zy * 0.31).rgb * w.x
		+ texture(strata, local_stone.xz * 0.31).rgb * w.y
		+ texture(strata, local_stone.xy * 0.31).rgb * w.z;
	float grain = texture(roughness_scan, local_stone.xz * 2.4 + local_stone.y * 0.13).r;
	ALBEDO = mineral.rgb * (vec3(0.65) + scan * 1.35) * COLOR.rgb;
	ROUGHNESS = clamp(0.81 + grain * 0.18, 0.81, 0.99);
	METALLIC = 0.0;
	SPECULAR = 0.23;
}
"""
	floor_y = sim.level.floor_height(Vector2(41, 41))
	var static_stone := Node3D.new()
	static_stone.name = "CleavedColony"
	add_child(static_stone)
	var index := 0
	for solid: Dictionary in sim.level.mission_solids:
		var id := String(solid.id)
		var rect: Rect2 = solid.rect
		var height: float = solid.height
		var base := Node3D.new()
		var dynamic := id.ends_with("_door") or id.begins_with("baffle_")
		(self if dynamic else static_stone).add_child(base)
		base.name = id
		base.position = sim.level.on_floor(rect.get_center())
		var dims := Vector3(rect.size.x, height, rect.size.y)
		var color := SLATE if id.begins_with("receiver_") else ROOT
		if dynamic:
			color = CLEAVE
			moving[id] = {"node":base, "solid":solid, "floor":base.position.y, "height":height}
			if not solid.enabled:
				base.position.y -= height + 0.12
		_rock(base, dims, Vector3.ZERO, color, index * 13 + 11)
		if id.begins_with("receiver_"):
			_inner_inclusions(base, rect, height, index)
		if id == "south_door":
			_breach_seam(base, rect)
		index += 1
	_build_feed()
	_build_service()
	_build_echo()
	_build_analyser()
	_batch(static_stone)
	for item: Dictionary in moving.values():
		_batch(item.node)
	for branch: Node3D in [feed, broken_feed, recorder, resonator, analyser_light]:
		_batch(branch)
	var independent: Array = [static_stone, feed, broken_feed, recorder, resonator, analyser_light]
	for item: Dictionary in moving.values():
		independent.append(item.node)
	_batch(self, independent)


func _material(color: Color, glow := false, smooth := false) -> Material:
	var key := str(color) + str(glow) + str(smooth)
	if materials.has(key):
		return materials[key]
	var mat: Material
	if glow or smooth:
		var crystal := StandardMaterial3D.new()
		crystal.albedo_color = color
		crystal.roughness = 0.38 if smooth else 0.64
		crystal.metallic = 0.0
		crystal.cull_mode = BaseMaterial3D.CULL_DISABLED
		crystal.vertex_color_use_as_albedo = true
		crystal.emission_enabled = glow
		crystal.emission = color
		crystal.emission_energy_multiplier = 0.24
		mat = crystal
	else:
		var rock := ShaderMaterial.new()
		rock.shader = stone_shader
		rock.set_shader_parameter("mineral", color)
		rock.set_shader_parameter("strata", load("res://assets/art/scavenge/field/folded-schist.jpg"))
		rock.set_shader_parameter("roughness_scan", load("res://assets/art/scavenge/field/ground-gravel-roughness.jpg"))
		mat = rock
	materials[key] = mat
	return mat


func _mesh(parent: Node3D, mesh: Mesh, at: Vector3, color: Color, glow := false, smooth := false) -> MeshInstance3D:
	var part := MeshInstance3D.new()
	part.mesh = mesh
	part.position = at
	part.material_override = _material(color, glow, smooth)
	parent.add_child(part)
	return part


func _facet(tool: SurfaceTool, a: Vector3, b: Vector3, c: Vector3, center: Vector3, shade := 1.0) -> void:
	var normal := (b - a).cross(c - a).normalized()
	var outward := normal.dot((a + b + c) / 3.0 - center) >= 0.0
	if not outward:
		normal = -normal
	tool.set_normal(normal)
	tool.set_color(Color(shade, shade, shade))
	for vertex: Vector3 in ([a, b, c] if outward else [a, c, b]):
		tool.set_uv(Vector2(vertex.x, vertex.y))
		tool.add_vertex(vertex)


func _rock(parent: Node3D, dims: Vector3, at: Vector3, color: Color, seed_value: int) -> void:
	var tool := SurfaceTool.new()
	tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_value
	var bevel_x := minf(0.12 / dims.x, 0.17)
	var bevel_z := minf(0.12 / dims.z, 0.17)
	var rim: Array[Vector2] = [Vector2(-0.5 + bevel_x, -0.5), Vector2(0.12, -0.5), Vector2(0.5 - bevel_x, -0.5),
		Vector2(0.5, -0.5 + bevel_z), Vector2(0.5, 0.11), Vector2(0.5, 0.5 - bevel_z),
		Vector2(0.5 - bevel_x, 0.5), Vector2(-0.17, 0.5), Vector2(-0.5 + bevel_x, 0.5),
		Vector2(-0.5, 0.5 - bevel_z), Vector2(-0.5, -0.12), Vector2(-0.5, -0.5 + bevel_z)]
	var rings: Array[PackedVector3Array] = []
	var center := Vector3(0, dims.y * 0.4, 0)
	# Pairs at the same elevation expose real overhanging bedding planes, not texture stripes.
	var elevations := [-0.12 / dims.y, 0.17, 0.27, 0.27, 0.43, 0.49, 0.49, 0.65, 0.74, 0.74, 0.90]
	var recesses := [0.0, 0.035, 0.22, 0.015, 0.08, 0.29, 0.025, 0.07, 0.24, 0.04, 0.18]
	var bed_tilt := rng.randf_range(-0.16, 0.16)
	var cut := rng.randf_range(-0.10, 0.10)
	for row in elevations.size():
		var points := PackedVector3Array()
		for n in rim.size():
			var uv := rim[n]
			var recess: float = recesses[row]
			var width_x := maxf(dims.x - recess * 2.0, dims.x * 0.62)
			var width_z := maxf(dims.z - recess * 2.0, dims.z * 0.62)
			var elevation: float = elevations[row]
			if row > 0:
				elevation += uv.x * bed_tilt + uv.y * cut + sin(n * 2.3 + seed_value) * 0.022
			if row == elevations.size() - 1:
				elevation = 0.78 + fposmod(n * 0.317 + seed_value * 0.19, 0.22)
			var fracture := maxf(0.0, sin(n * 2.7 + seed_value)) * 0.075
			var x := uv.x * width_x
			var z := uv.y * width_z
			if absf(uv.x) == 0.5:
				x -= signf(uv.x) * fracture
			if absf(uv.y) == 0.5:
				z -= signf(uv.y) * fracture
			points.append(Vector3(x, elevation * dims.y, z))
		rings.append(points)
	for row in rings.size() - 1:
		for n in rim.size():
			var next := (n + 1) % rim.size()
			var shade := rng.randf_range(0.88, 1.06)
			if row in [2, 5, 8]:
				shade = 0.64
			elif row in [3, 6, 9]:
				shade = 1.15
			_facet(tool, rings[row][n], rings[row][next], rings[row + 1][next], center, shade)
			_facet(tool, rings[row][n], rings[row + 1][next], rings[row + 1][n], center, shade * 0.97)
	var top := rings[-1]
	var footprint := PackedVector2Array()
	for point: Vector3 in top:
		footprint.append(Vector2(point.x, point.z))
	var cap := Geometry2D.triangulate_polygon(footprint)
	for n in range(0, cap.size(), 3):
		_facet(tool, top[cap[n]], top[cap[n + 1]], top[cap[n + 2]], center, rng.randf_range(0.85, 1.1))
	_mesh(parent, tool.commit(), at, color)


func _shard(parent: Node3D, dims: Vector3, at: Vector3, color: Color, glow := false) -> MeshInstance3D:
	var points: Array[Vector3] = [Vector3(-0.43, -0.5, -0.35), Vector3(0.5, -0.42, -0.2),
		Vector3(0.39, -0.32, 0.5), Vector3(-0.5, -0.46, 0.28), Vector3(-0.3, 0.28, -0.5),
		Vector3(0.27, 0.5, -0.28), Vector3(0.34, 0.31, 0.35), Vector3(-0.33, 0.42, 0.25)]
	var tool := SurfaceTool.new()
	tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	for face: Array in [[0, 1, 2, 3], [0, 4, 5, 1], [1, 5, 6, 2], [2, 6, 7, 3], [3, 7, 4, 0], [4, 7, 6, 5]]:
		_facet(tool, points[face[0]] * dims, points[face[1]] * dims, points[face[2]] * dims, Vector3.ZERO)
		_facet(tool, points[face[0]] * dims, points[face[2]] * dims, points[face[3]] * dims, Vector3.ZERO)
	return _mesh(parent, tool.commit(), at, color, glow, true)


func _inner_inclusions(parent: Node3D, rect: Rect2, height: float, seed_value: int) -> void:
	var inward := rect.get_center().direction_to(Vector2(41, 33))
	var edge := Vector2(inward.x * rect.size.x * 0.48, inward.y * rect.size.y * 0.48)
	for n in 4:
		var shift := (n - 1.5) * 0.19
		var at := Vector3(edge.x + inward.y * shift, height * (0.24 + n * 0.10), edge.y - inward.x * shift)
		var inclusion := _shard(parent, Vector3(0.14, 0.35 + n * 0.04, 0.13), at, QUARTZ)
		inclusion.rotation = Vector3(0.3 * sin(seed_value), seed_value + n * 0.4, 0.55 + sin(n * 2.0) * 0.2)


func _breach_seam(parent: Node3D, rect: Rect2) -> void:
	var offset := Mission.BREACH - rect.get_center()
	for n in 8:
		var seam := _shard(parent, Vector3(0.065, 0.27, 0.055), Vector3(offset.x + sin(n * 2.1) * 0.09, 0.48 + n * 0.25, offset.y), STRESS, n in [3, 4])
		seam.rotation.z = sin(n * 2.1) * 0.35
	_shard(parent, Vector3(0.21, 0.19, 0.11), Vector3(offset.x, 1.45, offset.y), STRESS, true)


func _build_feed() -> void:
	var stem := Node3D.new()
	add_child(stem)
	stem.position = Vector3(Mission.FEED.x, floor_y, Mission.FEED.y)
	for side in [-1.0, 1.0]:
		var blade := _shard(stem, Vector3(0.16, 0.65, 0.19), Vector3(side * 0.4, 1.16, -0.13), QUARTZ)
		blade.rotation.z = -side * 0.24
	feed = Node3D.new()
	stem.add_child(feed)
	feed.position.y = 1.45
	for n in 7:
		var filament := _shard(feed, Vector3(0.16, 0.07, 0.065), Vector3((n - 3) * 0.105, sin(n * 1.2) * 0.035, 0), STRESS, true)
		filament.rotation.z = cos(n) * 0.23
	broken_feed = Node3D.new()
	stem.add_child(broken_feed)
	for side in [-1.0, 1.0]:
		_shard(broken_feed, Vector3(0.12, 0.13, 0.07), Vector3(side * 0.32, 1.39, -0.02), QUARTZ)
	broken_feed.visible = false


func _build_service() -> void:
	var root := Node3D.new()
	add_child(root)
	root.position = Vector3(Mission.SERVICE.x, floor_y, Mission.SERVICE.y)
	root.rotation.y = PI * 0.5
	# The open mineral throat sits beyond its solid root so the scanner has a clear sightline.
	for n in 9:
		var angle := n * TAU / 9.0
		var plate := _shard(root, Vector3(0.26, 0.42, 0.12), Vector3(cos(angle) * 0.31, 1.35 + sin(angle) * 0.32, -0.19), QUARTZ)
		plate.rotation.z = angle - PI * 0.5
	resonator = Node3D.new()
	root.add_child(resonator)
	resonator.position.y = 1.35
	_shard(resonator, Vector3(0.16, 0.22, 0.09), Vector3(0, 0, -0.03), ECHO, true)


func _build_echo() -> void:
	recorder = Node3D.new()
	add_child(recorder)
	recorder.position = Vector3(Mission.RECORDER.x, floor_y + 0.28, Mission.RECORDER.y)
	var core := _shard(recorder, Vector3(0.32, 0.58, 0.24), Vector3.ZERO, ECHO, true)
	core.rotation.z = -0.22
	for n in 4:
		var flake := _shard(recorder, Vector3(0.22, 0.13, 0.28), Vector3(sin(n * 2.0) * 0.18, -0.19, cos(n * 2.0) * 0.12), QUARTZ)
		flake.rotation.y = n * 2.1


func _build_analyser() -> void:
	var kit := Node3D.new()
	add_child(kit)
	kit.position = Vector3(Mission.UPLINK.x, floor_y + 1.04, Mission.UPLINK.y - 0.55)
	var body := BoxMesh.new()
	body.size = Vector3(0.52, 0.16, 0.36)
	_mesh(kit, body, Vector3(0, 0.08, 0), Color("#474e4b"), false, true)
	var panel := BoxMesh.new()
	panel.size = Vector3(0.33, 0.025, 0.24)
	_mesh(kit, panel, Vector3(-0.035, 0.17, 0), Color("#788c83"), false, true)
	analyser_light = Node3D.new()
	kit.add_child(analyser_light)
	_shard(analyser_light, Vector3(0.04, 0.02, 0.07), Vector3(0.19, 0.18, 0.07), ECHO, true)


func _batch(branch: Node3D, excluded: Array = []) -> void:
	var groups := {}
	var remove: Array[MeshInstance3D] = []
	for part: MeshInstance3D in branch.find_children("*", "MeshInstance3D", true, false):
		if excluded.any(func(node): return node == part or node.is_ancestor_of(part)):
			continue
		var transform := part.transform
		var parent := part.get_parent() as Node3D
		while parent != branch:
			transform = parent.transform * transform
			parent = parent.get_parent() as Node3D
		var material: Material = part.material_override
		var key := material.get_instance_id()
		if not groups.has(key):
			var tool := SurfaceTool.new()
			tool.begin(Mesh.PRIMITIVE_TRIANGLES)
			tool.set_material(material)
			groups[key] = tool
		for surface in part.mesh.get_surface_count():
			groups[key].append_from(part.mesh, surface, transform)
		remove.append(part)
	for part: MeshInstance3D in remove:
		part.free()
	for tool: SurfaceTool in groups.values():
		var batch := MeshInstance3D.new()
		batch.mesh = tool.commit()
		branch.add_child(batch)


func sync(sim) -> void:
	var mission = sim.fieldwork.authored.get(0)
	if mission == null:
		return
	var dt := clampf(sim.time - last_time, 0.0, 0.1)
	last_time = sim.time
	for item: Dictionary in moving.values():
		var offset := 0.0 if item.solid.enabled else -float(item.height) - 0.12
		item.node.position.y = move_toward(item.node.position.y, float(item.floor) + offset, dt * 14.0)
	feed.visible = not mission.feed_cut
	broken_feed.visible = mission.feed_cut
	feed.scale.y = 1.0 + sin(sim.time * 11.0) * 0.12
	recorder.visible = not mission.pursuit_started
	resonator.scale = Vector3.ONE * (0.8 if mission.service_used else 1.0 + sin(sim.time * 2.3) * 0.06)
	analyser_light.visible = mission.completed or fmod(sim.time, 2.0) < 1.65
