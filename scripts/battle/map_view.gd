extends Control
## Illustrated battlefield. Decoration is deterministic and separate from simulation RNG.

const Art = preload("res://scripts/art.gd")
const Icons = preload("res://scripts/icons.gd")
const Visuals = preload("res://scripts/visuals.gd")
const CreatureFX = preload("res://scripts/creature_fx.gd")
const Evolution = preload("res://scripts/evolution.gd")

signal cell_clicked(cell: Vector2i)
signal creature_dropped(unit_id: int, cell: Vector2i)
signal unit_clicked(unit)
signal cancelled()

var battle = null
var selected = null
var placing = null
## Creatures to ring, e.g. the ones a hovered draft card would strengthen.
var highlighted: Array = []
var hover_cell := Vector2i(-1, -1)
var hover_pos := Vector2(-100, -100)
var font: Font
var terrain: Array = []
var terrain_layer: Control


func _ready() -> void:
	font = ThemeDB.fallback_font
	mouse_filter = Control.MOUSE_FILTER_STOP
	clip_contents = true
	var rng := RandomNumberGenerator.new()
	rng.seed = hash(String(battle.stage["id"]))
	for i in 180:
		var p := Vector2(rng.randf_range(4, 476), rng.randf_range(4, 336))
		var blocked := false
		for lane in battle.lanes:
			var lp: PackedVector2Array = lane["pts"]
			for k in range(1, lp.size()):
				if Geometry2D.get_closest_point_to_segment(p, lp[k - 1], lp[k]).distance_to(p) < 20:
					blocked = true
		if not blocked:
			terrain.append({"pos": p, "kind": rng.randi_range(0, 5), "scale": rng.randf_range(0.6, 1.8)})
	# Retain static ground geometry instead of rebuilding it on every combat frame.
	terrain_layer = Control.new()
	terrain_layer.mouse_filter = Control.MOUSE_FILTER_IGNORE
	terrain_layer.show_behind_parent = true
	terrain_layer.draw.connect(func():
		_draw_ground(battle, 0.0)
		_draw_road(battle, 0.0)
	)
	add_child(terrain_layer)


func _gui_input(event: InputEvent) -> void:
	var mm := event as InputEventMouseMotion
	if mm != null:
		hover_pos = mm.position
		hover_cell = battle.placement_cell_at(mm.position)
		return
	var mb := event as InputEventMouseButton
	if mb == null or not mb.pressed:
		return
	if mb.button_index == MOUSE_BUTTON_LEFT:
		hover_pos = mb.position
		if placing != null:
			cell_clicked.emit(battle.placement_cell_at(mb.position))
		else:
			var u = battle.unit_at(mb.position)
			if u != null:
				unit_clicked.emit(u)
			else:
				cancelled.emit()
		accept_event()
	elif mb.button_index == MOUSE_BUTTON_RIGHT:
		cancelled.emit()
		accept_event()


func _can_drop_data(at_position: Vector2, data: Variant) -> bool:
	hover_pos = at_position
	hover_cell = battle.placement_cell_at(at_position)
	if not data is Dictionary or data.get("kind", "") != "creature":
		return false
	var uid := int(data.get("unit", -1))
	return not battle.over and uid >= 0 and uid < battle.units.size() and not battle.units[uid].deployed \
		and battle.can_deploy_at(hover_cell) and battle.charge >= battle.deploy_cost(battle.units[uid])


func _drop_data(at_position: Vector2, data: Variant) -> void:
	creature_dropped.emit(int(data["unit"]), battle.placement_cell_at(at_position))


