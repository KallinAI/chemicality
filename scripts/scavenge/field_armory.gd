extends Control
## Run briefing and automatic armory draw. The world stays idle until Set out.
signal launch
signal back
signal change_region(region: String)
signal sound(clip: String, volume: float)
const UI = preload("res://scripts/ui.gd")
const Wheel = preload("res://scripts/scavenge/armory_wheel.gd")
const Art = preload("res://scripts/scavenge/weapon_art.gd")

var weapons: Array
var weapon: Dictionary
var region: String
var rule: Dictionary
var rescue_mission := false
var mission: Dictionary = {}
var companions := OptionButton.new()
var elapsed_at_entry := 0.0
var wheel := Wheel.new()
var deploy: Button
var field_status: Label
var field_ready := false
## False while the browser build is still fetching the chosen companion's model.
var companion_ready := true
var issue: Label
var gun_name: Label
var details: Label
var plate: Control
var chosen: Dictionary
var mission_brief: Control


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_STOP
	add_child(UI.place(UI.rect(Color("#060c14cc")), 0, 0, 640, 360))
	add_child(UI.place(UI.panel(), 59, 22, 522, 316))
	add_child(UI.place(UI.label(String(mission.get("name", "Ridge rescue" if rescue_mission else "Scavenge armory")), 12 if not mission.is_empty() else 17, UI.TEXT), 77, 33, 226, 27))
	var reg := Game.region(region)
	var province := UI.label(String(reg.get("name", "The wilds")).to_upper(), 9, Game.type_color(reg.get("type", "")).lightened(0.35))
	province.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	add_child(UI.place(province, 306, 39, 190, 17))
	if not mission.is_empty():
		add_child(UI.place(UI.button("Brief", _show_mission_brief, 9), 504, 37, 59, 18))
	var choices := Game.scavenge_regions()
	if choices.size() > 1 and not rescue_mission and mission.is_empty():
		var at := choices.find(region)
		for shift: int in [-1, 1]:
			var next := String(choices[posmod(at + shift, choices.size())])
			var button := UI.button("‹" if shift < 0 else "›", change_region.emit.bind(next), 11)
			add_child(UI.place(button, 504 if shift < 0 else 539, 37, 25, 18))
	UI.rule(self, 77, 64, 486, UI.BORDER)
	add_child(UI.place(wheel, 81, 69, 204, 200))

	plate = Control.new()
	plate.clip_contents = true
	plate.mouse_filter = Control.MOUSE_FILTER_IGNORE
	plate.draw.connect(_draw_plate)
	add_child(UI.place(plate, 295, 75, 268, 108))
	issue = UI.label("", 7, UI.ACCENT)
	plate.add_child(UI.place(issue, 11, 9, 174, 12))
	gun_name = UI.label("", 14, UI.TEXT)
	plate.add_child(UI.place(gun_name, 11, 27, 171, 24))
	details = UI.wrap_label("", 141, 8, UI.DIM)
	plate.add_child(UI.place(details, 11, 56, 141, 43))
	var brief := "Step onto the gold weapon pad I to change your rounds. Reach pad II before the link expires for the final upgrade. Defend the exit to keep all cells."
	if not mission.is_empty() and not rescue_mission:
		brief = String(mission["order"]) + "."
	elif rescue_mission:
		brief = "Clear the guards at the lit pod. Cover the surveyor at the field radio, then defeat the beacon guardian and hold the landing zone together."
	add_child(UI.place(UI.wrap_label(brief, 265, 8, UI.TEXT), 298, 188, 265, 39))
	if not rule.is_empty():
		add_child(UI.place(UI.wrap_label("%s  ·  %s" % [rule["name"], rule["tip"]], 265, 7, UI.WARN), 298, 229, 265, 30))
	UI.rule(self, 77, 268, 486, UI.BORDER)
	add_child(UI.place(UI.label("WASD move   /   Mouse aim & fire   /   Space dash   /   Esc pause", 7, UI.DIM), 78, 278, 294, 14))
	add_child(UI.place(UI.button("Back", back.emit, 9), 77, 302, 82, 23))
	companions.add_theme_font_size_override("font_size", 8)
	companions.tooltip_text = "Choose a companion to follow you and fire at nearby enemies."
	for m in Game.save.get("machines", []):
		companions.add_item("%s · %s" % [m["name"], Game.model_name(m["model"])], int(m["id"]))
		if int(Game.save.get("field_companion", -1)) == int(m["id"]):
			companions.select(companions.item_count - 1)
	add_child(UI.place(UI.label("Companion", 8, UI.TEXT), 165, 299, 65, 12))
	add_child(UI.place(companions, 225, 296, 207, 19))
	field_status = UI.label("Preparing field…", 8, UI.DIM)
	field_status.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	add_child(UI.place(field_status, 165, 317, 267, 15))
	deploy = UI.primary(UI.button("SET OUT", launch.emit, 10))
	add_child(UI.place(deploy, 442, 301, 121, 25))
	wheel.configure(weapons, weapon, elapsed_at_entry)
	_show_weapon(wheel.index)
	_set_state(wheel.elapsed >= Wheel.SPIN_TIME)
	wheel.indexed.connect(func(index: int):
		_show_weapon(index)
		sound.emit("armory_tick", 0.54))
	wheel.settled.connect(func():
		_set_state(true)
		sound.emit("armory_latch", 0.78))


