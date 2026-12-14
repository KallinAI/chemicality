extends Control
## A view up Kestrel's ramp from the pilot's last walk across the landing pad.
const UI = preload("res://scripts/ui.gd")
const Core = preload("res://scripts/presentation/core_art.gd")
const Score = preload("res://scripts/presentation/expedition_score.gd")
const VALLEY = preload("res://assets/art/expedition/camp-valley.webp")
const REACTOR = preload("res://assets/art/expedition/reactor-v1.png")
const HULL = preload("res://assets/art/scavenge/armor-wear-v1.png")

const CALL := 4.1
const REPLY := 6.3
const LATCH := 8.55
const DURATION := 12.1
const WARM := Color("#ffca74")
const COOL := Color("#8df3f3")
const DARK := Color("#06111c")
const PLACES := [Vector2(0, 39), Vector2(-45, 27), Vector2(45, 27),
	Vector2(-63, 6), Vector2(63, 6), Vector2(-22, 4), Vector2(22, 4),
	Vector2(-42, -10), Vector2(42, -10)]

var elapsed := 0.0
var crew: Array[Dictionary] = []
var skip: Button
var speaker: Label
var caption: Label
var score := Score.new()
var bloom := GradientTexture2D.new()


func _ready() -> void:
	mouse_filter = MOUSE_FILTER_STOP
	texture_filter = TEXTURE_FILTER_LINEAR
	bloom.fill = GradientTexture2D.FILL_RADIAL
	bloom.fill_from = Vector2(0.5, 0.5)
	bloom.fill_to = Vector2(1, 0.5)
	bloom.width = 128
	bloom.height = 128
	bloom.gradient = Gradient.new()
	bloom.gradient.offsets = PackedFloat32Array([0.0, 0.25, 0.6, 1.0])
	bloom.gradient.colors = PackedColorArray([Color.WHITE, Color(1, 1, 1, 0.59), Color(1, 1, 1, 0.1), Color(1, 1, 1, 0)])
	var companion := Game.machine_by_id(int(Game.save.get("field_companion", -1)))
	if not companion.is_empty():
		crew.append(companion)
	for m in Game.bench_machines():
		if not crew.has(m):
			crew.append(m)
	if crew.is_empty() and not Game.save.machines.is_empty():
		crew.append(Game.save.machines.front())
	speaker = UI.label("", 8, WARM)
	speaker.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	add_child(UI.place(speaker, 40, 285, 560, 14))
	caption = UI.wrap_label("", 570, 13)
	caption.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	add_child(UI.place(caption, 35, 303, 570, 46))
	skip = UI.button("Skip", _finish, 8)
	add_child(UI.place(skip, 575, 12, 50, 19))
	add_child(score)
	if not crew.is_empty():
		score.partner = crew.front().type
	score.ending(CALL, REPLY, LATCH)
	_update_lines()


func _process(delta: float) -> void:
	elapsed += delta
	if elapsed >= DURATION:
		_finish()
		return
	_update_lines()
	queue_redraw()


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("ui_cancel") or event.is_action_pressed("ui_accept"):
		get_viewport().set_input_as_handled()
		_finish()


func _finish() -> void:
	set_process(false)
	score.stop()
	hide()
	queue_free()


func _update_lines() -> void:
	if elapsed < 3.5:
		speaker.text = "WRECK CAMP"
		caption.text = "I switch off the Beacon.\nNo one else will follow our echo into the cliff."
	elif elapsed < 5.8:
		speaker.text = "KESTREL   /   CARGO BAY"
		var who := String(crew[0].name) if not crew.is_empty() else "My companion"
		caption.text = "%s waited for me. Three taps on the hull." % who
	elif elapsed < 8.0:
		speaker.text = "PILOT"
		caption.text = "I tap back. I’m here."
	else:
		speaker.text = "MARA   /   %d COMPANIONS ABOARD" % Game.save.machines.size()
		caption.text = "That’s everyone. Take us home."


