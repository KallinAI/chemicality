extends Control
## One contextual hint at a time. Progress, inventory and route information live off the HUD.
const A = preload("res://scripts/wilds/atlas.gd")
const HOME = A.HOME
const Park = preload("res://scripts/wilds/sanctuary.gd")
const Board = preload("res://scripts/wilds/board.gd")
var board = Board.new()
const SKY = Color("#98e9ff")
const MINT = Color("#81f4cf")
const GOLD = Color("#ffcc75")
const RED = Color("#ff8775")
const WHITE = Color("#fcfaf4")
const DIM = Color("#bdcdd1")
const INK = Color("#06131a")
const PANEL = Color("#172e39")
const START = Rect2(26, 254, 127, 32)
const WEAPON = Rect2(26, 221, 215, 23)
const NOTES = Rect2(160, 254, 81, 32)
const STORY = Rect2(540, 320, 72, 24)
const PREV = Rect2(26, 184, 28, 26)
const NEXT = Rect2(213, 184, 28, 26)
const WEST = Rect2(26, 93, 26, 21)
const EAST = Rect2(215, 93, 26, 21)
const RESUME = Rect2(352, 288, 130, 27)
const LEAVE = Rect2(491, 288, 108, 27)
const RESERVE_TRIP = Rect2(187, 270, 145, 32)
const BACK = Rect2(26, 270, 154, 32)
const LANDMARKS = [
	["Pearl grove", "Titan nest"], ["Seed pools", "Amber marsh"], ["Crater", "North rim"], ["High trail", "Roost"]
]
const SITES = [
	[Vector2(24, 41), Vector2(99, 42)],
	[Vector2(29, 48), Vector2(91, 78)],
	[Vector2(61, 56), Vector2(58, 20)],
	[Vector2(49, 52), Vector2(102, 51)]
]
var w
var shade = GradientTexture2D.new()
var ui_font: Font
var hovered = Vector2(-10, -10)
var page = 0
var retreat = false
var escape_down = false
var suggested = ""


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	ui_font = get_theme_default_font()
	shade.width = 512
	shade.height = 1
	var grad = Gradient.new()
	grad.colors = PackedColorArray([Color(INK, 0.98), Color(INK, 0.89), Color(INK, 0.0)])
	grad.offsets = PackedFloat32Array([0, 0.46, 1.0])
	shade.gradient = grad


func open_notes() -> void:
	board.prepare(w)
	page = w.zone
	w.map_from = "camp"
	w.map_tab = 1
	w.mode = "map"
	w.field._set_world_rendering(false)


func back() -> void:
	retreat = false
	if w.map_from == "field":
		w.pause_play()
	else:
		w.mode = "camp"
		w.field._set_world_rendering(true)


