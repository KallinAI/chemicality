extends Control
## The Crossing's third-person view, controls and combat effects.

## Add stage scenery and equipment before warming the field materials.
signal field_built

const Perf = preload("res://scripts/performance.gd")
const UI = preload("res://scripts/ui.gd")
const Visuals = preload("res://scripts/visuals.gd")
const Sim = preload("res://scripts/scavenge/sim.gd")
const Sfx = preload("res://scripts/scavenge/sfx.gd")
const WildView = preload("res://scripts/scavenge/wild_view.gd")
const Terrain = preload("res://scripts/scavenge/terrain.gd")
const CreatureView = preload("res://scripts/scavenge/creature_view.gd")
const SpitView = preload("res://scripts/scavenge/spit_view.gd")
const FieldLighting = preload("res://scripts/scavenge/field_lighting.gd")
const REACTOR_CELL = preload("res://assets/art/scavenge/field/reactor-cell.glb")
const FieldPreparation = preload("res://scripts/scavenge/field_preparation.gd")
const ShoulderCamera = preload("res://scripts/scavenge/shoulder_camera.gd")
const BloomView = preload("res://scripts/scavenge/bloom_view.gd")
const PilotView = preload("res://scripts/scavenge/pilot_view.gd")
const SCREEN_SIZE := Vector2(640, 360)
const CROSSHAIR := SCREEN_SIZE * 0.5
const SHOT_COLOR := Color("#8ff5ff")
const MOUSE_TURN := 0.0020
const STEP_LENGTH := 1.30
const DANGER := Color("#ff9b65")
const BASE_FOV := 72.0
## A dash widens the view a touch, for a sense of speed.
const DASH_FOV := 7.0
const MAX_SIM_STEP := 0.05
const MAX_FRAME_TIME := 0.10
const KEY_MOUSE_FIRE := -1

var main
var params := {}
var ready_to_play := false
var light_field := false
var sim: Sim
var aim_zoom := 0.0
var dash_fov := 0.0
var sfx: Sfx
var camera: Camera3D
var shoulder := ShoulderCamera.new()
var pilot: PilotView
var reticle := CROSSHAIR
var frame_window := 0.0
var sampled_frames := 0
var slow_frames := 0
var stalled_time := 0.0
var fast_frames := 0
var recovery_time := 0.0
var resolution_limit := 1.0
var resize_pending := false
var field_environment: Environment
var world_view: SubViewport
var world: Node3D
var grove: Terrain.AlienGrove
var preparation: FieldPreparation
var preparing_optics := false
var prepare_web_draws := OS.has_feature("web") or "--perf-web-warmup" in OS.get_cmdline_user_args()
var _rendering_world := true
var sprites := {}
var pickup_nodes := {}
var falling_cells: Dictionary[int, Dictionary] = {}
var spit_nodes := {}
## Short-lived particles and falling creature views.
var effects: Array = []
var idle_sparks: Array[CPUParticles3D] = []
# Settled chassis are scenery. Only the newest few need to remain on the map.
const MAX_WRECKS := 6
var wrecks: Array[CreatureView] = []
var route_cell := Vector2i(-1, -1)
var route_turn := Vector2.INF
var pistol_target := Vector3.ZERO
var keys := {}
var free_look := false # Aim while the browser defers mouse capture.
var started := false
var step_phase := 0.0
var sway := 0.0
var warnings := {}
var dive_warnings: Array[Vector2] = []
var dash_queued := false
var attack_queued := false
var impact_light: OmniLight3D
var impact_until := -1.0
var arc_bolt: MeshInstance3D
var arc_until := 0.0
var marker := 0.0
var marker_crit := false
var marker_shield := false
var solid_bounds: Dictionary[MeshInstance3D, AABB] = {}
var solid_meshes: Dictionary[MeshInstance3D, TriangleMesh] = {}
var terrain_faces: Array[TriangleMesh] = []
var terrain_bounds: Array[AABB] = []
var terrain_sectors: Dictionary[Vector4i, PackedInt32Array] = {}
static var _burst_mesh: BoxMesh
static var _web_lighting := {}
static var _web_combat_warmed := false
static var _web_shield_warmed := false
static var _warmed_surfaces := {}


func _ready() -> void:
	var sim_started := Time.get_ticks_usec()
	Perf.mark("scavenge.simulation")
	var config = Game.scavenge.merged({"map_size": params.size, "sight": params.sight})
	sim = Sim.new(config, params.seed, params.type)
	Perf.elapsed("scavenge.simulation_ready", sim_started)
	sfx = Sfx.new()
	add_child(sfx)
	preparation = FieldPreparation.new()
	add_child(preparation)
	preparation.progress.connect(func(message: String): Perf.mark("scavenge.preparation", {"step": message}))
	_prepare_field(params.type)


func _prepare_field(tid: String) -> void:
	# The stage carves the route and places the packs after creating the field.
	if not await preparation.next_frame():
		return
	var builder := Terrain.new()
	builder.grove.reduced_detail = light_field
	builder.approach = sim.forward()
	builder.trails = params.get("trails", [])
	await builder.survey_canyon(sim.level, tid, preparation)
	if preparation.cancelled:
		return
	await sfx.prepare_samples(preparation)
	if preparation.cancelled:
		return
	Perf.mark("scavenge.world_view")
	var play_size := _build_world_view(tid)
	preparation.viewport = world_view
	if prepare_web_draws:
		Perf.mark("scavenge.warm_atmosphere")
		if not await preparation.draw_view():
			return
	for i in sim.enemies.size():
		preparation.progress.emit("Locating hostiles  %d / %d" % [i + 1, sim.enemies.size()])
		if not await preparation.checkpoint():
			return
		_enemy_sprite(sim.enemies[i])
	# The field builder can work on the next terrain slice between shader draws.
	if prepare_web_draws:
		_warm_web_combat()
	if not await preparation.checkpoint():
		return
	var terrain := Node3D.new()
	world.add_child(terrain)
	await builder.populate(terrain, sim.level, tid, params.seed, preparation)
	if preparation.cancelled:
		return
	grove = builder.grove
	preparation.progress.emit("Mapping cover…")
	terrain_faces = preparation.terrain_faces
	terrain_bounds = preparation.terrain_bounds
	for group in ["GroundedLander", "Outcrops"]:
		for piece: MeshInstance3D in terrain.get_node(group).find_children("*", "MeshInstance3D", true, false):
			if not await preparation.checkpoint():
				return
			_trace_mesh(piece)
	sim.static_impact = _trace_static
	preparation.progress.emit("Preparing field equipment…")
	for p in sim.pickups:
		if not await preparation.checkpoint():
			return
		_pickup_node(p)
	if preparing_optics:
		preparation.progress.emit("Preparing field optics…")
		while preparing_optics:
			if not await preparation.next_frame():
				return
	preparation.progress.emit("Opening the field…")
	pilot = PilotView.new()
	pilot.hide()
	world.add_child(pilot)
	_sync_world(0.0)
	field_built.emit()
	if prepare_web_draws:
		await _warm_web_field()
		if preparation.cancelled:
			return
	world_view.size = play_size
	world_view.get_parent().show()
	_set_world_rendering(false)
	# Use the same shoulder view on the start screen and the first live frame.
	shoulder.reset()
	_present_camera(0.0)
	if not await preparation.draw_view():
		return
	Perf.mark("scavenge.deploy_ready")
	ready_to_play = true
	preparation.queue_free()
	preparation = null


