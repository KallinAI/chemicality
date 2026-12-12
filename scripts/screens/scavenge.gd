extends Control
## Scavenge run: the survivor on foot, in first person. The rules live in scripts/scavenge/sim.gd;
## this screen presents the canyon, animated creatures, weapon and HUD. The camera and its
## crosshair use the same sight ray as the simulation. Cells and rescued creatures are banked
## when the run ends.

const Perf = preload("res://scripts/performance.gd")
const UI = preload("res://scripts/ui.gd")
const Visuals = preload("res://scripts/visuals.gd")
const Sim = preload("res://scripts/scavenge/sim.gd")
const Sfx = preload("res://scripts/scavenge/sfx.gd")
const WildView = preload("res://scripts/scavenge/wild_view.gd")
const Terrain = preload("res://scripts/scavenge/terrain.gd")
const RidgeView = preload("res://scripts/scavenge/ridge_view.gd")
const CreatureView = preload("res://scripts/scavenge/creature_view.gd")
const SpitView = preload("res://scripts/scavenge/spit_view.gd")
const CompanionReveal = preload("res://scripts/screens/companion_reveal.gd")

const FieldLighting = preload("res://scripts/scavenge/field_lighting.gd")
const REACTOR_CELL = preload("res://assets/art/scavenge/field/reactor-cell.glb")
const WEAPON_PRESS = preload("res://assets/art/scavenge/field/weapon-press.glb")
const RESCUE_COLOR := Color("#a8f6d1")
const Armory = preload("res://scripts/scavenge/field_armory.gd")
const FieldPreparation = preload("res://scripts/scavenge/field_preparation.gd")
const WildPacks = preload("res://scripts/scavenge/wild_packs.gd")
const RoundsView = preload("res://scripts/scavenge/rounds_view.gd")
const WeaponArt = preload("res://scripts/scavenge/weapon_art.gd")
const SCREEN_SIZE := Vector2(640, 360)
const CROSSHAIR := SCREEN_SIZE * 0.5
const SHOT_COLOR := Color("#8ff5ff")
const RECOIL_TIME := 0.17
const MOUSE_TURN := 0.0020
const STEP_LENGTH := 1.30
const DANGER := Color("#ff9b65")
const BASE_FOV := 72.0
## A dash widens the view a touch, for a sense of speed.
const DASH_FOV := 7.0
## Burning puddles (corrosive regions) on the ground.
const ACID := Color("#b7f25a")
const MAX_SIM_STEP := 0.05
const MAX_FRAME_TIME := 0.10
## The mouse button counts as a held key for firing.
const KEY_MOUSE_FIRE := -1

var main
var params := {}
## Settings sets this while it's open (main.open_settings).
var paused := false

var sim: Sim
var run_seed: int
var weapon_model: Dictionary
var shot_color: Color
var aim_zoom := 0.0
var scope_shade: Array[PackedVector2Array] = []
var rotor_phase := 0.0
var round_views: Array[RoundsView] = []
var relay_rings: Array[MeshInstance3D] = []
var sfx: Sfx
var region := ""
var region_col := Color.WHITE
var camera: Camera3D
var frame_window := 0.0
var sampled_frames := 0
var slow_frames := 0
var fast_frames := 0
var recovery_time := 0.0
var resolution_limit := 1.0
var field_environment: Environment
var muzzle_light: OmniLight3D
var world_view: SubViewport
var world: Node3D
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
# Settled chassis are scenery. Only the newest few need to remain on the map.
const MAX_WRECKS := 6
var wrecks: Array[CreatureView] = []
var hud: Control
var effects_layer: Control
var minimap: Control
var minimap_tiles: Control
var minimap_cell := Vector2i(-1, -1)
var route_field := PackedInt32Array()
var route_end := Vector2i(-1, -1)
var route_revision := -1
var map_trail := PackedVector2Array()
var pad_label: Label
var upgrade_panel: Panel
var upgrade_title: Label
var upgrade_detail: Label
var upgrade_until := 0.0
var gun: Control
var overlay: Control
var field_radio: Label
var radio_until := 0.0
var operation_notice_until := 0.0
var toast: Label
var toast_time := 0.0
var cells_label: Label
var hp_label: Label
var displayed_hp := -1.0
var objective: Label
var uplink_bar: Control
var uplink_pct: Label
var uplink_value := -1
var uplink_paused := false
var exposure_gauge: Control
var exposure_status: Label
var exposure_level := -1
var beacon_label: Label
var vitals_bar: Control
var keys := {}
## The mouse is captured for aiming; losing it (Esc in the browser) pauses the run.
var locked := false
var started := false
var banked := false
var step_phase := 0.0
var strafe_lean := 0.0
var sway := 0.0
var vent := 0.0
var warnings := {}
var dash_queued := false
var dash_pulse_until := -1.0
## Ground markings for region hazards (bursting bodies, puddles) by id, and the extraction zone.
var hazard_marks := {}
var hold_ring: MeshInstance3D
var arc_bolt: MeshInstance3D
var arc_until := 0.0
var flash := 0.0
var recoil := 0.0
var shot_at := Vector3.ZERO
var shot_rank := 0
var marker := 0.0
var marker_kill := false
var marker_crit := false
## The last hit landed on a shield (shielded regions), drawn in the shield color.
var marker_shield := false
var guardian_seen := false
var wild_actor: WildView
const PARTNER_COLOR := Color("#60f3d0")
const PARTNER_TRACER_TIME := 0.22
var companion_actor: WildView
var companion_tracer: MeshInstance3D
var companion_pulse: MeshInstance3D
var companion_status: Label
var companion_shot_at := -10.0
var companion_report_until := -1.0
var wild_packs: WildPacks
## Counts armory choices, so a model that arrives late cannot replace a newer choice.
var companion_choice := 0
const FieldworkView = preload("res://scripts/scavenge/fieldwork_view.gd")
var station_view: FieldworkView
var ridge: RidgeView
var beacon_dish: Node3D
var beacon_signal: ShaderMaterial
var solid_bounds: Dictionary[MeshInstance3D, AABB] = {}
var solid_meshes: Dictionary[MeshInstance3D, TriangleMesh] = {}
var terrain_faces: Array[TriangleMesh] = []
var terrain_bounds: Array[AABB] = []
var wild_ring: MeshInstance3D
var wild_glow: Color
var startled_until := 0.0
var settled_at := -10.0
var beacon_ring: MeshInstance3D
var seen := PackedByteArray()
static var _burst_mesh: BoxMesh
static var _web_combat_warmed := false
static var _web_shield_warmed := false
static var _web_wild_warmed := false


func _ready() -> void:
	region = String(params.get("region", Game.scavenge_region()))
	var reg := Game.region(region)
	var tid := String(reg.get("type", ""))
	region_col = Game.type_color(tid) if tid != "" else UI.ACCENT
	run_seed = int(params.get("seed", Time.get_ticks_usec() % 2147483647))
	var wild := String(params.get("wild", Game.roll_sighting(region, run_seed)))
	var camp_rescue := bool(params.get("ridge_mission", false)) and Game.ridge_waiting(region)
	var order_id := region + "2" if camp_rescue else String(params.get("field_mission", ""))
	var order := Game.field_mission(order_id)
	if not order.is_empty():
		var available: bool = camp_rescue or Game.save.get("field_missions", {}).has(order_id) or Game.field_mission_available(Game.stage_by_id(order_id))
		if order["region"] != region or not available:
			order = {}
	var place_pod: bool = (Game.ridge_waiting(region) and order.is_empty()) or order.get("goal") == "surveyor"
	var discover_rescue: bool = place_pod and order.is_empty() and Game.field_mission_available(Game.stage_by_id(region + "2"))
	if discover_rescue:
		order_id = region + "2"
		order = Game.field_mission(order_id)
	var sim_started := Time.get_ticks_usec()
	Perf.mark("scavenge.simulation")
	sim = Sim.new(Game.scavenge, run_seed, tid, Game.region_tier(region), wild, place_pod, order, discover_rescue)
	Perf.elapsed("scavenge.simulation_ready", sim_started)
	sim.mission_id = order_id if not order.is_empty() else ""
	weapon_model = WeaponArt.MODELS[sim.weapon["id"]]
	shot_color = Color(sim.weapon["color"])
	seen.resize(sim.level.size * sim.level.size)
	var armory := _intro()
	sfx = Sfx.new()
	add_child(sfx)
	armory.sound.connect(sfx.play)
	preparation = FieldPreparation.new()
	preparation.prioritize_animation = armory.wheel.is_processing()
	armory.wheel.settled.connect(func(): preparation.prioritize_animation = false, CONNECT_ONE_SHOT)
	add_child(preparation)
	preparation.progress.connect(armory.field_status.set_text)
	preparation.progress.connect(func(message: String): Perf.mark("scavenge.preparation", {"step": message}))
	wild_packs = WildPacks.new()
	add_child(wild_packs)
	# The browser build fetches these two models. Asked for now, they arrive while the canyon is surveyed.
	if not sim.wild.is_empty():
		wild_packs.fetch(WildView.family_of(Game.model(String(sim.wild["model"]))))
	var partner: Dictionary = Game.machine_by_id(armory.companions.get_selected_id())
	if not partner.is_empty():
		wild_packs.fetch(WildView.family_of(Game.model(partner["model"])))
	_prepare_field(tid, armory)


func _prepare_field(tid: String, armory: Armory) -> void:
	# Let the armory paint, then survey the canyon in small CPU slices during the draw.
	if not await preparation.next_frame():
		return
	var builder := Terrain.new()
	await builder.survey_canyon(sim.level, tid, preparation)
	if preparation.cancelled:
		return
	while armory.wheel.is_processing():
		if not await preparation.next_frame():
			return
	# Present the issued weapon before mesh uploads and WebGL shader links,
	# which can block a browser frame even when the surrounding work is sliced.
	if not await preparation.next_frame():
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
	_beacon()
	_weapon_relays()
	if not sim.wild.is_empty():
		await _wild_node()
		if preparation.cancelled:
			return
	# The field builder can work on the next terrain slice between shader draws.
	if prepare_web_draws:
		_warm_web_combat()
	if not await preparation.checkpoint():
		return
	var terrain := Node3D.new()
	world.add_child(terrain)
	await builder.populate(terrain, sim.level, tid, run_seed, preparation)
	if preparation.cancelled:
		return
	preparation.progress.emit("Mapping cover…")
	terrain_faces = preparation.terrain_faces
	terrain_bounds = preparation.terrain_bounds
	if Game.cores() > 0:
		ridge = RidgeView.new()
		world.add_child(ridge)
		ridge.build(sim, terrain.get_node("GroundedLander"), Game.save.get("survivor_home", false) and not sim.rescue_mission)
		if ridge.pod != null:
			for piece: MeshInstance3D in ridge.pod.find_children("*", "MeshInstance3D", true, false):
				_trace_mesh(piece)
	for group in ["GroundedLander", "Outcrops"]:
		for piece: MeshInstance3D in terrain.get_node(group).find_children("*","MeshInstance3D",true,false):
			if ridge != null and piece == ridge.home_light:
				continue
			if not await preparation.checkpoint():
				return
			_trace_mesh(piece)
	sim.static_impact = _trace_static
	preparation.progress.emit("Preparing field equipment…")
	for p in sim.pickups:
		if not await preparation.checkpoint():
			return
		_pickup_node(p)
	if sim.weapon.has("round_speed"):
		var offset := (_weapon_pose().origin - CROSSHAIR) * Vector2(1, -1) / CROSSHAIR.y
		offset *= 0.56 * tan(deg_to_rad(BASE_FOV) * 0.5)
		var ammo := sim.weapon
		for rank in 1 + ammo["upgrades"].size():
			if not await preparation.checkpoint():
				return
			if rank > 0:
				ammo = ammo.merged(ammo["upgrades"][rank - 1]["stats"], true)
			var max_flight := float(ammo["range"]) / float(ammo["round_speed"])
			var count := 5 if ammo.has("spark_share") else (3 if ammo.has("spread_degrees") else 1)
			var capacity := (ceili(max_flight / float(ammo["cooldown"])) + 2) * count
			var view := RoundsView.new(ammo["id"], offset, capacity, rank)
			round_views.append(view)
			world.add_child(view)
	_prepare_companion(armory)
	armory.companions.item_selected.connect(func(_index: int): _prepare_companion(armory))
	# The browser build may still be fetching the companion's model.
	while not armory.companion_ready:
		if not await preparation.next_frame():
			return
	Perf.mark("scavenge.hud")
	_build_hud()
	hud.hide()
	if preparing_optics:
		preparation.progress.emit("Preparing field optics…")
		while preparing_optics:
			if not await preparation.next_frame():
				return
	preparation.progress.emit("Opening the field…")
	_sync_world(0.0)
	if prepare_web_draws:
		await _warm_web_field()
		if preparation.cancelled:
			return
	world_view.size = play_size
	world_view.get_parent().show()
	_set_world_rendering(false)
	if not await preparation.draw_view():
		return
	Perf.mark("scavenge.deploy_ready")
	armory.finish_preparation()
	preparation.queue_free()
	preparation = null


