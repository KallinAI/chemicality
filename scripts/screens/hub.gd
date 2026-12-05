extends Control
## Command center: planetary map, next mission, region route, discoveries and the ready squad.

const UI = preload("res://scripts/ui.gd")
const Visuals = preload("res://scripts/visuals.gd")

const CENTER := Vector2(188, 203)
const R_HUB := 22.0
const RINGS := [22.0, 57.0, 88.0, 116.0]

var main
var params := {}
var font: Font
var survey: Control
var guide_buttons := {}
var stage_buttons := {}
var progress_buttons := {}
var journal_button: Button
var guide_button: Button
var mission_button: Button
var scavenge_button: Button
var next_stage: Dictionary
var discovery_stage: Dictionary
var find_name: LineEdit
var find_keep: Button
var find_release: Button


func _ready() -> void:
	font = ThemeDB.fallback_font
	next_stage = Game.recommended_stage()
	add_child(UI.backdrop())
	add_child(UI.place(UI.panel(), 8, 40, 360, 312))
	var globe := TextureRect.new()
	globe.texture = Visuals.texture("biomes-v3.png")
	globe.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	globe.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var material := ShaderMaterial.new()
	material.shader = load("res://assets/art/planet.gdshader")
	globe.material = material
	add_child(UI.place(globe, CENTER.x - 116, CENTER.y - 116, 232, 232))
	survey = Control.new()
	survey.mouse_filter = Control.MOUSE_FILTER_IGNORE
	survey.draw.connect(_draw_survey)
	add_child(UI.place(survey, 0, 0, 640, 360))
	_build()


func _build() -> void:
	add_child(UI.place(UI.rect(UI.PANEL_DARK), 0, 0, 640, 32))
	add_child(UI.place(UI.label("COMMAND CENTER", 13, UI.TEXT), 12, 6, 196, 20))
	var status := UI.rich("{beacon} %d/8 cores   {check} %d/8 regions" % [Game.cores(), Game.regions_completed()], 8, UI.DIM, HORIZONTAL_ALIGNMENT_RIGHT)
	add_child(UI.place(status, 210, 11, 174, 12))
	journal_button = UI.button("Journal", func(): main.goto("journal"), 8)
	journal_button.tooltip_text = "Story and field notes from your journey."
	add_child(UI.place(journal_button, 394, 6, 62, 20))
	var species := []
	for cls in Game.type_order:
		species.append_array(Game.guide_species(cls))
	var guide_text := "{book} GUIDE %d/%d" % [Game.guide_met_count(species), species.size()]
	guide_button = UI.primary(UI.rich_button(guide_text, func(): main.goto("guide"), 8), UI.ACCENT)
	UI.set_button_rich(guide_button, guide_text, UI.BG)
	add_child(UI.place(guide_button, 462, 6, 112, 20))
	add_child(UI.place(UI.button("Menu", func(): main.goto("title"), 8), 580, 6, 48, 20))
	add_child(UI.place(UI.label("PLANETARY SURVEY", 8, UI.ACCENT), 18, 48, 220, 12))
	# Scavenge runs: the survivor goes out on foot for reactor cells.
	scavenge_button = UI.primary(UI.button("SCAVENGE  /  %d CELLS" % Game.cells(), func(): main.goto("scavenge"), 7), UI.CHARGE)
	scavenge_button.tooltip_text = "Explore %s on foot, in first person, for reactor cells." % Game.region(Game.scavenge_region()).get("name", "the wilds")
	add_child(UI.place(scavenge_button, 240, 46, 120, 18))
	var current := Game.current_region()
	var survey_hint := "Choose a direction. The glowing stage suits your squad."
	if current != "":
		survey_hint = "Finish %s to open the next direction." % Game.region(current)["name"]
	elif Game.regions_completed() >= Game.regions.size():
		survey_hint = "All regions secured. Return to the beacon."
	add_child(UI.place(UI.label(survey_hint, 7, UI.DIM), 18, 64, 340, 12))
	_stage_nodes()
	_region_guides()
	_mission_card()
	_region_progress()
	_discovery_card()
	_squad_strip()
	add_child(UI.place(UI.label("Choose a stage to prepare your squad. Cleared stages stay open.", 6, UI.FAINT), 18, 337, 340, 10))
	if not Game.pending_find().is_empty():
		_find_dialog()


