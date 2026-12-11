extends RefCounted
## Canyon surfaces and dressing. The generated cells still define where the survivor can walk.

const Level = preload("res://scripts/scavenge/level.gd")
const FieldPreparation = preload("res://scripts/scavenge/field_preparation.gd")
const Visuals = preload("res://scripts/visuals.gd")
const Banks = preload("res://scripts/scavenge/banks.gd")
const CliffFace = preload("res://scripts/scavenge/cliff_face.gd")
const Escarpment = preload("res://scripts/scavenge/escarpment.gd")
const BEDROCK := [preload("res://assets/art/scavenge/field/copper-sandstone.jpg"),
		preload("res://assets/art/scavenge/field/fossil-limestone.jpg"),
		preload("res://assets/art/scavenge/field/folded-schist.jpg"),
		preload("res://assets/art/scavenge/field/marsh-basalt.jpg")]
const CLIFF_ART := [preload("res://assets/art/scavenge/field/cliff-sandstone.jpg"),
		preload("res://assets/art/scavenge/field/cliff-limestone.jpg"),
		preload("res://assets/art/scavenge/field/cliff-schist.jpg"),
		preload("res://assets/art/scavenge/field/cliff-basalt.jpg")]
const CLIFF_RELIEF := [preload("res://assets/art/scavenge/field/copper-sandstone-relief.jpg"),
		preload("res://assets/art/scavenge/field/fossil-limestone-relief.jpg"),
		preload("res://assets/art/scavenge/field/folded-schist-relief.jpg"),
		preload("res://assets/art/scavenge/field/marsh-basalt-relief.jpg")]
const GEOLOGY := [1, 1, 0, 2, 2, 3, 2, 0]
const SOIL := [preload("res://assets/art/scavenge/field/copper-wash.jpg"),
		preload("res://assets/art/scavenge/field/chalk-silt.jpg"),
		preload("res://assets/art/scavenge/field/schist-drift.jpg"),
		preload("res://assets/art/scavenge/field/brine-silt.jpg")]
const WASH_RELIEF = preload("res://assets/art/scavenge/field/wash-relief.jpg")
const LANDER = preload("res://assets/art/scavenge/field/survey-lander.glb")
const RELAY = preload("res://assets/art/scavenge/field/field-relay.glb")
const CACHE = preload("res://assets/art/scavenge/field/cell-cache.glb")
const MEDICAL = preload("res://assets/art/scavenge/field/medical-case.glb")
const OUTCROPS := [preload("res://assets/art/scavenge/field/outcrop-windstone.glb"),
		preload("res://assets/art/scavenge/field/outcrop-schist.glb"),preload("res://assets/art/scavenge/field/outcrop-pillow.glb")]
# Authored specimens replace the shared outcrop budget in their native habitat.
const SPECIMENS := {
	0: [preload("res://assets/art/scavenge/field/region-halite-0.glb"), preload("res://assets/art/scavenge/field/region-halite-1.glb")],
	3: [preload("res://assets/art/scavenge/field/region-prism-0.glb"), preload("res://assets/art/scavenge/field/region-prism-1.glb")],
	4: [preload("res://assets/art/scavenge/field/region-graphite-0.glb"), preload("res://assets/art/scavenge/field/region-graphite-1.glb")],
	5: [preload("res://assets/art/scavenge/field/region-mangrove-0.glb"), preload("res://assets/art/scavenge/field/region-mangrove-1.glb")],
	6: [preload("res://assets/art/scavenge/field/region-veilcap-0.glb"), preload("res://assets/art/scavenge/field/region-veilcap-1.glb")],
	7: [preload("res://assets/art/scavenge/field/region-fumarole-0.glb"), preload("res://assets/art/scavenge/field/region-fumarole-1.glb")],
}

const CANYON = preload("res://assets/art/scavenge/canyon.gdshader")
const GROUND_LIGHT = preload("res://assets/art/scavenge/ground-light.gdshader")

