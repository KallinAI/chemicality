extends Control
## The map, prices and roster stay off the playfield.
const Profile = preload("res://scripts/stages/progress.gd")
const PORTRAITS = preload("res://assets/art/scavenge/squad.png")
const WHITE = Color("#fcfcf4")
const DIM = Color("#b6cbd2")
const MINT = Color("#85f9d0")
const GOLD = Color("#ffcf74")
const SKY = Color("#84deff")
const RED = Color("#ff907d")
const INK = Color("#08141c")
const PANEL = Color("#172d39")
const PLAY = Rect2(29, 247, 167, 32)
const REOPEN = Rect2(29, 287, 167, 24)
const RESUME = Rect2(333, 261, 132, 30)
const RESTART = Rect2(475, 261, 130, 30)
const NEXT = Rect2(24, 289, 184, 37)
const TABS = ["Upgrades", "Weapons", "Companions"]
const TYPES = ["Ground", "Flying"]
var w
var confirm = false
var selected = ""
var tab = 0
var pet_group := 0
var ui_font: Font
var hovered := Vector2(-100, -100)
var escape_down = false
var shade := GradientTexture2D.new()


func _ready():
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	ui_font = get_theme_default_font()
	shade.width = 512
	shade.height = 1
	var gradient = Gradient.new()
	gradient.colors = PackedColorArray([Color(INK, .97), Color(INK, .83), Color(INK, 0)])
	gradient.offsets = PackedFloat32Array([0, .44, 1])
	shade.gradient = gradient


func controls(e):
	if e is InputEventMouseMotion:
		hovered = e.position
	if e is InputEventKey and e.keycode == KEY_ESCAPE and not e.echo:
		if not e.pressed and not escape_down and w.mode == "field" and OS.has_feature("web"):
			w.pause_play()
		escape_down = e.pressed
	if e is InputEventKey and e.pressed and not e.echo:
		if e.keycode in [KEY_ESCAPE, KEY_M] and w.mode in ["field", "map"]:
			confirm = false
			w.pause_play()
			return
		if e.keycode == KEY_ENTER and w.mode in ["shop", "start", "lost"]:
			w.enter()
			return
		if e.keycode == KEY_TAB and w.mode == "shop":
			tab = (tab + 1) % 3
			selected = ""
			return
		if w.mode == "shop" and tab == 2 and e.keycode in [KEY_LEFT, KEY_RIGHT]:
			choose_group(1 - pet_group)
			return
	if w.mode == "field":
		if not (e is InputEventKey and e.keycode == KEY_ESCAPE):
			w.field._input(e)
		return
	if e is InputEventMouseButton and e.button_index == MOUSE_BUTTON_LEFT and e.pressed:
		click(e.position)


func tab_rect(i):
	return Rect2(239 + 126 * i, 58, 121, 26)


func card(i):
	return Rect2(239 + i % 2 * 190, 97 + i / 2 * 67, 184, 61)


func group_rect(i):
	return Rect2(239 + 190 * i, 91, 184, 21)


func choose_group(i):
	pet_group = i
	selected = ""
	w.hint_left = 0


func pet_rect(i):
	return Rect2(239 + i % 2 * 190, 118 + i / 2 * 47, 184, 43)


