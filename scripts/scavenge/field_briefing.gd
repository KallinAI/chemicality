extends Control
## Terrain and team selection can change independently. Set Out waits for both.
signal launch
signal ready_to_launch
signal back
signal retry
signal change_region(region: String)
signal team_changed
const UI = preload("res://scripts/ui.gd")
const Sim = preload("res://scripts/scavenge/sim.gd")

var solo := false
var region: String
var rule: Dictionary
var rescue_mission := false
var touchdown := false
var mission: Dictionary = {}
var selected_id := -1
var companions := OptionButton.new()
var support_id := -1
var supports: OptionButton
var support_portrait: Control
var support_progress: Label
var support_hint: Label
var lead_role: Label
var support_role: Label
var portrait: Control
var attack_name: Label
var attack_key: Label
var attack_hint: Label
var skill_hint: Label
var class_nameplate: Label
var deploy: Button
var field_status: Label
var field_ready := false
var companion_ready := false
var unavailable := ""
var retry_button: Button
var mission_brief: Control


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_STOP
	retry_button = UI.button("Retry", retry.emit, 9)
	retry_button.hide()
	if solo:
		# The crossing has its own squad and shop. Only the preparation signals are shared.
		deploy = Button.new()
		field_status = Label.new()
		for item in [companions, retry_button, deploy, field_status]:
			add_child(item)
		set_companion_ready(true)
		return
	for member: Dictionary in Game.save.get("machines", []):
		companions.add_item("%s  ·  %s" % [member.name, Game.model_name(member.model)], member.id)
		if selected_id == int(member.id):
			companions.select(companions.item_count - 1)
	if touchdown:
		_flight_deck()
		return
	add_child(UI.place(UI.rect(Color("#060c14cc")), 0, 0, 640, 360))
	add_child(UI.place(UI.panel(), 59, 22, 522, 316))
	var title := String(mission.get("name", "Scavenge"))
	if mission.has("expedition"):
		var trip: Dictionary = Game.expeditions[mission.expedition.tier]
		title = "%02d  /  %s" % [int(mission.expedition.tier) + 1, trip.name]
	elif mission.has("chapter"):
		title = "%02d  /  %s" % [mission.chapter, title]
	add_child(UI.place(UI.label(title, 12 if not mission.is_empty() else 17, UI.TEXT), 77, 33, 226, 27))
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
	lead_role = UI.label("", 9, UI.ACCENT)
	add_child(UI.place(lead_role, 141, 77, 126, 17))
	class_nameplate = UI.label("", 8, UI.TEXT)
	add_child(UI.place(class_nameplate, 141, 98, 126, 15))
	_picker(companions, 134, "Your lead attacks nearby enemies automatically. Left-click fires your pistol and directs its special.")
	companions.item_selected.connect(_show_partner)
	UI.rule(self, 77, 164, 190, UI.BORDER)
	support_role = UI.label("", 9, UI.ACCENT)
	add_child(UI.place(support_role, 141, 175, 126, 17))
	support_progress = UI.label("", 8, UI.TEXT)
	add_child(UI.place(support_progress, 141, 196, 126, 15))
	supports = OptionButton.new()
	_picker(supports, 232, "Support attacks nearby threats automatically. Both companions earn XP.")
	supports.item_selected.connect(_show_support)
	attack_key = special_key()
	add_child(UI.place(attack_key, 289, 71, 45, 13))
	add_child(UI.place(UI.label("Arc Pistol + lead special   ·   Hold to repeat", 9, UI.TEXT), 340, 70, 223, 15))
	attack_name = UI.label("", 16, UI.TEXT)
	add_child(UI.place(attack_name, 288, 86, 275, 24))
	attack_hint = UI.wrap_label("", 274, 9, UI.TEXT)
	add_child(UI.place(attack_hint, 289, 111, 274, 31))
	skill_hint = UI.label("", 8, UI.TEXT)
	add_child(UI.place(skill_hint, 289, 140, 274, 15))
	support_hint = UI.label("", 8, UI.GOOD)
	add_child(UI.place(support_hint, 289, 156, 274, 15))
	_show_partner(companions.selected)
	UI.rule(self, 289, 174, 274, UI.BORDER)
	if mission.is_empty():
		var brief := "Bring reactor cells back to the wreck. Stand beside a wild creature to earn its trust, then hold the beacon to get you both home."
		add_child(UI.place(UI.wrap_label(brief, 265, 8, UI.TEXT), 289, 186, 265, 40))
	else:
		add_child(UI.place(UI.wrap_label(mission.purpose, 265, 9, Color("#a9f1da")), 289, 180, 265, 26))
		add_child(UI.place(UI.wrap_label(mission.order, 265, 8, UI.TEXT), 289, 209, 265, 24))
	if not rule.is_empty():
		add_child(UI.place(UI.wrap_label("%s  ·  %s" % [rule["name"], rule["tip"]], 265, 7, UI.WARN), 289, 236, 265, 16))
	UI.rule(self, 77, 268, 486, UI.BORDER)
	add_child(UI.place(UI.label("Aim and left-click to fire both. Your pistol cools automatically.", 8, UI.TEXT), 77, 275, 266, 17))
	add_child(UI.place(UI.button("Back", back.emit, 9), 77, 302, 82, 23))
	var controls := "WASD move   ·   Space dash   ·   Right-click focus   ·   Esc pause"
	add_child(UI.place(UI.label(controls, 8, UI.DIM), 172, 305, 264, 18))
	field_status = UI.label("Preparing field…", 8, UI.DIM)
	add_child(UI.place(field_status, 289, 253, 274, 14))
	add_child(UI.place(retry_button, 442, 301, 121, 25))
	deploy = UI.primary(UI.button("SET OUT", launch.emit, 10))
	add_child(UI.place(deploy, 442, 301, 121, 25))
	_set_state()