func controls(e: InputEvent) -> void:
	if e is InputEventMouseMotion:
		hovered = e.position
	if e is InputEventKey and e.keycode == KEY_ESCAPE and not e.echo:
		# With the pointer captured a browser may deliver only the release.
		# It can open the map, but must never close a map opened by lock loss.
		if not e.pressed and not escape_down and w.mode == "field" and OS.has_feature("web"):
			w.pause_play()
		escape_down = e.pressed
	if e is InputEventKey and e.pressed and not e.echo:
		if e.keycode == KEY_ESCAPE or (e.keycode == KEY_M and w.mode in ["field", "map"]):
			if w.mode == "map":
				back()
			elif w.mode == "field":
				page = w.zone
				retreat = false
				w.pause_play()
			elif w.mode == "camp" and not OS.has_feature("web"):
				get_tree().quit()
			return
		if w.mode == "camp":
			match e.keycode:
				KEY_A, KEY_LEFT:
					w.choose(-1)
				KEY_D, KEY_RIGHT:
					w.choose(1)
				KEY_UP:
					w.change_start(-1)
				KEY_DOWN:
					w.change_start(1)
				KEY_ENTER, KEY_SPACE:
					w.enter()
				KEY_TAB:
					open_notes()
			return
		if w.mode == "map":
			board.key(self, e.keycode)
			return
		if w.mode in ["home", "lost"] and e.keycode in [KEY_ENTER, KEY_SPACE]:
			w.camp(w.journal.last)
			return
	if w.mode == "field":
		if not (e is InputEventKey and e.keycode == KEY_ESCAPE):
			w.field._input(e)
		return
	if not e is InputEventMouseButton or not e.pressed or e.button_index != MOUSE_BUTTON_LEFT:
		return
	var p = e.position
	if STORY.has_point(p) and w.mode in ["camp", "home", "lost", "failed"]:
		w.story()
		return
	match w.mode:
		"camp":
			if PREV.has_point(p):
				w.choose(-1)
			elif NEXT.has_point(p):
				w.choose(1)
			elif WEAPON.has_point(p) and w.journal.weapons.size() > 1:
				w.gear.cycle(w)
			elif WEST.has_point(p):
				w.change_start(-1)
			elif EAST.has_point(p):
				w.change_start(1)
			elif START.has_point(p):
				w.enter()
			elif Board.WILDS.has_point(p) and w.reserve:
				w.camp(w.journal.last)
			elif NOTES.has_point(p):
				open_notes()
		"map":
			if RESUME.has_point(p):
				back()
			elif LEAVE.has_point(p) and w.map_from == "field":
				if retreat:
					retreat = false
					w.sim.abandon()
					w.finish()
				else:
					retreat = true
			else:
				board.click(self, p)
		"home", "lost":
			if BACK.has_point(p):
				w.camp(w.journal.last)
			elif RESERVE_TRIP.has_point(p) and suggested != "":
				if retry_area():
					w.camp(Park.home(suggested), suggested, w.reserve.sector, -1, w.reserve.priority)
				else:
					w.camp(Park.home(suggested), suggested, Park.next_sector(w.journal, suggested))
		"failed":
			if BACK.has_point(p):
				w.open_zone()


func _draw() -> void:
	match w.mode:
		"loading":
			draw_rect(Rect2(0, 0, 640, 360), INK)
			label("C H E M I C A L I T Y     /     T H E   W I L D S", 320, 143, 8, MINT, 1)
			label(w.reserve.title() if w.reserve else A.NAMES[w.target], 320, 185, 26, WHITE, 1)
			label("Crossing the pass…" if w.arrival >= 0 else "Setting up camp…", 320, 211, 10, DIM, 1)
			var t = Time.get_ticks_msec() / 420.0
			for i in 3:
				draw_circle(Vector2(308 + 12 * i, 236), 1.9, Color(A.COLORS[w.target], 0.6 + 0.4 * sin(t - i)))
		"failed":
			draw_rect(Rect2(0, 0, 640, 360), INK)
			label("Trail unavailable", 26, 112, 25)
			label("Couldn’t load the " + w.missing + " creature pack.", 26, 144, 11, DIM)
			label("Try again to continue this outing.", 26, 164, 10, MINT)
			button(BACK, "Try again")
			button(STORY, "Story", false)
		"camp", "switching":
			draw_camp()
		"map":
			draw_map()
		"home", "lost":
			draw_return()
		"field":
			draw_hud()