# --- 3D world -----------------------------------------------------------------

func _build_world_view(tid: String) -> Vector2i:
	var container := SubViewportContainer.new()
	# Sample the 3D view finely enough to resolve shale edges and narrow foliage
	# beside the full-resolution HUD. Gameplay coordinates stay in logical pixels.
	var drawable := Vector2(get_window().size) / SCREEN_SIZE
	resolution_limit = clampf(minf(drawable.x,drawable.y), 1.0, 3.0)
	var render_scale := minf(resolution_limit, 2.0)
	var render_size := Vector2i(SCREEN_SIZE * render_scale)
	container.stretch = false
	container.scale = SCREEN_SIZE / Vector2(render_size)
	container.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	container.mouse_filter = Control.MOUSE_FILTER_IGNORE
	container.hide()
	add_child(UI.place(container, 0, 0, render_size.x, render_size.y))
	move_child(container, 0)
	world_view = SubViewport.new()
	# Only shader preparation draws here until the first playable view is ready.
	world_view.size = Vector2i(160, 90)
	world_view.msaa_3d = Viewport.MSAA_2X
	world_view.canvas_item_default_texture_filter = Viewport.DEFAULT_CANVAS_ITEM_TEXTURE_FILTER_NEAREST
	container.add_child(world_view)
	world_view.render_target_update_mode = SubViewport.UPDATE_DISABLED
	world = Node3D.new()
	world_view.add_child(world)
	field_environment = FieldLighting.build(world, maxi(0, Visuals.ORDER.find(tid)), sim.forward())
	field_environment.ssao_enabled = render_scale >= 1.5
	camera = Camera3D.new()
	camera.fov = BASE_FOV
	camera.near = 0.05
	camera.far = 134.0
	world.add_child(camera)
	muzzle_light = OmniLight3D.new()
	muzzle_light.light_color = shot_color
	muzzle_light.omni_range = 4.5
	muzzle_light.light_energy = 0.0
	muzzle_light.shadow_enabled = false
	muzzle_light.position = Vector3(0.25, -0.2, -0.65)
	camera.add_child(muzzle_light)
	_aim_camera()
	return render_size


func _trace_mesh(piece: MeshInstance3D) -> void:
	solid_meshes[piece] = piece.mesh.generate_triangle_mesh()
	# Both relay dishes turn during play. Trace their current transforms directly.
	for moving: Node3D in [beacon_dish, ridge.dish if ridge != null else null]:
		if moving != null and (piece == moving or moving.is_ancestor_of(piece)):
			return
	solid_bounds[piece] = (piece.global_transform * piece.get_aabb()).grow(0.002)


func _trace_static(origin: Vector3, direction: Vector3, limit: float) -> float:
	var nearest := limit
	var end := origin + direction * nearest
	for sector_index in terrain_faces.size():
		if not terrain_bounds[sector_index].intersects_segment(origin, end):
			continue
		var hit := terrain_faces[sector_index].intersect_segment(origin, end)
		if not hit.is_empty():
			end = hit["position"]
			nearest = origin.distance_to(end)
	for piece: MeshInstance3D in solid_meshes:
		if solid_bounds.has(piece) and not solid_bounds[piece].intersects_segment(origin, end):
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
## rigs, with the small briefing render target, before restoring the spawn view.
func _warm_web_combat() -> void:
	var warm_shield := sim.rule_is("shielded") and not _web_shield_warmed
	var warm_wild := wild_actor != null and not _web_wild_warmed
	if _web_combat_warmed and not warm_shield and not warm_wild:
		return
	preparing_optics = true
	muzzle_light.light_energy = 1.8
	var samples := Node3D.new()
	samples.position.y = 256.0
	world.add_child(samples)
	camera.position = samples.position + Vector3(0.0, 1.20, 4.2)
	camera.look_at(samples.position + Vector3.UP * 0.92)
	var roster: Dictionary[String, CreatureView] = {}
	for actor: CreatureView in sprites.values():
		roster[actor.kind] = actor
	var kinds := ["crawler", "skitter", "brute", "titan"] if not _web_combat_warmed else []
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
		var pieces: Array[GeometryInstance3D] = []
		for node in actor.find_children("*", "GeometryInstance3D", true, false):
			if node.is_visible_in_tree():
				pieces.append(node)
				node.hide()
		for piece: GeometryInstance3D in pieces:
			piece.show()
			Perf.mark("scavenge.warm_hostile", {"kind": kind, "part": String(piece.name)})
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
	if warm_wild:
		var origin := wild_actor.position
		wild_actor.position = samples.position
		if not await preparation.draw_view():
			return
		wild_actor.position = origin
		_web_wild_warmed = true
	elif not _web_combat_warmed:
		if not await preparation.draw_view():
			return
	_web_combat_warmed = true
	muzzle_light.light_energy = 0.0
	samples.queue_free()
	_aim_camera()
	preparing_optics = false


## The combat rehearsal precedes terrain and mission construction. Draw the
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
	_aim_camera()
	var spawn_basis := camera.basis
	var eye_height := sim.eye_position().y - sim.level.floor_height(sim.pos)
	# The exit has surfaces and light combinations occluded from the arrival corridor.
	for at: Vector3 in [camera.position, sim.level.on_floor(sim.exit_pos(), eye_height)]:
		camera.position = at
		for side in 4:
			camera.basis = Basis(Vector3.UP, side * PI * 0.5) * spawn_basis
			muzzle_light.light_energy = 1.8
			if not await preparation.draw_view():
				return
	muzzle_light.light_energy = 0.0
	_aim_camera()
	# A MultiMesh with zero visible instances never submits its instanced shader.
	# Use the issued rounds' real buffers, then leave the simulation's pool empty.
	for i in round_views.size():
		var view := round_views[i]
		var at := Vector3((i - 1) * 0.5, 0.0, -2.0)
		view.multimesh.set_instance_transform(0, camera.transform * Transform3D(Basis.IDENTITY, at))
		view.multimesh.visible_instance_count = 1
	if not round_views.is_empty():
		if not await preparation.draw_view():
			return
		for view in round_views:
			view.multimesh.visible_instance_count = 0
			view.multimesh.set_instance_transform(0, Transform3D.IDENTITY)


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
	Perf.mark("scavenge.warm_effect", {"effect": "particles"})
	samples.add_child(_spark_burst(Vector3(0.6, 0.7, 1.5), SHOT_COLOR, 3, 0.06, 1.0))
	if not await preparation.draw_view():
		return
	Perf.mark("scavenge.warm_effect", {"effect": "charge_lane"})
	samples.add_child(_charge_lane())
	if not await preparation.draw_view():
		return
	# A corridor can hide these shaders until the first turn. Give each a
	# visible surface in the prewarm even on a run without a field companion.
	var skin := ShaderMaterial.new()
	skin.shader = WildView.SKIN
	var sculpt_skin := ShaderMaterial.new()
	sculpt_skin.shader = preload("res://assets/art/scavenge/field-creature.gdshader")
	var materials := [skin, sculpt_skin, beacon_signal]
	for i in materials.size():
		Perf.mark("scavenge.warm_effect", {"effect": ["wild_skin", "sculpt_skin", "beacon"][i]})
		var sample := MeshInstance3D.new()
		sample.mesh = BoxMesh.new()
		sample.material_override = materials[i]
		sample.position = Vector3((i - 1) * 1.1, 1.3, 1.0)
		samples.add_child(sample)
		if not await preparation.draw_view():
			return


## Submit each material family before the full-field draw, so unrelated first-use
## shader variants cannot all compile in that one rendering frame.
func _warm_field_materials() -> void:
	preparation.progress.emit("Preparing field surfaces…")
	var samples := Node3D.new()
	samples.position.y = 256.0
	world.add_child(samples)
	camera.position = samples.position + Vector3(0.0, 1.2, 4.2)
	camera.look_at(samples.position + Vector3.UP * 0.92)
	muzzle_light.light_energy = 1.8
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
			if not warmed.has(key):
				warmed[key] = true
				surfaces.append({"mesh": mesh, "material": material, "instanced": instanced})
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
		for energy: float in [0.0, 1.8]:
			muzzle_light.light_energy = energy
			Perf.mark("scavenge.warm_surface", {"material": label, "name": material.resource_name,
				"variant": _material_variant(material).hash(), "instanced": surface.instanced, "muzzle": energy > 0.0})
			if not await preparation.draw_view():
				return
		sample.hide()
	samples.queue_free()
	muzzle_light.light_energy = 0.0
	_aim_camera()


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


## The physical relay, its transmission, and the landing circle share one extraction point.
func _beacon() -> void:
	var at: Vector2 = sim.exit_pos()
	var relay := Terrain.instrument(Terrain.RELAY)
	beacon_dish = relay.find_child("Dish", true, false)
	relay.position = sim.level.on_floor(at)
	relay.basis = sim.level.floor_basis(at)
	world.add_child(relay)
	for piece: MeshInstance3D in relay.find_children("*","MeshInstance3D",true,false):
		_trace_mesh(piece)
	var beam := MeshInstance3D.new()
	var column := CylinderMesh.new()
	column.radial_segments = 32
	column.top_radius = 0.28
	column.bottom_radius = 0.11
	column.height = 8.0
	column.cap_top = false
	column.cap_bottom = false
	beacon_signal = ShaderMaterial.new()
	beacon_signal.shader = preload("res://assets/art/scavenge/relay-signal.gdshader")
	column.material = beacon_signal
	beam.mesh = column
	beam.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	beam.position = sim.level.on_floor(at,5.87)
	world.add_child(beam)
	beacon_ring = Terrain.ground_light(at, float(Game.scavenge["extract_radius"]), Color(SHOT_COLOR, 0.7), true,sim.level)
	world.add_child(beacon_ring)


func _weapon_relays() -> void:
	for i in sim.relays.size():
		var at := sim.relays[i]
		var press := Terrain.instrument(WEAPON_PRESS)
		if i == 0:
			press.find_child("SecondChevron", true, false).hide()
			press.find_child("Chevron", true, false).position.y += 0.09
		press.position = sim.level.on_floor(at)
		var approach := at.direction_to(sim.start_pos() if i == 0 else sim.relays[0])
		press.basis = sim.level.floor_basis(at) * Basis(Vector3.UP, atan2(approach.x, approach.y))
		world.add_child(press)
		var ring := Terrain.ground_light(at, float(sim.cfg["relays"]["radius"]), UI.WARN, true, sim.level)
		world.add_child(ring)
		relay_rings.append(ring)
	_refresh_relays()


func _refresh_relays() -> void:
	minimap_cell = Vector2i(-1, -1)
	map_trail.clear()
	var active := sim.active_relay()
	for i in relay_rings.size():
		var lit := i == active
		var mat := relay_rings[i].mesh.material as ShaderMaterial
		mat.set_shader_parameter("tint", UI.WARN if lit else Color(UI.DIM, 0.35))


## The browser build fetches the creature's model first. If it cannot be had, the run goes on
## without a wild creature.
func _wild_node() -> void:
	var model := Game.model(String(sim.wild["model"]))
	var family := WildView.family_of(model)
	wild_packs.fetch(family)
	while wild_packs.fetching(family):
		if not await preparation.next_frame():
			return
	if not WildPacks.has(family):
		sim.wild = {}
		return
	var at: Vector2 = sim.wild["pos"]
	wild_actor = WildView.new(model, at, sim.level)
	world.add_child(wild_actor)
	wild_glow = Game.rarity_color(String(model["rarity"]))
	wild_ring = Terrain.ground_light(at, float(Game.scavenge["discovery"]["calm_radius"]), Color(wild_glow, 0.40), true,sim.level)
	world.add_child(wild_ring)


