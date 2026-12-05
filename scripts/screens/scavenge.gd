extends Control
## Scavenge run: the survivor on foot, in first person. The rules live in scripts/scavenge/sim.gd;
## this screen draws the map in 3D with creatures and props as pixel sprites that always face the
## camera (props-v3.png), reads the keyboard and mouse, plays the synthesized sounds (sfx.gd) and
## shows the HUD. Cells kept are banked as soon as the run ends. Some runs hold a wild creature of the
## region (Game.roll_sighting); calming it and extracting brings it to camp as a new companion.

const UI = preload("res://scripts/ui.gd")
const Visuals = preload("res://scripts/visuals.gd")
const Sim = preload("res://scripts/scavenge/sim.gd")
const Sfx = preload("res://scripts/scavenge/sfx.gd")
const Art = preload("res://scripts/art.gd")

const EYE := 1.15
## Radians of turn per pixel of mouse travel (on the 640x360 canvas), before the player's look speed.
const MOUSE_TURN := 0.0022
## One motion event moving farther than this is a glitch (browsers sometimes report a jump when
## pointer lock starts or the window loses focus), so it is capped.
const LOOK_SPIKE := 90.0
## How quickly queued mouse turn is applied: a frame or two of smoothing that evens out trackpads.
const LOOK_SMOOTH := 40.0
## props-v3.png cells.
const PROP := {"crawler": 0, "skitter": 1, "brute": 2, "titan": 3, "beacon": 4, "ship": 5, "crate": 6, "crystal": 7}
## Ground warnings for big attacks: a bright amber that stands out on every region's floor.
const WARN_MARK := Color("#ffd23f")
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
var world: Node3D
var sprites := {}
var pickup_nodes := {}
var glob_nodes := {}
## Short-lived 3D effects: {"node": Node3D, "life": seconds left, "total": seconds, "kind": "die"|"puff"}
var effects: Array = []
var hud: Control
var effects_layer: Control
var minimap: Control
var gun: Control
var overlay: Control
var toast: Label
var toast_time := 0.0
var cells_label: Label
var hp_label: Label
var objective: Label
var keys := {}
## The mouse is captured for aiming; losing it (Esc in the browser) pauses the run.
var locked := false
var started := false
var banked := false
var bob := 0.0
var flash := 0.0
var shake := 0.0
var marker := 0.0
var marker_kill := false
var guardian_seen := false
## The wild creature's billboard and the 2D canvas it is painted on.
var wild_sprite: Sprite3D
var wild_canvas: Node2D
var wild_ring: MeshInstance3D
var seen := PackedByteArray()
## Mouse turn waiting to be applied (radians).
var look := 0.0
## The gun's kick after a shot, 1 easing to 0.
var recoil := 0.0
## The arc of the latest shot, drawn from the muzzle to where it struck: {"to": Vector3, "life",
## "hit", "crit"}.
var bolt := {}
## Steam puffs off an overheated pistol, in screen space: {"p": Vector2, "v": Vector2, "life"}.
var steam: Array = []
var steam_timer := 0.0
var dry_click := 0.0
## Damage numbers that rise off creatures: {"at": Vector3, "text", "life", "crit"}.
var popups: Array = []
var marker_crit := false
## Ground markings for big attacks: a slam's reach and a charge's lane, by creature id.
var slam_nodes := {}
var charge_nodes := {}
var look_label: Label
## One-time hints already shown this run.
var _told := {}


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
	_build_world(tid)
	_build_hud()
	_intro()


# --- 3D world -----------------------------------------------------------------

func _build_world(tid: String) -> void:
	var container := SubViewportContainer.new()
	container.stretch = true
	container.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(UI.place(container, 0, 0, 640, 360))
	var view := SubViewport.new()
	view.size = Vector2i(640, 360)
	view.canvas_item_default_texture_filter = Viewport.DEFAULT_CANVAS_ITEM_TEXTURE_FILTER_NEAREST
	container.add_child(view)
	world = Node3D.new()
	view.add_child(world)
	var env := Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = Color("#070d14")
	env.fog_enabled = true
	env.fog_light_color = Color("#0b141c")
	env.fog_density = 0.065
	var we := WorldEnvironment.new()
	we.environment = env
	world.add_child(we)
	camera = Camera3D.new()
	camera.fov = 72.0
	camera.near = 0.05
	camera.far = 60.0
	world.add_child(camera)
	world.add_child(_map_mesh(tid))
	for e in sim.enemies:
		_enemy_sprite(e)
	for p in sim.pickups:
		_pickup_node(p)
	_beacon()
	if not sim.wild.is_empty():
		_wild_node()
	# The wrecked survey ship marks where the run began.
	var back: Vector2 = sim.start_pos() - sim.forward() * 1.2
	var ship := _prop_sprite(PROP["ship"], 1.6)
	ship.position = Vector3(back.x, 0.8, back.y)
	world.add_child(ship)


