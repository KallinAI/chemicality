extends Control
## Wreck Camp and the survey map. Route order sets the story, never the terrain.

const UI = preload("res://scripts/ui.gd")
const Visuals = preload("res://scripts/visuals.gd")
const RidgeCamp = preload("res://scripts/screens/ridge_camp.gd")
const CompanionReveal = preload("res://scripts/screens/companion_reveal.gd")
const Departure = preload("res://scripts/presentation/beacon_departure.gd")

var main
var params := {}
var camp: RidgeCamp
var survey := Control.new()
var details := Control.new()
var focus_region := ""
var region_buttons := {}
var find_name: LineEdit
var find_keep: Button
var find_release: Button
var find_decided := false
var finale: Control


func _ready() -> void:
	add_child(UI.backdrop())
	add_child(UI.place(survey, 0, 0, 640, 360))
	_survey_map()
	camp = RidgeCamp.new()
	add_child(UI.place(camp, 0, 0, 640, 360))
	camp.survey_requested.connect(_show_camp.bind(false))
	camp.train_requested.connect(func(): main.goto("training"))
	camp.journal_requested.connect(func(): main.goto("journal"))
	camp.guide_requested.connect(func(): main.goto("guide"))
	camp.menu_requested.connect(func(): main.goto("title"))
	camp.scavenge_requested.connect(_supply.bind(Game.scavenge_region()))
	camp.set_out.connect(_launch.bind(Game.pending_field_id()))
	if not Game.pending_find().is_empty():
		_find_dialog()
	elif Game.save.get("departure_pending", false):
		finale = Departure.new()
		add_child(UI.place(finale, 0, 0, 640, 360))
		survey.hide()
		finale.tree_exited.connect(_departed, CONNECT_ONE_SHOT)
	else:
		_show_camp(params.get("show_camp", true))


func _departed() -> void:
	if not is_inside_tree():
		return
	Game.save.erase("departure_pending")
	Game.save_game()
	_show_camp(true)


func _show_camp(on: bool) -> void:
	survey.visible = not on
	if on:
		camp.open(int(params.get("camp_chapter", 0)))
		params.erase("camp_chapter")
	else:
		camp.close()


func _survey_map() -> void:
	survey.add_child(UI.place(UI.rect(UI.PANEL_DARK), 0, 0, 640, 34))
	survey.add_child(UI.place(UI.label("PLANETARY SURVEY", 13, UI.TEXT), 14, 6, 184, 22))
	var status := "%d / 8 EXPEDITIONS COMPLETE" % Game.cores()
	survey.add_child(UI.place(UI.label(status, 9, UI.ACCENT), 207, 7, 218, 20))
	survey.add_child(UI.place(UI.button("Train", func(): main.goto("training"), 8), 436, 7, 76, 20))
	survey.add_child(UI.place(UI.button("Wreck Camp", _show_camp.bind(true), 9), 520, 7, 107, 20))
	survey.add_child(UI.place(UI.panel(), 10, 43, 350, 307))
	var globe := TextureRect.new()
	globe.texture = Visuals.texture("biomes-v3.png")
	globe.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	globe.mouse_filter = Control.MOUSE_FILTER_IGNORE
	globe.material = ShaderMaterial.new()
	globe.material.shader = preload("res://assets/art/planet.gdshader")
	survey.add_child(UI.place(globe, 61, 72, 248, 248))
	var ship := TextureRect.new()
	ship.texture = Visuals.texture("expedition/survey-ship-v1.png")
	ship.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	ship.mouse_filter = Control.MOUSE_FILTER_IGNORE
	survey.add_child(UI.place(ship, 143, 168, 84, 57))
	var active := Game.current_region()
	for i in Game.regions.size():
		var reg: Dictionary = Game.regions[i]
		var locked: bool = active != "" and active != reg.id and not Game.region_complete(reg.id)
		var pos := Vector2(185, 196) + Vector2.from_angle(-PI / 2 + TAU * i / 8.0) * Vector2(112, 118)
		var b := UI.button(reg.name, _select_region.bind(reg.id), 8)
		b.tooltip_text = "Extract from your active region first." if locked else Game.type_name(reg.type)
		b.disabled = locked
		b.toggle_mode = true
		var color := Game.type_color(reg.type)
		b.add_theme_color_override("font_color", color.lightened(0.36))
		if Game.has_core(reg.type):
			b.text = b.text + "  ·  Core"
		survey.add_child(UI.place(b, pos.x - 56, pos.y - 12, 112, 24))
		region_buttons[reg.id] = b
	survey.add_child(UI.place(UI.panel(), 369, 43, 261, 307))
	survey.add_child(UI.place(details, 382, 55, 235, 282))
	var target := active
	if target == "":
		for reg: Dictionary in Game.regions:
			if not Game.region_complete(reg.id):
				target = reg.id
				break
	_select_region(target if target != "" else Game.scavenge_region())


