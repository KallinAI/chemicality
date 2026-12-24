extends RefCounted
## The sanctuary lives in camp and in the pause journal. Travel planning is
## only available at camp, so a field trip can never be silently discarded.
const A = preload("res://scripts/wilds/atlas.gd")
const Park = preload("res://scripts/wilds/sanctuary.gd")
const Reserve = preload("res://scripts/wilds/reserve.gd")
const Art = preload("res://scripts/art.gd")
const Visuals = preload("res://scripts/visuals.gd")
const TABS = ["Map", "Sanctuary", "Wildlife", "Habitats", "Outings"]
const ACTION = Rect2(490, 288, 120, 27)
const OPTION = Rect2(26, 316, 270, 24)
const WILDS = Rect2(261, 254, 103, 32)
const LOADOUT = Rect2(307, 248, 304, 25)
const PACK = Rect2(348, 144, 267, 22)
const EVENTS = [
	"Dodge salt to keep your weapon cool.",
	"Leave the flood ring before the surge.",
	"Dash clear of falling embers.",
	"Run with the wind to recharge dashes."
]
const MINT = Color("#81f4cf")
const SKY = Color("#98e9ff")
const DIM = Color("#bdcdd1")
const GOLD = Color("#ffcc75")
const WHITE = Color("#fcfaf4")
const INK = Color("#06131a")
const PANEL = Color("#172e39")
var index = 0
var sector = 0
var extra = false


func prepare(w):
	extra = false
	index = Park.SPECIES.find(w.reserve.id if w.reserve else Park.recommend(w.journal))
	sector = w.reserve.sector if w.reserve else Park.next_sector(w.journal, Park.SPECIES[index])


func tab(i):
	return Rect2(26 + i * 90, 18, 85, 24)


func tile(i):
	return Rect2(26 + i * 149, 103, 141, 92)


func badge(i):
	return Rect2(26 + (i % 6) * 48, 87 + (i / 6) * 43, 44, 39)


func row(i):
	return Rect2(315, 134 + i * 28, 295, 25)


func region(i):
	return Rect2(26, 55 + i * 51, 212, 47)


func select(w, i):
	index = posmod(i, 30)
	sector = Park.next_sector(w.journal, Park.SPECIES[index])


func key(ui, keycode):
	var w = ui.w
	var shift = -1 if keycode in [KEY_LEFT, KEY_UP] else 1
	if keycode == KEY_TAB:
		w.map_tab = posmod(w.map_tab + 1, TABS.size())
		extra = false
	elif keycode in [KEY_LEFT, KEY_RIGHT, KEY_UP, KEY_DOWN]:
		if w.map_tab == 2:
			select(w, index + shift * (6 if keycode in [KEY_UP, KEY_DOWN] else 1))
		elif w.map_tab == 3:
			ui.page = posmod(ui.page + shift, 4)
	elif keycode == KEY_ENTER and w.map_from == "camp":
		action(ui)


func click(ui, p):
	var w = ui.w
	ui.retreat = false
	for i in TABS.size():
		if tab(i).has_point(p):
			w.map_tab = i
			extra = false
			return
	if ACTION.has_point(p) and w.map_from == "camp":
		action(ui)
		return
	match w.map_tab:
		0:
			if can_switch(w) and (LOADOUT if w.reserve else PACK).has_point(p):
				w.gear.cycle(w)
				return
			if w.reserve:
				var marker = destination(w, p)
				if marker:
					w.reserve.trail.choose(w, marker.at, marker.title)
					w.hint_left = 0
		1:
			if OPTION.has_point(p):
				extra = not extra
			elif not extra:
				for i in 4:
					if tile(i).has_point(p):
						w.map_tab = 3
						ui.page = i
		2:
			for i in 30:
				if badge(i).has_point(p):
					select(w, i)
			for i in 3:
				if row(i).has_point(p):
					sector = i
		3:
			for i in 4:
				if region(i).has_point(p):
					ui.page = i


func trailhead(j, z):
	for at in [z, A.neighbor(z, 0), A.neighbor(z, 1), 0]:
		if at in j.bases:
			return at
	return 0


func route(j, z):
	var start = trailhead(j, z)
	if start == z:
		return "Start at " + A.NAMES[z] + "."
	if start == 0 and z == 2:
		return "Vale › Tideglass Fen › Ember Basin"
	return A.NAMES[start] + " › " + A.NAMES[z]


