extends Control
## Campaign state and controls for the wreck. The panorama is a passive, save-free layer.

const UI = preload("res://scripts/ui.gd")
const Vista = preload("res://scripts/presentation/camp_vista.gd")
const Score = preload("res://scripts/presentation/expedition_score.gd")
const SignalLight = preload("res://scripts/presentation/ridge_signal.gd")

signal set_out
signal survey_requested
signal train_requested
signal journal_requested
signal guide_requested
signal scavenge_requested
signal menu_requested

var vista := Vista.new()
var score: Score
var age := 0.0
var powered := false
var settled := false
var first_turn := false
var observed := false
var mission_button: Button
var route_button: Button
var map_button: Button
var mission_id := ""
var record_button: Button
var record_panel: Panel
var record_page := 0
var exhibits: Array[Dictionary] = []
var recovered_kit: Array[Dictionary] = []
var status: Label
var heading: Label
var objective: Label
var pet_name: Label
var speaker: Label
var dialogue: Label


func _ready() -> void:
	texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	mouse_filter = Control.MOUSE_FILTER_STOP
	clip_contents = true
	add_child(UI.place(vista, 0, 0, 640, 360))
	add_child(UI.place(UI.label("WRECK CAMP", 17, UI.TEXT), 17, 8, 210, 23))
	status = UI.label("", 8, Color("#a6dfde"))
	add_child(UI.place(status, 18, 31, 315, 13))
	_shortcut("Train  ·  %d cells" % Game.cells(), train_requested.emit, 266, 12, 117)
	var supply := _shortcut("Supply trip", scavenge_requested.emit, 390, 12, 106)
	supply.disabled = Game.scavenge_regions().is_empty()
	supply.tooltip_text = "Choose a region on the survey map first." if supply.disabled else "Search for wild companions and training cells."

	_shortcut("Guide", guide_requested.emit, 503, 12, 57)
	_shortcut("Menu", menu_requested.emit, 567, 12, 55)
	map_button = _shortcut("Survey map", survey_requested.emit, 54, 76, 82, Vector2(95, 135))
	_shortcut("Journal", journal_requested.emit, 374, 97, 64, Vector2(406, 179))
	record_button = _shortcut("Camp record", _toggle_record, 536, 86, 84, Vector2(578, 144))
	speaker = UI.outlined(UI.label("", 8, Color("#ffd791")))
	speaker.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	add_child(UI.place(speaker, 140, 43, 360, 12))
	dialogue = UI.outlined(UI.label("", 11, Color("#fffdf2")))
	dialogue.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	add_child(UI.place(dialogue, 140, 56, 360, 18))
	pet_name = UI.label("", 9, UI.TEXT)
	pet_name.add_theme_stylebox_override("normal", UI.sb(Color("#091723f1"), Color("#aa9c75"), 4))
	pet_name.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	pet_name.hide()
	add_child(UI.place(pet_name, 0, 0, 198, 20))
	heading = UI.outlined(UI.label("", 11, UI.WARN))
	add_child(UI.place(heading, 18, 309, 434, 17))
	objective = UI.outlined(UI.wrap_label("", 438, 9, UI.TEXT))
	add_child(UI.place(objective, 18, 328, 438, 24))
	route_button = UI.primary(UI.button("Choose region", survey_requested.emit, 10), UI.WARN)
	add_child(UI.place(route_button, 466, 314, 156, 32))
	mission_button = UI.primary(UI.button("Rescue surveyor", set_out.emit, 10), UI.WARN)
	add_child(UI.place(mission_button, 466, 314, 156, 32))
	hide()
	set_process(false)


func _shortcut(title: String, action: Callable, x: float, y: float, width: float, pin := Vector2.ZERO) -> Button:
	var button := UI.button(title, action, 9)
	button.add_theme_stylebox_override("normal", UI.sb(Color("#07141edb"), Color("#688490c2"), 2))
	button.add_theme_stylebox_override("hover", UI.sb(Color("#1a3644"), UI.WARN, 2))
	if pin != Vector2.ZERO:
		button.add_theme_color_override("font_color", Color("#ffe1a4"))
		button.draw.connect(func():
			var offset := pin - button.position
			button.draw_line(Vector2(offset.x, button.size.y), offset, Color("#ffdca6ca"), 1.1, true)
			button.draw_circle(offset, 4.2, Color("#172431"), true, -1, true)
			button.draw_circle(offset, 2.4, UI.WARN, true, -1, true))
	add_child(UI.place(button, x, y, width, 21))
	return button