func _begin() -> void:
	if not ready_to_play or started:
		return
	sfx.start_field(sim)
	started = true
	_set_world_rendering(true)
	_present_camera(0.0)
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED


# --- 3D world -----------------------------------------------------------------

func _display_scale() -> float:
	var drawable := Vector2(get_window().size) / SCREEN_SIZE
	return clampf(minf(drawable.x, drawable.y), 1.0, 3.0)


func _resized_field() -> void:
	resize_pending = true


func _build_world_view(tid: String) -> Vector2i:
	var container := SubViewportContainer.new()
	# Sample the 3D view finely enough to resolve shale edges and narrow foliage
	# beside the full-resolution HUD. Gameplay coordinates stay in logical pixels.
	resolution_limit = _display_scale()
	stalled_time = 0.0
	# Start at the display resolution (up to 1080p). The usual frame
	# budget can step down from here on smaller GPUs.
	var render_scale := resolution_limit
	get_window().size_changed.connect(_resized_field)
	var render_size := Vector2i(SCREEN_SIZE * render_scale)
	container.stretch = false
	container.scale = SCREEN_SIZE / Vector2(render_size)
	container.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	container.mouse_filter = Control.MOUSE_FILTER_IGNORE
	container.hide()
	add_child(UI.place(container, 0, 0, render_size.x, render_size.y))
	move_child(container, 0)
	world_view = SubViewport.new()
	world_view.anisotropic_filtering_level = Viewport.ANISOTROPY_8X
	# Only shader preparation draws here until the first playable view is ready.
	world_view.size = Vector2i(160, 90)
	# Let large WebGL canvases prove they have headroom before allocating
	# multisample targets. Keep the full-resolution scene and HUD.
	var defer_msaa := OS.has_feature("web") and render_scale > 2.0
	world_view.msaa_3d = Viewport.MSAA_DISABLED if light_field or defer_msaa else Viewport.MSAA_2X
	world_view.canvas_item_default_texture_filter = Viewport.DEFAULT_CANVAS_ITEM_TEXTURE_FILTER_NEAREST
	container.add_child(world_view)
	world_view.render_target_update_mode = SubViewport.UPDATE_DISABLED
	world = Node3D.new()
	world_view.add_child(world)
	var shadows := not light_field
	var occlusion := render_scale >= 1.5
	if prepare_web_draws:
		# The browser caches warmed surfaces across fields. Changing either
		# lighting mode invalidates those programs on the first turn past cover.
		if _web_lighting.is_empty():
			_web_lighting = {"shadows": shadows, "occlusion": occlusion}
		shadows = _web_lighting.shadows
		occlusion = _web_lighting.occlusion
	var climate := maxi(0, Visuals.ORDER.find(tid))
	field_environment = FieldLighting.build(world, climate, sim.forward(), shadows)
	field_environment.ssao_enabled = occlusion
	camera = Camera3D.new()
	camera.fov = BASE_FOV
	camera.near = 0.05
	camera.far = 134.0
	world.add_child(camera)
	impact_light = OmniLight3D.new()
	impact_light.light_energy = 0.0
	impact_light.shadow_enabled = false
	world.add_child(impact_light)
	shoulder.frame(camera, sim, 0.0)
	return render_size


func _trace_mesh(piece: MeshInstance3D) -> void:
	solid_meshes[piece] = piece.mesh.generate_triangle_mesh()
	solid_bounds[piece] = (piece.global_transform * piece.get_aabb()).grow(0.002)


## The camera casts several short rays per frame. Reuse the list of terrain
## sectors in their part of the map, but always test the current ray.
func _terrain_along(origin: Vector3, end: Vector3) -> PackedInt32Array:
	const SPAN := 12.0
	var low := origin.min(end)
	var high := origin.max(end)
	var area := Vector4i(floori(low.x / SPAN), floori(low.z / SPAN), floori(high.x / SPAN), floori(high.z / SPAN))
	if terrain_sectors.has(area):
		return terrain_sectors[area]
	var indices := PackedInt32Array()
	for index in terrain_bounds.size():
		var bounds := terrain_bounds[index]
		if bounds.end.x < area.x * SPAN or bounds.position.x > (area.z + 1) * SPAN:
			continue
		if bounds.end.z < area.y * SPAN or bounds.position.z > (area.w + 1) * SPAN:
			continue
		indices.append(index)
	terrain_sectors[area] = indices
	return indices


func _trace_static(origin: Vector3, direction: Vector3, limit: float) -> float:
	var nearest := limit
	var end := origin + direction * nearest
	for sector_index in _terrain_along(origin, end):
		if not terrain_bounds[sector_index].intersects_segment(origin, end):
			continue
		var hit := terrain_faces[sector_index].intersect_segment(origin, end)
		if not hit.is_empty():
			end = hit["position"]
			nearest = origin.distance_to(end)
	for piece: MeshInstance3D in solid_meshes:
		if not solid_bounds[piece].intersects_segment(origin, end):
			continue
		var hit := solid_meshes[piece].intersect_segment(piece.to_local(origin), piece.to_local(end))
		if not hit.is_empty():
			end = piece.to_global(hit["position"])
			nearest = origin.distance_to(end)
	return nearest