func _sync_wild(dt: float) -> void:
	var at: Vector2 = sim.wild["pos"]
	var startled := clampf((startled_until - sim.time) * 2.2, 0.0, 1.0)
	var greeting := clampf((settled_at + 0.65 - sim.time) / 0.65, 0.0, 1.0)
	# The ring lies under the animal, so it moves only when the animal does.
	var moved := wild_actor.first or at != wild_actor.last_pos
	wild_actor.pose(at, sim.pos, sim.time, dt, startled, greeting, sim.wild["calmed"])
	if moved:
		wild_ring.position = sim.level.on_floor(at,0.015)
	if sim.wild["calmed"]:
		var bond := clampf((sim.time - settled_at) / 0.85, 0.0, 1.0)
		wild_ring.visible = bond < 1.0
		if wild_ring.visible:
			var radius := lerpf(0.72, 1.7, ease(bond, 0.48))
			wild_ring.scale = Vector3(radius, 1, radius)
			var light := wild_ring.mesh.material as ShaderMaterial
			light.set_shader_parameter("tint", Color(wild_glow.lightened(0.3), 0.95 * (1.0 - bond)))


## The wild creature as the HUD names it: by name once met or calmed, else by rarity.
func _wild_name() -> String:
	var id := String(sim.wild["model"])
	return Game.model_name(id) if Game.has_met(id) or sim.wild["calmed"] else "an unknown %s creature" % String(Game.model(id)["rarity"])


## A short spray at a weapon or chassis impact.
func _burst(at: Vector3, col: Color, amount: int, size: float, speed: float) -> void:
	var particles := _spark_burst(at, col, amount, size, speed)
	world.add_child(particles)
	effects.append({"node": particles, "life": 0.6, "total": 0.6})


func _round_impact(at: Vector3, rock: bool, crit: bool) -> void:
	match sim.weapon["id"]:
		"ferrite":
			_burst(at, Color("#d5d5bd") if rock else Color("#ffdb85"), 9, 0.027, 3.7)
		"neon":
			_burst(at, Color("#ff9bd6"), 8, 0.046, 2.0)
		"cinder":
			_burst(at, Color("#ffa55c"), 4, 0.043, 2.6)
		_:
			var col := Color("#d5bc9c") if rock else (UI.WARN if crit else shot_color)
			_burst(at, col, 11 if crit else 5, 0.034, 1.45)


func _spark_burst(at: Vector3, col: Color, amount: int, size: float, speed: float) -> CPUParticles3D:
	if _burst_mesh == null:
		_burst_mesh = BoxMesh.new()
		_burst_mesh.size = Vector3.ONE
		var material := _unshaded(Color.WHITE)
		material.vertex_color_use_as_albedo = true
		_burst_mesh.material = material
	var p := CPUParticles3D.new()
	p.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	p.one_shot = true
	p.emitting = true
	p.amount = amount
	p.lifetime = 0.45
	p.explosiveness = 1.0
	p.direction = Vector3(0, 1, 0)
	p.spread = 80.0
	p.initial_velocity_min = speed * 0.5
	p.initial_velocity_max = speed
	p.gravity = Vector3(0, -9.0, 0)
	p.mesh = _burst_mesh
	p.color = col
	p.scale_amount_min = size
	p.scale_amount_max = size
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


# --- HUD ----------------------------------------------------------------------

func _build_hud() -> void:
	hud = Control.new()
	hud.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(UI.place(hud, 0, 0, 640, 360))
	effects_layer = Control.new()
	effects_layer.mouse_filter = Control.MOUSE_FILTER_IGNORE
	effects_layer.draw.connect(_draw_effects)
	hud.add_child(UI.place(effects_layer, 0, 0, 640, 360))
	gun = Control.new()
	gun.mouse_filter = Control.MOUSE_FILTER_IGNORE
	gun.draw.connect(_draw_gun)
	hud.add_child(UI.place(gun, 0, 0, 640, 360))
	_hud_panel(Rect2(10, 8, 318, 52), region_col)
	hud.add_child(UI.place(UI.label(String(Game.region(region).get("name", "Wilds")).to_upper(), 7, region_col.lightened(0.25)), 20, 11, 210, 10))
	objective = UI.wrap_label("", 296, 9, UI.TEXT)
	objective.max_lines_visible = 2
	hud.add_child(UI.place(objective, 20, 24, 296, 26))
	uplink_bar = Control.new()
	uplink_bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
	uplink_bar.draw.connect(_draw_uplink)
	hud.add_child(UI.place(uplink_bar, 20, 52, 296, 4))
	uplink_pct = UI.label("", 9, UI.CHARGE)
	uplink_pct.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	hud.add_child(UI.place(uplink_pct, 236, 11, 80, 14))
	_hud_panel(Rect2(522, 8, 108, 124), UI.ACCENT)
	pad_label = UI.label("", 7, UI.WARN)
	pad_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	hud.add_child(UI.place(pad_label, 524, 114, 104, 13))
	upgrade_panel = Panel.new()
	upgrade_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	upgrade_panel.add_theme_stylebox_override("panel", UI.sb(Color("#282319"), UI.WARN))
	hud.add_child(UI.place(upgrade_panel, 10, 99, 287, 37))
	upgrade_title = UI.label("", 10, UI.WARN)
	upgrade_detail = UI.label("", 8, UI.TEXT)
	upgrade_panel.add_child(UI.place(upgrade_title, 9, 2, 270, 17))
	upgrade_panel.add_child(UI.place(upgrade_detail, 9, 19, 270, 14))
	upgrade_panel.hide()
	beacon_label = UI.label("", 8, UI.TEXT)
	beacon_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	hud.add_child(UI.place(beacon_label, 526, 13, 100, 12))

	_hud_panel(Rect2(10, 314, 126, 36), UI.GOOD)
	vitals_bar = Control.new()
	vitals_bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
	vitals_bar.draw.connect(_draw_vitals)
	hud.add_child(UI.place(vitals_bar, 19, 333, 108, 7))
	hud.add_child(UI.place(UI.label("VITALS", 7, UI.DIM), 19, 316, 50, 12))
	hp_label = UI.label("", 10, UI.TEXT)
	hp_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	hud.add_child(UI.place(hp_label, 72, 317, 54, 12))

	if sim.rule_is("irradiated"):
		_hud_panel(Rect2(140, 314, 106, 36), UI.WARN)
		hud.add_child(UI.place(UI.label("EXPOSURE", 7, UI.DIM), 149, 317, 47, 12))
		exposure_status = UI.label("", 7, UI.TEXT)
		exposure_status.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
		hud.add_child(UI.place(exposure_status, 194, 317, 43, 12))
		exposure_gauge = Control.new()
		exposure_gauge.mouse_filter = Control.MOUSE_FILTER_IGNORE
		exposure_gauge.draw.connect(_draw_exposure)
		hud.add_child(UI.place(exposure_gauge, 149, 333, 88, 7))

	_hud_panel(Rect2(526, 314, 104, 36), UI.CHARGE)
	hud.add_child(UI.place(UI.label("CELLS", 7, UI.DIM), 536, 319, 50, 12))
	cells_label = UI.label("", 16, UI.CHARGE)
	cells_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	hud.add_child(UI.place(cells_label, 568, 320, 51, 22))
	field_radio = UI.outlined(UI.wrap_label("", 360, 9, RESCUE_COLOR), 2)
	field_radio.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	hud.add_child(UI.place(field_radio, 140, 62, 360, 32))
	field_radio.hide()
	toast = UI.outlined(UI.label("", 9, UI.CHARGE), 2)
	toast.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	hud.add_child(UI.place(toast, 170, 204, 300, 14))
	if OS.has_feature("web"):
		_prepare_notice_font()
	minimap_tiles = Control.new()
	minimap_tiles.mouse_filter = Control.MOUSE_FILTER_IGNORE
	minimap_tiles.draw.connect(_draw_minimap_tiles)
	hud.add_child(UI.place(minimap_tiles, 534, 28, 84, 84))
	minimap = Control.new()
	minimap.mouse_filter = Control.MOUSE_FILTER_IGNORE
	minimap.draw.connect(_draw_minimap)
	hud.add_child(UI.place(minimap, 534, 28, 84, 84))
	_update_hud()


func _hud_panel(bounds: Rect2, accent: Color) -> void:
	var panel := Panel.new()
	panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	panel.add_theme_stylebox_override("panel", UI.sb(Color("#0d1822"), accent.darkened(0.52)))
	hud.add_child(UI.place(panel, bounds.position.x, bounds.position.y, bounds.size.x, bounds.size.y))


## Cache the outlined notice glyphs at the HUD's actual pixel scale before
## movement starts. An unattached canvas item keeps this out of the briefing.
func _prepare_notice_font() -> void:
	var line := TextLine.new()
	line.add_string("ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz0123456789 .,!?'+%-",
		toast.get_theme_font("font"), toast.get_theme_font_size("font_size"))
	var canvas := RenderingServer.canvas_item_create()
	var scale_factor := get_viewport().get_oversampling()
	line.draw_outline(canvas, Vector2.ZERO, toast.get_theme_constant("outline_size"), Color.WHITE, scale_factor)
	line.draw(canvas, Vector2.ZERO, Color.WHITE, scale_factor)
	RenderingServer.free_rid(canvas)


## Crosshair, hit markers, the health bar, extraction progress, and red edges when hurt (strongest
## on the side the hit came from).
func _draw_effects() -> void:
	_draw_waypoint()
	var c := CROSSHAIR
	var cross_col := Color(UI.TEXT, 0.92)
	if aim_zoom > 0.0:
		_draw_scope()
	for d in [Vector2.LEFT, Vector2.RIGHT, Vector2.UP, Vector2.DOWN]:
		effects_layer.draw_line(c + d * 3, c + d * 7, Color("#081018"), 3.0)
		effects_layer.draw_line(c + d * 3, c + d * 7, cross_col, 1.0)
	if marker > 0.0:
		var col := Color(UI.BAD if marker_kill else (UI.WARN if marker_crit else (Color("#8fd3ff") if marker_shield else Color.WHITE)), minf(1.0, marker / 0.1))
		var r := 9.0 if marker_kill else 7.0
		for d in [Vector2(1, 1), Vector2(-1, 1), Vector2(1, -1), Vector2(-1, -1)]:
			effects_layer.draw_line(c + d * 4, c + d * r, col, 1.5)
	if sim.dash_ready > 0.0:
		# The dash recharging: a short bar under the crosshair that fills back up.
		var ready := 1.0 - sim.dash_ready / float(sim.cfg["player"]["dash"]["cooldown"])
		effects_layer.draw_rect(Rect2(c + Vector2(-9, 12), Vector2(18, 2)), Color(0, 0, 0, 0.55))
		effects_layer.draw_rect(Rect2(c + Vector2(-9, 12), Vector2(18 * ready, 2)), Color(UI.TEXT, 0.8))
	elif sim.time < dash_pulse_until:
		var strength := clampf((dash_pulse_until - sim.time) / 0.24, 0.0, 1.0)
		effects_layer.draw_rect(Rect2(c + Vector2(-9, 12), Vector2(18, 2)), Color(SHOT_COLOR, strength))
	var calm: float = sim.calm_progress()
	if sim.working_route() and sim.fieldwork.steps[sim.fieldwork.index].action == "track" and sim.pos.distance_to(sim.fieldwork.station()) < 15.0:
		var work = sim.fieldwork
		effects_layer.draw_arc(c, 16, 0, TAU, 40, Color(UI.DIM, 0.6), 1)
		if work.work > 0.0:
			effects_layer.draw_arc(c, 16, -PI/2, -PI/2 + TAU * work.work / work.duration(), 40, UI.GOOD if work.locked else UI.WARN, 2)
	if calm > 0.0 and not sim.wild["calmed"]:
		var rc := Game.rarity_color(String(Game.model(String(sim.wild["model"]))["rarity"]))
		effects_layer.draw_arc(c, 30.0, -PI / 2.0, -PI / 2.0 + TAU * calm, 48, rc, 3.0)
	if sim.hurt_time > 0.0:
		var a: float = sim.hurt_time / 0.35
		for i in 5:
			effects_layer.draw_rect(Rect2(i * 4, i * 4, 640 - i * 8, 360 - i * 8), Color(0.9, 0.1, 0.1, a * 0.3 / (i + 1)), false, 4.0)
		var rel := angle_difference(sim.yaw, (sim.hurt_from - sim.pos).angle())
		# Screen angle: straight ahead is up.
		var screen_a := -PI / 2.0 + rel
		effects_layer.draw_arc(c, 60.0, screen_a - 0.5, screen_a + 0.5, 16, Color(1, 0.2, 0.15, a * 0.9), 4.0)
	if sim.hp < sim.max_hp * 0.3 and sim.state == "playing":
		var pulse := 0.5 + 0.5 * sin(sim.time * 6.0)
		effects_layer.draw_rect(Rect2(0, 0, 640, 360), Color(0.8, 0.05, 0.05, 0.08 * pulse), false, 10.0)