func _glow(p: Vector2, radius: float, color: Color, strength: float) -> void:
	draw_texture_rect(bloom, Rect2(p - Vector2.ONE * radius, Vector2.ONE * radius * 2.0), false, Color(color, strength))


func _draw() -> void:
	var approach := smoothstep(2.0, 4.0, elapsed)
	var launch := smoothstep(LATCH - 0.6, LATCH + 1.3, elapsed)
	var climb := clampf((elapsed - LATCH - 0.25) / 3.1, 0.0, 1.0)
	var altitude := climb * climb
	var zoom := lerpf(0.75 + 0.87 * approach, 0.67, launch) * (1.0 - 0.96 * altitude)
	var ship := Vector2(422 - 102 * approach + 135 * altitude, 177 - 17 * approach - 114 * climb)
	var tilt := smoothstep(0.0, 1.0, climb)
	draw_texture_rect(VALLEY, Rect2(-21 - 32 * approach, -42 + 42 * tilt, 703, 402), false, Color("#acc3d3"))
	var floor_y := 195 + 102 * tilt
	draw_texture_rect(HULL, Rect2(0, floor_y, 640, 180), false, Color("#354555"))
	draw_line(Vector2(0, floor_y), Vector2(640, floor_y), Color("#7ba0a4"), 2.5)
	for i in 15:
		var x := (i - 7) * 83.0
		draw_line(Vector2(320 + x * 0.2, floor_y), Vector2(320 + x, floor_y + 170), Color("#30414b"), 1.2)
	for i in 7:
		var y := floor_y + i * i * 4
		draw_line(Vector2(0, y), Vector2(640, y), DARK, 1.5)
		for side: int in [-1, 1]:
			var p := Vector2(320 + side * (184 + 26 * i), y + 1)
			_glow(p, 14, WARM, 0.54)
			draw_line(p - Vector2(5, 0), p + Vector2(5, 0), WARM, 1.3)
	draw_set_transform(Vector2(ship.x, floor_y + 34), 0, Vector2(1.0, 0.23))
	_glow(Vector2.ZERO, 256 * zoom, Color("#01060d"), 0.89 * (1.0 - tilt))
	draw_set_transform(Vector2.ZERO)
	var seal := smoothstep(LATCH - 0.78, LATCH, elapsed)
	var thrust := smoothstep(LATCH - 0.20, LATCH + 0.72, elapsed)
	if thrust > 0.0:
		for i in 42:
			var t := fposmod(i * 0.29 + elapsed * 0.67, 1.0)
			var x := (88 + 214 * t) * (1 if i % 2 else -1)
			var y := floor_y + 48 + 28 * sin(i * 33.0) - (52 + i) * t
			_glow(Vector2(320 + x, y), 32 + 37 * t, Color("#9deaff"), 0.21 * (1.0 - t) * thrust * (1.0 - tilt))
	_kestrel(ship, zoom, seal, thrust)
	if approach < 0.99:
		_beacon(Vector2(121 - 275 * approach, 156 + 82 * approach))
	if altitude > 0.25:
		_glow(ship, 49, COOL, altitude)
		draw_line(ship - Vector2(31, 0) * altitude, ship + Vector2(31, 0) * altitude, Color(COOL, altitude * 0.7), 0.9, true)
	draw_polygon(PackedVector2Array([Vector2(0, 231), Vector2(640, 231), Vector2(640, 312), Vector2(0, 312)]),
		PackedColorArray([Color(DARK, 0), Color(DARK, 0), DARK, DARK]))
	draw_rect(Rect2(0, 312, 640, 48), DARK)
	draw_rect(Rect2(0, 0, 640, 6), DARK)
	draw_rect(Rect2(0, 354, 640, 6), DARK)
	draw_rect(Rect2(0, 0, 640, 360), Color(DARK, smoothstep(DURATION - 0.56, DURATION, elapsed)))