func _unshaded(col: Color) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.albedo_color = col
	if col.a < 1.0:
		m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	return m


## WebGL links these variants on first draw. Use the existing field, camera and
## rigs, with the small loading render target, before restoring the spawn view.
func _warm_web_combat() -> void:
	var warm_shield := not _web_shield_warmed and sim.enemies.any(func(e): return e.shield > 0)
	if _web_combat_warmed and not warm_shield:
		return
	preparing_optics = true
	var samples := Node3D.new()
	samples.position.y = 256.0
	impact_light.position = samples.position + Vector3(0.0, 1.0, 1.4)
	impact_light.light_energy = 1.8
	world.add_child(samples)
	camera.position = samples.position + Vector3(0.0, 1.20, 4.2)
	camera.look_at(samples.position + Vector3.UP * 0.92)
	var roster: Dictionary[String, CreatureView] = {}
	for actor: CreatureView in sprites.values():
		roster[actor.kind] = actor
	var kinds := ["crawler", "skitter", "brute", "titan", "shardwing"] if not _web_combat_warmed else []
	if _web_combat_warmed and warm_shield:
		kinds.append("crawler")
	for kind: String in kinds:
		var actor: CreatureView = roster.get(kind)
		if actor == null:
			actor = CreatureView.new({"kind": kind, "radius": Game.scavenge["kinds"][kind]["radius"], "pos": Vector2.ZERO})
			samples.add_child(actor)
		var origin := actor.global_position
		actor.global_position = samples.position
		if kind == "crawler" and warm_shield:
			actor.flash_shield(actor.global_position + Vector3.UP * 0.4, 0.0)
		Perf.mark("scavenge.warm_hostile", {"kind": kind})
		if not await preparation.draw_view():
			return
		if kind == "crawler" and warm_shield:
			actor.clear_shield()
			_web_shield_warmed = true
		actor.global_position = origin
		if not roster.has(kind):
			actor.queue_free()
	if not _web_combat_warmed:
		await _add_web_effect_samples(samples)
		if preparation.cancelled:
			return
		# Distant effects also need the WebGL variant with no point light in range.
		impact_light.hide()
		samples.add_child(_spark_burst(Vector3(0.6, 0.7, 1.5), SHOT_COLOR, 3, 0.06, 2.0))
		if not await preparation.draw_view():
			return
		impact_light.show()
		if arc_bolt != null:
			arc_bolt.hide()
	_web_combat_warmed = true
	impact_light.light_energy = 0.0
	samples.queue_free()
	shoulder.frame(camera, sim, 0.0)
	preparing_optics = false


## The combat rehearsal precedes terrain and scenery construction. Draw the
## completed field too, including surfaces hidden by the spawn corridor.
func _warm_web_field() -> void:
	await _warm_field_materials()
	if preparation.cancelled:
		return
	preparation.progress.emit("Preparing terrain optics…")
	var far_plane := camera.far
	var span := sim.level.size * sim.level.cell_size
	var center := Vector3(span * 0.5, 0.0, span * 0.5)
	camera.far = maxf(far_plane, span * 3.0)
	camera.position = center + Vector3.UP * span
	camera.look_at(center, Vector3.FORWARD)
	if not await preparation.draw_view():
		return
	camera.far = far_plane
	shoulder.frame(camera, sim, 0.0)
	# The overhead pass covers distant surfaces and the material samples
	# cover local lights. Only the spawn and its equipment need a close pass.
	await preparation.draw_view()


func _add_web_effect_samples(samples: Node3D) -> void:
	Perf.mark("scavenge.warm_effect", {"effect": "projectile"})
	samples.add_child(SpitView.new({"id": 0, "kind": "crawler", "pos": Vector2(-0.6, 1.5), "vel": Vector2.RIGHT}))
	if not await preparation.draw_view():
		return
	Perf.mark("scavenge.warm_effect", {"effect": "reactor_cell"})
	var cell := Terrain.instrument(REACTOR_CELL)
	cell.position = Vector3(0.0, 0.7, 1.5)
	samples.add_child(cell)
	if not await preparation.draw_view():
		return
	samples.add_child(BloomView.new({"at": Vector3(0.6, 0.7, 1.5), "radius": 1.0, "surface": "floor"}))
	Perf.mark("scavenge.warm_effect", {"effect": "particles"})
	samples.add_child(_spark_burst(Vector3(0.6, 0.7, 1.5), SHOT_COLOR, 3, 0.06, 1.0))
	if not await preparation.draw_view():
		return
	Perf.mark("scavenge.warm_effect", {"effect": "charge_lane"})
	samples.add_child(_charge_lane())
	# Both the strip and wave use this program. Draw with the impact
	# light here and without it in the second pass before play.
	var strike := MeshInstance3D.new()
	strike.mesh = PlaneMesh.new()
	var mat := ShaderMaterial.new()
	mat.shader = preload("res://scripts/stages/strike.gdshader")
	strike.material_override = mat
	samples.add_child(strike)
	_chain_arc(samples.position + Vector3(0, 1, 0), samples.position + Vector3(1, 1, 0))
	if not await preparation.draw_view():
		return
	# A corridor can hide companion shaders until the first turn.
	Perf.mark("scavenge.warm_effect", {"effect": "sculpt_skin"})
	var sculpt_skin := ShaderMaterial.new()
	sculpt_skin.shader = WildView.SCULPT_SKIN
	var sample := MeshInstance3D.new()
	sample.mesh = BoxMesh.new()
	sample.material_override = sculpt_skin
	sample.position = Vector3(-1.1, 1.3, 1.0)
	samples.add_child(sample)
	await preparation.draw_view()


