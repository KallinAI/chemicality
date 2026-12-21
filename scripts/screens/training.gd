extends Control
## Cell training persists across expeditions. Bond-pad ranks last one outing.
const UI = preload("res://scripts/ui.gd")
var main
var params := {}
var selected := -1
var picker := OptionButton.new()
var balance: Label
var detail := Control.new()
var purchases := {}


func _ready() -> void:
	add_child(UI.backdrop())
	add_child(UI.place(UI.panel(), 42, 22, 556, 316))
	add_child(UI.place(UI.label("COMPANION TRAINING", 15, UI.TEXT), 60, 35, 255, 22))
	balance = UI.label("", 11, UI.CHARGE)
	balance.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	add_child(UI.place(balance, 350, 36, 135, 20))
	add_child(UI.place(UI.button("Camp", _back, 9), 498, 34, 82, 23))
	UI.rule(self, 60, 67, 520, UI.ACCENT)
	selected = Game.field_partner().id
	picker.add_theme_font_size_override("font_size", 10)
	picker.get_popup().add_theme_font_size_override("font_size", 11)
	for m: Dictionary in Game.save.machines:
		picker.add_item("%s   /   %s   ·   Lv %d" % [m.name, Game.model_name(m.model), m.level], m.id)
	picker.select(picker.get_item_index(selected))
	picker.item_selected.connect(func(index):
		selected = picker.get_item_id(index)
		_refresh())
	add_child(UI.place(picker, 60, 81, 520, 26))
	add_child(UI.place(detail, 60, 118, 520, 161))
	UI.rule(self, 60, 286, 520, UI.BORDER)
	var note := "Training stays with this companion. Earn cells on missions and supply trips. Bond pads still boost your lead for one outing."
	add_child(UI.place(UI.wrap_label(note, 515, 9, UI.DIM), 60, 298, 515, 34))
	_refresh()


func _refresh() -> void:
	for child in detail.get_children():
		detail.remove_child(child)
		child.queue_free()
	balance.text = "%d CELLS" % Game.cells()
	var member := Game.machine_by_id(selected)
	var col := Game.type_color(member.type).lightened(0.25)
	var portrait := UI.portrait(member.model, 114, member.level)
	portrait.demo_attack = true
	detail.add_child(UI.place(portrait, 16, 3, 114, 114))
	var nameplate := UI.label(Game.form_name(member.model, member.level), 10, col)
	nameplate.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	detail.add_child(UI.place(nameplate, 0, 121, 151, 16))
	var xp := UI.label(Game.xp_progress(member), 8, UI.DIM)
	xp.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	detail.add_child(UI.place(xp, 0, 140, 151, 15))
	for stat: String in ["power", "haste"]:
		var y := 2 if stat == "power" else 84
		var rank := int(member.get(stat, 0))
		var pct := roundi(100 * float(Game.scavenge.training[stat]))
		var max_rank: int = Game.scavenge.training.costs.size()
		var title := "ATTACK POWER" if stat == "power" else "SPECIAL RECHARGE"
		var effect := "+%d%% damage in either slot" % (rank * pct) if stat == "power" else "%d%% shorter special cooldown as lead" % (rank * pct)
		if rank < max_rank:
			effect += "   /   Next: %d%%" % ((rank + 1) * pct)
		detail.add_child(UI.place(UI.label("%s   /   %d of %d" % [title, rank, max_rank], 10, col), 163, y, 225, 16))
		for i in max_rank:
			detail.add_child(UI.place(UI.rect(col if i < rank else UI.BORDER), 163 + 38 * i, y + 21, 34, 5))
		detail.add_child(UI.place(UI.label(effect, 9, UI.TEXT), 163, y + 40, 352, 15))
		var cost := Game.training_cost(member, stat)
		var btn := UI.primary(UI.button("MAX" if cost < 0 else "Buy  ·  %d cells" % cost, _buy.bind(stat), 9), col)
		btn.disabled = cost < 0 or cost > Game.cells()
		purchases[stat] = btn
		detail.add_child(UI.place(btn, 388, y + 3, 132, 27))


func _buy(stat: String) -> void:
	if Game.train_companion(selected, stat):
		_refresh()


func _back() -> void:
	main.goto("hub", {"show_camp": true})


func _unhandled_key_input(event: InputEvent) -> void:
	if event.is_action_pressed("ui_cancel"):
		_back()