func _beacon(p: Vector2) -> void:
	var power := 1.0 - smoothstep(0.74, 1.6, elapsed)
	draw_set_transform(p + Vector2(0, 112), 0, Vector2(1, 0.25))
	_glow(Vector2.ZERO, 166, DARK, 1.0)
	draw_set_transform(Vector2.ZERO)
	var lens := p + Vector2(0, -81)
	if power > 0.0:
		for i in 4:
			var extent := 2.0 + i * 5.0
			draw_line(lens, Vector2(lens.x, -8), Color(COOL, power * (0.6 if i == 0 else 0.13)), extent, true)
		_glow(lens, 55, COOL, power)
	draw_texture_rect(REACTOR, Rect2(p - Vector2(94, 81), Vector2(188, 205)), false, Color("#75828b").lerp(Color.WHITE, power))
	_glow(p, 56, COOL, power * 0.7)
	if power > 0.0:
		Core.crystal(self, Game.type_order.back(), p, 56 * power)
	for i in Game.type_order.size():
		var angle := PI * (0.88 + i * 1.24 / 7.0)
		Core.socket(self, Game.type_order[i], p + Vector2.from_angle(angle) * 76, 12, elapsed < 0.55 + 0.115 * i)
	var text := "BEACON  /  ONLINE" if power > 0.5 else "BEACON  /  OFFLINE"
	draw_rect(Rect2(p + Vector2(-60, 72), Vector2(120, 20)), DARK)
	draw_string(ThemeDB.fallback_font, p + Vector2(-60, 85), text, HORIZONTAL_ALIGNMENT_CENTER, 120, 9, COOL if power > 0.5 else WARM)


func _plate(points: PackedVector2Array, color: Color) -> void:
	var uv := PackedVector2Array()
	for pt in points:
		uv.append(Vector2(0.5, 0.5) + pt / 440.0)
	draw_polygon(points, PackedColorArray([color * Color(2.5, 2.5, 2.5)]), uv, HULL)
	points.append(points[0])
	draw_polyline(points, DARK, 1.35, true)