func plan(j, id):
	if j.notes.has(id) and j.habitats[Park.home(id)] == 0:
		return {"zone": Park.home(id), "where": A.STAPLES[Park.home(id)], "day": j.visits}
	return Park.forecast(id, j.visits)


func action(ui):
	var w = ui.w
	if w.map_from != "camp":
		return
	var j = w.journal
	match w.map_tab:
		1:
			w.map_tab = 2
			select(w, Park.SPECIES.find(Park.recommend(j)))
		2:
			var id = Park.SPECIES[index]
			if Park.unlocked(j, id):
				w.camp(Park.home(id), id, sector)
			else:
				var dest = plan(j, id)
				w.plan_target = id
				w.camp(trailhead(j, dest.zone), "", 0, dest.day)
		3:
			w.plan_target = ""
			w.camp(trailhead(j, ui.page))


func paint(ui):
	var w = ui.w
	for i in TABS.size():
		ui.button(tab(i), TABS[i], w.map_tab == i)
	ui.label("D A W N    %02d" % (w.phase + 1), 607, 34, 9, DIM, 2)
	match w.map_tab:
		0:
			if w.reserve:
				reserve_map(ui)
			else:
				ui.terrain()
		1:
			if extra:
				mastery(ui)
			else:
				overview(ui)
			ui.button(OPTION, "‹  Sanctuary goals" if extra else "Optional challenges   ›", false)
		2:
			wildlife(ui)
		3:
			habitats(ui)
		4:
			ui.history()
	if w.map_from == "camp" and w.map_tab in [1, 2, 3]:
		var titles = [
			"",
			"View wildlife",
			"Visit reserve" if Park.unlocked(w.journal, Park.SPECIES[index]) else "Plan outing",
			"Set trailhead"
		]
		ui.button(ACTION, titles[w.map_tab])


func portrait(ui, id, where, scale, known = true):
	var cd = ui.w.game.model(id)
	var t = Time.get_ticks_msec() / 1000.0
	if not known:
		# Draw the actual silhouette, including wings and tails, without
		# disclosing the species' colours before the first observation.
		var look = Art.Evolution.appearance(cd, 1)
		var atlas = look.get("atlas", "")
		var texture = Visuals.texture(atlas) if atlas != "" else null
		var cell = Rect2()
		if Art.DrawnAnimation.available(cd):
			texture = Visuals.texture(cd.animation.atlas)
			if texture:
				cell = Art.DrawnAnimation.region(cd, 1, 0)
		elif texture:
			cell = Art.Motion.region(texture, look)
		if texture != null and cell.has_area():
			var rect = Rect2(where - Vector2.ONE * 16 * scale, Vector2.ONE * 32 * scale)
			ui.draw_texture_rect_region(texture, rect, cell, Color(.34, .43, .48, .91))
			return
	Art.creature(ui, where, cd, scale, Vector2.RIGHT, t, 0, 1.0 if known else .18)


func overview(ui):
	var w = ui.w
	var j = w.journal
	var tally = Park.score(j)
	var rank = Park.rank(tally)
	ui.label(Park.MILESTONES[rank], 25, 72, 21)
	var milestones = [
		"Settle 3 species to grow a wildlife haven.",
		"Settle 15 species and grow 3 nurseries to reach the next rank.",
		"Complete all seven goals to finish your sanctuary.",
		"Every species has a home. Keep exploring or try optional challenges."
	]
	ui.label(milestones[rank], 27, 91, 10, DIM)
	if rank < 2:
		ui.label("Complete all seven goals to win.", 609, 91, 9, MINT, 2)
	ui.label("SANCTUARY   %d / 4" % (rank + 1), 608, 70, 9, GOLD, 2)
	for i in 4:
		var rect = tile(i)
		var p = rect.position
		var c = A.COLORS[i]
		var known = i in j.seen
		ui.plate(rect, PANEL.lightened(.12) if rect.has_point(ui.hovered) else PANEL, 4)
		var region_type = w.game.region(A.IDS[i]).type
		var crop = Rect2(p + Vector2(3, 3), Vector2(135, 44))
		var tint = Color.WHITE if known else Color(.44, .49, .54, 1)
		Visuals.biome(ui, crop, region_type, tint)
		var residents = Park.group(i).filter(func(id): return Park.restored(j, id) > 0)
		if not residents.is_empty():
			portrait(ui, residents.back(), p + Vector2(69, 31), 1.28)
		elif not known:
			ui.label("Undiscovered", p.x + 70, p.y + 28, 9, WHITE, 1, true)
		ui.label(A.NAMES[i] + "   ›", p.x + 8, p.y + 62, 11, c)
		ui.label(["Empty habitat", A.GROWTH[i], "Nursery"][j.habitats[i]], p.x + 8, p.y + 80, 9, WHITE)
		ui.label("%d/%d" % [residents.size(), Park.group(i).size()], p.x + 132, p.y + 80, 9, MINT, 2)
	for i in 7:
		var x = 26 + (i % 4) * 149
		var y = 215 + (i / 4) * 28

		var col = GOLD if tally[i] == Park.TOTALS[i] else WHITE
		ui.label(Park.SCORE_LABELS[i], x, y, 9, DIM)
		ui.label("%d/%d" % [tally[i], Park.TOTALS[i]], x + 140, y, 9, col, 2)
		ui.plate(Rect2(x, y + 6, 140, 2), PANEL, 1)
		if tally[i]:
			ui.plate(Rect2(x, y + 6, 140.0 * tally[i] / Park.TOTALS[i], 2), MINT, 1)
	ui.label("FREE EXPLORATION" if j.won else "NEXT", 27, 275, 8, MINT)
	ui.fit(Park.advice(j, w.game), 27, 293, 10, 315, WHITE)