func _select_region(rid: String) -> void:
	focus_region = rid
	for key in region_buttons:
		region_buttons[key].set_pressed_no_signal(key == rid)
	for child in details.get_children():
		details.remove_child(child)
		child.queue_free()
	var reg := Game.region(rid)
	var col := Game.type_color(reg.type).lightened(0.25)
	var visited: bool = Game.save.route.has(rid)
	var tier := Game.region_tier(rid)
	var trip: Dictionary = Game.expeditions[tier]
	var state := "CORE INSTALLED" if Game.has_core(reg.type) else ("IN PROGRESS" if visited else "CHOOSE A REGION")
	details.add_child(UI.place(UI.label(state, 8, UI.ACCENT), 0, 0, 235, 12))
	details.add_child(UI.place(UI.label(reg.name, 16, col), 0, 16, 235, 22))
	details.add_child(UI.place(UI.label("EXPEDITION %02d   /   %s" % [tier + 1, Game.type_name(reg.type)], 8, UI.DIM), 0, 43, 235, 14))
	UI.rule(details, 0, 62, 235, col)
	details.add_child(UI.place(UI.label(trip.name, 14, UI.TEXT), 0, 69, 235, 21))
	details.add_child(UI.place(UI.wrap_label(trip.goal, 232, 9, UI.TEXT), 0, 94, 232, 40))
	var reward := "Core  +  " + Game.model_name(trip.recruit) if trip.recruit != "" and Game.owned_count(trip.recruit) == 0 else "5 sectors   /   4 bond pads"
	var sheltered := Game.route_record(rid, "shelter")
	var risk := Game.route_record(rid, "risk")
	if not sheltered.is_empty() or not risk.is_empty():
		reward = "Best    Shelter  %s    /    Risk  %s" % [
			Game.Expedition.clock(sheltered.seconds) if not sheltered.is_empty() else "—",
			Game.Expedition.clock(risk.seconds) if not risk.is_empty() else "—"]
	var earned: bool = sheltered.get("challenge", false) or risk.get("challenge", false)
	var challenge := "%s   %s" % [trip.challenge.label, "DONE" if earned else "+60"]
	details.add_child(UI.place(UI.label(reward, 9, UI.GOOD), 0, 132, 235, 15))
	details.add_child(UI.place(UI.label(challenge, 8, UI.GOOD if earned else UI.ACCENT), 0, 148, 235, 15))
	if visited:
		var button := UI.button("REPLAY EXPEDITION" if Game.region_complete(rid) else "SET OUT", _launch.bind(Game.mission_ids(rid)[0]), 10)
		details.add_child(UI.place(UI.primary(button, col), 0, 174, 235, 28))
	else:
		details.add_child(UI.place(UI.wrap_label(trip.rule, 232, 8, UI.DIM), 0, 173, 232, 34))
	if not visited:
		details.add_child(UI.place(UI.primary(UI.button("CHOOSE " + reg.name.to_upper(), _choose.bind(rid), 9), col), 0, 211, 235, 28))
	else:
		details.add_child(UI.place(UI.button("Supply trip  ·  " + reg.name, _supply.bind(rid), 9), 0, 211, 235, 28))
	var guide := UI.button("Companions   /   %d of 8 met" % Game.guide_met_count(Game.bonds.roster.keys()), func(): main.goto("guide", {"class":reg.type}), 8)
	details.add_child(UI.place(guide, 0, 250, 235, 24))


