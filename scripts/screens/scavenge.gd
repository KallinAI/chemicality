extends Control
## Scavenge run: the survivor on foot, in first person. The rules live in scripts/scavenge/sim.gd;
## this screen presents the canyon, animated creatures, weapon and HUD. The camera and its
## crosshair use the same sight ray as the simulation. Cells and rescued creatures are banked
## when the run ends.

const UI = preload("res://scripts/ui.gd")
const Visuals = preload("res://scripts/visuals.gd")
const Sim = preload("res://scripts/scavenge/sim.gd")
const Sfx = preload("res://scripts/scavenge/sfx.gd")
const WildView = preload("res://scripts/scavenge/wild_view.gd")
const Terrain = preload("res://scripts/scavenge/terrain.gd")
const CreatureView = preload("res://scripts/scavenge/creature_view.gd")
const SpitView = preload("res://scripts/scavenge/spit_view.gd")
const CompanionReveal = preload("res://scripts/screens/companion_reveal.gd")

const NIGHT_SKY = preload("res://assets/art/scavenge/night-sky-v1.png")
const PISTOL_ART = preload("res://assets/art/scavenge/arc-pistol-v3.png")
const SCREEN_SIZE := Vector2(640, 360)
const CROSSHAIR := SCREEN_SIZE * 0.5
# Landmarks on the three-quarter painting, measured in texture UVs.
const MUZZLE_UV := Vector2(0.125, 0.056)
const REAR_SIGHT_UV := Vector2(0.500, 0.325)
const COIL_UVS := [Vector2(0.355, 0.249), Vector2(0.547, 0.254)]
const SHOT_COLOR := Color("#8ff5ff")
const FLASH_TIME := 0.11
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
var sfx
var region := ""
var region_col := Color.WHITE
var camera: Camera3D
var world_view: SubViewport
var world: Node3D
var _rendering_world := true
var sprites := {}
var pickup_nodes := {}
var spit_nodes := {}
## Short-lived particles and falling creature views.
var effects: Array = []
var hud: Control
var effects_layer: Control
var minimap: Control
var minimap_tiles: Control
var minimap_cell := Vector2i(-1, -1)
var gun: Control
var overlay: Control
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
var marker := 0.0
var marker_kill := false
var marker_crit := false
## The last hit landed on a shield (shielded regions), drawn in the shield color.
var marker_shield := false
var guardian_seen := false
var wild_actor: WildView
var beacon_dish: Node3D
var beacon_signal: ShaderMaterial
var solid_meshes: Dictionary[MeshInstance3D, TriangleMesh] = {}
var wild_ring: MeshInstance3D
var wild_glow: Color
var startled_until := 0.0
var settled_at := -10.0
var beacon_ring: MeshInstance3D
var seen := PackedByteArray()
static var _burst_mesh: BoxMesh
static var _web_combat_warmed := false


func _ready() -> void:
	region = String(params.get("region", Game.scavenge_region()))
	var reg := Game.region(region)
	var tid := String(reg.get("type", ""))
	region_col = Game.type_color(tid) if tid != "" else UI.ACCENT
	var seed_value: int = int(params.get("seed", Time.get_ticks_usec() % 2147483647))
	var wild := String(params.get("wild", Game.roll_sighting(region, seed_value)))
	sim = Sim.new(Game.scavenge, seed_value, tid, Game.region_tier(region), wild)
	seen.resize(sim.level.size * sim.level.size)
	sfx = Sfx.new()
	add_child(sfx)
	_build_world(tid, seed_value)
	_build_hud()
	_sync_world(0.0)
	_intro()
	if OS.has_feature("web") and not _web_combat_warmed:
		_warm_web_combat()


# --- 3D world -----------------------------------------------------------------