func mastery(ui):
	var w = ui.w
	var j = w.journal
	ui.label("Optional challenges", 25, 76, 21)
	ui.label("Keep exploring after the sanctuary is complete. These goals are yours to choose.", 27, 96, 10, DIM)
	var guides = Park.bits(j.guides) + Park.bits(j.guides >> 3) + Park.bits(j.guides >> 6)
	var rows = [
		["Every angle", "Complete all three challenges in an area. Separate returns count.", Park.mastery(j), 90],
		["Long way home", "Complete two challenges in each of a species’ three areas on one trip.", j.circuits.size(), 30],
		["Eight companions", "Bring home a reserve challenge with each companion.", guides, 8]
	]
	for i in 3:
		var y = 108 + i * 52
		ui.plate(Rect2(26, y, 584, 47), PANEL)
		ui.label(rows[i][0], 38, y + 18, 12, MINT)
		ui.label(rows[i][1], 38, y + 36, 9, WHITE)
		ui.label("%d / %d" % rows[i].slice(2), 594, y + 29, 15, GOLD, 2)
	for i in 8:
		var id = A.LEADS[i]
		var x = 42 + i * 38
		portrait(ui, id, Vector2(x, 287), 1.08)
		ui.draw_circle(Vector2(x, 305), 2.8, GOLD if j.guides & (1 << i) else PANEL)
	ui.label("Gold marks a companion’s first success.", 350, 275, 9, DIM)