func click(at):
	if w.mode in ["start", "lost", "failed"] and PLAY.has_point(at):
		if w.mode == "failed":
			w.prepare()
		else:
			w.enter()
	elif w.mode == "lost" and REOPEN.has_point(at) and w.profile.clears:
		w.mode = "shop"
	elif w.mode == "map":
		if RESUME.has_point(at):
			w.pause_play()
		elif RESTART.has_point(at):
			if confirm:
				w.field.sfx.pause_field(false)
				w.sim.abandon()
				w.finish()
			else:
				confirm = true
		else:
			confirm = false
	elif w.mode == "shop":
		if NEXT.has_point(at):
			w.enter()
			return
		for i in 3:
			if tab_rect(i).has_point(at):
				tab = i
				selected = ""
				w.hint_left = 0
				return
		var p = w.profile
		if tab == 0:
			for i in Profile.MODULES.size():
				if card(i).has_point(at) and p.train(i):
					w.say(Profile.MODULES[i][0] + " upgraded")
		elif tab == 1:
			for i in Profile.PRICES.size():
				if card(i).has_point(at) and p.equip(i):
					w.say(w.gear.NAMES[i] + " equipped")
		else:
			for i in TYPES.size():
				if group_rect(i).has_point(at):
					choose_group(i)
					return
			var group = Profile.GROUND if pet_group == 0 else Profile.AIR
			for i in group.size():
				var id = group[i]
				if not pet_rect(i).has_point(at) or id not in p.found:
					continue
				w.hint_left = 0
				if selected != "" and (selected in p.team) != (id in p.team):
					var recruit = id if selected in p.team else selected
					var previous = selected if selected in p.team else id
					if p.swap(recruit, previous):
						w.say(w.game.model_name(recruit) + " equipped")
					selected = ""
				else:
					selected = "" if id == selected else id
				return


func _draw():
	match w.mode:
		"loading", "failed":
			draw_rect(Rect2(0, 0, 640, 360), INK)
			label("C H E M I C A L I T Y     /     T H E   C R O S S I N G", 320, 134, 9, MINT, 1)
			if w.mode == "failed":
				label("Couldn’t load " + w.missing, 320, 185, 19, WHITE, 1)
				button(PLAY, "Retry download")
			elif w.fresh_clear and not w.profile.last.is_empty():
				label("Stage %02d clear" % (w.profile.last.stage + 1), 320, 177, 28, WHITE, 1)
				label("Opening the shop…", 320, 207, 10, GOLD, 1)
			elif w.course:
				label(w.course.NAMES[w.course.number], 320, 177, 30, WHITE, 1)
				label("Preparing stage %02d" % (w.course.number + 1), 320, 207, 10, DIM, 1)
		"start", "lost":
			intro()
		"shop":
			shop()
		"field":
			hud()
		"map":
			chart()
	if w.profile and not w.profile.saved and w.mode != "field":
		label("Save failed. Keep this window open.", 320, 352, 9, RED, 1, true)


func intro():
	var c = w.course
	var lost = w.mode == "lost"
	draw_texture_rect(shade, Rect2(0, 0, 463, 360), false)
	label("C H E M I C A L I T Y     /     T H E   C R O S S I N G", 30, 37, 8, MINT)
	label("STAGE  %02d  /  %02d" % [c.number + 1, Profile.STAGES], 30, 91, 11, GOLD)
	fit("Try again" if lost else c.NAMES[c.number], 27, 129, 32, 285, WHITE)
	label(w.failure if lost else "Reach the green gate on the far side.", 30, 157, 12, WHITE)
	if lost:
		fit(c.NOTES[c.number], 30, 185, 10, 294, MINT)
		label("Your squad and shop upgrades stay with you.", 30, 205, 10, DIM)
	else:
		label("Follow the green posts. Gold paths lead to supplies.", 30, 184, 10, DIM)
		label(
			(
				"Start solo. Approach creatures to recruit them."
				if w.profile.found.is_empty()
				else "Your companions are ready to follow you."
			),
			30,
			203,
			10,
			GOLD
		)
		label("Dash through an attack to charge a chain shot.", 30, 221, 10, DIM)
	button(PLAY, "Retry stage   ›" if lost else "Start crossing   ›")
	if lost and w.profile.clears:
		button(REOPEN, "Back to shop", false)
	label("WASD   Move     Mouse   Aim & fire     Space   Dash     Esc   Map", 30, 335, 9, WHITE, 0, true)