func _build_world(tid: String, seed_value: int) -> void:
	var container := SubViewportContainer.new()
	# Sample the 3D view finely enough to resolve shale edges and narrow foliage
	# beside the full-resolution HUD. Gameplay coordinates stay in logical pixels.
	var drawable := Vector2(get_window().size) / SCREEN_SIZE
	var render_scale := clampf(minf(drawable.x,drawable.y), 1.0, 1.5)
	var render_size := Vector2i(SCREEN_SIZE * render_scale)
	container.stretch = false
	container.scale = SCREEN_SIZE / Vector2(render_size)
	container.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	container.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(UI.place(container, 0, 0, render_size.x, render_size.y))
	world_view = SubViewport.new()
	world_view.size = render_size
	world_view.msaa_3d = Viewport.MSAA_2X
	world_view.canvas_item_default_texture_filter = Viewport.DEFAULT_CANVAS_ITEM_TEXTURE_FILTER_NEAREST
	container.add_child(world_view)
	world = Node3D.new()
	world_view.add_child(world)
	var env := Environment.new()
	var panorama := ShaderMaterial.new()
	panorama.shader = preload("res://assets/art/scavenge/expedition-sky.gdshader")
	panorama.set_shader_parameter("stars",NIGHT_SKY)
	var haze := Terrain.fog(tid).lerp(Color("#9294a1"),0.44).lerp(region_col,0.14)
	panorama.set_shader_parameter("haze",haze)
	var climate := maxi(0,Visuals.ORDER.find(tid))
	var elevations := [32.0,43.0,28.0,25.0,30.0,36.0,23.0,35.0]
	var air_colors := ["#71919f","#799aad","#ac8b78","#746f92","#687c90","#6e9290","#837897","#7d907c"]
	var sun_basis := Basis.from_euler(Vector3(deg_to_rad(-float(elevations[climate])),deg_to_rad(-37.0),0))
	panorama.set_shader_parameter("sun_direction",sun_basis*Vector3.BACK)
	panorama.set_shader_parameter("habitat",climate)
	panorama.set_shader_parameter("atmosphere",Color(air_colors[climate]))
	var cloud_cover := [0.58,0.69,0.40,0.53,0.64,0.91,0.52,0.73]
	panorama.set_shader_parameter("cloud_cover",cloud_cover[climate])
	panorama.set_shader_parameter("clouds",preload("res://assets/art/scavenge/field/high-clouds.jpg"))
	var horizon := sim.forward().rotated([1.19,-0.72,0.29,1.82,-1.08,2.13,-0.81,1.57][climate])
	panorama.set_shader_parameter("moon_dir",Vector3(horizon.x,0.39,horizon.y).normalized())
	var sky := Sky.new()
	sky.sky_material = panorama
	env.background_mode = Environment.BG_SKY
	env.sky = sky
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color("#a7c1d3")
	env.ambient_light_energy = 0.43
	env.fog_enabled = true
	env.fog_light_color = Terrain.fog(tid).lerp(haze,0.43)
	env.fog_density = 0.020
	env.fog_sky_affect = 0.11
	var we := WorldEnvironment.new()
	we.environment = env
	world.add_child(we)
	var key := DirectionalLight3D.new()
	key.basis = sun_basis
	key.light_color = Color("#ffe6c8")
	key.light_energy = 0.96
	key.light_specular = 0.46
	key.shadow_enabled = true
	key.directional_shadow_mode = DirectionalLight3D.SHADOW_ORTHOGONAL
	key.directional_shadow_max_distance = 17.0
	key.shadow_opacity = 0.79
	world.add_child(key)
	var fill := DirectionalLight3D.new()
	fill.rotation_degrees = Vector3(-23, 132, 0)
	fill.light_color = Color("#99b9f2")
	fill.light_energy = 0.23
	world.add_child(fill)
	camera = Camera3D.new()
	camera.fov = BASE_FOV
	camera.near = 0.05
	camera.far = 134.0
	world.add_child(camera)
	var terrain := Terrain.build(sim.level, tid, seed_value)
	world.add_child(terrain)
	_trace_mesh(terrain.get_node("Canyon"))
	_trace_mesh(terrain.get_node("Escarpments"))
	for piece: MeshInstance3D in terrain.get_node("GroundedLander").find_children("*","MeshInstance3D",true,false):
		_trace_mesh(piece)
	for piece: MeshInstance3D in terrain.get_node("Outcrops").find_children("*","MeshInstance3D",true,false):
		_trace_mesh(piece)
	sim.static_impact = _trace_static
	for e in sim.enemies:
		_enemy_sprite(e)
	for p in sim.pickups:
		_pickup_node(p)
	_beacon()
	if not sim.wild.is_empty():
		_wild_node()


