extends Control
## The spindle only reveals the weapon already drawn by the run. Angles are
## measured from the fixed pointer at twelve o'clock, clockwise on the canvas.
signal indexed(index: int)
signal settled

const SPIN_TIME := 2.35
const CENTER := Vector2(102, 101)
const RADIUS := 87.0
const BRASS := Color("#d6b87c")
const STEEL := Color("#83959a")
const INK := Color("#101c24")
const RIM := Color("#35474c")
var weapons: Array
var elapsed := 0.0
var angle := 0.0
var finish_angle := 0.0
var index := -1
var click_kick := 0.0


func configure(pool: Array, winner: Dictionary, already_elapsed: float) -> void:
	weapons = pool
	finish_angle = TAU * 3.0 - pool.find(winner) * TAU / pool.size()
	elapsed = clampf(already_elapsed, 0.0, SPIN_TIME)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	_update_angle()
	set_process(elapsed < SPIN_TIME)


func _process(dt: float) -> void:
	elapsed = minf(elapsed + dt, SPIN_TIME)
	click_kick = maxf(0.0, click_kick - dt * 7.0)
	_update_angle()
	if elapsed >= SPIN_TIME:
		click_kick = 0.0
		set_process(false)
		settled.emit()
	queue_redraw()


func _update_angle() -> void:
	var t := elapsed / SPIN_TIME
	angle = lerpf(-0.37, finish_angle, 1.0 - pow(1.0 - t, 2.45))
	var under_pointer := posmod(roundi(-angle * weapons.size() / TAU), weapons.size())
	if under_pointer != index:
		index = under_pointer
		click_kick = 1.0
		indexed.emit(index)


func _draw() -> void:
	if weapons.is_empty():
		return
	var width := TAU / weapons.size()
	var font := ThemeDB.fallback_font
	draw_circle(CENTER + Vector2(0, 2), RADIUS + 8, Color("#080f15"), true, -1, true)
	draw_circle(CENTER, RADIUS + 7, RIM, true, -1, true)
	draw_arc(CENTER, RADIUS + 6, -PI, PI, 96, STEEL, 0.8, true)
	draw_circle(CENTER, RADIUS + 3, INK, true, -1, true)
	for i in weapons.size():
		var w: Dictionary = weapons[i]
		var accent := Color(w["color"])
		var mid := angle - PI * 0.5 + i * width
		var start := mid - width * 0.5 + 0.015
		var end := mid + width * 0.5 - 0.015
		var plate := PackedVector2Array([CENTER])
		for j in 25:
			plate.append(CENTER + Vector2.from_angle(lerpf(start, end, j / 24.0)) * RADIUS)
		draw_colored_polygon(plate, INK.lerp(accent, 0.28 if i == index else 0.13))
		draw_arc(CENTER, RADIUS - 1, start, end, 26, accent.darkened(0.10 if i == index else 0.47), 2.4, true)
		draw_arc(CENTER, RADIUS - 9, start + 0.035, end - 0.035, 24, Color(accent, 0.32), 0.7, true)
		var arm := Vector2.from_angle(mid)
		var seat := CENTER + arm * 55.0
		draw_string(font, seat + Vector2(-34, 4), w["symbol"], HORIZONTAL_ALIGNMENT_CENTER, 68, 19, accent)
		var name_parts := String(w["name"]).split(" ")
		draw_string(font, seat + Vector2(-32, 14), name_parts[-1].to_upper(), HORIZONTAL_ALIGNMENT_CENTER, 64, 6, Color("#f1ebd9"))
	for i in 48:
		var dir := Vector2.from_angle(angle + i * TAU / 48.0)
		var length := 4.0 if i % 3 == 0 else 2.0
		draw_line(CENTER + dir * (RADIUS - 4 - length), CENTER + dir * (RADIUS - 4), Color(STEEL, 0.8), 0.75, true)
	draw_circle(CENTER + Vector2(0, 1.5), 17.5, INK, true, -1, true)
	draw_circle(CENTER, 15.5, STEEL, true, -1, true)
	draw_circle(CENTER, 14.0, RIM, true, -1, true)
	draw_arc(CENTER, 10.6, -PI, PI, 36, BRASS.darkened(0.25), 1.2, true)
	var hub := PackedVector2Array()
	for i in 6:
		hub.append(CENTER + Vector2.from_angle(angle + i * TAU / 6.0) * 6.8)
	draw_colored_polygon(hub, BRASS)
	draw_circle(CENTER, 2.8, RIM, true, -1, true)
	var pin := CENTER + Vector2(0, -RADIUS - 6.5)
	var tip := pin + Vector2(0, 13).rotated(-0.19 * click_kick)
	draw_colored_polygon(PackedVector2Array([pin + Vector2(-6,-2), pin + Vector2(6,-2), tip]), BRASS)
	draw_circle(pin, 2.1, Color("#fff0c6"), true, -1, true)