## Submit each material family before the full-field draw, so unrelated first-use
## shader variants cannot all compile in that one rendering frame.
func _warm_field_materials() -> void:
	preparation.progress.emit("Preparing field surfaces…")
	var samples := Node3D.new()
	samples.position.y = 256.0
	world.add_child(samples)
	camera.position = samples.position + Vector3(0.0, 1.2, 4.2)
	camera.look_at(samples.position + Vector3.UP * 0.92)
	impact_light.position = samples.position + Vector3(0.0, 1.0, 1.4)
	impact_light.light_energy = 1.8
	var warmed := {}
	var material_keys := {}
	var surfaces: Array[Dictionary] = []
	for node in world.find_children("*", "GeometryInstance3D", true, false):
		if not await preparation.checkpoint():
			return
		if not is_instance_valid(node) or node.is_queued_for_deletion():
			continue
		var piece := node as GeometryInstance3D
		var mesh: Mesh
		var instanced := piece is MultiMeshInstance3D
		if piece is MeshInstance3D:
			mesh = piece.mesh
		elif instanced and piece.multimesh != null:
			mesh = piece.multimesh.mesh
		if mesh == null:
			continue
		for index in mesh.get_surface_count():
			var material: Material = piece.material_override
			if material == null:
				material = piece.get_active_material(index) if piece is MeshInstance3D else mesh.surface_get_material(index)
			if material == null:
				continue
			var rid := material.get_rid().get_id()
			if not material_keys.has(rid):
				material_keys[rid] = _material_variant(material)
			var key := "%s/%d" % [material_keys[rid], int(instanced)]
			if not warmed.has(key) and not _warmed_surfaces.has(key):
				warmed[key] = true
				surfaces.append({"key": key, "mesh": mesh, "material": material, "instanced": instanced})
	# Keep resource references, not scene nodes: temporary combat samples can be
	# freed while this coroutine waits for a completed draw.
	for surface: Dictionary in surfaces:
		var mesh: Mesh = surface.mesh
		var material: Material = surface.material
		var label: String = material.shader.resource_path.get_file() if material is ShaderMaterial else "standard"
		var sample: GeometryInstance3D
		if surface.instanced:
			var group := MultiMeshInstance3D.new()
			group.multimesh = MultiMesh.new()
			group.multimesh.transform_format = MultiMesh.TRANSFORM_3D
			group.multimesh.mesh = mesh
			group.multimesh.instance_count = 1
			group.multimesh.set_instance_transform(0, Transform3D.IDENTITY)
			sample = group
		else:
			var single := MeshInstance3D.new()
			single.mesh = mesh
			sample = single
		var bounds := mesh.get_aabb()
		var zoom := 1.5 / maxf(0.01, bounds.size.length())
		sample.transform = Transform3D(Basis.IDENTITY.scaled(Vector3.ONE * zoom), Vector3.UP - bounds.get_center() * zoom)
		sample.material_override = material
		samples.add_child(sample)
		# A zero-energy light still overlaps this mesh, so a second draw
		# would use the same program. The full-field pass covers surfaces outside its range.
		Perf.mark("scavenge.warm_surface", {"material": label, "name": material.resource_name,
			"variant": _material_variant(material).hash(), "instanced": surface.instanced})
		if not await preparation.draw_view():
			return
		# Godot releases the generated shader with its last built-in material.
		# Retain one example per variant so the next field can reuse it.
		_warmed_surfaces[surface.key] = material.shader if material is ShaderMaterial else material
		sample.hide()
	samples.queue_free()
	impact_light.light_energy = 0.0
	shoulder.frame(camera, sim, 0.0)


func _material_variant(material: Material) -> String:
	if material is ShaderMaterial:
		return str(material.shader.get_rid().get_id())
	# Built-in shader features use booleans, enum modes and texture presence.
	# Pigment, emission strength and other uniform values share that shader.
	var features := []
	for property in material.get_property_list():
		if not int(property.usage) & PROPERTY_USAGE_STORAGE:
			continue
		if property.type in [TYPE_BOOL, TYPE_INT]:
			features.append(material.get(property.name))
		elif property.type == TYPE_OBJECT:
			features.append(material.get(property.name) != null)
	return JSON.stringify(features)


func _enemy_sprite(e: Dictionary) -> void:
	var view := CreatureView.new(e, sim.level)
	world.add_child(view)
	sprites[e["id"]] = view


func _pickup_node(p: Dictionary, kill := {}) -> void:
	var node := Node3D.new()
	var at: Vector2 = p["pos"]
	node.position = sim.level.on_floor(at)
	node.basis = sim.level.floor_basis(at)
	match p["kind"]:
		"cache":
			node.add_child(Terrain.instrument(Terrain.CACHE))
			node.add_child(Terrain.ground_light(Vector2.ZERO, 0.53, Color(1.0, 0.64, 0.25, 0.4), false))
		"medkit":
			node.add_child(Terrain.instrument(Terrain.MEDICAL))
			node.add_child(Terrain.ground_light(Vector2.ZERO, 0.41, Color(UI.GOOD, 0.4), false))
		"cell":
			node.add_child(Terrain.instrument(REACTOR_CELL))
			if not kill.is_empty():
				var kind: String = kill["kind"]
				var from: Vector2 = kill["pos"]
				falling_cells[p["id"]] = {"from": from, "to": at,
					"release": sim.time + CreatureView.FALL_TIME[kind] * CreatureView.IMPACT_PHASE,
					"height": float(sim.cfg["kinds"][kind]["height"]) * 0.46,
					"yaw": -(at - from).angle() + 0.36 * sin(float(p["id"]))}
				node.hide()
	world.add_child(node)
	pickup_nodes[p["id"]] = node


func _sync_falling_cells() -> void:
	if falling_cells.is_empty():
		return
	for id: int in falling_cells.keys():
		var drop := falling_cells[id]
		var age: float = sim.time - drop["release"]
		if age < 0.0:
			continue
		var flight := clampf(age / 0.42, 0.0, 1.0)
		var bounce := clampf((age - 0.42) / 0.18, 0.0, 1.0)
		var travel := 0.86 * flight + 0.14 * bounce
		var from: Vector2 = drop["from"]
		var at := from.lerp(drop["to"], travel)
		var lift := (1.0 - flight) * (float(drop["height"]) + 0.62 * flight) + 0.32 * bounce * (1.0 - bounce)
		var roll := (1.0 - travel) * (4.2 if id % 2 == 0 else -4.2)
		var cell: Node3D = pickup_nodes[id]
		cell.show()
		cell.position = sim.level.on_floor(at, lift)
		cell.basis = sim.level.floor_basis(at) * Basis(Vector3.UP, drop["yaw"]) * Basis(Vector3.BACK, roll)
		if bounce >= 1.0:
			falling_cells.erase(id)


