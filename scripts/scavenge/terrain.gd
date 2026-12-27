extends RefCounted
## Canyon surfaces and dressing. The generated cells still define where the survivor can walk.

const Level = preload("res://scripts/scavenge/level.gd")
const FieldPreparation = preload("res://scripts/scavenge/field_preparation.gd")
const Visuals = preload("res://scripts/visuals.gd")
const Banks = preload("res://scripts/scavenge/banks.gd")
const CliffFace = preload("res://scripts/scavenge/cliff_face.gd")
const Escarpment = preload("res://scripts/scavenge/escarpment.gd")
const EnvironmentDetail = preload("res://scripts/scavenge/environment_detail.gd")
const AlienGrove = preload("res://scripts/scavenge/alien_grove.gd")
const FieldLighting = preload("res://scripts/scavenge/field_lighting.gd")
const GROUND_SCAN = preload("res://assets/art/scavenge/field/ground-gravel-diffuse.jpg")
const GROUND_NORMAL = preload("res://assets/art/scavenge/field/ground-gravel-normal.jpg")
const GROUND_ROUGHNESS = preload("res://assets/art/scavenge/field/ground-gravel-roughness.jpg")
const RELAY = preload("res://assets/art/scavenge/field/field-relay.glb")
const CACHE = preload("res://assets/art/scavenge/field/cell-cache.glb")
const MEDICAL = preload("res://assets/art/scavenge/field/medical-case.glb")
const CANYON = preload("res://assets/art/scavenge/canyon.gdshader")
const SEDIMENT = preload("res://assets/art/scavenge/sediment.gdshader")
const GROUND_LIGHT = preload("res://assets/art/scavenge/ground-light.gdshader")

const CARDINAL := [Vector2i.LEFT, Vector2i.RIGHT, Vector2i.UP, Vector2i.DOWN]
const CAP_SIDES := [Vector2i.UP, Vector2i.RIGHT, Vector2i.DOWN, Vector2i.LEFT]
const HABITAT_FOG := [
	Color("#311b24"), Color("#24373d"), Color("#172a35"), Color("#272641"),
	Color("#1b2732"), Color("#142f29"), Color("#312139"), Color("#2b3020"),
]


static var _field_metal: ShaderMaterial
static var _field_fabric: ShaderMaterial
## Survey these surfaces on the CPU before committing the mesh to the renderer.
var ground := SurfaceTool.new()
var grove := AlienGrove.new()
var approach := Vector2.RIGHT
var trails: Array = []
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
	var canyon := await _commit_canyon_mesh(slot, accent, level, exit_at, prep)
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
	await Banks.populate(scene, level, slot, seed, prep, grove)
	if prep.cancelled:
		return
	prep.refresh_view()
	var ridges := Node3D.new()
	ridges.name = "Escarpments"
	scene.add_child(ridges)
	await Escarpment.populate(ridges, level, seed, approach, tid, prep)
	if prep.cancelled:
		return

	await EnvironmentDetail.populate(scene, level, seed, rock, prep)


# Store distance to the nearest trail in the unused blue vertex channel.
# Visit only cells near a segment, once at load time. Keep the collision
# surface, the cliff shading and fields without trails unchanged.
func _trail_weights(level: Level) -> PackedFloat32Array:
	var weights := PackedFloat32Array()
	var stride := level.size + 1
	weights.resize(stride * stride)
	for i in trails.size():
		var line: Array = trails[i]
		var extent := 5.5 if i == 0 else 3.9
		for j in range(1, line.size()):
			var a: Vector2 = line[j - 1]
			var b: Vector2 = line[j]
			var lo := Vector2i(((a.min(b) - Vector2.ONE * extent) / level.cell_size).floor()).maxi(0)
			var hi := Vector2i(((a.max(b) + Vector2.ONE * extent) / level.cell_size).ceil()).mini(level.size)
			for y in range(lo.y, hi.y + 1):
				for x in range(lo.x, hi.x + 1):
					var pt := Vector2(x, y) * level.cell_size
					var dist := pt.distance_to(Geometry2D.get_closest_point_to_segment(pt, a, b))
					var index := y * stride + x
					weights[index] = maxf(weights[index], 1.0 - dist / extent)
	return weights


