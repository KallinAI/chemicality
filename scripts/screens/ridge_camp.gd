extends Control
## The wreck doubles as a museum. Rebuild its exhibits directly from the campaign save.

const UI = preload("res://scripts/ui.gd")
const CoreArt = preload("res://scripts/presentation/core_art.gd")
const SignalLight = preload("res://scripts/presentation/ridge_signal.gd")
const VALLEY = preload("res://assets/art/expedition/camp-valley.webp")
const SHIP = preload("res://assets/art/expedition/survey-ship-v1.png")
const REACTOR = preload("res://assets/art/expedition/reactor-v1.png")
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
var mission_id := ""
var record_button: Button
var record_panel: Panel
var record_page := 0
var exhibits: Array[Dictionary] = []
var recovered_kit: Array[Dictionary] = []
var last_core := ""


func _ready() -> void:
	texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	mouse_filter = Control.MOUSE_FILTER_STOP
	clip_contents = true
	mission_button = UI.primary(UI.button("Rescue surveyor", set_out.emit, 9), UI.WARN)
	mission_button.tooltip_text = "Clear the pod guards, cover the surveyor’s radio call, and defend the landing zone together."
	add_child(mission_button)
	mission_button.size = Vector2(107, 24)
	record_button = UI.button("Camp record", _toggle_record, 8)
	add_child(UI.place(record_button, 9, 9, 78, 20))
	hide()
	set_process(false)


func open() -> void:
	powered = Game.cores() > 0
	settled = Game.save.get("survivor_home", false)
	first_turn = powered and not settled and int(Game.save.get("camp_seen", 0)) == 0
	observed = false
	age = 0.0
	_read_exhibits()
	mission_id = Game.pending_field_id()
	var mission := Game.field_mission(mission_id)
	mission_button.visible = not mission.is_empty() or Game.ridge_waiting(Game.ridge_region())
	mission_button.text = "Rescue surveyor" if mission.get("goal", "surveyor") == "surveyor" else String(mission["name"])
	mission_button.tooltip_text = String(mission.get("brief", "Escort the surveyor back to the landing zone."))
	mission_button.size = Vector2(maxf(107, mission_button.get_minimum_size().x), 24)
	mission_button.position = Vector2(minf(size.x - mission_button.size.x - 8, size.x * RIDGE.x - 82), size.y * RIDGE.y + 18).round()
	show()
	set_process(true)
	queue_redraw()


func close() -> void:
	Game.mark_camp_seen()
	_close_record()
	hide()
	set_process(false)


func _process(dt: float) -> void:
	age += dt
	if powered and not observed and age >= (0.75 if settled else SIGNAL_START + SignalLight.REPLY_DELAY + 1.0):
		Game.mark_camp_seen()
		observed = true
	queue_redraw()


func _can_visit_ridge(at: Vector2) -> bool:
	return record_panel == null and mission_button.visible and at.distance_to(size * RIDGE) < 16.0


func _gui_input(event: InputEvent) -> void:
	if event is InputEventMouseMotion:
		var interactive := _can_visit_ridge(event.position) or not _exhibit_at(event.position).is_empty()
		mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND if interactive else Control.CURSOR_ARROW
	if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT and event.pressed:
		if _can_visit_ridge(event.position):
			accept_event()
			set_out.emit()
		else:
			var exhibit := _exhibit_at(event.position)
			if not exhibit.is_empty():
				accept_event()
				_show_record(exhibit.page)


func _get_tooltip(at: Vector2) -> String:
	return String(_exhibit_at(at).get("name", ""))