func draw_camp() -> void:
	draw_texture_rect(shade, Rect2(0, 0, 426, 360), false)
	var zone = w.zone
	var j = w.journal
	var accent = A.COLORS[zone]
	var r = w.reserve
	var tally = Park.score(j)
	var name = r.title() if r else A.NAMES[zone]
	var title = (
		"RESERVE PLAYTEST   /   SEPARATE SAVE"
		if w.reserve_preview
		else "T H E   W I L D S     /     " + Park.MILESTONES[Park.rank(tally)].to_upper()
	)
	label(title, 27, 29, 8, MINT)
	fit(name, 25, 66, 29, 275, WHITE)
	if r:
		fit(w.game.model_name(r.id) + "   ·   " + Park.RANGES[zone], 27, 84, 10, 280, accent)
	else:
		label(
			(
				"Build a home for all 30 species"
				if tally[1] == 0
				else "%d of 30 species settled     ·     %d of 90 areas restored" % [tally[1], tally[2]]
			),
			27,
			84,
			10,
			GOLD
		)
	if r or j.bases.size() > 1:
		button(WEST, "‹", false)
		button(EAST, "›", false)
		var where = Park.SECTORS[r.sector] if r else "Trailhead  %d of %d" % [j.bases.find(zone) + 1, j.bases.size()]
		label(where, 133, 107, 9, accent, 1)
	else:
		label("Dawn %d    /    %s" % [w.phase + 1, A.WEATHER[zone][int(A.weather(zone, w.phase))]], 27, 107, 10, accent)
	if r:
		fit(r.objective(w), 27, 133, 10, 292, WHITE)
		fit("Stand in a blue beam to save what you find.", 27, 150, 10, 290, MINT)
	elif w.plan_target != "":
		var dest = board.plan(j, w.plan_target)
		fit("Dawn %d   ·   %s   /   %s" % [dest.day + 1, w.game.model_name(w.plan_target), dest.where], 27, 133, 10, 280, GOLD)
		fit(board.route(j, dest.zone), 27, 150, 10, 280, MINT)
	elif zone == A.VALE and j.habitats[0] == 0:
		label("Study the moth ahead. Follow it to a pearl.", 27, 133, 10)
		label("Bring the pearl to the blue beam behind you.", 27, 150, 10, MINT)
	else:
		var cue = Park.advice(j, w.game)
		if zone != j.last or (zone != 0 and j.habitats[zone] == 0):
			cue = A.CUES[zone]
		fit(cue, 27, 133, 10, 287, WHITE)
		fit("Explore freely. Return to the blue beam to save.", 27, 150, 10, 284, MINT)
	label("TRAVEL WITH", 27, 176, 8, DIM)
	button(PREV, "‹", false)
	button(NEXT, "›", false)
	label(w.game.model_name(A.LEADS[w.selected]), 134, 201, 13, WHITE, 1)
	if w.mode == "camp" and not w.field.overlay.deploy.disabled:
		label(w.sim.attack.get("name", "") + "   ·   " + w.sim.field_skill(w.sim.companion.type), 134, 216, 8, DIM, 1)
		if j.weapons.size() > 1:
			button(WEAPON, w.gear.NAMES[w.gear.gun] + "    ›", false)
		else:
			label("Arc Pistol   ·   Find guns on the map", 134, 237, 9, DIM, 1)
		button(START, "Enter reserve" if r else "Explore")
		button(NOTES, "Sanctuary", false)
		if r:
			button(Board.WILDS, "Wild regions", false)
	else:
		label("Getting ready…", 27, 271, 10, DIM)
	label(
		"WASD   Move     Space   Dash     Esc / M   Map" if r else "Right-click to study. Esc or M toggles the map.",
		27,
		310,
		9,
		WHITE
	)
	if w.hint_left > 0:
		label(w.hint, 27, 330, 9, w.hint_color)
	elif r:
		fit("   ·   ".join(r.encounters.map(func(t): return Park.ACTS[t.kind])), 27, 330, 9, 291, GOLD)
	elif w.migrant != "":
		label(w.game.model_name(w.migrant) + " tracks on the outer trail", 27, 330, 9, GOLD)
	else:
		label("Follow a glowing arch to cross into another region.", 27, 330, 9, DIM)
	button(STORY, "Story", false)


func fit(s: String, x: float, y: float, sz: int, width: int, color: Color) -> void:
	while sz > 7 and ui_font.get_string_size(s, HORIZONTAL_ALIGNMENT_LEFT, -1, sz).x > width:
		sz -= 1
	label(s, x, y, sz, color)


func clock(seconds: float) -> String:
	return "%d:%02d" % [int(roundi(seconds) / 60), roundi(seconds) % 60]


func lines(items: Array, x: int, y: int, cols: int, max_width: int, color: Color) -> void:
	if items.is_empty():
		label("—", x, y, 10, DIM)
	for i in ceili(items.size() / float(cols)):
		fit("   ·   ".join(items.slice(i * cols, i * cols + cols)), x, y + i * 14, 10, max_width, color)


func retry_area():
	return w.mode == "lost" and w.reserve != null and w.sim.state == "dead"


func suggest_return():
	suggested = ""
	if w.victory:
		return
	if w.reserve and (retry_area() or Park.restored(w.journal, w.reserve.id) < 3):
		suggested = w.reserve.id
		return
	for id in w.trip.notes.keys() + [Park.recommend(w.journal)]:
		if Park.unlocked(w.journal, id) and Park.restored(w.journal, id) == 0:
			suggested = id
			return