func _trace_mesh(piece: MeshInstance3D) -> void:
	solid_meshes[piece] = piece.mesh.generate_triangle_mesh()


func _trace_static(origin: Vector3, direction: Vector3, limit: float) -> float:
	var nearest := limit
	for piece: MeshInstance3D in solid_meshes:
		var hit := solid_meshes[piece].intersect_segment(piece.to_local(origin),piece.to_local(origin + direction*nearest))
		if not hit.is_empty():
			nearest = origin.distance_to(piece.to_global(hit["position"]))
	return nearest


func _unshaded(col: Color) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.albedo_color = col
	if col.a < 1.0:
		m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	return m


## WebGL links the shader variants at first draw. Draw the combat models and
## effects once in a tiny private viewport while the briefing is up.
func _warm_web_combat() -> void:
	var warmup := SubViewport.new()
	warmup.size = Vector2i(96, 64)
	warmup.own_world_3d = true
	warmup.render_target_update_mode = SubViewport.UPDATE_ONCE
	add_child(warmup)
	for child in world.get_children():
		if child is DirectionalLight3D or child is WorldEnvironment:
			warmup.add_child(child.duplicate())
	var view := Camera3D.new()
	view.position = Vector3(0.0, 1.20, 4.2)
	warmup.add_child(view)
	view.look_at(Vector3(0.0, 0.92, 0.0))
	var kinds := ["crawler", "skitter", "brute", "titan"]
	for i in kinds.size():
		var kind: String = kinds[i]
		var actor := CreatureView.new({"kind": kind, "radius": Game.scavenge["kinds"][kind]["radius"],
			"pos": Vector2(-2.4 + i * 1.55, 0.0)})
		warmup.add_child(actor)
		if i == 0:
			actor.flash_shield(actor.global_position + Vector3.UP * 0.4, 0.0)
	warmup.add_child(SpitView.new({"id": 0, "kind": "crawler", "pos": Vector2(-0.6, 1.5), "vel": Vector2.RIGHT}))
	warmup.add_child(_spark_burst(Vector3(0.6, 0.7, 1.5), SHOT_COLOR, 3, 0.06, 1.0))
	warmup.add_child(_charge_lane())
	await RenderingServer.frame_post_draw
	_web_combat_warmed = true
	warmup.queue_free()


func _enemy_sprite(e: Dictionary) -> void:
	var view := CreatureView.new(e, sim.level)
	world.add_child(view)
	sprites[e["id"]] = view


func _pickup_node(p: Dictionary) -> void:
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
		_:
			var mi := MeshInstance3D.new()
			var gem := PrismMesh.new()
			gem.size = Vector3(0.23, 0.36, 0.23)
			var material := _unshaded(Color("#a7fdff"))
			material.emission_enabled = true
			material.emission = UI.CHARGE
			gem.material = material
			mi.mesh = gem
			mi.position.y = 0.38
			node.add_child(mi)
			node.add_child(Terrain.ground_light(Vector2.ZERO, 0.40, Color(UI.CHARGE, 0.5), false))
	world.add_child(node)
	pickup_nodes[p["id"]] = node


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


func _wild_node() -> void:
	var model := Game.model(String(sim.wild["model"]))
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
	wild_actor.pose(at, sim.pos, sim.time, dt, startled, greeting)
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


## A quick burst of small bits, for kills and shots hitting rock.
func _burst(at: Vector3, col: Color, amount: int, size: float, speed: float) -> void:
	var particles := _spark_burst(at, col, amount, size, speed)
	world.add_child(particles)
	effects.append({"node": particles, "life": 0.6, "total": 0.6})