func _exhibit_at(at: Vector2) -> Dictionary:
	if record_panel != null:
		return {}
	for i in recovered_kit.size():
		if Rect2(_kit_position(i) - Vector2(8,12), Vector2(16,14)).has_point(at):
			var mission := recovered_kit[i]
			return {"name":"%s · %s" % [mission.keepsake, mission.name], "page":Game.save.route.find(mission.region)}
	for i in exhibits.size():
		var exhibit := exhibits[i]
		var cloth := at - (_mast_foot(i) + Vector2(-1,-54))
		var flag := floori(cloth.y / 5.0)
		if cloth.x >= 0 and cloth.x <= 23 and flag >= 0 and flag < exhibit.defenses.size():
			return {"name":exhibit.defenses[flag], "page":i}
		if exhibit.core and (_core_socket(Game.type_order.find(exhibit.type)).distance_to(at) < 5.0
				or exhibit.type == last_core and Rect2(34,180,51,50).has_point(at)):
			return {"name":Game.type_name(exhibit.type) + " core", "page":i}
	if int(Game.save.get("scavenges", 0)) > 0 and Rect2(113,211,29,20).has_point(at):
		return {"name":"%d reactor cells in storage" % Game.cells(), "page":record_page}
	return {}


func _draw() -> void:
	var rect := Rect2(Vector2.ZERO, size)
	var width := VALLEY.get_height() * size.x / maxf(size.y, 1.0)
	var crop := Rect2((VALLEY.get_width() - width) * 0.53, 0, width, VALLEY.get_height())
	draw_texture_rect_region(VALLEY, rect, crop, Color("#acb9cc"))
	_draw_pennants()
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
	_draw_exhibits()
	draw_rect(rect, Color("#435464"), false, 1.0)


func _read_exhibits() -> void:
	exhibits.clear()
	recovered_kit.clear()
	last_core = ""
	var ordered: Array = Game.save.get("route", []).duplicate()
	for region: Dictionary in Game.regions:
		if not ordered.has(region.id) and (Game.has_core(region.type) or Game.region_cleared(region.id) > 0):
			ordered.append(region.id)
	for rid: String in ordered:
		var region := Game.region(rid)
		var defenses := PackedStringArray()
		var chapters: Array[Dictionary] = []
		for stage: Dictionary in Game.region_stages(rid):
			if Game.save.cleared.has(stage.id):
				defenses.append(stage.name)
			if Game.save.get("field_missions", {}).has(stage.id):
				var mission := Game.field_mission(stage.id)
				if not mission.is_empty():
					chapters.append(mission)
					recovered_kit.append(mission)
		exhibits.append({"name":region.name, "type":region.type, "defenses":defenses,
			"chapters":chapters, "core":Game.has_core(region.type)})
		if Game.has_core(region.type):
			last_core = region.type
	if Game.save.get("cleared", {}).has("beacon"):
		exhibits.append({"name":"Crash Site", "type":"", "defenses":[Game.stage_by_id("beacon").name], "chapters":[], "core":false})
	record_page = maxi(0, exhibits.size() - 1)


func progress_text() -> String:
	var defenses: int = Game.save.get("cleared", {}).size()
	var chapters: int = Game.save.get("field_missions", {}).size()
	return "%d defense%s   ·   %d field mission%s   ·   %d core%s" % [defenses, "" if defenses == 1 else "s",
		chapters, "" if chapters == 1 else "s", Game.cores(), "" if Game.cores() == 1 else "s"]


func _toggle_record() -> void:
	if record_panel == null:
		_show_record(record_page)
	else:
		_close_record()


func _close_record() -> void:
	if record_panel != null:
		record_panel.hide()
		record_panel.queue_free()
		record_panel = null
	record_button.text = "Camp record"


