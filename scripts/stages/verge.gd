extends RefCounted
## Short clumps follow each road's edge. Only the tips move. A grade-aligned
## transform keeps the fans planted without raycasts, colliders or live nodes
## per plant. Tints run in stage order, from Orchid Pass to Glowfall.
const COLORS = [
	["171d45", "6858b0", "ffa6c8", .66],
	["103c46", "4fa784", "f5ca7c", .25],
	["261735", "773447", "ff9362", .40],
	["143651", "5792b6", "b5f2ff", .17],
	["493449", "bb7551", "ffe599", .12],
	["50293f", "bc5350", "ffce7a", .40],
	["163544", "236673", "8ed4c6", .11],
	["192841", "3588a9", "8ce7df", .37],
	["583a26", "bc8148", "ffe99c", .28],
	["382b39", "994c3d", "ffa570", .16],
	["132a36", "427568", "76e8bc", .35],
	["13283d", "4a82ba", "78c7fa", .44],
	["342752", "8563c7", "cf9bff", .55],
	["422535", "a64b4f", "ff876a", .19],
	["34415a", "6e9dba", "bbf3ff", .23],
	["28383c", "75965b", "d7fb71", .56]
]
const TILE = 28.0
var rng := RandomNumberGenerator.new()
var patches := {}
var clearings := PackedVector2Array()


func _init(w):
	var stage: int = w.course.number
	rng.seed = 31481 + stage * 263
	var tint: Array = COLORS[stage]
	var mat := ShaderMaterial.new()
	mat.shader = preload("res://scripts/stages/verge.gdshader")
	mat.set_shader_parameter("root_tint", Color(tint[0]))
	mat.set_shader_parameter("leaf_tint", Color(tint[1]))
	mat.set_shader_parameter("bud_tint", Color(tint[2]))
	mat.set_shader_parameter("lumens", tint[3])
	var fan := _leaves(mat, stage)
	var lines: Array = [w.course.path] + w.course.forks
	for line in lines:
		for bend in line:
			clearings.append(bend)
	for line in lines:
		for i in range(1, line.size()):
			var start: Vector2 = line[i - 1]
			var end: Vector2 = line[i]
			var length := start.distance_to(end)
			var along := start.direction_to(end)
			for side in [-1, 1]:
				var across: Vector2 = along.orthogonal() * side
				var d := rng.randf_range(-1.2, 1.4)
				while d < length:
					var width := rng.randf_range(3.7, 6.1) if line == w.course.path else rng.randf_range(3.0, 4.4)
					var base := start + along * d + across * width
					d += rng.randf_range(1.4, 4.8)
					if not _beside_road(base, lines):
						continue
					var size := rng.randf_range(.49, 1.03)
					for j in rng.randi_range(5, 10):
						var at := base + along * rng.randf_range(-1.15, 1.15) + across * rng.randf_range(-.68, .68)
						if w.level.is_open(w.level.cell_at(at)) and at.distance_to(w.level.lander_at) > 1.62:
							_seed(w.level, at, size * rng.randf_range(.46, 1.16))
	for tile in patches:
		var pieces: Array = patches[tile]
		var clump := MultiMesh.new()
		clump.mesh = fan
		clump.transform_format = MultiMesh.TRANSFORM_3D
		clump.instance_count = pieces.size()
		for i in pieces.size():
			clump.set_instance_transform(i, pieces[i])
		var stand := MultiMeshInstance3D.new()
		stand.multimesh = clump
		stand.name = "TrailVerge"
		stand.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		stand.visibility_range_end = 64
		w.field.world.add_child(stand)


# A fork's edge can run straight across the center of another road.
func _beside_road(p: Vector2, lines: Array) -> bool:
	for corner in clearings:
		if corner.distance_squared_to(p) < 4.1 * 4.1:
			return false
	for line in lines:
		for i in range(1, line.size()):
			var near := Geometry2D.get_closest_point_to_segment(p, line[i - 1], line[i])
			if near.distance_squared_to(p) < 3.2 * 3.2:
				return false
	return true


func _seed(level, p: Vector2, size: float):
	var key := Vector2i((p / TILE).floor())
	if not patches.has(key):
		patches[key] = []
	var basis: Basis = level.floor_basis(p) * Basis(Vector3.UP, rng.randf_range(0, TAU))
	patches[key].append(Transform3D(basis.scaled(Vector3.ONE * size), level.on_floor(p, -.024)))


func _leaves(mat: ShaderMaterial, stage: int) -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	st.set_material(mat)
	var height: float = [.58, .62, .32, .31, .39, .51, .42, .49, .40, .36, .64, .41, .51, .34, .46, .62][stage]
	var broad: float = [.040, .019, .054, .026, .031, .041, .048, .043, .034, .052, .022, .031, .041, .055, .027, .039][stage]
	for i in 12:
		var angle := i * 2.40
		var radial := Vector3(cos(angle), 0, sin(angle))
		var wide := Vector3(-radial.z, 0, radial.x) * broad * rng.randf_range(.48, 1.23)
		var shoot := i < 2
		var length := height * rng.randf_range(.54, 1.02) * (1.2 if shoot else .71)
		var lean := radial * length * (.25 if shoot else 1.0)
		var base := radial * (.032 if shoot else .102) - Vector3.UP * .05
		var middle := base + Vector3.UP * (.69 * length) + lean * .27
		var point := base + Vector3.UP * length + lean
		var normal := (Vector3.UP - radial * .49).normalized()
		var side := Color(.5, 0, rng.randf_range(.38, .85))
		st.set_normal(normal)
		st.set_color(Color(0, 0, .16))
		st.add_vertex(base)
		st.set_color(side)
		st.add_vertex(middle - wide)
		st.add_vertex(middle + wide)
		st.add_vertex(middle + wide)
		st.add_vertex(middle - wide)
		st.set_color(Color(.89, .23 if shoot else .015, .92))
		st.add_vertex(point)
		if shoot:
			for rib in [radial, Vector3(-radial.z, 0, radial.x)]:
				st.set_color(Color(.73, .29, .46))
				st.add_vertex(point - Vector3.UP * .069)
				st.set_color(Color(.92, .74, .98))
				st.add_vertex(point + rib * .025)
				st.add_vertex(point - rib * .025)
				st.add_vertex(point - rib * .025)
				st.add_vertex(point + rib * .025)
				st.add_vertex(point + Vector3.UP * .047)
	return st.commit()
