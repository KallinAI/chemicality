extends Control
## The field guide: every species by element, where it lives, and its four forms. Species you
## haven't met show as silhouettes, with the stage to clear for their guaranteed discovery.

const UI = preload("res://scripts/ui.gd")

var main
var params := {}
var cls := ""
var viewing_model := ""


func _ready() -> void:
	cls = String(params.get("class", ""))
	if cls == "":
		cls = String(Game.type_order[0])
	_rebuild()


func _met_count(t: String) -> int:
	return Game.models_of_class(t).filter(func(id): return Game.has_met(String(id))).size()


func _rebuild() -> void:
	for c in get_children():
		remove_child(c)
		c.queue_free()
	add_child(UI.backdrop())

	# Top bar
	add_child(UI.place(UI.rect(UI.PANEL_DARK), 0, 0, 640, 20))
	add_child(UI.place(UI.label("FIELD GUIDE / RESIDENTS", 9, UI.TEXT), 8, 3, 240, 14))
	var hint := UI.label("Clear stages to meet creatures. Each region's final boss reveals its rare.", 7, UI.DIM)
	hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	add_child(UI.place(hint, 230, 5, 352, 12))
	add_child(UI.place(UI.button("Back", func(): main.goto("hub"), 8), 590, 2, 44, 16))

	# Left: element families, with how many of their species you've met
	add_child(UI.place(UI.panel(), 4, 24, 196, 332))
	add_child(UI.place(UI.label("01 / ELEMENT FAMILIES", 7, UI.ACCENT), 10, 28, 180, 10))
	for i in Game.type_order.size():
		var t: String = Game.type_order[i]
		var col := Game.type_color(t)
		var y := 42 + i * 39
		var b := UI.button("", _select.bind(t), 8)
		b.toggle_mode = true
		b.set_pressed_no_signal(t == cls)
		add_child(UI.place(b, 8, y, 188, 36))
		b.add_child(UI.place(UI.portrait(t, 28), 4, 4, 28, 28))
		b.add_child(UI.place(UI.label(Game.type_name(t), 9, col.lightened(0.2)), 38, 2, 100, 12))
		var total := Game.models_of_class(t).size()
		var met := UI.rich("{book}%d/%d" % [_met_count(t), total], 10, UI.TEXT if _met_count(t) > 0 else UI.FAINT, HORIZONTAL_ALIGNMENT_RIGHT)
		b.add_child(UI.place(met, 118, 2, 64, 14))
		var sub := "%d species  /  %d met" % [total, _met_count(t)] if Game.is_playable_type(t) else "no species yet"
		b.add_child(UI.place(UI.label(sub, 6, UI.GOOD if total > 0 and _met_count(t) == total else UI.DIM), 38, 17, 146, 9))

	# Right: species for the selected class
	add_child(UI.place(UI.panel(), 206, 24, 430, 332))
	var col := Game.type_color(cls)
	add_child(UI.place(UI.label("02 / CREATURE FIELD GUIDE  -  %s" % Game.type_name(cls).to_upper(), 7, UI.ACCENT), 212, 28, 300, 10))
	var have := UI.rich("{book} %d of %d met" % [_met_count(cls), Game.models_of_class(cls).size()], 8, col.lightened(0.2), HORIZONTAL_ALIGNMENT_RIGHT)
	add_child(UI.place(have, 460, 27, 170, 12))
	var t_def: Dictionary = Game.types[cls]
	add_child(UI.place(UI.wrap_label("%s class / %s Strong vs %s." % [t_def["name"], t_def["blurb"], ", ".join((t_def["strong"] as Array).map(func(x): return Game.type_name(x)))], 418, 7, UI.DIM), 212, 41, 418, 20))

	if not Game.is_playable_type(cls):
		var msg := UI.wrap_label("No %s creatures have turned up on the planet yet." % Game.type_name(cls), 380, 9, UI.TEXT)
		add_child(UI.place(msg, 230, 120, 380, 80))
	else:
		# Two species per row; scrolls when a class has more than four creatures.
		var ids := Game.models_of_class(cls)
		var scroll := ScrollContainer.new()
		scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
		add_child(UI.place(scroll, 212, 64, 424, 276))
		var list := Control.new()
		list.custom_minimum_size = Vector2(418, ceili(ids.size() / 2.0) * 138)
		scroll.add_child(list)
		for i in ids.size():
			_species(list, String(ids[i]), (i % 2) * 212, (i / 2) * 138)

	if viewing_model != "":
		_field_guide()