func _show_record(page: int) -> void:
	_close_record()
	record_page = page
	record_button.text = "Close record"
	record_panel = UI.panel()
	record_panel.mouse_filter = Control.MOUSE_FILTER_STOP
	add_child(UI.place(record_panel, 9, 34, 332, 188))
	var outings := int(Game.save.get("scavenges", 0))
	var supplies := "%d field outing%s   ·   %d reactor cells in storage" % [outings, "" if outings == 1 else "s", Game.cells()]
	record_panel.add_child(UI.place(UI.label(supplies, 8, UI.CHARGE), 12, 164, 310, 16))
	if exhibits.is_empty():
		record_panel.add_child(UI.place(UI.wrap_label("Clear a defense to fly its pennant here. Field missions bring back equipment, and each Warden carries a core for the wreck.", 294, 9), 12, 14, 294, 64))
		return
	var exhibit := exhibits[page]
	var color := Game.type_color(exhibit.type) if exhibit.type != "" else UI.WARN
	record_panel.add_child(UI.place(UI.label(exhibit.name, 12, color), 12, 8, 220, 19))
	for side: int in [-1, 1]:
		var button := UI.button("Prev" if side < 0 else "Next", _show_record.bind(page + side), 7)
		button.disabled = page + side < 0 or page + side >= exhibits.size()
		record_panel.add_child(UI.place(button, 244 if side < 0 else 284, 9, 36, 16))
	record_panel.add_child(UI.place(UI.label("Defense pennants", 8, UI.DIM), 12, 32, 170, 13))
	for i in exhibit.defenses.size():
		record_panel.add_child(UI.place(UI.label(exhibit.defenses[i], 8), 12 + 157 * (i % 2), 48 + 13 * floori(i / 2.0), 155, 13))
	record_panel.add_child(UI.place(UI.label("Field equipment", 8, UI.DIM), 12, 91, 175, 13))
	for i in exhibit.chapters.size():
		var mission: Dictionary = exhibit.chapters[i]
		record_panel.add_child(UI.place(UI.label("%s   ·   %s" % [mission.keepsake, mission.name], 8), 12, 106 + i * 13, 310, 13))
	if exhibit.chapters.is_empty():
		record_panel.add_child(UI.place(UI.label("Awaiting a field recovery", 8, UI.FAINT), 12, 106, 240, 13))
	if exhibit.core:
		record_panel.add_child(UI.place(UI.label("%s core installed" % Game.type_name(exhibit.type), 9, color), 12, 139, 275, 17))


func _mast_foot(i: int) -> Vector2:
	return Vector2(303 - i * 32, 167 + sin(i * 0.7) * 5)


func _kit_position(i: int) -> Vector2:
	return Vector2(190 + 18 * (i % 8), 225 - 15 * floori(i / 8.0))


func _core_socket(i: int) -> Vector2:
	return Vector2(26 + i * 9, 231 + 5 * sin((i + 0.5) / 8.0 * PI))


func _draw_pennants() -> void:
	# Each region raises a field standard. A streamer is tied to it for each defense.
	for i in exhibits.size():
		var exhibit := exhibits[i]
		var count: int = exhibit.defenses.size()
		if count == 0:
			continue
		var foot := _mast_foot(i)
		var head := foot + Vector2(-1, -56)
		var tint := Game.type_color(exhibit.type) if exhibit.type != "" else UI.WARN
		draw_line(foot - Vector2(8,0), head + Vector2(0,20), Color("#73716a"), 0.8, true)
		draw_line(foot, head, Color("#423a32"), 2.4, true)
		draw_line(head - Vector2(0.6,0), foot - Vector2(0.6,0), Color("#ba9c74"), 0.8, true)
		draw_circle(head, 1.6, Color("#d3b180"), true, -1, true)
		for j in count:
			var at := head + Vector2(0, 2 + j * 5)
			var fold := Vector2(10, 1.5)
			var tip := Vector2(23 - j % 3 * 2, -0.5 + sin(age * 1.8 + i + j * 0.5))
			draw_colored_polygon(PackedVector2Array([at, at + fold, at + fold + Vector2(0,4), at + Vector2(0,5)]), tint.darkened(0.18))
			draw_colored_polygon(PackedVector2Array([at + fold, at + tip, at + tip - Vector2(4,-2), at + tip + Vector2(0,4), at + fold + Vector2(0,4)]), tint.darkened(0.35))
			draw_line(at, at + fold, tint.lightened(0.27), 0.8, true)