func draw_return() -> void:
	draw_texture_rect(shade, Rect2(0, 0, 516, 360), false)
	var safe = w.mode == "home"
	var state = w.sim.state
	var summary = (w.reserve.title() if w.reserve else A.NAMES[w.zone]).to_upper() + "     /     " + clock(w.trip.time)
	if w.trip.places.size() > 1:
		summary = (
			"D A W N    %02d      /      %s     ·     %d regions" % [w.phase + 1, clock(w.trip.time), w.trip.places.size()]
		)
	label(summary, 27, 36, 9, MINT)
	label(
		"Great sanctuary" if w.victory else ("Back at camp" if safe else ("Turned back" if state != "dead" else "Rescued")),
		25,
		80,
		30
	)
	if w.victory:
		label("ALL 30 SPECIES HAVE A HOME", 27, 111, 11, GOLD)
		label("90 areas restored. Four nurseries filled with young.", 27, 134, 11, WHITE)
		label("All four families, trophies and lanterns are yours.", 27, 154, 11, WHITE)
		label("Look for the new beacon at camp.", 27, 188, 11, MINT)
		label("Keep exploring or try the optional challenges.", 27, 209, 10, DIM)
		for i in 4:
			board.portrait(self, A.MIGRANTS[i], Vector2(51 + i * 58, 244), 1.32)
	elif w.reserve:
		var work = 0
		for mask in w.trip.work.values():
			work += Park.bits(mask)
		var status = "RESERVE WORK SAVED" if safe else "UNSAVED WORK LOST"
		if work == 0:
			status = "NO NEW CHALLENGES COMPLETED"
		label(status, 27, 109, 9, GOLD if safe else RED)
		var id = w.reserve.id
		var title = w.game.model_name(id)
		label(
			"%s   ·   %d challenges this trip   ·   %d of 3 areas restored" % [title, work, Park.restored(w.journal, id)],
			27,
			130,
			10,
			WHITE
		)
		if w.changes.has("A new resident"):
			label(title + " has moved in!", 27, 163, 16, MINT)
			board.portrait(self, id, Vector2(298, 178), 2.75)
		elif not safe:
			label("Previously saved challenges are safe.", 27, 164, 10, DIM)
		elif work == 0:
			label("Open the map with Esc to choose a clearing.", 27, 164, 10, DIM)
		var new_items = w.changes.filter(func(x): return x != "A new resident")
		if not new_items.is_empty():
			lines(new_items, 27, 197, 2, 277, WHITE)
		var next = Park.advice(w.journal, w.game)
		if retry_area():
			next = "Take one win home before risking a second."
			if w.reserve.priority >= 0:
				next = w.reserve.encounters[w.reserve.priority].retry_tip()
		elif suggested == id:
			next = Park.REWARDS[Park.next_sector(w.journal, suggested)]
			next = "Next reward   ·   " + next
		fit(next, 27, 251, 10, 340, MINT)
	else:
		normal_return(safe)
	button(BACK, "Keep exploring" if w.victory else "Next dawn", suggested == "")
	if retry_area():
		button(RESERVE_TRIP, "Retry this area", true)
	elif suggested != "":
		var next = Park.SHORT[Park.next_sector(w.journal, suggested)]
		button(
			RESERVE_TRIP,
			(
				"Visit " + next.to_lower() + " grounds"
				if suggested == w.trip.species and next != "Crossing"
				else ("Visit crossing" if suggested == w.trip.species else "Settle " + w.game.model_name(suggested))
			)
		)
	button(STORY, "Story", false)
	if not w.write_ok:
		label("Couldn’t save to this device. Keep the game open.", 27, 331, 9, RED)
	elif not w.reserve and not w.victory:
		fit(Park.advice(w.journal, w.game), 27, 330, 10, 365, MINT)