const CARDINAL := [Vector2i.LEFT, Vector2i.RIGHT, Vector2i.UP, Vector2i.DOWN]
const CAP_SIDES := [Vector2i.UP, Vector2i.RIGHT, Vector2i.DOWN, Vector2i.LEFT]
const ROCK_COLORS := [
	Color("#baa088"), Color("#aaa797"), Color("#a65f43"), Color("#645877"),
	Color("#485160"), Color("#566b61"), Color("#645587"), Color("#677653"),
]
const HABITAT_FOG := [
	Color("#311b24"), Color("#24373d"), Color("#172a35"), Color("#272641"),
	Color("#1b2732"), Color("#142f29"), Color("#312139"), Color("#2b3020"),
]


static var _field_metal: ShaderMaterial
static var _field_fabric: ShaderMaterial
## Survey these surfaces on the CPU before committing the mesh to the renderer.
var ground := SurfaceTool.new()
# Keep individual wall uploads small and let the renderer cull unseen chambers.
const SECTOR_CELLS := 10
var wall_sectors: Dictionary[Vector2i, SurfaceTool] = {}


static func fog(tid: String) -> Color:
	return HABITAT_FOG[maxi(0, Visuals.ORDER.find(tid))]


func populate(scene: Node3D, level: Level, tid: String, seed: int, prep: FieldPreparation) -> void:
	var slot := maxi(0, Visuals.ORDER.find(tid))
	var accent := Game.type_color(tid) if not tid.is_empty() else Color("#8dbbd1")
	var wreck_at := level.lander_at
	var exit_at := level.center_of(level.exit)
	var canyon := await _commit_canyon_mesh(slot, accent, wreck_at, exit_at, prep)
	if canyon == null:
		return
	canyon.name = "Canyon"
	scene.add_child(canyon)
	var outcrops := Node3D.new()
	outcrops.name = "Outcrops"
	scene.add_child(outcrops)
	var rock := _canyon_material(slot, accent, wreck_at, exit_at)
	if not await prep.checkpoint():
		return
	_outcrops(outcrops,level,slot,seed,rock)
	if not await prep.checkpoint():
		return
	await Banks.populate(scene, level, slot, seed, prep)
	if prep.cancelled:
		return
	prep.refresh_view()
	var ridges := Node3D.new()
	ridges.name = "Escarpments"
	scene.add_child(ridges)
	await Escarpment.populate(ridges, level, seed, rock, tid, prep)
	if prep.cancelled:
		return

	var wreck := instrument(LANDER)
	wreck.name = "GroundedLander"
	var bow := level.lander_bow
	wreck.basis = level.floor_basis(wreck_at) * Basis.from_euler(Vector3(-0.025, atan2(-bow.x,-bow.y), -0.025))
	wreck.position = level.on_floor(wreck_at,-0.015)
	scene.add_child(ground_light(wreck_at,1.85,Color(0.05,0.035,0.05,0.90),false,level))
	scene.add_child(wreck)
	scene.add_child(ground_light(wreck_at, 1.45, Color(1.0, 0.52, 0.21, 0.45), false,level))