func _kestrel(center: Vector2, zoom: float, seal: float, thrust: float) -> void:
	var metal := Color("#8b9c9d")
	var paint := Color("#dc5f29")
	for side: int in [-1, 1]:
		draw_set_transform(center, 0, Vector2(zoom * side, zoom))
		_plate(PackedVector2Array([Vector2(41, -44), Vector2(51, -69), Vector2(77, -69), Vector2(96, -36)]), Color("#475962"))
		draw_line(Vector2(62, -68), Vector2(64, -86), DARK, 1.5)
		draw_circle(Vector2(64,-86), 1.9, WARM, true, -1.0, true)
		_plate(PackedVector2Array([Vector2(58, -40), Vector2(182, -9), Vector2(210, 19),
			Vector2(62, 6)]), metal)
		_plate(PackedVector2Array([Vector2(107, -32), Vector2(138, -82), Vector2(151, -84),
			Vector2(142, -10)]), paint)
		draw_line(Vector2(156, -12), Vector2(180, -5), Color("#e0e4db"), 1.2)
		_plate(PackedVector2Array([Vector2(162, -14), Vector2(179, -9), Vector2(196, 17), Vector2(176, 16)]), paint)
		draw_line(Vector2(124,-59), Vector2(147,-59), Color("#f3d9ac"), 3.1)
		draw_line(Vector2(129,-63), Vector2(148,-63), Color("#f3d9ac"), 1.5)
		draw_line(Vector2(125,-41), Vector2(141,-44), DARK, 2.8)
		draw_line(Vector2(155, 8), Vector2(208, 16), DARK, 3.0)
		var light := Vector2(204, 11)
		_glow(light, 12, WARM, 0.9 * pow(maxf(0, cos(elapsed * 6)), 6))
		draw_line(light, light + Vector2(3, 3), WARM, 2.8)
		var shock := 1.0 - smoothstep(0.0, 0.85, thrust)
		var strut := Vector2(89, 41 + 17 * shock)
		draw_line(Vector2(86, 34), strut, metal, 5)
		draw_line(strut - Vector2(10, 0), strut + Vector2(11, 0), DARK, 6)
		var engine := Vector2(128, 6)
		if thrust > 0.0:
			var tail := Vector2(128, 21 + thrust * (89 + 8 * sin(elapsed * 21)))
			draw_polygon(PackedVector2Array([engine - Vector2(13, 0), engine + Vector2(13, 0), tail]),
				PackedColorArray([COOL, COOL, Color(COOL, 0.0)]))
			_glow(engine + Vector2(0, 39), 46, COOL, thrust * 0.65)
		for i in 5:
			var radius := 31 - i * 3.6
			var c: Color = [DARK, metal, paint, DARK, Color("#24353d")][i]
			draw_circle(engine, radius, c, true, -1, true)
			draw_arc(engine, radius - 1.0, PI + 0.3, TAU - 0.8, 16, Color("#ffe0a691"), 1.6, true)
			draw_arc(engine, radius - 2.0, 0.32, PI - 0.18, 16, Color("#00071385"), 2.3, true)
		for i in 12:
			var angle := i * TAU / 12.0
			var offset := Vector2.from_angle(angle)
			draw_line(engine + offset * 19, engine + offset * 28.3, DARK, 1.5)
			draw_circle(engine + offset * 24.9, 0.6, metal, true, -1.0, true)
			var blade := angle + elapsed * 0.8 + maxf(0, elapsed - LATCH) * 5.6
			draw_line(engine + Vector2.from_angle(blade) * 8, engine + Vector2.from_angle(blade + 0.33) * 16, metal, 1.7, true)
		_glow(engine, 33.0, COOL, thrust * 0.85 + 0.36)
		draw_circle(engine, 7 + 7 * thrust, COOL.lerp(Color.WHITE, thrust), true, -1, true)

	draw_set_transform(center, 0, Vector2.ONE * zoom)
	_plate(PackedVector2Array([Vector2(-108, -26), Vector2(-80, -64), Vector2(80, -64), Vector2(108, -26),
		Vector2(100, 41), Vector2(82, 52), Vector2(-82, 52), Vector2(-100, 41)]), metal)
	_plate(PackedVector2Array([Vector2(-84, -61), Vector2(84, -61), Vector2(94, -46), Vector2(-94, -46)]), paint)
	draw_string(ThemeDB.fallback_font, Vector2(-75, -50), "K E S T R E L", HORIZONTAL_ALIGNMENT_CENTER, 150, 9, Color.WHITE)
	for side: int in [-1, 1]:
		draw_set_transform(center, 0, Vector2(zoom * side, zoom))
		_plate(PackedVector2Array([Vector2(47,-60), Vector2(82,-60), Vector2(88,-48), Vector2(52,-48)]), Color("#26343a"))
		for i in 4:
			draw_line(Vector2(54 + 6*i, -58), Vector2(58 + 6*i, -51), Color("#7d979b"), 2.0)
		_plate(PackedVector2Array([Vector2(93,-42), Vector2(108,-26), Vector2(101,36), Vector2(94,41)]), Color("#526572"))
		for i in 6:
			var pt := Vector2(98, -28 + 12 * i)
			draw_circle(pt, 1.6, DARK, true, -1, true)
			draw_circle(pt - Vector2(0,0.5), 0.65, metal, true, -1, true)
		draw_line(Vector2(11, -63), Vector2(75, -63), Color("#f6dcc2"), 0.8)
	draw_set_transform(center, 0, Vector2.ONE * zoom)
	draw_rect(Rect2(-87, -45, 174, 93), DARK)
	draw_texture_rect(HULL, Rect2(-80, -39, 160, 80), false, Color("#8f6d5e"))
	for side: int in [-1, 1]:
		var x := side * 91.0
		draw_line(Vector2(x, -24), Vector2(x, 33), DARK, 6)
		for i in 6:
			draw_line(Vector2(x, i * 9 - 22), Vector2(x, i * 9 - 17), WARM, 2.5)
		for i in 4:
			var rail := side * (50 + i * 9.0)
			draw_line(Vector2(rail * 0.8, -32 + i * 2), Vector2(rail, 39), Color("#704e3d"), 1.4)
		for i in 5:
			draw_line(Vector2(0, i * 10 - 5), Vector2(80 * side, i * 10 - 5), Color("#201b198c"), 1.0)
	draw_line(Vector2(-48, -37), Vector2(48, -37), WARM, 2.6)
	draw_line(Vector2(-48, -37), Vector2(48, -37), Color.WHITE, 0.8)
	_glow(Vector2(0, -28), 68, WARM, 0.39)
	if seal < 1.0:
		_passengers(center, zoom)
	draw_set_transform(center, 0, Vector2.ONE * zoom)
	var hatch := 1.0 - seal
	var width := 87 + 56 * hatch
	var end := -45 + 175 * hatch
	if absf(end - 46) > 0.1:
		_plate(PackedVector2Array([Vector2(-87, 46), Vector2(87, 46), Vector2(width, end), Vector2(-width, end)]),
			Color("#354857").lerp(Color("#627684"), seal))
	for i in 9:
		var t := i * 0.115
		var span := lerpf(87, width, t)
		var y := lerpf(46, end, t)
		draw_line(Vector2(-span, y), Vector2(span, y), Color(DARK, 0.7), 1.3)
		for side: int in [-1, 1]:
			draw_line(Vector2(side * (span - 10), y), Vector2(side * (span - 4), y), WARM, 1.7)
	draw_set_transform(Vector2.ZERO)
	if elapsed >= CALL and seal == 0.0:
		_answer(center, zoom)