func _draw() -> void:
	if battle == null:
		return
	var b = battle
	var t := Time.get_ticks_msec() / 1000.0
	var region_col := Game.type_color(b.region_type)

	_draw_atmosphere(b, t)
	_draw_path_arrows(b, t)
	_draw_core(b, t)

	# The terrain stays open. A stronger grid appears only while choosing a position.
	_draw_placement_grid(b)
	if placing != null and Rect2(Vector2.ZERO, size).has_point(get_local_mouse_position()):
		hover_pos = get_local_mouse_position()
		hover_cell = b.placement_cell_at(hover_pos)
		var pc: Vector2 = b.placement_position(hover_cell)
		var reason: String = b.placement_error(hover_cell)
		if reason == "" and b.charge < b.deploy_cost(placing):
			reason = "Need %d Charge" % b.deploy_cost(placing)
		var valid := reason == ""
		var prev_col := Color("#a5e7c5") if valid else Color("#ed8d7c")
		draw_circle(pc, b.stat_range(placing), Color(prev_col, 0.06))
		draw_arc(pc, b.stat_range(placing), 0, TAU, 64, Color(prev_col, 0.5), 1.0)
		var footprint := Rect2(Vector2(hover_cell) * b.TILE, Vector2(b.FOOTPRINT) * b.TILE)
		draw_rect(footprint.grow(-1), Color(prev_col, 0.13))
		draw_rect(footprint.grow(-1), Color(prev_col, 0.85), false, 1)
		_draw_unit_body(pc, placing, 0.75 if valid else 0.35)
		if not valid:
			draw_line(pc + Vector2(-4, -4), pc + Vector2(4, 4), prev_col, 2)
			draw_line(pc + Vector2(4, -4), pc + Vector2(-4, 4), prev_col, 2)
		var hint := "RELEASE TO DEPLOY" if get_viewport().gui_is_dragging() else "CLICK TO DEPLOY"
		if not valid:
			hint = reason
		var hint_width := minf(180, font.get_string_size(hint, HORIZONTAL_ALIGNMENT_LEFT, -1, 7).x + 16)
		var label_pos := Vector2(clampf(pc.x - hint_width / 2, 4, 476 - hint_width), clampf(pc.y + 32, 18, 310))
		draw_rect(Rect2(label_pos + Vector2(0, -9), Vector2(hint_width, 14)), Color(0.02, 0.05, 0.07, 0.92))
		_text(label_pos, hint, hint_width, 7, prev_col, HORIZONTAL_ALIGNMENT_CENTER)
	if selected != null and selected.deployed:
		var sc := Game.type_color(selected.m["type"])
		draw_circle(selected.pos, b.stat_range(selected), Color(sc, 0.06))
		draw_arc(selected.pos, b.stat_range(selected), 0, TAU, 48, Color(sc, 0.5), 1.0)

	_draw_puddles(b, t)

	# Creatures
	for u in b.units:
		if not u.deployed:
			continue
		var col := Game.type_color(u.m["type"])
		for bt in u.beam_targets:
			if bt != null and bt.alive:
				CreatureFX.beam(self, u, bt.pos, b.time)
		if u.level_flash > 0.0:
			draw_circle(u.pos, 14.0, Color(1, 0.82, 0.4, 0.35 * u.level_flash))
		if highlighted.has(u):
			draw_circle(u.pos, 15.0, Color(col, 0.16))
			draw_arc(u.pos, 15.0 + sin(t * 6.0), 0, TAU, 32, Color(col.lightened(0.3), 0.9), 1.5)
		_draw_unit_body(u.pos, u, 1.0)
		if u.active_time > 0.0:
			draw_arc(u.pos, 12.0 + sin(t * 10.0), 0, TAU, 24, Color(col, 0.8), 1.5)
		# Upgrade pips sit at the bottom left and the ready-active dot at the bottom right.
		for k in int(u.tiers[0]):
			draw_rect(Rect2(u.pos + Vector2(-8 + k * 3, 10), Vector2(2, 2)), Color("#ffd166"))
		for k in int(u.tiers[1]):
			draw_rect(Rect2(u.pos + Vector2(-8 + k * 3, 13), Vector2(2, 2)), col.lightened(0.3))
		if b.has_aura(u):
			var ar: float = b.aura_radius(u)
			if ar < 2000.0:
				draw_arc(u.pos, ar, 0, TAU, 48, Color(col, 0.18 + 0.06 * sin(t * 2.0)), 1.0)
		if u.active_cd <= 0.0 and b.charge >= b.active_cost(u):
			draw_circle(u.pos + Vector2(8, 11), 2.0, Color("#ffd166"))
		if u == selected:
			for sx in [-1, 1]:
				for sy in [-1, 1]:
					var corner: Vector2 = u.pos + Vector2(sx * 17, sy * 15)
					draw_line(corner, corner - Vector2(sx * 4, 0), Color("#fff0ce"), 1.5)
					draw_line(corner, corner - Vector2(0, sy * 4), Color("#fff0ce"), 1.5)

	# Enemies
	for e in b.enemies:
		if not e.alive:
			continue
		_draw_enemy(b, e)

	# Every species owns a projectile silhouette and trail.
	for shot in b.shots:
		CreatureFX.projectile(self, shot, b.time)

	# Effects
	for f in b.fx:
		var k: float = f.time / f.max_time
		var a := 1.0 - k
		match f.kind:
			"ring":
				draw_arc(f.pos, f.radius * (0.4 + 0.6 * k), 0, TAU, 32, Color(f.color, a), 1.5)
			"blast":
				for j in 8:
					var dir := Vector2.from_angle(j * TAU / 8 + f.pos.x)
					draw_line(f.pos + dir * f.radius * k * 0.8, f.pos + dir * f.radius * (k + 0.2), Color(f.color.lightened(0.4), a), 1)
				draw_circle(f.pos, f.radius * (0.5 + 0.5 * k), Color(f.color, 0.25 * a))
				draw_arc(f.pos, f.radius * (0.5 + 0.5 * k), 0, TAU, 32, Color(f.color, 0.8 * a), 1.5)
			"flare":
				draw_circle(f.pos, f.radius * k, Color(f.color, 0.16 * a))
				draw_arc(f.pos, f.radius * k, 0, TAU, 40, Color(f.color, 0.9 * a), 2.0)
			"signature":
				CreatureFX.burst(self, f, b.time)
			"arc":
				if f.style != "":
					CreatureFX.arc(self, f, b.time)
					continue
				draw_polyline(f.points, Color(f.color, a), 2.0)
				draw_polyline(f.points, Color(1, 1, 1, a), 1.0)
			"text":
				var fs: int = f.size
				var wd := 40.0 + fs * 6.0
				var tp: Vector2 = f.pos + Vector2(-wd / 2.0, -4 - k * (10.0 + fs))
				if fs > 7:
					draw_string_outline(font, tp, f.text, HORIZONTAL_ALIGNMENT_CENTER, wd, fs, 3, Color(0, 0, 0, 0.8 * a))
				_text(tp, f.text, wd, fs, Color(f.color, a), HORIZONTAL_ALIGNMENT_CENTER)

	# Lower map telemetry never intercepts placement input.
	draw_rect(Rect2(0, 326, 190, 14), Color(0.025, 0.06, 0.08, 0.88))
	draw_rect(Rect2(370, 326, 110, 14), Color(0.025, 0.06, 0.08, 0.88))
	_text(Vector2(8, 336), "%s // %s" % [b.run_id if b.run_id != "" else "SECTOR", String(b.stage["id"]).to_upper()], 88, 6, Color("#8ba7a5"))
	var pip := minf(9.0, 92.0 / maxf(1.0, b.total_waves()))
	for i in b.total_waves():
		var wc := Color("#77d9c6") if i < b.waves_cleared else Color("#30464e")
		if i == b.wave_idx - 1 and not b.field_clear():
			wc = Color("#e3bd6b")
		var wv: Dictionary = b.waves[i]
		var hgt := 5.0 if (wv["boss"] or wv["elite"]) else 3.0
		draw_rect(Rect2(96 + i * pip, 334 - hgt, pip - 2.0, hgt), wc if not wv["boss"] else wc.lerp(Color("#ff6b6b"), 0.5))
	_text(Vector2(370, 336), "%02d HOSTILES" % b.enemies.size(), 100, 6, Color("#8ba7a5"), HORIZONTAL_ALIGNMENT_RIGHT)
	_draw_hover_info(b)


