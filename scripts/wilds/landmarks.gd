extends RefCounted
## Physical landmarks use the same coordinates as the field simulation.
const A = preload("res://scripts/wilds/atlas.gd")
const Park = preload("res://scripts/wilds/sanctuary.gd")
const Terrain = preload("res://scripts/scavenge/terrain.gd")
const IRON = Color("#283747")
const TRIM = Color("#d4bb8e")
const MINT = Color("#84f5dc")
var materials = {}
var meshes = {}


func pivot(w, at: Vector2, lift := 0.0) -> Node3D:
	var root = Node3D.new()
	w.field.world.add_child(root)
	root.position = w.level.on_floor(at, lift)
	return root


func piece(parent, shape: String, at: Vector3, size: Vector3, tint: Color, glow := 0.0, rot := Vector3.ZERO):
	if not meshes.has(shape):
		var mesh
		if shape == "beam":
			mesh = BoxMesh.new()
		elif shape == "hoop":
			mesh = TorusMesh.new()
			mesh.inner_radius = 0.43
			mesh.outer_radius = 0.5
			mesh.rings = 24
			mesh.ring_segments = 6
		else:
			mesh = CylinderMesh.new()
			mesh.radial_segments = 6 if shape == "bud" else 10
			mesh.height = 1.0
			mesh.bottom_radius = 0.5
			mesh.top_radius = 0.035 if shape == "bud" else 0.5
		meshes[shape] = mesh
	var key = Vector2i(tint.to_rgba32(), int(glow * 100))
	if not materials.has(key):
		var mat = StandardMaterial3D.new()
		mat.albedo_color = tint
		mat.metallic = 0.28
		mat.roughness = 0.53
		mat.emission_enabled = glow > 0
		if glow > 0:
			mat.emission = tint
			mat.emission_energy_multiplier = glow
		materials[key] = mat
	var obj = MeshInstance3D.new()
	obj.mesh = meshes[shape]
	obj.material_override = materials[key]
	obj.position = at
	obj.rotation = rot
	obj.scale = size
	obj.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(obj)
	return obj


func ring(w, at, radius, tint):
	var r = Terrain.ground_light(at, radius, tint, true, w.level)
	w.field.world.add_child(r)
	return r


func pass_marker(w, side: int):
	var at = A.PORTS[w.zone][side]
	arch(w, at, A.INLETS[w.zone][side], A.COLORS[A.neighbor(w.zone, side)])


func arch(w, at: Vector2, inlet: Vector2, col: Color):
	var arch = pivot(w, at)
	var dir = at - inlet
	arch.rotation.y = atan2(dir.x, dir.y)
	for hand in [-1, 1]:
		var x = hand * 2.45
		piece(arch, "post", Vector3(x, 0.1, 0), Vector3(0.98, 2.05, 0.98), IRON)
		piece(arch, "post", Vector3(x, 1.07, 0), Vector3(0.85, 0.26, 0.85), TRIM)
		piece(arch, "bud", Vector3(x, 3.22, 0), Vector3(0.78, 4.6, 0.78), col, 0.62, Vector3(0, 0, hand * 0.15))
		piece(arch, "beam", Vector3(x * 0.72, 4.46, 0), Vector3(2.65, 0.44, 0.68), IRON, 0, Vector3(0, 0, -0.65 * hand))
		piece(arch, "beam", Vector3(x * 0.72, 4.67, 0), Vector3(2.76, 0.11, 0.7), col, 1.25, Vector3(0, 0, -0.65 * hand))
	piece(arch, "hoop", Vector3(0, 5.15, 0), Vector3.ONE * 1.85, col, 0.88, Vector3(PI / 2, 0, 0))
	piece(arch, "beam", Vector3(0, 5.15, 0), Vector3(0.51, 0.51, 0.17), col, 1.65, Vector3(0, 0, PI / 4))
	ring(w, at, 2.35, Color(col, 0.55))


func bloom(w, p: Vector2, col: Color, height := 1.0):
	var root = pivot(w, p)
	root.scale = Vector3.ONE * height
	piece(root, "post", Vector3(0, 0.39, 0), Vector3(0.09, 0.85, 0.09), Color("#398178"))
	for i in 5:
		var a = i * TAU / 5
		var petal = piece(root, "bud", Vector3(sin(a) * 0.24, 0.94, cos(a) * 0.24), Vector3(0.26, 0.79, 0.19), col, 0.44)
		petal.basis = Basis(Vector3.UP, a) * petal.basis
		petal.rotate_object_local(Vector3.RIGHT, 0.93)
	piece(root, "bud", Vector3(0, 1.08, 0), Vector3(0.26, 0.58, 0.26), Color("#ffeea0"), 1.1)
	return root


# A flowering crown shows how much of the swarm has been held back.
# Leave the space below its branches open for sight lines across the nest.
func sapling(w, p):
	var tree = pivot(w, p)
	var bark = Color("#604451")
	var green = Color("#13967e")
	var buds = []
	piece(tree, "post", Vector3.UP * 1.47, Vector3(.54, 3, .54), bark)
	for i in 8:
		var angle = i * TAU / 8
		var arm = Node3D.new()
		tree.add_child(arm)
		arm.rotation.y = angle
		var h = 1.78 + .39 * (i % 3)
		piece(arm, "bud", Vector3(0, .16, .63), Vector3(.46, 1.95, .54), bark, 0, Vector3(1.86, 0, 0))
		piece(arm, "post", Vector3(0, h + .37, .68), Vector3(.17, 1.8, .17), bark, 0, Vector3(1.02, 0, 0))
		piece(arm, "bud", Vector3(0, h + .73, 1.04), Vector3(1.1, 2.4, .93), green, .06, Vector3(1.04, 0, 0))
		piece(arm, "bud", Vector3(0, h + .93, 1.02), Vector3(.73, 1.96, .9), MINT, .13, Vector3(.78, 0, 0))
		var blossom = Node3D.new()
		arm.add_child(blossom)
		blossom.position = Vector3(0, h + 1.27, 1.76)
		for j in 5:
			var a = j * TAU / 5
			piece(
				blossom,
				"bud",
				Vector3(-sin(a), cos(a), 0) * .26,
				Vector3(.39, .6, .22),
				Color("#ff8a50"),
				.26,
				Vector3(0, 0, a)
			)
		piece(blossom, "bud", Vector3.ZERO, Vector3(.34, .46, .34), Color("#ffe89a"), .6, Vector3(PI / 2, 0, 0))
		buds.append(blossom)
	return buds


