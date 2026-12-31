extends RefCounted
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
