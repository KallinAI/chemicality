extends RefCounted
## Canyon surfaces and dressing. The generated cells still define where the survivor can walk.

const Level = preload("res://scripts/scavenge/level.gd")
const Visuals = preload("res://scripts/visuals.gd")
const Sculpt = preload("res://scripts/scavenge/creature_mesh.gd")
const GROUND = preload("res://assets/art/biomes-v3.png")
const GEOLOGY = [preload("res://assets/art/scavenge/canyon-geology-1-v1.png"),
	preload("res://assets/art/scavenge/canyon-geology-2-v1.png")]
const RIDGES = [preload("res://assets/art/scavenge/canyon-ridges-1-v1.png"),
	preload("res://assets/art/scavenge/canyon-ridges-2-v1.png")]
const EQUIPMENT = preload("res://assets/art/scavenge/survey-equipment-v1.png")
const CANYON = preload("res://assets/art/scavenge/canyon.gdshader")
const GROUND_LIGHT = preload("res://assets/art/scavenge/ground-light.gdshader")

const CELL_PIXELS := 240
const BASELINE := 222
const CARDINAL := [Vector2i.LEFT, Vector2i.RIGHT, Vector2i.UP, Vector2i.DOWN]
const EQUIPMENT_HEIGHTS := [148, 188, 149, 149]
const HABITAT_FOG := [
	Color("#311b24"), Color("#24373d"), Color("#172a35"), Color("#272641"),
	Color("#1b2732"), Color("#142f29"), Color("#312139"), Color("#2b3020"),
]


static func fog(tid: String) -> Color:
	return HABITAT_FOG[maxi(0, Visuals.ORDER.find(tid))]


static func build(level: Level, tid: String, forward: Vector2, seed: int) -> Node3D:
	var scene := Node3D.new()
	var slot := maxi(0, Visuals.ORDER.find(tid))
	var accent := Game.type_color(tid) if not tid.is_empty() else Color("#8dbbd1")
	var wreck_at := _wreck_position(level, forward)
	var exit_at := level.center_of(level.exit)
	scene.add_child(_canyon_mesh(level, slot, accent, wreck_at, exit_at))
	_dress_rooms(scene, level, slot, accent, seed)
	_distant_rim(scene, level, slot, seed)

	var wreck := equipment(0, 1.23)
	wreck.position += Vector3(wreck_at.x, 0, wreck_at.y)
	scene.add_child(wreck)
	scene.add_child(ground_light(wreck_at, 1.45, Color(1.0, 0.52, 0.21, 0.45), false))
	return scene


static func _canyon_mesh(level: Level, slot: int, accent: Color, wreck_at: Vector2, exit_at: Vector2) -> MeshInstance3D:
	var ground := SurfaceTool.new()
	var walls := SurfaceTool.new()
	ground.begin(Mesh.PRIMITIVE_TRIANGLES)
	walls.begin(Mesh.PRIMITIVE_TRIANGLES)
	var tint: Color = HABITAT_FOG[slot].lerp(Color("#bacee4"), 0.75)
	for y in level.size:
		for x in level.size:
			var cell := Vector2i(x, y)
			if not level.is_open(cell):
				continue
			var corners := [cell, cell + Vector2i.RIGHT, cell + Vector2i.ONE, cell + Vector2i.DOWN]
			var floor_points: Array[Vector3] = []
			var floor_colors: Array[Color] = []
			var floor_uvs: Array[Vector2] = []
			for vertex: Vector2i in corners:
				floor_points.append(_at(vertex, level.cell_size))
				floor_colors.append(_floor_color(level, vertex))
				floor_uvs.append(Vector2(vertex) * 0.42)
			_quad(ground, floor_points, floor_uvs, floor_colors)
			for d: Vector2i in CARDINAL:
				if level.is_open(cell + d):
					continue
				var face := _wall_edge(cell, d)
				_wall(level, walls, face[0], face[1], d)

	ground.set_material(_canyon_material(GROUND, _tile(GROUND, slot, Vector2i(4, 2)), tint, accent, wreck_at, exit_at, true))
	var rock: Texture2D = GEOLOGY[slot / 4]
	walls.set_material(_canyon_material(rock, _tile(rock, slot % 4, Vector2i(2, 2)), tint, accent, wreck_at, exit_at))
	var node := MeshInstance3D.new()
	node.mesh = walls.commit(ground.commit())
	return node