func wildlife(ui):
	var w = ui.w
	var j = w.journal
	ui.label("Field guide", 26, 72, 18)
	ui.label("%d / 30 recorded" % Park.sightings(j), 309, 71, 9, MINT, 2)
	for i in 30:
		var id = Park.SPECIES[i]
		var rect = badge(i)
		var selected = i == index
		var known = j.notes.has(id) or w.trip.notes.has(id)
		var n = Park.restored(j, id)
		var bg = PANEL if known else Color("#11252e")
		if selected:
			ui.plate(rect.grow(1.5), MINT, 5)
		ui.plate(rect, bg.lightened(.12) if selected or rect.has_point(ui.hovered) else bg)
		portrait(ui, id, rect.get_center() + Vector2(0, 1), 1.18, known)
		if n:
			for k in n:
				ui.draw_circle(rect.position + Vector2(16 + k * 6, 35), 1.6, GOLD if n == 3 else MINT)
		elif Park.unlocked(j, id):
			ui.draw_circle(rect.position + Vector2(38, 6), 2.25, SKY)
	ui.label("Blue   Reserve open       Green   Settled       Gold   Restored", 26, 322, 9, DIM)
	var id = Park.SPECIES[index]
	var z = Park.home(id)
	var title = w.game.model_name(id)
	var tint = A.COLORS[z]
	var unlocked = Park.unlocked(j, id)
	ui.label(title, 324, 75, 19)
	ui.label(Park.RANGES[z] if unlocked else A.NAMES[z], 325, 93, 10, tint)
	portrait(ui, id, Vector2(562, 90), 2.65, j.notes.has(id) or w.trip.notes.has(id))
	if unlocked:
		ui.label(Park.RESERVES[index], 325, 119, 12, WHITE)
		var note = (
			"Circuit complete"
			if j.circuits.has(id)
			else ("Resident" if Park.restored(j, id) > 0 else "Restore any area to settle")
		)
		ui.label(note, 609, 118, 8, GOLD if j.circuits.has(id) else DIM, 2)
		for i in 3:
			var rect = row(i)
			var mask = Park.mask(j, id, i)
			var n = Park.bits(mask)
			var col = MINT if i == sector else WHITE
			ui.plate(rect, PANEL.lightened(.1) if i == sector or rect.has_point(ui.hovered) else PANEL)
			if i == sector:
				ui.draw_rect(Rect2(rect.position, Vector2(3, 25)), MINT)
			ui.label(Park.SECTORS[i], 326, rect.position.y + 16, 10, col)
			ui.label(
				["Open", "In progress", "Restored", "Mastered"][n], 553, rect.position.y + 16, 9, GOLD if n == 3 else DIM, 2
			)
			for k in 3:
				ui.draw_circle(Vector2(569 + k * 14, rect.position.y + 12), 3.3, Reserve.COLORS[k] if mask & (1 << k) else INK)
		ui.label("CHOOSE TWO    /    RETURN TO THE BLUE BEAM", 326, 230, 8, MINT)
		for k in 3:
			var act = Reserve.ACTIVITIES[index][sector][k]
			var done = Park.mask(j, id, sector) & (1 << k)
			ui.label(
				Park.ACTS[act] + ("   ·   Done" if done else ""), 327 + (k % 2) * 143, 245 + (k / 2) * 14, 9, Reserve.COLORS[k]
			)
		ui.fit(Park.REWARDS[sector], 325, 278, 9, 282, GOLD)
	else:
		var dest = plan(j, id)
		ui.fit(Park.lock_reason(j, id), 324, 133, 11, 285, GOLD)
		ui.label("DAWN %d    /    %s" % [dest.day + 1, A.NAMES[dest.zone].to_upper()], 325, 162, 9, tint)
		ui.label(route(j, dest.zone), 325, 180, 10, WHITE)
		ui.fit(
			(
				dest.where
				+ "   ·   "
				+ ("Hold right-click to study." if not j.notes.has(id) else "Bring your find back to the beam.")
			),
			325,
			198,
			10,
			284,
			DIM
		)
		if id in A.MIGRANTS and dest.where == "Blue trail":
			var next = A.neighbor(dest.zone, 1)
			ui.fit("Study the adult, then cross to " + A.NAMES[next] + ".", 325, 225, 10, 285, SKY)
			ui.fit("Stand still near the calf at " + A.REFUGE_NAMES[next] + ".", 325, 242, 10, 285, WHITE)
			ui.label("Study it within 12 m and bring its gift home.", 325, 259, 10, WHITE)
		else:
			ui.label("TO OPEN THE RESERVE", 325, 227, 8, MINT)
			ui.fit("Record the species and bring home a " + A.STAPLES[z].to_lower() + ".", 325, 244, 10, 283, WHITE)
			ui.fit(A.CUES[z], 325, 262, 9, 284, DIM)


func habitats(ui):
	var w = ui.w
	var j = w.journal
	for i in 4:
		var rect = region(i)
		var p = rect.position
		var col = A.COLORS[i]
		ui.plate(rect, PANEL.lightened(.09) if ui.page == i or rect.has_point(ui.hovered) else PANEL)
		Visuals.biome(ui, Rect2(p + Vector2(4, 4), Vector2(56, 41)), w.game.region(A.IDS[i]).type)
		if ui.page == i:
			ui.draw_rect(Rect2(p, Vector2(3, 49)), col)
		ui.label(A.NAMES[i], p.x + 70, p.y + 20, 11, col)
		ui.label(
			"Trailhead open" if i in j.bases else ("Visited" if i in j.seen else "Undiscovered"), p.x + 70, p.y + 36, 9, WHITE
		)
	var z = ui.page
	var c = A.COLORS[z]
	ui.label(A.NAMES[z], 261, 79, 20)
	ui.label(route(j, z), 262, 98, 10, c)
	var count = Park.residents(j, z)
	ui.label(A.GROWTH[z].to_upper() + "   /   %d OF 2   ·   %s" % [j.habitats[z], A.STAPLES[z]], 262, 120, 9, MINT)
	ui.fit(A.EFFECT[z] + " A second sample grows a nursery.", 262, 136, 10, 347, WHITE)
	ui.label(
		"%s    /    %s" % [Park.SERVICES[z].to_upper(), "ACTIVE" if count >= 3 else "%d OF 3 RESIDENTS" % count],
		262,
		158,
		9,
		MINT
	)
	ui.label(Park.PERKS[z], 262, 174, 10, WHITE)
	var id = A.MIGRANTS[z]
	var family = w.game.model_name(id)
	ui.label(
		family.to_upper() + " FAMILY    /    " + ("REUNITED" if j.shelf.has(A.GIFTS[z]) else "MIGRATION"), 262, 196, 9, SKY
	)
	ui.fit(
		"Use Wildlife to find the adult. Follow the calf tracks and return with " + A.GIFTS[z] + ".", 262, 212, 10, 346, WHITE
	)
	ui.label(A.TROPHIES[z].to_upper() + "   /   " + ("FOUND" if j.shelf.has(A.TROPHIES[z]) else "TROPHY"), 262, 234, 9, GOLD)
	ui.label(Park.TROPHY_CLUES[z], 262, 251, 10, WHITE)
	ui.label("Bring back a sample from each region in one outing to light all four lanterns.", 26, 277, 9, GOLD)
	ui.label("A safe return opens every trailhead you visited.", 26, 307, 9, DIM)
	ui.label("Passes connect Vale › Fen › Basin › Shelf › Vale.", 26, 325, 9, DIM)