func _draw_scope() -> void:
	const RADIUS := 92.0
	if scope_shade.is_empty():
		for side in [Vector2(1, 1), Vector2(-1, 1), Vector2(-1, -1), Vector2(1, -1)]:
			var sector := PackedVector2Array()
			for i in 25:
				sector.append(CROSSHAIR + Vector2.from_angle(i * PI / 48.0) * RADIUS * side)
			sector.append(CROSSHAIR + Vector2(0, CROSSHAIR.y) * side)
			sector.append(CROSSHAIR + CROSSHAIR * side)
			sector.append(CROSSHAIR + Vector2(CROSSHAIR.x, 0) * side)
			scope_shade.append(sector)
	for sector in scope_shade:
		effects_layer.draw_colored_polygon(sector, Color(0.02, 0.035, 0.05, aim_zoom * 0.56))
	var ink := Color(shot_color, aim_zoom * 0.82)
	effects_layer.draw_arc(CROSSHAIR, RADIUS, 0.0, TAU, 96, Color("#091420", aim_zoom), 3.5, true)
	effects_layer.draw_arc(CROSSHAIR, RADIUS - 1.5, 0.0, TAU, 96, ink, 0.8, true)
	for side in [-1, 1]:
		effects_layer.draw_line(CROSSHAIR + Vector2(side * 15, 0), CROSSHAIR + Vector2(side * RADIUS, 0), ink, 0.85)
		for n in range(1, 6):
			var at := CROSSHAIR + Vector2(side * n * 11, 0)
			effects_layer.draw_line(at - Vector2(0, 2), at + Vector2(0, 2), ink, 0.85)


func _draw_vitals() -> void:
	var frac := clampf(sim.hp / sim.max_hp, 0.0, 1.0)
	var fill := UI.GOOD.lerp(UI.BAD, 1.0 - frac)
	for i in 12:
		var bounds := Rect2(i * 9, 0, 7, 7)
		vitals_bar.draw_rect(bounds, Color("#273844"))
		bounds.size.x *= clampf(frac * 12.0 - i, 0.0, 1.0)
		if bounds.size.x > 0:
			vitals_bar.draw_rect(bounds, fill)


func _weapon_size() -> Vector2:
	var tex: Texture2D = weapon_model["texture"]
	return tex.get_size() * (float(weapon_model["height"]) / tex.get_height())


## Keep the painted bore aimed at the crosshair even while the hand sways or kicks back.
func _weapon_pose() -> Transform2D:
	var size := _weapon_size()
	var roll := sin(step_phase * PI) * 0.029 * sway + strafe_lean * 0.025
	var axis := ((Vector2(weapon_model["muzzle"]) - Vector2(weapon_model["rear"])) * size).normalized().rotated(roll)
	var kick := pow(clampf(recoil / RECOIL_TIME, 0.0, 1.0), 2.0)
	# A quick dip at footfall and a slower rise as weight transfers to the other foot.
	var plant := pow(0.5 + 0.5 * cos(step_phase * TAU), 2.4)
	var distance := float(weapon_model["offset"]) + (plant * 3.2 - 1.0) * sway + kick * float(weapon_model["kick"])
	return Transform2D(roll, CROSSHAIR - axis * distance)


var _gun_shown := PackedFloat64Array()


## Everything the gun layer is drawn from, apart from the camera behind a muzzle flash and
## the clock behind vent steam. A frame that finds these as drawn leaves the layer alone.
func _gun_inputs() -> PackedFloat64Array:
	return PackedFloat64Array([step_phase, sway, strafe_lean, recoil, aim_zoom, flash, vent,
		sim.heat, sim.spool, rotor_phase, float(sim.weapon_rank), float(sim.overheated)])


func _draw_gun() -> void:
	_gun_shown = _gun_inputs()
	var size := _weapon_size()
	var pose := _weapon_pose()
	var muzzle := pose.origin
	gun.draw_set_transform_matrix(pose)
	var muzzle_uv: Vector2 = weapon_model["muzzle"]
	var rear_uv: Vector2 = weapon_model["rear"]
	gun.draw_texture_rect(weapon_model["texture"], Rect2(-muzzle_uv * size, size), false, Color(1.0, 1.0, 1.0, 1.0 - aim_zoom))
	# The heat cue sits on the painted coil windows above the frame.
	var heat_color := shot_color.lerp(DANGER, smoothstep(0.35, 0.90, sim.heat))
	var heat_glow := smoothstep(0.25, 0.92, sim.heat)
	var vents: Array = weapon_model["vents"]
	for vent_index in vents.size():
		var uv: Vector2 = vents[vent_index]
		var coil: Vector2 = (uv - muzzle_uv) * size
		if vent_index < sim.weapon_rank and aim_zoom < 0.5:
			gun.draw_circle(coil, 3.0, Color(shot_color, 0.28), true, -1, true)
			gun.draw_circle(coil, 1.55, shot_color.lightened(0.45), true, -1, true)
		if heat_glow > 0.0 and aim_zoom < 0.5:
			for i in range(4, 0, -1):
				gun.draw_circle(coil, i * 1.7, Color(heat_color, heat_glow * 0.10), true, -1, true)
		if vent > 0.0 and aim_zoom < 0.5:
			for i in 5:
				var u := fposmod(sim.time * 1.25 + i * 0.21, 1.0)
				var steam: Vector2 = coil + Vector2((uv.x - rear_uv.x) * u * 55, -u * 29)
				gun.draw_circle(steam, 1.0 + 4.0 * u, Color("#d7e1e0", vent * sin(u * PI) * 0.19), true, -1, true)
	if sim.spool > 0.0:
		_draw_rotor(size)
	gun.draw_set_transform(Vector2.ZERO)
	_draw_heat(heat_color)
	if flash <= 0.0:
		return
	var strength := clampf(flash / float(weapon_model["flash"]), 0.0, 1.0)
	if aim_zoom >= 0.8:
		gun.draw_arc(CROSSHAIR, 2.0 + 8.0 * (1.0 - strength), 0.0, TAU, 24, Color(shot_color, strength * 0.67), 1.0, true)
		if shot_rank > 0:
			_draw_rail_flash(CROSSHAIR, Vector2.UP, strength, true)
		return
	match sim.weapon["id"]:
		"arc":
			if not camera.is_position_behind(shot_at):
				var impact := camera.unproject_position(shot_at) * SCREEN_SIZE / world_view.get_visible_rect().size
				_draw_filaments(muzzle, impact, strength)
		"cinder":
			for side in [-1, 1]:
				var port := muzzle + pose.basis_xform(Vector2(0, side * 0.104 * size.y))
				var axis := (CROSSHAIR - port).normalized()
				gun.draw_circle(port + axis * (1.0 - strength) * 10.0, 6.0 * strength, Color("#ff9c51", strength * 0.65), true, -1, true)
				gun.draw_circle(port, 2.4 * strength, Color("#ffedbb", strength), true, -1, true)
				if shot_rank > 0:
					var tip := port + axis.rotated(side * 0.16) * (9.0 + 13.0 * strength)
					gun.draw_line(port, tip, Color("#fff0a0", strength), 2.0, true)
					if shot_rank == 2:
						gun.draw_line(port, port + (tip - port).rotated(side * 0.33) * 0.76, Color("#ffba67", strength), 1.5, true)
			return
		"neon":
			gun.draw_arc(muzzle, 5.0 + 7.5 * (1.0 - strength), 0, TAU, 24, Color(shot_color, strength), 1.6, true)
			if shot_rank > 0:
				var axis := muzzle.direction_to(CROSSHAIR)
				var center := muzzle + axis * (16.0 - 9.0 * strength)
				var side := axis.orthogonal() * sin(rotor_phase) * (4.0 if shot_rank == 2 else 0.0)
				gun.draw_line(muzzle, center + side, Color("#ff91d4", strength * 0.7), 4.0, true)
				gun.draw_circle(center + side, 2.6, Color("#fff1fb", strength), true, -1, true)
				if shot_rank == 2:
					gun.draw_circle(center - side, 2.8, Color("#95ffe4", strength), true, -1, true)
			return
		"ferrite":
			if shot_rank > 0:
				_draw_rail_flash(muzzle, muzzle.direction_to(CROSSHAIR), strength, false)
			var smoke := 1.0 - strength
			for i in 3:
				var at := muzzle + Vector2(-5.0 - i * 5.2, -3.0 - i * 2.2) * smoke
				gun.draw_circle(at, 1.5 + 3.0 * smoke, Color("#d8d5c2", strength * 0.30), true, -1, true)
			return
	var axis := (CROSSHAIR - muzzle).normalized()
	var fan := axis.orthogonal()
	var flare := PackedVector2Array([muzzle - axis * 3.0, muzzle + fan * 10.0 + axis * 4.0,
		muzzle + fan * 3.0 + axis * 8.0, muzzle + axis * 23.0, muzzle - fan * 2.0 + axis * 8.0,
		muzzle - fan * 10.0 + axis * 6.0])
	gun.draw_colored_polygon(flare, Color(shot_color, strength * 0.92))
	gun.draw_circle(muzzle + axis * 3.0, 3.0, Color(0.94, 1.0, 1.0, strength))


func _draw_filaments(muzzle: Vector2, impact: Vector2, strength: float) -> void:
	var side := muzzle.direction_to(impact).orthogonal()
	for strand in shot_rank + 1:
		var bolt := PackedVector2Array([muzzle])
		for i in range(1, 14):
			var u := i / 14.0
			var bend := sin(i * 17.2 + flash * 75.0) * 2.2
			if shot_rank > 0:
				bend += sin(u * TAU * 1.7 + strand * TAU / (shot_rank + 1) + flash * 20.0) * (3.8 + shot_rank)
			bolt.append(muzzle.lerp(impact, u) + side * bend * sin(u * PI) * strength)
		bolt.append(impact)
		var col := Color("#ba9bff") if strand == 2 else shot_color
		gun.draw_polyline(bolt, Color(col, strength * 0.40), 3.2, true)
		gun.draw_polyline(bolt, Color(col.lightened(0.70), strength * 0.95), 1.0, true)


func _draw_rail_flash(muzzle: Vector2, axis: Vector2, strength: float, scoped: bool) -> void:
	var travel := 1.0 - strength
	var length := 4.0 if scoped else 27.0
	var tip := muzzle + axis * length * (0.45 + travel * 0.55)
	gun.draw_line(muzzle, tip, Color("#ffce73", strength * 0.85), 2.4, true)
	if shot_rank == 2:
		for i in 3:
			var center := muzzle.lerp(tip, (i + 1) / 4.0)
			var radius := 2.4 + i * (2.3 if scoped else 0.8) + travel * 3.0
			gun.draw_arc(center, radius, travel * PI + i, travel * PI + i + PI * 1.65, 16, Color("#fff1b5", strength), 1.0, true)


## Six running lights follow the tilted ring of the painted cyclotron.
func _draw_rotor(weapon_size: Vector2) -> void:
	var radius := weapon_size * Vector2(0.22, 0.197)
	for i in 6:
		var theta := rotor_phase + i * TAU / 6.0
		var trail := PackedVector2Array()
		for j in 7:
			var point := Vector2.from_angle(theta + j * 0.046) * radius
			trail.append(point.rotated(0.50))
		gun.draw_polyline(trail, Color(shot_color, 0.33 * sim.spool), 2.8, true)
		gun.draw_circle(trail[-1], 0.9 + sim.spool, Color(shot_color.lightened(0.65), 0.85 * sim.spool), true, -1, true)