func _burst(at: Vector3, col: Color, amount: int, size: float, speed: float, direction := Vector3.UP, spread := 80.0) -> void:
	var particles := _spark_burst(at, col, amount, size, speed)
	particles.direction = direction
	particles.spread = spread
	if particles.is_inside_tree():
		particles.show()
		particles.restart()
	else:
		world.add_child(particles)
	effects.append({"node": particles, "life": 0.6, "total": 0.6})


func _cast_impact(ev: Dictionary) -> void:
	var at: Vector3 = ev.at
	var rock: bool = ev.type == "miss"
	var floor_hit: bool = rock and ev.surface == "floor"
	var crit: bool = ev.get("crit", false)
	# Keep one light at the center when a bloom catches several creatures.
	var primary := sim.time + 0.12 > impact_until or crit
	if primary:
		impact_until = sim.time + 0.12
		impact_light.position = at + (Vector3.UP if floor_hit else at.direction_to(camera.position)) * 0.24
		impact_light.light_color = SHOT_COLOR.lightened(0.28 if crit else 0.0)
		impact_light.omni_range = 2.5 if crit else 1.65
	if rock:
		var spray := Vector3.UP if floor_hit else (at.direction_to(camera.position) + Vector3.UP * 0.8).normalized()
		_burst(at, Color("#b79f84"), 7 if floor_hit else 4, 0.048, 2.05, spray, 54.0)
		if primary:
			sfx.play("step_right" if floor_hit else "step_left", 0.19 / (1.0 + at.distance_to(camera.position) * 0.18), 1.65)
	else:
		_burst(at, UI.WARN if crit else SHOT_COLOR, 11 if crit else 6, 0.041, 2.2)


func _spark_burst(at: Vector3, col: Color, amount: int, size: float, speed: float) -> CPUParticles3D:
	if _burst_mesh == null:
		_burst_mesh = BoxMesh.new()
		_burst_mesh.size = Vector3.ONE
		var material := _unshaded(Color.WHITE)
		material.vertex_color_use_as_albedo = true
		_burst_mesh.material = material
	var p: CPUParticles3D
	if idle_sparks.is_empty():
		p = CPUParticles3D.new()
		p.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		p.one_shot = true
		p.emitting = true
		p.lifetime = 0.45
		p.explosiveness = 1.0
		p.gravity = Vector3(0, -9.0, 0)
		p.mesh = _burst_mesh
	else:
		p = idle_sparks.pop_back()
	p.amount = amount
	p.initial_velocity_min = speed * 0.5
	p.initial_velocity_max = speed
	p.color = col
	p.scale_amount_min = size * 0.5
	p.scale_amount_max = size * 1.18
	p.position = at
	return p


## One depth-tested ribbon for the whole jump. Build it on impact and keep
## the mesh for the next shot. The bright core shares the outer strip's draw.
func _chain_arc(start: Vector3, end: Vector3) -> void:
	if start.distance_squared_to(end) < 0.0001:
		return
	if arc_bolt == null:
		arc_bolt = MeshInstance3D.new()
		arc_bolt.mesh = ImmediateMesh.new()
		var material := _unshaded(Color.WHITE)
		material.vertex_color_use_as_albedo = true
		material.cull_mode = BaseMaterial3D.CULL_DISABLED
		arc_bolt.material_override = material
		arc_bolt.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		world.add_child(arc_bolt)
	var mesh := arc_bolt.mesh as ImmediateMesh
	mesh.clear_surfaces()
	mesh.surface_begin(Mesh.PRIMITIVE_TRIANGLE_STRIP)
	var axis := start.direction_to(end)
	var side := axis.cross(camera.global_position - start).normalized()
	if side.is_zero_approx():
		side = camera.global_basis.x
	var points := PackedVector3Array()
	var amplitude := minf(0.13, start.distance_to(end) * 0.07)
	for i in 9:
		var u := i / 8.0
		var kink := sin(u * PI) * sin(i * 7.92 + sim.time * 17.0) * amplitude
		points.append(start.lerp(end,u) + side*kink)
	# Run out along one half of the bolt, then back along the other half.
	for half in 2:
		for j in points.size():
			var i := j if half == 0 else points.size()-1-j
			var edge := side * (0.027 if half == 0 else -0.027)
			mesh.surface_set_color(Color("#58a7ed"))
			mesh.surface_add_vertex(points[i] + edge)
			mesh.surface_set_color(Color("#e1ffff"))
			mesh.surface_add_vertex(points[i])
	mesh.surface_end()
	arc_bolt.visible = true
	arc_until = sim.time + 0.13


func _process(dt: float) -> void:
	if preparation != null:
		if prepare_web_draws and world_view == null and _track_stall(dt):
			light_field = true
		return
	if not started or sim.state != "playing" or dt <= 0.0:
		return
	_track_frame_pacing(dt)
	var before := sim.time
	# Keep movement and timers on pace through a missed frame, using the original
	# collision step limit. Cap catch-up after a tab switch or a long system stall.
	var frame_time := minf(dt, MAX_FRAME_TIME)
	var steps := ceili(frame_time / MAX_SIM_STEP)
	for i in steps:
		_play(frame_time / steps)
		if sim.state != "playing":
			break
	var elapsed := sim.time - before
	_sync_world(elapsed)
	marker = maxf(0.0, marker - elapsed)


func _track_stall(dt: float) -> bool:
	# Healthy frames quickly cancel an isolated hitch.
	stalled_time = stalled_time + minf(dt, 0.1) if dt > 0.035 else maxf(0.0, stalled_time - dt * 3.0)
	return stalled_time >= 0.65