static func _floor_color(level: Level, at: Vector2i) -> Color:
	var openings := 0
	for off in [Vector2i.ZERO, Vector2i.LEFT, Vector2i.UP, -Vector2i.ONE]:
		openings += int(level.is_open(at + off))
	return Color.WHITE.darkened(0.35 - openings * 0.075)


static func _wall_edge(c: Vector2i, d: Vector2i) -> Array[Vector2i]:
	match d:
		Vector2i.LEFT:
			return [c + Vector2i.DOWN, c]
		Vector2i.RIGHT:
			return [c + Vector2i.RIGHT, c + Vector2i.ONE]
		Vector2i.UP:
			return [c, c + Vector2i.RIGHT]
		_:
			return [c + Vector2i.ONE, c + Vector2i.DOWN]


static func _wall(level: Level, st: SurfaceTool, start: Vector2i, end: Vector2i, outward: Vector2i) -> void:
	var low_a := _at(start, level.cell_size)
	var low_b := _at(end, level.cell_size)
	var high_a := low_a + Vector3.UP * level.rim_height(start)
	var high_b := low_b + Vector3.UP * level.rim_height(end)
	var facing := 0.94 if outward.x != 0 else 0.76
	var mid := low_a.lerp(low_b, 0.48)
	var top_mid := high_a.lerp(high_b, 0.48) - Vector3.UP * 0.11
	var side := Vector3(outward.x, 0, outward.y)
	# Cut shallow recesses into the solid side of the collision edge, leaving the
	# foot and the shoulders on the cell boundary so the passage still reads clearly.
	var left_notch := low_a.lerp(high_a, 0.42)
	var right_notch := low_b.lerp(high_b, 0.42)
	var mid_notch := mid.lerp(top_mid, 0.51) + side * 0.24
	var lower_notch := mid.lerp(top_mid, 0.19) + side * 0.06
	var shelf := side * (level.cell_size * 0.46)
	_rock_face(st, [left_notch, mid_notch, lower_notch, low_a], outward, facing * 0.71)
	_rock_face(st, [mid_notch, right_notch, low_b, lower_notch], outward, facing * 0.54)
	_rock_face(st, [lower_notch, low_b, low_a], outward, facing * 0.48)
	_rock_face(st, [high_a, top_mid, mid_notch, left_notch], outward, facing * 0.95)
	_rock_face(st, [top_mid, high_b, right_notch, mid_notch], outward, facing * 0.80)
	_rock_face(st, [high_a + shelf + Vector3.UP * 0.12, high_b + shelf + Vector3.UP * 0.12, high_b, high_a],
		outward, minf(1.0, facing * 1.08))


static func _rock_face(st: SurfaceTool, points: Array[Vector3], outward: Vector2i, value: float) -> void:
	var uv: Array[Vector2] = []
	var colors: Array[Color] = []
	for p in points:
		var along := p.x if outward.x == 0 else p.z
		uv.append(Vector2(along * 0.37, 1.05 - p.y * 0.37))
		colors.append(Color.WHITE.darkened(1.0 - value))
	_quad(st, points, uv, colors)


static func _tile(tex: Texture2D, index: int, grid: Vector2i) -> Vector4:
	var size := tex.get_size() / Vector2(grid)
	var rect := Rect2(Vector2(index % grid.x, index / grid.x) * size, size).grow(-2)
	var start := rect.position / tex.get_size()
	var span := rect.size / tex.get_size()
	return Vector4(start.x, start.y, span.x, span.y)


static func _canyon_material(tex: Texture2D, tile: Vector4, tint: Color, accent: Color, wreck_at: Vector2, exit_at: Vector2, floor_surface := false) -> ShaderMaterial:
	var mat := ShaderMaterial.new()
	mat.shader = CANYON
	mat.set_shader_parameter("surface_art", tex)
	mat.set_shader_parameter("floor_surface", floor_surface)
	mat.set_shader_parameter("tile", tile)
	mat.set_shader_parameter("ambient", tint)
	mat.set_shader_parameter("mineral_light", accent)
	mat.set_shader_parameter("wreck_at", Vector3(wreck_at.x, 0.55, wreck_at.y))
	mat.set_shader_parameter("beacon_at", Vector3(exit_at.x, 1.1, exit_at.y))
	return mat


static func _quad(st: SurfaceTool, points: Array[Vector3], uvs: Array[Vector2], colors: Array[Color]) -> void:
	var indices := [0, 1, 2] if points.size() == 3 else [0, 1, 2, 0, 2, 3]
	for i in indices:
		st.set_color(colors[i])
		st.set_uv(uvs[i])
		st.add_vertex(points[i])