func _draw_placement_grid(b) -> void:
	var active := placing != null
	var alpha := 0.14 if active else 0.035
	var grid_color := Color(0.67, 0.83, 0.78, alpha)
	for x in b.GRID_SIZE.x + 1:
		draw_line(Vector2(x * b.TILE, 0), Vector2(x * b.TILE, b.GRID_SIZE.y * b.TILE), grid_color)
	for y in b.GRID_SIZE.y + 1:
		draw_line(Vector2(0, y * b.TILE), Vector2(b.GRID_SIZE.x * b.TILE, y * b.TILE), grid_color)
	if not active:
		return
	for cell in b.blocked_cells:
		draw_rect(Rect2(Vector2(cell) * b.TILE, Vector2.ONE * b.TILE).grow(-1), Color(0.8, 0.3, 0.23, 0.07))
	for u in b.units:
		if u.deployed:
			var rect := Rect2(Vector2(u.cell) * b.TILE, Vector2(b.FOOTPRINT) * b.TILE).grow(-1)
			draw_rect(rect, Color(0.96, 0.7, 0.35, 0.07))
			draw_rect(rect, Color(0.96, 0.7, 0.35, 0.35), false)


func _draw_ground(b, _t: float) -> void:
	Visuals.biome(terrain_layer, Rect2(Vector2.ZERO, size), b.region_type, Color(0.72, 0.78, 0.83))
	# A subtle lighting gradient adds depth without changing the play area.
	for i in 18:
		terrain_layer.draw_rect(Rect2(0, i * 20, size.x, 20), Color(0.01, 0.025, 0.05, i * 0.005))


