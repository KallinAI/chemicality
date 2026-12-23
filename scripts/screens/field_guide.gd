extends Control
## One page per combat pairing, with the two role-specific expedition upgrades.
const Evolution = preload("res://scripts/evolution.gd")
const UI = preload("res://scripts/ui.gd")

var main
var params := {}
var cls := ""
var viewing_model := ""


func _ready() -> void:
	cls = String(params.get("class", "alkali"))
	_rebuild()


func _choose(key: String) -> void:
	cls = key
	_rebuild.call_deferred()


func _rebuild() -> void:
	for child in get_children():
		remove_child(child)
		child.queue_free()
	add_child(UI.backdrop())
	add_child(UI.place(UI.rect(UI.PANEL_DARK), 0, 0, 640, 34))
	add_child(UI.place(UI.label("FIELD GUIDE    /    COMPANIONS", 12, UI.TEXT), 16, 6, 320, 21))
	var ids: Array = Game.bonds.roster.keys()
	add_child(UI.place(UI.label("%d / 8 MET" % Game.guide_met_count(ids), 9, UI.ACCENT), 438, 8, 84, 17))
	add_child(UI.place(UI.button("Wreck Camp", func(): main.goto("hub"), 8), 522, 7, 106, 20))
	for i in ids.size():
		var id: String = ids[i]
		var key: String = Game.model(id)["class"]
		var tint := Game.type_color(key).lightened(0.33)
		var b := UI.button("", _choose.bind(key), 10)
		b.toggle_mode = true
		b.set_pressed_no_signal(key == cls)
		add_child(UI.place(b, 12, 43 + i * 38, 184, 35))
		var icon := UI.portrait(id, 32)
		icon.mouse_filter = Control.MOUSE_FILTER_IGNORE
		b.add_child(UI.place(icon, 4, 1, 32, 32))
		b.add_child(UI.place(UI.label(Game.model_name(id), 10, tint), 43, 3, 132, 15))
		var state := "At camp" if Game.owned_count(id) else ("Supply trip" if id in Game.unlocked_models() else "Expedition %02d" % (i-2))
		b.add_child(UI.place(UI.label(state, 8, UI.DIM), 43, 18, 132, 13))
	var current := Game.default_model(cls)
	var model := Game.model(current)
	var entry: Dictionary = Game.bonds.roster[current]
	var accent := Game.type_color(cls).lightened(0.35)
	add_child(UI.place(UI.panel(), 205, 43, 423, 301))
	var portrait := UI.portrait(current, 106)
	portrait.demo_attack = true
	add_child(UI.place(portrait, 216, 53, 106, 106))
	add_child(UI.place(UI.label(Game.model_name(current), 19, accent), 336, 55, 278, 26))
	add_child(UI.place(UI.label(Game.creature_summary(model), 11, UI.TEXT), 336, 85, 272, 18))
	add_child(UI.place(UI.wrap_label(entry.hint, 272, 9, UI.DIM), 336, 107, 272, 31))
	add_child(UI.place(UI.button("View all four forms", _view_forms.bind(current), 8), 336, 141, 151, 21))
	UI.rule(self, 222, 177, 389, accent)
	for i in 2:
		var perk: String = entry.lead if i == 0 else entry.support
		var y := 190 + i * 72
		add_child(UI.place(UI.label("LEAD" if i == 0 else "SUPPORT", 8, accent), 224, y, 72, 17))
		add_child(UI.place(UI.label(perk, 12, UI.TEXT), 305, y, 300, 17))
		add_child(UI.place(UI.wrap_label(Game.bonds.perks[perk], 300, 9, UI.DIM), 305, y + 20, 300, 46))
	if viewing_model != "":
		_field_guide()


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
	var forms := Evolution.forms(cd)
	var evolves := forms.size() > 1
	var title := "EVOLUTION FIELD GUIDE" if evolves else "CREATURE PROFILE"
	add_child(UI.place(UI.label("%s / %s" % [String(cd["name"]).to_upper(), title], 10, col.lightened(0.25)), 54, 50, 480, 16))
	add_child(UI.place(UI.button("Close", _close_forms, 7), 548, 50, 40, 18))
	var progression := "Four forms at levels 1, 5, 12 and 20." if evolves else "Single form. Gains strength with each level."
	add_child(UI.place(UI.label(progression, 7, UI.DIM), 54, 72, 530, 12))
	for i in forms.size():
		var form: Dictionary = forms[i]
		var x := 52 + i * 135 if evolves else 257
		add_child(UI.place(UI.rect(UI.PANEL_DARK), x, 94, 126, 156))
		if evolves:
			add_child(UI.place(UI.label("LEVEL %d" % int(form["level"]), 7, col.lightened(0.3)), x + 8, 100, 90, 12))
		var portrait := UI.portrait(viewing_model, 104, int(form["level"]))
		portrait.demo_attack = true
		add_child(UI.place(portrait, x + 11, 111, 104, 104))
		var name_label := UI.wrap_label(String(form["name"]), 118, 8, UI.TEXT)
		name_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		add_child(UI.place(name_label, x + 4, 214, 118, 24))
		if evolves:
			add_child(UI.place(UI.label("FORM %d / %d" % [i + 1, forms.size()], 6, UI.FAINT), x + 39, 238, 76, 10))
	var skill := Game.Sim.field_skill(cd["class"])
	var attack := Game.Sim.field_attack(Game.scavenge, cd["class"])
	add_child(UI.place(UI.label("SPECIAL   /   %s          AUTO   /   %s" % [attack.name, skill], 9, UI.ACCENT), 54, 262, 530, 12))
	add_child(UI.place(UI.wrap_label(attack.tip + "  " + Game.Sim.FIELD_SKILLS[skill], 530, 8, UI.DIM), 54, 281, 530, 27))
