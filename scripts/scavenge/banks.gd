extends RefCounted
## Mineral colonies follow the same cleavage and sheltered contacts as their parent rock.
const Level = preload("res://scripts/scavenge/level.gd")
const FieldPreparation = preload("res://scripts/scavenge/field_preparation.gd")
const Mineral = preload("res://scripts/scavenge/mineral_forms.gd")
const AlienGrove = preload("res://scripts/scavenge/alien_grove.gd")
const MAX_WIDTH := [4.5, 5.03, 5.4, 5.4, 3.85, 4.75, 5.1, 4.9]
const DENSITY := [0.36, 0.46, 0.54, 0.42, 0.39, 0.65, 0.63, 0.54]
const HEIGHT := [1.14, 1.22, 1.33, 1.21, 1.14, 1.29, 1.26, 1.29]
const CARDINAL := [Vector2i.UP, Vector2i.DOWN, Vector2i.LEFT, Vector2i.RIGHT]


static func populate(scene: Node3D, level: Level, slot: int, seed_value: int, prep: FieldPreparation, grove: AlienGrove) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_value + 60331
	var grove_rng := RandomNumberGenerator.new()
	grove_rng.seed = seed_value + 5443
	var fern_rng := RandomNumberGenerator.new()
	fern_rng.seed = seed_value + 56261
	var crowns: Array[Transform3D] = []
	var shore: Array[Transform3D] = []
	var crash := level.center_of(level.start)
	var exit_at := level.center_of(level.exit)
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
				# Group colonies in sheltered pockets. Keep the shallow offshoots
				# on the open side where a passing companion can brush them.
				var near_crash := edge.distance_squared_to(crash) < 72.0
				if near_crash or fern_rng.randf() < DENSITY[slot] - exposure * 0.32:
					var bend := fern_rng.randf_range(-0.4, 0.4)
					var size := fern_rng.randf_range(0.69, 1.35)
					var shoots := 5 if near_crash else (1 if grove.reduced_detail and slot != 2 else 2)
					for i in shoots:
						var offset := tangent * (bend + 0.46 * (i - 1)) - inward * fern_rng.randf_range(0.10, 0.68)
						if i > 2:
							offset = tangent * fern_rng.randf_range(-0.87, 0.87) - inward * fern_rng.randf_range(0.62, 1.38)
						var leaf := edge + offset
						if level.is_open(level.cell_at(leaf)) and leaf.distance_squared_to(level.lander_at) > 2.5 and leaf.distance_squared_to(exit_at) > 4.0:
							_sprout(grove.fringe, level, fern_rng, leaf, size * (1.08 if i == 1 or shoots == 1 else fern_rng.randf_range(0.36, 0.89)))
				var chance := 0.53 if near_crash else 0.30 - exposure * 0.25
				if grove_rng.randf() < chance and edge.distance_squared_to(exit_at) > 5.0 \
						and edge.distance_squared_to(level.lander_at) > 3.7:
					var spread := grove_rng.randf_range(-0.54, 0.54)
					var p := edge - inward * 0.19 + tangent * spread
					var height := grove_rng.randf_range(0.54, 1.04)
					height *= HEIGHT[slot]
					_sprout(shore, level, grove_rng, p, height)
					if grove_rng.randf() < 0.62:
						var offset := -0.54 if spread > 0.0 else 0.54
						_sprout(shore, level, grove_rng, p + tangent * offset - inward * 0.26, height * 0.51)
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
			if slot == 2:
				height = maxf(height, 6.1)
				width = minf(height * 0.83, 5.65)
				depth = width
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
	await grove.populate(root, slot, crowns, shore, level.size * level.cell_size, seed_value, prep)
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


static func _sprout(shore: Array[Transform3D], level: Level, rng: RandomNumberGenerator, at: Vector2, height: float) -> void:
	var width := minf(1.12, height * rng.randf_range(0.92, 1.57))
	var shape := Basis(Vector3.UP, rng.randf_range(0.0, TAU)).scaled_local(Vector3(width, height, width))
	shore.append(Transform3D(shape, level.on_floor(at, -0.025)))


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
