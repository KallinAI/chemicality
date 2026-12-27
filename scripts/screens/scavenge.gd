extends Control
## Both field views share one simulation and project the same line of sight.

## Let a mode populate its own scenery before the browser rehearses materials.
signal field_built

const Perf = preload("res://scripts/performance.gd")
const UI = preload("res://scripts/ui.gd")
const FieldCues = preload("res://scripts/scavenge/field_cues.gd")
const Visuals = preload("res://scripts/visuals.gd")
const Sim = preload("res://scripts/scavenge/sim.gd")
const Sfx = preload("res://scripts/scavenge/sfx.gd")
const WildView = preload("res://scripts/scavenge/wild_view.gd")
const CompanionTrail = preload("res://scripts/scavenge/companion_trail.gd")
const Terrain = preload("res://scripts/scavenge/terrain.gd")
const RidgeView = preload("res://scripts/scavenge/ridge_view.gd")
const CreatureView = preload("res://scripts/scavenge/creature_view.gd")
const SpitView = preload("res://scripts/scavenge/spit_view.gd")
const CompanionReveal = preload("res://scripts/screens/companion_reveal.gd")

const FieldLighting = preload("res://scripts/scavenge/field_lighting.gd")
const REACTOR_CELL = preload("res://assets/art/scavenge/field/reactor-cell.glb")
const RELAY_MODEL = preload("res://assets/art/scavenge/field/weapon-press.glb")
const RESCUE_COLOR := Color("#a8f6d1")
const EchoResponse = preload("res://scripts/scavenge/echo_response.gd")
const FlightRecord = preload("res://scripts/presentation/flight_record.gd")
const FieldRadio = preload("res://scripts/presentation/field_radio.gd")
const CrashFlight = preload("res://scripts/scavenge/crash_flight.gd")
const Briefing = preload("res://scripts/scavenge/field_briefing.gd")
const FieldPreparation = preload("res://scripts/scavenge/field_preparation.gd")
const WildPacks = preload("res://scripts/scavenge/wild_packs.gd")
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
## Burning puddles (corrosive regions) on the ground.
const ACID := Color("#b7f25a")
const MAX_SIM_STEP := 0.05
const MAX_FRAME_TIME := 0.10
## A held command repeats as soon as the companion is ready.
const KEY_MOUSE_FIRE := -1

var main
var params := {}
const Expedition = preload("res://scripts/scavenge/expedition.gd")
const BondStop = preload("res://scripts/scavenge/bond_stop.gd")
var trip: Expedition
var bonus_label: Label
var boss_label: Label
var boss_meter: ColorRect
var boss_track: ColorRect
## Settings sets this while it's open (main.open_settings).
var paused := false

var sim: Sim
var run_seed: int
var aim_zoom := 0.0
var relay_rings: Array[MeshInstance3D] = []
var sfx: Sfx
var region := ""
var region_col := Color.WHITE
var camera: Camera3D
var shoulder := ShoulderCamera.new()
var pilot: PilotView
var cheer_box := UI.sb(Color("#fff6dc"), Color("#13222c"))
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
var hud: Control
var effects_layer: Control
var minimap: Control
var minimap_tiles: Control
var minimap_cell := Vector2i(-1, -1)
var route_field := PackedInt32Array()
var route_end := Vector2i(-1, -1)
var route_revision := -1
var map_trail := PackedVector2Array()
var route_turn := Vector2.INF
var pad_label: Label
var upgrade_panel: Panel
var upgrade_title: Label
var upgrade_detail: Label
var upgrade_until := 0.0
var overlay: Control
var field_radio: FieldRadio
var echo_response: EchoResponse
var camp_chapter := 0
var operation_notice_until := 0.0
var toast: Label
var toast_time := 0.0
var cells_label: Label
var pistol_status: Label
var heat_meter: ColorRect
var pistol_target := Vector3.ZERO
var hp_label: Label
var displayed_hp := -1.0
var objective_panel: Panel
var objective: Label
var objective_detail: Label
var uplink_bar: Control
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
var free_look := false # Wilds can aim while the browser defers mouse capture.
var started := false
var banked := false
var step_phase := 0.0
var sway := 0.0
var warnings := {}
var dive_warnings: Array[Vector2] = []
var dash_queued := false
var attack_queued := false
var call_trail: CompanionTrail
var call_label: Label
var call_meter: ColorRect
var call_color: Color
var dash_pulse_until := -1.0
## Ground markings for region hazards (bursting bodies, puddles) by id, and the extraction zone.
var hazard_marks := {}
var hold_ring: MeshInstance3D
var impact_light: OmniLight3D
var impact_until := -1.0
var arc_bolt: MeshInstance3D
var arc_until := 0.0
var marker := 0.0
var marker_kill := false
var marker_crit := false
## The last hit landed on a shield (shielded regions), drawn in the shield color.
var marker_shield := false
var guardian_seen := false
var wild_actor: WildView
const PARTNER_COLOR := Color("#60f3d0")
const CompanionCast = preload("res://scripts/scavenge/companion_cast.gd")
var companion_actor: WildView
var companion_cast: CompanionCast
var support_actor: WildView
var support_cast: CompanionCast
var support_shot_at := -10.0
var support_color: Color
var lead_card: PartnerCard
var support_card: PartnerCard
var special: LeadSpecial
var companion_shot_at := -10.0
var companion_report_until := -1.0
var companion_idle := 0.0
var companion_greet_at := -10.0
var touchdown := false
var flight: CrashFlight
var landing_hull: Node3D
var power_pack := Vector2.INF
var tapping := 0
var next_tap := 0.0
var wild_packs: WildPacks
## Counts briefing choices, so a model that arrives late cannot replace a newer choice.
var companion_choice := 0
var briefing_at := 0
var model_wait_usec := 0
var field_ready_at := 0
const FieldworkView = preload("res://scripts/scavenge/fieldwork_view.gd")
var station_view: FieldworkView
var ridge: RidgeView
var beacon_dish: Node3D
var beacon_signal: ShaderMaterial
var solid_bounds: Dictionary[MeshInstance3D, AABB] = {}
var solid_meshes: Dictionary[MeshInstance3D, TriangleMesh] = {}
var terrain_faces: Array[TriangleMesh] = []
var terrain_bounds: Array[AABB] = []
var terrain_sectors: Dictionary[Vector4i, PackedInt32Array] = {}
var wild_ring: MeshInstance3D
var wild_glow: Color
var startled_until := 0.0
var settled_at := -10.0
var beacon_ring: MeshInstance3D
var seen := PackedByteArray()
static var _burst_mesh: BoxMesh
static var _web_lighting := {}
static var _web_combat_warmed := false
static var _web_shield_warmed := false
static var _warmed_surfaces := {}


func _ready() -> void:
	trip = params.get("run")
	region = params.region
	var reg := Game.region(region)
	var tid := String(reg.get("type", ""))
	region_col = Game.type_color(tid) if tid != "" else UI.ACCENT
	run_seed = params.seed
	var order: Dictionary = params.order
	touchdown = params.get("touchdown", false)
	var config := Game.scavenge
	if touchdown:
		config = config.merged(config.touchdown, true)
	var sim_started := Time.get_ticks_usec()
	Perf.mark("scavenge.simulation")
	sim = Sim.new(config, run_seed, tid, Game.region_tier(region), params.wild, params.place_pod, order, params.discover_rescue)
	if touchdown:
		sim.mission = {"goal": "caches", "target": 1}
		sim.relays.clear()
		power_pack = sim.start_pos() + sim.forward() * 8.0
		sim._add_pickup("cache", power_pack, 24)
	Perf.elapsed("scavenge.simulation_ready", sim_started)
	sim.mission_id = params.order_id if not order.is_empty() else ""
	seen.resize(sim.level.size * sim.level.size)
	var briefing := _intro()
	briefing_at = Time.get_ticks_usec()
	briefing.ready_to_launch.connect(_record_load, CONNECT_ONE_SHOT)
	if trip != null and trip.sector > 0 and not OS.has_feature("web"):
		briefing.ready_to_launch.connect(_begin, CONNECT_ONE_SHOT | CONNECT_DEFERRED)
	sfx = Sfx.new()
	add_child(sfx)
	preparation = FieldPreparation.new()
	add_child(preparation)
	preparation.progress.connect(briefing.field_status.set_text)
	preparation.progress.connect(func(message: String): Perf.mark("scavenge.preparation", {"step": message}))
	wild_packs = main.wild_packs
	briefing.team_changed.connect(func():
		for id: int in [briefing.selected_id, briefing.support_id]:
			var member := Game.machine_by_id(id)
			if not member.is_empty():
				wild_packs.fetch(WildPacks.family_of(Game.model(member.model))))
	_prepare_field(tid, briefing)


func _prepare_field(tid: String, briefing: Briefing) -> void:
	# Paint the briefing before starting the terrain work.
	if not await preparation.next_frame():
		return
	var builder := Terrain.new()
	builder.grove.reduced_detail = params.light_field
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
	if not params.get("crossing", false):
		_beacon()
	_attack_relays()
	if sim.working_route():
		_map_route(sim.level.cell_at(sim.pos))
		sim.yaw = sim.pos.angle_to_point(route_turn if route_turn.is_finite() else sim.fieldwork.station())
		shoulder.frame(camera, sim, 0.0)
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
	grove = builder.grove
	preparation.progress.emit("Mapping cover…")
	terrain_faces = preparation.terrain_faces
	terrain_bounds = preparation.terrain_bounds
	if touchdown:
		landing_hull = terrain.get_node("GroundedLander")
	elif sim.rescue != Sim.Rescue.ABSENT or Game.save.get("survivor_home", false) or Game.cores() > 0:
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
	if not briefing.solo:
		_prepare_companion(briefing)
		briefing.team_changed.connect(_prepare_companion.bind(briefing))
		briefing.retry.connect(_prepare_companion.bind(briefing))
	if not sim.wild.is_empty():
		# The creature shaders have their own samples, so a late download needn't
		# block rehearsal of the terrain, pilot or combat effects.
		_wild_node()
	Perf.mark("scavenge.hud")
	_build_hud()
	hud.hide()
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
	if _waiting_for_creatures(briefing):
		preparation.progress.emit("Waiting for creatures…")
		var waiting_since := Time.get_ticks_usec()
		while _waiting_for_creatures(briefing):
			if not await preparation.next_frame():
				return
		model_wait_usec = Time.get_ticks_usec() - waiting_since
	if wild_actor != null and wild_actor.first:
		_sync_wild(0.0)
	world_view.size = play_size
	world_view.get_parent().show()
	_set_world_rendering(false)
	# Render the same shoulder view behind the briefing and on the first live frame.
	shoulder.reset()
	_present_camera(0.0)
	if not await preparation.draw_view():
		return
	Perf.mark("scavenge.deploy_ready")
	field_ready_at = Time.get_ticks_usec()
	briefing.finish_preparation()
	preparation.queue_free()
	preparation = null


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
	var light_start: bool = params.light_field
	var render_scale := 1.0 if light_start else minf(resolution_limit, 2.0)
	if params.get("crossing", false):
		# Start at the display resolution (up to 1080p). The usual frame
		# budget can step down from here on smaller GPUs.
		render_scale = resolution_limit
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
	if params.get("crossing", false):
		world_view.anisotropic_filtering_level = Viewport.ANISOTROPY_8X
	# Only shader preparation draws here until the first playable view is ready.
	world_view.size = Vector2i(160, 90)
	world_view.msaa_3d = Viewport.MSAA_DISABLED if light_start else Viewport.MSAA_2X
	world_view.canvas_item_default_texture_filter = Viewport.DEFAULT_CANVAS_ITEM_TEXTURE_FILTER_NEAREST
	container.add_child(world_view)
	world_view.render_target_update_mode = SubViewport.UPDATE_DISABLED
	world = Node3D.new()
	world_view.add_child(world)
	call_trail = CompanionTrail.new()
	world.add_child(call_trail)
	var shadows := not light_start
	var occlusion := render_scale >= 1.5
	if prepare_web_draws:
		# The browser caches warmed surfaces across fields. Changing either
		# lighting mode invalidates those programs on the first turn past cover.
		if _web_lighting.is_empty():
			_web_lighting = {"shadows": shadows, "occlusion": occlusion}
		shadows = _web_lighting.shadows
		occlusion = _web_lighting.occlusion
	var climate := maxi(0, Visuals.ORDER.find(tid))
	field_environment = FieldLighting.build(world, climate, sim.forward(), shadows, params.get("crossing", false))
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
	# Both relay dishes turn during play. Trace their current transforms directly.
	for moving: Node3D in [beacon_dish, ridge.dish if ridge != null else null]:
		if moving != null and (piece == moving or moving.is_ancestor_of(piece)):
			return
	solid_bounds[piece] = (piece.global_transform * piece.get_aabb()).grow(0.002)


