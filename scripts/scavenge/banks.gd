extends RefCounted
## Mineral colonies follow the same cleavage and sheltered contacts as their parent rock.
const Level = preload("res://scripts/scavenge/level.gd")
const FieldPreparation = preload("res://scripts/scavenge/field_preparation.gd")
const Mineral = preload("res://scripts/scavenge/mineral_forms.gd")
const AlienGrove = preload("res://scripts/scavenge/alien_grove.gd")
const MAX_WIDTH := [4.5, 5.03, 5.4, 5.4, 3.85, 4.75, 5.1, 4.9]
const CARDINAL := [Vector2i.UP, Vector2i.DOWN, Vector2i.LEFT, Vector2i.RIGHT]


static func populate(scene: Node3D, level: Level, slot: int, seed_value: int, prep: FieldPreparation) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_value + 60331
	var grove_rng := RandomNumberGenerator.new()
	grove_rng.seed = seed_value + 5443
	var crowns: Array[Transform3D] = []
	var shore: Array[Transform3D] = []
	var fans: Array[Dictionary] = []
	var colonies: Array[Dictionary] = []
	for y in range(1, level.size - 1):
		if not await prep.checkpoint():
			return
		for x in range(1, level.size - 1):
			var cell := Vector2i(x, y)
			if not level.is_open(cell):
				continue
			for step: Vector2i in CARDINAL:
				var wall := cell + step
				if level.is_open(wall):
					continue
				var inward := Vector2(step)
				var tangent := inward.orthogonal()
				var edge := level.center_of(cell) + inward * level.cell_size * 0.5
				var exposure := 0.5 + 0.5 * sin(edge.dot(Vector2(0.17, 0.25)) + level.cliff_phase)
				# Low fringe plants hug the wall below the survivor's sightline.
				if exposure < 0.72 and grove_rng.randf() < 0.37:
					var p := edge - inward * 0.22 + tangent * grove_rng.randf_range(-0.60, 0.60)
					var height := grove_rng.randf_range(0.32, 0.83)
					var width := grove_rng.randf_range(0.55, 0.91)
					var shape := Basis(Vector3.UP, grove_rng.randf_range(0, TAU)).scaled_local(Vector3(width, height, width))
					shore.append(Transform3D(shape, level.on_floor(p, -0.048)))
				var side := Vector2i(-step.y, step.x)
				var broad := true
				for offset in range(-1, 2):
					if level.is_open(wall + side * offset) or level.is_open(wall + side * offset + step):
						broad = false
				var candidate := {"at":edge, "inward":inward, "tangent":tangent, "wall":wall, "priority":rng.randf()}
				if broad and exposure > 0.24:
					fans.append(candidate)
				elif exposure > 0.37 and rng.randf() < 0.38:
					colonies.append(candidate)
	fans.sort_custom(func(a, b): return a.priority < b.priority)
	colonies.sort_custom(func(a, b): return a.priority < b.priority)
	var sectors := {}
	var occupied: Array[Vector2] = []
	var fan_count := 0
	for candidate in fans:
		var at: Vector2 = candidate.at
		if occupied.any(func(p: Vector2): return p.distance_squared_to(at) < 52.0):
			continue
		if not await prep.checkpoint():
			return
		occupied.append(at)
		var inward: Vector2 = candidate.inward
		var tangent: Vector2 = candidate.tangent
		var root := at + inward * 1.16
		var basis := Basis(Vector3(tangent.x, 0, tangent.y), Vector3.UP, Vector3(inward.x, 0, inward.y))
		var top := _root_height(level, root)
		var frame := Transform3D(basis, Vector3(root.x, top - 0.64, root.y))
		var size := Vector3(rng.randf_range(3.1, 4.6), rng.randf_range(2.8, 5.3), rng.randf_range(1.1, 1.5))
		if fan_count % 4 != 3:
			# Buried trunks sit behind the lip. The branching crown only
			# overhangs open cells well above the player's head.
			var site := at + inward * 1.84
			var height := grove_rng.randf_range(3.4, 10.1)
			var width := minf(height * grove_rng.randf_range(0.49, 1.06), MAX_WIDTH[slot])
			var depth := width
			# Keep low branches and pendants clear of uphill lanes even
			# at the furthest offset of the growth shader's wind animation.
			if slot in [0, 5, 7]:
				height = maxf(height, 1.54 * width)
			var yaw := grove_rng.randf_range(-0.81, 0.81)
			if slot == 0:
				# The salt keel runs across the ribs, perpendicular to their arch.
				height = maxf(height, 6.25)
				yaw *= 0.20
				depth = minf(width, 2.36)
			if grove_rng.randf() < 0.5:
				yaw += PI
			var stem := (basis * Basis(Vector3.UP, yaw)).scaled_local(Vector3(width, height, depth))
			crowns.append(Transform3D(stem, Vector3(site.x, _root_height(level, site) + 0.24, site.y)))
			size.y *= 0.37
		Mineral.fan(_sector(sectors, at), frame, size, rng)
		# The shell stands in the fan's lee, so its opening survives the cliff cap.
		var mouth := at + inward * 0.58 + tangent * rng.randf_range(-0.44, 0.44)
		var shell := Transform3D(basis, Vector3(mouth.x, _root_height(level, mouth) - 0.24, mouth.y))
		Mineral.geode(_sector(sectors, at), shell, Vector3(1.05, rng.randf_range(1.15, 1.65), 0.56), rng)
		for side: float in [-1.0, 1.0]:
			var edge := at + inward * 0.52 + tangent * side * 0.89
			var bed := Transform3D(basis, Vector3(edge.x, _root_height(level, edge) - 0.16, edge.y))
			Mineral.fronds(_sector(sectors, at), bed, size.y * (0.29 + side * 0.065))
		fan_count += 1
		if fan_count == 23:
			break
	var colony_count := 0
	for candidate in colonies:
		var at: Vector2 = candidate.at
		if occupied.any(func(p: Vector2): return p.distance_squared_to(at) < 5.0):
			continue
		if not await prep.checkpoint():
			return
		occupied.append(at)
		var inward: Vector2 = candidate.inward
		var tangent: Vector2 = candidate.tangent
		var root := at + inward * 0.39
		var basis := Basis(Vector3(tangent.x, 0, tangent.y), Vector3.UP, Vector3(inward.x, 0, inward.y))
		var top := _root_height(level, root)
		var frame := Transform3D(basis, Vector3(root.x, top - 0.24, root.y))
		Mineral.colony(_sector(sectors, at), frame, Vector3(rng.randf_range(0.72, 1.0), rng.randf_range(1.15, 1.65), 0.54), rng)
		colony_count += 1
		if colony_count == 18:
			break
	var finish := Mineral.material(slot)
	var root := Node3D.new()
	root.name = "CleavageColonies"
	root.set_meta("mineral_fans", fan_count)
	root.set_meta("porous_colonies", colony_count)
	scene.add_child(root)
	await AlienGrove.new().populate(root, slot, crowns, shore, level.size * level.cell_size, seed_value, prep)
	if prep.cancelled:
		return
	for st: SurfaceTool in sectors.values():
		if not await prep.checkpoint():
			return
		prep.add_terrain_faces(st.commit_to_arrays()[Mesh.ARRAY_VERTEX])
		st.index()
		st.set_material(finish)
		var node := MeshInstance3D.new()
		node.name = "MineralEcology"
		node.set_meta("authored_environment", true)
		node.mesh = st.commit()
		root.add_child(node)


static func _sector(sectors: Dictionary, at: Vector2) -> SurfaceTool:
	var key := Vector2i((at / 20.0).floor())
	if not sectors.has(key):
		var st := SurfaceTool.new()
		st.begin(Mesh.PRIMITIVE_TRIANGLES)
		sectors[key] = st
	return sectors[key]


static func _root_height(level: Level, at: Vector2) -> float:
	# The ridge tilts across a cell; its upper-left corner can be a metre above
	# the actual contact. Bury the root below all four corners, including erosion.
	var cell := level.cell_at(at)
	return minf(minf(level.rim_height(cell), level.rim_height(cell + Vector2i.RIGHT)),
		minf(level.rim_height(cell + Vector2i.DOWN), level.rim_height(cell + Vector2i.ONE))) - 0.42