func normal_return(safe):
	label("BROUGHT HOME" if safe else "LEFT BEHIND", 27, 109, 8, GOLD if safe else RED)
	lines(w.bag + w.trip.found.map(func(n): return w.gear.NAMES[n]), 27, 127, 4, 300, WHITE)
	var seen = []
	for id in w.trip.notes:
		seen.append(w.game.model_name(id))
	if seen.size() > 8:
		seen = seen.slice(0, 7) + ["%d more" % (seen.size() - 7)]
	label("FIELD NOTES KEPT", 27, 172, 8, MINT)
	lines(seen, 27, 190, 4, 303, WHITE)
	if w.changes.size() > 0:
		label("NEW AT CAMP", 27, 221, 8, GOLD)
		var additions = w.changes
		if additions.size() > 6:
			additions = additions.slice(0, 5) + ["%d more in your journal" % (additions.size() - 5)]
		lines(additions, 27, 238, 3, 355, WHITE)
	else:
		label("%d species recorded    ·    %d safe returns" % [w.journal.notes.size(), w.journal.returns], 27, 238, 10, DIM)


func map_pos(p: Vector2) -> Vector2:
	return Vector2(42, 47) + p * 2.18


func draw_map() -> void:
	draw_rect(Rect2(0, 0, 640, 360), Color(INK, 0.95))
	board.paint(self)
	button(
		RESUME, "Resume   ·   Esc" if w.map_from == "field" else "Back to camp", w.map_from == "field" or w.map_tab in [0, 4]
	)
	if w.map_from == "field":
		var confirm = "Lose work?" if w.reserve else "Leave finds?"
		button(LEAVE, confirm if retreat else "Retreat", false)
		var message = (
			"Click again to leave your pack behind." if retreat else "Your notes survive. Retreat leaves your pack behind."
		)
		if w.reserve:
			message = "Confirm to lose this trip’s challenges." if retreat else "Retreat discards work from this trip."
		if w.lock_denied and not retreat:
			message = "Press Esc or click Resume to continue."
		label(message, 352, 333, 8, RED if retreat else DIM)


func terrain() -> void:
	var z = w.zone
	var s = w.sim
	var first = w.pearl_step()
	draw_texture_rect(w.map_image, Rect2(42, 47, 265.96, 265.96), false)
	w.gear.draw_cases(self, map_pos)
	if w.migrant != "":
		var route = A.ROAM[z]
		for i in range(1, route.size()):
			draw_dashed_line(map_pos(route[i - 1]), map_pos(route[i]), Color(SKY, 0.67), 1.3, 3.0)
	for i in 2:
		var here = map_pos(A.PORTS[z][i])
		var next = A.neighbor(z, i)
		draw_circle(here, 4, A.COLORS[next], false, 1.7, true)
		label(A.NAMES[next], here.x, here.y - 9 if A.PORTS[z][i].y < 80 else here.y + 15, 9, A.COLORS[next], 1, true)
		var at = map_pos(SITES[z][i])
		label(LANDMARKS[z][i], at.x, at.y, 8, GOLD, 1, true)
	if w.calf != "" and not w.trip.families.has(w.calf):
		var den = map_pos(A.REFUGES[z])
		label(A.REFUGE_NAMES[z], den.x, den.y, 9, MINT, 1, true)
	for f in w.loot:
		if w.benefits[0] or f.at.distance_to(s.pos) < 24:
			draw_circle(map_pos(f.at), 2.6, f.color)
	var home = map_pos(HOME)
	draw_circle(home, 5, MINT, false, 1.5, true)
	label("Camp", home.x, home.y + 17, 9, MINT, 1, true)
	if first:
		draw_circle(map_pos(first.at), 8, GOLD, false, 1.4, true)
	var me = map_pos(s.pos)
	var dir = s.forward()
	draw_circle(me, 6, INK)
	draw_colored_polygon(
		PackedVector2Array([me + dir * 8, me - dir * 4 + dir.orthogonal() * 4, me - dir, me - dir * 4 - dir.orthogonal() * 4]),
		WHITE
	)
	label("N", 47, 71, 8, DIM, 1)
	draw_line(Vector2(47, 76), Vector2(47, 88), DIM, 1.0, true)
	label("Pass through an arch to explore farther.", 175, 328, 9, DIM, 1)
	label(A.NAMES[z], 351, 75, 22)
	label(A.WEATHER[z][int(A.weather(z, w.phase))] + "    ·    " + clock(w.trip.time + s.time), 352, 94, 9, A.COLORS[z])
	if first:
		fit(first.text, 352, 118, 10, 263, GOLD)
	elif w.plan_target != "":
		var dest = board.plan(w.journal, w.plan_target)
		var clue = dest.where if z == dest.zone else "Cross to " + A.NAMES[dest.zone]
		fit(w.game.model_name(w.plan_target) + "   ·   " + clue, 352, 118, 10, 263, WHITE)
	else:
		fit(A.CUES[z], 352, 118, 10, 263, WHITE)
	if first:
		label("Gold circle on the map", 352, 135, 9, DIM)
	elif w.calf != "" and not w.trip.families.has(w.calf):
		label("Small tracks    /    " + A.REFUGE_NAMES[z], 352, 135, 9, MINT)
	elif w.migrant != "" and w.trip.notes.has(w.migrant) and not w.trip.families.has(w.migrant):
		label("Calf tracks    /    " + A.NAMES[A.neighbor(z, 1)], 352, 135, 9, GOLD)
	elif w.migrant != "":
		label("Blue trail    /    " + w.game.model_name(w.migrant), 352, 135, 9, SKY)
	elif w.restored:
		fit(A.RESTORED[z], 352, 135, 9, 254, MINT)
	if board.can_switch(w):
		board.loadout(self)
	else:
		fit("IN YOUR PACK   ·   " + w.gear.NAMES[w.gear.gun], 352, 158, 8, 254, GOLD)
	lines(w.bag + w.trip.found.map(func(n): return w.gear.NAMES[n]), 352, 175, 4, 252, WHITE)
	label("WASD    Move          Space    Dash", 352, 226, 9, DIM)
	label("Left-click    Fire       Hold right-click    Study", 352, 241, 9, DIM)
	label("Stand in any blue beam to keep your finds.", 352, 265, 10, MINT)


