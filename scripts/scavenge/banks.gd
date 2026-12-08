extends RefCounted
## Bank deposits follow the shoreline of the traversable grid. Small stands share
## one draw per species per sector so vegetation behind the player can be culled.
const Level = preload("res://scripts/scavenge/level.gd")
const FieldPreparation = preload("res://scripts/scavenge/field_preparation.gd")
const AGAVE = preload("res://assets/art/scavenge/field/bank-agave.glb")
const SEDGE = preload("res://assets/art/scavenge/field/bank-sedge.glb")
const BRACKET = preload("res://assets/art/scavenge/field/bank-bracket.glb")
const SHINGLE = preload("res://assets/art/scavenge/field/bank-shingle.glb")
const SPECIES := [AGAVE, SEDGE, BRACKET, SHINGLE,
		preload("res://assets/art/scavenge/field/region-halite-0.glb"),
		preload("res://assets/art/scavenge/field/region-prism-0.glb"),
		preload("res://assets/art/scavenge/field/region-veilcap-0.glb"),
		preload("res://assets/art/scavenge/field/region-fumarole-0.glb")]
const SHADER = preload("res://assets/art/scavenge/bank-growth.gdshader")
const GRAIN = preload("res://assets/art/scavenge/field/bedded-shale.jpg")
const GRAVEL = preload("res://assets/art/scavenge/field/alluvial-floor.jpg")
const TINT := ["#c0b398","#d2c8a4","#cb9d75","#acafd7","#93a89b","#aad4bb","#b0b4cb","#a2bc81"]
const GRAVEL_TINT := ["#97887a","#ad9c86","#936c59","#716576","#676769","#646c62","#83768b","#737a63"]
const DOMINANT := [4, 2, 0, 5, 3, 1, 6, 7]
const SECONDARY := [3, 1, 3, 3, 2, 2, 1, 3]
const COVER := [0.20,0.40,0.37,0.31,0.26,0.62,0.46,0.28]
static var meshes: Array[Mesh] = []

static func populate(scene: Node3D, level: Level, slot: int, seed_value: int, prep: FieldPreparation) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_value + 60331
	var stands := {}
	for y in range(1,level.size-1):
		if not await prep.checkpoint():
			return
		for x in range(1,level.size-1):
			var cell := Vector2i(x,y)
			if not level.is_open(cell):
				continue
			for step: Vector2i in [Vector2i.UP,Vector2i.DOWN,Vector2i.LEFT,Vector2i.RIGHT]:
				if level.is_open(cell+step):
					continue
				var inward := -Vector2(step)
				var tangent := inward.orthogonal()
				var edge := level.center_of(cell)-inward*level.cell_size*0.5
				var exposure := sin(edge.dot(Vector2(0.17,0.25))+level.cliff_phase)
				if rng.randf() > COVER[slot]+exposure*0.18:
					continue
				var family: int = DOMINANT[slot]
				if rng.randf() < 0.32:
					family = SECONDARY[slot]
				var count := rng.randi_range(2,5) if family < 3 else rng.randi_range(1,2)
				for i in count:
					var p := edge+tangent*rng.randf_range(-0.94,0.94)+inward*rng.randf_range(-0.06,0.54)
					var origin := level.on_floor(p,-0.025)
					var size := rng.randf_range(0.38,0.94)
					if i == 0:
						size *= 1.43
					if family >= 4:
						size *= 0.34
					_place(stands,family,origin,level.floor_basis(p),size,rng)
				var shale := edge+tangent*rng.randf_range(-0.35,0.35)+inward*rng.randf_range(0.31,0.91)
				_place(stands,3,level.on_floor(shale,-0.028),level.floor_basis(shale),rng.randf_range(0.64,1.23),rng)
				# Wind-sown growth at the lip silhouettes the ridge near the player.
				if family < 3 and exposure > 0.18 and rng.randf() < 0.53:
					var p := edge-inward*rng.randf_range(0.78,1.08)
					var c := Vector2i(floori(p.x/level.cell_size),floori(p.y/level.cell_size))
					var uv := p/level.cell_size-Vector2(c)
					var top := lerpf(lerpf(level.rim_height(c),level.rim_height(c+Vector2i.RIGHT),uv.x),
							lerpf(level.rim_height(c+Vector2i.DOWN),level.rim_height(c+Vector2i.ONE),uv.x),uv.y)
					_place(stands,1 if family == 2 else family,Vector3(p.x,top-0.19,p.y),Basis.IDENTITY,rng.randf_range(0.68,1.13),rng)
	var materials: Array[ShaderMaterial] = []
	if meshes.is_empty():
		for species: PackedScene in SPECIES:
			var plant := species.instantiate()
			meshes.append((plant.find_children("*","MeshInstance3D",true,false)[0] as MeshInstance3D).mesh)
			if meshes.size() > 4:
				var native_slots := [0,3,6,7]
				finish_specimen(meshes[-1],native_slots[meshes.size()-5])
			plant.free()
	for family in 4:
		var mat := ShaderMaterial.new()
		mat.shader = SHADER
		mat.set_shader_parameter("grain",GRAVEL if family == 3 else GRAIN)
		mat.set_shader_parameter("region_tint",Color(GRAVEL_TINT[slot] if family == 3 else TINT[slot]))
		mat.set_shader_parameter("gravel",family == 3)
		mat.set_shader_parameter("foliage",family < 2)
		materials.append(mat)
	for sector: Vector3i in stands:
		if not await prep.checkpoint():
			return
		var transforms: Array = stands[sector]
		var batch := MultiMesh.new()
		batch.transform_format = MultiMesh.TRANSFORM_3D
		batch.mesh = meshes[sector.z]
		batch.instance_count = transforms.size()
		for i in transforms.size():
			batch.set_instance_transform(i,transforms[i])
		var node := MultiMeshInstance3D.new()
		node.multimesh = batch
		if sector.z < 4:
			node.material_override = materials[sector.z]
		node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		node.visibility_range_end = 46.0
		scene.add_child(node)

static func _place(stands: Dictionary, family: int, at: Vector3, slope: Basis, size: float, rng: RandomNumberGenerator) -> void:
	var sector := Vector3i(floori(at.x/10.0),floori(at.z/10.0),family)
	if not stands.has(sector):
		stands[sector] = []
	var basis := slope*Basis(Vector3.UP,rng.randf_range(-PI,PI))*Basis.from_scale(Vector3.ONE*size)
	stands[sector].append(Transform3D(basis,at))

## Landmark and juvenile instances use the same finish; signal veins keep their unlit pigment.
static var finishes := {}

static func finish_specimen(mesh: Mesh, slot: int) -> void:
	if not finishes.has(slot):
		var finish := ShaderMaterial.new()
		finish.shader = preload("res://assets/art/scavenge/native-surface.gdshader")
		finish.set_shader_parameter("strata",GRAIN)
		finish.set_shader_parameter("habitat",slot)
		finishes[slot] = finish
	for surface in mesh.get_surface_count():
		var source := mesh.surface_get_material(surface) as StandardMaterial3D
		if source == null:
			continue
		if source.resource_name == "signal":
			source.vertex_color_use_as_albedo = true
		else:
			mesh.surface_set_material(surface,finishes[slot])
