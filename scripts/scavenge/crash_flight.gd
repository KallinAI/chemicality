extends Control
## Fly the cockpit down the same open stretch the pilot walks after impact.
const UI = preload("res://scripts/ui.gd")
const IMPACT := 1.95
const DURATION := IMPACT + 0.83
const INK := Color("#0a1420")
const GLASS := Color("#a2f8ee")
const DISTRESS := Color("#ffb364")
var elapsed := 0.0
var gauge: Label
var warning: Label


func _ready() -> void:
	mouse_filter = MOUSE_FILTER_IGNORE
	gauge = UI.outlined(UI.label("", 8, GLASS), 3)
	add_child(UI.place(gauge, 394, 171, 110, 14))
	warning = UI.outlined(UI.label("MARA   /   I’m cutting my pod loose. Stay with the ship!", 10, UI.TEXT), 3)
	warning.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	add_child(UI.place(warning, 60, 300, 520, 19))


func advance(camera: Camera3D, dt: float) -> bool:
	var previous := elapsed
	elapsed += dt
	var t := minf(elapsed / IMPACT, 1.0)
	var falling := 1.0 - t
	var hit := maxf(elapsed - IMPACT, 0.0)
	var height := (1.0 - t * t) * 16.0
	var shake := exp(-hit * 7.0) if t >= 1.0 else 0.0
	camera.position += Vector3.UP * (height - 0.38 * sin(18.0 * hit) * shake)
	camera.position += Vector3(-8.0 * falling, 0.0, 0.70 * sin(5.0 * t) * falling)
	camera.rotate_object_local(Vector3.RIGHT, -0.52 * (1.0 - smoothstep(0.4, 1.0, t)) - 0.11 * sin(15.0 * hit) * shake)
	camera.rotate_object_local(Vector3.BACK, -0.18 * falling + 0.05 * sin(6.0 * t) + 0.09 * sin(21.0 * hit) * shake)
	gauge.text = "%02d m" % ceili(height)
	gauge.visible = t < 1.0
	warning.visible = t < 1.0
	queue_redraw()
	return previous < IMPACT and elapsed >= IMPACT


func _draw() -> void:
	var hit := elapsed - IMPACT
	if hit >= 0.0:
		draw_rect(Rect2(Vector2.ZERO, size), Color("#ffe5ae", 0.78 * (1.0 - smoothstep(0.0, 0.21, hit))))
		draw_rect(Rect2(Vector2.ZERO, size), Color(INK, smoothstep(0.01, 0.18, hit) * (1.0 - smoothstep(0.27, 0.82, hit))))
		return
	var orange := Color(DISTRESS, 0.58 + 0.18 * cos(elapsed * 11.0))
	var center := Vector2(320, 176)
	for i in 52:
		var speed := 0.8 + fmod(1.7 * i, 1.6)
		var r := fposmod(i * 0.3451 + elapsed * speed, 1.0)
		var ray := Vector2.from_angle(i * 2.39996) * Vector2(310, 190)
		var start := center + ray * (0.25 + r * r)
		draw_line(start, start + ray * r * 0.13, Color(1.0, 0.74, 0.44, r * 0.58), 0.9, true)
	for side in [1, -1]:
		draw_set_transform(Vector2(0 if side == 1 else 640, 0), 0, Vector2(side, 1))
		var rim := PackedVector2Array([Vector2(0,0),Vector2(108,0),Vector2(46,48),Vector2(0,224)])
		draw_colored_polygon(rim, INK)
		draw_polyline(rim, Color("#506575"), 4.0, true)
		draw_line(Vector2(46,53), Vector2(15,169), orange, 2.0, true)
		draw_colored_polygon(PackedVector2Array([Vector2(0,248), Vector2(81,304), Vector2(209,332), Vector2(320,339), Vector2(320,360), Vector2(0,360)]), INK)
		draw_polyline(PackedVector2Array([Vector2(0,249),Vector2(81,305),Vector2(209,333),Vector2(320,340)]), Color("#506575"), 3.0, true)
		for i in 12:
			draw_line(Vector2(17+i*6,304+i*2), Vector2(14+i*6,317+i*2), orange if i < 4 else Color("#284557"), 3.0)
		for i in 5:
			draw_line(Vector2(248,146+i*15), Vector2(260 if i==2 else 255,146+i*15), Color(GLASS,0.66), 1.0)
		draw_polyline(PackedVector2Array([Vector2(275,176), Vector2(304,176), Vector2(311,182)]), GLASS, 1.3, true)
	draw_set_transform(Vector2.ZERO)
	var descent := PackedVector2Array([Vector2(419, 176), Vector2(427, 176), Vector2(423, 182)])
	draw_polyline(descent + PackedVector2Array([descent[0]]), INK, 2.5, true)
	draw_colored_polygon(descent, GLASS)
	draw_circle(center, 3.0, orange, false, 1.4, true)