func _draw_exhibits() -> void:
	if powered:
		var cable := PackedVector2Array([Vector2(101,215),Vector2(92,223),Vector2(72,225),Vector2(59,220)])
		draw_polyline(cable, Color("#39312a"), 2.7, true)
		var base := Rect2(34, 180, 51, 55)
		_shadow(Vector2(61,231), Vector2(27,5))
		draw_texture_rect(REACTOR, base, false, Color("#c5ba9e"))
		if last_core != "":
			var chamber := base.position + base.size * Vector2(0.505, 0.432)
			CoreArt.light(self, chamber, 11, Game.type_color(last_core), 0.55 + 0.13 * sin(age * 2.0))
			CoreArt.crystal(self, last_core, chamber, 14)
		for i in Game.type_order.size():
			var cls := String(Game.type_order[i])
			if Game.has_core(cls):
				var socket := _core_socket(i)
				var glow := Game.type_color(cls)
				draw_line(socket, Vector2(59,222), glow.darkened(0.55), 1.3, true)
				CoreArt.light(self, socket, 6.2, glow, 0.27)
				CoreArt.crystal(self, cls, socket, 10)
	if int(Game.save.get("scavenges", 0)) > 0:
		_draw_stores()
	if recovered_kit.is_empty():
		return
	var width := 18.0 * mini(8, recovered_kit.size()) + 9.0
	_shadow(Vector2(178 + width / 2.0,237), Vector2(width / 2.0 + 2,3))
	for x in [182.0, 175.0 + width]:
		draw_line(Vector2(x,226), Vector2(x - 1,237), Color("#524437"), 2.8)
	for row in ceili(recovered_kit.size() / 8.0):
		var shelf := Vector2(177, 226 - 15 * row)
		draw_rect(Rect2(shelf, Vector2(width, 4)), Color("#70594a"))
		draw_line(shelf, shelf + Vector2(width, 0), Color("#b19874"), 1.4)
	for i in recovered_kit.size():
		_draw_keepsake(_kit_position(i), recovered_kit[i].chapter)


func _draw_stores() -> void:
	var at := Vector2(127, 229)
	_shadow(at + Vector2(1,2), Vector2(15, 3))
	draw_colored_polygon(PackedVector2Array([at+Vector2(-13,-7), at+Vector2(-8,-11), at+Vector2(14,-10), at+Vector2(10,-6)]), Color("#beb19a"))
	draw_rect(Rect2(at+Vector2(-13,-7),Vector2(23,8)), Color("#76634e"))
	draw_colored_polygon(PackedVector2Array([at+Vector2(10,-6),at+Vector2(14,-10),at+Vector2(14,-2),at+Vector2(10,1)]), Color("#504a40"))
	for x in [-9, 5]:
		draw_line(at+Vector2(x,-6), at+Vector2(x,0), Color("#434c4d"), 2)
	var cells := mini(5, ceili(Game.cells() / 40.0))
	for i in cells:
		var cell := at + Vector2(-8 + 3.6 * i,-9)
		draw_line(cell, cell - Vector2(0,5), Color("#70c5b1"), 2.1)
		draw_line(cell - Vector2(0,5), cell - Vector2(0,6.5), Color("#d9c69c"), 1.7)


func _draw_keepsake(at: Vector2, chapter: int) -> void:
	var metal := Color("#b0b9ae")
	var brass := Color("#ddb476")
	var ink := Color("#273a41")
	match chapter:
		2, 3, 8, 10, 14: # Reels and flight documents
			draw_rect(Rect2(at - Vector2(7,8), Vector2(14,8)), brass if chapter in [3,10,14] else metal)
			if chapter in [2,8]:
				for x in [-3, 3]:
					draw_circle(at + Vector2(x,-4), 2, ink)
			else:
				draw_line(at + Vector2(-4,-5), at + Vector2(4,-5), ink)
				draw_line(at + Vector2(-4,-3), at + Vector2(1,-3), ink)
		5, 7, 9, 11, 13, 15: # Cells, plugs and valves
			draw_rect(Rect2(at - Vector2(4,9), Vector2(8,9)), metal)
			draw_rect(Rect2(at - Vector2(3,11), Vector2(6,3)), brass)
			draw_rect(Rect2(at - Vector2(2,7), Vector2(4,4)), Color("#64aea6"))
		_:
			draw_rect(Rect2(at - Vector2(6,8), Vector2(12,8)), Color("#a28765"))
			draw_rect(Rect2(at - Vector2(3,10), Vector2(6,3)), ink, false)
			draw_line(at + Vector2(-5,-4), at + Vector2(5,-4), brass)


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