## Roads are drawn layer by layer across every lane, so where lanes merge they join into one road
## instead of one lane's edge stripes crossing the other like an underpass.
const ROAD_LAYERS := [[27.0, Color(0.02, 0.025, 0.035, 0.65), Color("#172329")], [21.0, Color("#778087"), Color("#778087")],
	[17.0, Color("#232a30"), Color("#232a30")], [13.0, Color("#3f484c"), Color("#3f484c")]]


func _draw_road(b, t: float) -> void:
	for layer in ROAD_LAYERS:
		for lane in b.lanes:
			var path: PackedVector2Array = lane["pts"]
			terrain_layer.draw_polyline(path, layer[1], layer[0])
			for p in path:
				terrain_layer.draw_circle(p, layer[0] / 2.0 - 1.0, layer[2])
	for lane in b.lanes.size():
		_draw_lane(b, t, lane)


## Distance from p to the nearest lane centerline among the given lane indices.
func _lane_distance(b, p: Vector2, lanes: Array) -> float:
	var best := INF
	for j in lanes:
		var pts: PackedVector2Array = b.lanes[j]["pts"]
		for i in range(1, pts.size()):
			best = minf(best, Geometry2D.get_closest_point_to_segment(p, pts[i - 1], pts[i]).distance_to(p))
	return best


## Lane markings: cross-ticks, edge dashes and the inbound marker. Where a lane merges onto road
## an earlier lane already marked, it adds nothing, and no edge dash lands on another lane's road.
func _draw_lane(b, t: float, lane: int) -> void:
	var earlier := range(lane)
	var others := range(b.lanes.size()).filter(func(j): return j != lane)
	var d := 12.0
	while d < b.lane_len(lane) - 8:
		var p: Vector2 = b.pos_at(d, lane)
		var dir: Vector2 = (b.pos_at(d + 1, lane) - p).normalized()
		var n := dir.orthogonal()
		if _lane_distance(b, p, earlier) > 10.5:
			terrain_layer.draw_line(p - n * 6, p + n * 6, Color("#303a3f"))
			if int(d) % 60 == 12:
				for side in [-1, 1]:
					var dash: Vector2 = p + n * side * 10
					if _lane_distance(b, dash + dir * 2.5, others) > 9.5:
						terrain_layer.draw_line(dash, dash + dir * 5, Color("#e2bc76"), 1.5)
		d += 12
	# Mark the inbound lane at its first visible point.
	var entry: Vector2 = b.pos_at(28, lane)
	terrain_layer.draw_arc(entry, 13, -t * 0.3, PI - t * 0.3, 24, Color(0.9, 0.53, 0.31, 0.6))
	terrain_layer.draw_string(font, entry + Vector2(15, 3), "INBOUND", HORIZONTAL_ALIGNMENT_LEFT, 60, 6, Color("#cb9870"))


func _draw_atmosphere(b, t: float) -> void:
	var col := Game.type_color(b.region_type) if b.region_type != "" else Color("#8cc9ce")
	for i in 22:
		var p := Vector2(fposmod(i * 71.3 + t * (2 + i % 3), 480), fposmod(i * 41.7 - t * (1 + i % 2), 340))
		draw_circle(p, 0.5 if i % 3 else 0.8, Color(col.lightened(0.3), 0.12 + 0.12 * sin(t + i)))


func _draw_core(b, t: float) -> void:
	var core: Vector2 = b.path[b.path.size() - 1]
	core = Vector2(clampf(core.x, 26, size.x - 26), clampf(core.y, 24, size.y - 42))
	var frac := float(b.core_hp) / float(b.core_max)
	var col := Color("#77d9c6").lerp(Color("#ff6b6b"), 1 - frac)
	draw_circle(core + Vector2(1, 7), 23, Color(0, 0, 0, 0.5))
	draw_circle(core + Vector2(0, -3), 23 + sin(t * 2), Color(col, 0.08))
	Visuals.sprite(self, "props-v3.png", 4, Rect2(core + Vector2(-25, -33), Vector2(50, 50)))
	for i in 20:
		var a := i * TAU / 20
		var v := Vector2.from_angle(a)
		draw_line(core + v * 23, core + v * 25, col if i < ceili(frac * 20) else Color("#30434c"), 1.5)
	if b.core_flash > 0:
		draw_circle(core, 26, Color(1, 0.3, 0.3, b.core_flash))
	_text(core + Vector2(-25, 33), "REACTOR", 50, 6, col, HORIZONTAL_ALIGNMENT_CENTER)