## Floor and walls as one mesh: the region's ground texture underfoot, and the same ground,
## shaded darker, on the canyon walls.
func _map_mesh(tid: String) -> MeshInstance3D:
	var lv = sim.level
	var cs: float = lv.cell_size
	var h := float(Game.scavenge["wall_height"])
	var tex := Visuals.texture("biomes-v3.png")
	var uv_rect := Rect2(0, 0, 1, 1)
	if tex != null:
		var r := Visuals.atlas_rect(tex, Visuals.slot(tid)).grow(-2.0)
		uv_rect = Rect2(r.position / tex.get_size(), r.size / tex.get_size())
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for y in lv.size:
		for x in lv.size:
			if not lv.is_open(Vector2i(x, y)):
				continue
			var x0: float = x * cs
			var z0: float = y * cs
			# Each floor tile shows a quarter of the ground picture, so it doesn't repeat every cell.
			var q := Vector2((x % 2) * 0.5, (y % 2) * 0.5)
			var sub := Rect2(uv_rect.position + q * uv_rect.size, uv_rect.size * 0.5)
			_quad(st, [Vector3(x0, 0, z0), Vector3(x0 + cs, 0, z0), Vector3(x0 + cs, 0, z0 + cs), Vector3(x0, 0, z0 + cs)], sub, Color(0.72, 0.72, 0.72))
			for d in [Vector2i.LEFT, Vector2i.RIGHT, Vector2i.UP, Vector2i.DOWN]:
				if lv.is_open(Vector2i(x, y) + d):
					continue
				var shade := 0.5 if d.x != 0 else 0.38
				var a: Vector3
				var b: Vector3
				match d:
					Vector2i.LEFT:
						a = Vector3(x0, 0, z0 + cs)
						b = Vector3(x0, 0, z0)
					Vector2i.RIGHT:
						a = Vector3(x0 + cs, 0, z0)
						b = Vector3(x0 + cs, 0, z0 + cs)
					Vector2i.UP:
						a = Vector3(x0, 0, z0)
						b = Vector3(x0 + cs, 0, z0)
					_:
						a = Vector3(x0 + cs, 0, z0 + cs)
						b = Vector3(x0, 0, z0 + cs)
				var up := Vector3(0, h, 0)
				_quad(st, [a + up, b + up, b, a], Rect2(uv_rect.position, Vector2(uv_rect.size.x * 0.5, uv_rect.size.y)), Color(shade, shade, shade))
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.vertex_color_use_as_albedo = true
	mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	mat.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
	mat.albedo_texture = tex
	st.set_material(mat)
	var mi := MeshInstance3D.new()
	mi.mesh = st.commit()
	return mi


func _quad(st: SurfaceTool, v: Array, uv: Rect2, col: Color) -> void:
	var uvs := [uv.position, Vector2(uv.end.x, uv.position.y), uv.end, Vector2(uv.position.x, uv.end.y)]
	for i in [0, 1, 2, 0, 2, 3]:
		st.set_color(col)
		st.set_uv(uvs[i])
		st.add_vertex(v[i])


func _unshaded(col: Color) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.albedo_color = col
	if col.a < 1.0:
		m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	return m


## A props-v3.png cell as an upright sprite `height` meters tall, centered on its node.
func _prop_sprite(index: int, height: float) -> Sprite3D:
	var s := Sprite3D.new()
	var tex := Visuals.texture("props-v3.png")
	s.texture = tex
	if tex != null:
		s.region_enabled = true
		s.region_rect = Visuals.atlas_rect(tex, index).grow(-1.0)
		s.pixel_size = height / s.region_rect.size.y
	s.billboard = BaseMaterial3D.BILLBOARD_FIXED_Y
	s.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
	s.alpha_cut = SpriteBase3D.ALPHA_CUT_DISCARD
	return s


func _tint() -> Color:
	return Color.WHITE.lerp(Game.type_color(sim.etype), 0.25) if sim.etype != "" else Color.WHITE


func _enemy_sprite(e: Dictionary) -> void:
	var s := _prop_sprite(int(PROP.get(e["kind"], 0)), float(e["height"]) * 1.35)
	s.modulate = _tint()
	world.add_child(s)
	sprites[e["id"]] = s


func _pickup_node(p: Dictionary) -> void:
	var node: Node3D
	match p["kind"]:
		"cache":
			node = _prop_sprite(PROP["crate"], 0.75)
			node.position = Vector3(p["pos"].x, 0.37, p["pos"].y)
		"medkit":
			var mi := MeshInstance3D.new()
			var box := BoxMesh.new()
			box.size = Vector3(0.45, 0.3, 0.45)
			box.material = _unshaded(UI.GOOD)
			mi.mesh = box
			var cross := MeshInstance3D.new()
			var bar := BoxMesh.new()
			bar.size = Vector3(0.3, 0.02, 0.08)
			bar.material = _unshaded(Color.WHITE)
			cross.mesh = bar
			cross.position.y = 0.16
			mi.add_child(cross)
			var cross2 := cross.duplicate()
			cross2.rotation.y = PI / 2.0
			mi.add_child(cross2)
			mi.position = Vector3(p["pos"].x, 0.15, p["pos"].y)
			node = mi
		_:
			# Reactor cells: small glowing shards.
			var mi := MeshInstance3D.new()
			var gem := PrismMesh.new()
			gem.size = Vector3(0.18, 0.3, 0.18)
			gem.material = _unshaded(UI.CHARGE.lightened(0.2))
			mi.mesh = gem
			mi.position = Vector3(p["pos"].x, 0.45, p["pos"].y)
			node = mi
	world.add_child(node)
	pickup_nodes[p["id"]] = node


## The extraction beacon: the reactor prop under a tall light, over a ring on the ground.
func _beacon() -> void:
	var at: Vector2 = sim.exit_pos()
	var reactor := _prop_sprite(PROP["beacon"], 1.8)
	reactor.position = Vector3(at.x, 0.9, at.y)
	world.add_child(reactor)
	var beam := MeshInstance3D.new()
	var cyl := CylinderMesh.new()
	cyl.top_radius = 0.12
	cyl.bottom_radius = 0.22
	cyl.height = 9.0
	cyl.material = _unshaded(Color(UI.CHARGE, 0.4))
	beam.mesh = cyl
	beam.position = Vector3(at.x, 6.0, at.y)
	world.add_child(beam)
	var ring := MeshInstance3D.new()
	var disc := CylinderMesh.new()
	disc.top_radius = float(Game.scavenge["extract_radius"])
	disc.bottom_radius = disc.top_radius
	disc.height = 0.02
	disc.material = _unshaded(Color(UI.CHARGE, 0.22))
	ring.mesh = disc
	ring.position = Vector3(at.x, 0.02, at.y)
	world.add_child(ring)