func _spark_burst(at: Vector3, col: Color, amount: int, size: float, speed: float) -> CPUParticles3D:
	if _burst_mesh == null:
		_burst_mesh = BoxMesh.new()
		_burst_mesh.size = Vector3.ONE
		var material := _unshaded(Color.WHITE)
		material.vertex_color_use_as_albedo = true
		_burst_mesh.material = material
	var p := CPUParticles3D.new()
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
	_hud_panel(Rect2(10, 8, 318, 38), region_col)
	hud.add_child(UI.place(UI.label(String(Game.region(region).get("name", "Wilds")).to_upper(), 7, region_col.lightened(0.25)), 20, 11, 210, 10))
	objective = UI.label("", 9, UI.TEXT)
	hud.add_child(UI.place(objective, 20, 24, 300, 16))
	uplink_bar = Control.new()
	uplink_bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
	uplink_bar.draw.connect(_draw_uplink)
	hud.add_child(UI.place(uplink_bar, 20, 38, 296, 4))
	uplink_pct = UI.label("", 9, UI.CHARGE)
	uplink_pct.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	hud.add_child(UI.place(uplink_pct, 236, 22, 80, 14))
	_hud_panel(Rect2(522, 8, 108, 110), UI.ACCENT)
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
	toast = UI.outlined(UI.label("", 9, UI.CHARGE), 2)
	toast.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	hud.add_child(UI.place(toast, 170, 204, 300, 14))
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


## Crosshair, hit markers, the health bar, extraction progress, and red edges when hurt (strongest
## on the side the hit came from).
func _draw_effects() -> void:
	var c := CROSSHAIR
	var cross_col := Color(UI.TEXT, 0.92)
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
	return PISTOL_ART.get_size() * (156.0 / PISTOL_ART.get_height())


## Keep the painted bore aimed at the crosshair even while the hand sways or kicks back.
func _weapon_pose() -> Transform2D:
	var size := _weapon_size()
	var roll := sin(step_phase * PI) * 0.029 * sway + strafe_lean * 0.025
	var axis := ((MUZZLE_UV - REAR_SIGHT_UV) * size).normalized().rotated(roll)
	var kick := pow(clampf(recoil / RECOIL_TIME, 0.0, 1.0), 2.0)
	# A quick dip at footfall and a slower rise as weight transfers to the other foot.
	var plant := pow(0.5 + 0.5 * cos(step_phase * TAU), 2.4)
	var distance := 71.0 + (plant * 3.2 - 1.0) * sway + kick * 7.0
	return Transform2D(roll, CROSSHAIR - axis * distance)