func shop():
	var p = w.profile
	var c = w.course
	draw_rect(Rect2(0, 0, 640, 360), Color(INK, .91))
	draw_rect(Rect2(223, 0, 417, 360), Color("#0b1d26"))
	var won = w.fresh_clear and p.stage() == 0
	var clear = w.fresh_clear and not p.last.is_empty()
	label(("CROSSING COMPLETE" if won else ("STAGE %02d   CLEAR" % (p.last.stage + 1))) if clear else "THE CROSSING", 24, 36, 10, GOLD)
	if clear:
		label("+%d cells" % p.last.earned, 23, 70, 24, WHITE)
		label("%s    /    %d kills    /    %d found" % [clock(p.last.time), p.last.kills, p.last.bonus], 25, 92, 9, DIM)
	else:
		label("Outfitter", 23, 70, 24, WHITE)
		label("Gear and companions carry forward.", 24, 92, 9, DIM)
	if clear and p.clears in [1, 3, 5]:
		label("+  " + ("Ground" if p.clears == 3 else "Flying") + " slot unlocked", 24, 116, 10, MINT)
	else:
		label("%d ground   /   %d flying" % [p.group(false).size(), p.group(true).size()], 24, 116, 10, MINT)
	draw_line(Vector2(24, 140), Vector2(204, 140), Color("#375360"))
	label("STAGE  %02d  /  %02d" % [c.number + 1, Profile.STAGES], 24, 172, 9, MINT)
	fit(c.NAMES[c.number], 23, 200, 21, 184, WHITE)
	wrapped(c.NOTES[c.number], 24, 224, 181, 10, DIM)
	if c.lap > 0:
		label("Circuit %d   ·   New pack positions" % (c.lap + 1), 24, 274, 9, GOLD)
	button(NEXT, "Start next circuit   ›" if won else ("Continue   ›" if not w.retry else "Retry stage   ›"))
	label("Stage shop", 238, 38, 20)
	label("%d cells" % p.cells, 615, 37, 15, GOLD, 2)
	for i in 3:
		button(tab_rect(i), TABS[i], i == tab)
	var prompt = "Choose an upgrade to buy it. Unspent cells carry over."
	if tab == 0:
		for i in Profile.MODULES.size():
			var m = Profile.MODULES[i]
			var maxed = p.levels[i] >= m[3]
			var locked = i in [3, 4] and p.found.is_empty()
			var tag = "Max" if maxed else ("No squad" if locked else "%d cells" % p.price(i))
			offer(card(i), m[0], m[1], tag, not maxed and not locked and p.price(i) <= p.cells, p.levels[i], m[3])
	elif tab == 1:
		for i in 4:
			var tag = "Equipped" if p.gun == i else ("Equip" if i in p.owned else "%d cells" % Profile.PRICES[i])
			offer(
				card(i),
				w.gear.NAMES[i],
				"%s   ·   %d m" % [w.gear.TIPS[i], w.RANGES[i].y],
				tag,
				i in p.owned or Profile.PRICES[i] <= p.cells,
				0,
				0,
				w.gear.TINT[i]
			)
		label("Range is the limit. Move closer for full damage.", 241, 258, 10, DIM)
		prompt = "Select a weapon to buy and equip it."
	else:
		roster()
		prompt = "Choose one active companion and one reserve to swap them."
		if selected != "":
			prompt = "Choose a highlighted companion to swap with " + w.game.model_name(selected) + "."
		var group = Profile.GROUND if pet_group == 0 else Profile.AIR
		if not group.any(func(id): return id in p.found and id not in p.team):
			prompt = "Follow the gold rings to recruit more companions."
	fit(w.hint if w.hint_left > 0 else prompt, 240, 330, 10, 372, MINT if w.hint_left > 0 else DIM)


func offer(rect, title, desc, tag, available, rank, cap, tint := MINT):
	var org = rect.position
	var hover = rect.has_point(hovered) and available
	plate(rect, Color("#26505a") if hover else PANEL)
	label(title, org.x + 10, org.y + 18, 11, WHITE)
	label(tag, rect.end.x - 9, org.y + 18, 9, GOLD if available else DIM, 2)
	fit(desc, org.x + 10, org.y + 36, 9, 166, DIM)
	if cap == 0:
		draw_rect(Rect2(org.x + 10, org.y + 47, 38, 2), tint)
	for k in cap:
		plate(Rect2(org.x + 10 + k * 23, org.y + 47, 20, 4), tint if k < rank else Color("#47616d"), 2)