## The wild creature: its painted battle sprite, drawn into a small viewport each frame so it keeps
## its idle animation, shown on a camera-facing billboard over a faint ring that marks where to stand.
func _wild_node() -> void:
	var view := SubViewport.new()
	view.size = Vector2i(96, 96)
	view.transparent_bg = true
	view.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	view.canvas_item_default_texture_filter = Viewport.DEFAULT_CANVAS_ITEM_TEXTURE_FILTER_NEAREST
	add_child(view)
	wild_canvas = Node2D.new()
	view.add_child(wild_canvas)
	var cd := Game.model(String(sim.wild["model"]))
	wild_canvas.draw.connect(func():
		Art.creature(wild_canvas, Vector2(48, 70), cd, 2.6, Vector2(-1, 0.2), Time.get_ticks_msec() / 1000.0))
	wild_sprite = Sprite3D.new()
	wild_sprite.texture = view.get_texture()
	wild_sprite.billboard = BaseMaterial3D.BILLBOARD_FIXED_Y
	wild_sprite.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
	wild_sprite.shaded = false
	wild_sprite.alpha_cut = SpriteBase3D.ALPHA_CUT_DISCARD
	wild_sprite.pixel_size = 1.5 / 96.0
	world.add_child(wild_sprite)
	wild_ring = MeshInstance3D.new()
	var disc := CylinderMesh.new()
	disc.top_radius = float(Game.scavenge["discovery"]["calm_radius"])
	disc.bottom_radius = disc.top_radius
	disc.height = 0.02
	disc.material = _unshaded(Color(Game.rarity_color(String(cd["rarity"])), 0.16))
	wild_ring.mesh = disc
	world.add_child(wild_ring)


## The wild creature as the HUD names it: by name once met or calmed, else by rarity.
func _wild_name() -> String:
	var id := String(sim.wild["model"])
	return Game.model_name(id) if Game.has_met(id) or sim.wild["calmed"] else "an unknown %s creature" % String(Game.model(id)["rarity"])


## A quick burst of small bits, for kills and shots hitting rock.
func _burst(at: Vector2, height: float, col: Color, amount: int, size: float, speed: float) -> void:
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
	var mesh := BoxMesh.new()
	mesh.size = Vector3(size, size, size)
	mesh.material = _unshaded(col)
	p.mesh = mesh
	p.position = Vector3(at.x, height, at.y)
	world.add_child(p)
	effects.append({"node": p, "life": 0.6, "total": 0.6, "kind": "puff"})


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
	hud.add_child(UI.place(UI.rect(Color(0, 0, 0, 0.45)), 0, 0, 640, 22))
	objective = UI.label("", 8, UI.TEXT)
	hud.add_child(UI.place(objective, 10, 6, 520, 12))
	hp_label = UI.outlined(UI.label("", 10, UI.TEXT), 2)
	hud.add_child(UI.place(hp_label, 12, 334, 160, 16))
	cells_label = UI.outlined(UI.label("", 10, UI.CHARGE), 2)
	cells_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	hud.add_child(UI.place(cells_label, 468, 334, 160, 16))
	toast = UI.outlined(UI.label("", 9, UI.CHARGE), 2)
	toast.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	hud.add_child(UI.place(toast, 170, 252, 300, 14))
	minimap = Control.new()
	minimap.mouse_filter = Control.MOUSE_FILTER_IGNORE
	minimap.draw.connect(_draw_minimap)
	hud.add_child(UI.place(minimap, 640 - 92, 28, 84, 84))
	_update_hud()


## Crosshair, hit markers, the health bar, extraction progress, and red edges when hurt (strongest
## on the side the hit came from).
func _draw_effects() -> void:
	var c := Vector2(320, 180)
	var cross_col := Color(UI.TEXT, 0.85)
	for d in [Vector2.LEFT, Vector2.RIGHT, Vector2.UP, Vector2.DOWN]:
		effects_layer.draw_line(c + d * 3, c + d * 7, cross_col, 1.0)
	if marker > 0.0:
		var base_col := UI.BAD if marker_kill else (Color("#ffd75e") if marker_crit else Color.WHITE)
		var col := Color(base_col, minf(1.0, marker / 0.1))
		var r := 9.0 if marker_kill or marker_crit else 7.0
		for d in [Vector2(1, 1), Vector2(-1, 1), Vector2(1, -1), Vector2(-1, -1)]:
			effects_layer.draw_line(c + d * 4, c + d * r, col, 2.0 if marker_crit else 1.5)
	# Heat: a small arc under the crosshair that fills as the pistol heats, and a warning while it vents.
	if sim.heat > 0.02:
		var start := PI * 0.8
		var sweep := PI * 0.6
		effects_layer.draw_arc(c, 13.0, start, start - sweep, 20, Color(0, 0, 0, 0.45), 3.0)
		effects_layer.draw_arc(c, 13.0, start, start - sweep * sim.heat, 20, _heat_color(), 2.0)
	if sim.overheated and fmod(sim.time, 0.5) < 0.32:
		var font := get_theme_default_font()
		effects_layer.draw_string_outline(font, c + Vector2(-40, 30), "VENTING", HORIZONTAL_ALIGNMENT_CENTER, 80, 8, 3, Color(0, 0, 0, 0.8))
		effects_layer.draw_string(font, c + Vector2(-40, 30), "VENTING", HORIZONTAL_ALIGNMENT_CENTER, 80, 8, Color("#ff6a4a"))
	# Damage numbers rising off what was hit; weak-spot hits in gold.
	for p in popups:
		if camera.is_position_behind(p["at"]):
			continue
		var at := camera.unproject_position(p["at"])
		var k: float = clampf(p["life"] / 0.25, 0.0, 1.0)
		var size := 10 if p["crit"] else 8
		var font := get_theme_default_font()
		effects_layer.draw_string_outline(font, at + Vector2(-30, 0), p["text"], HORIZONTAL_ALIGNMENT_CENTER, 60, size, 3, Color(0, 0, 0, 0.8 * k))
		effects_layer.draw_string(font, at + Vector2(-30, 0), p["text"], HORIZONTAL_ALIGNMENT_CENTER, 60, size, Color(Color("#ffd75e") if p["crit"] else Color.WHITE, k))
	# Health bar beside the number.
	var frac: float = sim.hp / sim.max_hp
	effects_layer.draw_rect(Rect2(58, 339, 90, 6), Color(0, 0, 0, 0.6))
	effects_layer.draw_rect(Rect2(58, 339, 90 * frac, 6), UI.GOOD.lerp(UI.BAD, 1.0 - frac))
	if sim.extract_progress > 0.0:
		var t: float = sim.extract_progress / float(Game.scavenge["extract_seconds"])
		effects_layer.draw_arc(c, 22.0, -PI / 2.0, -PI / 2.0 + TAU * t, 40, UI.CHARGE, 3.0)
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