func _stage_nodes() -> void:
	for st in Game.stages:
		if bool(st.get("finale", false)):
			_finale_node(st)
			continue
		var col := Game.stage_color(st)
		var done: bool = Game.save["cleared"].has(st["id"])
		var open := Game.stage_unlocked(st)
		var sub := 1 if String(st["id"]).ends_with("b") else 0
		var pos := _node_pos(Game.region_index(String(st["region"])), int(st["ring"]), sub)
		var label := "%d%s" % [int(st["ring"]), "B" if sub == 1 else "A"]
		if bool(st.get("boss_stage", false)):
			label = "{core}"
		elif bool(st.get("mastery", false)):
			label = "{crown}"
		var b := UI.rich_button(label if open else "{lock}", _open_stage.bind(st), 6)
		b.add_theme_stylebox_override("normal", UI.sb(col if done else col.darkened(0.7), UI.ACCENT if st == next_stage else col, 1))
		b.add_theme_stylebox_override("hover", UI.sb(col.darkened(0.3), Color.WHITE, 1))
		b.add_theme_stylebox_override("disabled", UI.sb(col.darkened(0.85), col.darkened(0.55), 1))
		b.disabled = not open
		UI.set_button_rich(b, label if open else "{lock}", UI.BG if done else col.lightened(0.3))
		b.tooltip_text = _stage_tip(st)
		add_child(UI.place(b, pos.x - 8, pos.y - 6, 16, 12))
		stage_buttons[String(st["id"])] = b


func _stage_tip(st: Dictionary) -> String:
	var tip := "%s / %s\n%s" % [st["name"], Game.stage_place(st), st["blurb"]]
	if not Game.stage_unlocked(st):
		tip += "\n" + Game.unlock_hint(st)
	elif Game.save["cleared"].has(st["id"]):
		tip += "\nCleared. Replay to train your creatures."
	var reward := Game.stage_creature(st)
	if reward != "":
		var who := Game.model_name(reward) if Game.has_met(reward) else "Unknown %s creature" % Game.model(reward)["rarity"]
		tip += "\n%s / %s" % [who, "already in your roster" if Game.owned_count(reward) > 0 else "guaranteed after clearing this stage"]
	tip += "\nLaunch cost: %d reactor cells (you have %d)." % [Game.stage_cost(st), Game.cells()]
	if bool(st.get("boss_stage", false)):
		tip += "\nDefeat the Warden to recover this region's element core."
	if bool(st.get("mastery", false)):
		tip += "\nDefeat the Behemoth: +10% damage for this class, forever."
	return tip


func _mission_card() -> void:
	if next_stage.is_empty():
		return
	var col := Game.stage_color(next_stage)
	var card := UI.panel()
	card.add_theme_stylebox_override("panel", UI.sb(UI.PANEL, col.darkened(0.2)))
	add_child(UI.place(card, 376, 40, 256, 116))
	add_child(UI.place(UI.rect(col), 377, 41, 3, 112))
	var heading := "NEXT MISSION" if Game.current_region() != "" else "SUGGESTED DIRECTION"
	if bool(next_stage.get("finale", false)):
		heading = "BEACON RESTORED" if Game.save["cleared"].has(next_stage["id"]) else "RETURN TO THE BEACON"
	add_child(UI.place(UI.label(heading, 7, UI.ACCENT), 388, 48, 232, 10))
	add_child(UI.place(UI.label(String(next_stage["name"]), 13, col.lightened(0.3)), 388, 62, 232, 18))
	var reg := Game.region(String(next_stage.get("region", "")))
	var chain := _ordered_stages(String(next_stage.get("region", "")))
	var sub := "%s / STAGE %d OF %d" % [reg.get("name", "Crash Site"), chain.find(next_stage) + 1, chain.size()]
	if bool(next_stage.get("finale", false)):
		sub = "ALL EIGHT CORES RECOVERED"
	sub += "   /   %d CELLS" % Game.stage_cost(next_stage)
	add_child(UI.place(UI.label(sub, 7, UI.DIM), 388, 84, 232, 10))
	var blurb := UI.wrap_label(String(next_stage["blurb"]), 232, 8, UI.TEXT)
	blurb.max_lines_visible = 2
	add_child(UI.place(blurb, 388, 100, 232, 25))
	var action := "REPLAY FINALE" if Game.save["cleared"].has(next_stage["id"]) else "ASSEMBLE SQUAD"
	mission_button = UI.primary(UI.button(action, _open_stage.bind(next_stage), 9), col)
	add_child(UI.place(mission_button, 388, 130, 232, 20))