func _draw_gun() -> void:
	var size := _weapon_size()
	var pose := _weapon_pose()
	var muzzle := pose.origin
	gun.draw_set_transform_matrix(pose)
	gun.draw_texture_rect(PISTOL_ART, Rect2(-MUZZLE_UV * size, size), false)
	# The heat cue sits on the painted coil windows above the frame.
	var heat_color := SHOT_COLOR.lerp(DANGER, smoothstep(0.35, 0.90, sim.heat))
	var heat_glow := smoothstep(0.25, 0.92, sim.heat)
	for uv in COIL_UVS:
		var coil: Vector2 = (uv - MUZZLE_UV) * size
		for i in range(4, 0, -1):
			gun.draw_circle(coil, i * 1.7, Color(heat_color, heat_glow * 0.10), true, -1, true)
		if vent > 0.0:
			for i in 5:
				var u := fposmod(sim.time * 1.25 + i * 0.21, 1.0)
				var steam: Vector2 = coil + Vector2((uv.x - REAR_SIGHT_UV.x) * u * 55, -u * 29)
				gun.draw_circle(steam, 1.0 + 4.0 * u, Color("#d7e1e0", vent * sin(u * PI) * 0.19), true, -1, true)
	gun.draw_set_transform(Vector2.ZERO)
	_draw_heat(heat_color)
	if flash <= 0.0:
		return
	var strength := clampf(flash / FLASH_TIME, 0.0, 1.0)
	if not camera.is_position_behind(shot_at):
		var impact := camera.unproject_position(shot_at) * SCREEN_SIZE / world_view.get_visible_rect().size
		var span := impact - muzzle
		var bolt := PackedVector2Array([muzzle])
		for i in range(1, 11):
			var u := float(i) / 11.0
			var jitter := sin(i * 17.2 + flash * 75.0) * sin(u * PI) * 2.2 * strength
			bolt.append(muzzle + span * u + span.normalized().orthogonal() * jitter)
		bolt.append(impact)
		gun.draw_polyline(bolt, Color(SHOT_COLOR, strength * 0.36), 3.2, true)
		gun.draw_polyline(bolt, Color(0.91, 1.0, 1.0, strength * 0.95), 1.0, true)
	var axis := (CROSSHAIR - muzzle).normalized()
	var fan := axis.orthogonal()
	var flare := PackedVector2Array([muzzle - axis * 3.0, muzzle + fan * 10.0 + axis * 4.0,
		muzzle + fan * 3.0 + axis * 8.0, muzzle + axis * 23.0, muzzle - fan * 2.0 + axis * 8.0,
		muzzle - fan * 10.0 + axis * 6.0])
	gun.draw_colored_polygon(flare, Color(SHOT_COLOR, strength * 0.92))
	gun.draw_circle(muzzle + axis * 3.0, 3.0, Color(0.94, 1.0, 1.0, strength))


func _draw_heat(col: Color) -> void:
	var at := Vector2(280, 327)
	var ink := Color(col, 0.95 if sim.heat > 0.7 else 0.66)
	var label := "VENTING" if sim.overheated else "HEAT"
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
	for y in lv.size:
		for x in lv.size:
			if seen[y * lv.size + x] == 1:
				minimap_tiles.draw_rect(Rect2(x * px, y * px, px, px), Color(region_col, 0.45))


func _draw_minimap() -> void:
	var lv = sim.level
	var px: float = 84.0 / lv.size
	var ex: Vector2 = sim.exit_pos() / lv.cell_size * px
	minimap.draw_rect(Rect2(ex - Vector2(2.5, 2.5), Vector2(5, 5)), UI.ACCENT, false, 1.0)
	if not sim.wild.is_empty() and (sim.wild["seen"] or sim.wild["calmed"]):
		var rc := Game.rarity_color(String(Game.model(String(sim.wild["model"]))["rarity"]))
		minimap.draw_circle(sim.wild["pos"] / lv.cell_size * px, 2.0, rc)
	for e in sim.enemies:
		if e["awake"]:
			minimap.draw_circle(e["pos"] / lv.cell_size * px, 1.2, UI.BAD)
	var me: Vector2 = sim.pos / lv.cell_size * px
	minimap.draw_line(me, me + sim.forward() * 5.0, UI.TEXT, 1.0)
	minimap.draw_circle(me, 1.8, UI.TEXT)
	minimap.draw_rect(Rect2(0, 0, 84, 84), UI.BORDER, false, 1.0)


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