func pin(p: Vector2):
	return Vector2(29, 54) + p * (261.0 / (Reserve.SIZE * 2))


func route_row(i):
	return Rect2(307, 100 + i * 47, 304, 44)


func can_switch(w):
	return w.map_from == "field" and w.journal.weapons.size() + w.trip.found.size() > 1


func loadout(ui):
	var w = ui.w
	var rect = LOADOUT if w.reserve else PACK
	var gear = w.gear
	var p = rect.position
	ui.plate(rect, Color("#2e4651") if rect.has_point(ui.hovered) else PANEL)
	var y = p.y + rect.size.y * .5 + 3
	ui.label(gear.NAMES[gear.gun], p.x + 9, y, 9, gear.TINT[gear.gun])
	ui.label("Switch weapon   ›" if rect.has_point(ui.hovered) else gear.TIPS[gear.gun] + "    ›", rect.end.x - 9, y, 9, DIM, 2)


func destination(w, p):
	var r = w.reserve
	for i in 3:
		if route_row(i).has_point(p) or p.distance_to(pin(r.points[i])) < 10:
			return {"at": r.points[i], "title": Park.ACTS[r.encounters[i].kind]}
	for box in w.gear.cases:
		if p.distance_to(pin(box.at)) < 9:
			var guarded = box.guards.any(func(e): return e.hp > 0)
			return {"at": box.at, "title": w.gear.NAMES[box.index], "guarded": guarded}
	for side in 2:
		if p.distance_to(pin(r.ports[side])) < 9:
			return {"at": r.ports[side], "title": Park.SHORT[r.neighbor(side)]}
	if r.pickup_at.is_finite() and p.distance_to(pin(r.pickup_at)) < 8:
		return {"at": r.pickup_at, "title": "Return beam"}
	if p.distance_to(pin(r.HOME)) < 10:
		return {"at": r.HOME, "title": "Camp"}
	return {}


func wrapped(ui, s, x, y, width, sz, col):
	var line = ""
	for word in s.split(" "):
		var txt = line + " " + word if line != "" else word
		if ui.ui_font.get_string_size(txt, HORIZONTAL_ALIGNMENT_LEFT, -1, sz).x > width:
			ui.label(line, x, y, sz, col)
			y += sz + 3
			line = word
		else:
			line = txt
	if line != "":
		ui.label(line, x, y, sz, col)