func _passengers(center: Vector2, zoom: float) -> void:
	for i in range(mini(crew.size(), PLACES.size()) - 1, -1, -1):
		var member := crew[i]
		var model := Game.model(member.model)
		var look := UI.Art.Evolution.appearance(model, member.level)
		var scale_factor := (2.55 if i == 0 else (1.8 if i <= 2 else 1.3)) / maxf(1.0, float(look.get("size", 1.0)))
		var spot: Vector2 = PLACES[i]
		var nod := 0.0
		if i == 0:
			for beat in 3:
				var t := (elapsed - CALL - beat * Score.BEAT) / 0.28
				nod += sin(clampf(t, 0.0, 1.0) * PI)
			spot.y -= 9 * sin(PI * smoothstep(REPLY + 0.55, REPLY + 1.35, elapsed))
		var pitch := elapsed * 2.7 + i * 5.3
		spot.y -= 6 * scale_factor + 1.6 * sin(pitch) - 3.2 * nod
		UI.Art.creature(self, center + spot * zoom, model, zoom * scale_factor,
			Vector2(1 if spot.x < 0 else -1, 0), elapsed + i * 1.3, 0, 1, member.level, nod * 0.65)


func _answer(center: Vector2, zoom: float) -> void:
	var answering := elapsed >= REPLY
	var start := REPLY if answering else CALL
	var col := COOL if answering else WARM
	var at := center + Vector2(0, 57 if answering else 44) * zoom
	for i in 3:
		var t := (elapsed - start - i * Score.BEAT) / 0.64
		if t >= 0.0 and t < 1.0:
			draw_arc(at, 3 + t * 27, 0, TAU, 40, Color(col, 1.0 - t), 1.8, true)
		draw_circle(at + Vector2((i - 1) * 12, 0), 3.0, col if t >= 0.0 else DARK, true, -1, true)
