extends RefCounted
const Hardware = preload("res://scripts/stages/hardware.gd")
const Verge = preload("res://scripts/stages/verge.gd")
const Terrain = preload("res://scripts/scavenge/terrain.gd")
var finish := ShaderMaterial.new()
var lamps := PackedVector3Array()
var placed := PackedVector2Array()


func _init():
	finish.shader = preload("res://scripts/stages/alloy.gdshader")
	finish.set_shader_parameter("wear", preload("res://assets/art/scavenge/armor-wear-v1.png"))


func install(w):
	Verge.new(w)
	var course = w.course
	var gate := Hardware.new()
	gate.gate()
	var at: Vector3 = w.level.on_floor(course.goal)
	var entry := MeshInstance3D.new()
	entry.name = "CrossingGate"
	entry.mesh = gate.mesh(finish)
	entry.position = at
	var direction: Vector2 = course.goal.direction_to(course.path[-2])
	entry.rotation.y = atan2(direction.x, direction.y)
	w.field.world.add_child(entry)
	var opening := MeshInstance3D.new()
	var field := ShaderMaterial.new()
	field.shader = preload("res://scripts/stages/aperture.gdshader")
	field.set_shader_parameter("cloud", preload("res://assets/art/scavenge/field/high-clouds.jpg"))
	var plane := QuadMesh.new()
	plane.size = Vector2.ONE * 5.56
	plane.material = field
	opening.mesh = plane
	opening.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	opening.position = Hardware.CENTER
	entry.add_child(opening)
	var spill := OmniLight3D.new()
	spill.light_color = Color("#62ffcb")
	spill.omni_range = 7.5
	spill.light_energy = 1.46
	spill.position = Vector3(0, 1.4, .85)
	spill.shadow_enabled = false
	entry.add_child(spill)
	var ring := Terrain.ground_light(course.goal, w.sim.cfg.extract_radius, Color("#59ffc5", .87), true, w.level)
	w.field.world.add_child(ring)
	for fork in [false, true]:
		lamps.clear()
		var lamp := Hardware.new()
		lamp.post(fork)
		var model := lamp.mesh(finish)
		for line in course.forks if fork else [course.path]:
			for i in range(1, line.size()):
				line_posts(w, model, line[i - 1], line[i], fork)
		_light_pools(w, Color("#ffad47") if fork else Color("#45ffc1"))


# Main-route lamps have priority wherever a supply trail rejoins the road.
func _room_for_post(w, pos: Vector2) -> bool:
	if not w.level.is_open(w.level.cell_at(pos)):
		return false
	if pos.distance_to(w.level.lander_at) < 2.2 or pos.distance_to(w.course.goal) < 4.0:
		return false
	for other in placed:
		if pos.distance_squared_to(other) < 10.24:
			return false
	return true


func line_posts(w, model: Mesh, start: Vector2, end: Vector2, fork: bool):
	var ahead := start.direction_to(end)
	var length := start.distance_to(end)
	var offset := ahead.orthogonal() * (2.8 if fork else 3.5)
	var count := maxi(1, ceili(length / 18.0))
	for j in count:
		var p := start + ahead * ((j + .42) * length / count)
		# Place the first light on the unoccluded side of the shoulder camera.
		var first: bool = start == w.course.start and j == 0
		if first:
			p = start + ahead * 8.3
		var pos := p + offset if first else p - offset
		if not _room_for_post(w, pos):
			pos = p * 2.0 - pos
			if not _room_for_post(w, pos):
				continue
		placed.append(pos)
		var post := MeshInstance3D.new()
		post.mesh = model
		post.position = w.level.on_floor(pos)
		post.rotation.y = atan2(-ahead.x, -ahead.y)
		post.visibility_range_end = 78.0
		w.field.world.add_child(post)
		lamps.append(post.position)


# One batch for each lamp color. The grade shader conforms every instance
# to the same ramps as the collision grid.
func _light_pools(w, color: Color):
	if lamps.is_empty():
		return
	var mat := ShaderMaterial.new()
	mat.shader = preload("res://scripts/stages/lamplight.gdshader")
	mat.set_shader_parameter("grade", w.level.grade_parameters())
	mat.set_shader_parameter("tint", color)
	var plane := PlaneMesh.new()
	plane.size = Vector2.ONE * 3.3
	plane.subdivide_width = 7
	plane.subdivide_depth = 7
	plane.material = mat
	var batch := MultiMesh.new()
	batch.transform_format = MultiMesh.TRANSFORM_3D
	batch.mesh = plane
	batch.instance_count = lamps.size()
	for i in lamps.size():
		batch.set_instance_transform(i, Transform3D(Basis.IDENTITY, lamps[i] + Vector3.UP * .018))
	var pools := MultiMeshInstance3D.new()
	pools.multimesh = batch
	pools.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	w.field.world.add_child(pools)