func reserve_map(ui):
	var w = ui.w
	var s = w.sim
	var r = w.reserve
	var mask = r.mask(w)
	ui.draw_texture_rect(w.map_image, Rect2(29, 54, 261, 261), false)
	var mark = destination(w, ui.hovered)
	var trail = r.trail
	if trail.route.size() >= 2:
		var line = PackedVector2Array()
		for node in trail.route:
			line.append(pin(node))
		ui.draw_polyline(line, INK, 3.5, true)
		ui.draw_polyline(line, GOLD, 1.55, true)
		ui.draw_circle(pin(trail.goal), 12, GOLD, false, 1.4, true)
	w.gear.draw_cases(ui, pin)
	if r.rewards[0]:
		var food = pin(r.spring)
		ui.draw_circle(food, 3.6, MINT)
		ui.label("Heal", food.x, food.y - 8, 8, MINT, 1, true)
	if r.rewards[1]:
		ui.draw_circle(pin(r.shelter), 12, Color(SKY, .8), false, 1.2, true)
	for side in 2:
		var p = pin(r.ports[side])
		ui.draw_circle(p, 4, SKY, false, 1.7, true)
		ui.label(Park.SHORT[r.neighbor(side)], p.x, p.y + (-12 if r.ports[side].y < 100 else 17), 9, SKY, 1, true)
	for i in 3:
		var p = pin(r.points[i])
		var c = r.COLORS[i]
		ui.draw_circle(p, 9, INK)
		if mask & (1 << i):
			ui.draw_circle(p, 8, c)
		else:
			ui.draw_circle(p, 8, c, false, 1.5, true)
		ui.label(str(i + 1), p.x, p.y + 3, 9, INK if mask & (1 << i) else c, 1)
		ui.label(Park.ACTS[r.encounters[i].kind], p.x, p.y + 21, 8, c, 1, true)
	var home = pin(r.HOME)
	var pursued = r.tracking and r.patrol.any(func(e): return e.hp > 0)
	if pursued:
		for enemy in r.patrol:
			if enemy.hp > 0:
				ui.draw_circle(pin(enemy.pos), 3.6, INK)
				ui.draw_circle(pin(enemy.pos), 2.4, ui.RED)
	if r.pickup_at.is_finite():
		var lift = pin(r.pickup_at)
		ui.draw_circle(lift, 5, SKY, false, 1.6, true)
		ui.label("Return", lift.x, lift.y - 8, 8, SKY, 1, true)
	ui.draw_circle(home, 5, MINT, false, 1.5, true)
	ui.label("Camp", home.x, home.y + 17, 9, MINT, 1, true)
	var p = pin(s.pos)
	var d = s.forward()
	ui.draw_circle(p, 6, INK)
	ui.draw_colored_polygon(
		PackedVector2Array([p + d * 8, p - d * 4 + d.orthogonal() * 4, p - d, p - d * 4 - d.orthogonal() * 4]), WHITE
	)
	var footer = "Choose a clearing or map symbol to mark a trail."
	if pursued:
		footer = "Red dots show the patrol hunting you."
	if trail.goal.is_finite():
		footer = "Follow the moths   ·   Select again to clear"
	if mark and mark.at != trail.goal:
		footer = "Mark trail to " + mark.title + ("   ·   Guarded" if mark.get("guarded", false) else "")
	ui.fit(footer, 27, 333, 9, 281, GOLD if trail.goal.is_finite() or mark else DIM)
	ui.fit(r.title() + "   /   " + Park.SHORT[r.sector], 313, 70, 17, 293, WHITE)
	ui.fit(r.objective(w), 314, 88, 10, 295, MINT)
	for i in 3:
		var row_rect = route_row(i)
		var y = row_rect.position.y + 15
		var task = r.encounters[i]
		var selected = trail.goal == r.points[i]
		var over = mark and mark.at == r.points[i]
		var saved = Park.mask(w.journal, r.id, r.sector) & (1 << i)
		ui.plate(row_rect, Color("#304650") if over else (Color("#2f3935") if selected else Color("#10242d")))
		if selected:
			ui.plate(Rect2(307, y - 10, 2, 34), GOLD, 1)
		ui.label("%d    %s" % [i + 1, Park.ACTS[task.kind]], 316, y, 10, r.COLORS[i])
		var tag = ["Wildlife", "Skill", "Combat"][i]
		if saved:
			tag = "Saved"
		elif mask & (1 << i):
			tag = "Bring home"
		elif task.active:
			tag = "Here"
		if selected:
			tag = "Clear trail" if over else "Marked"
		ui.label(tag, 602, y, 9, GOLD if selected or task.done else DIM, 2)
		var clue = task.status(w) if task.active else task.prompt()
		if selected or over:
			clue = Park.CLUES[task.kind]
		if task.done:
			clue = "Finished this outing." if saved else "Stand in a blue beam to save."
		elif saved and not (over or selected):
			clue = "Optional replay   ·   This clearing already counts."
		wrapped(ui, clue, 333, y + 14, 271, 9, WHITE)
	if can_switch(w):
		loadout(ui)
		return
	var note = EVENTS[w.zone]
	if trail.goal.is_finite():
		note = "Following   ·   " + trail.title
	elif pursued:
		note = "A patrol is on your trail."
	ui.fit(note, 314, 263, 10, 294, GOLD if trail.goal.is_finite() else DIM)