func _draw_path_arrows(b, t: float) -> void:
	# Animated chevrons along the path show which way enemies walk.
	var spacing := 40.0
	var offset := fmod(t * 20.0, spacing)
	for lane in b.lanes.size():
		var d := offset
		while d < b.lane_len(lane):
			var p: Vector2 = b.pos_at(d, lane)
			var ahead: Vector2 = b.pos_at(d + 1.0, lane)
			var dir := (ahead - p).normalized()
			if dir != Vector2.ZERO and _lane_distance(b, p, range(lane)) > 1.0:
				var n := dir.orthogonal()
				draw_line(p - dir * 2.0 + n * 3.0, p + dir * 1.0, Color(1, 1, 1, 0.07), 1.0)
				draw_line(p - dir * 2.0 - n * 3.0, p + dir * 1.0, Color(1, 1, 1, 0.07), 1.0)
			d += spacing


func _draw_unit_body(pos: Vector2, u, alpha: float) -> void:
	var windup: float = 1.0 - u.windup_left / battle.windup_duration(u) if u.windup_left >= 0 else 0.0
	var strike: float = 1.0 - u.attack_left / 0.55 if u.attack_left > 0 else -1.0
	Art.creature(self, pos, u.cd, u.visual_scale, u.aim, battle.time, u.flash, alpha, u.level, windup, strike, not u.beam_targets.is_empty(), u.active_pose)
	if u.evolution_flash > 0:
		draw_arc(pos, 18 + (2.4 - u.evolution_flash) * 6, 0, TAU, 40, Color(CreatureFX.color(u.cd), u.evolution_flash / 2.4), 1.5)


func _draw_enemy(b, e) -> void:
	var col := Game.type_color(e.etype)
	var body := col.darkened(0.15)
	if e.flash > 0.0:
		body = Color.WHITE
	var outline := col.darkened(0.65)
	var r: float = e.radius
	var p: Vector2 = e.pos
	var tick := Time.get_ticks_msec() / 1000.0
	var step := sin(tick * e.speed * 0.3 + e.dist * 0.1)
	draw_circle(p + Vector2(1, 3), r + 1, Color(0, 0, 0, 0.35))
	if e.elite or e.boss:
		var glow := 0.5 + 0.5 * sin(tick * 6.0 + e.uid)
		draw_circle(p, r + 6.0, Color(1, 0.82, 0.4, 0.10 + 0.10 * glow))
		draw_arc(p, r + 5.0, 0, TAU, 24, Color(1, 0.82, 0.4, 0.55 + 0.3 * glow), 1.0)
	# Gait and armor distinguish enemies even when their elemental colors match.
	for side in [-1, 1]:
		for k in [-1, 1]:
			var knee := p + Vector2(side * (r + 2), k * 3 + step * k)
			draw_line(p + Vector2(side * r * 0.5, k * 2), knee, Color("#4d6266"), 1.5)
			draw_line(knee, knee + Vector2(side * 1, 2), outline, 1.5)
	var sprite_id := 0
	match e.kind:
		"skitter": sprite_id = 1
		"brute": sprite_id = 2
		"titan", "warden", "colossus": sprite_id = 3
	var side := maxf(19, r * 2.9)
	var tint := Color.WHITE.lerp(col, 0.2)
	var bob := Vector2(0, step * 0.55)
	Visuals.sprite(self, "props-v3.png", sprite_id, Rect2(p + bob - Vector2(side / 2, side * 0.65), Vector2(side, side)), tint)
	# Element collars and eyes preserve matchup information on detailed sprites.
	draw_arc(p + Vector2(0, 2), r + 3, 0.15, PI - 0.15, 16, Color(col, 0.9), 1.5)
	draw_circle(p + Vector2(0, -2), 1.1, col.lightened(0.3))
	if e.flash > 0:
		draw_circle(p, r + 2, Color(1, 1, 1, minf(0.45, e.flash * 2)))
	if e.armor > 0.0:
		draw_arc(p, r + 2.0, 0, TAU, 16, Color(0.75, 0.8, 0.9, 0.35 + 0.1 * e.armor), 1.0)
	if not e.dots.is_empty():
		draw_circle(p + Vector2(r, -r), 1.5, Color("#8fdc5a"))
	if not e.tracer.is_empty():
		var site: Vector2 = p + Vector2(0, -r - 4)
		draw_arc(site, 4.0, 0, TAU, 16, Color("#f6ffa6"), 1.0)
		draw_circle(site, 1.0, Color("#f6ffa6"))
	if not e.residue.is_empty():
		var k := 0
		for cls in e.residue:
			var a := tick * 4.0 + k * TAU / maxf(1.0, e.residue.size())
			draw_circle(p + Vector2.from_angle(a) * (r + 4.0), 1.6, Game.type_color(String(cls)).lightened(0.2))
			k += 1
	if e.boss or e.elite:
		var mark_tex: Texture2D = Icons.tex("skull" if e.boss else "crown")
		draw_texture(mark_tex, p + Vector2(-4, -r - 15), Color("#ff8a7a") if e.boss else Color("#ffd166"))
	if e.shield > 0.0:
		draw_arc(p, r + 3.0, -PI / 2, -PI / 2 + TAU * e.shield / maxf(1.0, e.max_shield), 20, Color("#7fd3ff"), 1.5)
	if e.regen > 0.0:
		draw_line(p + Vector2(r + 1, r - 3), p + Vector2(r + 5, r - 3), Color("#7bd88f"))
		draw_line(p + Vector2(r + 3, r - 5), p + Vector2(r + 3, r - 1), Color("#7bd88f"))
	if e.stun_time > 0.0:
		draw_arc(p, r + 1.5, 0, TAU, 12, Color(1.0, 1.0, 0.6, 0.9), 1.5)
	elif e.slow_time > 0.0:
		draw_arc(p, r + 1.0, 0, TAU, 12, Color(0.6, 0.85, 1.0, 0.6), 1.0)
	if e.hp < e.max_hp:
		var w := 12.0 if not (e.elite or e.boss) else 2.0 * r + 8.0
		var top := p + Vector2(-w / 2.0, -r - 4.0)
		draw_rect(Rect2(top, Vector2(w, 2)), Color(0, 0, 0, 0.7))
		draw_rect(Rect2(top, Vector2(w * e.hp / e.max_hp, 2)), Color("#7bd88f").lerp(Color("#ff6b6b"), 1.0 - e.hp / e.max_hp))