func _draw_heat(col: Color) -> void:
	var at := Vector2(280, 327)
	var ink := Color(col, 0.95 if sim.heat > 0.7 else 0.66)
	var label := "VENTING" if sim.overheated else "HEAT"
	if sim.weapon_rank > 0:
		label += "  ·  " + String(sim.weapon["upgrades"][sim.weapon_rank - 1]["name"]).to_upper()
	gun.draw_string_outline(ThemeDB.fallback_font, at, label, HORIZONTAL_ALIGNMENT_LEFT, -1, 7, 3, Color("#101b22"))
	gun.draw_string(ThemeDB.fallback_font, at, label, HORIZONTAL_ALIGNMENT_LEFT, -1, 7, ink)
	for i in 10:
		var p := Rect2(at + Vector2(i * 7, 5), Vector2(5, 3))
		gun.draw_rect(p, Color("#101b22", 0.85))
		p.size.x *= clampf(sim.heat * 10.0 - i, 0.0, 1.0)
		if p.size.x > 0.0:
			gun.draw_rect(p, ink)


func _draw_minimap_tiles() -> void:
	var lv = sim.level
	var px: float = 84.0 / lv.size
	minimap_tiles.draw_rect(Rect2(0, 0, 84, 84), Color(0, 0, 0, 0.55))
	var ink := Color(region_col, 0.45)
	for y in lv.size:
		var x := 0
		while x < lv.size:
			if seen[y * lv.size + x] == 0:
				x += 1
				continue
			var start := x
			while x < lv.size and seen[y * lv.size + x] == 1:
				x += 1
			minimap_tiles.draw_rect(Rect2(start * px, y * px, (x - start) * px, px), ink)
	for solid: Dictionary in lv.mission_solids:
		if not solid.enabled:
			continue
		var bounds: Rect2 = solid.rect
		var center: Vector2i = lv.cell_at(bounds.get_center())
		if seen[center.y * lv.size + center.x] != 0:
			minimap_tiles.draw_rect(Rect2(bounds.position / lv.cell_size * px, bounds.size / lv.cell_size * px), Color("#56616a"))


func _draw_minimap() -> void:
	var lv = sim.level
	var px: float = 84.0 / lv.size
	var mission := _mission_target()
	if map_trail.size() >= 2:
		minimap.draw_polyline(map_trail, Color(RESCUE_COLOR if mission.is_finite() and sim.relay_left <= 0.0 else UI.WARN, 0.84), 1.15)
	var ex: Vector2 = sim.exit_pos() / lv.cell_size * px
	minimap.draw_rect(Rect2(ex - Vector2(2.5, 2.5), Vector2(5, 5)), SHOT_COLOR, false, 1.0)
	var active := sim.active_relay()
	if active >= 0:
		for i in sim.relays.size():
			var p: Vector2 = sim.relays[i] / lv.cell_size * px
			var color := UI.WARN if i == active else UI.DIM
			minimap.draw_circle(p, 4.4, Color("#172028"))
			for j in i + 1:
				var tip := p + Vector2(0, j * 2.4 - i * 1.2 - 1.4)
				minimap.draw_polyline(PackedVector2Array([tip + Vector2(-2.7, 2.3), tip, tip + Vector2(2.7, 2.3)]), color, 1.4, true)
	if mission.is_finite():
		if sim.working_route() and sim.fieldwork.searching():
			var search = sim.fieldwork
			for i in search.readers[search.index].size():
				if i != search.recovered:
					var at: Vector2 = search.readers[search.index][i] / lv.cell_size * px
					minimap.draw_circle(at, 2.4, UI.WARN)
		var mark: Vector2 = mission / lv.cell_size * px
		minimap.draw_arc(mark, 4.1, 0.0, TAU, 20, RESCUE_COLOR, 1.3, true)
		if sim.rescue != Sim.Rescue.ABSENT:
			minimap.draw_circle(sim.surveyor_at / lv.cell_size * px, 1.8, RESCUE_COLOR)
	if not sim.wild.is_empty() and (sim.wild["seen"] or sim.wild["calmed"]):
		var rc := Game.rarity_color(String(Game.model(String(sim.wild["model"]))["rarity"]))
		minimap.draw_circle(sim.wild["pos"] / lv.cell_size * px, 2.0, rc)
	var show_guards := mission.is_finite() and sim.rescue <= Sim.Rescue.WAVE
	var evacuating: bool = sim.rescue == Sim.Rescue.EVACUATE
	var cell: float = lv.cell_size
	# Most hostiles are asleep and off the map: only a marked one needs its map point.
	for e in sim.enemies:
		if (show_guards and e.get("pod_guard", false)) or (evacuating and e["guardian"]):
			minimap.draw_arc(e["pos"] / cell * px, 2.3, 0, TAU, 12, UI.BAD, 1.1, true)
		elif e["awake"]:
			minimap.draw_circle(e["pos"] / cell * px, 1.2, UI.BAD)
	var me: Vector2 = sim.pos / lv.cell_size * px
	minimap.draw_line(me, me + sim.forward() * 5.0, UI.TEXT, 1.0)
	minimap.draw_circle(me, 1.8, UI.TEXT)
	minimap.draw_rect(Rect2(0, 0, 84, 84), UI.BORDER, false, 1.0)


func _mission_target() -> Vector2:
	if sim.working_route():
		return sim.fieldwork.station()
	if sim.fieldwork != null and not sim.rescue_mission and not sim.fieldwork.active() and not sim.extracting:
		return sim.exit_pos()
	if sim.extracting or sim.rescue == Sim.Rescue.ABSENT:
		return Vector2.INF
	if not sim.rescue_mission and sim.rescue < Sim.Rescue.FOLLOW:
		if sim.rescue == Sim.Rescue.SIGNAL or sim.pos.distance_to(sim.level.ridge_pod) > 8.0:
			return Vector2.INF
	match sim.rescue:
		Sim.Rescue.SIGNAL, Sim.Rescue.WAVE, Sim.Rescue.DESCEND:
			return sim.level.ridge_pod
		Sim.Rescue.FOLLOW, Sim.Rescue.TRANSMIT:
			return sim.radio_at
		Sim.Rescue.EVACUATE:
			return sim.exit_pos()
	return Vector2.INF


func _map_route(here: Vector2i) -> void:
	map_trail.clear()
	var at := Vector2.INF if sim.relay_left > 0.0 and sim.fieldwork == null else _mission_target()
	if not at.is_finite():
		var pad := sim.active_relay()
		if pad < 0:
			return
		at = sim.relays[pad]
	elif at == sim.level.ridge_pod:
		# Lead to the open ground below the roof.
		at += at.direction_to(sim.start_pos()) * 2.3
	var end := sim.level.cell_at(at)
	if route_end != end or route_revision != sim.level.mission_revision:
		route_end = end
		route_revision = sim.level.mission_revision
		route_field = sim.level.distances(end)
	var cell := here
	var px := 84.0 / sim.level.size
	var steps := route_field[cell.y * sim.level.size + cell.x]
	for i in steps + 1:
		map_trail.append((Vector2(cell) + Vector2.ONE * 0.5) * px)
		cell = sim.level.cell_at(sim.level.downhill(cell, route_field))


func _draw_waypoint() -> void:
	var at := Vector2.INF if sim.relay_left > 0.0 and sim.fieldwork == null else _mission_target()
	var col := RESCUE_COLOR
	var nameplate := ""
	var height := 2.4
	if sim.working_route():
		nameplate = sim.fieldwork.steps[sim.fieldwork.index - int(sim.fieldwork.needs_restart)]["site"]
		var operation = sim.fieldwork.authored_operation()
		if operation != null:
			nameplate = ["RINGING FILAMENT", "WESTERN RESONATOR", "ECHO SHARD", "PORTABLE ANALYSER"][operation.beat]
	elif at == sim.exit_pos():
		nameplate = "EXTRACTION"
	elif at.is_finite():
		nameplate = "POD" if sim.rescue < Sim.Rescue.FOLLOW else ("FIELD RADIO" if sim.rescue < Sim.Rescue.EVACUATE else "EXTRACTION")
		if sim.rescue < Sim.Rescue.FOLLOW:
			height = 3.6
	else:
		var pad := sim.active_relay()
		if pad < 0:
			return
		at = sim.relays[pad]
		nameplate = "WEAPON PAD I" if pad == 0 else "WEAPON PAD II"
		col = UI.WARN
	var point := sim.level.on_floor(at, height)
	if sim.working_route() and not sim.fieldwork.needs_restart:
		match sim.fieldwork.steps[sim.fieldwork.index].action:
			"track": point = sim.fieldwork.aim_point(sim.level) + Vector3.UP * 0.75
			"sequence": point = sim.level.on_floor(at, 3.2)
	if camera.is_position_behind(point) or aim_zoom > 0.5:
		return
	var screen := camera.unproject_position(point) * SCREEN_SIZE / world_view.get_visible_rect().size
	if not Rect2(52, 60, 536, 233).has_point(screen):
		return
	var font := ThemeDB.fallback_font
	var caption := "%s  %dm" % [nameplate, roundi(sim.pos.distance_to(at))]
	var origin := screen.round() - Vector2(52, 9)
	effects_layer.draw_string_outline(font, origin, caption, HORIZONTAL_ALIGNMENT_CENTER, 104, 8, 3, Color("#102028"))
	effects_layer.draw_string(font, origin, caption, HORIZONTAL_ALIGNMENT_CENTER, 104, 8, col)
	effects_layer.draw_polyline(PackedVector2Array([screen + Vector2(-4, -5), screen, screen + Vector2(4, -5)]), col, 1.5, true)


func _draw_uplink() -> void:
	var ink := UI.WARN if uplink_paused else UI.CHARGE
	var width := uplink_bar.size.x
	uplink_bar.draw_rect(Rect2(0, 0, width, 4), UI.BORDER)
	uplink_bar.draw_rect(Rect2(0, 0, width * uplink_value / 100.0, 4), ink)
	for wave: Dictionary in sim.cfg["extraction"]["waves"]:
		var x := roundf(width * float(wave["at"]) / float(sim.cfg["extract_seconds"]))
		if x > 0:
			uplink_bar.draw_rect(Rect2(x - 1, 0, 2, 4), Color("#101b22"))


func _draw_exposure() -> void:
	var color := UI.BAD if exposure_level == 10 else UI.WARN
	for i in 10:
		exposure_gauge.draw_rect(Rect2(i * 9, 0, 7, 7), color if i < exposure_level else UI.BORDER)


func _bearing(at: Vector2) -> String:
	var rel := angle_difference(sim.yaw, (at - sim.pos).angle())
	var arrow := "ahead" if absf(rel) < 0.4 else ("behind" if absf(rel) > 2.6 else ("right" if rel > 0.0 else "left"))
	return "%dm %s" % [roundi(sim.pos.distance_to(at)), arrow]