func _update_hud() -> void:
	if displayed_hp != sim.hp:
		if (displayed_hp < 30) != (sim.hp < 30) or displayed_hp < 0.0:
			hp_label.add_theme_color_override("font_color", UI.BAD if sim.hp < 30 else UI.TEXT)
		displayed_hp = sim.hp
		UI.set_text(hp_label, "%d HP" % ceili(sim.hp))
		vitals_bar.queue_redraw()
	UI.set_text(cells_label, "%d" % sim.cells)
	var dist: float = sim.pos.distance_to(sim.exit_pos())
	var rel := angle_difference(sim.yaw, (sim.exit_pos() - sim.pos).angle())
	var arrow := "ahead" if absf(rel) < 0.4 else ("behind" if absf(rel) > 2.6 else ("right" if rel > 0.0 else "left"))
	UI.set_text(beacon_label, "%dm %s" % [roundi(dist), arrow])
	if exposure_gauge != null:
		var level := mini(10, floori(sim.radiation() * 10.0))
		if level != exposure_level:
			exposure_level = level
			UI.set_text(exposure_status, "DAMAGE" if level == 10 else ("MOVE" if level > 0 else "CLEAR"))
			exposure_status.add_theme_color_override("font_color", UI.BAD if level == 10 else (UI.WARN if level > 0 else UI.TEXT))
			exposure_gauge.queue_redraw()
	uplink_bar.visible = sim.extracting
	uplink_pct.visible = sim.extracting
	if sim.extracting:
		var pct := floori(100.0 * sim.extract_progress / float(sim.cfg["extract_seconds"]))
		var outside := not sim.in_extraction_zone()
		if pct != uplink_value or outside != uplink_paused:
			if hold_ring != null and outside != uplink_paused:
				var perimeter := hold_ring.mesh.material as ShaderMaterial
				perimeter.set_shader_parameter("tint", Color(UI.WARN if outside else SHOT_COLOR, 0.85))
			uplink_value = pct
			uplink_paused = outside
			var ink := UI.WARN if outside else UI.CHARGE
			objective.add_theme_color_override("font_color", ink)
			uplink_pct.add_theme_color_override("font_color", ink)
			UI.set_text(uplink_pct, "%d%% held" % pct if outside else "%d%%" % pct)
			uplink_bar.queue_redraw()
		var waves: Array = sim.cfg["extraction"]["waves"]
		var action := "RETURN TO BEACON" if outside else "UPLINK"
		UI.set_text(objective, "%s  ·  Wave %d/%d" % [action, sim.waves_sent, waves.size()] if not waves.is_empty() else action)
	else:
		var goal := "Reach the extraction beacon"
		if not sim.wild.is_empty() and sim.wild["calmed"]:
			goal = "%s is following you" % _wild_name()
		elif not sim.wild.is_empty() and sim.wild["seen"]:
			goal = "Stand beside %s to calm it" % _wild_name()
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


# --- Frames and input -----------------------------------------------------------

func _process(dt: float) -> void:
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
	gun.queue_redraw()
	minimap.queue_redraw()
	effects_layer.queue_redraw()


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
	if recharging and sim.dash_ready <= 0.0:
		dash_pulse_until = sim.time + 0.24
	camera.fov = lerpf(camera.fov, BASE_FOV + (DASH_FOV if sim.dash_time > 0.0 else 0.0), minf(1.0, dt * 18.0))
	_walk_feedback(dt)
	for ev in sim.events:
		_react(ev)
	if not guardian_seen and sim.enemies.any(func(e): return e["guardian"] and e["awake"]):
		guardian_seen = true
		_say("The beacon's guardian stirs!", UI.BAD)
		sfx.play("spawn")
	var here: Vector2i = sim.level.cell_at(sim.pos)
	if here != minimap_cell:
		minimap_cell = here
		for y in range(here.y - 3, here.y + 4):
			for x in range(here.x - 3, here.x + 4):
				if sim.level.is_open(Vector2i(x, y)):
					seen[y * sim.level.size + x] = 1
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
		"shot":
			shot_at = ev["at"]
			flash = FLASH_TIME
			recoil = RECOIL_TIME
			sfx.play("shot", 0.8)
		"hit":
			marker_crit = bool(ev.get("crit", false))
			marker_shield = bool(ev.get("shielded", false))
			if marker_shield and sprites.has(ev["id"]):
				sprites[ev["id"]].flash_shield(ev["at"], sim.time)
			sfx.play("crit" if marker_crit else "hit", 0.8)
			marker = 0.18 if marker_crit else 0.12
			marker_kill = false
			_burst(ev["at"], UI.WARN if marker_crit else SHOT_COLOR, 11 if marker_crit else 5, 0.034, 1.45)
		"kill":
			sfx.play("kill")
			marker = 0.2
			marker_kill = true
			_dying(ev)
			var at: Vector2 = ev["pos"]
			_burst(sim.level.on_floor(at,0.4), region_col.lightened(0.2), 11, 0.062, 2.6)
		"miss":
			_burst(ev["at"], Color("#d5bc9c"), 5, 0.035, 1.5)
		"hurt":
			sfx.play("hurt")
			if not sim.wild.is_empty() and not sim.wild["calmed"]:
				startled_until = sim.time + 0.42
		"pickup":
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
		"extract_start":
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
	var duration: float = CreatureView.FALL_TIME[actor.kind]
	effects.append({"node": actor, "life": duration, "total": duration, "defeated": true})