## The arc pistol's coil color for its heat: the region's charge color when cool, through amber to
## red-hot, pulsing while it vents.
func _heat_color() -> Color:
	var cool := region_col.lightened(0.35)
	var col := cool.lerp(Color("#ffb347"), clampf(sim.heat * 1.6, 0.0, 1.0)).lerp(Color("#ff4b3a"), clampf(sim.heat * 2.0 - 1.0, 0.0, 1.0))
	if sim.overheated:
		col = Color("#ff4b3a").lerp(Color("#ffd7c2"), 0.5 + 0.5 * sin(sim.time * 22.0))
	return col


## Where the gun sits on screen this frame, with sway and kick.
func _gun_base() -> Vector2:
	var sway := Vector2(sin(bob) * 5.0, absf(cos(bob)) * 4.0)
	var k := recoil * recoil
	return Vector2(392, 316) + sway + Vector2(6.0, 14.0) * k


func _draw_gun() -> void:
	var base := _gun_base()
	# Between the prong tips, matching the barrel drawn below.
	# The kick tips the pistol up and back around the grip.
	var pivot := base + Vector2(10, 50)
	var tilt := -0.16 * recoil * recoil
	var o := -Vector2(10, 50)
	var muzzle := pivot + (o + Vector2(-29, -66)).rotated(tilt)
	_draw_bolt(muzzle)
	gun.draw_set_transform(pivot, tilt, Vector2.ONE)
	var dark := Color("#0a131b")
	var heat_col := _heat_color()
	var housing := PackedVector2Array([o + Vector2(-22, -10), o + Vector2(12, -18), o + Vector2(38, 44), o + Vector2(30, 64), o + Vector2(-10, 64), o + Vector2(-24, 22)])
	gun.draw_colored_polygon(housing, Color("#2b3a45"))
	gun.draw_polyline(housing + PackedVector2Array([housing[0]]), dark, 2.0)
	var barrel := PackedVector2Array([o + Vector2(-40, -48), o + Vector2(-18, -58), o + Vector2(10, -8), o + Vector2(-16, 2)])
	# Two emitter prongs at the tip, with the arc crackling between them.
	var prong_a := PackedVector2Array([barrel[0], barrel[0] + Vector2(-6, -12), barrel[0] + Vector2(-1, -14), barrel[0] + Vector2(5, -3)])
	var prong_b := PackedVector2Array([barrel[1] + Vector2(-5, 2), barrel[1] + Vector2(-4, -12), barrel[1] + Vector2(1, -13), barrel[1]])
	for prong in [prong_a, prong_b]:
		gun.draw_colored_polygon(prong, Color("#4a6070"))
		gun.draw_polyline(prong + PackedVector2Array([prong[0]]), dark, 1.5)
	gun.draw_colored_polygon(barrel, Color("#3d5160"))
	# Heat glows through the barrel plating.
	if sim.heat > 0.05:
		gun.draw_colored_polygon(barrel, Color(heat_col, 0.35 * sim.heat))
	gun.draw_polyline(barrel + PackedVector2Array([barrel[0]]), dark, 2.0)
	# Three coils: they light as the weapon recharges between shots and shift color as it heats.
	var charged := 1.0 - sim.shot_cooldown / float(Game.scavenge["weapon"]["cooldown"])
	for k in 3:
		var t := 0.25 + k * 0.22
		var lit := charged >= (k + 1) / 3.0 and not sim.overheated
		var a := barrel[0].lerp(barrel[3], t)
		var b := barrel[1].lerp(barrel[2], t)
		if lit or sim.overheated:
			gun.draw_line(a, b, Color(heat_col, 0.35), 5.0)
		gun.draw_line(a, b, heat_col if lit or sim.overheated else Color("#4d6266"), 2.0)
	# A live arc flickers between the prong tips while the pistol is charged and ready.
	var tip_a := prong_a[2]
	var tip_b := prong_b[2]
	if charged >= 1.0 and not sim.overheated and randf() < 0.6:
		var mid := tip_a.lerp(tip_b, 0.5) + Vector2(randf_range(-2, 2), randf_range(-4, 1))
		gun.draw_polyline(PackedVector2Array([tip_a, mid, tip_b]), Color(heat_col, 0.5), 3.0)
		gun.draw_polyline(PackedVector2Array([tip_a, mid, tip_b]), Color(1, 1, 1, 0.9), 1.0)
	gun.draw_circle(tip_a, 1.6, heat_col)
	gun.draw_circle(tip_b, 1.6, heat_col)
	gun.draw_circle(o + Vector2(-28, -53), 5.0, dark)
	gun.draw_circle(o + Vector2(-28, -53), 2.5, heat_col.lightened(0.3))
	gun.draw_line(o + Vector2(-6, 30), o + Vector2(22, 24), Color("#4d6266"), 3.0)
	gun.draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
	# Muzzle flare: a starburst in the region's color around a white-hot core.
	if flash > 0.0:
		var f := flash / 0.08
		gun.draw_circle(muzzle, 16.0 * f, Color(region_col.lightened(0.4), 0.3 * f))
		for i in 6:
			var ang := randf() * TAU
			var len := randf_range(8.0, 18.0) * f
			var side := Vector2.from_angle(ang + PI / 2.0) * 2.2
			gun.draw_colored_polygon(PackedVector2Array([muzzle + side, muzzle + Vector2.from_angle(ang) * len, muzzle - side]), Color(region_col.lightened(0.6), 0.85))
		gun.draw_circle(muzzle, 5.0 * f + 1.0, Color(1, 1, 0.92))
	for puff in steam:
		var k: float = puff["life"] / 0.7
		gun.draw_circle(puff["p"], 4.0 + (1.0 - k) * 9.0, Color(0.88, 0.9, 0.92, 0.6 * k))
		gun.draw_circle(puff["p"] + Vector2(-1, -1), 2.0 + (1.0 - k) * 5.0, Color(1, 1, 1, 0.5 * k))