func _ordered_stages(rid: String) -> Array:
	var chain := Game.region_stages(rid)
	chain.sort_custom(func(a, b): return Game._stage_order(a) < Game._stage_order(b))
	return chain


func _region_progress() -> void:
	add_child(UI.place(UI.panel(), 376, 164, 256, 66))
	var rid := String(next_stage.get("region", ""))
	if rid == "":
		add_child(UI.place(UI.label("EIGHT CORES / ONE WAY HOME", 8, UI.ACCENT), 388, 172, 232, 12))
		for i in Game.type_order.size():
			var cls: String = Game.type_order[i]
			var core := UI.rich("{core}", 12, Game.type_color(cls) if Game.has_core(cls) else UI.FAINT)
			add_child(UI.place(core, 392 + i * 28, 190, 22, 16))
		add_child(UI.place(UI.label("Power the beacon. Find your way home.", 7, UI.DIM), 388, 214, 232, 10))
		return
	var chain := _ordered_stages(rid)
	var title := String(Game.region(rid).get("name", "THE BEACON"))
	add_child(UI.place(UI.label(title.to_upper(), 8, UI.ACCENT), 388, 172, 178, 12))
	var count := UI.label("%d/%d" % [Game.region_cleared(rid), chain.size()], 8, UI.DIM)
	count.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	add_child(UI.place(count, 576, 172, 44, 12))
	for i in chain.size():
		var st: Dictionary = chain[i]
		var done: bool = Game.save["cleared"].has(st["id"])
		var b := UI.button("%d%s" % [int(st["ring"]), "B" if String(st["id"]).ends_with("b") else "A"], _open_stage.bind(st), 7)
		b.disabled = not Game.stage_unlocked(st)
		b.add_theme_stylebox_override("normal", UI.sb(Game.stage_color(st).darkened(0.45) if done else UI.PANEL_DARK, UI.ACCENT if st == next_stage else UI.BORDER, 1))
		b.tooltip_text = _stage_tip(st)
		var width := 230.0 / maxi(1, chain.size()) - 3
		add_child(UI.place(b, 388 + i * (width + 3), 191, width, 16))
		progress_buttons[String(st["id"])] = b
	var note := "Core at 2A / companion at 3B" if rid != "" else "Power the beacon. Find your way home."
	add_child(UI.place(UI.label(note, 7, UI.DIM), 388, 214, 232, 10))


func _next_discovery() -> Dictionary:
	var declined := {}
	for st in _ordered_stages(String(next_stage.get("region", ""))):
		var id := Game.stage_creature(st)
		if id == "" or Game.owned_count(id) > 0:
			continue
		if not Game.save["cleared"].has(st["id"]):
			return st
		if declined.is_empty():
			declined = st
	return declined


func _discovery_card() -> void:
	add_child(UI.place(UI.panel(), 376, 238, 256, 64))
	add_child(UI.place(UI.label("NEXT CREATURE DISCOVERY", 7, UI.ACCENT), 388, 244, 190, 10))
	var rid := String(next_stage.get("region", ""))
	var cls := String(Game.region(rid).get("type", Game.type_order[0]))
	add_child(UI.place(UI.button("Guide", func(): main.goto("guide", {"class": cls}), 6), 580, 242, 40, 14))
	discovery_stage = _next_discovery()
	if discovery_stage.is_empty():
		var heading := "Every local companion is with you." if rid != "" else "All eight regions are secured."
		var hint := "Choose another region to meet more." if rid != "" else "Check the guide for any companions you missed."
		add_child(UI.place(UI.label(heading, 9, UI.GOOD), 388, 263, 232, 14))
		add_child(UI.place(UI.label(hint, 7, UI.DIM), 388, 282, 232, 10))
		return
	var id := Game.stage_creature(discovery_stage)
	var met := Game.has_met(id)
	var portrait := UI.portrait(id, 36)
	if not met:
		portrait.modulate = Color(0.05, 0.08, 0.09)
	add_child(UI.place(portrait, 388, 260, 36, 36))
	var who := Game.model_name(id) if met else "Unknown %s" % Game.model(id)["rarity"]
	add_child(UI.place(UI.label(who, 10, Game.rarity_color(String(Game.model(id)["rarity"]))), 434, 260, 186, 14))
	var action := "Replay" if Game.save["cleared"].has(discovery_stage["id"]) else "Clear"
	add_child(UI.place(UI.label("%s %s" % [action, discovery_stage["name"]], 7, UI.TEXT), 434, 278, 186, 10))
	add_child(UI.place(UI.label("Guaranteed companion", 6, UI.DIM), 434, 290, 186, 9))


