extends Control
## Both records use the same landmarks. Keeping the impact and scale fixed lets
## the player recognise the turn that Mara changes on the second approach.
const UI = preload("res://scripts/ui.gd")
const SHIP = preload("res://assets/art/expedition/survey-ship-v1.png")
const MINT := Color("#95f3d7")
const GOLD := Color("#ffd486")
const RED := Color("#ff866b")
const ORIGIN := Vector2(47, 34)
const IMPACT := Vector2(167, 59)
const LANDING := Vector2(298, 83)
const TAPS := [0.35, 0.69, 1.03]
const FLIGHT := 6.6

var approach := false
var elapsed := 0.0
var sfx
var caption := UI.label("", 8, MINT)
var _ridge := PackedVector2Array([Vector2(0, 76), Vector2(25, 68), Vector2(38, 73),
	Vector2(65, 75), Vector2(72, 81), Vector2(118, 87), Vector2(135, 80),
	Vector2(152, 76), Vector2(159, 63), IMPACT, Vector2(177, 42), Vector2(202, 40),
	Vector2(207, 47), Vector2(217, 50), Vector2(229, 71), Vector2(254, 75),
	Vector2(263, 83), LANDING, Vector2(326, 83), Vector2(330, 77), Vector2(350, 68),
	Vector2(360, 50), Vector2(384, 45)])


func _ready() -> void:
	texture_filter = TEXTURE_FILTER_LINEAR
	mouse_filter = MOUSE_FILTER_IGNORE
	clip_contents = true
	var nameplate := "KESTREL   /   PROPOSED APPROACH" if approach else "FLIGHT 08   /   RECOVERED APPROACH"
	add_child(UI.place(UI.label(nameplate, 7, Color("#b0cddd")), 9, 3, 230, 12))
	var status := UI.label("LANDING SURVEY" if approach else "FLIGHT RECORDER", 7, GOLD)
	status.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	add_child(UI.place(status, 250, 3, 125, 12))
	caption.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	add_child(UI.place(caption, 4, 95, 376, 15))
	_process(0.0)


func _process(dt: float) -> void:
	var previous := elapsed
	elapsed = minf(FLIGHT, elapsed + dt)
	if approach:
		if elapsed < 2.5:
			UI.set_text(caption, "PILOT   /   I almost sent her down our old flight path.")
		else:
			UI.set_text(caption, "MARA   /   One valley east. The ridge will shelter her from the wind.")
		if previous < 4.8 and elapsed >= 4.8:
			sfx.play("glass", 0.24, 1.25)
	else:
		for i in TAPS.size():
			var pulse: float = TAPS[i]
			if previous < pulse and elapsed >= pulse:
				sfx.play("hull", 0.22, 1.0)
			var echo := pulse + 1.58
			if previous < echo and elapsed >= echo:
				sfx.play("hull", 0.3, 1.0)
		if previous < 4.8 and elapsed >= 4.8:
			sfx.play("impact", 0.25, 0.8)
		if elapsed < 1.8:
			UI.set_text(caption, "FLIGHT 08   /   Transmitting survey pulse.")
		elif elapsed < 3.85:
			UI.set_text(caption, "MARA   /   The cliff sent those same three taps right back.")
		else:
			UI.set_text(caption, "PILOT   /   I thought someone needed us. I turned us into the cliff.")
	queue_redraw()
	if elapsed >= FLIGHT:
		set_process(false)


func _draw() -> void:
	draw_rect(Rect2(Vector2.ZERO, size), Color("#081523"))
	var scan := minf(elapsed / 4.8, 1.0)
	for i in 23:
		var x := 16.0 * i + 16
		draw_line(Vector2(x, 17), Vector2(x, 93), Color("#24475970"))
	for y in [17, 36, 55, 74, 93]:
		draw_line(Vector2(0, y), Vector2(384, y), Color("#24475970"))
	var ground := _ridge + PackedVector2Array([Vector2(384, 94), Vector2(0, 94)])
	draw_colored_polygon(ground, Color("#153246"))
	for i in range(1, _ridge.size()):
		var p := _ridge[i - 1]
		var q := _ridge[i]
		if q.y < 80:
			draw_colored_polygon(PackedVector2Array([p, q, Vector2(q.x, 94)]), Color("#1b4354"))
	draw_polyline(_ridge, Color("#77a1ad"), 1.2, true)
	for i in 4:
		var x := 105.0 + i * 8 - fmod(elapsed * 13, 18.0)
		var y := 37.0 + i * 4
		draw_line(Vector2(x, y), Vector2(x - 14, y + 3), Color(GOLD, 0.46), 1.0, true)
		draw_line(Vector2(x - 14, y + 3), Vector2(x - 11, y), Color(GOLD, 0.46), 1.0, true)
	var fall := smoothstep(2.72, 4.8, elapsed)
	var plane := ORIGIN.lerp(IMPACT, fall)
	plane.y -= sin(fall * PI) * 3.5
	if approach or fall >= 1.0:
		draw_dashed_line(ORIGIN, IMPACT, Color(RED, 0.76), 1.2, 4.0)
		draw_line(IMPACT - Vector2(4, 4), IMPACT + Vector2(4, 4), RED, 2.0, true)
		draw_line(IMPACT - Vector2(-4, 4), IMPACT + Vector2(-4, 4), RED, 2.0, true)
	if approach:
		var arc := PackedVector2Array()
		for i in 41:
			arc.append(ORIGIN.bezier_interpolate(Vector2(188, 25), Vector2(254, 23), LANDING, scan * i / 40.0))
		if scan > 0:
			draw_polyline(arc, MINT, 1.65, true)
		plane = arc[-1]
		draw_arc(LANDING, 7.0, 0, TAU, 24, MINT, 1.25, true)
		for i in 3:
			draw_circle(Vector2(278 + i * 20, 82), 1.6, GOLD)
	else:
		for pulse: float in TAPS:
			var t := (elapsed - pulse) / 0.79
			if t > 0.0 and t < 2.0:
				var link := ORIGIN.lerp(IMPACT, 1.0 - absf(t - 1.0))
				var color := MINT if t < 1 else GOLD
				draw_line(link - Vector2(0, 6), link + Vector2(0, 6), color, 1.8, true)
				draw_circle(link, 3.5, Color(color, 0.25))
		if fall > 0.0 and fall < 1.0:
			draw_line(ORIGIN, plane, GOLD, 1.25, true)
		if elapsed > 4.8:
			var blast := clampf((elapsed - 4.8) / 0.95, 0.0, 1.0)
			draw_arc(IMPACT, 3.0 + 29.0 * blast, 0, TAU, 28, Color(RED, 1.0 - blast), 1.8, true)
	if approach or fall < 1.0:
		var pitch := -0.30 + 0.36 * fall
		if approach:
			var flare := smoothstep(0.82, 1.0, scan)
			pitch = -0.43 + 0.48 * smoothstep(0.28, 0.8, scan) * (1.0 - flare)
			plane.y -= 9.0 * flare
		draw_set_transform(plane, pitch, Vector2(-1.0, 1.0))
		draw_texture_rect(SHIP, Rect2(-17, -10, 34, 20), false)
		draw_set_transform(Vector2.ZERO)
	draw_line(Vector2(0, 94), Vector2(384, 94), Color("#346278"))