func camp(w):
	var locs = [Vector2(53, 95), Vector2(70, 93), Vector2(73, 98), Vector2(50, 101)]
	for i in 4:
		var at = locs[i]
		var c = A.COLORS[i]
		var base = pivot(w, at)
		piece(base, "post", Vector3(0, 0.12, 0), Vector3(3.4, 0.35, 3.4), IRON)
		if w.journal.habitats[i] < 1:
			piece(base, "hoop", Vector3.UP * 0.29, Vector3.ONE * 3.46, c.darkened(0.33))
			for j in 3:
				piece(base, "post", Vector3(cos(j * TAU / 3), 0.35, sin(j * TAU / 3)), Vector3(.38, .28, .38), TRIM)
			continue
		if w.journal.habitats[i] == 2:
			for n in 5:
				bloom(w, at + Vector2.from_angle(n * 1.26) * 2.2, c, 0.84)
		if Park.service(w.journal, i):
			piece(base, "post", Vector3(1.51, 2.25, 0), Vector3(.16, 4.7, .16), TRIM)
			piece(base, "beam", Vector3(1.51, 3.77, 0), Vector3(1.23, 1.23, .18), c, .8, Vector3(0, 0, PI / 4))
			piece(base, "beam", Vector3(1.51, 3.77, .15), Vector3(.72, .72, .15), IRON, 0, Vector3(0, 0, PI / 4))
		piece(base, "post", Vector3(0, 0.31, 0), Vector3(3.45, 0.09, 3.45), c, 0.6)
		match i:
			0:
				for j in 6:
					bloom(w, at + Vector2.from_angle(j * TAU / 6.0) * 1.04, c, 1.35)
				piece(base, "bud", Vector3.UP * 1.28, Vector3(0.86, 2.3, 0.86), MINT, 0.62)
			1:
				piece(base, "post", Vector3.UP * 0.55, Vector3(2.8, 0.46, 2.8), TRIM)
				piece(base, "post", Vector3.UP * 0.83, Vector3(2.53, 0.12, 2.53), MINT, 0.36)
				for h in [1.1, 1.7, 2.3]:
					piece(base, "hoop", Vector3.UP * h, Vector3.ONE * (2.9 - h * 0.6), MINT, 0.44)
			2:
				for j in 5:
					piece(
						base,
						"post",
						Vector3.UP * (0.55 + j * 0.39),
						Vector3(2.65 - j * 0.26, 0.34, 2.65 - j * 0.26),
						IRON if j % 2 == 0 else c,
						0.0 if j % 2 == 0 else 0.8
					)
				piece(base, "bud", Vector3.UP * 2.95, Vector3(0.86, 1.76, 0.86), c, 1.0)
			3:
				piece(base, "post", Vector3.UP * 1.05, Vector3(0.61, 1.75, 0.61), TRIM)
				for hand in [-1, 1]:
					piece(base, "hoop", Vector3.UP * 3.4, Vector3.ONE * 3.4, c, 0.58, Vector3(1.26, hand * 0.76, 0))
				piece(base, "beam", Vector3.UP * 3.4, Vector3.ONE * 0.69, c, 1.26, Vector3(0.45, 0, 0.78))
	for i in w.journal.lanterns:
		var lamp = pivot(w, Vector2(55.0 + i * 3.9, 86.5), 4.55 + 0.38 * sin(i * 1.5))
		piece(lamp, "post", Vector3.DOWN * 2.78, Vector3(.09, 4.43, .09), TRIM)
		piece(lamp, "post", Vector3.ZERO, Vector3(0.79, 0.97, 0.79), A.COLORS[i], 0.57)
		for height in [-0.49, 0.49]:
			piece(lamp, "post", Vector3.UP * height, Vector3(0.77, 0.12, 0.77), IRON)
		piece(lamp, "bud", Vector3.UP * 0.71, Vector3(1.03, 0.42, 1.03), TRIM)
		piece(lamp, "beam", Vector3.DOWN * 0.79, Vector3(0.14, 0.64, 0.14), A.COLORS[i], 0.3)
	if w.journal.shelf.has("Sunstone"):
		w.shard(Vector2(52, 107), w.GOLD, 1.9)
	for i in 4:
		if w.journal.shelf.has(A.TROPHIES[i]):
			w.shard(Vector2(55 + 3.7 * i, 109), A.COLORS[i], 1.28 + minf(1.8, w.journal.shelf[A.TROPHIES[i]] * 0.22))

	if w.journal.won:
		var crown = pivot(w, Vector2(61, 80), 5.55)
		for i in 4:
			piece(
				crown,
				"hoop",
				Vector3.UP * i * 0.4,
				Vector3.ONE * (3.8 - i * .56),
				A.COLORS[i],
				1.24,
				Vector3(.4, i * PI / 2, 0)
			)
		piece(crown, "bud", Vector3.UP * 1.42, Vector3(1.25, 3.8, 1.25), Color("#ffcf69"), 1.35)
