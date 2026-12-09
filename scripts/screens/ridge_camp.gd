extends Control
## The surveyor's answering lamp marks the departure point for the rescue.

const UI = preload("res://scripts/ui.gd")
const CoreArt = preload("res://scripts/presentation/core_art.gd")
const SignalLight = preload("res://scripts/presentation/ridge_signal.gd")
const VALLEY = preload("res://assets/art/expedition/camp-valley.webp")
const SHIP = preload("res://assets/art/expedition/survey-ship-v1.png")
const SHELTER = preload("res://assets/art/expedition/ridge-shelter.webp")
const DISH := Rect2(275, 10, 61, 73)
const SIGNAL_START := 1.15
const RIDGE := Vector2(0.772, 0.521)

signal set_out

var age := 0.0
var powered := false
var settled := false
var first_turn := false
var observed := false
var mission_button: Button


func _ready() -> void:
	texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	mouse_filter = Control.MOUSE_FILTER_STOP
	clip_contents = true
	mission_button = UI.primary(UI.button("Rescue surveyor", set_out.emit, 9), UI.WARN)
	mission_button.tooltip_text = "Clear the pod guards, cover the surveyor’s radio call, and defend the landing zone together."
	add_child(mission_button)
	mission_button.size = Vector2(107, 24)
	hide()
	set_process(false)


func open() -> void:
	powered = Game.cores() > 0
	settled = Game.save.get("survivor_home", false)
	first_turn = powered and not settled and int(Game.save.get("camp_seen", 0)) == 0
	observed = false
	age = 0.0
	mission_button.visible = Game.ridge_waiting(Game.ridge_region())
	mission_button.position = (size * RIDGE + Vector2(-82, 18)).round()
	show()
	set_process(true)
	queue_redraw()


func close() -> void:
	Game.mark_camp_seen()
	hide()
	set_process(false)


func _process(dt: float) -> void:
	age += dt
	if powered and not observed and age >= (0.75 if settled else SIGNAL_START + SignalLight.REPLY_DELAY + 1.0):
		Game.mark_camp_seen()
		observed = true
	queue_redraw()


func _can_visit_ridge(at: Vector2) -> bool:
	return mission_button.visible and at.distance_to(size * RIDGE) < 16.0


func _gui_input(event: InputEvent) -> void:
	if event is InputEventMouseMotion:
		mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND if _can_visit_ridge(event.position) else Control.CURSOR_ARROW
	if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT and event.pressed and _can_visit_ridge(event.position):
		accept_event()
		set_out.emit()


func _draw() -> void:
	var rect := Rect2(Vector2.ZERO, size)
	var width := VALLEY.get_height() * size.x / maxf(size.y, 1.0)
	var crop := Rect2((VALLEY.get_width() - width) * 0.53, 0, width, VALLEY.get_height())
	draw_texture_rect_region(VALLEY, rect, crop, Color("#acb9cc"))
	var ship := Rect2(size * Vector2(0.035, 0.56), Vector2(size.x * 0.438, size.x * 0.438 * SHIP.get_height() / SHIP.get_width()))
	_shadow(ship.position + ship.size * Vector2(0.49, 0.85), ship.size * Vector2(0.45, 0.11))
	var turn := smoothstep(0.16, 1.09, age) if first_turn else float(powered)
	var lamp := draw_ship(self, ship, turn)
	var time := age - SIGNAL_START
	if powered and time >= 0.0:
		_glint(lamp, 15.0, SignalLight.HOME, SignalLight.flashes(time))
		if not settled and time >= SignalLight.REPLY_DELAY:
			_glint(size * RIDGE, 10.5, SignalLight.LAMP, SignalLight.flashes(time, true))
	if mission_button.visible:
		var target := size * RIDGE
		draw_arc(target, 6.0, 0, TAU, 24, SignalLight.LAMP, 1.2, true)
		draw_polyline(PackedVector2Array([target + Vector2(0, 7), target + Vector2(0, 12), target + Vector2(-6, 18)]), SignalLight.LAMP, 1.0, true)
	if settled:
		var tent := Rect2(ship.position + ship.size * Vector2(0.95, 0.55), Vector2(size.x * 0.26, size.x * 0.26 * SHELTER.get_height() / SHELTER.get_width()))
		_shadow(tent.position + tent.size * Vector2(0.51, 0.79), tent.size * Vector2(0.36, 0.085))
		draw_texture_rect(SHELTER, tent, false, Color("#d7cbb6"))
	draw_rect(rect, Color("#435464"), false, 1.0)


func _shadow(at: Vector2, extent: Vector2) -> void:
	draw_set_transform(at, 0.0, extent)
	for i in range(5, 0, -1):
		draw_circle(Vector2.ZERO, float(i) / 5.0, Color(0.035, 0.045, 0.06, 0.20))
	draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)


func _glint(at: Vector2, radius: float, color: Color, strength: float) -> void:
	CoreArt.light(self, at, radius, color, 0.11 + strength * 1.0)
	draw_circle(at, 0.65 + strength * 1.3, color.lerp(Color.WHITE, strength * 0.85), true, -1, true)
	if strength > 0.0:
		draw_line(at - Vector2.RIGHT * radius * 0.7, at + Vector2.RIGHT * radius * 0.7, Color(color, strength * 0.58), 0.8, true)


## The dish is isolated above the fuselage in the painted ship sprite. Foreshorten
## its face about the mounting foot while the hull and antenna stay still.
static func draw_ship(canvas: CanvasItem, rect: Rect2, turn: float) -> Vector2:
	var image_size := SHIP.get_size()
	var scale_factor := rect.size / image_size
	var metal := Color("#d5c9b8")
	if turn <= 0.0:
		canvas.draw_texture_rect(SHIP, rect, false, metal)
	else:
		for slice: Rect2 in [Rect2(0, 0, DISH.position.x, image_size.y),
				Rect2(DISH.end.x, 0, image_size.x - DISH.end.x, image_size.y),
				Rect2(DISH.position.x, 0, DISH.size.x, DISH.position.y),
				Rect2(DISH.position.x, DISH.end.y, DISH.size.x, image_size.y - DISH.end.y)]:
			canvas.draw_texture_rect_region(SHIP, Rect2(rect.position + slice.position * scale_factor, slice.size * scale_factor), slice, metal)
		var face := Rect2(DISH.position + Vector2(21.0, 3.0) * turn, DISH.size * Vector2(1.0 - 0.63 * turn, 1.0 - 0.04 * turn))
		canvas.draw_texture_rect_region(SHIP, Rect2(rect.position + face.position * scale_factor, face.size * scale_factor), DISH, metal)
	return rect.position + (Vector2(297, 48) + Vector2(18, 1) * turn) * scale_factor