func crossing(run) -> void:
	# Keep loading and retry feedback, but lock the selected pair mid-run.
	companions.disabled = true
	supports.disabled = true
	for child in get_children():
		if child is Button and child.text == "Back":
			child.text = "Turn back"
			child.disabled = true
			ready_to_launch.connect(func(): child.disabled = false)
	for child in get_children():
		if child is Label and child.text == mission.purpose:
			child.text = "Sector %d / 5   ·   %s" % [run.sector + 1, mission.name]
		elif child is Label and child.text == mission.order:
			child.text = mission.arrival
	if not OS.has_feature("web"):
		var cover := UI.rect(Color("#09141bfa"))
		cover.mouse_filter = MOUSE_FILTER_STOP
		add_child(UI.place(cover, 0, 0, 640, 360))
		add_child(UI.place(UI.label("SECTOR %d / 5      ·      %s" % [run.sector + 1, run.info.name], 10, UI.ACCENT), 96, 119, 440, 17))
		add_child(UI.place(UI.label(mission.name, 21, UI.TEXT), 96, 147, 448, 31))
		add_child(UI.place(UI.wrap_label(mission.arrival, 448, 11, UI.DIM), 96, 194, 448, 60))
		move_child(field_status, -1)
		move_child(retry_button, -1)


func _flight_deck() -> void:
	var sky := TextureRect.new()
	sky.texture = preload("res://assets/art/scavenge/night-sky-v1.png")
	sky.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	sky.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	add_child(UI.place(sky, 0, 0, 640, 360))
	add_child(UI.place(UI.rect(Color("#05122175")), 0, 0, 640, 360))
	var ship := TextureRect.new()
	ship.texture = preload("res://assets/art/expedition/survey-ship-v1.png")
	ship.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	ship.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	ship.texture_filter = TEXTURE_FILTER_LINEAR
	ship.pivot_offset = Vector2(90, 61)
	ship.rotation = -0.12
	ship.modulate = Color("#ffd7be")
	add_child(UI.place(ship, 413, 103, 181, 121))
	UI.rule(self, 58, 74, 524, UI.WARN)
	add_child(UI.place(UI.label("SURVEY FLIGHT   08      /      TERRAIN ALERT", 9, UI.WARN), 58, 48, 520, 19))
	add_child(UI.place(UI.label("Going down", 34, UI.TEXT), 55, 89, 524, 56))
	add_child(UI.place(UI.wrap_label("MARA   /   I can’t see a ship down there. Pull up! The wind’s pushing us into the ridge!", 350, 12, UI.TEXT), 58, 157, 350, 70))
	field_status = UI.label("", 8, UI.DIM)
	add_child(UI.place(field_status, 58, 239, 400, 16))
	add_child(UI.place(UI.label("After landing, left-click for pistol + lead special.", 8, UI.TEXT), 58, 264, 245, 18))
	add_child(UI.place(UI.label("WASD move   /   Hold left click to repeat   /   Esc pause", 8, UI.DIM), 58, 281, 245, 18))
	deploy = UI.primary(UI.button("", launch.emit, 10))
	add_child(UI.place(deploy, 437, 266, 145, 29))
	UI.rule(self, 58, 313, 524, UI.BORDER)
	add_child(UI.place(retry_button, 437, 266, 145, 29))
	companions.hide()
	add_child(companions)
	_set_state()


static func special_key() -> Label:
	var key := UI.label("LEFT CLICK", 7, UI.BG)
	key.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	key.add_theme_stylebox_override("normal", UI.sb(Color.WHITE, Color.WHITE, 0))
	return key


func _picker(picker: OptionButton, y: int, hint: String) -> void:
	picker.add_theme_font_size_override("font_size", 9)
	picker.fit_to_longest_item = false
	picker.tooltip_text = hint
	add_child(UI.place(picker, 77, y, 190, 23))