## The shot as a jagged arc of lightning from the muzzle to where it struck, re-drawn every frame so
## it crackles, with a few forks and a burst of sparks at the far end.
func _draw_bolt(muzzle: Vector2) -> void:
	if bolt.is_empty() or camera.is_position_behind(bolt["to"]):
		return
	var a: float = bolt["life"] / 0.12
	var end := camera.unproject_position(bolt["to"])
	var span := end - muzzle
	var n := clampi(int(span.length() / 12.0), 6, 16)
	var normal := Vector2(-span.y, span.x).normalized()
	var amp := minf(9.0, span.length() * 0.05)
	var pts := PackedVector2Array([muzzle])
	for i in range(1, n):
		var t := float(i) / n
		pts.append(muzzle + span * t + normal * randf_range(-1.0, 1.0) * amp * sin(PI * t))
	pts.append(end)
	var col := Color("#ffd75e") if bolt["crit"] else region_col.lightened(0.45)
	var w := 0.5 + 0.5 * a
	gun.draw_polyline(pts, Color(col, 0.22 * a), 8.0 * w)
	gun.draw_polyline(pts, Color(col, 0.75 * a), 3.0 * w)
	gun.draw_polyline(pts, Color(1, 1, 1, a), 1.2)
	for fork in 2:
		var i := randi_range(2, n - 2)
		var p := pts[i]
		var fk := PackedVector2Array([p])
		for s in 3:
			p += (span.normalized().rotated(randf_range(-0.9, 0.9))) * randf_range(5.0, 11.0) + normal * randf_range(-4.0, 4.0)
			fk.append(p)
		gun.draw_polyline(fk, Color(col, 0.6 * a), 1.0)
	# Impact: a glow and sparks; brighter and wider on a weak spot.
	var big := 1.6 if bolt["crit"] else 1.0
	if bolt["hit"]:
		gun.draw_circle(end, 10.0 * big * a, Color(col, 0.35 * a))
	gun.draw_circle(end, 3.0 * big, Color(1, 1, 1, a))
	for i in 7:
		var d := Vector2.from_angle(randf() * TAU)
		gun.draw_line(end + d * 2.0, end + d * randf_range(5.0, 12.0) * big, Color(col.lightened(0.3), a), 1.0)
	if bolt["crit"]:
		gun.draw_arc(end, (1.0 - a) * 22.0 + 4.0, 0.0, TAU, 24, Color(col, a), 1.5)


func _draw_minimap() -> void:
	var lv = sim.level
	var px: float = 84.0 / lv.size
	minimap.draw_rect(Rect2(0, 0, 84, 84), Color(0, 0, 0, 0.55))
	for y in lv.size:
		for x in lv.size:
			if seen[y * lv.size + x] == 1:
				minimap.draw_rect(Rect2(x * px, y * px, px, px), Color(region_col, 0.45))
	var ex: Vector2 = sim.exit_pos() / lv.cell_size * px
	minimap.draw_circle(ex, 2.5, UI.CHARGE)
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


func _update_hud() -> void:
	UI.set_text(hp_label, "HP %d" % ceili(sim.hp))
	hp_label.add_theme_color_override("font_color", UI.BAD if sim.hp < 30 else UI.TEXT)
	UI.set_text(cells_label, "CELLS %d" % sim.cells)
	var dist: float = sim.pos.distance_to(sim.exit_pos())
	if sim.extract_progress > 0.0:
		UI.set_text(objective, "EXTRACTING... hold position")
	else:
		var rel := angle_difference(sim.yaw, (sim.exit_pos() - sim.pos).angle())
		var arrow := "ahead" if absf(rel) < 0.4 else ("behind" if absf(rel) > 2.6 else ("right" if rel > 0.0 else "left"))
		var goal := "Reach it to keep your cells"
		if not sim.wild.is_empty() and sim.wild["calmed"]:
			goal = "%s is following you" % _wild_name()
		elif not sim.wild.is_empty() and sim.wild["seen"]:
			goal = "Stand beside %s to calm it" % _wild_name()
		UI.set_text(objective, "%s  /  Beacon %dm %s  /  %s" % [Game.region(region).get("name", "Wilds"), roundi(dist), arrow, goal])


## Steam puffs off the barrel while the pistol vents after overheating.
func _update_steam(dt: float) -> void:
	steam_timer -= dt
	if sim.overheated and steam_timer <= 0.0:
		steam_timer = 0.06
		var base := _gun_base()
		steam.append({"p": base + Vector2(randf_range(-30, -4), randf_range(-50, -20)), "v": Vector2(randf_range(-14, 6), randf_range(-40, -24)), "life": 0.7})
	for puff in steam.duplicate():
		puff["life"] -= dt
		puff["p"] += puff["v"] * dt
		if puff["life"] <= 0.0:
			steam.erase(puff)


func _say(text: String, col := UI.CHARGE) -> void:
	UI.set_text(toast, text)
	toast.add_theme_color_override("font_color", col)
	toast_time = 1.6


# --- Frames and input -----------------------------------------------------------

func _process(dt: float) -> void:
	# The last shot's arc fades before this frame's firing, so a new one is always drawn at least once.
	if not bolt.is_empty():
		bolt["life"] -= minf(dt, 0.05)
		if bolt["life"] <= 0.0:
			bolt = {}
	if sim.state == "playing" and started and not paused and overlay == null:
		# The browser drops the pointer lock itself when Esc is pressed; treat losing it as pausing.
		if Input.mouse_mode == Input.MOUSE_MODE_CAPTURED:
			locked = true
		if locked and Input.mouse_mode != Input.MOUSE_MODE_CAPTURED:
			_pause()
		else:
			_play(minf(dt, 0.05))
	_sync_world(dt)
	toast_time = maxf(0.0, toast_time - dt)
	toast.modulate.a = clampf(toast_time / 0.4, 0.0, 1.0)
	flash = maxf(0.0, flash - dt)
	recoil = maxf(0.0, recoil - dt * 7.0)
	_update_steam(dt)
	for p in popups.duplicate():
		p["life"] -= dt
		p["at"].y += dt * 0.7
		if p["life"] <= 0.0:
			popups.erase(p)
	marker = maxf(0.0, marker - dt)
	shake = maxf(0.0, shake - dt)
	_update_hud()
	gun.queue_redraw()
	minimap.queue_redraw()
	effects_layer.queue_redraw()


