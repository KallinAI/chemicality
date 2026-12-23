extends Control
## Safe crossing between sectors. No combat input leaks across it. Movement
## selects a lane and walking forward commits. Clicking a pad works too.
signal chosen(index: int)
const UI = preload("res://scripts/ui.gd")
var run
var fork := false
var lane := 0
var travel := 0.0
var moving := false
var panels := []
var inks := []
var centers := []
var locked := false


func _init(expedition, route := false) -> void:
	run = expedition
	fork = route


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_STOP
	add_child(UI.place(UI.rect(Color("#06121beb")), 0, 0, 640, 360))
	var title := "Choose a crossing" if fork else "Choose a bond"
	var caption := "ROUTE SPLIT" if fork else "BOND PAD  %d / 4" % (run.sector + 1)
	add_child(UI.place(UI.label(caption, 8, UI.ACCENT), 28, 16, 180, 15))
	add_child(UI.place(UI.label(title, 19, UI.TEXT), 27, 33, 300, 28))
	var summary := "%d HP    /    %d cells    /    %s" % [ceili(run.health), run.cells, Game.Expedition.clock(run.time)]
	var stats := UI.label(summary, 9, UI.TEXT)
	stats.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	add_child(UI.place(stats, 335, 15, 276, 15))
	for i in 5:
		var color := UI.GOOD if i <= run.sector else (UI.ACCENT if i == run.sector + 1 else UI.BORDER)
		add_child(UI.place(UI.rect(color), 411 + i*41, 40, 36, 3))
	var split := "Sector %d   /   %s" % [run.sector+1, Game.Expedition.clock(run.splits[-1])]
	var split_label := UI.label(split, 8, UI.GOOD)
	split_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	add_child(UI.place(split_label, 432, 46, 180, 14))
	var hint: String = run.info.rule
	if not fork:
		hint = "Next   /   Choose between two paths" if run.sector == 1 else "Next   /   %s" % run.stage(Game, run.sector + 1).name
		var tips := [
			"Dash through a hit to cool the pistol and charge a countershot.",
			"Shoot the diamond your support marks for a follow-up.",
			"Watch for the new objective when you reach the basin.",
			"Once you have the core, follow the signal to the landing site."
		]
		if run.sector == 1 and run.support.is_empty():
			tips[1] = "Bonds last until you return to camp."
		hint += "      ·      " + tips[run.sector]
	add_child(UI.place(UI.wrap_label(hint, 584, 9, UI.DIM), 28, 65, 584, 26))
	var count := 2 if fork else 3
	var width := 286 if fork else 188
	for i in count:
		var x := 28 + (width + 10) * i
		centers.append(x + width * 0.5)
		var panel := Panel.new()
		panel.mouse_filter = Control.MOUSE_FILTER_STOP
		panel.mouse_entered.connect(_select.bind(i))
		panel.gui_input.connect(_point.bind(i))
		add_child(UI.place(panel, x, 95, width, 142))
		panels.append(panel)
		var member: Dictionary = run.lead if i == 0 else run.support
		var color := UI.ACCENT
		var kind: String
		var title_text: String
		var detail: String
		var tag: String
		if fork:
			var path: Dictionary = run.info.shelter if i == 0 else run.info.risk
			color = UI.GOOD if i == 0 else UI.BAD
			kind = "SHELTERED ROUTE" if i == 0 else "HIGH RISK"
			title_text = path.name
			detail = path.arrival
			tag = "Heal 45 HP   /   Safer return with the core" if i == 0 else "+80 cells   /   Stronger packs on the way back"
		else:
			title_text = run.offers[i]
			detail = Game.bonds.perks[title_text]
			kind = ["LEAD", "SUPPORT" if not member.is_empty() else "PISTOL", "SURVIVAL"][i]
			tag = ["Companion", "Arc Pistol", "Field kit"][i]
			if i < 2 and not member.is_empty():
				color = Game.type_color(member.type).lightened(0.38)
				tag = Game.form_name(member.model, member.level)
				var portrait := UI.portrait(member.model, 35, int(member.level))
				portrait.mouse_filter = Control.MOUSE_FILTER_IGNORE
				panel.add_child(UI.place(portrait, width - 44, 3, 35, 35))
		inks.append(color)
		panel.add_child(UI.place(UI.rect(color), 10, 10, 3, 10))
		panel.add_child(UI.place(UI.label(kind, 8, color), 19, 7, width-30, 16))
		panel.add_child(UI.place(UI.label(title_text, 13, UI.TEXT), 11, 30, width-21, 21))
		panel.add_child(UI.place(UI.wrap_label(detail, width-24, 9, UI.TEXT), 12, 54, width-24, 59))
		panel.add_child(UI.place(UI.label(tag, 8, color), 12, 118, width-24, 15))
	var objective: Dictionary = run.info.challenge
	var goal := "%s    %d / %d     +60 cells" % [objective.label, mini(run.progress, objective.target), objective.target]
	var footer := UI.label(goal, 8, UI.GOOD if run.progress >= objective.target else UI.DIM)
	footer.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	add_child(UI.place(footer, 303, 324, 307, 16))
	add_child(UI.place(UI.label("A / D  choose     W  walk onto pad     or click", 9, UI.TEXT), 28, 324, 294, 16))
	_select(0)


func _point(event: InputEvent, index: int) -> void:
	if event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
		_commit(index)


func _select(index: int) -> void:
	if locked:
		return
	lane = index
	travel = 0.0
	for i in panels.size():
		var ink: Color = inks[i]
		panels[i].add_theme_stylebox_override("panel", UI.sb(Color("#142633").lerp(ink, 0.12) if lane == i else UI.PANEL_DARK, ink if lane == i else UI.BORDER))
	queue_redraw()


func _input(event: InputEvent) -> void:
	if locked or not event is InputEventKey or event.echo:
		return
	var code: int = event.physical_keycode if event.physical_keycode != 0 else event.keycode
	if event.pressed and code in [KEY_A, KEY_D, KEY_LEFT, KEY_RIGHT]:
		_select(posmod(lane + (1 if code in [KEY_D, KEY_RIGHT] else -1), panels.size()))
	elif code in [KEY_W, KEY_UP]:
		moving = event.pressed
	else:
		return
	get_viewport().set_input_as_handled()


func _process(dt: float) -> void:
	if locked or (not moving and travel == 0.0):
		return
	travel = move_toward(travel, 1.0 if moving else 0.0, dt * 2.3)
	queue_redraw()
	if travel >= 1.0:
		_commit(lane)


func _commit(index: int) -> void:
	if locked:
		return
	locked = true
	chosen.emit(index)


func _draw() -> void:
	for i in centers.size():
		var center := Vector2(centers[i], 257)
		var color: Color = inks[i] if i == lane else UI.BORDER
		draw_line(center, center + Vector2(0, 43), Color(color, 0.5), 1)
		draw_circle(center, 13.0, Color(color, 0.16))
		draw_arc(center, 12.0, 0, TAU, 32, color, 1.5, true)
		draw_arc(center, 8.0, 0, TAU, 32, color, 0.7, true)
	var point := Vector2(centers[lane], lerpf(302, 257, travel))
	draw_colored_polygon(PackedVector2Array([point+Vector2(0,-8), point+Vector2(7,6), point+Vector2(0,3), point+Vector2(-7,6)]), UI.TEXT)