func _update_hud() -> void:
	if companion_report_until >= 0.0 and sim.time >= companion_report_until:
		companion_report_until = -1.0
		companion_status.text = "Covering you"
		companion_status.modulate = UI.DIM
	field_radio.visible = sim.time < radio_until
	if displayed_hp != sim.hp:
		if (displayed_hp < 30) != (sim.hp < 30) or displayed_hp < 0.0:
			hp_label.add_theme_color_override("font_color", UI.BAD if sim.hp < 30 else UI.TEXT)
		displayed_hp = sim.hp
		UI.set_text(hp_label, "%d HP" % ceili(sim.hp))
		vitals_bar.queue_redraw()
	UI.set_text(cells_label, "%d" % sim.cells)
	var pad := sim.active_relay()
	pad_label.visible = pad >= 0
	if pad >= 0:
		var legend := "WEAPON PAD I" if pad == 0 else "WEAPON PAD II"
		if sim.relay_left > 0.0:
			legend = "PAD II  ·  %ds" % ceili(sim.relay_left)
		UI.set_text(pad_label, "%s  ·  %dm" % [legend, roundi(sim.pos.distance_to(sim.relays[pad]))])
	upgrade_panel.visible = sim.time < upgrade_until
	UI.set_text(beacon_label, "EXIT  " + _bearing(sim.exit_pos()))
	if exposure_gauge != null:
		var level := mini(10, floori(sim.radiation() * 10.0))
		UI.set_text(exposure_status, "SHIELDED" if sim.under_field_shield() else ("DAMAGE" if level == 10 else ("MOVE" if level > 0 else "CLEAR")))
		if level != exposure_level:
			exposure_level = level
			exposure_status.add_theme_color_override("font_color", UI.BAD if level == 10 else (UI.WARN if level > 0 else UI.TEXT))
			exposure_gauge.queue_redraw()
	uplink_bar.visible = sim.extracting
	uplink_pct.visible = sim.extracting
	if sim.extracting:
		var pct := floori(100.0 * sim.extract_progress / float(sim.cfg["extract_seconds"]))
		var held := not sim.in_extraction_zone() or sim.waiting_for_escort() or sim.boarding != Sim.Boarding.CLEAR
		if pct != uplink_value or held != uplink_paused:
			if hold_ring != null and held != uplink_paused:
				var perimeter := hold_ring.mesh.material as ShaderMaterial
				perimeter.set_shader_parameter("tint", Color(UI.WARN if held else SHOT_COLOR, 0.85))
			uplink_value = pct
			uplink_paused = held
			var ink := UI.WARN if held else UI.CHARGE
			objective.add_theme_color_override("font_color", ink)
			uplink_pct.add_theme_color_override("font_color", ink)
			UI.set_text(uplink_pct, "%d%% held" % pct if held else "%d%%" % pct)
			uplink_bar.queue_redraw()
		var waves: Array = sim.cfg["extraction"]["waves"]
		var action := "HOLD LANDING ZONE" if sim.rescue == Sim.Rescue.EVACUATE else "UPLINK"
		if not sim.in_extraction_zone():
			action = "RETURN TO BEACON"
		elif sim.waiting_for_escort():
			action = "WAIT FOR SURVEYOR"
		elif sim.boarding == Sim.Boarding.GUARDIAN:
			action = "DEFEAT BEACON GUARDIAN"
		elif sim.boarding == Sim.Boarding.PERIMETER:
			action = "CLEAR LANDING ZONE"
		UI.set_text(objective, "%s  ·  Wave %d/%d" % [action, sim.waves_sent, waves.size()] if not waves.is_empty() else action)
	else:
		var goal := "Reach the extraction beacon"
		# A field route or its return leg names the goal, so the standing orders are only
		# worked out when neither does.
		if sim.working_route():
			var work = sim.fieldwork
			goal = work.instruction()
			if work.authored_operation() != null:
				goal += "  ·  " + _bearing(work.station())
			elif work.link_left > 0:
				goal += " · link %ds · %s" % [ceili(work.link_left), _bearing(work.station())]
			elif work.work > 0.0:
				goal += "  ·  %d%%" % floori(100 * work.work / work.duration())
			else:
				goal += "  ·  " + _bearing(work.station())
		elif sim.fieldwork != null and not sim.rescue_mission:
			goal = "Rendezvous with pickup" if sim.mission.get("pickup_exit", false) else "Return to extraction"
			if not sim.mission_ready():
				goal = "Defeat the beacon guardian"
			goal += "  ·  " + _bearing(sim.exit_pos())
		elif _mission_target().is_finite():
			match sim.rescue:
				Sim.Rescue.SIGNAL, Sim.Rescue.WAVE, Sim.Rescue.DESCEND:
					goal = "Meet the surveyor at the pod  ·  " + _bearing(sim.level.ridge_pod)
					var guards := sim.pod_guards_left()
					if guards > 0:
						goal = "Clear the pod guards  ·  %d left  ·  %s" % [guards, _bearing(sim.level.ridge_pod)]
				Sim.Rescue.FOLLOW:
					goal = "Escort to the field radio  ·  " + _bearing(sim.radio_at)
				Sim.Rescue.TRANSMIT:
					var order := "Cover the radio"
					if sim.radio_contested:
						order = "Clear hostiles from the radio"
					elif sim.pos.distance_to(sim.radio_at) > float(sim.cfg["rescue"]["cover_radius"]):
						order = "Return to radio range"
					goal = "%s  ·  %d%% sent" % [order, floori(100.0 * sim.radio_progress / float(sim.cfg["rescue"]["transmit_seconds"]))]
				Sim.Rescue.EVACUATE:
					goal = "Wait for the surveyor at the beacon" if sim.in_extraction_zone() and sim.waiting_for_escort() else "Escort to extraction  ·  " + _bearing(sim.exit_pos())
		elif sim.relay_left > 0.0:
			goal = "Weapon pad II  ·  %s  ·  %ds for %s" % [_bearing(sim.relays[1]), ceili(sim.relay_left), sim.weapon["upgrades"][1]["name"]]
		elif not sim.wild.is_empty() and sim.wild["seen"] and not sim.wild["calmed"] and sim.pos.distance_to(sim.wild["pos"]) < 6.0:
			goal = "Stand beside %s to calm it" % _wild_name()
		elif not sim.relays.is_empty() and sim.weapon_rank < 2:
			if sim.weapon_rank == 1 and sim.pos.distance_to(sim.relays[0]) <= float(sim.cfg["relays"]["radius"]):
				goal = "Step off weapon pad I and back on to retry"
			else:
				var action := "Weapon pad I" if sim.weapon_rank == 0 else "Retry at weapon pad I"
				goal = "%s  ·  %s  ·  %s" % [action, _bearing(sim.relays[0]), sim.weapon["upgrades"][sim.weapon_rank]["name"]]
		elif not sim.wild.is_empty() and sim.wild["calmed"]:
			goal = "%s is following you" % _wild_name()
		UI.set_text(objective, goal)


var _told := {}


## A hint shown the first time something happens in a run.
func _once(key: String, text: String, col := UI.CHARGE) -> void:
	if not _told.has(key):
		_told[key] = true
		_say(text, col)


func _drop_mark(key: String) -> void:
	if hazard_marks.has(key):
		hazard_marks[key].queue_free()
		hazard_marks.erase(key)


func _say(text: String, col := UI.CHARGE) -> void:
	UI.set_text(toast, text)
	toast.add_theme_color_override("font_color", col)
	toast_time = 1.6


func _radio(text: String) -> void:
	UI.set_text(field_radio, text)
	radio_until = sim.time + clampf(2.0 + text.length() * 0.045, 5.0, 12.0)


# --- Frames and input -----------------------------------------------------------

func _process(dt: float) -> void:
	if preparation != null:
		return
	var playing := sim.state == "playing" and started and not paused and overlay == null
	if playing:
		# The browser drops the pointer lock itself when Esc is pressed; treat losing it as pausing.
		if Input.mouse_mode == Input.MOUSE_MODE_CAPTURED:
			locked = true
		elif locked:
			_pause()
			playing = false
	_set_world_rendering(playing)
	if not playing or dt <= 0.0:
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
	toast_time = maxf(0.0, toast_time - elapsed)
	toast.modulate.a = clampf(toast_time / 0.4, 0.0, 1.0)
	flash = maxf(0.0, flash - elapsed)
	marker = maxf(0.0, marker - elapsed)
	recoil = maxf(0.0, recoil - elapsed)
	vent = move_toward(vent, 1.0 if sim.overheated else 0.0, elapsed * 4.5)
	_update_hud()
	# A muzzle flash follows the camera and vent steam follows the clock. Without them the
	# gun layer needs a new drawing only once something it is drawn from has moved on. The
	# walking bob is tried first, as the one that moves most often.
	if flash > 0.0 or vent > 0.0 or _gun_shown.is_empty() or step_phase != _gun_shown[0] or _gun_inputs() != _gun_shown:
		gun.queue_redraw()
	minimap.queue_redraw()
	effects_layer.queue_redraw()


func _track_frame_pacing(dt: float) -> void:
	frame_window += minf(dt, 0.1)
	sampled_frames += 1
	slow_frames += int(dt > 0.020)
	fast_frames += int(dt < 0.018)
	if frame_window < 2.0:
		return
	var current_scale := world_view.size.x / SCREEN_SIZE.x
	var overloaded := slow_frames * 3 >= sampled_frames * 2
	recovery_time = recovery_time + frame_window if fast_frames >= sampled_frames * 0.9 else 0.0
	var recovered := recovery_time >= 8.0
	if overloaded or recovered:
		var scale_factor := clampf(current_scale + (-0.25 if overloaded else 0.25), 1.0, resolution_limit)
		var target := Vector2i(SCREEN_SIZE * scale_factor)
		if target != world_view.size:
			world_view.size = target
			if field_environment != null:
				field_environment.ssao_enabled = scale_factor >= 1.5
			var container := world_view.get_parent() as SubViewportContainer
			container.size = target
			container.scale = SCREEN_SIZE / Vector2(target)
		recovery_time = 0.0
	frame_window = 0.0
	sampled_frames = 0
	slow_frames = 0
	fast_frames = 0


func _set_world_rendering(running: bool) -> void:
	if _rendering_world == running:
		return
	_rendering_world = running
	world_view.render_target_update_mode = SubViewport.UPDATE_WHEN_VISIBLE if running else SubViewport.UPDATE_ONCE


func _play(dt: float) -> void:
	var move := Vector2(float(_down(KEY_D)) - float(_down(KEY_A)), float(_down(KEY_W)) - float(_down(KEY_S)))
	var turn := (float(_down(KEY_RIGHT)) - float(_down(KEY_LEFT)) + float(_down(KEY_E)) - float(_down(KEY_Q))) * float(Game.scavenge["player"]["turn_speed"]) * dt
	var lift := (float(_down(KEY_UP)) - float(_down(KEY_DOWN))) * dt * 1.65
	var recharging := sim.dash_ready > 0.0
	sim.step(dt, move, turn, lift, _down(KEY_MOUSE_FIRE), dash_queued)
	dash_queued = false
	if sim.spool > 0.0:
		rotor_phase = fmod(rotor_phase + dt * sim.spool * 15.0, TAU)
	if recharging and sim.dash_ready <= 0.0:
		dash_pulse_until = sim.time + 0.24
	var sighted := sim.weapon.has("scope_fov") and _down(MOUSE_BUTTON_RIGHT) and sim.dash_time <= 0.0
	aim_zoom = move_toward(aim_zoom, 1.0 if sighted else 0.0, dt * 7.5)
	var fov := lerpf(BASE_FOV, float(sim.weapon.get("scope_fov", BASE_FOV)), aim_zoom)
	var lens := camera.fov
	var widened := lerpf(lens, fov + (DASH_FOV if sim.dash_time > 0.0 else 0.0), minf(1.0, dt * 18.0))
	# A lens at rest already has this angle.
	if widened != lens:
		camera.fov = widened
	_walk_feedback(dt)
	for ev in sim.events:
		_react(ev)
	if not guardian_seen:
		for e in sim.enemies:
			if e["guardian"] and e["awake"]:
				guardian_seen = true
				_say("The beacon's guardian stirs!", UI.BAD)
				sfx.play("spawn")
				break
	var here: Vector2i = sim.level.cell_at(sim.pos)
	var moved_target: bool = sim.working_route() and route_end != sim.level.cell_at(sim.fieldwork.station())
	if here != minimap_cell or moved_target:
		minimap_cell = here
		_map_route(here)
		var revealed := false
		for y in range(here.y - 3, here.y + 4):
			for x in range(here.x - 3, here.x + 4):
				if sim.level.is_open(Vector2i(x, y)):
					var index: int = y * sim.level.size + x
					if seen[index] == 0:
						seen[index] = 1
						revealed = true
		if revealed:
			minimap_tiles.queue_redraw()
	if sim.state != "playing":
		if sim.state == "extracted":
			sfx.play("extract")
		_finish()


func _walk_feedback(dt: float) -> void:
	var stride := sim.walk_delta.length()
	var pace := clampf(stride / (dt * float(sim.cfg["player"]["speed"])), 0.0, 1.0)
	var f := sim.forward()
	var side := sim.walk_delta.dot(Vector2(-f.y, f.x)) / (dt * float(sim.cfg["player"]["speed"]))
	sway = move_toward(sway, pace, dt * 8.0)
	strafe_lean = move_toward(strafe_lean, side, dt * 7.0)
	var next := step_phase + stride / STEP_LENGTH
	if floori(next) > floori(step_phase):
		sfx.play("step_left" if floori(next) % 2 == 0 else "step_right", lerpf(0.20, 0.48, pace))
	step_phase = fposmod(next, 2.0)