func history() -> void:
	label("Recent outings", 28, 82, 19)
	label("DURATION", 30, 109, 8, DIM)
	label("TRAILHEAD", 110, 109, 8, DIM)
	label("AREAS", 246, 109, 8, DIM)
	label("NOTES", 324, 109, 8, DIM)
	label("FINDS", 394, 109, 8, DIM)
	label("RETURN", 472, 109, 8, DIM)
	var message = "Bring home two different habitat samples in one trip to light the camp lanterns."
	if w.journal.lanterns >= 2:
		message = "%d camp lanterns lit    ·    Most finds in one trip    %d" % [w.journal.lanterns, w.journal.best]
	fit(message, 29, 322, 9, 304, MINT)
	var rows = w.journal.history
	if rows.is_empty():
		label("Your first outing will appear here when you return.", 30, 141, 10, WHITE)
	for i in mini(rows.size(), 8):
		var run = rows[rows.size() - 1 - i]
		if not run is Dictionary or not run.get("places") is Array or run.places.is_empty():
			continue
		var y = 130 + i * 19
		label(clock(run.seconds), 30, y, 10)
		var id = run.get("species", "")
		var trail = Park.RESERVES[Park.SPECIES.find(id)] if id in Park.SPECIES else A.NAMES[int(run.places[0])]
		fit(trail, 110, y, 10, 128, WHITE)
		label(str(run.plots if id in Park.SPECIES else run.places.size()), 247, y, 10)
		label(str(run.notes.size()), 325, y, 10)
		label(str(run.items.size()), 395, y, 10)
		label("Home" if run.safe else "Pack lost", 472, y, 10, MINT if run.safe else RED)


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