func survey_canyon(level: Level, tid: String, prep: FieldPreparation) -> void:
	var slot := maxi(0, Visuals.ORDER.find(tid))
	var geology: int = GEOLOGY[slot]
	ground.begin(Mesh.PRIMITIVE_TRIANGLES)
	prep.progress.emit("Surveying the canyon floor…")
	# Read each cell and rim once: floor shade, caps and faces all ask about the same rock.
	var cliffs := CliffFace.new(level)
	for y in range(-1, cliffs.last_row() + 1):
		if not await prep.checkpoint():
			return
		cliffs.survey_row(y)
	var solid := cliffs.solid
	var reliefs := cliffs.reliefs
	var crests := cliffs.crests
	var span := cliffs.row_length
	# Four neighbouring cells share each floor vertex and its baked cliff shade.
	var stride := level.size + 1
	var floor_vertices := PackedVector3Array()
	var floor_shades := PackedColorArray()
	for y in stride:
		if not await prep.checkpoint():
			return
		var at := cliffs.origin + y * span
		for x in stride:
			floor_vertices.append(level.on_floor(Vector2(x, y) * level.cell_size))
			var openings := 4 - solid[at] - solid[at - 1] - solid[at - span] - solid[at - span - 1]
			var occlusion := 0.0
			# Bake broad cliff shade into the floor so it continues beyond the near shadow map.
			for step in range(1,5):
				var cast := at + step * span - roundi(step * 0.74)
				if solid[cast] == 1:
					occlusion = maxf(occlusion, clampf((reliefs[cast] - step * 0.85) * 0.16,0.0,0.46))
			var value := (0.69 + openings * 0.074) * (1.0 - occlusion)
			floor_shades.append(Color(value,value,value))
			at += 1
	var quad := PackedVector3Array()
	quad.resize(4)
	var quad_shades := PackedColorArray()
	quad_shades.resize(4)
	# The floor carries no texture coordinates.
	var no_uvs := PackedVector2Array()
	var cap := PackedVector3Array()
	cap.resize(4)
	var cap_shade := Color.WHITE.darkened(1.0 - 0.96)
	for y in level.size:
		prep.progress.emit("Mapping canyon walls  %d / %d" % [y + 1, level.size])
		for x in level.size:
			if not await prep.checkpoint():
				return
			var corner := y * stride + x
			quad[0] = floor_vertices[corner]
			quad[1] = floor_vertices[corner + 1]
			quad[2] = floor_vertices[corner + stride + 1]
			quad[3] = floor_vertices[corner + stride]
			quad_shades[0] = floor_shades[corner]
			quad_shades[1] = floor_shades[corner + 1]
			quad_shades[2] = floor_shades[corner + stride + 1]
			quad_shades[3] = floor_shades[corner + stride]
			ground.set_normal(_facing(quad[0], quad[1], quad[2]))
			ground.add_triangle_fan(quad, no_uvs, quad_shades)
			var at := cliffs.origin + y * span + x
			if solid[at] == 0:
				continue
			var cell := Vector2i(x, y)
			var sector := cell / SECTOR_CELLS
			if not wall_sectors.has(sector):
				var surface := SurfaceTool.new()
				surface.begin(Mesh.PRIMITIVE_TRIANGLES)
				# A sector may begin with a fracture before its first plateau.
				surface.set_normal(Vector3.UP)
				wall_sectors[sector] = surface
			var walls := wall_sectors[sector]
			if solid[at - span] + solid[at + 1] + solid[at + span] + solid[at - 1] == 4:
				# Rock on every side: one flat plateau, and none of its corners can be forked.
				cap[0] = crests[at]
				cap[1] = crests[at + 1]
				cap[2] = crests[at + span + 1]
				cap[3] = crests[at + span]
				walls.set_uv(Vector2.ZERO)
				walls.set_color(cap_shade)
				walls.set_normal(_facing(cap[0], cap[1], cap[2]))
				walls.add_triangle_fan(cap)
				continue
			var corners: Array[Vector2i] = [cell, cell + Vector2i.RIGHT, cell + Vector2i.ONE, cell + Vector2i.DOWN]
			var center := Vector3.ZERO
			for side in 4:
				var top := cliffs.crest(corners[side], cell)
				cap[side] = top
				center += top * 0.25
			var boundary := PackedVector3Array()
			for side in 4:
				if level.is_open(cell + CAP_SIDES[side]):
					var rim := cliffs.build(walls,corners[(side+1)%4],corners[side],cell,geology)
					for j in range(rim.size()-1, 0, -1):
						boundary.append(rim[j])
				else:
					boundary.append(cap[side])
			# The plateau fans out from its middle to the broken skyline of each face.
			walls.set_uv(Vector2.ZERO)
			walls.set_color(cap_shade)
			for j in boundary.size():
				var near := boundary[j]
				var far := boundary[(j+1)%boundary.size()]
				walls.set_normal(_facing(center, near, far))
				walls.add_vertex(center)
				walls.add_vertex(near)
				walls.add_vertex(far)


