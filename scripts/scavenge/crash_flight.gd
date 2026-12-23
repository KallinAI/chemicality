extends Control
## Exterior tracking shot. Animate the same hull that supplies cover at the
## landing site, then restore its exact transform before the pilot takes over.
const UI = preload("res://scripts/ui.gd")
const IMPACT := 1.95
const DURATION := IMPACT + 0.83
var elapsed := 0.0
var hull: Node3D
var touchdown: Transform3D
var warning: Label


func _init(ship: Node3D) -> void:
	hull = ship
	touchdown = hull.global_transform


func _ready() -> void:
	mouse_filter = MOUSE_FILTER_IGNORE
	warning = UI.outlined(UI.label("MARA   /   I’m cutting my pod loose. Stay with the ship!", 10, UI.TEXT), 3)
	warning.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	add_child(UI.place(warning, 60, 300, 520, 19))


func advance(camera: Camera3D, dt: float) -> bool:
	var previous := elapsed
	elapsed += dt
	var t := minf(elapsed / IMPACT, 1.0)
	var falling := 1.0 - t
	var hit := maxf(elapsed - IMPACT, 0.0)
	var height := 16.0 * (1.0 - t*t)
	var bow := -touchdown.basis.z.slide(Vector3.UP).normalized()
	var side := bow.cross(Vector3.UP)
	var ship := touchdown
	ship.origin += Vector3.UP * height - bow * (falling * 10.0)
	ship.basis *= Basis.from_euler(Vector3(-0.27 * sin(PI*t), 0.0, 0.20 * falling * sin(5.0*t)))
	hull.global_transform = touchdown if t >= 1.0 else ship
	# Rise above the canyon rim as the ship falls. Keep the hull in frame.
	var shake := exp(-hit * 6.0) * sin(hit * 27.0) * 0.32
	var offset := side * lerpf(4.6, 3.4, t) - bow * lerpf(7.2, 3.2, t)
	camera.global_position = ship.origin + offset + Vector3.UP * (lerpf(3.6, 8.0, t*t) + shake)
	camera.look_at(ship.origin + Vector3.UP * 0.55 + bow * falling * 1.6)
	warning.visible = t < 1.0
	queue_redraw()
	return previous < IMPACT and elapsed >= IMPACT


func _draw() -> void:
	var hit := elapsed - IMPACT
	if hit < 0.0:
		return
	draw_rect(Rect2(Vector2.ZERO, size), Color("#ffe5ae", 0.78 * (1.0 - smoothstep(0.0, 0.21, hit))))
	draw_rect(Rect2(Vector2.ZERO, size), Color("#0a1420", smoothstep(0.01, 0.18, hit)))