func roster():
	var p = w.profile
	for i in TYPES.size():
		var title = "%s    ·    %d / %d active" % [TYPES[i], p.group(i == 1).size(), p.slots(i == 1)]
		button(group_rect(i), title, i == pet_group)
	var group = Profile.GROUND if pet_group == 0 else Profile.AIR
	for i in group.size():
		var id = group[i]
		var rect = pet_rect(i)
		var at = rect.position
		var active = id in p.team
		var known = id in p.found
		var swap = selected != "" and known and active != (selected in p.team)
		var focus = selected == id or (known and rect.has_point(hovered))
		plate(rect, Color("#225053") if swap or focus else PANEL)
		if not known:
			label("?", at.x + 21, at.y + 27, 15, Color("#65818c"), 1)
			label("Undiscovered", at.x + 41, at.y + 18, 10, DIM)
			var stage = 1 + Profile.ARRIVALS.find(id)
			label("First seen on stage %02d" % stage, at.x + 41, at.y + 32, 9, DIM)
			continue
		var model = w.game.model(id)
		var sprite = int(model.look.sprite)
		var tile = PORTRAITS.get_size() / 4.0
		var src = Rect2(Vector2(sprite % 4, sprite / 4) * tile, tile).grow(-1.0)
		draw_texture_rect_region(PORTRAITS, Rect2(at + Vector2(3, 4), Vector2(35, 35)), src)
		fit(model.name, at.x + 41, at.y + 17, 10, 89, WHITE)
		var tag = "Selected" if selected == id else ("Swap" if swap else ("Active" if active else "Reserve"))
		label(tag, rect.end.x - 6, at.y + 17, 8, MINT if active or swap else GOLD, 2)
		fit(p.ROLES[id], at.x + 41, at.y + 32, 9, 138, DIM)


func wrapped(text, x, y, width, font_size, color):
	var line = ""
	for word in text.split(" "):
		if ui_font.get_string_size(line + " " + word, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size).x > width:
			label(line, x, y, font_size, color)
			y += font_size + 4
			line = ""
		line += (" " if line != "" else "") + word
	label(line, x, y, font_size, color)


func fit(s: String, x: float, y: float, sz: int, width: int, color: Color) -> void:
	while sz > 7 and ui_font.get_string_size(s, HORIZONTAL_ALIGNMENT_LEFT, -1, sz).x > width:
		sz -= 1
	label(s, x, y, sz, color)


func clock(seconds: float) -> String:
	return "%d:%02d" % [int(roundi(seconds) / 60), roundi(seconds) % 60]


func label(s: String, x: float, y: float, sz: int, col := WHITE, align := 0, shadow := false) -> void:
	var p = Vector2(x, y)
	if align != 0:
		p.x -= ui_font.get_string_size(s, HORIZONTAL_ALIGNMENT_LEFT, -1, sz).x * (0.5 if align == 1 else 1.0)
	if shadow:
		draw_string_outline(ui_font, p, s, HORIZONTAL_ALIGNMENT_LEFT, -1, sz, 3, Color(INK, 0.9 * col.a))
	draw_string(ui_font, p, s, HORIZONTAL_ALIGNMENT_LEFT, -1, sz, col)


func plate(rect: Rect2, col: Color, radius := 4) -> void:
	var style = StyleBoxFlat.new()
	style.bg_color = col
	style.set_corner_radius_all(radius)
	draw_style_box(style, rect)


func button(rect: Rect2, s: String, primary := true) -> void:
	var c = MINT if primary else Color("#233947")
	if rect.has_point(hovered):
		c = c.lightened(0.22)
	plate(rect, c)
	var mid = rect.get_center()
	label(s, mid.x, mid.y + 3.5, 10, INK if primary else WHITE, 1)