func draw_hud() -> void:
	var field = w.field
	var sim = w.sim
	var focused = w.focused
	var titan = w.titan
	var level = w.level
	var game = w.game
	var survey = w.survey
	var hint = w.hint
	var hint_color = w.hint_color
	var hint_left = w.hint_left
	var bag = w.bag
	var in_danger = w.in_danger
	var c = field.reticle
	var has_subject = not focused.is_empty() and not sim.firing
	var task = w.reserve.encounters[w.reserve.priority] if w.reserve and w.reserve.priority >= 0 else null
	if task and task.focus > 0:
		draw_arc(c, 15, -PI * .5, -PI * .5 + TAU * task.focus, 48, MINT, 1.65, true)
	var col = MINT if has_subject or (task and task.lock >= 0) else WHITE
	for direction in [Vector2.UP, Vector2.DOWN, Vector2.RIGHT, Vector2.LEFT]:
		var start = c + direction * (7 if has_subject else 3)
		draw_line(start, start + direction * 3, Color(INK, 0.85), 2.7, true)
		draw_line(start, start + direction * 3, col, 1.2, true)
	draw_circle(c, 0.95, col)
	if field.marker > 0:
		for i in 4:
			var d = Vector2.from_angle(PI * 0.25 + i * PI / 2)
			draw_line(c + d * 5, c + d * 9, GOLD if field.marker_crit else WHITE, 1.5, true)
	if sim.pistol_heat > 0.15:
		draw_arc(c, 12, PI * 0.18, PI * 0.82, 24, Color(INK, 0.9), 2.2, true)
		draw_arc(c, 12, PI * 0.18, PI * (0.18 + 0.64 * sim.pistol_heat), 24, RED if sim.overheated else GOLD, 1.5, true)
	if sim.dash_ready > 0:
		draw_arc(c, 12, -PI * 0.82, -PI * 0.82 + PI * 0.64 * clampf(1.0 - sim.dash_ready / 1.3, 0, 1), 20, SKY, 1.5, true)
	if sim.hurt_time > 0:
		var angle = angle_difference(sim.yaw, (sim.hurt_from - sim.pos).angle()) - PI / 2
		draw_arc(Vector2(320, 180), 51, angle - 0.45, angle + 0.45, 22, Color(RED, sim.hurt_time / 0.35), 3, true)
	if sim.hp < sim.max_hp or in_danger > 0:
		var hp_color = MINT if sim.hp >= 35 else RED
		plate(Rect2(18, 332, 96, 5), Color(INK, 0.9), 2)
		plate(Rect2(19, 333, 94 * sim.hp / sim.max_hp, 3), hp_color, 1)
		label("%d HP" % ceili(sim.hp), 18, 327, 9, WHITE, 0, true)
	if (
		not titan.is_empty()
		and titan.awake
		and titan.hp > 0
		and sim.pos.distance_to(titan.pos) < 23
		and level.line_of_sight(sim.pos, titan.pos)
	):
		label("T I T A N" if w.zone == 0 else "C I N D E R    B U L L", 320, 23, 8, WHITE, 1, true)
		plate(Rect2(255, 28, 130, 3), INK, 1)
		plate(Rect2(255, 28, 130 * titan.hp / titan.max_hp, 3), RED, 1)
	if has_subject:
		if focused.fear <= 0:
			if not focused.noted and survey > 0:
				draw_arc(c, 15, -PI * 0.5, -PI * 0.5 + TAU * minf(1.0, survey / w.focus_time()), 48, MINT, 1.65, true)
			if not focused.noted and hint_left <= 0:
				var help = "Hold right-click to study" if survey == 0 else "Observing…"
				if focused.id == w.calf:
					help = (
						"Step within 12 m"
						if sim.pos.distance_to(focused.at) > 12
						else ("Stand still and hold right-click" if survey <= 0 else "Gaining trust…")
					)
				label(help, c.x, c.y + 30, 9, MINT, 1, true)
			elif focused.noted and hint_left <= 0 and w.aimed_at_wildlife():
				label(game.model_name(focused.id), c.x, c.y + 30, 9, MINT, 1, true)
	var exit_point = w.nearest_return()
	if sim.pos.distance_to(exit_point) < 2.65:
		var held = sim.extract_progress if exit_point == w.home() else w.reserve.pickup_time
		label("Heading home", 320, 284, 10, WHITE, 1, true)
		plate(Rect2(264, 291, 112, 3), INK)
		plate(Rect2(264, 291, 112 * minf(1.0, held / sim.cfg.extract_seconds), 3), MINT)
	elif w.gate >= 0:
		var dest = A.neighbor(w.zone, w.gate)
		label("Cross to " + w.destination(w.gate), 320, 308, 11, A.COLORS[dest], 1, true)
	elif w.reserve and reserve_cue(task):
		pass
	elif hint_left > 0:
		message(hint, hint_color, clampf(hint_left * 3.0, 0, 1))
	elif in_danger <= 0 and not w.reserve and not has_subject and not sim.firing:
		var first = w.pearl_step()
		if first and not w.PEARL in bag:
			var angle = angle_difference(sim.yaw, sim.pos.angle_to_point(first.at))
			if sim.time < 4 or (absf(angle) > 1.05 and sim.pos.distance_to(first.at) > 8):
				message(turn(first.text, angle), MINT)
	if (
		(
			(not w.reserve and (not bag.is_empty() or not w.trip.found.is_empty()))
			or (w.reserve and w.reserve.pickup_at.is_finite() and not w.reserve.trail.goal.is_finite())
		)
		and in_danger <= 0
		and not has_subject
		and not (task and not task.done)
		and w.gate < 0
		and hint_left <= 0
	):
		var direction = angle_difference(sim.yaw, sim.pos.angle_to_point(exit_point))
		var dest = level.on_floor(exit_point, 5.1)
		if absf(direction) < 0.48 and not field.camera.is_position_behind(dest):
			var p = field._project(dest)
			if p.y > 36 and p.y < 220 and sim.pos.distance_to(exit_point) > 5:
				label("Return" if w.reserve else "Camp", p.x, p.y - 7, 8, MINT, 1, true)
		elif in_danger <= 0 and sim.pos.distance_to(exit_point) > 10:
			var left = direction < 0
			var home_label = "Return" if w.reserve else "Camp"
			label(
				"‹  " + home_label if left else home_label + "  ›",
				16 if left else 624,
				183,
				8,
				Color(MINT, 0.85),
				0 if left else 2,
				true
			)