func _play(dt: float) -> void:
	var move := Vector2(float(_down(KEY_D)) - float(_down(KEY_A)), float(_down(KEY_W)) - float(_down(KEY_S)))
	var turn := (float(_down(KEY_RIGHT)) - float(_down(KEY_LEFT)) + float(_down(KEY_E)) - float(_down(KEY_Q))) * float(Game.scavenge["player"]["turn_speed"]) * dt
	var take := look * (1.0 - exp(-dt * LOOK_SMOOTH))
	look -= take
	turn += take
	dry_click = maxf(0.0, dry_click - dt)
	if _down(KEY_SPACE) or _down(KEY_MOUSE_FIRE):
		if sim.shoot():
			flash = 0.08
			recoil = 1.0
		elif sim.overheated and dry_click <= 0.0:
			dry_click = 0.3
			sfx.play("empty", 0.8)
	var events: Array = sim.events.duplicate()
	sim.step(dt, move, turn)
	events.append_array(sim.events)
	if move != Vector2.ZERO:
		bob += dt * 9.0
	for ev in events:
		_react(ev)
	if not guardian_seen and sim.enemies.any(func(e): return e["guardian"] and e["awake"]):
		guardian_seen = true
		_say("The beacon's guardian stirs!", UI.BAD)
		sfx.play("spawn")
	# Remember what the survivor has seen nearby for the minimap.
	var here: Vector2i = sim.level.cell_at(sim.pos)
	for y in range(here.y - 3, here.y + 4):
		for x in range(here.x - 3, here.x + 4):
			if sim.level.is_open(Vector2i(x, y)):
				seen[y * sim.level.size + x] = 1
	if sim.state != "playing":
		if sim.state == "extracted":
			sfx.play("extract")
		_finish()


## Sounds and effects for what just happened in the run.
func _react(ev: Dictionary) -> void:
	match ev["type"]:
		"shot":
			sfx.play("shot", 0.8)
			var to: Vector2 = ev["to"]
			# Ends on the creature's body if it struck one, else on the wall at eye height.
			var height := EYE - 0.1
			if ev["hit"]:
				height = minf(EYE - 0.1, 0.6)
			bolt = {"to": Vector3(to.x, height, to.y) - Vector3(ev["dir"].x, 0, ev["dir"].y) * 0.15, "life": 0.12, "hit": ev["hit"], "crit": ev.get("crit", false)}
		"hit":
			sfx.play("crit" if ev["crit"] else "hit", 0.9)
			marker = 0.12
			marker_kill = false
			marker_crit = ev["crit"]
			if bolt.has("to"):
				bolt["crit"] = ev["crit"]
				bolt["to"].y = clampf(float(ev["height"]) * 0.7, 0.3, EYE - 0.1)
			popups.append({"at": Vector3(ev["at"].x, float(ev["height"]) * 1.35 + 0.1, ev["at"].y), "text": str(roundi(ev["damage"])), "life": 0.6, "crit": ev["crit"]})
			_burst(ev["at"], float(ev["height"]) * 0.6, region_col.lightened(0.5), 6 if ev["crit"] else 3, 0.05, 3.0)
		"overheat":
			sfx.play("overheat")
			_say("Overheated! Venting...", Color("#ff6a4a"))
		"vented":
			sfx.play("vent", 0.6)
		"rush":
			sfx.play("charge", _volume_of(ev["id"]) * 0.8)
		"slam_windup":
			sfx.play("windup", 1.0)
		"slam":
			sfx.play("slam", 1.0)
			shake = maxf(shake, 0.3 if sim.pos.distance_to(ev["at"]) < ev["radius"] + 1.0 else 0.12)
			_slam_dust(ev["at"], ev["radius"])
		"charge_windup":
			sfx.play("charge", _volume_of(ev["id"]))
			if not _told.has("charge"):
				_told["charge"] = true
				_say("It's lowering its head: get out of its path!", UI.BAD)
		"charge":
			sfx.play("spawn", 0.8)
		"crash":
			sfx.play("slam", 0.7)
			shake = maxf(shake, 0.15)
			_burst(ev["at"], 1.0, Color("#b9c7c3"), 12, 0.08, 3.5)
			_say("It slammed into the wall. It's dazed!", UI.GOOD)
		"kill":
			sfx.play("kill")
			marker = 0.2
			marker_kill = true
			_dying(ev)
			_burst(ev["pos"], 0.5, Game.type_color(sim.etype).lightened(0.2) if sim.etype != "" else UI.TEXT, 14, 0.08, 4.0)
		"miss":
			_burst(ev["at"] - sim.forward() * 0.1, EYE - 0.1, Color("#b9c7c3"), 5, 0.04, 2.0)
		"hurt":
			sfx.play("hurt")
			shake = 0.25
		"pickup":
			if ev["kind"] == "medkit":
				sfx.play("medkit")
				_say("+%d HP" % int(ev["amount"]), UI.GOOD)
			else:
				sfx.play("pickup", 0.7)
				_say("+%d cells" % int(ev["amount"]))
		"windup":
			sfx.play("windup", _volume_of(ev.get("id", -1)))
		"spit":
			sfx.play("spit", _volume_of(ev.get("id", -1)))
		"splat":
			sfx.play("splat", 0.4)
		"spawn":
			sfx.play("spawn")
			var behind: bool = ev.has("at") and sim.forward().dot((ev["at"] - sim.pos).normalized()) < -0.2
			_say("Something is coming up behind you..." if behind else "Something heard you...", UI.WARN)
		"wild_seen":
			sfx.play("medkit", 0.7)
			_say("Something is watching you. It isn't hostile...", Game.rarity_color(String(Game.model(String(sim.wild["model"]))["rarity"])))
		"ambush":
			sfx.play("spawn")
			_say("The commotion drew a pack!", UI.BAD)
		"calmed":
			sfx.play("extract", 0.8)
			_say("%s trusts you. Get it to the beacon!" % _wild_name(), UI.GOOD)


func _volume_of(id) -> float:
	for e in sim.enemies:
		if e["id"] == id:
			return clampf(1.2 - sim.pos.distance_to(e["pos"]) / 14.0, 0.15, 1.0)
	return 0.5