func _choose(rid: String) -> void:
	if Game.choose_region(rid):
		_launch(Game.pending_field_id())


func _launch(id: String) -> void:
	var chapter := Game.field_mission(id)
	if not chapter.is_empty():
		main.goto("scavenge", {"field_mission": id, "region": chapter.region, "expedition": true})


func _supply(rid: String) -> void:
	if Game.scavenge_regions().has(rid):
		main.goto("scavenge", {"region":rid})


func _find_dialog() -> void:
	var find := Game.pending_find()
	var id := String(find["model"])
	var md := Game.model(id)
	var col := Game.type_color(String(md["class"]))
	var rarity := String(md["rarity"])
	var home := String(Game.region(String(find["region"])).get("name", "the wilds"))
	var layer := Control.new()
	layer.mouse_filter = Control.MOUSE_FILTER_STOP
	add_child(UI.place(layer, 0, 0, 640, 360))
	layer.add_child(UI.place(UI.rect(Color(0.024, 0.043, 0.067, 0.85)), 0, 0, 640, 360))
	var p := UI.panel()
	p.add_theme_stylebox_override("panel", UI.sb(Color("#14232d"), col.darkened(0.25)))
	layer.add_child(UI.place(p, 80, 48, 480, 264))
	layer.add_child(UI.place(UI.label(home.to_upper(), 8, col.lightened(0.32)), 96, 60, 448, 12))
	var origin := "It followed you back to camp. Choose it before setting out to fight by your side."
	layer.add_child(UI.place(UI.label(origin, 8, UI.DIM), 96, 77, 448, 12))
	UI.rule(layer, 96, 94, 448, Color(col, 0.48))

	var encounter := CompanionReveal.new()
	encounter.model = id
	layer.add_child(UI.place(encounter, 96, 105, 180, 155))
	var title := UI.label(String(md["name"]), 19, col.lightened(0.45))
	layer.add_child(UI.place(title, 292, 106, 251, 26))
	var detail := "%s  /  %s%s" % [Game.element_symbol(id), rarity.capitalize(), "  /  New species" if bool(find.get("new", false)) else ""]
	layer.add_child(UI.place(UI.label(detail, 9, Game.rarity_color(rarity)), 293, 138, 250, 12))
	var description := UI.wrap_label(String(md["desc"]), 252, 9, UI.TEXT)
	layer.add_child(UI.place(description, 292, 161, 252, 52))
	layer.add_child(UI.place(UI.rich(Game.creature_summary(md), 8, UI.DIM), 292, 212, 252, 16))
	layer.add_child(UI.place(UI.label("Name your companion", 8, UI.DIM), 292, 230, 252, 10))
	find_name = LineEdit.new()
	find_name.text = Game.random_names(1)[0]
	find_name.max_length = 16
	find_name.select_all_on_focus = true
	find_name.add_theme_font_size_override("font_size", 10)
	layer.add_child(UI.place(find_name, 292, 242, 252, 20))
	find_name.text_submitted.connect(func(_t): _keep_find())
	find_name.call_deferred("grab_focus")
	find_release = UI.button("Let it go", _release_find, 8)
	find_release.tooltip_text = "Meet this companion again on a supply trip."
	layer.add_child(UI.place(find_release, 96, 275, 100, 22))
	find_keep = UI.primary(UI.button("BRING ALONG", _keep_find, 9), col)
	layer.add_child(UI.place(find_keep, 410, 274, 134, 24))
	title.modulate.a = 0.22
	var reveal := create_tween()
	reveal.tween_property(title, "modulate:a", 1.0, 0.45).set_delay(0.23).set_trans(Tween.TRANS_SINE)


func _keep_find() -> void:
	if find_decided:
		return
	find_decided = true
	var n := find_name.text.strip_edges()
	_leave_find(Game.befriend(n if n != "" else Game.random_names(1)[0]))


func _release_find() -> void:
	if find_decided:
		return
	find_decided = true
	Game.let_go()
	_leave_find({})


func _leave_find(_joined: Dictionary) -> void:
	main.goto("hub", {"show_camp": true, "camp_chapter": params.get("camp_chapter", 0)})