## The camera casts several short rays per frame. Reuse the list of terrain
## sectors in their part of the map, never a hit or a moving dish's transform.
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
		var trail := CompanionTrail.new()
		trail.multimesh.set_instance_transform(0, Transform3D(Basis.IDENTITY, Vector3(0, 1, 0)))
		trail.multimesh.visible_instance_count = 1
		samples.add_child(trail)
		samples.add_child(_spark_burst(Vector3(0.6, 0.7, 1.5), SHOT_COLOR, 3, 0.06, 2.0))
		if not await preparation.draw_view():
			return
		impact_light.show()
	_web_combat_warmed = true
	impact_light.light_energy = 0.0
	samples.queue_free()
	shoulder.frame(camera, sim, 0.0)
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
	shoulder.frame(camera, sim, 0.0)
	# The overhead pass covers distant surfaces and the material samples
	# cover local lights. Only the spawn and its equipment need a close pass.
	await preparation.draw_view()


func _add_web_effect_samples(samples: Node3D) -> void:
	var cast := CompanionCast.new("", Color.WHITE)
	cast.prepare_sample(Vector3(0, 0.9, 1.0))
	samples.add_child(cast)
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
	# visible surface in the prewarm before the companion model arrives.
	var sculpt_skin := ShaderMaterial.new()
	sculpt_skin.shader = WildView.SCULPT_SKIN
	var materials := [sculpt_skin]
	if beacon_signal != null:
		materials.append(beacon_signal)
	for i in materials.size():
		Perf.mark("scavenge.warm_effect", {"effect": ["sculpt_skin", "beacon"][i]})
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
				var delay := _fall_delay(kill)
				falling_cells[p["id"]] = {"from": from, "to": at,
					"release": sim.time + delay + CreatureView.FALL_TIME[kind] * CreatureView.IMPACT_PHASE,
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


func _attack_relays() -> void:
	for i in sim.relays.size():
		var at := sim.relays[i]
		var press := Terrain.instrument(RELAY_MODEL)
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
	route_turn = Vector2.INF
	var active := sim.active_relay()
	for i in relay_rings.size():
		var lit := i == active
		var mat := relay_rings[i].mesh.material as ShaderMaterial
		mat.set_shader_parameter("tint", UI.WARN if lit else Color(UI.DIM, 0.35))


func _record_load() -> void:
	var ready := Time.get_ticks_usec()
	var requested: int = params.requested_at
	var late_model := ready - field_ready_at
	main.last_field_load = {
		"total": (ready - requested) / 1e6,
		"open": (briefing_at - requested) / 1e6,
		"field": (field_ready_at - briefing_at - model_wait_usec) / 1e6,
		"creatures": (model_wait_usec + late_model) / 1e6,
	}
	Perf.mark("scavenge.ready", main.last_field_load)


func _waiting_for_creatures(briefing: Briefing) -> bool:
	return (not briefing.companion_ready and briefing.unavailable.is_empty()) or (not sim.wild.is_empty() and wild_actor == null)


## The browser build fetches the creature's model first. If it cannot be had, the run goes on
## without a wild creature.
func _wild_node() -> void:
	var model := Game.model(String(sim.wild["model"]))
	var family := WildPacks.family_of(model)
	while wild_packs.fetching(family):
		if not await preparation.next_frame():
			return
	if not WildPacks.has(family):
		sim.wild = {}
		return
	var at: Vector2 = sim.wild["pos"]
	wild_actor = WildView.new(model, at, sim.level)
	wild_actor.skin.set_shader_parameter("shoulder_view", true)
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


## A short spray at a companion strike or chassis impact.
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
	var tint := SHOT_COLOR if ev.get("pistol", false) else call_color
	# Keep one light at the center when a bloom catches several creatures.
	var primary := sim.time + 0.12 > impact_until or crit
	if primary:
		impact_until = sim.time + 0.12
		impact_light.position = at + (Vector3.UP if floor_hit else at.direction_to(camera.position)) * 0.24
		impact_light.light_color = tint.lightened(0.28 if crit else 0.0)
		impact_light.omni_range = 2.5 if crit else 1.65
	if rock:
		var spray := Vector3.UP if floor_hit else (at.direction_to(camera.position) + Vector3.UP * 0.8).normalized()
		_burst(at, Color("#b79f84"), 7 if floor_hit else 4, 0.048, 2.05, spray, 54.0)
		if primary:
			sfx.play("step_right" if floor_hit else "step_left", 0.19 / (1.0 + at.distance_to(camera.position) * 0.18), 1.65)
	else:
		_burst(at, UI.WARN if crit else tint, 11 if crit else 6, 0.041, 2.2)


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


# --- HUD ----------------------------------------------------------------------

func _build_hud() -> void:
	hud = Control.new()
	hud.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(UI.place(hud, 0, 0, 640, 360))
	effects_layer = Control.new()
	effects_layer.mouse_filter = Control.MOUSE_FILTER_IGNORE
	cheer_box.set_corner_radius_all(11)
	cheer_box.set_border_width_all(2)
	effects_layer.draw.connect(_draw_effects)
	hud.add_child(UI.place(effects_layer, 0, 0, 640, 360))
	var location := String(Game.region(region).get("name", "Wilds")).to_upper()
	if trip != null:
		location = "%02d    /    %s      ·      %d / 5    %s" % [trip.tier+1, String(trip.info.name).to_upper(), trip.sector+1, "Extraction" if trip.final_field() else sim.mission.name]
		bonus_label = UI.outlined(UI.label("", 8, UI.ACCENT), 2)
		hud.add_child(UI.place(bonus_label, 14, 23, 320, 14))
		boss_label = UI.outlined(UI.label("", 10, UI.TEXT), 2)
		boss_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		hud.add_child(UI.place(boss_label, 189, 39, 262, 16))
		boss_track = UI.rect(UI.PANEL_DARK)
		hud.add_child(UI.place(boss_track, 207, 57, 226, 5))
		boss_meter = UI.rect(UI.BAD)
		boss_track.add_child(UI.place(boss_meter, 1, 1, 224, 3))
	elif sim.mission.has("chapter"):
		location = "%02d  /  %s  ·  %s" % [sim.mission.chapter, String(sim.mission.name).to_upper(), location]
	hud.add_child(UI.place(UI.outlined(UI.label(location, 8, region_col.lightened(0.48)), 3), 14, 8, 376, 14))
	objective_panel = Panel.new()
	objective_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var plate := UI.sb(Color("#09151fee"), Color("#385967"))
	plate.border_width_bottom = 1
	objective_panel.add_theme_stylebox_override("panel", plate)
	hud.add_child(UI.place(objective_panel, 144, 311, 352, 39))
	objective = UI.wrap_label("", 332, 11, Color.WHITE)
	objective.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	objective.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	objective_panel.add_child(UI.place(objective, 10, 3, 332, 17))
	objective_detail = UI.label("", 9, RESCUE_COLOR)
	objective_detail.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	objective_detail.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	objective_panel.add_child(UI.place(objective_detail, 10, 20, 332, 14))
	uplink_bar = Control.new()
	uplink_bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
	uplink_bar.draw.connect(_draw_uplink)
	objective_panel.add_child(UI.place(uplink_bar, 10, 34, 332, 4))
	_hud_panel(Rect2(522, 8, 108, 124), UI.ACCENT)
	pad_label = UI.label("", 7, UI.WARN)
	pad_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	hud.add_child(UI.place(pad_label, 524, 114, 104, 13))
	upgrade_panel = Panel.new()
	upgrade_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	upgrade_panel.add_theme_stylebox_override("panel", UI.sb(Color("#282319"), UI.WARN))
	hud.add_child(UI.place(upgrade_panel, 10, 63, 287, 37))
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
		_hud_panel(Rect2(10, 125, 126, 36), UI.WARN)
		hud.add_child(UI.place(UI.label("EXPOSURE", 7, UI.DIM), 19, 128, 56, 12))
		exposure_status = UI.label("", 7, UI.TEXT)
		exposure_status.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
		hud.add_child(UI.place(exposure_status, 75, 128, 51, 12))
		exposure_gauge = Control.new()
		exposure_gauge.mouse_filter = Control.MOUSE_FILTER_IGNORE
		exposure_gauge.draw.connect(_draw_exposure)
		hud.add_child(UI.place(exposure_gauge, 19, 144, 108, 7))

	_hud_panel(Rect2(526, 279, 104, 32), SHOT_COLOR)
	hud.add_child(UI.place(UI.label("ARC PISTOL", 8, UI.TEXT), 535, 282, 53, 13))
	pistol_status = UI.label("", 7, UI.TEXT)
	pistol_status.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	hud.add_child(UI.place(pistol_status, 585, 282, 36, 13))
	hud.add_child(UI.place(UI.rect(UI.BORDER), 535, 298, 86, 5))
	heat_meter = UI.rect(SHOT_COLOR)
	hud.add_child(UI.place(heat_meter, 535, 298, 0, 5))

	_hud_panel(Rect2(526, 314, 104, 36), UI.CHARGE)
	hud.add_child(UI.place(UI.label("CELLS", 7, UI.DIM), 536, 319, 50, 12))
	cells_label = UI.label("", 16, UI.CHARGE)
	cells_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	hud.add_child(UI.place(cells_label, 568, 320, 51, 22))
	field_radio = FieldRadio.new()
	hud.add_child(field_radio)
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


func _cheer_anchor() -> Vector2:
	if not _showing_pilot() or overlay != null or aim_zoom > 0.25:
		return Vector2.INF
	var crown := pilot.helmet.to_global(Vector3.UP * 0.37)
	if camera.is_position_behind(crown):
		return Vector2.INF
	var anchor := _project(crown) + Vector2(7, -3)
	# Leave the reticle, compass and field radio readable when the camera hugs cover.
	if not Rect2(45, 64, 487, 208).has_point(anchor) or Rect2(anchor - Vector2(35, 67), Vector2(150, 90)).has_point(reticle):
		return Vector2.INF
	if anchor.y < 179.0 and anchor.x > 435.0:
		return Vector2.INF
	return anchor


func _draw_cheer() -> void:
	if pilot == null or sim.time >= pilot.cheer_at + PilotView.CHEER_DURATION:
		return
	var tip := _cheer_anchor()
	if not tip.is_finite():
		return
	var age := sim.time - pilot.cheer_at
	var pop := smoothstep(0.0, 0.12, age) + 0.08 * sin(PI * clampf((age - 0.08) / 0.18, 0.0, 1.0))
	pop *= 1.0 - smoothstep(PilotView.CHEER_DURATION - 0.18, PilotView.CHEER_DURATION, age)
	if pop < 0.03:
		return
	var font := ThemeDB.fallback_font
	var caption := pilot.cheer_text
	var width := ceilf(font.get_string_size(caption, HORIZONTAL_ALIGNMENT_LEFT, -1, 11).x) + 23.0
	var paper := cheer_box.bg_color
	var ink := cheer_box.border_color
	var rect := Rect2(-12, -32, width, 24)
	tip.y -= 4.0 * smoothstep(0.0, 0.42, age)
	effects_layer.draw_set_transform(tip.round(), 0.0, Vector2.ONE * pop)
	effects_layer.draw_style_box(cheer_box, rect)
	var tail := PackedVector2Array([Vector2(2, -10), Vector2.ZERO, Vector2(12, -10)])
	effects_layer.draw_colored_polygon(tail, paper)
	effects_layer.draw_polyline(tail, ink, 2.0, true)
	effects_layer.draw_string(font, rect.position + Vector2(1, 16), caption, HORIZONTAL_ALIGNMENT_CENTER, width, 11, ink)
	var rays := rect.end - Vector2(2, 22)
	for i in 3:
		var ray := Vector2.RIGHT.rotated(-1.25 + i * 0.55)
		var end := rays + ray * (11.0 + float(i == 1) * 3.0 + 1.4 * sin(age * 9.0))
		effects_layer.draw_line(rays + ray * 3.0, end, ink, 4.0, true)
		effects_layer.draw_line(rays + ray * 3.5, end - ray * 0.5, UI.WARN, 2.0, true)
	effects_layer.draw_set_transform(Vector2.ZERO, 0.0)


## Crosshair, hit markers, the health bar, extraction progress, and red edges when hurt (strongest
## on the side the hit came from).
func _draw_effects() -> void:
	if sim.time - sim.last_shot < 0.11:
		_draw_pistol_shot()
	_draw_cheer()
	if sim.dynamics != null:
		FieldCues.draw(self)
	_draw_waypoint()
	var c := reticle
	var cross_col := Color(UI.TEXT, 0.92)
	if special != null and special.charge < 1.0:
		effects_layer.draw_arc(c, 10, -PI/2, -PI/2 + TAU * special.charge, 32, call_color, 1.5, true)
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
	c = CROSSHAIR
	for direction in dive_warnings:
		var tip := c + direction * 65.0
		var side := direction.orthogonal() * 9.0
		var tail := tip - direction * 6.0
		var wings := PackedVector2Array([tail - side, tip, tail + side])
		effects_layer.draw_polyline(wings, Color("#15101b"), 5.0, true)
		effects_layer.draw_polyline(wings, UI.WARN, 2.5, true)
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


func _draw_vitals() -> void:
	var frac := clampf(sim.hp / sim.max_hp, 0.0, 1.0)
	var fill := UI.GOOD.lerp(UI.BAD, 1.0 - frac)
	for i in 12:
		var bounds := Rect2(i * 9, 0, 7, 7)
		vitals_bar.draw_rect(bounds, Color("#273844"))
		bounds.size.x *= clampf(frac * 12.0 - i, 0.0, 1.0)
		if bounds.size.x > 0:
			vitals_bar.draw_rect(bounds, fill)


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
		minimap.draw_polyline(map_trail, Color(RESCUE_COLOR if mission.is_finite() else UI.WARN, 0.84), 1.15)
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
		elif e["awake"] and e.kind == "shardwing":
			var p: Vector2 = e.pos / cell * px
			minimap.draw_polyline(PackedVector2Array([p + Vector2(-2.6, -1.2), p + Vector2(0, 1.1), p + Vector2(2.6, -1.2)]), UI.BAD, 1.5, true)
		elif e["awake"]:
			minimap.draw_circle(e["pos"] / cell * px, 1.2, UI.BAD)
	var me: Vector2 = sim.pos / lv.cell_size * px
	minimap.draw_line(me, me + sim.forward() * 5.0, UI.TEXT, 1.0)
	minimap.draw_circle(me, 1.8, UI.TEXT)
	minimap.draw_rect(Rect2(0, 0, 84, 84), UI.BORDER, false, 1.0)


func _mission_target() -> Vector2:
	if sim.returning != null:
		return sim.returning.goal
	if sim.dynamics != null and sim.dynamics.counter != null:
		return sim.dynamics.counter.goal
	if touchdown:
		return sim.exit_pos() if sim.mission_ready() else power_pack
	if sim.working_route():
		return sim.fieldwork.station()
	if sim.fieldwork != null and not sim.rescue_mission and not sim.fieldwork.active() and not sim.extracting:
		if sim.mission.goal == "guardian":
			for enemy: Dictionary in sim.enemies:
				if enemy.guardian:
					return enemy.pos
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
	route_turn = Vector2.INF
	var at := Vector2.INF if sim.relay_left > 0.0 and sim.fieldwork == null else _mission_target()
	if not at.is_finite():
		var pad := sim.active_relay()
		if pad >= 0:
			at = sim.relays[pad]
		elif not sim.in_extraction_zone():
			at = sim.exit_pos()
		else:
			call_trail.waypoints.clear()
			return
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
	if map_trail.size() >= 3 and not sim.level.line_of_sight(sim.pos, at):
		for index in range(1, mini(map_trail.size(), 6)):
			var bend := map_trail[index] * (sim.level.cell_size / px)
			if not sim.level.line_of_sight(sim.pos, bend):
				break
			route_turn = bend
	if not sim.companion.is_empty():
		call_trail.set_route(sim.level, map_trail, px)


func _draw_waypoint() -> void:
	var at := Vector2.INF if sim.relay_left > 0.0 and sim.fieldwork == null else _mission_target()
	if sim.returning != null or (sim.dynamics != null and sim.dynamics.counter != null):
		return
	var col := RESCUE_COLOR
	var nameplate := ""
	var height := 2.4
	if touchdown:
		if sim.extracting:
			return
		nameplate = "FIELD RADIO" if sim.mission_ready() else "POWER PACK"
		height = 2.3 if sim.mission_ready() else 1.0
	elif sim.working_route():
		nameplate = sim.fieldwork.steps[sim.fieldwork.index - int(sim.fieldwork.needs_restart)]["site"]
		var operation = sim.fieldwork.authored_operation()
		if operation != null:
			nameplate = ["RINGING FILAMENT", "WESTERN RESONATOR", "ECHO SHARD", "PORTABLE ANALYSER"][operation.beat]
			if operation.beat == 1 and operation.caller_waiting:
				nameplate = "WILD CALLER"
				height = 1.35
	elif at == sim.exit_pos():
		nameplate = "EXTRACTION"
	elif sim.fieldwork != null and not sim.rescue_mission and sim.mission.get("goal") == "guardian":
		nameplate = "GUARDIAN"
	elif at.is_finite():
		nameplate = "POD" if sim.rescue < Sim.Rescue.FOLLOW else ("FIELD RADIO" if sim.rescue < Sim.Rescue.EVACUATE else "EXTRACTION")
		if sim.rescue < Sim.Rescue.FOLLOW:
			height = 3.6
	else:
		var pad := sim.active_relay()
		if pad < 0:
			return
		at = sim.relays[pad]
		nameplate = "BOND PAD I" if pad == 0 else "BOND PAD II"
		col = UI.WARN
	var point := sim.level.on_floor(at, height)
	if sim.working_route() and not sim.fieldwork.needs_restart:
		if sim.fieldwork.in_passage() and sim.fieldwork.passage.started:
			return
		if sim.pos.distance_to(at) < 7.5 and (sim.fieldwork.operation() != null or sim.fieldwork.steps[sim.fieldwork.index].action == "sequence"):
			return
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
	var center := screen.round()
	if center.y < 154:
		center.x = minf(center.x, 465.0)
		if screen.x >= 520:
			screen.x = 514
		if center.x < 380.0 and upgrade_panel.visible:
			center.y = maxf(center.y, 114.0)
		else:
			center.y = maxf(center.y, 78.0)
	if absf(center.x - 320.0) < 70.0 and absf(center.y - 180.0) < 37.0:
		center.y = 141.0
	var origin := center - Vector2(52, 9)
	effects_layer.draw_string_outline(font, origin, caption, HORIZONTAL_ALIGNMENT_CENTER, 104, 8, 3, Color("#102028"))
	effects_layer.draw_string(font, origin, caption, HORIZONTAL_ALIGNMENT_CENTER, 104, 8, col)
	var tip := Vector2(screen.x, center.y)
	effects_layer.draw_polyline(PackedVector2Array([tip + Vector2(-4, -5), tip, tip + Vector2(4, -5)]), col, 1.5, true)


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
		exposure_gauge.draw_rect(Rect2(i * 11, 0, 9, 7), color if i < exposure_level else UI.BORDER)


func _direction(at: Vector2) -> String:
	var rel := angle_difference(sim.yaw, (at - sim.pos).angle())
	return "ahead" if absf(rel) < 0.4 else ("behind" if absf(rel) > 2.6 else ("right" if rel > 0.0 else "left"))


func _bearing(at: Vector2) -> String:
	return "%dm %s" % [roundi(sim.pos.distance_to(at)), _direction(at)]


func _update_hud() -> void:
	if support_card != null and sim.dynamics != null:
		var team := sim.dynamics.teamwork
		var caption := "Support  ·  Auto"
		if team.guard_until > sim.time:
			caption = "Shell guard"
		elif team.active(sim):
			caption = "Hit the diamond"
		elif team.ready_at > sim.time:
			caption = "Link  ·  %ds" % ceili(team.ready_at - sim.time)
		UI.set_text(support_card.status, caption)
	if call_label != null:
		var skill := Sim.field_skill(sim.companion.type)
		var ready := sim.call_cooldown <= 0.0
		var active := sim.call_left > 0.0
		var cooldown := Sim.BONDED_COOLDOWN if sim.wild.get("calmed", false) else Sim.CALL_COOLDOWN
		var fraction := sim.call_left / Sim.CALL_DURATION if active else 1.0 - sim.call_cooldown / cooldown
		call_meter.size.x = 108.0 * clampf(fraction, 0.0, 1.0)
		call_meter.color = UI.TEXT if active else call_color
		call_label.modulate = call_color if active or ready else UI.DIM
		var status := "AUTO" if ready else "%ds" % ceili(sim.call_cooldown)
		var message := "%s ACTIVE  ·  %ds" % [skill.to_upper(), ceili(sim.call_left)] if active else "%s  ·  %s" % [skill.to_upper(), status]
		UI.set_text(call_label, message)
	if lead_card != null and sim.time >= companion_report_until:
		var fixing := sim.companion_work().is_finite()
		var status := "Repairing core" if fixing else "Lead  ·  Auto"
		var casting := special.casting(sim.time)
		if casting:
			status = "Lead  ·  Special"
		elif sim.time < sim.regroup_until:
			status = "Moving into view"
		UI.set_text(lead_card.status, status)
		lead_card.status.modulate = call_color if fixing or casting else UI.DIM
	if displayed_hp != sim.hp:
		if (displayed_hp < 30) != (sim.hp < 30) or displayed_hp < 0.0:
			hp_label.add_theme_color_override("font_color", UI.BAD if sim.hp < 30 else UI.TEXT)
		displayed_hp = sim.hp
		UI.set_text(hp_label, "%d HP" % ceili(sim.hp))
		vitals_bar.queue_redraw()
	UI.set_text(pistol_status, "VENTING" if sim.overheated else "HEAT")
	heat_meter.color = UI.WARN if sim.overheated else SHOT_COLOR.lerp(UI.WARN, smoothstep(0.55, 0.95, sim.pistol_heat))
	heat_meter.size.x = 86.0 * sim.pistol_heat
	pistol_status.modulate = heat_meter.color
	UI.set_text(cells_label, "%d" % _haul())
	var pad := sim.active_relay()
	pad_label.visible = pad >= 0
	if pad >= 0:
		var legend := "BOND PAD I" if pad == 0 else "BOND PAD II"
		if sim.relay_left > 0.0:
			legend = "PAD II  ·  %ds" % ceili(sim.relay_left)
		UI.set_text(pad_label, "%s  ·  %dm" % [legend, roundi(sim.pos.distance_to(sim.relays[pad]))])
	if trip != null:
		var challenge: Dictionary = trip.info.challenge
		var count := trip.score(sim)
		UI.set_text(bonus_label, "%s    ·    %d / %d    +60 cells" % [challenge.label, mini(count, challenge.target), challenge.target])
		bonus_label.modulate = UI.GOOD if count >= challenge.target else Color.WHITE
		pad_label.visible = true
		if trip.tier == 6:
			pad_label.modulate = UI.BAD if sim.dynamics.remaining <= 10.0 else Color.WHITE
			UI.set_text(pad_label, "STORM   %ds" % ceili(sim.dynamics.remaining) if sim.dynamics.remaining > 0.0 else "STORM   -2 HP/s")
		else:
			UI.set_text(pad_label, "%d / 4  BONDS" % trip.picks.size())
		var boss := sim.dynamics.leader
		boss_track.visible = not boss.is_empty() and boss.hp > 0 and sim.dynamics.phase > 0
		boss_label.visible = boss_track.visible
		if boss_track.visible:
			UI.set_text(boss_label, "%s    /    PHASE %d" % [String(boss.role).to_upper(), sim.dynamics.phase])
			boss_meter.size.x = 224.0 * clampf(boss.hp / boss.max_hp, 0.0, 1.0)
			boss_meter.color = UI.CHARGE if boss.shield > 0 or sim.dynamics.counter!=null else UI.BAD
			if sim.dynamics.counter != null:
				UI.set_text(boss_label, "%s   /   GUARDED" % String(boss.role).to_upper())
	upgrade_panel.visible = sim.time < upgrade_until
	if sim.returning != null:
		UI.set_text(beacon_label, "CORE ON BOARD" if sim.returning.done else "CORE IN HAND")
	elif sim.dynamics!=null and sim.dynamics.counter!=null:
		UI.set_text(beacon_label,"BREAK GUARD")
	elif sim.working_route():
		var work := sim.fieldwork
		var colony = work.authored_operation()
		if work.in_passage() and work.passage.started:
			UI.set_text(beacon_label, "%d / %d  CLEARED" % [work.passage.count,work.passage.total])
		elif colony != null:
			UI.set_text(beacon_label, "STEP  %d / %d" % [colony.beat + 1, colony.TITLES.size()])
		else:
			UI.set_text(beacon_label, "STEP  %d / %d" % [work.index + 1, work.steps.size()])
	elif sim.rescue_mission and sim.rescue < Sim.Rescue.EVACUATE:
		UI.set_text(beacon_label, "RESCUE ROUTE")
	else:
		UI.set_text(beacon_label, ("RADIO  " if touchdown else "EXIT  ") + _bearing(sim.exit_pos()))
	if exposure_gauge != null:
		var level := mini(10, floori(sim.radiation() * 10.0))
		UI.set_text(exposure_status, "SHIELDED" if sim.under_field_shield() else ("DAMAGE" if level == 10 else ("MOVE" if level > 0 else "CLEAR")))
		if level != exposure_level:
			exposure_level = level
			exposure_status.add_theme_color_override("font_color", UI.BAD if level == 10 else (UI.WARN if level > 0 else UI.TEXT))
			exposure_gauge.queue_redraw()
	uplink_bar.visible = sim.extracting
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
			objective_detail.add_theme_color_override("font_color", ink)
			uplink_bar.queue_redraw()
		var waves: Array = sim.cfg["extraction"]["waves"]
		var action := "HOLD LANDING ZONE" if sim.rescue == Sim.Rescue.EVACUATE else "HOLD THE BEACON"
		if not sim.in_extraction_zone():
			action = "RETURN TO BEACON"
		elif sim.waiting_for_escort():
			action = "WAIT FOR SURVEYOR"
		elif sim.boarding == Sim.Boarding.GUARDIAN:
			action = "DEFEAT BEACON GUARDIAN"
		elif sim.boarding == Sim.Boarding.PERIMETER:
			action = "CLEAR LANDING ZONE"
		var detail := "%d%% held" % pct if held else "%d%%" % pct
		if not waves.is_empty():
			detail += "   ·   Wave %d/%d" % [sim.waves_sent, waves.size()]
		if not sim.in_extraction_zone():
			detail += "   ·   " + _route_hint(sim.exit_pos())
		if touchdown:
			action = "TUNING THE RADIO" if not held else "RETURN TO THE RADIO"
		_set_objective(action, detail)
	else:
		_show_orders()
	field_radio.sync(sim.time, objective_panel.position.y)
	if special != null:
		special.sync(sim, field_radio.position.y if field_radio.visible else objective_panel.position.y)


func _set_objective(order: String, detail: String) -> void:
	if objective.text != order:
		objective.text = order
		var extra := maxi(0, ceili(objective.get_minimum_size().y) - 17)
		objective_panel.position.y = 311 - extra
		objective_panel.size.y = 39 + extra
		objective.size.y = 17 + extra
		objective_detail.position.y = 20 + extra
		uplink_bar.position.y = 34 + extra
	UI.set_text(objective_detail, detail)


func _route_hint(target: Vector2) -> String:
	# The first bend can be on the opposite side of the player from the target.
	if route_turn.is_finite() and sim.level.cell_at(target) == route_end:
		return "Path " + _direction(route_turn) + "   ·   %dm by trail" % roundi((map_trail.size() - 1) * sim.level.cell_size)
	# The analyser stance is 1.4m from the device and delivery triggers inside 1.8m.
	var gap := sim.pos.distance_to(target)
	if gap < 0.35:
		return "On site"
	if gap < 1.0:
		var direction := _direction(target)
		return "Step back" if direction == "behind" else "Step " + direction
	return _bearing(target)


func _show_orders() -> void:
	if touchdown:
		if sim.mission_ready():
			_set_objective("Power up the field radio", _route_hint(sim.exit_pos()) + "   ·   Left-click for pistol + " + sim.attack.name)
		else:
			_set_objective("Recover the power pack", "WASD to move   ·   " + _route_hint(power_pack))
		return
	if sim.returning != null:
		var run = sim.returning
		_set_objective(run.order,run.detail if sim.pos.distance_to(run.goal)<23.0 else _route_hint(run.goal))
		return
	if sim.dynamics != null and sim.dynamics.counter != null:
		var interlude = sim.dynamics.counter
		_set_objective(interlude.order, interlude.detail)
		return
	if sim.working_route():
		_show_fieldwork()
		return
	var target := _mission_target()
	if sim.fieldwork != null and not sim.rescue_mission:
		var order := "Meet the pickup" if sim.mission.get("pickup_exit", false) else "Return to extraction"
		if trip != null:
			order = "Collect the core at the beacon" if trip.final_field() else "Reach the next bond pad"
		if not sim.mission_ready():
			order = "Defeat the beacon guardian"
			if trip != null and sim.dynamics.boss != "":
				order = "Defeat " + sim.dynamics.boss
		_set_objective(order, _route_hint(target))
	elif target.is_finite():
		var route := _route_hint(target)
		match sim.rescue:
			Sim.Rescue.SIGNAL, Sim.Rescue.WAVE, Sim.Rescue.DESCEND:
				var guards := sim.pod_guards_left()
				if guards > 0:
					_set_objective("Clear the pod guards   ·   %d left" % guards, route)
				elif sim.rescue == Sim.Rescue.DESCEND:
					_set_objective("Wait for Mara to climb down", "Stay beside the pod")
				else:
					_set_objective("Meet the surveyor at the pod", "Approach within 3m   ·   " + route)
			Sim.Rescue.FOLLOW:
				_set_objective("Escort Mara to the field radio", route)
			Sim.Rescue.TRANSMIT:
				var order := "Cover the radio"
				if sim.pos.distance_to(sim.radio_at) > float(sim.cfg.rescue.cover_radius):
					order = "Return to radio range"
				elif sim.radio_contested:
					order = "Clear hostiles from the radio"
				_set_objective(order, "%d%% sent   ·   %s" % [floori(100.0 * sim.radio_progress / float(sim.cfg.rescue.transmit_seconds)), route])
			Sim.Rescue.EVACUATE:
				if sim.in_extraction_zone() and sim.waiting_for_escort():
					_set_objective("Wait for Mara at the beacon", "Keep the landing zone clear")
				else:
					_set_objective("Escort Mara to extraction", route)
	elif sim.relay_left > 0.0:
		_set_objective("Bond pad II   ·   %ds left" % ceili(sim.relay_left), "%s   ·   %s" % [sim.attack.upgrades[1].name, _route_hint(sim.relays[1])])
	elif not sim.wild.is_empty() and sim.wild.seen and not sim.wild.calmed and sim.pos.distance_to(sim.wild.pos) < 6.0:
		_set_objective("Stand beside %s to calm it" % _wild_name(), "%d%% trust   ·   %s" % [floori(sim.calm_progress() * 100), _bearing(sim.wild.pos)])
	elif sim.active_relay() >= 0:
		var order := "Bond pad I" if sim.attack_rank == 0 else "Retry at bond pad I"
		if sim.attack_rank == 1 and sim.pos.distance_to(sim.relays[0]) <= float(sim.cfg.relays.radius):
			order = "Step off bond pad I and back on to retry"
		_set_objective(order, "%s   ·   %s" % [sim.attack.upgrades[sim.attack_rank].name, _route_hint(sim.relays[0])])
	else:
		var order := "Bring %s to extraction" % _wild_name() if sim.wild.get("calmed", false) else "Reach the extraction beacon"
		_set_objective(order, _route_hint(sim.exit_pos()))


func _show_fieldwork() -> void:
	var work := sim.fieldwork
	var step: Dictionary = work.steps[work.index]
	var goal: String = work.instruction(not sim.companion.is_empty())
	if step.action == "defend" and sim.mission.get("chapter") == 11 and work.inside_zone and work.entered and not work.jammed and work.hostiles_left == 0:
		goal = "Keep the line open for the whole camp"
	var at: Vector2 = work.station()
	var route := _route_hint(at)
	if work.in_passage():
		var crossing = work.passage
		_set_objective(goal, crossing.detail if crossing.started and sim.pos.distance_to(at)<21 else route)
		return
	if work.needs_restart:
		_set_objective(goal, "Approach within %.1fm   ·   %s" % [work.RESTART_RADIUS, route])
		return
	if work.link_left > 0:
		_set_objective("Reach %s to keep the link" % step.site, "%ds left   ·   Get within %dm   ·   %s" % [ceili(work.link_left), work.LINK_RADIUS, route])
		return
	var detail := route
	if step.action in ["isolate", "sequence", "intercept", "listening"]:
		var point := work.aim_point(sim.level)
		if point.is_finite() and sim.eye_position().distance_to(point) > work.CONTACT_RANGE:
			var instrument: String = "the ringing filament" if step.action == "listening" else ("the courier" if step.action == "intercept" else step.site)
			_set_objective("Move within %dm of %s" % [work.CONTACT_RANGE, instrument], route)
			return
	if work.authored_operation() != null:
		var colony = work.authored_operation()
		if colony.beat == 1:
			if colony.caller_waiting:
				detail = "%d%% trust   ·   %s" % [floori(sim.calm_progress() * 100), route]
				if sim.calm_progress() == 0.0:
					detail = route + "   ·   Or tune the west resonator / break the seam"
			else:
				detail = route + "   ·   Or target the front seam"
		elif colony.beat == 3:
			detail = ("North passage open" if colony.service_used or colony.choice == "caller" else "Watch the east approach") + "   ·   " + route
	elif step.get("choice", false):
		var echo = work.echo
		goal = "Shoot a vein  /  Den, nest or signal root"
		detail = "One Titan charge   ·   " + route
		if echo.selected >= 0:
			goal = "%s   /   %d of 3 taps" % [echo.NAMES[echo.selected], echo.taps]
			detail = "Shoot another vein to redirect" if not echo.locked else "Clear the charge lane"
	elif step.get("chime", false):
		goal = "Shoot a resonator to draw a charge   ·   %d/3" % [work.fuse_hits + 1]
		detail = "Step out of the charge lane   ·   " + route
	elif step.action == "isolate" and sim.mission.get("chapter") == 7:
		goal = "Silence the echo   ·   target lit fuse %d/3" % (work.fuse_hits + 1)
	elif step.action == "sequence":
		var next := int(step.code[work.code_step])
		goal = "Target contact %d on %s" % [next, step.site]
		if sim.pos.distance_to(at) < 1.3:
			goal = "Step back to see contact %d" % next
		detail = "Code   %s   ·   %d/%d entered   ·   %s" % [work.code_prompt, work.code_step, step.code.size(), route]
	elif work.work > 0.0:
		detail = "%d%% complete   ·   %s" % [floori(100 * work.work / work.duration()), route]
	if step.action == "track":
		if sim.pos.distance_to(at) >= work.TRACK_RANGE:
			goal = "Move within %dm of %s" % [work.TRACK_RANGE, step.site]
		elif work.work > 0 and not work.locked:
			goal = "Find the moving light with your crosshair"
	elif step.action == "decode":
		if sim.pos.distance_to(work.sites[work.index]) > work.INTERACTION_RADIUS:
			goal = "Stand beside the recorder to scan the log"
			detail = "Strip %d/3   ·   %s" % [mini(3, 1 + floori(work.work / work.STRIP_SECONDS)), _route_hint(work.sites[work.index])]
	elif step.action == "reroute" and work.entered:
		var core = work.operation()
		if not core.disabled and not core.repairing:
			var status := "Target the other relay from inside its ring" if core.following else route
			detail = "%d%% charged   ·   %s" % [floori(100 * work.work / work.duration()), status]
	elif step.action == "boost" and sim.dash_ready > 0:
		detail = "Dash ready in %ds   ·   %s" % [ceili(sim.dash_ready), route]
	_set_objective(goal, detail)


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


func _radio(text: String, story := false) -> void:
	field_radio.transmit(text, sim.time, story)


func _station_signal(ev: Dictionary) -> void:
	var chapter := int(sim.mission.chapter)
	var work := sim.fieldwork
	if not work.active() and chapter in [7, 8]:
		var taps := EchoResponse.TAPS if chapter == 7 else EchoResponse.ANSWER
		field_radio.transmit(ev.signal, sim.time, true, taps, EchoResponse.FIRST_TAP)
	else:
		_radio(ev.signal, not work.active() or chapter in [7, 8, 11, 14])
	if chapter == 11 and work.index == 2:
		sfx.reply()
		companion_greet_at = sim.time


# --- Frames and input -----------------------------------------------------------

func _process(dt: float) -> void:
	if preparation != null:
		# The briefing can already miss frames on software renderers even
		# when the CPU decoded the field assets quickly.
		if prepare_web_draws and world_view == null and _track_stall(dt):
			params.light_field = true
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
	if flight != null:
		if flight.advance(camera, minf(dt, MAX_FRAME_TIME)):
			sfx.impact()
			_burst(landing_hull.global_position + Vector3.UP * 0.45, Color("#e6ae79"), 42, 0.17, 4.5)
		if flight.elapsed >= CrashFlight.DURATION:
			flight.queue_free()
			flight = null
			companion_actor.show()
			hud.show()
			_present_camera(0.0)
			_taps()
			_radio(Game.field_message("LOG  /  Three taps on the glass. {partner} pulls me free. Mara’s seat is empty."))
			_update_hud()
		return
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
	marker = maxf(0.0, marker - elapsed)
	_update_hud()
	minimap.queue_redraw()
	effects_layer.queue_redraw()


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
	recovery_time = recovery_time + frame_window if fast_frames >= sampled_frames * 0.9 else 0.0
	var recovered := recovery_time >= 8.0
	# The next field can start with full resolution and foliage again.
	if recovered and params.get("light_field", false):
		main.field_decode_usec = 0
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
	sim.bond.focus = _down(MOUSE_BUTTON_RIGHT)
	var recharging := sim.dash_ready > 0.0
	sim.step(dt, move, turn, lift, attack_queued or _down(KEY_MOUSE_FIRE), dash_queued)
	attack_queued = false
	dash_queued = false
	if recharging and sim.dash_ready <= 0.0:
		dash_pulse_until = sim.time + 0.24
	var sighted := _down(MOUSE_BUTTON_RIGHT) and sim.dash_time <= 0.0
	aim_zoom = move_toward(aim_zoom, 1.0 if sighted else 0.0, dt * 7.5)
	var fov := lerpf(BASE_FOV, 44.0, aim_zoom)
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
			if e["guardian"] and e["awake"] and not e.has("role"):
				guardian_seen = true
				_say("The beacon's guardian stirs!", UI.BAD)
				sfx.play("spawn")
				break
	var here: Vector2i = sim.level.cell_at(sim.pos)
	var moved_target: bool = sim.working_route() and route_end != sim.level.cell_at(sim.fieldwork.station())
	if sim.returning != null:
		moved_target = route_end != sim.level.cell_at(sim.returning.goal)
	elif not sim.working_route() and sim.fieldwork != null and sim.mission.get("goal") == "guardian" and not sim.extracting:
		moved_target = route_end != sim.level.cell_at(_mission_target())
	if here != minimap_cell or moved_target or route_revision != sim.level.mission_revision:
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
		_finish()


func _walk_feedback(dt: float) -> void:
	var stride := sim.walk_delta.length()
	var pace := clampf(stride / (dt * float(sim.cfg["player"]["speed"])), 0.0, 1.0)
	sway = move_toward(sway, pace, dt * 8.0)
	var increment := stride / STEP_LENGTH
	if params.get("crossing", false):
		var run := smoothstep(3.0, 6.8, stride / dt)
		increment = 0.0 if sim.dash_time > 0.0 else minf(3.75 * dt, stride / lerpf(STEP_LENGTH, 1.83, run))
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
		"boss_phase", "field_tip":
			_say(ev.text, UI.BAD if ev.type == "boss_phase" else UI.WARN)
			sfx.play("spawn", 0.65)
		"return_call":
			_radio(ev.text,true)
			_say("Core recovered   /   "+sim.returning.caption,UI.GOOD)
			sfx.reply()
		"field_note":
			if ev.tone<0:
				sfx.play("spawn",0.62)
			else:
				sfx.tap(ev.tone)
			_burst(ev.at, UI.BAD if ev.tone<0 else ev.color, 17, 0.07, 3.8)
		"passage_clear":
			sfx.reply()
		"echo_tap":
			sfx.tap(ev.beat)
			_burst(sim.level.on_floor(ev.at,1.45), UI.WARN, 9, 0.09, 2.0)
		"resonate":
			_taps()
			_burst(sim.level.on_floor(ev.at,1.25), UI.CHARGE, 16, 0.09, 3.5)
		"warning_area":
			var area: Dictionary = ev.area
			var color := UI.WARN if area.kind in ["slip","rock"] else DANGER
			var mark := Terrain.ground_light(area.at, area.radius, Color(color, 0.95), true, sim.level)
			world.add_child(mark)
			hazard_marks["area%d" % area.id] = mark
			sfx.play("windup_crawler", 0.6)
		"impact_area":
			var area: Dictionary = ev.area
			_drop_mark("area%d" % area.id)
			_burst(sim.level.on_floor(area.at, 0.25), UI.WARN if area.kind != "bolt" else UI.CHARGE, 23, 0.12, 4.5)
			sfx.play("slam", 0.7)
		"mission_beat", "mission_choice":
			_radio(ev.text)
			minimap_cell = Vector2i(-1, -1)
			route_end = Vector2i(-1, -1)
			minimap_tiles.queue_redraw()
			if ev.type == "mission_choice" and ev.choice == "caller":
				sfx.echo_song()
			else:
				sfx.play("armory_latch", 0.65)
		"echo_shield":
			var reply := String(ev.text)
			for i in range(Game.save.machines.size() - 1, -1, -1):
				var ally: Dictionary = Game.save.machines[i]
				if ally.id != sim.companion.id:
					reply = "CAMP  /  %s answered %s. They’re all singing. Shield up!" % [ally.name, sim.companion.name]
					break
			_radio(reply, true)
			_burst(ev.at, RESCUE_COLOR, 16, 0.085, 2.0)
			sfx.echo_song()
		"field_operation", "field_power", "field_brake", "field_disabled", "field_repaired":
			# Routine repair updates already appear on the core. Let the pilot finish speaking.
			if sim.time >= field_radio.until or ev.type not in ["field_operation", "field_repaired"]:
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
			_say("Approach inside the relay ring, then target its light", UI.WARN)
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
			_station_signal(ev)
			sfx.play("armory_latch", 0.7)
			minimap_cell = Vector2i(-1,-1)
		"companion_call":
			companion_greet_at = sim.time
			_burst(sim.level.on_floor(sim.companion_at, 0.45), call_color, 12, 0.055, 1.7)
		"support_attack":
			support_shot_at = sim.time
			support_cast.begin(ev)
			sfx.play("dash", 0.29, 1.42)
		"support_hit":
			if ev.shielded and sprites.has(ev.id):
				sprites[ev.id].flash_shield(ev.at, sim.time)
			_burst(ev.at, support_color, 8, 0.046, 1.85)
			sfx.play("hit", 0.45, 1.41)
		"pistol_shot":
			pistol_target = ev.at
		"command_blocked":
			special.blocked(sim)
			companion_report_until = sim.time
		"companion_shot", "companion_attack":
			if ev.type == "companion_attack":
				special.launched(sim)
			companion_shot_at = sim.time
			companion_cast.begin(ev)
			companion_report_until = sim.time
		"bloom":
			var bloom := BloomView.new(ev)
			world.add_child(bloom)
			effects.append({"node": bloom, "life": BloomView.DURATION})
			_burst(ev.at, Color("#ffb749"), 10, 0.046, 2.6)
			sfx.play("splat", 0.42, 1.33)
		"hit":
			if ev.get("splash", false) and marker > 0.0:
				if ev.shielded and sprites.has(ev.id):
					sprites[ev.id].flash_shield(ev.at, sim.time)
				_burst(ev.at, Color("#ff9f38"), 5, 0.036, 1.8)
				return
			marker_crit = bool(ev.get("crit", false))
			marker_shield = bool(ev.get("shielded", false))
			if marker_shield and sprites.has(ev["id"]):
				sprites[ev["id"]].flash_shield(ev["at"], sim.time)
			sfx.play("crit" if marker_crit else "hit", 0.8)
			marker = 0.18 if marker_crit else 0.12
			marker_kill = false
			_cast_impact(ev)
		"level_up":
			var member := sim.support if ev.support else sim.companion
			var power := sim.support_power if ev.support else sim.companion_power
			upgrade_title.text = "%s reached level %d!" % [member.name, ev.level]
			upgrade_detail.text = "%s   ·   +%d%% damage from levels" % [Game.form_name(member.model, ev.level),
				roundi((power - 1.0) * 100.0)]
			if sim.events.any(func(e): return e.type == "level_up" and e.support != ev.support):
				upgrade_title.text = "Both companions leveled up!"
				upgrade_detail.text = "%s  ·  Lv %d      %s  ·  Lv %d" % [sim.companion.name, sim.companion.level, sim.support.name, sim.support.level]
			upgrade_until = sim.time + 3.5
		"kill":
			if lead_card != null:
				lead_card.sync_xp(sim.companion)
			if support_card != null:
				support_card.sync_xp(sim.support)
			if not ev.get("automatic", false):
				sfx.play("kill")
				marker = 0.2
				marker_kill = true
			_dying(ev)
			_pickup_node(ev["drop"], ev)
		"miss":
			_cast_impact(ev)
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
				if touchdown and ev.kind == "cache":
					minimap_cell = Vector2i(-1, -1)
					if sim.time >= field_radio.until:
						_radio("LOG  /  The pack still has a charge. Maybe the field radio can pick up Mara’s pod.")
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
		"spawn":
			sfx.play("spawn")
			_say("Something heard you...", UI.WARN)
		"dash":
			sfx.play("dash", 0.65)
		"airburst":
			_burst(ev.at, SHOT_COLOR, 13, 0.065, 2.55)
			sfx.play("shield_break", 0.60, 1.36)
			_once("airburst", "Intercepted  /  Shoot incoming spit to burst it near the pack", UI.CHARGE)
		"counter_ready":
			sfx.play("armory_latch", 0.7, 1.3)
			_once("counter", "Perfect dodge  /  Pistol cooled. Land a hit for chain damage.", UI.GOOD)
		"counter_hit":
			_burst(ev.at, UI.GOOD, 18, 0.09, 3.2)
			sfx.play("shield_break", 0.65, 1.25)
		"link":
			_burst(ev.at, support_color, 14, 0.068, 2.45)
			_say("%s  /  %s" % [sim.support.name, ev.effect], UI.GOOD)
			sfx.play("armory_latch", 0.46, 1.18)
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
			_burst(sim.level.on_floor(ev["at"], ev.height), Color("#8fd3ff"), 12, 0.05, 2.2)
		"attack_upgrade":
			_refresh_relays()
			sfx.play("armory_latch", 0.85)
			var upgrade: Dictionary = sim.attack["upgrades"][ev["rank"] - 1]
			upgrade_title.text = "ATTACK UPGRADE %s   ·   %s" % ["I" if ev["rank"] == 1 else "II", String(upgrade["name"]).to_upper()]
			upgrade_detail.text = upgrade["tip"]
			upgrade_until = sim.time + 4.5
		"escort_joined", "radio_start", "radio_sent":
			minimap_cell = Vector2i(-1, -1)
			match ev["type"]:
				"escort_joined":
					_radio("MARA  /  You came back for me. I tapped on that roof till my hands went numb.")
				"radio_start":
					var request := "Cover me while I send our position to camp."
					if not sim.companion.is_empty():
						request = "That hum is %s carrying my signal. Keep the radio clear!" % sim.companion.name
					_radio("MARA  /  " + request)
					sfx.play("spawn")
				"radio_sent":
					_radio("MARA  /  Camp beacon’s got us. Clear the guardian and hold the landing zone.")
		"relay_expired", "relay_restart":
			_refresh_relays()
			_say("Optional upgrade expired" if ev.type == "relay_expired" else "Optional upgrade available at pad II", UI.WARN)
		"extract_start":
			_refresh_relays()
			sfx.play("extract", 0.7)
			if beacon_ring != null:
				beacon_ring.hide()
				hold_ring = Terrain.ground_light(sim.exit_pos(), float(sim.cfg["extraction"]["hold_radius"]), Color(SHOT_COLOR, 0.75), true, sim.level)
				world.add_child(hold_ring)
		"wave":
			sfx.play("spawn")
		"wild_seen":
			startled_until = sim.time + 0.32
			sfx.play("greeting", 0.85)
			_say("%s is curious. Stand beside it to earn its trust." % _wild_name(), Game.rarity_color(String(Game.model(String(sim.wild["model"]))["rarity"])))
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
			if not sim.companion.is_empty():
				companion_greet_at = sim.time
				# The caller's reply is a story beat on this same simulation step.
				var colony = sim.fieldwork.authored_operation() if sim.working_route() else null
				if sim.time >= field_radio.until and colony == null:
					var name_tag := String(sim.companion.name)
					if Game.save.get("survivor_home", false):
						if companion_actor.eager:
							_radio("MARA  /  Easy, %s. Let the little one catch up. I’ll put another bowl by the fire." % name_tag)
						elif companion_actor.deliberate:
							_radio("MARA  /  See how %s waited for that one? That’s how I got down from the pod." % name_tag)
						else:
							_radio("MARA  /  %s just taught that one the three taps. I can hear them both." % name_tag)
							_taps()
					else:
						_radio("LOG  /  %s waited for the newcomer to take the first step. Now they’re walking home together." % name_tag)
			var bond := "   ·   Skills recover in %ds" % Sim.BONDED_COOLDOWN if not sim.companion.is_empty() else ""
			_say("%s trusts you%s" % [_wild_name(), bond], UI.GOOD)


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


func _fall_delay(kill: Dictionary) -> float:
	# Only the lead's automatic cover shot applies damage before contact.
	return companion_cast.contact if companion_cast != null and kill.get("automatic", false) and not kill.support else 0.0


func _dying(ev: Dictionary) -> void:
	if not sprites.has(ev["id"]):
		return
	var actor: CreatureView = sprites[ev["id"]]
	sprites.erase(ev["id"])
	if actor.wing != null:
		actor.rig.position.y = ev.altitude
	actor.begin_fall(ev["pos"], camera.global_position, ev["id"])
	var duration: float = CreatureView.FALL_TIME[actor.kind]
	var delay := _fall_delay(ev)
	effects.append({"node": actor, "life": duration + delay, "total": duration, "defeated": true})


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


func _draw_pistol_shot(tint := SHOT_COLOR) -> void:
	if camera.is_position_behind(pistol_target):
		return
	var muzzle := pilot.port.global_position
	if camera.is_position_behind(muzzle):
		return
	var start := _project(muzzle)
	var end := _project(pistol_target)
	var fade := 1.0 - (sim.time - sim.last_shot) / 0.11
	var tip := end.move_toward(start, 5.0)
	var bolt := PackedVector2Array([start])
	var side := start.direction_to(tip).orthogonal()
	for i in range(1, 12):
		var u := i / 12.0
		var bend := sin(i * 17.2 + fade * 8.0) * 2.1 * sin(PI * u) * fade
		bolt.append(start.lerp(tip, u) + side * bend)
	bolt.append(tip)
	for point in sim.pellet_ends:
		if not camera.is_position_behind(point):
			effects_layer.draw_line(start, _project(point), Color(tint, 0.65 * fade), 1.15, true)
	effects_layer.draw_polyline(bolt, Color(tint, 0.40 * fade), 3.5, true)
	effects_layer.draw_polyline(bolt, Color(tint.lightened(0.75), fade), 1.2, true)
	effects_layer.draw_circle(start, 11.0 * fade, Color(tint, 0.34 * fade), true, -1.0, true)
	effects_layer.draw_circle(start, 4.0 * fade, Color(Color.WHITE, fade), true, -1.0, true)


func _showing_pilot() -> bool:
	return pilot != null and pilot.visible


func _present_camera(dt: float) -> void:
	shoulder.frame(camera, sim, dt, aim_zoom)
	pilot.show()
	pilot.pose(sim, dt, step_phase, sway, sim.time - companion_shot_at, shoulder.focus, shoulder.reach, camera, params.get("crossing", false))
	reticle = _project(shoulder.focus)


func _partner_contact() -> void:
	var ev := companion_cast.event
	var victim: CreatureView = sprites.get(ev.id)
	if victim != null:
		victim.cast_contact = sim.time
		if ev.shielded:
			victim.flash_shield(companion_cast.target, sim.time)
	var action := "Downed" if ev.downed else ("Hit shield" if ev.shielded else "Hit")
	lead_card.status.text = "%s · %s" % [action, String(ev.kind).capitalize()]
	lead_card.status.modulate = PARTNER_COLOR
	companion_report_until = sim.time + (2.2 if ev.downed else 1.4)
	sfx.play("hit", 0.34, 1.28)


func _taps() -> void:
	tapping = 3
	next_tap = sim.time + 0.32


func _sync_support(dt: float) -> void:
	var at := sim.support_at
	var age := sim.time - support_shot_at
	var casting := age < support_cast.contact + CompanionCast.FADE
	var focus := at + sim.forward()
	if casting:
		if sim.pending_support.is_empty():
			support_cast.target = support_cast.event.to
		else:
			var target: Dictionary = sim.pending_support.trace.target
			support_cast.target = sim.level.on_floor(target.pos, Sim.aim_height(target))
		focus = Vector2(support_cast.target.x, support_cast.target.z)
	support_cast.pose_actor(support_actor, age)
	support_actor.pose(at, focus, sim.time, dt, 0.0, 0.0, true, casting)
	support_cast.sync(camera, support_actor, age, Vector3.INF, sim.time)


func _sync_partner(dt: float) -> void:
	call_trail.update_trail(sim.time, call_color)
	var at := sim.companion_at
	var work := sim.companion_work()
	var since := sim.time - companion_shot_at
	var casting := since < companion_cast.contact + CompanionCast.FADE
	var victim: CreatureView
	if sim.companion_target.is_finite():
		victim = sprites.get(companion_cast.event.id)
	var aiming := casting or (victim != null and not work.is_finite())
	var busy := aiming or work.is_finite()
	companion_idle = companion_idle + dt if not busy and sim.velocity.length_squared() < 0.05 else 0.0
	var pause := 0.65 if companion_actor.eager else (1.8 if companion_actor.deliberate else 1.1)
	var checking := companion_idle > pause and fmod(companion_idle - pause, 6.8) < 1.65
	if _showing_pilot():
		pilot.greet_partner(checking, sim.time, dt)
	var focus := work
	if aiming:
		focus = victim.at if victim != null else sim.companion_target
		if companion_cast.event.type == "companion_attack":
			var point: Vector3 = companion_cast.event.to
			if not sim.pending_cast.is_empty() and victim != null:
				var trace: Dictionary = sim.pending_cast.trace
				point = sim.level.on_floor(victim.at, Sim.aim_height(trace.target)) + trace.offset
			companion_cast.target = point
		elif not companion_cast.arrived:
			var kind: Dictionary = sim.cfg.kinds[companion_cast.event.kind]
			var point := sim.level.on_floor(focus, float(kind.height) * 0.57)
			if companion_cast.event.kind == "shardwing":
				point = victim.rig.global_position if victim != null else companion_cast.event.to
			var normal := point.direction_to(sim.level.on_floor(at, 0.55))
			companion_cast.target = point + normal * minf(float(kind.radius), at.distance_to(focus) * 0.32)
	elif not busy:
		var curious: bool = sim.wild.get("seen", false) and (not sim.wild.calmed or sim.time - settled_at < 1.15)
		if curious and at.distance_squared_to(sim.wild.pos) < 36.0 and sim.level.line_of_sight(at, sim.wild.pos):
			focus = sim.wild.pos
			checking = true
		elif sim.rescue == Sim.Rescue.WAVE and at.distance_squared_to(sim.surveyor_at) < 49.0:
			focus = sim.surveyor_at
			checking = true
		else:
			focus = sim.pos if checking else at + sim.forward()
	var greeting := companion_actor.greeting_phase(sim.time - companion_greet_at)
	companion_cast.pose_actor(companion_actor, since)
	companion_actor.pose(at, focus, sim.time, dt, 0.0, greeting, true, busy or checking or companion_idle > 0.6)
	var core := Vector3.INF
	if not casting and work.is_finite() and at.distance_squared_to(work) < 36.0 and sim.level.line_of_sight(at, work):
		core = sim.fieldwork.operation().target(sim.level)
	if casting and since >= companion_cast.windup and not companion_cast.origin.is_finite():
		sfx.play("dash", 0.36, 1.73)
	if companion_cast.sync(camera, companion_actor, since, core, sim.time) and companion_cast.event.type == "companion_shot":
		_partner_contact()


func _sync_world(dt: float) -> void:
	grove.brush(sim.pos, sim.companion_at if companion_actor != null else Vector2.ZERO)
	if tapping > 0 and sim.time >= next_tap:
		sfx.tap(3 - tapping)
		tapping -= 1
		next_tap += 0.32
		if tapping == 0 and companion_actor != null:
			companion_greet_at = sim.time
			sfx.reply()
	if impact_until >= 0.0:
		impact_light.light_energy = 2.35 * smoothstep(0.0, 0.12, impact_until - sim.time)
		if sim.time >= impact_until:
			impact_until = -1.0
	if sim.fieldwork != null:
		if station_view == null:
			station_view = FieldworkView.new(sim)
			world.add_child(station_view)
		station_view.sync(sim)
	if echo_response != null:
		echo_response.sync(sim, companion_actor, sfx)
	if ridge != null:
		ridge.sync(sim, dt)
	if arc_bolt != null and arc_bolt.visible and sim.time >= arc_until:
		arc_bolt.visible = false
	if sim.dynamics != null:
		for area: Dictionary in sim.dynamics.hazards:
			var ring: MeshInstance3D = hazard_marks.get("area%d" % area.id)
			if ring != null:
				ring.mesh.material.set_shader_parameter("fuse_remaining", clampf(area.left / area.time, 0.0, 1.0))
	for fuse: Dictionary in sim.fuses:
		var mark: MeshInstance3D = hazard_marks.get("fuse%d" % fuse["id"])
		if mark != null:
			var material := mark.mesh.material as ShaderMaterial
			material.set_shader_parameter("fuse_remaining", clampf(float(fuse["fuse"]) / float(sim.rule["fuse"]), 0.0, 1.0))
	# The dish is a moving occluder. Use the orientation that will be drawn this frame.
	if beacon_ring != null:
		var beacon_mat := beacon_ring.mesh.material as ShaderMaterial
		var charge := clampf(sim.extract_progress / float(sim.cfg["extract_seconds"]), 0.0, 1.0)
		beacon_signal.set_shader_parameter("phase", sim.time)
		beacon_signal.set_shader_parameter("charge", charge)
		beacon_dish.rotation.y = sim.time * 0.63 + charge * TAU
		beacon_mat.set_shader_parameter("tint", Color(SHOT_COLOR, 0.58 + sin(sim.time * 3.0) * 0.10 + charge * 0.31))
	_present_camera(dt)
	var frustum: Array[Plane] = []
	var time := sim.time
	var observer := sim.pos
	dive_warnings.clear()
	var warned := not warnings.is_empty()
	var operation = sim.fieldwork.operation() if sim.working_route() else null
	for e in sim.enemies:
		var id: int = e["id"]
		var actor: CreatureView = sprites.get(id)
		if actor == null:
			_enemy_sprite(e)
			actor = sprites[id]
		if e.has("dormant"):
			actor.visible = not e.dormant
			if e.dormant:
				continue
		var awake: bool = e["awake"]
		# A sleeping flier still beats its wings.
		if not awake and actor.wing == null and actor.last_time >= 0.0 and actor.shield_until < 0.0:
			actor.last_time = time
		else:
			if frustum.is_empty():
				frustum = camera.get_frustum()
			var sabotaging: bool = operation != null and e.get("field_station", -1) == sim.fieldwork.index and e.get("sabotage_windup", 0.0) > 0.0
			var target: Vector2 = operation.at if sabotaging else observer
			actor.update_pose(e, time, target, 1.1 if sabotaging else e["strike_delay"], frustum)
			if actor.wing != null and e.windup > 0.0 and not camera.is_position_in_frustum(actor.rig.global_position):
				var bearing := angle_difference(sim.yaw, observer.angle_to_point(e.pos))
				dive_warnings.append(Vector2.UP.rotated(bearing))
		# Only a hostile that has stirred winds up a slam or a charge.
		if (awake and (e["slamming"] or e["charge_state"] == "aim")) or (warned and warnings.has(id)):
			_sync_warning(e)
	if companion_actor != null and companion_cast != null:
		_sync_partner(dt)
	if support_cast != null:
		_sync_support(dt)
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
		if not paused and (free_look or Input.mouse_mode == Input.MOUSE_MODE_CAPTURED):
			var motion: Vector2 = event.screen_relative.limit_length(160.0) * MOUSE_TURN * Game.look_speed() * lerpf(1.0, 0.52, aim_zoom)
			sim.look(motion.x, -motion.y)
		get_viewport().set_input_as_handled()
	elif event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_RIGHT and not paused:
		keys[MOUSE_BUTTON_RIGHT] = event.pressed
		get_viewport().set_input_as_handled()
	elif event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT and not paused:
		if event.pressed:
			# Press and release can arrive together on a slow frame.
			attack_queued = flight == null
			if not free_look and Input.mouse_mode != Input.MOUSE_MODE_CAPTURED:
				Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
		keys[KEY_MOUSE_FIRE] = event.pressed
		get_viewport().set_input_as_handled()


func _exit_tree() -> void:
	# Wilds keeps pointer lock while travelling through a pass.
	if not params.get("wilds", false):
		Input.mouse_mode = Input.MOUSE_MODE_VISIBLE


# --- Overlays ---------------------------------------------------------------------

func _panel(title: String, color: Color, bounds := Rect2(156, 84, 328, 192)) -> Control:
	if overlay != null:
		overlay.queue_free()
	keys.clear()
	attack_queued = false
	dash_queued = false
	locked = false
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	overlay = Control.new()
	overlay.mouse_filter = Control.MOUSE_FILTER_STOP
	add_child(UI.place(overlay, 0, 0, 640, 360))
	overlay.add_child(UI.place(UI.rect(Color(0.01, 0.025, 0.04, 0.72)), 0, 0, 640, 360))
	overlay.add_child(UI.place(UI.panel(), bounds.position.x, bounds.position.y, bounds.size.x, bounds.size.y))
	var x := bounds.position.x + 16
	var y := bounds.position.y + 12
	var width := bounds.size.x - 32
	overlay.add_child(UI.place(UI.label(title, 14, UI.TEXT), x, y, width, 20))
	UI.rule(overlay, x, y + 26, width, color)
	return overlay


func _intro() -> Briefing:
	var briefing := Briefing.new()
	briefing.solo = params.get("crossing", false)
	briefing.touchdown = touchdown
	briefing.selected_id = params.partner.get("id", -1)
	briefing.support_id = params.support.get("id", -1)
	briefing.region = region
	briefing.rule = sim.rule
	briefing.rescue_mission = sim.rescue_mission
	briefing.mission = sim.mission
	briefing.launch.connect(_begin)
	if trip != null and trip.sector > 0:
		briefing.back.connect(_retreat_between_fields)
	else:
		briefing.back.connect(_leave)
	briefing.change_region.connect(func(next: String):
		main.goto("scavenge", {"region": next, "seed": run_seed, "partner_id": briefing.selected_id, "support_id": briefing.support_id}))
	overlay = briefing
	add_child(UI.place(briefing, 0, 0, 640, 360))
	if trip != null and trip.sector > 0:
		briefing.crossing(trip)
	if not touchdown and not briefing.solo:
		_look_control(briefing, 277, 350, 213)
	return briefing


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


func _partner_actor(member: Dictionary, at: Vector2) -> WildView:
	var actor := WildView.new(Game.model(member.model), at, sim.level, true)
	actor.skin.set_shader_parameter("equipped_partner", true)
	actor.skin.set_shader_parameter("shoulder_view", true)
	world.add_child(actor)
	return actor


## A late web download must never replace a newer team or enable Set Out early.
func _prepare_companion(briefing: Briefing) -> void:
	companion_choice += 1
	var choice := companion_choice
	briefing.set_companion_ready(false)
	var lead := Game.machine_by_id(briefing.selected_id)
	var support := Game.field_support(lead, briefing.support_id)
	if companion_actor != null and sim.companion.id != briefing.selected_id:
		companion_actor.queue_free()
		companion_actor = null
	if support_actor != null and sim.support.id != briefing.support_id:
		support_actor.queue_free()
		support_actor = null
	sim.companion = lead
	sim.support = support
	var members := [lead]
	if not support.is_empty():
		members.append(support)
	if sim.attack.is_empty():
		briefing.set_companion_ready(false, "Lead")
		return
	var families: Array[String] = []
	for member: Dictionary in members:
		var family := WildPacks.family_of(Game.model(member.model))
		families.append(family)
		wild_packs.fetch(family)
	for family in families:
		while wild_packs.fetching(family):
			await wild_packs.settled
			if choice != companion_choice:
				return
		if not WildPacks.has(family):
			var missing_lead := family == families[0]
			if missing_lead:
				sim.companion = {}
			else:
				sim.support = {}
			briefing.set_companion_ready(false, "Lead" if missing_lead else "Support")
			return
	var flank := sim.companion_flank()
	sim.companion_at = flank if flank.is_finite() else sim.start_pos()
	if companion_actor == null:
		companion_actor = _partner_actor(lead, sim.companion_at)
	if not support.is_empty():
		var spot := sim.support_flank()
		sim.support_at = spot if spot.is_finite() else sim.start_pos()
		if support_actor == null:
			support_actor = _partner_actor(support, sim.support_at)
	# Rehearse both portraits in one hidden draw before the first combat frame.
	if DisplayServer.get_name() != "headless":
		var rehearsal := SubViewport.new()
		rehearsal.size = Vector2i(26 * members.size(), 26)
		rehearsal.render_target_update_mode = SubViewport.UPDATE_ONCE
		for i in members.size():
			var member: Dictionary = members[i]
			rehearsal.add_child(UI.place(UI.portrait(member.model, 26, int(member.level)), 26 * i, 0, 26, 26))
		add_child(rehearsal)
		await RenderingServer.frame_post_draw
		rehearsal.queue_free()
		if choice != companion_choice:
			return
	briefing.set_companion_ready(true)


class LeadSpecial:
	var key := Briefing.special_key()
	var attack := UI.label("", 8, UI.TEXT)
	var meter: ColorRect
	var cue := UI.outlined(UI.label("", 10, UI.TEXT), 4)
	var charge := 1.0
	var _until := 7.0
	var _used := false
	var _accent: Color

	func _init(hud: Control, sim: Sim, accent: Color) -> void:
		_accent = accent
		key.modulate = accent
		hud.add_child(UI.place(key, 19, 268, 45, 13))
		attack.text = sim.attack.name
		hud.add_child(UI.place(attack, 68, 268, 64, 13))
		hud.add_child(UI.place(UI.rect(UI.BORDER), 19, 283, 108, 2))
		meter = UI.rect(accent)
		meter.position = Vector2(19, 283)
		meter.size.y = 2
		hud.add_child(meter)
		var lead := "%s’s" % sim.companion.name if sim.companion.name.length() <= 8 else "your lead’s"
		cue.text = "One left-click fires your pistol + %s special  ·  Hold to repeat" % lead
		cue.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		hud.add_child(UI.place(cue, 144, 285, 352, 18))

	func launched(sim: Sim) -> void:
		if sim.dynamics != null and _used:
			return
		_used = true
		_until = sim.time + 1.1
		UI.set_text(cue, "%s used %s" % [sim.companion.name, sim.attack.name])
		cue.modulate = _accent

	func blocked(sim: Sim) -> void:
		_used = false
		_until = sim.regroup_until
		UI.set_text(cue, "%s needs a clear shot" % sim.companion.name)
		cue.modulate = UI.WARN

	func casting(now: float) -> bool:
		return _used and now < _until

	func sync(sim: Sim, bottom: float) -> void:
		# A blocked command has a brief retry delay, but spends no attack.
		charge = clampf(1.0 - sim.attack_cooldown / sim.attack_interval(), 0.0, 1.0) if _used else 1.0
		meter.size.x = 108.0 * charge
		cue.visible = sim.time < _until and bottom >= 247.0
		if cue.visible:
			cue.position.y = bottom - 25.0
			cue.modulate.a = clampf((_until - sim.time) / 0.25, 0.0, 1.0)


class PartnerCard:
	var portrait: UI.Art
	var status := UI.label("", 8, Color.WHITE)
	var level := UI.label("", 8, UI.GOOD)
	var progress := UI.label("", 8, UI.TEXT)
	var meter := UI.rect(UI.GOOD)

	func _init(hud: Control, y: int, member: Dictionary, action: String) -> void:
		portrait = UI.portrait(member.model, 26, int(member.level))
		portrait.mouse_filter = Control.MOUSE_FILTER_IGNORE
		hud.add_child(UI.place(portrait, 13, y + 3, 26, 26))
		hud.add_child(UI.place(UI.label(member.name, 10, UI.TEXT), 42, y + 1, 90, 15))
		status.text = action
		status.modulate = UI.DIM
		hud.add_child(UI.place(status, 42, y + 16, 90, 13))
		hud.add_child(UI.place(level, 19, y + 29, 39, 12))
		progress.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
		hud.add_child(UI.place(progress, 58, y + 29, 69, 12))
		hud.add_child(UI.place(UI.rect(UI.BORDER), 19, y + 42, 108, 3))
		# UI.place would restore its initial width after the first XP update.
		meter.position = Vector2(19, y + 42)
		meter.size.y = 3
		hud.add_child(meter)
		sync_xp(member)

	func sync_xp(member: Dictionary) -> void:
		portrait.creature_level = int(member.level)
		level.text = "LV %d" % member.level
		progress.text = Game.xp_progress(member)
		meter.size.x = 108.0 * Game.xp_fraction(member)


func _retreat_between_fields() -> void:
	if preparation != null or banked:
		return
	trip.enter(sim)
	_abandon()


func _begin() -> void:
	if overlay is Briefing and overlay.solo and not overlay.deploy.disabled:
		_map_route(sim.level.cell_at(sim.pos))
		sfx.start_field(sim, false)
		started = true
		_set_world_rendering(true)
		_present_camera(0.0)
		_close_overlay()
		Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
		return
	if not (overlay is Briefing) or overlay.deploy.disabled or companion_actor == null or sim.attack.is_empty():
		return
	if trip != null:
		trip.enter(sim)
	_refresh_relays()
	_map_route(sim.level.cell_at(sim.pos))
	Game.save["field_companion"] = sim.companion.id
	if not touchdown:
		Game.save["field_support"] = sim.support.get("id", -1)
	if not sim.support.is_empty():
		support_color = Game.type_color(sim.support.type).lightened(0.28)
		support_cast = CompanionCast.new(support_actor.family, support_color)
		world.add_child(support_cast)
		_hud_panel(Rect2(10, 166, 126, 50), support_color)
		support_card = PartnerCard.new(hud, 166, sim.support, "Support  ·  Auto")
		support_card.status.modulate = support_color
	companion_cast = CompanionCast.new(companion_actor.family, Game.type_color(sim.companion.type))
	world.add_child(companion_cast)
	call_color = Game.type_color(sim.companion.type).lightened(0.28)
	_hud_panel(Rect2(10, 220, 126, 91), call_color)
	lead_card = PartnerCard.new(hud, 220, sim.companion, "Lead  ·  Auto")
	special = LeadSpecial.new(hud, sim, call_color)
	call_label = UI.label("", 8, Color.WHITE)
	hud.add_child(UI.place(call_label, 19, 288, 114, 12))
	hud.add_child(UI.place(UI.rect(UI.BORDER), 19, 302, 108, 3))
	call_meter = UI.rect(call_color)
	hud.add_child(UI.place(call_meter, 19, 302, 108, 3))
	sfx.start_field(sim, touchdown)
	if EchoResponse.applies(sim):
		echo_response = EchoResponse.new()
		world.add_child(echo_response)
	started = true
	_set_world_rendering(true)
	if touchdown:
		pilot.hide()
		companion_actor.hide()
		flight = CrashFlight.new(landing_hull)
		add_child(UI.place(flight, 0, 0, 640, 360))
		flight.advance(camera, 0.0)
	else:
		hud.show()
		_present_camera(0.0)
	if sim.mission.is_empty() and Game.save.get("survivor_home", false) and not sim.companion.is_empty():
		_field_check_in()
	if sim.mission.has("arrival"):
		_radio(Game.field_message(sim.mission.arrival), true)
		if sim.mission.get("chapter") == 1:
			_taps()
	_update_hud()
	_close_overlay()
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED


func _field_check_in() -> void:
	var partner := String(sim.companion.name)
	var friend := String(sim.companion.get("field_friend", ""))
	var key := "lamp"
	if friend == "Mara" and Game.cores() <= 1:
		key = "pod"
	elif not friend.is_empty() and friend != "Mara" and Game.owned_count(friend) > 0:
		key = "friend_" + friend
	elif Game.cores() >= 6:
		key = "bunk"
	elif Game.cores() >= 3:
		key = "engine"
	if Game.save.get("last_check_in", "") == key:
		return
	Game.save["last_check_in"] = key
	if key == "pod":
		_radio("MARA  /  It was %s I heard first, through the floor of the pod. I thought I was tapping to myself." % partner)
		_taps()
	elif key.begins_with("friend_"):
		_radio("MARA  /  The %s you brought back is by the hatch again, waiting for %s." % [Game.model_name(friend), partner])
	elif key == "bunk":
		_radio("MARA  /  I’ve taken my bunk out. That gives us room for the last few passengers.")
	elif key == "engine":
		_radio("MARA  /  I heard our engine turn over today. Then I saw %s doing an impression of it." % partner)
	else:
		_radio("MARA  /  I’m leaving the lamp on. Follow it back if the radio goes quiet.")


func _close_overlay() -> void:
	if overlay != null:
		overlay.queue_free()
	overlay = null


func _haul() -> int:
	if trip == null:
		return sim.cells
	return trip.cells + (0 if trip.last_sector == trip.sector else sim.cells)


func _pause() -> void:
	sfx.pause_field(true)
	var box := _panel("PAUSED", UI.ACCENT)
	box.add_child(UI.place(UI.wrap_label("Turn back with %d of %d cells and all companion XP." % [floori(_haul() * float(Game.scavenge["death_keep"])), _haul()], 296, 8, UI.DIM), 172, 134, 296, 30))
	_look_control(box, 172)
	box.add_child(UI.place(UI.label("Left-click for Arc Pistol + %s. Hold to repeat." % sim.attack.name, 9, call_color), 172, 149, 296, 17))
	if trip != null and not trip.picks.is_empty():
		box.add_child(UI.place(UI.wrap_label("Bonds   /   " + "   ·   ".join(trip.picks), 296, 8, UI.WARN), 172, 201, 296, 31))
	elif sim.attack_rank > 0:
		var upgrade: Dictionary = sim.attack["upgrades"][sim.attack_rank - 1]
		box.add_child(UI.place(UI.wrap_label("%s  ·  %s" % [upgrade["name"], upgrade["tip"]], 296, 8, UI.WARN), 172, 201, 296, 31))
	else:
		box.add_child(UI.place(UI.wrap_label(sim.attack.tip, 296, 8, UI.TEXT), 172, 201, 296, 31))
	box.add_child(UI.place(UI.button("Turn back", _abandon, 9), 172, 242, 120, 22))
	box.add_child(UI.place(UI.primary(UI.button("RESUME", _resume, 10)), 348, 240, 120, 24))


func _resume() -> void:
	sfx.pause_field(false)
	_close_overlay()
	if flight == null:
		_present_camera(0.0)
		effects_layer.queue_redraw()
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED


func _abandon() -> void:
	sim.abandon()
	_finish()


func _xp_report(for_support := false) -> String:
	var member := sim.support if for_support else sim.companion
	var start := sim.support_starting_level if for_support else sim.starting_level
	var xp := sim.support_xp if for_support else sim.companion_xp
	var change := "Lv %d" % start
	if member.level > start:
		change += " to %d" % member.level
	var earned := "+%d XP" % xp if start < int(Game.econ.level_cap) else "MAX"
	return "%s  ·  %s  ·  %s" % [member.name, earned, change]


func _xp_rows(box: Control, x: int, y: int, width: int) -> void:
	box.add_child(UI.place(UI.label(_xp_report(), 9, UI.GOOD), x, y, width, 14))
	if not sim.support.is_empty():
		box.add_child(UI.place(UI.label(_xp_report(true), 9, support_color), x, y + 14, width, 14))


func _chapter_report(res: Dictionary) -> void:
	var title := "%02d  /  %s" % [trip.tier + 1 if trip != null else sim.mission.chapter, sim.mission.name]
	var chart := camp_chapter in [6, 14]
	var panel := _panel(title, UI.GOOD, Rect2(112, 12, 416, 336) if chart else Rect2(112, 64, 416, 216))
	panel.add_child(UI.place(UI.label("BACK AT CAMP", 8, UI.GOOD), 445, 28 if chart else 80, 68, 14))
	var box := panel
	if chart:
		var record := FlightRecord.new()
		record.approach = camp_chapter == 14
		record.sfx = sfx
		panel.add_child(UI.place(record, 128, 58, 384, 112))
		box = Control.new()
		box.mouse_filter = Control.MOUSE_FILTER_IGNORE
		panel.add_child(UI.place(box, 0, 68, 640, 292))
	var found := String(res.creature)
	var text_width := 384 if found.is_empty() else 260
	var passage: String = sim.mission.get("return_line", sim.mission.report) if camp_chapter > 0 else sim.mission.report
	box.add_child(UI.place(UI.wrap_label(Game.field_message(passage), text_width, 10, UI.TEXT), 128, 113, text_width, 70))
	var returned := "Brought back  /  " + String(sim.mission.keepsake)
	box.add_child(UI.place(UI.label(returned, 9, UI.ACCENT), 128, 184, text_width, 14))
	if not found.is_empty():
		var rescued := CompanionReveal.new()
		rescued.model = found
		box.add_child(UI.place(rescued, 394, 109, 118, 87))
		box.add_child(UI.place(UI.label("%s made it home with you." % Game.model_name(found), 9, UI.GOOD), 128, 201, 384, 15))
	elif res.survivor:
		box.add_child(UI.place(UI.label("Mara is safe at Wreck Camp.", 9, UI.GOOD), 128, 201, 384, 15))
	if trip != null:
		var times := PackedStringArray()
		for split in trip.splits:
			times.append(Game.Expedition.clock(split))
		var route := "RISK" if trip.branch == "risk" else "SHELTER"
		var record := "%s%s    /    %s" % [route, " BEST" if res.get("new_best", false) else "", "   ·   ".join(times)]
		box.add_child(UI.place(UI.label(record, 8, UI.GOOD), 128, 216, 288, 13))
		var combos := UI.label("Links  %d    Counters  %d" % [trip.links, trip.counters], 8, UI.ACCENT)
		combos.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
		box.add_child(UI.place(combos, 388, 216, 124, 13))
	else:
		UI.rule(box, 128, 225, 384, UI.BORDER)
	var stats := "%d:%02d   /   +%d cells   /   %d defeated" % [int(res.time) / 60, int(res.time) % 60, res.kept, res.kills]
	if camp_chapter > 0 and camp_chapter % 2 == 0:
		stats = "+%d cells   /   Core recovered   %d of 8" % [res.kept, Game.cores()]
	if trip != null:
		stats = "%s  /  %d kills  /  +%d cells" % [Game.Expedition.clock(res.time), res.kills, res.kept]
		if trip.reward > 0:
			stats += " (%d bonus)" % trip.reward
	box.add_child(UI.place(UI.label(stats, 8, UI.TEXT), 128, 230, 350, 14))
	if not sim.companion.is_empty():
		var skill := UI.label("%s  ×%d" % [Sim.field_skill(sim.companion.type), sim.calls_used], 8, call_color)
		skill.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
		box.add_child(UI.place(skill, 404, 201, 108, 15))
		_xp_rows(box, 128, 245, 212)
	box.add_child(UI.place(UI.primary(UI.button("MEET CREATURE" if found != "" else ("LIFT OFF" if camp_chapter == 16 else "BACK TO CAMP"), _leave, 10)), 348, 240, 164, 24))


func _bond_stop(fork := false) -> void:
	_close_overlay()
	keys.clear()
	locked = false
	attack_queued = false
	dash_queued = false
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	var stop := BondStop.new(trip, fork)
	overlay = stop
	stop.chosen.connect(_choose_pad.bind(fork), CONNECT_ONE_SHOT)
	add_child(UI.place(stop, 0, 0, 640, 360))


func _choose_pad(index: int, fork: bool) -> void:
	sfx.play("armory_latch", 0.7)
	if not fork:
		trip.pick(index)
		if trip.sector == 1:
			_bond_stop.call_deferred(true)
			return
	main.goto("scavenge", trip.depart(("shelter" if index == 0 else "risk") if fork else ""))


func _finish() -> void:
	if banked:
		return
	banked = true
	if trip != null:
		hud.hide()
	var res: Dictionary = sim.result() if trip == null else trip.collect(Game, sim)
	if res.is_empty():
		sfx.end_field(false)
		_bond_stop()
		return
	if trip != null:
		sim.companion_xp = trip.xp
		sim.support_xp = trip.assist_xp
		sim.starting_level = trip.start_level
		sim.support_starting_level = trip.support_level
		sim.calls_used = trip.calls
	var first: bool = res.field_mission != "" and not Game.save.field_missions.has(res.field_mission)
	var chart: bool = first and sim.mission.get("chapter") in [6, 14]
	sfx.end_field(sim.state == "extracted" and not chart)
	if touchdown:
		if flight != null:
			landing_hull.global_transform = flight.touchdown
			flight.queue_free()
			flight = null
		var reception := "The radio is live. Three taps from a pod on the ridge. Choose a region on the survey map and find Mara." if sim.state == "extracted" else "The creatures carried me back to the wreck. Choose a region and follow the signal to Mara’s pod."
		Game.add_log(reception)
		Game.bank_scavenge(res, region, true)
		var report := _panel("Signal acquired" if sim.state == "extracted" else "Back at the wreck", UI.WARN)
		report.add_child(UI.place(UI.wrap_label(reception, 296, 11, UI.TEXT), 172, 138, 296, 64))
		report.add_child(UI.place(UI.label(_xp_report(), 9, UI.GOOD), 172, 193, 296, 15))
		report.add_child(UI.place(UI.label("Reactor reserve   /   %d cells" % Game.cells(), 9, UI.CHARGE), 172, 212, 285, 15))
		report.add_child(UI.place(UI.primary(UI.button("WRECK CAMP", _leave, 10)), 332, 240, 136, 24))
		return
	res.kept = Game.bank_scavenge(res, region)
	if first and Game.save.field_missions.has(res.field_mission):
		camp_chapter = int(sim.mission.chapter)
	if res["field_mission"] != "":
		_chapter_report(res)
		return
	var titles := {"extracted": "EXTRACTED", "dead": "OVERRUN", "abandoned": "TURNED BACK"}
	var box := _panel(String(titles.get(res["state"], "RUN OVER")), UI.GOOD if res["state"] == "extracted" else UI.BAD, Rect2(156, 73, 328, 214))
	var found := String(res["creature"])
	var lines := "Cells collected: %d\nCells kept: %d\nCreatures defeated: %d\nTime: %d:%02d" % [res["cells"], res["kept"], res["kills"], int(res["time"]) / 60, int(res["time"]) % 60]
	box.add_child(UI.place(UI.wrap_label(lines, 174, 9, UI.TEXT), 172, 120, 174, 64))
	box.add_child(UI.place(UI.label("Reactor cells banked: %d" % Game.cells(), 9, UI.CHARGE), 172, 185, 174, 14))
	_xp_rows(box, 172, 200, 174)
	if found != "":
		var rescued := CompanionReveal.new()
		rescued.model = found
		box.add_child(UI.place(rescued, 350, 130, 118, 87))
		var message := "The surveyor and %s made it back to camp." if res["survivor"] else "%s made it out with you."
		var label := UI.label(message % Game.model_name(found), 8, UI.GOOD)
		box.add_child(UI.place(label, 172, 232, 296, 12))
	elif res["survivor"]:
		box.add_child(UI.place(UI.label("The surveyor made it back to camp.", 8, UI.GOOD), 172, 232, 296, 12))
	elif bool(res["calmed"]):
		box.add_child(UI.place(UI.label("The creature you calmed fled back into the dark.", 8, UI.WARN), 172, 232, 296, 12))
	box.add_child(UI.place(UI.primary(UI.button("MEET CREATURE" if found != "" else "BACK TO CAMP", _leave, 10)), 348, 250, 120, 24))


func _leave() -> void:
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	main.goto("hub", {"show_camp": true, "camp_chapter": camp_chapter})