## A slam throws up a ring of dust as far as it reaches.
func _slam_dust(at: Vector2, radius: float) -> void:
	for i in 10:
		var d := Vector2.from_angle(i * TAU / 10.0)
		_burst(at + d * radius * 0.9, 0.15, Color("#9aa7a3"), 4, 0.09, 2.5)


## A flat marking on the floor: a disc or a strip, for telegraphing big attacks.
func _ground_mark(col: Color) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	var plane := PlaneMesh.new()
	plane.size = Vector2.ONE
	var mat := _unshaded(col)
	mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	plane.material = mat
	mi.mesh = plane
	world.add_child(mi)
	return mi


## Draws what a big creature is about to do: a red disc that fills toward a slam's full reach, and
## the lane a charge will run down (it narrows once the aim is locked).
func _telegraphs(e: Dictionary) -> void:
	var id = e["id"]
	if e["slamming"]:
		var r := float(e["slam"]["radius"])
		if not slam_nodes.has(id):
			var outer := MeshInstance3D.new()
			var inner := MeshInstance3D.new()
			# A hard bright edge so the reach reads on any floor.
			var edge := MeshInstance3D.new()
			var torus := TorusMesh.new()
			torus.inner_radius = r - 0.1
			torus.outer_radius = r
			torus.rings = 48
			torus.material = _unshaded(Color(WARN_MARK, 0.85))
			edge.mesh = torus
			edge.scale = Vector3(1, 0.05, 1)
			for n in [outer, inner, edge]:
				world.add_child(n)
			slam_nodes[id] = [outer, inner, edge]
		var fill: float = 1.0 - e["windup"] / float(e["slam"]["windup"])
		var nodes: Array = slam_nodes[id]
		nodes[0].mesh = _disc_mesh(r, Color(WARN_MARK, 0.14))
		nodes[1].mesh = _disc_mesh(maxf(0.1, r * fill), Color(WARN_MARK, 0.38))
		for k in 3:
			nodes[k].position = Vector3(e["pos"].x, 0.03 + k * 0.004, e["pos"].y)
	elif slam_nodes.has(id):
		for n in slam_nodes[id]:
			n.queue_free()
		slam_nodes.erase(id)
	if e["charge_state"] == "aim":
		if not charge_nodes.has(id):
			charge_nodes[id] = _ground_mark(Color(WARN_MARK, 0.3))
		var lane: Vector2 = e["charge_dir"]
		var length := float(e["charge"]["range"][1])
		var locked: bool = e["charge_time"] <= float(e["charge"].get("lock", 0.4))
		var width: float = (e["radius"] + 0.35) * 2.0 * (1.0 if locked else 1.3)
		var mi: MeshInstance3D = charge_nodes[id]
		mi.scale = Vector3(length, 1, width)
		mi.rotation = Vector3(0, -lane.angle(), 0)
		var mid: Vector2 = e["pos"] + lane * length * 0.5
		mi.position = Vector3(mid.x, 0.03, mid.y)
		(mi.mesh as PlaneMesh).material.albedo_color = Color(WARN_MARK, 0.5 if locked else 0.22 + 0.1 * sin(sim.time * 20.0))
	elif charge_nodes.has(id):
		charge_nodes[id].queue_free()
		charge_nodes.erase(id)


var _discs := {}


## A flat disc of radius `r`, cached by size so the slam marker doesn't build a mesh every frame.
func _disc_mesh(r: float, col: Color) -> Mesh:
	var key := "%.2f/%s" % [snappedf(r, 0.05), col.to_html()]
	if not _discs.has(key):
		var disc := CylinderMesh.new()
		disc.top_radius = snappedf(r, 0.05)
		disc.bottom_radius = disc.top_radius
		disc.height = 0.01
		disc.radial_segments = 32
		disc.material = _unshaded(col)
		_discs[key] = disc
	return _discs[key]


## A killed creature's sprite flashes and shrinks away instead of vanishing.
func _dying(ev: Dictionary) -> void:
	if not sprites.has(ev["id"]):
		return
	var s: Sprite3D = sprites[ev["id"]]
	sprites.erase(ev["id"])
	s.modulate = Color(3, 3, 3)
	effects.append({"node": s, "life": 0.22, "total": 0.22, "kind": "die"})


func _down(code: int) -> bool:
	return bool(keys.get(code, false))