static func _at(grid_point: Vector2i, scale: float) -> Vector3:
	return Vector3(grid_point.x * scale, 0, grid_point.y * scale)


## Ground anchors just inside each closed edge. All props leave the center of passages open.
static func _wall_sites(level: Level, room: Rect2i, inset: float) -> Array[Vector2]:
	var sites: Array[Vector2] = []
	for y in range(room.position.y, room.end.y):
		for x in range(room.position.x, room.end.x):
			var cell := Vector2i(x, y)
			for d: Vector2i in CARDINAL:
				if not level.is_open(cell + d):
					sites.append(level.center_of(cell) + Vector2(d) * (level.cell_size * 0.5 - inset))
	return sites


static func _wreck_position(level: Level, forward: Vector2) -> Vector2:
	var start := level.center_of(level.start)
	var best := start - forward * 1.35
	var score := INF
	for room in level.rooms:
		if not room.has_point(level.start):
			continue
		for at in _wall_sites(level, room, 0.55):
			var delta := at - start
			if delta.length() <= 1.8:
				continue
			var penalty := absf(delta.normalized().dot(forward) - 0.72) * 8.0 + absf(delta.length() - 3.4)
			if penalty < score:
				score = penalty
				best = at
	return best


static func _dress_rooms(scene: Node3D, level: Level, slot: int, accent: Color, seed: int) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = seed + 2819
	var start := level.center_of(level.start)
	var exit := level.center_of(level.exit)
	for room in level.rooms:
		var plates: Array[Dictionary] = []
		var horns: Array[Dictionary] = []
		_scree(plates, room, level, HABITAT_FOG[slot].lerp(accent, 0.23), rng)
		var sites := _wall_sites(level, room, 0.33)
		sites = sites.filter(func(p): return p.distance_to(start) > 2.6 and p.distance_to(exit) > 1.9)
		var count := rng.randi_range(2, 4)
		for n in mini(count, sites.size()):
			if sites.is_empty():
				break
			var at: Vector2 = sites[rng.randi_range(0, sites.size() - 1)]
			var height := rng.randf_range(0.58, 0.91) if n == 0 else rng.randf_range(0.18, 0.39)
			for i in 3:
				var shift := Vector2.from_angle(rng.randf_range(0.0, TAU)) * rng.randf_range(0.0, 0.23)
				var p := at + shift
				if not level.is_open(level.cell_at(p)):
					continue
				var h := height * rng.randf_range(0.35, 0.94)
				var color: Color = HABITAT_FOG[slot].lerp(accent, (0.30 + rng.randi_range(0, 4) * 0.115))
				var parts := plates if n > 0 else horns
				parts.append(_rock(Vector3(p.x, h * 0.42, p.y), Vector3(h * 0.72, h, h * 0.68), color,
					Vector3(rng.randf_range(-23, 23), rng.randf_range(0, 360), rng.randf_range(-19, 19))))
			if n == 0:
				scene.add_child(ground_light(at, 0.60, Color(accent, 0.28), false))
			# Cluster each landmark around one wall segment, away from other room accents.
			sites = sites.filter(func(p): return p.distance_to(at) >= 1.35)
		Sculpt.rock_batch(scene, "plate", plates)
		Sculpt.rock_batch(scene, "horn", horns)
	_threshold_lights(scene, level)


static func _scree(plates: Array[Dictionary], room: Rect2i, level: Level, palette: Color, rng: RandomNumberGenerator) -> void:
	var sites := _wall_sites(level, room, 0.59)
	if sites.is_empty():
		return
	for i in 3:
		var at: Vector2 = sites[rng.randi_range(0, sites.size() - 1)]
		for chip in 3:
			var shift := Vector2.from_angle(rng.randf_range(0.0, TAU)) * rng.randf_range(0.07, 0.36)
			var p := at + shift
			var width := rng.randf_range(0.11, 0.31)
			var height := width * rng.randf_range(0.30, 0.65)
			plates.append(_rock(Vector3(p.x, height * 0.24, p.y), Vector3(width, height, width * 0.79),
				palette.lightened((0.05 + rng.randi_range(0, 3) * 0.055)), Vector3(0, rng.randf_range(0, 360), rng.randf_range(-9, 9))))


