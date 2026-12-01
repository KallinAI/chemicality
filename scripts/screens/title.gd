extends Control
## Title menu and the new-game intro where you name your first creatures.

const UI = preload("res://scripts/ui.gd")

var main
var params := {}
var edits: Array = []
var confirm_wipe := false
## The random companions shown on the naming screen, passed to Game.new_game.
var starter_picks: Array = []


var on_menu := false


func _ready() -> void:
	if main != null and main.cloud != null:
		main.cloud.changed.connect(func(): if on_menu: _menu())
	_menu()


func _clear() -> void:
	for c in get_children():
		remove_child(c)
		c.queue_free()
	add_child(UI.backdrop("title"))


func _menu() -> void:
	_clear()
	on_menu = true
	add_child(UI.place(UI.label("EXPEDITION 08   /   FIELD ENGINEERING", 7, UI.ACCENT), 24, 20, 300, 12))
	var signal_label := UI.outlined(UI.label("BEACON OFFLINE   /   00:08", 7, UI.TEXT), 2)
	signal_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	add_child(UI.place(signal_label, 400, 20, 216, 12))
	var badge := UI.label("A SIGNAL FROM THE WRECKAGE", 7, UI.ACCENT)
	badge.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	add_child(UI.place(badge, 160, 67, 320, 12))
	var title := UI.outlined(UI.label("CHEMICALITY", 48, UI.TEXT), 2)
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	add_child(UI.place(title, 0, 72, 640, 60))
	var sub := UI.outlined(UI.label("Strange creatures. Eight cores. One way home.", 9, UI.TEXT), 2)
	sub.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	add_child(UI.place(sub, 0, 132, 640, 14))
	# Type color strip
	for i in Game.type_order.size():
		add_child(UI.place(UI.rect(Game.type_color(Game.type_order[i])), 240 + i * 20, 152, 16, 3))
	var y := 180
	if main != null and main.cloud != null and main.cloud.checking:
		var wait := UI.button("SYNCING...", func(): pass, 10)
		wait.disabled = true
		add_child(UI.place(wait, 260, y, 120, 24))
		y += 30
	elif Game.has_save():
		add_child(UI.place(UI.primary(UI.button("CONTINUE", func(): main.goto("hub"), 10)), 260, y, 120, 24))
		y += 30
		var wipe_text := "Really erase your save?" if confirm_wipe else "New game"
		add_child(UI.place(UI.button(wipe_text, _new_game_pressed, 9), 260, y, 120, 20))
	else:
		add_child(UI.place(UI.primary(UI.button("NEW GAME", _intro, 10)), 260, y, 120, 24))
		y += 30
	add_child(UI.place(UI.button("Settings", func(): main.open_settings(), 9), 260, y + 24, 120, 20))
	var foot := UI.outlined(UI.label("EIGHT FRONTIERS    /    EIGHT ELEMENTS    /    ONE WAY HOME", 7, UI.TEXT), 2)
	foot.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	add_child(UI.place(foot, 0, 340, 640, 10))


func _new_game_pressed() -> void:
	if confirm_wipe:
		_intro()
	else:
		confirm_wipe = true
		_menu()


func _intro() -> void:
	_clear()
	on_menu = false
	edits.clear()
	var story := "Your survey ship is a smoking crater. The crust of this world is unusually rich in elements, and the crash woke the elemental creatures that live in it. To get home you'll recover an element core from each of the 8 regions and power a beacon.\n\nThree curious companions followed your beacon's signal to camp. They'll stay with you as they grow. Name them."
	add_child(UI.place(UI.panel(), 64, 26, 512, 304))
	add_child(UI.place(UI.label("01 / RECOVERY PROTOCOL", 8, UI.ACCENT), 80, 34, 480, 12))
	add_child(UI.place(UI.wrap_label(story, 480, 9, UI.TEXT), 80, 52, 480, 100))
	# Who followed you is random each new game (Game.roll_starters).
	starter_picks = Game.roll_starters()
	var names := Game.random_names(starter_picks.size())
	for i in starter_picks.size():
		var mid: String = starter_picks[i]
		var tid: String = Game.model(mid)["class"]
		var t: Dictionary = Game.types[tid]
		var col := Game.type_color(tid)
		var y := 160 + i * 40
		add_child(UI.place(UI.rect(UI.PANEL_DARK), 80, y - 2, 480, 36))
		add_child(UI.place(UI.portrait(mid, 28), 84, y + 1, 28, 28))
		add_child(UI.place(UI.label("%s (%s)  -  %s %s" % [Game.model_name(mid), mid, t["name"], t["role"]], 10, col.lightened(0.2)), 122, y - 1, 210, 14))
		add_child(UI.place(UI.wrap_label(String(Game.model(mid)["desc"]), 206, 7, UI.DIM), 122, y + 14, 206, 16))
		var e := LineEdit.new()
		e.text = names[i]
		e.max_length = 16
		e.select_all_on_focus = true
		e.add_theme_font_size_override("font_size", 10)
		add_child(UI.place(e, 340, y + 4, 160, 20))
		edits.append(e)
	add_child(UI.place(UI.primary(UI.button("BEGIN", _begin, 10)), 400, 290, 100, 24))
	add_child(UI.place(UI.button("Back", _menu, 9), 80, 292, 60, 20))


func _begin() -> void:
	var names := []
	for i in edits.size():
		var n: String = edits[i].text.strip_edges()
		names.append(n if n != "" else "Unit %d" % (i + 1))
	Game.new_game(names, starter_picks)
	main.goto("hub")
