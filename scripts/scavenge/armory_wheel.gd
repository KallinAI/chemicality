extends Control
## The spindle only reveals the weapon already drawn by the run. Angles are
## measured from the fixed pointer at twelve o'clock, clockwise on the canvas.
signal indexed(index: int)
signal settled

const SPIN_TIME := 3.6
const CENTER := Vector2(102, 101)
const RADIUS := 87.0
const BRASS := Color("#d6b87c")
const STEEL := Color("#83959a")
const INK := Color("#101c24")
const RIM := Color("#35474c")
var weapons: Array
var elapsed := 0.0
var pending_time := 0.0
var angle := 0.0
var finish_angle := 0.0
var index := -1
var click_kick := 0.0
var dial := Node2D.new()
var fittings := Node2D.new()


func _ready() -> void:
	dial.position = CENTER
	dial.draw.connect(_draw_dial)
	add_child(dial)
	fittings.draw.connect(_draw_fittings)
	add_child(fittings)


func configure(pool: Array, winner: Dictionary, already_elapsed: float) -> void:
	weapons = pool
	finish_angle = TAU * 4.0 - pool.find(winner) * TAU / pool.size()
	elapsed = clampf(already_elapsed, 0.0, SPIN_TIME)
	pending_time = 0.0
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	_update_angle()
	dial.queue_redraw()
	fittings.queue_redraw()
	set_process(elapsed < SPIN_TIME)


func _process(dt: float) -> void:
	# Spread a slow shader frame over the next few ticks without skipping a sector.
	pending_time = minf(pending_time + dt, 0.16)
	# At 10 FPS a fixed 50 ms cap would double the wait on a cached field.
	# Even at peak speed 100 ms moves less than a quarter of a turn.
	var max_step := 0.05 if elapsed == 0.0 else 0.10
	var step := minf(pending_time, minf(max_step, dt * 1.20))
	pending_time -= step
	elapsed = minf(elapsed + step, SPIN_TIME)
	click_kick = maxf(0.0, click_kick - dt * 7.0)
	_update_angle()
	if elapsed >= SPIN_TIME:
		click_kick = 0.0
		set_process(false)
		settled.emit()
	fittings.queue_redraw()


func _update_angle() -> void:
	var t := elapsed / SPIN_TIME
	# Keep the early passes readable and let the last few clicks drift apart.
	angle = lerpf(-0.37, finish_angle, 1.0 - pow(1.0 - t, 1.85))
	dial.rotation = angle
	var under_pointer := posmod(roundi(-angle * weapons.size() / TAU), weapons.size())
	if under_pointer != index:
		index = under_pointer
		click_kick = 1.0
		dial.queue_redraw()
		indexed.emit(index)


func _draw() -> void:
	draw_circle(CENTER + Vector2(0, 2), RADIUS + 8, Color("#080f15"), true, -1, true)
	draw_circle(CENTER, RADIUS + 7, RIM, true, -1, true)
	draw_arc(CENTER, RADIUS + 6, -PI, PI, 96, STEEL, 0.8, true)
	draw_circle(CENTER, RADIUS + 3, INK, true, -1, true)


## Rotate the existing wedges and tick marks. Only a change of highlight needs new geometry.
func _draw_dial() -> void:
	if weapons.is_empty():
		return
	var width := TAU / weapons.size()
	for i in weapons.size():
		var accent := Color(weapons[i]["color"])
		var mid := -PI * 0.5 + i * width
		var start := mid - width * 0.5 + 0.015
		var end := mid + width * 0.5 - 0.015
		var plate := PackedVector2Array([Vector2.ZERO])
		for j in 25:
			plate.append(Vector2.from_angle(lerpf(start, end, j / 24.0)) * RADIUS)
		dial.draw_colored_polygon(plate, INK.lerp(accent, 0.28 if i == index else 0.13))
		dial.draw_arc(Vector2.ZERO, RADIUS - 1, start, end, 26, accent.darkened(0.10 if i == index else 0.47), 2.4, true)
		dial.draw_arc(Vector2.ZERO, RADIUS - 9, start + 0.035, end - 0.035, 24, Color(accent, 0.32), 0.7, true)
	for i in 48:
		var dir := Vector2.from_angle(i * TAU / 48.0)
		var length := 4.0 if i % 3 == 0 else 2.0
		dial.draw_line(dir * (RADIUS - 4 - length), dir * (RADIUS - 4), Color(STEEL, 0.8), 0.75, true)


func _draw_fittings() -> void:
	if weapons.is_empty():
		return
	var width := TAU / weapons.size()
	var font := ThemeDB.fallback_font
	for i in weapons.size():
		var w: Dictionary = weapons[i]
		var seat := CENTER + Vector2.from_angle(angle - PI * 0.5 + i * width) * 55.0
		fittings.draw_string(font, seat + Vector2(-34, 4), w["symbol"], HORIZONTAL_ALIGNMENT_CENTER, 68, 19, Color(w["color"]))
		var name_parts := String(w["name"]).split(" ")
		fittings.draw_string(font, seat + Vector2(-32, 14), name_parts[-1].to_upper(), HORIZONTAL_ALIGNMENT_CENTER, 64, 6, Color("#f1ebd9"))
	fittings.draw_circle(CENTER + Vector2(0, 1.5), 17.5, INK, true, -1, true)
	fittings.draw_circle(CENTER, 15.5, STEEL, true, -1, true)
	fittings.draw_circle(CENTER, 14.0, RIM, true, -1, true)
	fittings.draw_arc(CENTER, 10.6, -PI, PI, 36, BRASS.darkened(0.25), 1.2, true)
	var hub := PackedVector2Array()
	for i in 6:
		hub.append(CENTER + Vector2.from_angle(angle + i * TAU / 6.0) * 6.8)
	fittings.draw_colored_polygon(hub, BRASS)
	fittings.draw_circle(CENTER, 2.8, RIM, true, -1, true)
	var pin := CENTER + Vector2(0, -RADIUS - 6.5)
	var tip := pin + Vector2(0, 13).rotated(-0.19 * click_kick)
	fittings.draw_colored_polygon(PackedVector2Array([pin + Vector2(-6,-2), pin + Vector2(6,-2), tip]), BRASS)
	fittings.draw_circle(pin, 2.1, Color("#fff0c6"), true, -1, true)