func message(note, tint, alpha := 1.0):
	if note.is_empty():
		return
	var width = ui_font.get_string_size(note, HORIZONTAL_ALIGNMENT_LEFT, -1, 10).x + 24.0
	plate(Rect2(320 - width / 2, 302, width, 23), Color(INK, 0.81 * alpha), 11)
	label(note, 320, 317, 10, Color(tint, alpha), 1)


func turn(note, delta):
	if absf(delta) < .78:
		return note
	return "‹   " + note if delta < 0 else note + "   ›"


func reserve_cue(task):
	var r = w.reserve
	var trail = r.trail
	var s = w.sim
	# Only one active cue. Immediate danger and live timers take precedence
	# over announcements. A new target should never wear the previous hint.
	if not r.storm.is_empty() and s.pos.distance_to(r.storm.point) < r.storm.radius and not r.sheltered:
		message("Move out of the red ring", RED)
		return true
	if task and not task.done:
		var evade = task.strike.cue(s.pos)
		if evade != "":
			message(evade, RED)
			return true
		if not task.warning.is_empty() and s.pos.distance_to(task.warning.at) < task.warning.radius:
			message("Move out of the red ring", RED)
			return true
	if r.blooms.any(func(f): return f.aimed):
		message("Shoot the bloom to stun enemies in its ring", SKY)
		return true
	if task and not task.done:
		var timed = task.kind in [1, 3, 4, 5, 9, 13] and (task.left > 0 or task.kind == 3)
		timed = timed or task.echo_until > task.elapsed
		if w.hint_left > 1.3 and not timed:
			return false
		if not trail.goal.is_finite() or trail.goal == task.center or w.in_danger > 0:
			var note = task.status(w)
			var target = task.destination(w)
			if target.is_finite() and s.pos.distance_to(target) > 3:
				note = turn(note, angle_difference(s.yaw, s.pos.angle_to_point(target)))
			if task.elapsed < 1.8 and Park.mask(w.journal, r.id, r.sector) & (1 << task.slot):
				note = "Already saved   ·   " + Park.ACTS[task.kind]
			message(note, r.COLORS[task.slot])
			return true
	if w.hint_left > 0:
		return false
	if w.in_danger > 0 or s.firing:
		return true
	if trail.goal.is_finite():
		var delta = trail.bearing(w)
		if absf(delta) > .78 or trail.age < 2.2:
			message(turn(trail.title, delta), GOLD)
	elif trail.glimpse >= 0 and trail.watching > .3 and trail.watching < 2.4:
		var i = trail.glimpse
		var alpha = minf(1, minf(trail.watching - .3, 2.4 - trail.watching) * 4.5)
		message(Park.ACTS[r.encounters[i].kind], r.COLORS[i], alpha)
	return true