func _squad_strip() -> void:
	add_child(UI.place(UI.panel(), 376, 310, 256, 42))
	add_child(UI.place(UI.label("YOUR SQUAD", 6, UI.ACCENT), 386, 314, 90, 9))
	var squad := Game.bench_machines()
	var count := UI.label("%d/%d ready / %d owned" % [squad.size(), Game.bench_size(), (Game.save["machines"] as Array).size()], 6, UI.DIM)
	count.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	add_child(UI.place(count, 476, 314, 146, 9))
	for i in squad.size():
		var m: Dictionary = squad[i]
		var portrait := UI.portrait(String(m["model"]), 22, int(m["level"]))
		portrait.tooltip_text = "%s / %s / Lv %d" % [m["name"], Game.form_name(String(m["model"]), int(m["level"])), m["level"]]
		add_child(UI.place(portrait, 386 + i * 29, 326, 22, 22))
		portrait.mouse_filter = Control.MOUSE_FILTER_PASS


func _region_guides() -> void:
	for i in Game.regions.size():
		var reg: Dictionary = Game.regions[i]
		var rid := String(reg["id"])
		if Game.region_cleared(rid) == 0:
			continue
		var residents := Game.region_residents(rid)
		var met := residents.filter(func(id): return Game.has_met(String(id))).size()
		var pos := CENTER + Vector2.from_angle(-PI / 2.0 + i * TAU / 8.0 + 0.28) * 88.0
		var b := UI.rich_button("{book}%d/%d" % [met, residents.size()], func(): main.goto("guide", {"class": reg["type"]}), 6)
		b.tooltip_text = "%s / %d of %d creatures met" % [reg["name"], met, residents.size()]
		add_child(UI.place(b, pos.x - 15, pos.y - 6, 30, 12))
		guide_buttons[rid] = b


func _finale_node(st: Dictionary) -> void:
	var open := Game.stage_unlocked(st)
	var b := UI.rich_button("{beacon}" if open else "", _open_stage.bind(st), 9)
	b.disabled = not open
	b.add_theme_stylebox_override("normal", UI.sb(Color("#3a3014"), UI.WARN, 1))
	b.add_theme_stylebox_override("disabled", UI.sb(Color(0, 0, 0, 0), Color(0, 0, 0, 0), 1))
	b.tooltip_text = "%s\n%s" % [st["name"], "All eight cores are ready. Power the beacon." if open else Game.unlock_hint(st)]
	add_child(UI.place(b, CENTER.x - 12, CENTER.y - 16, 24, 22))
	stage_buttons[String(st["id"])] = b