static func _rock(at: Vector3, size: Vector3, color: Color, rotation: Vector3) -> Dictionary:
	var basis := Basis.from_euler(rotation * (PI / 180.0)).scaled_local(size)
	return {"transform": Transform3D(basis, at), "color": color}


## A second silhouette beyond the map grid frames openings without entering the walkable canyon.
static func _distant_rim(scene: Node3D, level: Level, slot: int, seed: int) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = seed + 18487
	var half := level.size * level.cell_size * 0.5
	var center := Vector2.ONE * half
	var offset := rng.randf_range(0.16, 0.46)
	for i in 7:
		var bearing := Vector2.from_angle(i * TAU / 7.0 + offset)
		var at := center + bearing * (half / maxf(absf(bearing.x), absf(bearing.y)) + rng.randf_range(4.0, 9.5))
		var ridge := _billboard_cell(RIDGES[slot / 4], slot % 4, 2, rng.randf_range(8.8, 15.2) / 98.0)
		ridge.position += Vector3(at.x, 1.45, at.y)
		ridge.flip_h = i % 2 == 1
		ridge.modulate = Color("#829bb2").lerp(HABITAT_FOG[slot], 0.20)
		scene.add_child(ridge)


static func _threshold_lights(scene: Node3D, level: Level) -> void:
	var strips := SurfaceTool.new()
	strips.begin(Mesh.PRIMITIVE_TRIANGLES)
	for room in level.rooms:
		for y in range(room.position.y, room.end.y):
			for x in range(room.position.x, room.end.x):
				var cell := Vector2i(x, y)
				for d: Vector2i in CARDINAL:
					if room.has_point(cell + d) or not level.is_open(cell + d):
						continue
					var edge := level.center_of(cell) + Vector2(d) * level.cell_size * 0.48
					var tangent := Vector2(-d.y, d.x)
					for side in [-1.0, 1.0]:
						var pos: Vector2 = edge + tangent * side * level.cell_size * 0.37
						_mark_strip(strips, pos, Vector2(d), tangent)
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.vertex_color_use_as_albedo = true
	mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	strips.set_material(mat)
	var nodes := MeshInstance3D.new()
	nodes.mesh = strips.commit()
	scene.add_child(nodes)


static func _mark_strip(surface: SurfaceTool, flat: Vector2, along: Vector2, across: Vector2) -> void:
	var points: Array[Vector3] = []
	for offset in [-along * 0.32 - across * 0.045, along * 0.32 - across * 0.045,
			along * 0.32 + across * 0.045, -along * 0.32 + across * 0.045]:
		var p: Vector2 = flat + offset
		points.append(Vector3(p.x, 0.017, p.y))
	var light := Color("#397b91")
	_quad(surface, points, [Vector2.ZERO, Vector2.RIGHT, Vector2.ONE, Vector2.DOWN],
		[light.darkened(0.6), light, light, light.darkened(0.6)])


static func equipment(slot: int, height: float) -> Sprite3D:
	return _billboard_cell(EQUIPMENT, slot, 2, height / float(EQUIPMENT_HEIGHTS[slot]))


static func _billboard_cell(tex: Texture2D, index: int, cols: int, pixel_size: float) -> Sprite3D:
	var s := Sprite3D.new()
	s.texture = tex
	s.region_enabled = true
	s.region_rect = Rect2(Vector2(index % cols, index / cols) * CELL_PIXELS, Vector2.ONE * CELL_PIXELS)
	s.billboard = BaseMaterial3D.BILLBOARD_FIXED_Y
	s.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR
	s.alpha_cut = SpriteBase3D.ALPHA_CUT_DISCARD
	s.alpha_scissor_threshold = 0.30
	s.pixel_size = pixel_size
	s.position.y = (BASELINE - CELL_PIXELS * 0.5) * pixel_size
	return s


static func ground_light(at: Vector2, radius: float, color: Color, ring: bool) -> MeshInstance3D:
	var disc := MeshInstance3D.new()
	var plane := PlaneMesh.new()
	plane.size = Vector2.ONE * radius * (2.22 if ring else 2.0)
	var mat := ShaderMaterial.new()
	mat.shader = GROUND_LIGHT
	mat.set_shader_parameter("tint", color)
	mat.set_shader_parameter("ring_strength", 1.0 if ring else 0.0)
	plane.material = mat
	disc.mesh = plane
	disc.position = Vector3(at.x, 0.015 if ring else 0.012, at.y)
	return disc