func _track_frame_pacing(dt: float) -> void:
	if resize_pending:
		resize_pending = false
		var limit := _display_scale()
		# Respect any existing frame-rate reduction after a window resize.
		var current := world_view.size.x / SCREEN_SIZE.x
		_resize_view(limit if is_equal_approx(current, resolution_limit) else minf(current, limit))
		resolution_limit = limit
	frame_window += minf(dt, 0.1)
	sampled_frames += 1
	slow_frames += int(dt > 0.020)
	fast_frames += int(dt < 0.018)
	var stalled := _track_stall(dt)
	if not stalled and frame_window < 2.0:
		return
	var current_scale := world_view.size.x / SCREEN_SIZE.x
	var overloaded := stalled or slow_frames * 3 >= sampled_frames * 2
	if OS.has_feature("web"):
		overloaded = stalled or slow_frames * 4 >= sampled_frames
	recovery_time = recovery_time + frame_window if fast_frames >= sampled_frames * 0.9 else 0.0
	var recovered := recovery_time >= 8.0
	if sim.firing or aim_zoom > 0.0:
		recovered = false # Don't reallocate a larger render target mid-shot.
	if overloaded or recovered:
		stalled_time = 0.0
		var reduction := 0.50 if stalled else 0.25
		var scale_factor := clampf(current_scale + (-reduction if overloaded else 0.25), 1.0, resolution_limit)
		# Small displays already start at the minimum resolution. If even
		# that is overloaded, drop multisampling until the frame rate recovers.
		if stalled and current_scale <= 1.0:
			world_view.msaa_3d = Viewport.MSAA_DISABLED
		elif recovered and world_view.msaa_3d == Viewport.MSAA_DISABLED:
			world_view.msaa_3d = Viewport.MSAA_2X
			scale_factor = current_scale
		_resize_view(scale_factor)
		recovery_time = 0.0
	frame_window = 0.0
	sampled_frames = 0
	slow_frames = 0
	fast_frames = 0


func _resize_view(scale_factor: float) -> void:
	var target := Vector2i(SCREEN_SIZE * scale_factor)
	if target != world_view.size:
		world_view.size = target
		if field_environment != null and not prepare_web_draws:
			field_environment.ssao_enabled = scale_factor >= 1.5
		var container := world_view.get_parent() as SubViewportContainer
		container.size = target
		container.scale = SCREEN_SIZE / Vector2(target)


func _set_world_rendering(running: bool) -> void:
	if _rendering_world == running:
		return
	_rendering_world = running
	world_view.render_target_update_mode = SubViewport.UPDATE_WHEN_VISIBLE if running else SubViewport.UPDATE_ONCE


func _play(dt: float) -> void:
	var move := Vector2(float(_down(KEY_D)) - float(_down(KEY_A)), float(_down(KEY_W)) - float(_down(KEY_S)))
	var turn := (float(_down(KEY_RIGHT)) - float(_down(KEY_LEFT)) + float(_down(KEY_E)) - float(_down(KEY_Q))) * float(Game.scavenge["player"]["turn_speed"]) * dt
	var lift := (float(_down(KEY_UP)) - float(_down(KEY_DOWN))) * dt * 1.65
	sim.step(dt, move, turn, lift, attack_queued or _down(KEY_MOUSE_FIRE), dash_queued)
	attack_queued = false
	dash_queued = false
	var sighted := _down(MOUSE_BUTTON_RIGHT)
	aim_zoom = move_toward(aim_zoom, 1.0 if sighted else 0.0, dt * 7.5)
	var fov := lerpf(BASE_FOV, 44.0, aim_zoom)
	# Use one zoom clock for both the lens and mouse sensitivity.
	dash_fov = move_toward(dash_fov, DASH_FOV if sim.dash_time > 0.0 and not sighted else 0.0, dt * 70.0)
	if camera.fov != fov + dash_fov:
		camera.fov = fov + dash_fov
	_walk_feedback(dt)
	for ev in sim.events:
		_react(ev)
	# The gate hint points to the first visible turn on the course.
	var cell := sim.level.cell_at(sim.pos)
	if cell != route_cell:
		route_cell = cell
		route_turn = Vector2.INF
		for i in 5:
			var next := sim.level.downhill(cell, main.course.distance)
			if not sim.level.line_of_sight(sim.pos, next):
				break
			route_turn = next
			cell = sim.level.cell_at(next)


func _walk_feedback(dt: float) -> void:
	var stride := sim.walk_delta.length()
	var pace := clampf(stride / (dt * float(sim.cfg["player"]["speed"])), 0.0, 1.0)
	sway = move_toward(sway, pace, dt * 8.0)
	var run := smoothstep(3.0, 6.8, stride / dt)
	var increment := 0.0 if sim.dash_time > 0.0 else minf(3.75 * dt, stride / lerpf(STEP_LENGTH, 1.83, run))
	var next := step_phase + increment
	if floori(next) > floori(step_phase):
		sfx.play("step_left" if floori(next) % 2 == 0 else "step_right", lerpf(0.20, 0.48, pace))
	step_phase = fposmod(next, 2.0)