func _commit_canyon_mesh(slot: int, accent: Color, wreck_at: Vector2, exit_at: Vector2, prep: FieldPreparation) -> MeshInstance3D:
	ground.set_material(_canyon_material(slot, accent, wreck_at, exit_at, true))
	if not await prep.checkpoint():
		return null
	prep.add_terrain_faces(ground.commit_to_arrays()[Mesh.ARRAY_VERTEX])
	ground.index()
	var node := MeshInstance3D.new()
	node.mesh = ground.commit()
	ground = null
	var cliff_material := _canyon_material(slot, accent, wreck_at, exit_at)
	cliff_material.set_shader_parameter("surveyed_banks", true)
	for sector in wall_sectors:
		if not await prep.checkpoint():
			node.free()
			return null
		var walls := wall_sectors[sector]
		prep.add_terrain_faces(walls.commit_to_arrays()[Mesh.ARRAY_VERTEX])
		walls.generate_normals()
		walls.index()
		walls.set_material(cliff_material)
		var section := MeshInstance3D.new()
		section.mesh = walls.commit()
		node.add_child(section)
	wall_sectors.clear()
	return node


## Flat normal of a surveyed triangle or of the first three corners of a quad.
static func _facing(a: Vector3, b: Vector3, c: Vector3) -> Vector3:
	var normal := (c-a).cross(b-a).normalized()
	return Vector3.UP if normal.is_zero_approx() else normal


static func _canyon_material(slot: int, accent: Color, wreck_at: Vector2, exit_at: Vector2, floor_surface := false) -> ShaderMaterial:
	var mat := ShaderMaterial.new()
	mat.shader = CANYON
	var base: Color = ROCK_COLORS[slot]
	mat.set_shader_parameter("facies",slot)
	mat.set_shader_parameter("deposits",preload("res://assets/art/scavenge/field/province-deposits.jpg"))
	mat.set_shader_parameter("relief_art", WASH_RELIEF if floor_surface else CLIFF_RELIEF[GEOLOGY[slot]])
	mat.set_shader_parameter("surface_art", SOIL[2 if slot == 7 else GEOLOGY[slot]] if floor_surface else CLIFF_ART[GEOLOGY[slot]])
	mat.set_shader_parameter("parent_rock", BEDROCK[GEOLOGY[slot]])
	mat.set_shader_parameter("stone", base)
	mat.set_shader_parameter("floor_surface", floor_surface)

	mat.set_shader_parameter("mineral_light", accent)
	mat.set_shader_parameter("wreck_at", Vector3(wreck_at.x, 0.55, wreck_at.y))
	mat.set_shader_parameter("beacon_at", Vector3(exit_at.x, 1.1, exit_at.y))
	return mat


## Weathering exposes different bedrock at each ridge. Keep the overhanging
## lips above solid cells; the scene uses the same meshes for bullet traces.
static func _outcrops(scene: Node3D, level: Level, slot: int, seed_value: int, material: Material) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_value+6399
	var occupied: Array[Vector2] = []
	var vents: Array[Transform3D] = []
	for attempt in 1900:
		var cell := Vector2i(rng.randi_range(2,level.size-3),rng.randi_range(2,level.size-3))
		if not level.is_open(cell):
			continue
		var d: Vector2i = CARDINAL[rng.randi_range(0,3)]
		var wall := cell+d
		var side := Vector2i(-d.y,d.x)
		if level.is_open(wall) or level.is_open(wall+side) or level.is_open(wall-side) or level.is_open(wall+d):
			continue
		var anchor := level.center_of(cell)+Vector2(d)*(level.cell_size*0.5+1.0)
		if occupied.any(func(p: Vector2): return p.distance_squared_to(anchor)<32.0):
			continue
		occupied.append(anchor)
		var bedrock_exposure := slot in [3,4,5] and occupied.size()%5 == 0
		var native := SPECIMENS.has(slot) and not bedrock_exposure
		var choices: Array = SPECIMENS[slot] if native else OUTCROPS
		var family := 0 if slot == 1 else (2 if slot == 5 else 1)
		if native:
			family = rng.randi_range(0,1)
		var rock := (choices[family] as PackedScene).instantiate() as Node3D
		var inclination := clampf((level.rim_height(wall+side)-level.rim_height(wall-side))/(2.0*level.cell_size),-0.26,0.26)
		var size := rng.randf_range(0.71,1.29)
		var vertical := Vector3(-side.x*inclination,1.0,-side.y*inclination).normalized()
		rock.basis = Basis(Quaternion(Vector3.UP,vertical))*Basis(Vector3.UP,atan2(d.x,d.y)+rng.randf_range(-0.19,0.19))
		if slot == 4:
			rock.basis = Basis(Quaternion(Vector3.UP,vertical))*Basis(Vector3.UP,0.57+0.18*sin(anchor.x))
			size *= 1.18
		rock.scale = Vector3(size,size*rng.randf_range(0.85,1.17),size)
		rock.position = Vector3(anchor.x,(level.rim_height(wall)+level.rim_height(wall+Vector2i.ONE))*0.5-0.36,anchor.y)
		var body := rock.find_children("*","MeshInstance3D",true,false)[0] as MeshInstance3D
		if native:
			Banks.finish_specimen(body.mesh,slot)
		else:
			body.material_override = material
		scene.add_child(rock)
		if slot == 7 and occupied.size()%2 == 1:
			var mouth := rock.transform*Vector3(.12,2.70,0)
			vents.append(Transform3D(Basis.from_scale(Vector3.ONE*size*2.2),mouth))
		if occupied.size() >= 20:
			break

	if not vents.is_empty():
		_vent_vapor(scene,vents)