## Sounds and effects for what just happened in the run.
func _react(ev: Dictionary) -> void:
	match ev["type"]:
		"mission_beat", "mission_choice":
			_radio(ev.text)
			minimap_cell = Vector2i(-1, -1)
			route_end = Vector2i(-1, -1)
			minimap_tiles.queue_redraw()
			sfx.play("armory_latch", 0.65)
		"field_operation", "field_power", "field_brake", "field_disabled", "field_repaired":
			_radio(ev.text)
			minimap_cell = Vector2i(-1, -1)
			var warning: bool = ev.type == "field_disabled" or (ev.type == "field_brake" and ev.locked)
			sfx.play("shield_break" if warning else "armory_latch", 0.75)
			if ev.type != "field_operation":
				_burst(ev.at, UI.WARN if warning else UI.GOOD, 8, 0.045, 1.3)
		"field_threat":
			if sim.time >= operation_notice_until:
				_say("Saboteur attacking the core!", UI.BAD)
				sfx.play("armory_tick", 0.65)
				operation_notice_until = sim.time + 2.0
		"field_damage":
			if sim.time >= operation_notice_until:
				_say(ev.text, UI.WARN)
				operation_notice_until = sim.time + 2.0
		"field_switch_range":
			_say("Approach inside the relay ring, then shoot its light", UI.WARN)
		"field_wave":
			_say("%s · incoming wave %d/%d" % [ev.site, ev.wave, ev.count], UI.WARN)
			sfx.play("armory_latch", 0.8)
		"fuse_trip":
			sfx.play("shield_break", 0.7)
			_burst(ev["at"], UI.CHARGE, 14, 0.055, 2.2)
		"panel_key":
			_burst(ev.at, UI.GOOD if ev.correct else UI.BAD, 8, 0.045, 1.3)
			sfx.play("armory_tick" if ev.correct else "shield_break", 0.65)
			if not ev.correct:
				_say("Code reset · start with the first number", UI.WARN)
		"courier_drop":
			sfx.play("armory_latch", 0.8)
			_burst(ev.at, UI.WARN, 10, 0.05, 1.6)
			_say("Latch released · pick up the cargo", UI.WARN)
			minimap_cell = Vector2i(-1,-1)
		"link_restart", "link_lost":
			minimap_cell = Vector2i(-1,-1)
			_say("Carrier restored" if ev["type"] == "link_restart" else "Carrier lost · reconnect at the last station", UI.WARN)
		"scan_strip":
			sfx.play("armory_tick", 0.7)
			minimap_cell = Vector2i(-1,-1)
		"station_start":
			sfx.play("armory_tick", 0.7)
		"field_pickup":
			minimap_cell = Vector2i(-1,-1)
			_say("%s · 1/2 recovered" % ev.site, UI.WARN)
			sfx.play("armory_latch", 0.7)
		"station_done":
			_radio(ev["signal"])
			if String(ev["signal"]).begins_with("Three short clicks"):
				var reply := create_tween()
				for click in 3:
					reply.tween_interval(0.32)
					reply.tween_callback(sfx.play.bind("armory_tick", 0.9))
			sfx.play("armory_latch", 0.7)
			minimap_cell = Vector2i(-1,-1)
		"companion_shot":
			var start: Vector3 = ev["from"]
			var end: Vector3 = ev["to"]
			companion_shot_at = sim.time
			companion_tracer.global_transform = Transform3D(Basis.IDENTITY, (start + end) * 0.5)
			companion_tracer.look_at(end)
			companion_tracer.scale = Vector3(0.065, 0.065, start.distance_to(end))
			companion_tracer.show()
			companion_pulse.position = start
			companion_pulse.show()
			_burst(end, PARTNER_COLOR, 7, 0.055, 2.2)
			var action := "Downed" if ev["downed"] else ("Hit shield" if ev["shielded"] else "Hit")
			companion_status.text = "%s · %s" % [action, String(ev["kind"]).capitalize()]
			companion_status.modulate = PARTNER_COLOR
			companion_report_until = sim.time + (2.2 if ev["downed"] else 1.4)
		"shot":
			shot_at = ev["at"]
			shot_rank = ev["rank"]
			flash = float(weapon_model["flash"])
			recoil = RECOIL_TIME
			sfx.play("shot" if sim.weapon["id"] == "arc" else "shot_" + String(sim.weapon["id"]), 0.8)
		"hit":
			marker_crit = bool(ev.get("crit", false))
			marker_shield = bool(ev.get("shielded", false))
			if marker_shield and sprites.has(ev["id"]):
				sprites[ev["id"]].flash_shield(ev["at"], sim.time)
			sfx.play("crit" if marker_crit else "hit", 0.8)
			marker = 0.18 if marker_crit else 0.12
			marker_kill = false
			_round_impact(ev["at"], false, marker_crit)
		"kill":
			if not ev.get("companion", false):
				sfx.play("kill")
				marker = 0.2
				marker_kill = true
			_dying(ev)
			_pickup_node(ev["drop"], ev)
		"miss":
			_round_impact(ev["at"], true, false)
		"hurt":
			sfx.play("hurt")
			if not sim.wild.is_empty() and not sim.wild["calmed"]:
				startled_until = sim.time + 0.42
		"pickup":
			var id: int = ev["id"]
			pickup_nodes[id].queue_free()
			pickup_nodes.erase(id)
			falling_cells.erase(id)
			if ev["kind"] == "medkit":
				sfx.play("medkit")
				_say("+%d HP" % int(ev["amount"]), UI.GOOD)
			else:
				sfx.play("pickup", 0.7)
				_say("+%d cells" % int(ev["amount"]))
		"windup":
			sfx.play("windup_" + String(ev["kind"]), _volume_of(ev["id"]))
		"overheat":
			sfx.play("overheat", 0.75)
		"vented":
			sfx.play("vent", 0.55)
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
		"splat":
			sfx.play("splat", 0.4)
			var impact: Dictionary = ev["projectile"]
			var color := SpitView.color_for(impact)
			_burst(SpitView.point(impact,sim.level), color, 10, 0.048, 2.0)
		"spawn":
			sfx.play("spawn")
			_say("Something heard you...", UI.WARN)
		"dash":
			sfx.play("dash", 0.65)
		"dodged":
			sfx.play("empty", 0.7)
		"fuse":
			var mark := Terrain.ground_light(ev["at"], float(ev["radius"]), Color(DANGER, 0.90), true, sim.level)
			world.add_child(mark)
			hazard_marks["fuse%d" % ev["id"]] = mark
			sfx.play("windup_crawler", 0.7)
			_once("volatile", "It's about to burst! Get clear!", DANGER)
		"burst":
			_drop_mark("fuse%d" % ev["id"])
			sfx.play("slam", 0.7)
			_burst(sim.level.on_floor(ev["at"], 0.4), DANGER, 16, 0.06, 3.0)
		"puddle":
			var puddle: Dictionary = ev["puddle"]
			var pool := Terrain.ground_light(puddle["pos"], float(puddle["radius"]), Color(ACID, 0.55), false, sim.level)
			world.add_child(pool)
			hazard_marks["pool%d" % puddle["id"]] = pool
		"puddle_gone":
			_drop_mark("pool%d" % ev["id"])
		"arc":
			_chain_arc(ev["from"], ev["to"])
			_burst(ev["to"], SHOT_COLOR, 7, 0.04, 1.6)
		"shield_break":
			sfx.play("crit", 0.7)
			_burst(sim.level.on_floor(ev["at"], 0.7), Color("#8fd3ff"), 12, 0.05, 2.2)
		"weapon_upgrade":
			_refresh_relays()
			sfx.play("armory_latch", 0.85)
			var ammo: Dictionary = sim.weapon["upgrades"][ev["rank"] - 1]
			upgrade_title.text = "WEAPON UPGRADE %s   ·   %s" % ["I" if ev["rank"] == 1 else "II", String(ammo["name"]).to_upper()]
			upgrade_detail.text = ammo["tip"]
			upgrade_until = sim.time + 4.5
		"escort_joined", "radio_start", "radio_sent":
			minimap_cell = Vector2i(-1, -1)
			match ev["type"]:
				"escort_joined":
					_say("Surveyor with you. Lead them to the field radio.", RESCUE_COLOR)
					sfx.play("greeting")
				"radio_start":
					_say("Transmitting pickup coordinates. Incoming hostiles!", RESCUE_COLOR)
					sfx.play("spawn")
				"radio_sent":
					_say("Pickup inbound. Clear the guardian and hold the beacon.", RESCUE_COLOR)
					sfx.play("greeting")
		"relay_expired", "relay_restart":
			_refresh_relays()
			_say("Link lost. Cross weapon pad I again to retry." if ev["type"] == "relay_expired" else "Link restored. Reach weapon pad II!", UI.WARN)
		"extract_start":
			_refresh_relays()
			sfx.play("extract", 0.7)
			beacon_ring.hide()
			hold_ring = Terrain.ground_light(sim.exit_pos(), float(sim.cfg["extraction"]["hold_radius"]), Color(SHOT_COLOR, 0.75), true, sim.level)
			world.add_child(hold_ring)
		"wave":
			sfx.play("spawn")
		"wild_seen":
			startled_until = sim.time + 0.32
			sfx.play("greeting", 0.85)
			_say("Something is watching you. It isn't hostile...", Game.rarity_color(String(Game.model(String(sim.wild["model"]))["rarity"])))
		"ambush":
			startled_until = sim.time + 0.78
			sfx.play("spawn")
			_say("The commotion drew a pack!", UI.BAD)
		"calmed":
			settled_at = sim.time
			startled_until = sim.time
			var at: Vector2 = sim.wild["pos"]
			_burst(sim.level.on_floor(at,0.45), wild_glow.lightened(0.35), 13, 0.058, 1.1)
			sfx.play("extract", 0.8)
			_say("%s trusts you. Get it to the beacon!" % _wild_name(), UI.GOOD)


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


func _aim_camera() -> void:
	camera.position = sim.eye_position()
	camera.look_at(camera.position + sim.sight_direction())


func _sync_world(dt: float) -> void:
	muzzle_light.light_energy = 1.8 * clampf(flash / 0.08, 0.0, 1.0)
	if sim.fieldwork != null:
		if station_view == null:
			station_view = FieldworkView.new(sim)
			world.add_child(station_view)
		station_view.sync(sim)
	if companion_actor != null:
		var offset := sim.companion_at - sim.pos
		var distance := offset.length()
		companion_actor.visible = distance > 1.15 and (distance > 4.0 or sim.forward().dot(offset / distance) < 0.91)
		var aiming := sim.companion_target.is_finite()
		var since_shot := sim.time - companion_shot_at
		var kick := clampf(1.0 - since_shot / PARTNER_TRACER_TIME, 0.0, 1.0)
		companion_actor.pose(sim.companion_at, sim.companion_target if aiming else sim.companion_at + sim.forward(),
			sim.time, dt, kick, 0.0, true, aiming)
		if companion_tracer != null and companion_tracer.visible:
			if since_shot >= PARTNER_TRACER_TIME:
				companion_tracer.hide()
				companion_pulse.hide()
			else:
				var travel := clampf(since_shot / 0.14, 0.0, 1.0)
				# The scaled local Z axis spans the full shot, with its muzzle at +0.5.
				companion_pulse.position = companion_tracer.position + companion_tracer.basis.z * (0.5 - travel)
				companion_pulse.scale = Vector3.ONE * (0.65 + kick * 0.6)
				var width := lerpf(0.016, 0.075, kick)
				companion_tracer.scale = Vector3(width, width, companion_tracer.scale.z)
	if ridge != null:
		ridge.sync(sim, dt)
	for view in round_views:
		view.sync(sim.volleys, aim_zoom)
	if arc_bolt != null and arc_bolt.visible and sim.time >= arc_until:
		arc_bolt.visible = false
	for fuse: Dictionary in sim.fuses:
		var mark: MeshInstance3D = hazard_marks.get("fuse%d" % fuse["id"])
		if mark != null:
			var material := mark.mesh.material as ShaderMaterial
			material.set_shader_parameter("fuse_remaining", clampf(float(fuse["fuse"]) / float(sim.rule["fuse"]), 0.0, 1.0))
	_aim_camera()
	var frustum: Array[Plane] = []
	var time := sim.time
	var observer := sim.pos
	var windup := float(sim.cfg["windup"])
	var warned := not warnings.is_empty()
	var operation = sim.fieldwork.operation() if sim.working_route() else null
	for e in sim.enemies:
		var id: int = e["id"]
		var actor: CreatureView = sprites.get(id)
		if actor == null:
			_enemy_sprite(e)
			actor = sprites[id]
		var awake: bool = e["awake"]
		# A hostile that has not stirred only keeps its clock, unless it is new or a shield
		# flash is fading on it.
		if not awake and actor.last_time >= 0.0 and actor.shield_until < 0.0:
			actor.last_time = time
		else:
			if frustum.is_empty():
				frustum = camera.get_frustum()
			var sabotaging: bool = operation != null and e.get("field_station", -1) == sim.fieldwork.index and e.get("sabotage_windup", 0.0) > 0.0
			var target: Vector2 = operation.at if sabotaging else observer
			actor.update_pose(e, time, target, 1.1 if sabotaging else windup, frustum)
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
	if wild_actor != null:
		_sync_wild(dt)
	var beacon_mat := beacon_ring.mesh.material as ShaderMaterial
	var charge := clampf(sim.extract_progress / float(sim.cfg["extract_seconds"]), 0.0, 1.0)
	beacon_signal.set_shader_parameter("phase", sim.time)
	beacon_signal.set_shader_parameter("charge", charge)
	beacon_dish.rotation.y = sim.time * 0.63 + charge * TAU
	beacon_mat.set_shader_parameter("tint", Color(SHOT_COLOR, 0.58 + sin(sim.time * 3.0) * 0.10 + charge * 0.31))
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
		if fx.get("retiring", false):
			fx["node"].scale = Vector3.ONE * maxf(0.001, smoothstep(0.0, 0.6, fx["life"]))
		if fx["life"] <= 0.0:
			fx["node"].queue_free()
			effects.erase(fx)