func open(returned := 0) -> void:
	if visible:
		return
	powered = Game.cores() > 0
	settled = Game.save.get("survivor_home", false)
	var signal_received := Game.ridge_waiting(Game.ridge_region())
	first_turn = (signal_received or powered) and not settled and int(Game.save.get("camp_seen", 0)) == 0
	observed = false
	age = 0.0
	_read_exhibits()
	status.text = "%d / %d cores   ·   %s" % [Game.cores(), Game.type_order.size(), _ship_status()]
	mission_id = Game.pending_field_id()
	var mission := Game.field_mission(mission_id)
	mission_button.visible = not mission.is_empty()
	route_button.visible = not mission_button.visible
	if mission_button.visible:
		mission_button.text = "Rescue surveyor" if mission.get("goal", "surveyor") == "surveyor" else String(mission.name)
		mission_button.tooltip_text = "%s.\n%s" % [mission.order, mission.brief] if not mission.is_empty() else "Escort the surveyor back to the landing zone."
		var region := Game.region(String(mission.get("region", Game.ridge_region())))
		heading.text = "FIELD MISSION %02d   /   %s" % [mission.get("chapter", 1), String(region.get("name", "The ridge")).to_upper()]
		objective.text = String(mission.get("purpose", "Find the survivor on the ridge and get back to camp together."))
	else:
		var complete := Game.cores() == Game.regions.size()
		heading.text = "ALL EIGHT CORES RECOVERED" if complete else ("FOLLOW MARA’S SIGNAL" if not settled else "CHOOSE THE NEXT REGION")
		objective.text = "Revisit a mission or set out on a supply trip." if complete else "Pick a region on the survey map. Finish both missions there to recover its core."
		route_button.text = "Revisit missions" if complete else "Choose region"
	vista.arrange(settled, mission_button.visible, first_turn, exhibits, recovered_kit, returned)
	if score == null:
		score = Score.new()
		add_child(score)
	score.camp(Game.cores(), settled)
	_dialogue(-1.0)
	show()
	set_process(true)


func _ship_status() -> String:
	if Game.cores() == Game.regions.size():
		return "Beacon restored"
	if Game.cores() >= 4:
		return "Camp grid online"
	if powered:
		return "Reactor online"
	if settled:
		return "Mara is home"
	return "Emergency power"


func close() -> void:
	Game.mark_camp_seen()
	_close_record()
	pet_name.hide()
	if score:
		score.stop()
	hide()
	set_process(false)


func _dialogue(previous: float) -> void:
	var lines: Array = Vista.DIALOGUE.get(vista.moment, [])
	var index := floori(age / Vista.LINE_TIME)
	var talking := index < lines.size()
	speaker.visible = talking
	dialogue.visible = talking
	if talking:
		# Keep the score’s usual three-tap refrain out of the call and response.
		score.hush()
	if talking and previous < index * Vista.LINE_TIME:
		speaker.text = lines[index][0]
		dialogue.text = lines[index][1]
		if index == 1 and vista.moment == 7:
			score.reply()
	if vista.moment == 11:
		if previous < 0.8 and age >= 0.8:
			score.echo_song()
		for i in range(0, vista.crew.size(), 4):
			var cue := 0.85 + 0.22 * i
			if previous < cue and age >= cue:
				score.greet(vista.crew[(vista.leader + i) % vista.crew.size()].m.type)
	elif vista.moment == 15 and previous < 3.65 and age >= 3.65:
		score.echo_song()
	elif vista.moment in [5, 6]:
		for i in 3:
			var cue := 0.3 + Score.BEAT * i
			if previous < cue and age >= cue:
				score.tap(i)


func _process(dt: float) -> void:
	var previous := age
	age += dt
	if not observed and age >= (0.75 if settled else Vista.SIGNAL_START + SignalLight.REPLY_DELAY + 1.0):
		Game.mark_camp_seen()
		observed = true
	vista.age = age
	if vista.moment and previous <= Vista.LINE_TIME * 2:
		_dialogue(previous)
	if pet_name.visible:
		_place_greeting()
		if age - vista.greeting_at > 3.8:
			pet_name.hide()
	vista.queue_redraw()


func _kit_position(i: int) -> Vector2:
	return vista.kit_position(i)


func _target(at: Vector2) -> Dictionary:
	if record_panel != null:
		return {}
	for i in recovered_kit.size():
		var extent := Vector2(24, 19) if i == 0 else Vector2(13, 12)
		if Rect2(_kit_position(i) - extent * Vector2(0.5, 1.0), extent).has_point(at):
			var m := recovered_kit[i]
			return {"tip":"%s · %s" % [m.keepsake, m.name], "action":_show_record.bind(Game.save.route.find(m.region))}
	for i in vista.cores.size():
		var cls := vista.cores[i]
		if vista.socket(i).distance_to(at) < 7.0:
			for j in exhibits.size():
				if exhibits[j].type == cls:
					return {"tip":Game.type_name(cls) + " core", "action":_show_record.bind(j)}
	var pet := vista.companion_at(at)
	if pet >= 0:
		var tip := "" if pet_name.visible and vista.greeted == pet else "Greet " + String(vista.crew[pet].m.name)
		return {"tip":tip, "action":_greet.bind(pet)}
	if mission_button.visible and at.distance_to(Vista.RIDGE) < 17:
		return {"tip":mission_button.text, "action":set_out.emit}
	if Vista.GENERATOR.has_point(at):
		return {"tip":"Camp record", "action":_toggle_record}
	if Rect2(378, 161, 121, 72).has_point(at):
		return {"tip":"Field journal", "action":journal_requested.emit}
	if Vista.WRECK.has_point(at) and at.y > 112:
		return {"tip":"Survey map", "action":survey_requested.emit}
	if at.distance_to(Vista.FIRE) < 25 and route_button.visible:
		return {"tip":"Choose region", "action":survey_requested.emit}
	return {}