func _sync_world(dt: float) -> void:
	var jolt := Vector2(randf_range(-1, 1), randf_range(-1, 1)) * shake * 0.12
	camera.position = Vector3(sim.pos.x, EYE + sin(bob * 2.0) * 0.03, sim.pos.y)
	camera.rotation = Vector3(jolt.y * 0.5, -sim.yaw - PI / 2.0 + jolt.x * 0.3, 0)
	var alive := {}
	for e in sim.enemies:
		alive[e["id"]] = true
		if not sprites.has(e["id"]):
			_enemy_sprite(e)
		var s: Sprite3D = sprites[e["id"]]
		var size: float = e["height"] * 1.35
		var wobble := sin(sim.time * e["speed"] * 3.0 + e["id"]) * 0.04 if e["awake"] else 0.0
		var rear := 1.0
		var col := _tint()
		if e["flash"] > 0.0:
			col = Color(2.5, 2.5, 2.5)
		elif e["windup"] > 0.0:
			# Rearing up, glowing hot, just before a blow lands.
			rear = 1.12 if not e["slamming"] else 1.0 + 0.2 * (1.0 - e["windup"] / float(e["slam"]["windup"]))
			col = Color(1.8, 0.7, 0.6)
		elif e["charge_state"] == "aim":
			# Head down, pawing, flickering hot.
			rear = 0.92
			col = Color(1.8, 0.9, 0.5) if fmod(sim.time, 0.16) < 0.08 else Color(1.3, 0.6, 0.4)
		elif e["charge_state"] == "run" or e["rush_time"] > 0.0:
			col = Color(1.6, 0.55, 0.45)
			wobble *= 2.5
		elif e["stagger"] > 0.5:
			# Dazed after a crash: dim and swaying.
			col = Color(0.6, 0.6, 0.8)
			wobble = sin(sim.time * 8.0) * 0.08
		s.modulate = col
		_telegraphs(e)
		s.scale = Vector3.ONE * rear
		s.position = Vector3(e["pos"].x, size * rear * 0.5 + wobble - 0.08, e["pos"].y)
	for id in sprites.keys():
		if not alive.has(id):
			sprites[id].queue_free()
			sprites.erase(id)
	for id in slam_nodes.keys():
		if not alive.has(id):
			for n in slam_nodes[id]:
				n.queue_free()
			slam_nodes.erase(id)
	for id in charge_nodes.keys():
		if not alive.has(id):
			charge_nodes[id].queue_free()
			charge_nodes.erase(id)
	var present := {}
	for p in sim.pickups:
		present[p["id"]] = true
		if not pickup_nodes.has(p["id"]):
			_pickup_node(p)
		if p["kind"] == "cell":
			var n: Node3D = pickup_nodes[p["id"]]
			n.rotation.y = sim.time * 2.5
			n.position.y = 0.45 + sin(sim.time * 3.0 + p["id"]) * 0.08
	for id in pickup_nodes.keys():
		if not present.has(id):
			pickup_nodes[id].queue_free()
			pickup_nodes.erase(id)
	if wild_sprite != null:
		var wp: Vector2 = sim.wild["pos"]
		wild_sprite.position = Vector3(wp.x, 0.62, wp.y)
		wild_canvas.queue_redraw()
		wild_ring.position = Vector3(wp.x, 0.025, wp.y)
		wild_ring.visible = not sim.wild["calmed"]
	var flying := {}
	for g in sim.projectiles:
		flying[g["id"]] = true
		if not glob_nodes.has(g["id"]):
			var mi := MeshInstance3D.new()
			var ball := SphereMesh.new()
			ball.radius = 0.13
			ball.height = 0.26
			ball.material = _unshaded(Game.type_color(sim.etype).lightened(0.35) if sim.etype != "" else UI.GOOD)
			mi.mesh = ball
			world.add_child(mi)
			glob_nodes[g["id"]] = mi
		glob_nodes[g["id"]].position = Vector3(g["pos"].x, 0.75, g["pos"].y)
	for id in glob_nodes.keys():
		if not flying.has(id):
			glob_nodes[id].queue_free()
			glob_nodes.erase(id)
	for fx in effects.duplicate():
		fx["life"] -= dt
		if fx["kind"] == "die":
			var k: float = maxf(0.0, fx["life"] / fx["total"])
			fx["node"].scale = Vector3(1.0 + (1.0 - k) * 0.4, k, 1.0)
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
			keys[event.physical_keycode if event.physical_keycode != 0 else event.keycode] = event.pressed
			get_viewport().set_input_as_handled()
	elif overlay != null:
		return
	elif event is InputEventMouseMotion:
		if Input.mouse_mode == Input.MOUSE_MODE_CAPTURED:
			look += clampf(event.relative.x, -LOOK_SPIKE, LOOK_SPIKE) * MOUSE_TURN * Game.look_speed()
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
	look = 0.0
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
	box.add_child(UI.place(UI.wrap_label("Set out on foot for reactor cells. Creatures drop them and supply crates hold more. Reach the beacon, past its guardian, to keep everything; if you fall or turn back, you keep a quarter.", 296, 8, UI.DIM), 172, 146, 296, 36))
	var residents := Game.region_residents(region)
	var met := Game.guide_met_count(residents)
	var open := (Game.RARITY_ORDER as Array).filter(func(r): return Game.rarity_open(region, String(r)))
	box.add_child(UI.place(UI.rich("{leaf} Wild creatures here: %d of %d met.  Turning up: %s." % [met, residents.size(), ", ".join(open)], 7, UI.GOOD), 172, 183, 296, 12))
	box.add_child(UI.place(UI.wrap_label("WASD move  /  mouse or Q E turn  /  click or Space fire  /  Esc pause. Shots heat the pistol; hits dead center strike weak spots. Red on the ground: get clear.", 296, 7, UI.FAINT), 172, 197, 296, 24))
	_look_control(box, 223)
	box.add_child(UI.place(UI.button("Back", _leave, 9), 172, 242, 100, 22))
	box.add_child(UI.place(UI.primary(UI.button("SET OUT", _begin, 10), region_col), 348, 240, 120, 24))


## "Look speed  -  1.00x  +": how far the view turns for a given mouse movement. Remembered on this
## device.
func _look_control(box: Control, y: float) -> void:
	box.add_child(UI.place(UI.label("Look speed", 8, UI.DIM), 172, y + 2, 70, 12))
	look_label = UI.label("", 8, UI.TEXT)
	look_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	box.add_child(UI.place(UI.button("-", func(): _step_look(-1), 8), 244, y, 18, 15))
	box.add_child(UI.place(look_label, 264, y + 2, 40, 12))
	box.add_child(UI.place(UI.button("+", func(): _step_look(1), 8), 306, y, 18, 15))
	_step_look(0)


func _step_look(direction: int) -> void:
	var v := Game.step_look_speed(direction) if direction != 0 else Game.look_speed()
	UI.set_text(look_label, "%.2fx" % v)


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
	_look_control(box, 176)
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
	var lines := "Cells collected: %d\nCells kept: %d\nCreatures defeated: %d\nTime: %d:%02d" % [res["cells"], res["kept"], res["kills"], int(res["time"]) / 60, int(res["time"]) % 60]
	box.add_child(UI.place(UI.wrap_label(lines, 296, 9, UI.TEXT), 172, 134, 296, 64))
	box.add_child(UI.place(UI.label("Reactor cells banked: %d" % Game.cells(), 9, UI.CHARGE), 172, 202, 296, 14))
	if String(res["creature"]) != "":
		box.add_child(UI.place(UI.label("%s is coming back to camp with you." % Game.model_name(String(res["creature"])), 8, UI.GOOD), 172, 218, 296, 12))
	elif bool(res["calmed"]):
		box.add_child(UI.place(UI.label("The creature you calmed fled back into the dark.", 8, UI.WARN), 172, 218, 296, 12))
	box.add_child(UI.place(UI.primary(UI.button("BACK TO CAMP", _leave, 10)), 348, 240, 120, 24))


func _leave() -> void:
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	main.goto("hub")