func _show_mission_brief() -> void:
	if mission_brief != null:
		return
	mission_brief = Control.new()
	mission_brief.mouse_filter = Control.MOUSE_FILTER_STOP
	add_child(UI.place(mission_brief, 0, 0, 640, 360))
	mission_brief.add_child(UI.place(UI.rect(Color("#050b11ee")), 0, 0, 640, 360))
	mission_brief.add_child(UI.place(UI.panel(), 66, 48, 508, 264))
	mission_brief.add_child(UI.place(UI.label("MISSION BRIEF · ESCAPE ROUTE", 8, UI.ACCENT), 88, 62, 464, 16))
	mission_brief.add_child(UI.place(UI.label(mission["name"], 16, UI.TEXT), 88, 83, 464, 24))
	var scroll := ScrollContainer.new()
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	mission_brief.add_child(UI.place(scroll, 88, 116, 464, 142))
	var copy := VBoxContainer.new()
	copy.add_theme_constant_override("separation", 10)
	scroll.add_child(copy)
	copy.add_child(UI.wrap_label(mission["brief"], 444, 11, UI.TEXT))
	copy.add_child(UI.label("FIELD OBJECTIVES", 8, UI.ACCENT))
	copy.add_child(UI.wrap_label(mission["order"], 444, 10, UI.TEXT))
	if not rule.is_empty():
		copy.add_child(UI.wrap_label("%s · %s" % [rule["name"], rule["tip"]], 444, 9, UI.WARN))
	mission_brief.add_child(UI.place(UI.label("Recover the ship. Reach orbit. Get home.", 8, UI.DIM), 88, 278, 300, 20))
	mission_brief.add_child(UI.place(UI.button("Back to armory", _close_mission_brief, 9), 434, 275, 118, 23))


func _close_mission_brief() -> void:
	if mission_brief != null:
		mission_brief.queue_free()
		mission_brief = null


func _input(event: InputEvent) -> void:
	if mission_brief != null and event is InputEventKey and event.pressed and event.keycode == KEY_ESCAPE:
		_close_mission_brief()
		get_viewport().set_input_as_handled()


func finish_preparation() -> void:
	field_ready = true
	field_status.hide()
	_set_state(wheel.elapsed >= Wheel.SPIN_TIME)


## SET OUT waits for the companion's model as it does for the field.
func set_companion_ready(ready: bool) -> void:
	companion_ready = ready
	_set_state(wheel.elapsed >= Wheel.SPIN_TIME)


func _set_state(issued: bool) -> void:
	var prepared := field_ready and companion_ready
	deploy.disabled = not (issued and prepared)
	deploy.text = "DRAWING…" if not issued else ("SET OUT" if prepared else "PREPARING…")
	issue.text = "WEAPON ISSUED" if issued else "WEAPON DRAW"
	if issued:
		details.text = weapon["tip"]


func _show_weapon(index: int) -> void:
	chosen = weapons[index]
	gun_name.text = chosen["name"]
	details.text = chosen["style"]
	issue.add_theme_color_override("font_color", Color(chosen["color"]))
	plate.queue_redraw()


func _draw_plate() -> void:
	if chosen.is_empty():
		return
	var col := Color(chosen["color"])
	plate.draw_rect(Rect2(Vector2.ZERO, plate.size), Color("#101b24"))
	plate.draw_rect(Rect2(Vector2.ZERO, Vector2(2, plate.size.y)), col)
	# The inspection window shows the actual issued chassis, muzzle first.
	var viewport := Rect2(159, 0, 109, 108)
	plate.draw_rect(viewport, Color("#203139").lerp(col, 0.07))
	for x in range(165, 270, 12):
		plate.draw_line(Vector2(x, 0), Vector2(x, 108), Color(col, 0.07), 0.7)
	for y in range(6, 108, 12):
		plate.draw_line(Vector2(159, y), Vector2(268, y), Color(col, 0.07), 0.7)
	var model: Dictionary = Art.MODELS[chosen["id"]]
	var tex: Texture2D = model["texture"]
	var src := Rect2(Vector2.ZERO, Vector2(tex.get_width(), tex.get_height() * 0.77))
	var scale_factor := minf(103.0 / src.size.x, 101.0 / src.size.y)
	var extent := src.size * scale_factor
	plate.draw_texture_rect_region(tex, Rect2(viewport.get_center() - extent * 0.5, extent), src)