func _species(parent: Control, id: String, x: float, y: float) -> void:
	var md: Dictionary = Game.model(id)
	var col := Game.type_color(cls)
	var rc := Game.rarity_color(String(md["rarity"]))
	var met := Game.has_met(id)
	var card := UI.panel()
	card.add_theme_stylebox_override("panel", UI.sb(Color("#12222a"), rc.darkened(0.25) if met else UI.BORDER))
	parent.add_child(UI.place(card, x, y, 206, 132))
	# Element tile, periodic-table style. Species you haven't met are silhouettes.
	var portrait := UI.portrait(id, 34)
	if not met:
		portrait.modulate = Color(0.04, 0.07, 0.09)
	parent.add_child(UI.place(portrait, x + 6, y + 6, 34, 34))
	parent.add_child(UI.place(UI.rect(UI.PANEL_DARK), x + 26, y + 28, 16, 12))
	var sym := UI.label(id if met else "?", 7, col.lightened(0.35))
	sym.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	parent.add_child(UI.place(sym, x + 26, y + 28, 16, 12))
	parent.add_child(UI.place(UI.label(String(md["name"]) if met else "???", 10, UI.TEXT if met else UI.FAINT), x + 46, y + 5, 100, 14))
	var rl := UI.label(String(md["rarity"]).to_upper(), 6, rc)
	parent.add_child(UI.place(rl, x + 46, y + 20, 60, 9))
	if met:
		var forms := UI.button("EVOLUTIONS", _view_forms.bind(id), 6)
		forms.tooltip_text = "View all four forms and their attack movements."
		parent.add_child(UI.place(forms, x + 140, y + 22, 60, 14))
		var owned := Game.owned_count(id)
		var ol := UI.label("with you: %d" % owned if owned > 0 else "met, not kept", 6, UI.DIM)
		ol.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
		parent.add_child(UI.place(ol, x + 120, y + 7, 80, 9))
		parent.add_child(UI.place(UI.wrap_label(String(md["desc"]), 192, 7, UI.DIM), x + 8, y + 44, 192, 30))
		parent.add_child(UI.place(UI.rich(Game.creature_summary(md), 7, UI.TEXT), x + 8, y + 78, 192, 10))
		parent.add_child(UI.place(UI.label(Game.creature_traits(md), 6, UI.DIM), x + 8, y + 89, 192, 9))
	else:
		parent.add_child(UI.place(UI.wrap_label("Not met yet.", 192, 7, UI.FAINT), x + 8, y + 44, 192, 30))
	var sources := Game.discovery_stages(id)
	var places: Array = sources.map(func(st): return String(st["name"]))
	var where := UI.rich("{leaf} %s%s" % ["Clear " if Game.owned_count(id) == 0 else "Found after ", " / ".join(places) if not places.is_empty() else "no stage assigned"], 7, col.lightened(0.2) if met else UI.DIM)
	where.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	where.tooltip_text = "Clear this stage to meet the creature. If you let it go, replay the stage to meet it again."
	parent.add_child(UI.place(where, x + 8, y + 104, 192, 24))


func _select(t: String) -> void:
	cls = t
	call_deferred("_rebuild")


func _view_forms(id: String) -> void:
	viewing_model = id
	call_deferred("_rebuild")


func _close_forms() -> void:
	viewing_model = ""
	call_deferred("_rebuild")


func _field_guide() -> void:
	var cd := Game.model(viewing_model)
	var col := Game.type_color(String(cd["class"]))
	var shade := UI.rect(Color(0, 0, 0, 0.82))
	shade.mouse_filter = Control.MOUSE_FILTER_STOP
	add_child(UI.place(shade, 0, 0, 640, 360))
	add_child(UI.place(UI.panel(), 40, 42, 560, 276))
	add_child(UI.place(UI.label("%s / EVOLUTION FIELD GUIDE" % String(cd["name"]).to_upper(), 10, col.lightened(0.25)), 54, 50, 480, 16))
	add_child(UI.place(UI.button("Close", _close_forms, 7), 548, 50, 40, 18))
	add_child(UI.place(UI.label("Four forms: levels 1, 25, 50 and 75. Your companion keeps its name, experience and upgrade paths.", 7, UI.DIM), 54, 72, 530, 12))
	for i in 4:
		var form: Dictionary = cd["evolutions"][i]
		var x := 52 + i * 135
		add_child(UI.place(UI.rect(UI.PANEL_DARK), x, 94, 126, 156))
		add_child(UI.place(UI.label("LEVEL %d" % int(form["level"]), 7, col.lightened(0.3)), x + 8, 100, 90, 12))
		var portrait := UI.portrait(viewing_model, 104, int(form["level"]))
		portrait.demo_attack = true
		add_child(UI.place(portrait, x + 11, 111, 104, 104))
		var name_label := UI.wrap_label(String(form["name"]), 118, 8, UI.TEXT)
		name_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		add_child(UI.place(name_label, x + 4, 214, 118, 24))
		add_child(UI.place(UI.label("FORM %d / 4" % (i + 1), 6, UI.FAINT), x + 39, 238, 76, 10))
	var active: Dictionary = cd["active"]
	add_child(UI.place(UI.label("SIGNATURE ABILITY / %s" % String(active["name"]).to_upper(), 8, UI.ACCENT), 54, 262, 530, 12))
	add_child(UI.place(UI.wrap_label(String(active["desc"]), 530, 7, UI.DIM), 54, 281, 530, 27))