## Each guaranteed discovery gets a short reveal, then a name and keep / let-go choice.
func _find_dialog() -> void:
	var find := Game.pending_find()
	var id := String(find["model"])
	var md := Game.model(id)
	var col := Game.type_color(String(md["class"]))
	var stage := Game.stage_by_id(String(find.get("stage", "")))
	var shade := UI.rect(Color(0, 0, 0, 0.8))
	shade.mouse_filter = Control.MOUSE_FILTER_STOP
	add_child(UI.place(shade, 0, 0, 640, 360))
	var p := UI.panel()
	p.add_theme_stylebox_override("panel", UI.sb(UI.PANEL, col))
	add_child(UI.place(p, 132, 74, 376, 214))
	add_child(UI.place(UI.label("A NEW COMPANION / %s" % String(Game.region(String(find["region"])).get("name", "")).to_upper(), 7, UI.ACCENT), 144, 82, 352, 10))
	var source := "%s is clear. A local creature approaches." % String(stage.get("name", "The path")) if not stage.is_empty() else "A local creature has found its way to camp."
	add_child(UI.place(UI.label(source, 7, UI.DIM), 144, 98, 352, 12))
	var portrait := UI.portrait(id, 100)
	portrait.demo_attack = true
	portrait.modulate = Color(0.04, 0.07, 0.09, 0.0)
	add_child(UI.place(portrait, 144, 114, 100, 100))
	var title := UI.label(String(md["name"]), 14, col.lightened(0.3))
	title.modulate.a = 0.0
	add_child(UI.place(title, 254, 118, 242, 20))
	var tag := "%s   %s" % [String(md["rarity"]).to_upper(), "NEW SPECIES" if bool(find.get("new", false)) else "WELCOME BACK"]
	add_child(UI.place(UI.label(tag, 7, Game.rarity_color(String(md["rarity"]))), 254, 140, 242, 10))
	add_child(UI.place(UI.wrap_label(String(md["desc"]), 240, 7, UI.DIM), 254, 156, 240, 30))
	add_child(UI.place(UI.rich(Game.creature_summary(md), 7, UI.TEXT), 254, 194, 240, 10))
	add_child(UI.place(UI.label("Give it a name and bring it along. New companions start at level 1.", 7, UI.DIM), 144, 218, 352, 10))
	find_name = LineEdit.new()
	find_name.text = Game.random_names(1)[0]
	find_name.max_length = 16
	find_name.select_all_on_focus = true
	find_name.add_theme_font_size_override("font_size", 10)
	add_child(UI.place(find_name, 144, 234, 352, 20))
	find_name.text_submitted.connect(func(_t): _keep_find())
	find_name.call_deferred("grab_focus")
	find_release = UI.button("Let it go", _release_find, 8)
	find_release.tooltip_text = "Replay %s to meet this creature again." % String(stage.get("name", "one of its home stages"))
	add_child(UI.place(find_release, 144, 266, 90, 20))
	find_keep = UI.primary(UI.button("BRING ALONG", _keep_find, 9), col)
	add_child(UI.place(find_keep, 368, 266, 128, 20))
	var reveal := create_tween().set_parallel(true)
	reveal.tween_property(portrait, "modulate", Color.WHITE, 0.7).set_trans(Tween.TRANS_SINE)
	reveal.tween_property(title, "modulate:a", 1.0, 0.5).set_delay(0.25)


func _keep_find() -> void:
	var n := find_name.text.strip_edges() if find_name != null else ""
	Game.befriend(n if n != "" else Game.random_names(1)[0])
	main.goto("hub")


func _release_find() -> void:
	Game.let_go()
	main.goto("hub")


## Two stages per ring per region: "A" sits inward and counter-clockwise, "B" outward and clockwise.
func _node_pos(region_idx: int, ring: int, sub: int = 0) -> Vector2:
	var r0: float = RINGS[ring - 1]
	var r1: float = RINGS[ring]
	var r := lerpf(r0, r1, 0.32 if sub == 0 else 0.72)
	var a := -PI / 2.0 + region_idx * TAU / 8.0 + (-0.14 if sub == 0 else 0.14) * (64.0 / r) * 0.7
	return CENTER + Vector2(cos(a), sin(a)) * r


func _open_stage(s: Dictionary) -> void:
	main.goto("bench", {"stage": s})