func _down(code: int) -> bool:
	return bool(keys.get(code, false))


func _sync_world(dt: float) -> void:
	if arc_bolt != null and arc_bolt.visible and sim.time >= arc_until:
		arc_bolt.visible = false
	for fuse: Dictionary in sim.fuses:
		var mark: MeshInstance3D = hazard_marks.get("fuse%d" % fuse["id"])
		if mark != null:
			var material := mark.mesh.material as ShaderMaterial
			material.set_shader_parameter("fuse_remaining", clampf(float(fuse["fuse"]) / float(sim.rule["fuse"]), 0.0, 1.0))
	camera.position = sim.eye_position()
	camera.look_at(camera.position + sim.sight_direction())
	var rear_plane := Plane(camera.basis.z, camera.position)
	var alive := {}
	for e in sim.enemies:
		alive[e["id"]] = true
		if not sprites.has(e["id"]):
			_enemy_sprite(e)
		var actor: CreatureView = sprites[e["id"]]
		actor.update_pose(e, sim.time, sim.pos, float(sim.cfg["windup"]), rear_plane)
		_sync_warning(e)
	for id in warnings.keys():
		if not alive.has(id):
			warnings[id].queue_free()
			warnings.erase(id)
	for id in sprites.keys():
		if not alive.has(id):
			sprites[id].queue_free()
			sprites.erase(id)
	var present := {}
	for p in sim.pickups:
		present[p["id"]] = true
		if not pickup_nodes.has(p["id"]):
			_pickup_node(p)
		if p["kind"] == "cell":
			var gem: MeshInstance3D = pickup_nodes[p["id"]].get_child(0)
			gem.rotation.y = sim.time * 2.2
			gem.position.y = 0.36 + sin(sim.time * 3.0 + p["id"]) * 0.075
	for id in pickup_nodes.keys():
		if not present.has(id):
			pickup_nodes[id].queue_free()
			pickup_nodes.erase(id)
	if wild_actor != null:
		_sync_wild(dt)
	var beacon_mat := beacon_ring.mesh.material as ShaderMaterial
	var charge := clampf(sim.extract_progress / float(sim.cfg["extract_seconds"]), 0.0, 1.0)
	beacon_signal.set_shader_parameter("phase", sim.time)
	beacon_signal.set_shader_parameter("charge", charge)
	beacon_dish.rotation.y = sim.time * 0.63 + charge * TAU
	beacon_mat.set_shader_parameter("tint", Color(SHOT_COLOR, 0.58 + sin(sim.time * 3.0) * 0.10 + charge * 0.31))
	var flying := {}
	for projectile in sim.projectiles:
		var id: int = projectile["id"]
		flying[id] = true
		if not spit_nodes.has(id):
			var view := SpitView.new(projectile,sim.level)
			world.add_child(view)
			spit_nodes[id] = view
		spit_nodes[id].pose(projectile, sim.time)
	for id in spit_nodes.keys():
		if not flying.has(id):
			spit_nodes[id].queue_free()
			spit_nodes.erase(id)
	for fx in effects.duplicate():
		fx["life"] -= dt
		if fx.get("defeated", false):
			fx["node"].fall(1.0 - clampf(float(fx["life"]) / float(fx["total"]), 0.0, 1.0))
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
			var motion: Vector2 = event.screen_relative.limit_length(160.0) * MOUSE_TURN * Game.look_speed()
			sim.look(motion.x, -motion.y)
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