## All run input is read before the GUI: the game's root control would otherwise swallow mouse
## motion and clicks, and a focused button would take Space.
func _input(event: InputEvent) -> void:
	if not started or sim.state != "playing":
		return
	if event is InputEventKey:
		if event.pressed and not event.echo and event.keycode == KEY_ESCAPE:
			if overlay == null:
				_pause()
			else:
				_resume()
			get_viewport().set_input_as_handled()
		elif overlay == null:
			var code: int = event.physical_keycode if event.physical_keycode != 0 else event.keycode
			keys[code] = event.pressed
			if event.pressed and not event.echo and code == KEY_SPACE:
				dash_queued = true
			get_viewport().set_input_as_handled()
	elif overlay != null:
		return
	elif event is InputEventMouseMotion:
		if Input.mouse_mode == Input.MOUSE_MODE_CAPTURED and not paused:
			var motion: Vector2 = event.screen_relative.limit_length(160.0) * MOUSE_TURN * Game.look_speed() * lerpf(1.0, 0.52, aim_zoom)
			sim.look(motion.x, -motion.y)
		get_viewport().set_input_as_handled()
	elif event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_RIGHT and sim.weapon.has("scope_fov") and not paused:
		keys[MOUSE_BUTTON_RIGHT] = event.pressed
		get_viewport().set_input_as_handled()
	elif event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT and not paused:
		if event.pressed and Input.mouse_mode != Input.MOUSE_MODE_CAPTURED:
			Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
		keys[KEY_MOUSE_FIRE] = event.pressed
		get_viewport().set_input_as_handled()


func _exit_tree() -> void:
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE


# --- Overlays ---------------------------------------------------------------------

func _panel(title: String, color: Color) -> Control:
	if overlay != null:
		overlay.queue_free()
	keys.clear()
	dash_queued = false
	locked = false
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	overlay = Control.new()
	overlay.mouse_filter = Control.MOUSE_FILTER_STOP
	add_child(UI.place(overlay, 0, 0, 640, 360))
	overlay.add_child(UI.place(UI.rect(Color(0.01, 0.025, 0.04, 0.72)), 0, 0, 640, 360))
	overlay.add_child(UI.place(UI.panel(), 156, 84, 328, 192))
	overlay.add_child(UI.place(UI.label(title, 14, UI.TEXT), 172, 96, 296, 20))
	UI.rule(overlay, 172, 122, 296, color)
	return overlay


func _intro() -> Armory:
	var armory := Armory.new()
	armory.weapons = sim.cfg["weapons"]
	armory.weapon = sim.weapon
	armory.region = region
	armory.rule = sim.rule
	armory.rescue_mission = sim.rescue_mission
	armory.mission = sim.mission
	armory.elapsed_at_entry = float(params.get("armory_elapsed", 0.0))
	armory.launch.connect(_begin)
	armory.back.connect(_leave)
	armory.change_region.connect(func(next: String):
		main.goto("scavenge", {"region": next, "seed": run_seed, "armory_elapsed": armory.wheel.elapsed}))
	overlay = armory
	add_child(UI.place(armory, 0, 0, 640, 360))
	_look_control(armory, 277, 350, 213)
	return armory


func _look_control(box: Control, y: float, x := 172.0, width := 296.0) -> void:
	box.add_child(UI.place(UI.label("Mouse sensitivity", 8, UI.DIM), x, y, 91, 15))
	var readout := UI.label("%.2fx" % Game.look_speed(), 8, UI.TEXT)
	readout.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	box.add_child(UI.place(readout, x + width - 33, y, 33, 15))
	var slider := HSlider.new()
	slider.min_value = 0.25
	slider.max_value = 2.5
	slider.step = 0.05
	slider.value = Game.look_speed()
	slider.value_changed.connect(func(value: float):
		Game.set_look_speed(value)
		UI.set_text(readout, "%.2fx" % value)
	)
	box.add_child(UI.place(slider, x + 94, y, width - 132, 15))


## Load the chosen model while the field is being prepared, before the first combat frame.
## The browser build fetches it first: SET OUT waits meanwhile, and a companion whose model
## cannot be had stays behind.
func _prepare_companion(armory: Armory) -> void:
	if companion_actor != null:
		companion_actor.queue_free()
		companion_actor = null
	sim.companion = Game.machine_by_id(armory.companions.get_selected_id())
	companion_choice += 1
	if not sim.companion.is_empty():
		armory.set_companion_ready(false)
		var choice := companion_choice
		var family := WildView.family_of(Game.model(sim.companion["model"]))
		wild_packs.fetch(family)
		if wild_packs.fetching(family):
			while wild_packs.fetching(family):
				await wild_packs.settled
			if choice != companion_choice:
				return
		if WildPacks.has(family):
			var flank := sim.companion_flank()
			sim.companion_at = flank if flank.is_finite() else sim.start_pos()
			companion_actor = WildView.new(Game.model(sim.companion["model"]), sim.companion_at, sim.level, true)
			companion_actor.skin.set_shader_parameter("equipped_partner", true)
			world.add_child(companion_actor)
			# A portrait measures its artwork the first time it is drawn. Draw the partner's once
			# in a viewport that is never shown, so the first frame of the expedition does not wait.
			var rehearsal := SubViewport.new()
			rehearsal.size = Vector2i(26, 26)
			rehearsal.render_target_update_mode = SubViewport.UPDATE_ONCE
			var portrait := UI.portrait(sim.companion["model"], 26, int(sim.companion["level"]))
			rehearsal.add_child(portrait)
			add_child(rehearsal)
			if DisplayServer.get_name() != "headless":
				await RenderingServer.frame_post_draw
			rehearsal.queue_free()
			if choice != companion_choice:
				return
		else:
			sim.companion = {}
	armory.set_companion_ready(true)


func _begin() -> void:
	if not (overlay is Armory) or overlay.deploy.disabled:
		return
	if not sim.companion.is_empty():
		Game.save["field_companion"] = sim.companion["id"]
		var mesh := BoxMesh.new()
		mesh.size = Vector3.ONE
		mesh.material = _unshaded(PARTNER_COLOR)
		companion_tracer = MeshInstance3D.new()
		companion_tracer.mesh = mesh
		companion_tracer.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		companion_tracer.hide()
		world.add_child(companion_tracer)
		var pulse := SphereMesh.new()
		pulse.radius = 0.105
		pulse.height = 0.21
		pulse.radial_segments = 8
		pulse.rings = 4
		pulse.material = _unshaded(PARTNER_COLOR.lightened(0.78))
		companion_pulse = MeshInstance3D.new()
		companion_pulse.mesh = pulse
		companion_pulse.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		companion_pulse.hide()
		world.add_child(companion_pulse)
		_hud_panel(Rect2(10, 279, 126, 32), PARTNER_COLOR)
		var portrait := UI.portrait(sim.companion["model"], 26, int(sim.companion["level"]))
		portrait.mouse_filter = Control.MOUSE_FILTER_IGNORE
		hud.add_child(UI.place(portrait, 13, 282, 26, 26))
		hud.add_child(UI.place(UI.label(sim.companion["name"], 10, UI.TEXT), 42, 280, 90, 15))
		companion_status = UI.label("Covering you", 8, Color.WHITE)
		companion_status.modulate = UI.DIM
		hud.add_child(UI.place(companion_status, 42, 295, 90, 13))
	hud.show()
	started = true
	_close_overlay()
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED


func _close_overlay() -> void:
	if overlay != null:
		overlay.queue_free()
	overlay = null


func _pause() -> void:
	var box := _panel("PAUSED", UI.ACCENT)
	box.add_child(UI.place(UI.wrap_label("Cells collected: %d. Turning back keeps %d of them." % [sim.cells, floori(sim.cells * float(Game.scavenge["death_keep"]))], 296, 8, UI.DIM), 172, 134, 296, 30))
	_look_control(box, 172)
	if sim.weapon_rank > 0:
		var ammo: Dictionary = sim.weapon["upgrades"][sim.weapon_rank - 1]
		box.add_child(UI.place(UI.wrap_label("%s  ·  %s" % [ammo["name"], ammo["tip"]], 296, 8, UI.WARN), 172, 201, 296, 31))
	box.add_child(UI.place(UI.button("Turn back", _abandon, 9), 172, 242, 120, 22))
	box.add_child(UI.place(UI.primary(UI.button("RESUME", _resume, 10)), 348, 240, 120, 24))


func _resume() -> void:
	_close_overlay()
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED


func _abandon() -> void:
	sim.abandon()
	_finish()


func _finish() -> void:
	var res: Dictionary = sim.result()
	if not banked:
		banked = true
		Game.bank_scavenge(res, region)
	var titles := {"extracted": "EXTRACTED", "dead": "OVERRUN", "abandoned": "TURNED BACK"}
	if res["field_mission"] != "":
		titles["extracted"] = "CHAPTER %d · %s" % [sim.mission["chapter"], sim.mission["name"]]
	var box := _panel(String(titles.get(res["state"], "RUN OVER")), UI.GOOD if res["state"] == "extracted" else UI.BAD)
	var found := String(res["creature"])
	var lines := "Cells collected: %d\nCells kept: %d\nCreatures defeated: %d\nTime: %d:%02d" % [res["cells"], res["kept"], res["kills"], int(res["time"]) / 60, int(res["time"]) % 60]
	box.add_child(UI.place(UI.wrap_label(lines, 174, 9, UI.TEXT), 172, 134, 174, 64))
	box.add_child(UI.place(UI.label("Reactor cells banked: %d" % Game.cells(), 9, UI.CHARGE), 172, 202, 174, 14))
	if found != "":
		var rescued := CompanionReveal.new()
		rescued.model = found
		box.add_child(UI.place(rescued, 350, 130, 118, 87))
		var message := "The surveyor and %s made it back to camp." if res["survivor"] else "%s made it out with you."
		var label := UI.label(message % Game.model_name(found), 8, UI.GOOD)
		box.add_child(UI.place(label, 172, 222, 296, 12))
	elif res["survivor"]:
		box.add_child(UI.place(UI.label("The surveyor made it back to camp.", 8, UI.GOOD), 172, 218, 296, 12))
	elif bool(res["calmed"]):
		box.add_child(UI.place(UI.label("The creature you calmed fled back into the dark.", 8, UI.WARN), 172, 218, 296, 12))
	if res["field_mission"] != "":
		box.add_child(UI.place(UI.label("At Wreck Camp · " + String(sim.mission.keepsake), 8, UI.ACCENT), 172, 242, 174, 18))
	box.add_child(UI.place(UI.primary(UI.button("MEET CREATURE" if found != "" else "BACK TO CAMP", _leave, 10)), 348, 240, 120, 24))


func _leave() -> void:
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	main.goto("hub", {"show_camp": sim.state == "extracted"})