func _portrait(member: Dictionary, y: int) -> Control:
	var art := UI.portrait(member.model, 60, int(member.level))
	art.set("demo_attack", true)
	art.mouse_filter = Control.MOUSE_FILTER_PASS
	art.tooltip_text = Game.companion_memory(member)
	add_child(UI.place(art, 77, y, 60, 60))
	return art


func _show_partner(index: int) -> void:
	if index < 0:
		return
	var partner := Game.machine_by_id(companions.get_item_id(index))
	# Promoting the current support swaps the two roles in one choice.
	if partner.id == support_id:
		support_id = selected_id
	selected_id = partner.id
	var accent := Game.type_color(partner.type).lightened(0.25)
	var attack := Sim.field_attack(Game.scavenge, partner.type)
	var skill := Sim.field_skill(partner.type)
	lead_role.text = "LEAD  ·  " + Game.type_name(partner.type).to_upper()
	lead_role.add_theme_color_override("font_color", accent)
	class_nameplate.text = "LV %d   ·   %s" % [partner.level, Game.xp_progress(partner)]
	attack_name.text = attack.name
	attack_key.modulate = accent
	attack_name.add_theme_color_override("font_color", accent)
	attack_hint.text = attack.tip
	if mission.has("expedition"):
		var entry: Dictionary = Game.bonds.roster[Game.default_model(partner.type)]
		attack_hint.text = "%s   ·   %s" % [entry.hint, entry.lead]
	skill_hint.text = "%s   ·   AUTO     %s" % [skill, Sim.FIELD_SKILLS[skill]]
	skill_hint.add_theme_color_override("font_color", accent)
	if portrait != null:
		portrait.queue_free()
	portrait = _portrait(partner, 70)
	supports.clear()
	supports.add_item("No support  ·  Go solo")
	for member: Dictionary in Game.save.machines:
		if member.id != selected_id:
			supports.add_item("%s  ·  %s" % [member.name, Game.model_name(member.model)], member.id)
			if member.id == support_id:
				supports.select(supports.item_count - 1)
	_show_support(supports.selected)


func _show_support(index: int) -> void:
	support_id = supports.get_item_id(index) if index > 0 else -1
	var member := Game.machine_by_id(support_id)
	if support_portrait != null:
		support_portrait.queue_free()
	if member.is_empty():
		support_role.text = "SUPPORT"
		support_role.add_theme_color_override("font_color", UI.DIM)
		support_progress.text = "Choose a second fighter"
		support_hint.text = "Add support for automatic attacks and shared XP."
		var plus := UI.button("+", supports.show_popup, 20)
		plus.tooltip_text = supports.tooltip_text
		support_portrait = UI.place(plus, 85, 176, 44, 44)
		add_child(support_portrait)
	else:
		support_role.text = "SUPPORT  ·  " + Game.type_name(member.type).to_upper()
		support_role.add_theme_color_override("font_color", Game.type_color(member.type).lightened(0.25))
		support_progress.text = "LV %d   ·   %s" % [member.level, Game.xp_progress(member)]
		support_hint.text = "Support attacks automatically. Both earn XP per enemy."
		if mission.has("expedition"):
			support_hint.text = "Shoot their diamond mark for %s" % preload("res://scripts/scavenge/teamwork.gd").EFFECTS[member.type]
		support_portrait = _portrait(member, 168)
	team_changed.emit()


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
	copy.add_child(UI.wrap_label("Left-click fires the Arc Pistol and directs your lead’s special at enemies or marked equipment. Hold to repeat. Your pistol cools automatically. Both companions attack on their own and earn XP. Your lead guides you, calms wild creatures and repairs equipment within 6 m when clear.", 444, 9, Color("#84e6cb")))
	if not rule.is_empty():
		copy.add_child(UI.wrap_label("%s · %s" % [rule["name"], rule["tip"]], 444, 9, UI.WARN))
	mission_brief.add_child(UI.place(UI.label("Bring everyone home.", 8, UI.DIM), 88, 278, 300, 20))
	mission_brief.add_child(UI.place(UI.button("Back to team", _close_mission_brief, 9), 434, 275, 118, 23))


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
	_set_state()


func set_companion_ready(ready: bool, missing := "") -> void:
	companion_ready = ready
	unavailable = missing
	_set_state()


func _set_state() -> void:
	deploy.disabled = not (field_ready and companion_ready)
	deploy.visible = unavailable.is_empty()
	retry_button.visible = not unavailable.is_empty()
	field_status.visible = deploy.disabled
	if not unavailable.is_empty():
		field_status.text = "%s unavailable. Retry or choose another." % unavailable if not touchdown else "Companion unavailable. Please retry."
	elif field_ready and not companion_ready:
		field_status.text = "Waiting for companions…" if support_id >= 0 else "Waiting for companion…"
	if touchdown:
		deploy.text = "DESCENDING…" if deploy.disabled else "TAKE CONTROLS"
	else:
		deploy.text = "PREPARING…" if deploy.disabled else "SET OUT"
	if not deploy.disabled:
		ready_to_launch.emit()