func _intro() -> void:
	var box := _panel("SCAVENGE RUN", region_col)
	var reg := Game.region(region)
	box.add_child(UI.place(UI.label(String(reg.get("name", "The wilds")).to_upper(), 8, region_col.lightened(0.3)), 172, 130, 200, 12))
	var choices := Game.scavenge_regions()
	if choices.size() > 1:
		var at := choices.find(region)
		var prev_region := String(choices[(at - 1 + choices.size()) % choices.size()])
		var next_region := String(choices[(at + 1) % choices.size()])
		box.add_child(UI.place(UI.button("<", func(): main.goto("scavenge", {"region": prev_region}), 8), 400, 127, 30, 16))
		box.add_child(UI.place(UI.button(">", func(): main.goto("scavenge", {"region": next_region}), 8), 438, 127, 30, 16))
	box.add_child(UI.place(UI.wrap_label("Gather cells from crates and hostiles. Defend the beacon to keep them all. Fall or turn back and keep a quarter.", 296, 8, UI.DIM), 172, 144, 296, 32))
	if not sim.rule.is_empty():
		box.add_child(UI.place(UI.wrap_label("%s   ·   %s" % [String(sim.rule["name"]).to_upper(), String(sim.rule["tip"])], 296, 7, UI.WARN), 172, 176, 296, 18))
	box.add_child(UI.place(UI.wrap_label("WASD move  /  Mouse aim  /  Click fire  /  Space dash  /  Esc pause", 296, 7, UI.DIM), 172, 198, 296, 12))
	_look_control(box, 215)
	box.add_child(UI.place(UI.button("Back", _leave, 9), 172, 242, 100, 22))
	box.add_child(UI.place(UI.primary(UI.button("SET OUT", _begin, 10), region_col), 348, 240, 120, 24))


func _look_control(box: Control, y: float) -> void:
	box.add_child(UI.place(UI.label("Mouse sensitivity", 8, UI.DIM), 172, y, 95, 15))
	var readout := UI.label("%.2fx" % Game.look_speed(), 8, UI.TEXT)
	readout.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	box.add_child(UI.place(readout, 423, y, 45, 15))
	var slider := HSlider.new()
	slider.min_value = 0.25
	slider.max_value = 2.5
	slider.step = 0.05
	slider.value = Game.look_speed()
	slider.value_changed.connect(func(value: float):
		Game.set_look_speed(value)
		UI.set_text(readout, "%.2fx" % value)
	)
	box.add_child(UI.place(slider, 275, y, 142, 15))


func _begin() -> void:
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
	var box := _panel(String(titles.get(res["state"], "RUN OVER")), UI.GOOD if res["state"] == "extracted" else UI.BAD)
	var found := String(res["creature"])
	var lines := "Cells collected: %d\nCells kept: %d\nCreatures defeated: %d\nTime: %d:%02d" % [res["cells"], res["kept"], res["kills"], int(res["time"]) / 60, int(res["time"]) % 60]
	box.add_child(UI.place(UI.wrap_label(lines, 174, 9, UI.TEXT), 172, 134, 174, 64))
	box.add_child(UI.place(UI.label("Reactor cells banked: %d" % Game.cells(), 9, UI.CHARGE), 172, 202, 174, 14))
	if found != "":
		var rescued := CompanionReveal.new()
		rescued.model = found
		box.add_child(UI.place(rescued, 350, 130, 118, 87))
		var label := UI.label("%s made it out with you." % Game.model_name(found), 8, UI.GOOD)
		box.add_child(UI.place(label, 172, 222, 296, 12))
	elif bool(res["calmed"]):
		box.add_child(UI.place(UI.label("The creature you calmed fled back into the dark.", 8, UI.WARN), 172, 218, 296, 12))
	box.add_child(UI.place(UI.primary(UI.button("MEET CREATURE" if found != "" else "BACK TO CAMP", _leave, 10)), 348, 240, 120, 24))


func _leave() -> void:
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	main.goto("hub")