## Sounds and effects for what just happened in the run.
func _react(ev: Dictionary) -> void:
	sfx.react(ev)
	if _showing_pilot():
		pilot.react(ev, sim)
	match ev["type"]:
		"pistol_shot":
			pistol_target = ev.at
			if ev.get("short", false):
				main.say("Out of range   ·   Move within %d m" % sim.weapon_range.y, UI.WARN)
		"bloom":
			var bloom := BloomView.new(ev)
			world.add_child(bloom)
			effects.append({"node": bloom, "life": BloomView.DURATION})
			_burst(ev.at, Color("#ffb749"), 10, 0.046, 2.6)
			sfx.play("splat", 0.42, 1.33)
		"hit":
			marker_crit = bool(ev.get("crit", false))
			marker_shield = bool(ev.get("shielded", false))
			if marker_shield and sprites.has(ev["id"]):
				sprites[ev["id"]].flash_shield(ev["at"], sim.time)
			sfx.play("crit" if marker_crit else "hit", 0.8)
			marker = 0.18 if marker_crit else 0.12
			_cast_impact(ev)
		"kill":
			if not ev.get("automatic", false):
				sfx.play("kill")
				marker = 0.2
			_dying(ev)
			_pickup_node(ev["drop"], ev)
		"miss":
			_cast_impact(ev)
		"hurt":
			sfx.play("hurt")
		"pickup":
			var id: int = ev["id"]
			pickup_nodes[id].queue_free()
			pickup_nodes.erase(id)
			falling_cells.erase(id)
			if ev["kind"] == "medkit":
				sfx.play("medkit")
			else:
				sfx.play("pickup", 0.7)
		"windup":
			sfx.play("windup_" + String(ev["kind"]), _volume_of(ev["id"]))
		"charge_windup", "slam_windup":
			sfx.play("windup_titan", _volume_of(ev["id"]))
		"rush":
			sfx.play("windup_brute", _volume_of(ev["id"]))
		"slam", "crash":
			sfx.play("slam", _volume_of(ev["id"]))
			var actor: CreatureView = sprites.get(ev["id"])
			var at: Vector2 = ev["at"]
			if actor != null:
				actor.strike(sim.time)
			if ev["type"] == "slam" and actor != null and actor.kind == "titan":
				for contact in actor.hostile.slam_contacts():
					_burst(sim.level.on_floor(Vector2(contact.x,contact.z),0.08), DANGER, 8, 0.073, 2.5)
			else:
				_burst(sim.level.on_floor(at,0.14), DANGER, 16, 0.073, 2.5)
		"charge":
			sfx.play("charge", _volume_of(ev["id"]))
			if sprites.has(ev["id"]):
				sprites[ev["id"]].strike(sim.time)
		"spit", "strike":
			if sprites.has(ev["id"]):
				sprites[ev["id"]].strike(sim.time)
			if ev["type"] == "spit":
				sfx.play("spit", _volume_of(ev["id"]))
				var launch: Dictionary = ev["projectile"]
				_burst(SpitView.point(launch,sim.level), SpitView.color_for(launch), 5, 0.038, 1.2)
			elif ev.get("kind") == "shardwing":
				sfx.play("wing_dive", _volume_of(ev.id))
		"splat":
			sfx.play("splat", 0.4)
			var impact: Dictionary = ev["projectile"]
			var color := SpitView.color_for(impact)
			_burst(SpitView.point(impact,sim.level), color, 10, 0.048, 2.0)
		"dash":
			sfx.play("dash", 0.65)
		"airburst":
			_burst(ev.at, SHOT_COLOR, 13, 0.065, 2.55)
			sfx.play("shield_break", 0.60, 1.36)
			main.say("Spit intercepted", SHOT_COLOR)
		"counter_ready":
			sfx.play("armory_latch", 0.7, 1.3)
		"counter_hit":
			_burst(ev.at, UI.GOOD, 18, 0.09, 3.2)
			sfx.play("shield_break", 0.65, 1.25)
		"dodged":
			sfx.play("empty", 0.7)
		"arc":
			_chain_arc(ev["from"], ev["to"])
			_burst(ev["to"], SHOT_COLOR, 7, 0.04, 1.6)
		"shield_break":
			sfx.play("crit", 0.7)
			_burst(sim.level.on_floor(ev["at"], ev.height), Color("#8fd3ff"), 12, 0.05, 2.2)


func _sync_warning(e: Dictionary) -> void:
	var id: int = e["id"]
	var charge: bool = e["charge_state"] == "aim"
	var slam: bool = e["slamming"]
	if not charge and not slam:
		if warnings.has(id):
			warnings[id].queue_free()
			warnings.erase(id)
		return
	var at: Vector2 = e["pos"]
	if not warnings.has(id):
		if slam:
			warnings[id] = Terrain.ground_light(at, float(e["slam"]["radius"]) + 0.3, DANGER, true,sim.level)
		else:
			warnings[id] = _charge_lane()
		world.add_child(warnings[id])
	var warning: MeshInstance3D = warnings[id]
	var mat := warning.mesh.material as ShaderMaterial
	if slam:
		var fill := 1.0 - float(e["windup"]) / float(e["slam"]["windup"])
		mat.set_shader_parameter("tint", Color(DANGER, lerpf(0.26, 0.88, fill)))
		return
	var dir: Vector2 = e["charge_dir"]
	var length := sim.charge_distance(e)
	var width := (float(e["radius"]) + float(sim.cfg["player"]["radius"])) * 2.0
	var mid := at + dir * length * 0.5
	warning.position = sim.level.on_floor(mid,0.033)
	warning.rotation.y = -dir.angle()
	warning.scale = Vector3(maxf(0.001, length), 1, width)
	mat.set_shader_parameter("locked", e["charge_time"] <= float(e["charge"]["lock"]))
	mat.set_shader_parameter("progress", 1.0 - float(e["charge_time"]) / float(e["charge"]["windup"]))


func _charge_lane() -> MeshInstance3D:
	var mark := MeshInstance3D.new()
	var mesh := PlaneMesh.new()
	mesh.size = Vector2.ONE
	mesh.subdivide_width = 20
	mesh.subdivide_depth = 3
	var material := ShaderMaterial.new()
	material.shader = preload("res://assets/art/scavenge/charge-lane.gdshader")
	material.set_shader_parameter("grade",sim.level.grade_parameters())
	mesh.material = material
	mark.mesh = mesh
	return mark


func _volume_of(id) -> float:
	for e in sim.enemies:
		if e["id"] == id:
			return clampf(1.2 - sim.pos.distance_to(e["pos"]) / 14.0, 0.15, 1.0)
	return 0.5


func _dying(ev: Dictionary) -> void:
	if not sprites.has(ev["id"]):
		return
	var actor: CreatureView = sprites[ev["id"]]
	sprites.erase(ev["id"])
	if actor.wing != null:
		actor.rig.position.y = ev.altitude
	actor.begin_fall(ev["pos"], camera.global_position, ev["id"])
	var duration: float = CreatureView.FALL_TIME[actor.kind]
	effects.append({"node": actor, "life": duration, "total": duration, "defeated": true})


func _keep_wreck(actor: CreatureView) -> void:
	wrecks.append(actor)
	if wrecks.size() <= MAX_WRECKS:
		return
	for old in wrecks:
		if camera.global_basis.z.dot(old.global_position - camera.global_position) > float(sim.cfg["kinds"][old.kind]["height"]) + 1.0:
			wrecks.erase(old)
			old.queue_free()
			return
	var oldest := wrecks.pop_front() as CreatureView
	effects.append({"node": oldest, "life": 0.6, "total": 0.6, "retiring": true})


func _down(code: int) -> bool:
	return bool(keys.get(code, false))


func _project(point: Vector3) -> Vector2:
	return camera.unproject_position(point) * SCREEN_SIZE / world_view.get_visible_rect().size


func _showing_pilot() -> bool:
	return pilot != null and pilot.visible


func _present_camera(dt: float) -> void:
	shoulder.frame(camera, sim, dt)
	pilot.show()
	pilot.pose(sim, dt, step_phase, sway, shoulder.focus, shoulder.reach, camera)


