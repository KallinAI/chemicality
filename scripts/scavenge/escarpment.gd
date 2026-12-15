extends RefCounted
## The skyline repeats the canyon's cleavage at geological scale.
const Level = preload("res://scripts/scavenge/level.gd")
const FieldPreparation = preload("res://scripts/scavenge/field_preparation.gd")
const Mineral = preload("res://scripts/scavenge/mineral_forms.gd")
const Visuals = preload("res://scripts/visuals.gd")


static func populate(ridges: Node3D, level: Level, seed_value: int, _material: Material, province: String, prep: FieldPreparation) -> void:
	var sectors := {}
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_value + 18487
	var span := level.size * level.cell_size
	var center := Vector2.ONE * span * 0.5
	var marks: Array[Vector2] = []
	prep.progress.emit("Surveying mineral ridges…")
	for i in 250:
		var cell := Vector2i(rng.randi_range(1, level.size - 2), rng.randi_range(1, level.size - 2))
		var at := level.center_of(cell)
		if level.is_open(cell) or marks.any(func(p: Vector2): return p.distance_squared_to(at) < 70.0):
			continue
		var clear := true
		for y in range(-1, 2):
			for x in range(-1, 2):
				if level.is_open(cell + Vector2i(x, y)):
					clear = false
		if not clear:
			continue
		if not await prep.checkpoint():
			return
		marks.append(at)
		# The full fan footprint fits a surveyed 3x3 patch, including its root.
		var frame := Transform3D(Basis(Vector3.UP, 0.54 + rng.randf_range(-0.21, 0.21)), level.on_floor(at, -0.10))
		var height := level.rim_height(cell) - frame.origin.y + rng.randf_range(3.2, 6.0)
		Mineral.fan(_sector(sectors, at), frame, Vector3(4.5, height, 2.0), rng)
		if marks.size() == 7:
			break
	for i in 13:
		prep.progress.emit("Surveying the mineral horizon  %d / 13" % (i + 1))
		if not await prep.checkpoint():
			return
		var angle := (i + rng.randf_range(-0.18, 0.18)) * TAU / 13.0
		var ray := Vector2.from_angle(angle)
		var distance_to_edge := span * 0.5 / maxf(absf(ray.x), absf(ray.y))
		var at := center + ray * (distance_to_edge + rng.randf_range(20.0, 26.0))
		var tangent := ray.orthogonal()
		var basis := Basis(Vector3(tangent.x, 0, tangent.y), Vector3.UP, Vector3(ray.x, 0, ray.y))
		basis *= Basis.from_euler(Vector3(rng.randf_range(-0.10, 0.10), rng.randf_range(-0.32, 0.32), rng.randf_range(-0.16, 0.16)))
		var frame := Transform3D(basis, Vector3(at.x, -0.6, at.y))
		var height := rng.randf_range(10.0, 23.0)
		var width := rng.randf_range(15.0, 24.0)
		Mineral.fan(_sector(sectors, at), frame, Vector3(width, height, rng.randf_range(4.0, 7.0)), rng)
		if i % 4 == 1:
			var shell := frame * Transform3D(Basis(Vector3.FORWARD, rng.randf_range(-0.20, 0.20)), Vector3(width * 0.17, height * 0.43, -1.7))
			Mineral.geode(_sector(sectors, at), shell, Vector3(width * 0.53, height * 0.58, 3.4), rng, 0.0)
	var skyline := SurfaceTool.new()
	skyline.begin(Mesh.PRIMITIVE_TRIANGLES)
	await _horizon(skyline, center, span, rng, prep)
	if prep.cancelled:
		return
	sectors[Vector2i(-100, -100)] = skyline
	var finish := Mineral.material(maxi(0, Visuals.ORDER.find(province)))
	for surface: SurfaceTool in sectors.values():
		if not await prep.checkpoint():
			return
		prep.add_terrain_faces(surface.commit_to_arrays()[Mesh.ARRAY_VERTEX])
		surface.index()
		surface.set_material(finish)
		var ridge := MeshInstance3D.new()
		ridge.name = "CleavedMineralRange"
		ridge.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		ridge.mesh = surface.commit()
		ridges.add_child(ridge)


static func _sector(sectors: Dictionary, at: Vector2) -> SurfaceTool:
	var key := Vector2i((at / 24.0).floor())
	if not sectors.has(key):
		var surface := SurfaceTool.new()
		surface.begin(Mesh.PRIMITIVE_TRIANGLES)
		sectors[key] = surface
	return sectors[key]


static func _horizon(st: SurfaceTool, center: Vector2, span: float, rng: RandomNumberGenerator, prep: FieldPreparation) -> void:
	var phase := rng.randf_range(0.0, TAU)
	var previous := PackedVector3Array()
	const SEGMENTS := 192
	for i in SEGMENTS + 1:
		if i % 16 == 0 and not await prep.checkpoint():
			return
		var a := TAU * (i % SEGMENTS) / SEGMENTS
		var ray := Vector2.from_angle(a)
		var foot := span * 0.5 / maxf(absf(ray.x), absf(ray.y))
		var teeth := sin(a * 35.0 + phase) + 0.54 * sin(a * 79.0)
		var ridge := 6.0 + 9.0 * pow(absf(sin(a * 6.0 + phase)), 0.65) + 3.0 * sin(a * 19.0)
		ridge += 2.45 * teeth
		# Seal the gap below the skyline even from the top of a flooded terrace.
		var row := PackedVector3Array()
		for band in 6:
			var t := (band - 2) / 3.0
			var distance_from_edge := 29.0 + t * (19.0 + 4.0 * teeth)
			var elevation := ridge * t - 0.3
			if band == 0:
				distance_from_edge = -0.8
				elevation = -0.47
			elif band == 1:
				distance_from_edge = 10.0
				elevation = 2.4 + 1.64 * sin(a * 15.0 + phase) + 0.62 * teeth
			var p := center + ray * (foot + distance_from_edge)
			row.append(Vector3(p.x, elevation, p.y))
		if not previous.is_empty():
			for band in 5:
				Mineral.quad(st, Transform3D.IDENTITY, previous[band], row[band], row[band + 1], previous[band + 1], 0.61 + band * 0.06)
		previous = row