static func _vent_vapor(scene: Node3D, vents: Array[Transform3D]) -> void:
	var batch := MultiMesh.new()
	batch.transform_format = MultiMesh.TRANSFORM_3D
	var sheet := QuadMesh.new()
	sheet.size = Vector2.ONE
	batch.mesh = sheet
	batch.instance_count = vents.size()
	var bounds := AABB(vents[0].origin,Vector3.ZERO)
	for i in vents.size():
		batch.set_instance_transform(i,vents[i])
		bounds = bounds.expand(vents[i].origin)
	batch.custom_aabb = bounds.grow(4.5)
	var mat := ShaderMaterial.new()
	mat.shader = preload("res://assets/art/scavenge/vent-vapor.gdshader")
	mat.set_shader_parameter("vapor",preload("res://assets/art/scavenge/field/high-clouds.jpg"))
	var node := MultiMeshInstance3D.new()
	node.multimesh = batch
	node.material_override = mat
	node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	scene.add_child(node)


static func instrument(scene: PackedScene) -> Node3D:
	var instance := scene.instantiate() as Node3D
	if _field_metal == null:
		_field_metal = ShaderMaterial.new()
		_field_metal.shader = preload("res://assets/art/scavenge/field-metal.gdshader")
		_field_metal.set_shader_parameter("plates",preload("res://assets/art/scavenge/field/survey-plating.jpg"))
		_field_metal.set_shader_parameter("wear", preload("res://assets/art/scavenge/armor-wear-v1.png"))
	for piece: MeshInstance3D in instance.find_children("*","MeshInstance3D",true,false):
		for surface in piece.mesh.get_surface_count():
			var mat := piece.mesh.surface_get_material(surface) as StandardMaterial3D
			mat.vertex_color_use_as_albedo = true
			if mat.resource_name in ["alloy","matte"]:
				piece.set_surface_override_material(surface,_field_metal)
			elif mat.resource_name in ["cloth", "fabric"]:
				if _field_fabric == null:
					_field_fabric = ShaderMaterial.new()
					_field_fabric.shader = preload("res://assets/art/scavenge/field-fabric.gdshader")
					_field_fabric.set_shader_parameter("wear", preload("res://assets/art/scavenge/armor-wear-v1.png"))
				piece.set_surface_override_material(surface, _field_fabric)
	return instance


static func ground_light(at: Vector2, radius: float, color: Color, ring: bool, level: Level = null) -> MeshInstance3D:
	var disc := MeshInstance3D.new()
	var plane := PlaneMesh.new()
	plane.size = Vector2.ONE * radius * (2.22 if ring else 2.0)
	var mat := ShaderMaterial.new()
	mat.shader = GROUND_LIGHT
	mat.set_shader_parameter("tint", color)
	mat.set_shader_parameter("ring_strength", 1.0 if ring else 0.0)
	if level != null:
		mat.set_shader_parameter("grade",level.grade_parameters())
		plane.subdivide_width = 4
		plane.subdivide_depth = 4
	plane.material = mat
	disc.mesh = plane
	disc.position = Vector3(at.x, 0.015 if ring else 0.012, at.y)
	if level != null:
		disc.position.y += level.floor_height(at)
	return disc