func pin(p):
	return Vector2(21, 20) + p * (292.0 / (w.level.size * 2))


func chart():
	var s = w.sim
	var c = w.course
	draw_rect(Rect2(0, 0, 640, 360), Color(INK, .97))
	plate(Rect2(21, 20, 292, 292), Color("#0e202b"), 7)
	draw_texture_rect(c.map, Rect2(21, 20, 292, 292), false)
	for branch in [c.path] + c.forks:
		var pts = PackedVector2Array()
		for p in branch:
			pts.append(pin(p))
		draw_polyline(pts, Color(MINT if branch == c.path else GOLD, .54), 1.45, true)
	var exit_point = pin(c.goal)
	draw_circle(exit_point, 6, MINT, false, 2.1, true)
	label("Gate", exit_point.x + 13, exit_point.y + 4, 10, MINT, 0, true)
	for item in s.pickups:
		if item.kind == "medkit":
			var pos = pin(item.pos)
			draw_line(pos - Vector2(0, 3), pos + Vector2(0, 3), WHITE, 1.8)
			draw_line(pos - Vector2(3, 0), pos + Vector2(3, 0), WHITE, 1.8)
		elif item.kind == "cache":
			draw_rect(Rect2(pin(item.pos) - Vector2.ONE * 3, Vector2.ONE * 6), GOLD)
	for animal in w.squad.waiting:
		if s.pos.distance_to(animal.at) < 34:
			draw_circle(pin(animal.at), 4.6, GOLD, false, 1.6, true)
	for e in s.enemies:
		if e.awake and e.pos.distance_to(s.pos) < 28:
			draw_circle(pin(e.pos), 2.4, RED)
	var p = pin(s.pos)
	var d = s.forward()
	draw_circle(p, 7, INK)
	draw_colored_polygon(
		PackedVector2Array([p + d * 9, p - d * 5 + d.orthogonal() * 4, p - d, p - d * 5 - d.orthogonal() * 4]), WHITE
	)
	label("Green   Gate route", 25, 333, 9, MINT)
	label("Gold   Supplies", 135, 333, 9, GOLD)
	label("+   Medkit", 244, 333, 9, WHITE)
	label("STAGE  %02d / %02d    ·    PAUSED" % [c.number + 1, Profile.STAGES], 333, 45, 9, MINT)
	label(c.NAMES[c.number], 331, 78, 25)
	label("Reach the gate at the north end of the map.", 333, 98, 11, WHITE)
	wrapped(c.NOTES[c.number], 333, 119, 277, 10, DIM)
	label("%d HP     /     %s     /     %d loose cells" % [ceili(s.hp), w.gear.NAMES[w.gear.gun], s.cells], 333, 163, 10, GOLD)
	var team = w.profile.team.map(func(id): return w.game.model_name(id))
	fit("   ·   ".join(team) if team else "Solo   ·   Approach creatures to recruit them.", 333, 183, 10, 278, MINT)
	label("WASD   Move      Space   Dash      Esc / M   Map", 333, 218, 10, DIM)
	label("Left click   Shoot      Right click   Aim", 333, 236, 10, DIM)
	label("Full power to %d m   ·   Max range %d m" % [s.weapon_range.x, s.weapon_range.y], 333, 201, 9, DIM)
	button(RESUME, "Resume")
	button(RESTART, "Lose cells?" if confirm else "Restart stage", false)
	wrapped(
		(
			"Click again to lose this stage’s loose cells. Your discoveries stay."
			if confirm
			else (
				"Click Resume to recapture the pointer."
				if w.lock_denied
				else "Dash through a hit to cool your gun and charge a chain shot."
			)
		),
		333,
		311,
		273,
		9,
		RED if confirm else DIM
	)