func _greet(i: int) -> void:
	var m: Dictionary = vista.crew[i].m
	vista.greet(i)
	score.greet(m.type)
	var memory := Game.companion_memory(m)
	pet_name.text = "%s  ·  Lv %d  ·  %s" % [m.name, m.level, Game.form_name(m.model, m.level)]
	if not memory.is_empty():
		pet_name.text += "\n" + memory
	pet_name.size.y = 20 if memory.is_empty() else 34
	_place_greeting()
	pet_name.show()


func _place_greeting() -> void:
	var at := vista.foot(vista.greeted)
	pet_name.position = Vector2(clampf(at.x - 99, 8, 434), at.y - 64 - pet_name.size.y)


func _gui_input(event: InputEvent) -> void:
	if event is InputEventMouseMotion:
		mouse_default_cursor_shape = Control.CURSOR_ARROW if _target(event.position).is_empty() else Control.CURSOR_POINTING_HAND
	elif event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT and event.pressed:
		accept_event()
		if record_panel:
			_close_record()
			return
		var target := _target(event.position)
		if not target.is_empty():
			target.action.call()


func _unhandled_key_input(event: InputEvent) -> void:
	if visible and event.is_action_pressed("ui_cancel"):
		get_viewport().set_input_as_handled()
		if record_panel:
			_close_record()
		else:
			survey_requested.emit()


func _get_tooltip(at: Vector2) -> String:
	return String(_target(at).get("tip", ""))


func _read_exhibits() -> void:
	exhibits.clear()
	recovered_kit.clear()
	for rid: String in Game.save.route:
		var region := Game.region(rid)
		var chapters: Array[Dictionary] = []
		for id: String in Game.mission_ids(rid):
			if Game.save.field_missions.has(id):
				var mission := Game.field_mission(id)
				chapters.append(mission)
				recovered_kit.append(mission)
		exhibits.append({"name":region.name, "type":region.type, "chapters":chapters, "core":Game.has_core(region.type)})
	record_page = maxi(0, exhibits.size() - 1)


func progress_text() -> String:
	return "%d / 16 missions   ·   %d / 8 cores" % [Game.save.field_missions.size(), Game.cores()]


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
	pet_name.hide()
	record_page = page
	record_button.text = "Close record"
	record_panel = UI.panel()
	record_panel.mouse_filter = Control.MOUSE_FILTER_STOP
	add_child(UI.place(record_panel, 154, 57, 332, 205))
	var outings := int(Game.save.get("scavenges", 0))
	var supplies := "%d field outing%s   ·   %d reactor cells in storage" % [outings, "" if outings == 1 else "s", Game.cells()]
	record_panel.add_child(UI.place(UI.label(supplies, 8, UI.CHARGE), 12, 164, 310, 16))
	record_panel.add_child(UI.place(UI.label(progress_text(), 8, UI.DIM), 12, 180, 310, 16))
	if exhibits.is_empty():
		record_panel.add_child(UI.place(UI.wrap_label("Choose your first region on the survey map. Each mission brings equipment home. Complete two missions here to power the ship with a core.", 294, 9), 12, 14, 294, 64))
		return
	var exhibit := exhibits[page]
	var color := Game.type_color(exhibit.type) if exhibit.type != "" else UI.WARN
	record_panel.add_child(UI.place(UI.label(exhibit.name, 12, color), 12, 8, 220, 19))
	for side: int in [-1, 1]:
		var button := UI.button("Prev" if side < 0 else "Next", _show_record.bind(page + side), 7)
		button.disabled = page + side < 0 or page + side >= exhibits.size()
		record_panel.add_child(UI.place(button, 244 if side < 0 else 284, 9, 36, 16))
	record_panel.add_child(UI.place(UI.label("Field missions   /   %d of 2" % exhibit.chapters.size(), 8, UI.DIM), 12, 32, 270, 13))
	for i in exhibit.chapters.size():
		var m: Dictionary = exhibit.chapters[i]
		record_panel.add_child(UI.place(UI.label("%02d   %s" % [m.chapter, m.name], 9), 12, 49 + i * 15, 299, 14))
	record_panel.add_child(UI.place(UI.label("Field equipment", 8, UI.DIM), 12, 91, 175, 13))
	for i in exhibit.chapters.size():
		var mission: Dictionary = exhibit.chapters[i]
		record_panel.add_child(UI.place(UI.label("%s   ·   %s" % [mission.keepsake, mission.name], 8), 12, 106 + i * 13, 310, 13))
	if exhibit.chapters.is_empty():
		record_panel.add_child(UI.place(UI.label("Awaiting a field recovery", 8, UI.FAINT), 12, 106, 240, 13))
	if exhibit.core:
		record_panel.add_child(UI.place(UI.label("%s core installed" % Game.type_name(exhibit.type), 9, color), 12, 139, 275, 17))