func survey_canyon(level: Level, tid: String, prep: FieldPreparation) -> void:
	var slot := maxi(0, Visuals.ORDER.find(tid))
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
	# Sample the same bearing as the sun. Interpolating adjacent cells softens
	# the edge of a distant cliff, even when the shadow map is disabled.
	var azimuth := deg_to_rad(FieldLighting.AZIMUTH)
	var rise := level.cell_size * tan(deg_to_rad(FieldLighting.ELEVATION[slot])) / cos(azimuth)
	var offsets := PackedInt32Array()
	var weights := PackedFloat32Array()
	var heights := PackedFloat32Array()
	for row in CliffFace.REACH:
		var west := -(row + 0.5) * tan(azimuth) - 0.5
		offsets.append(row * span - 1 - floori(west))
		weights.append(west - floorf(west))
		heights.append((row + 0.5) * rise)
	var stride := level.size + 1
	var floor_vertices := PackedVector3Array()
	var floor_shades := PackedColorArray()
	var track := _trail_weights(level)
	for y in stride:
		if not await prep.checkpoint():
			return
		var at := cliffs.origin + y * span
		for x in stride:
			floor_vertices.append(level.on_floor(Vector2(x, y) * level.cell_size))
			var openings := 4 - solid[at] - solid[at - 1] - solid[at - span] - solid[at - span - 1]
			var shade := 0.0
			for row in offsets.size():
				var cast := at + offsets[row]
				var a := smoothstep(-0.35, 1.35, reliefs[cast] - heights[row])
				var b := smoothstep(-0.35, 1.35, reliefs[cast - 1] - heights[row])
				shade = maxf(shade, lerpf(a, b, weights[row]))
			floor_shades.append(Color(shade, 1.0 - openings * 0.25, track[y * stride + x]))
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
			var at := cliffs.origin + y * span + x
			var exposed := solid[at - span] + solid[at + 1] + solid[at + span] + solid[at - 1] < 4
			if solid[at] == 0 or exposed:
				ground.set_normal(_facing(quad[0], quad[1], quad[2]))
				ground.add_triangle_fan(quad, no_uvs, quad_shades)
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
			if not exposed:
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
					var rim := cliffs.build(walls,corners[(side+1)%4],corners[side],cell,slot)
					var p := rim[3]
					var clearance := p.y - level.floor_height(Vector2(p.x, p.z))
					grove.seed_ledge(slot, rim, cliffs.bracket, CAP_SIDES[side], clearance, level.cliff_phase)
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


func _commit_canyon_mesh(slot: int, accent: Color, level: Level, exit_at: Vector2, prep: FieldPreparation) -> MeshInstance3D:
	var wreck_at := level.lander_at
	var soil := _canyon_material(slot, accent, wreck_at, exit_at, true)
	soil.set_shader_parameter("bow", level.lander_bow)
	ground.set_material(soil)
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


func _canyon_material(slot: int, accent: Color, wreck_at: Vector2, exit_at: Vector2, floor_surface := false) -> ShaderMaterial:
	var mat := ShaderMaterial.new()
	mat.shader = SEDIMENT if floor_surface else CANYON
	var base: Color = FieldLighting.ROCK_COLORS[slot]
	var art := Visuals.canyon_art(slot)
	mat.set_shader_parameter("facies",slot)
	mat.set_shader_parameter("crossing", not trails.is_empty())
	mat.set_shader_parameter("relief_art", GROUND_NORMAL if floor_surface else Visuals.texture(art.relief))
	mat.set_shader_parameter("surface_art", GROUND_SCAN if floor_surface else Visuals.texture(art.cliff))
	if floor_surface:
		mat.set_shader_parameter("roughness_art", GROUND_ROUGHNESS)
		mat.set_shader_parameter("scree", Visuals.texture(art.bedrock))
		mat.set_shader_parameter("outcrop", Visuals.texture(art.cliff))
		mat.set_shader_parameter("deposits", preload("res://assets/art/scavenge/field/province-deposits.jpg"))
		mat.set_shader_parameter("mineral_light", accent)
		mat.set_shader_parameter("wreck_at", Vector3(wreck_at.x, 0.55, wreck_at.y))
		mat.set_shader_parameter("beacon_at", Vector3(exit_at.x, 1.1, exit_at.y))
	else:
		mat.set_shader_parameter("parent_rock", Visuals.texture(art.bedrock))
	mat.set_shader_parameter("stone", base)
	return mat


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


static func contact_shadow(radius: float, color: Color) -> MeshInstance3D:
	var shadow := ground_light(Vector2.ZERO, radius, color, false)
	shadow.mesh.material.set_shader_parameter("contact", true)
	return shadow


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