func _draw_survey() -> void:
	for x in range(16, 361, 16):
		survey.draw_line(Vector2(x, 80), Vector2(x, 328), Color(0.2, 0.5, 0.5, 0.045))
	for y in range(80, 329, 16):
		survey.draw_line(Vector2(16, y), Vector2(360, y), Color(0.2, 0.5, 0.5, 0.045))
	survey.draw_arc(CENTER, 118, 0, TAU, 96, Color(0.35, 0.7, 0.8, 0.35), 2)
	for i in 100:
		var a := i * 2.39
		var p := CENTER + Vector2.from_angle(a) * (26 + fmod(i * 17.6, 87))
		survey.draw_line(p, p + Vector2(3, -2), Color(0.3, 0.5, 0.5, 0.09))
	for i in 64:
		var a := i * TAU / 64
		var v := Vector2.from_angle(a)
		survey.draw_line(CENTER + v * 117, CENTER + v * (120 if i % 8 == 0 else 118), UI.FAINT)
	var scan := Time.get_ticks_msec() / 6000.0
	survey.draw_line(CENTER, CENTER + Vector2.from_angle(scan) * 114, Color(0.4, 0.9, 0.8, 0.13))
	var has_stage := {}
	for s in Game.stages:
		has_stage["%s%d" % [s["region"], int(s["ring"])]] = true
	for i in Game.regions.size():
		var reg: Dictionary = Game.regions[i]
		var col := Game.type_color(reg["type"])
		var a0 := -PI / 2.0 + (i - 0.5) * TAU / 8.0
		var a1 := a0 + TAU / 8.0
		for ring in range(1, 4):
			var open: bool = has_stage.has("%s%d" % [reg["id"], ring])
			var fill := Color(col, 0.025 if open else 0.07)
			_annular_sector(RINGS[ring - 1], RINGS[ring], a0, a1, fill)
		# While a region is in progress, the other directions are shaded; the active one is outlined.
		var cur := Game.current_region()
		if cur != "" and cur != String(reg["id"]):
			_annular_sector(R_HUB, RINGS[3], a0, a1, Color(0.0, 0.02, 0.04, 0.55))
		elif cur == String(reg["id"]):
			for e in [a0, a1]:
				var ev := Vector2(cos(e), sin(e))
				survey.draw_line(CENTER + ev * R_HUB, CENTER + ev * RINGS[3], Color(col, 0.7), 1.5)
			survey.draw_arc(CENTER, RINGS[3], a0, a1, 16, Color(col, 0.7), 1.5)
		# Sector divider
		var d := Vector2(cos(a0), sin(a0))
		survey.draw_line(CENTER + d * R_HUB, CENTER + d * RINGS[3], Color(1, 1, 1, 0.08), 1.0)
		# Locked stage dots
		for ring in range(1, 4):
			if not has_stage.has("%s%d" % [reg["id"], ring]):
				var np := _node_pos(i, ring)
				survey.draw_arc(np, 3.0, 0, TAU, 4, Color(col, 0.3))
				survey.draw_line(np - Vector2(1, 0), np + Vector2(1, 0), Color(col, 0.3))
		# Region label
		var am := (a0 + a1) / 2.0
		var lp := CENTER + Vector2(cos(am), sin(am)) * (RINGS[3] + 9.0)
		survey.draw_string(font, lp + Vector2(-40, 3), Game.type_name(reg["type"]).to_upper(), HORIZONTAL_ALIGNMENT_CENTER, 80, 7, col)
	var next := Game.recommended_stage()
	if not next.is_empty() and not bool(next.get("finale", false)):
		var pos := _node_pos(Game.region_index(String(next["region"])), int(next["ring"]), 1 if String(next["id"]).ends_with("b") else 0)
		var pulse := 0.4 + 0.2 * sin(Time.get_ticks_msec() / 450.0)
		survey.draw_arc(pos, 10, 0, TAU, 24, Color(UI.ACCENT, pulse), 1)
	for r in RINGS:
		survey.draw_arc(CENTER, r, 0, TAU, 64, Color(1, 1, 1, 0.1), 1.0)
	# Dotted survey routes radiate from the wreck.
	for i in 8:
		var dir := Vector2.from_angle(-PI / 2 + i * TAU / 8)
		for d in range(28, 113, 5):
			survey.draw_circle(CENTER + dir * d, 0.55, Color(0.5, 0.7, 0.7, 0.2))
	# The survey ship sits at the center of the explored world.
	survey.draw_circle(CENTER, 22, Color(0.02, 0.06, 0.09, 0.75))
	survey.draw_arc(CENTER, 22, 0, TAU, 48, Color("#b5a077"), 1)
	Visuals.sprite(survey, "props-v3.png", 5, Rect2(CENTER + Vector2(-21, -20), Vector2(42, 33)))
	survey.draw_rect(Rect2(CENTER + Vector2(-26, 15), Vector2(52, 10)), Color("#0b161f"))
	survey.draw_string(font, CENTER + Vector2(-26, 22), "BEACON %d/8" % Game.cores(), HORIZONTAL_ALIGNMENT_CENTER, 52, 6, UI.WARN if Game.cores() >= 8 else UI.DIM)
	for i in 8:
		var t: String = Game.regions[i]["type"]
		var v := Vector2.from_angle(-PI / 2.0 + i * TAU / 8.0)
		survey.draw_circle(CENTER + v * 18.0, 2.0, Game.type_color(t) if Game.has_core(t) else Color("#2a3a40"))


func _process(_delta: float) -> void:
	if survey != null:
		survey.queue_redraw()


func _annular_sector(r0: float, r1: float, a0: float, a1: float, col: Color) -> void:
	var pts := PackedVector2Array()
	var steps := 8
	for k in steps + 1:
		var a := lerpf(a0, a1, float(k) / steps)
		pts.append(CENTER + Vector2(cos(a), sin(a)) * r1)
	for k in range(steps, -1, -1):
		var a := lerpf(a0, a1, float(k) / steps)
		pts.append(CENTER + Vector2(cos(a), sin(a)) * r0)
	survey.draw_colored_polygon(pts, col)