func _draw_puddles(b, _t: float) -> void:
	for puddle in b.puddles:
		CreatureFX.field(self, puddle, b.time)


func _draw_hover_info(b) -> void:
	var lines := []
	for e in b.enemies:
		if e.alive and e.pos.distance_to(hover_pos) <= e.radius + 3.0:
			var d: Dictionary = Game.enemies[e.kind]
			var s := "%s  %s  %d/%d HP" % [d["name"], Game.type_name(e.etype).to_upper(), ceili(e.hp), ceili(e.max_hp)]
			if e.armor > 0.0:
				s += "  armor %d" % roundi(e.armor)
			if e.shield > 0.0:
				s += "  shield %d" % ceili(e.shield)
			lines.append([s, Game.type_color(e.etype)])
			if not e.residue.is_empty():
				var names := []
				for cls in e.residue:
					names.append(Game.type_name(String(cls)))
				lines.append(["Residue: " + ", ".join(names), Color("#c7d6d2")])
			if e.elite or e.boss or not e.affixes.is_empty():
				var tags: Array = e.affixes.map(func(a): return String(Game.affixes[a]["name"]))
				if e.boss:
					tags.push_front("BOSS")
				elif e.elite:
					tags.push_front("ELITE")
				lines.append([" / ".join(tags), Color("#ffd166")])
			for u in b.units:
				if u.deployed:
					var m := Game.type_mult(u.m["type"], e.etype)
					if m != 1.0:
						lines.append(["%s deals %s" % [u.m["name"], "x" + ("%.1f" % m).trim_suffix(".0")], Color("#ffd166") if m > 1.0 else Color("#8a93a5")])
			break
	if lines.is_empty():
		return
	var h := 4.0 + 10.0 * lines.size()
	var top := Vector2(4, size.y - h - 4)
	draw_rect(Rect2(top, Vector2(190, h)), Color(0, 0, 0, 0.75))
	for i in lines.size():
		_text(top + Vector2(4, 10 + i * 10), lines[i][0], 182, 7, lines[i][1])


func _text(pos: Vector2, s: String, width: float, fsize: int, col: Color, align := HORIZONTAL_ALIGNMENT_LEFT) -> void:
	draw_string(font, pos, s, align, width, fsize, col)