func hud():
	var s = w.sim
	var c = w.field.reticle
	for direction in [Vector2.UP, Vector2.DOWN, Vector2.RIGHT, Vector2.LEFT]:
		var start = c + direction * 3
		draw_line(start, start + direction * 3, Color(INK, .82), 2.75, true)
		draw_line(start, start + direction * 3, WHITE, 1.25, true)
	var charge = s.counters.charged_until - s.time
	if charge > 0:
		draw_arc(c, 16, -PI / 2, -PI / 2 + TAU * charge / 3.0, 32, MINT, 1.6, true)
		label("CHAIN READY", c.x, c.y + 29, 8, MINT, 1, true)
	if w.field.marker > 0:
		var color = SKY if w.field.marker_shield else (GOLD if w.field.marker_crit else WHITE)
		for i in 4:
			var d = Vector2.from_angle(PI * .25 + i * PI / 2)
			draw_line(c + d * 5, c + d * 9, color, 1.6, true)
	if s.pistol_heat > .16:
		draw_arc(c, 12, PI * .18, PI * .82, 24, Color(INK, .91), 2.6, true)
		draw_arc(c, 12, PI * .18, PI * (.18 + .64 * s.pistol_heat), 24, RED if s.overheated else GOLD, 1.7, true)
	if s.dash_ready > 0:
		var left = s.dash_ready / s.cfg.player.dash.cooldown
		draw_arc(c, 12, -PI * .82, -PI * (.18 + .64 * left), 24, SKY, 1.5, true)
	for d in w.field.dive_warnings:
		var tip = c + d * 54
		var side = d.orthogonal() * 6
		var tail = tip - d * 5
		var wings = PackedVector2Array([tail - side, tip, tail + side])
		draw_polyline(wings, INK, 4, true)
		draw_polyline(wings, RED, 2, true)
	if s.hurt_time > 0:
		var a = angle_difference(s.yaw, s.pos.angle_to_point(s.hurt_from)) - PI / 2
		draw_arc(c, 51, a - .47, a + .47, 22, Color(RED, s.hurt_time / .35), 3.2, true)
	if s.hp < s.max_hp:
		plate(Rect2(18, 331, 96, 6), Color(INK, .9), 2)
		plate(Rect2(19, 332, 94 * s.hp / s.max_hp, 4), RED if s.hp < 36 else MINT, 1)
		label("%d HP" % ceili(s.hp), 18, 325, 9, WHITE, 0, true)
	var danger = w.course.cue(w)
	if danger != "":
		message(danger, RED)
	elif w.hint_left > 0:
		message(w.hint, w.hint_color, minf(1, w.hint_left * 4))
	elif not w.squad.closest.is_empty():
		var animal = w.squad.closest
		var spot = w.level.on_floor(animal.at, 1.85)
		if not w.field.camera.is_position_behind(spot):
			var pixel = w.field._project(spot)
			if Rect2(60, 24, 520, 294).has_point(pixel):
				label("Approach " + w.game.model_name(animal.id), pixel.x, pixel.y - 6, 9, GOLD, 1, true)
	elif s.pos.distance_to(w.course.goal) < 26 and w.level.line_of_sight(s.pos, w.course.goal):
		var spot = w.level.on_floor(w.course.goal, 7.1)
		if not w.field.camera.is_position_behind(spot):
			var pixel = w.field._project(spot)
			label("Gate", pixel.x, pixel.y, 10, MINT, 1, true)
	elif not s.firing and w.field.route_turn.is_finite() and s.time > 4:
		var err = angle_difference(s.yaw, s.pos.angle_to_point(w.field.route_turn))
		if absf(err) > 1.8 and not s.enemies.any(func(e): return e.awake and e.pos.distance_to(s.pos) < 15):
			label("‹  Gate" if err < 0 else "Gate  ›", 18 if err < 0 else 622, 182, 9, MINT, 0 if err < 0 else 2, true)


func message(note, tint, alpha := 1.0):
	if note.is_empty():
		return
	var width = ui_font.get_string_size(note, HORIZONTAL_ALIGNMENT_LEFT, -1, 10).x + 24.0
	plate(Rect2(320 - width / 2, 302, width, 23), Color(INK, 0.81 * alpha), 11)
	label(note, 320, 317, 10, Color(tint, alpha), 1)