func _partner_actor(member: Dictionary, at: Vector2) -> WildView:
	var actor := WildView.new(Game.model(member.model), at, sim.level, true)
	actor.skin.set_shader_parameter("equipped_partner", true)
	actor.skin.set_shader_parameter("shoulder_view", true)
	world.add_child(actor)
	return actor


func _sync_world(dt: float) -> void:
	grove.brush(sim.pos, Vector2.ZERO)
	if impact_until >= 0.0:
		impact_light.light_energy = 2.35 * smoothstep(0.0, 0.12, impact_until - sim.time)
		if sim.time >= impact_until:
			impact_until = -1.0
	if arc_bolt != null and arc_bolt.visible and sim.time >= arc_until:
		arc_bolt.visible = false
	_present_camera(dt)
	var frustum: Array[Plane] = []
	var time := sim.time
	var observer := sim.pos
	dive_warnings.clear()
	var warned := not warnings.is_empty()
	for e in sim.enemies:
		var id: int = e["id"]
		var actor: CreatureView = sprites.get(id)
		if actor == null:
			_enemy_sprite(e)
			actor = sprites[id]
		var awake: bool = e["awake"]
		if not awake and actor.last_time >= 0.0:
			# The whole course is one field. Don't animate or cast shadows
			# for distant packs while fighting in the foreground.
			actor.visible = observer.distance_squared_to(e.pos) < 64.0 * 64.0
			if not actor.visible:
				continue
		elif awake and not actor.visible:
			actor.show()
		# A sleeping flier still beats its wings.
		if not awake and actor.wing == null and actor.last_time >= 0.0 and actor.shield_until < 0.0:
			actor.last_time = time
		else:
			if frustum.is_empty():
				frustum = camera.get_frustum()
			actor.update_pose(e, time, observer, e["strike_delay"], frustum)
			if actor.wing != null and e.windup > 0.0 and not camera.is_position_in_frustum(actor.rig.global_position):
				var bearing := angle_difference(sim.yaw, observer.angle_to_point(e.pos))
				dive_warnings.append(Vector2.UP.rotated(bearing))
		# Only a hostile that has stirred winds up a slam or a charge.
		if (awake and (e["slamming"] or e["charge_state"] == "aim")) or (warned and warnings.has(id)):
			_sync_warning(e)
	# Every hostile has a view now. One left without its hostile makes the views outnumber
	# the hostiles, and a warning can only be left over if one was showing, so most frames
	# skip the roll call.
	if warned or sprites.size() != sim.enemies.size():
		var alive := {}
		for e in sim.enemies:
			alive[e["id"]] = true
		for id in warnings.keys():
			if not alive.has(id):
				warnings[id].queue_free()
				warnings.erase(id)
		for id in sprites.keys():
			if not alive.has(id):
				sprites[id].queue_free()
				sprites.erase(id)
	_sync_falling_cells()
	for projectile in sim.projectiles:
		var id: int = projectile["id"]
		var view: SpitView = spit_nodes.get(id)
		if view == null:
			view = SpitView.new(projectile,sim.level)
			world.add_child(view)
			spit_nodes[id] = view
		view.pose(projectile, time)
	# Every slug in flight has a view now, so a spent one makes the views outnumber the slugs.
	if spit_nodes.size() != sim.projectiles.size():
		var flying := {}
		for projectile in sim.projectiles:
			flying[projectile["id"]] = true
		for id in spit_nodes.keys():
			if not flying.has(id):
				spit_nodes[id].queue_free()
				spit_nodes.erase(id)
	for fx in effects.duplicate():
		fx["life"] -= dt
		if fx.get("defeated", false):
			var actor: CreatureView = fx["node"]
			var progress := 1.0 - clampf(float(fx["life"]) / float(fx["total"]), 0.0, 1.0)
			actor.fall(progress)
			if progress >= CreatureView.IMPACT_PHASE and not fx.has("landed"):
				fx["landed"] = true
				var heavy := actor.kind in ["brute", "titan"]
				var distance := actor.global_position.distance_to(camera.global_position)
				sfx.play("chassis_land", (0.85 if heavy else 0.32) / (1.0 + distance * 0.12))
				_burst(actor.global_position + actor.global_basis.y * 0.08, Color("#ae927c"),
					10 if heavy else 5, 0.055 if heavy else 0.028, 1.4 if heavy else 0.9)
			if progress >= 1.0:
				_keep_wreck(actor)
				effects.erase(fx)
			continue
		if fx.node is BloomView:
			fx.node.unfurl(BloomView.DURATION - fx.life)
		if fx.get("retiring", false):
			fx["node"].scale = Vector3.ONE * maxf(0.001, smoothstep(0.0, 0.6, fx["life"]))
		if fx["life"] <= 0.0:
			if fx.node is CPUParticles3D and idle_sparks.size() < 16:
				fx.node.hide()
				idle_sparks.append(fx.node)
			else:
				fx.node.queue_free()
			effects.erase(fx)


## The stage forwards gameplay input here while it owns the pointer lock.
func _input(event: InputEvent) -> void:
	if not started or sim.state != "playing":
		return
	if event is InputEventKey:
		var code: int = event.physical_keycode if event.physical_keycode != 0 else event.keycode
		keys[code] = event.pressed
		if event.pressed and not event.echo and code == KEY_SPACE:
			dash_queued = true
		get_viewport().set_input_as_handled()
	elif event is InputEventMouseMotion:
		if free_look or Input.mouse_mode == Input.MOUSE_MODE_CAPTURED:
			# Match cursor travel to the actual lens through the entire zoom.
			var speed := tan(deg_to_rad(camera.fov * 0.5)) / tan(deg_to_rad(BASE_FOV * 0.5))
			var motion: Vector2 = event.screen_relative.limit_length(160.0) * MOUSE_TURN * speed
			sim.look(motion.x, -motion.y)
		get_viewport().set_input_as_handled()
	elif event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_RIGHT:
		keys[MOUSE_BUTTON_RIGHT] = event.pressed
		get_viewport().set_input_as_handled()
	elif event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT:
		if event.pressed:
			# Press and release can arrive together on a slow frame.
			attack_queued = true
			if not free_look and Input.mouse_mode != Input.MOUSE_MODE_CAPTURED:
				Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
		keys[KEY_MOUSE_FIRE] = event.pressed
		get_viewport().set_input_as_handled()


func _exit_tree() -> void:
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
