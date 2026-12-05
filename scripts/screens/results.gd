extends Control
## End-of-stage results: per-creature XP and level-ups, MVP, salvage banked and cards drafted.

const UI = preload("res://scripts/ui.gd")
const Evolution = preload("res://scripts/evolution.gd")

var main
var params := {}
var res: Dictionary


func _ready() -> void:
	res = params["results"]
	_build()


func _build() -> void:
	var stage: Dictionary = res["stage"]
	var victory: bool = res["victory"]
	add_child(UI.backdrop())
	UI.rule(self, 40, 8, 160, UI.GOOD if victory else UI.BAD)
	UI.rule(self, 440, 8, 160, UI.GOOD if victory else UI.BAD)
	var title_text := "STAGE CLEAR" if victory else "MISSION ENDED"
	if res.get("ending", false):
		title_text = "TRANSMISSION SENT"
	var title := UI.label(title_text, 20, UI.WARN if res.get("ending", false) else (UI.GOOD if victory else UI.BAD))
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	add_child(UI.place(title, 0, 8, 640, 26))
	var sub := "%s     {wave} %d/%d     {core} %d/%d" % [stage["name"], int(res["waves_cleared"]), int(res["waves_total"]), int(res["core_hp"]), int(res["core_max"])]
	add_child(UI.place(UI.rich(sub, 8, UI.DIM, HORIZONTAL_ALIGNMENT_CENTER), 0, 36, 640, 12))
	var core := String(res.get("core", ""))
	if core != "":
		var cc := Game.type_color(core)
		var cl := UI.rich("{core:%s}  THE %s CORE IS YOURS   {beacon} %d/8" % [UI.hex(cc), Game.type_name(core).to_upper(), Game.cores()], 10, cc.lightened(0.3), HORIZONTAL_ALIGNMENT_CENTER)
		add_child(UI.place(cl, 0, 48, 640, 14))
	elif String(res.get("mastery", "")) != "":
		var mt := String(res["mastery"])
		var mc := Game.type_color(mt)
		add_child(UI.place(UI.rich("{crown:%s}  %s MASTERY: every %s creature deals +10%% damage, forever." % [UI.hex(mc), Game.type_name(mt).to_upper(), Game.type_name(mt)], 10, mc.lightened(0.3), HORIZONTAL_ALIGNMENT_CENTER), 0, 48, 640, 14))
	elif res.get("ending", false):
		add_child(UI.place(UI.rich("{beacon}  The beacon is transmitting. Someone is going to hear it.", 9, UI.WARN, HORIZONTAL_ALIGNMENT_CENTER), 0, 48, 640, 14))
	if not victory:
		var refund := int(res.get("refund", 0))
		var fl := UI.label("No creature is ever lost. Everyone keeps the XP they earned.%s" % ("   %d reactor cells recovered (%d banked)." % [refund, Game.cells()] if refund > 0 else ""), 8, UI.DIM)
		fl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		add_child(UI.place(fl, 0, 48, 640, 12))

	# Squad table. Rows are 22px; squads bigger than 6 get 17px rows with the form beside the name.
	var n_rows := (res["rows"] as Array).size()
	var row := 22 if n_rows <= 6 else 17
	var compact := row < 22
	add_child(UI.place(UI.panel(), 40, 64, 560, 22 + row * n_rows))
	add_child(UI.place(UI.rect(UI.PANEL_DARK), 41, 65, 558, 16))
	var hx := [74, 200, 300, 380, 450, 520]
	var heads := ["CREATURE", "{up} LEVEL", "{xp} XP", "{dmg} DAMAGE", "{skull} KILLS", ""]
	for i in heads.size():
		add_child(UI.place(UI.rich(heads[i], 7, UI.FAINT), hx[i], 68, 90, 10))
	var y := 82
	for r in res["rows"]:
		var m: Dictionary = r["m"]
		var col := Game.type_color(m["type"])
		var ps := 16 if compact else 18
		add_child(UI.place(UI.portrait(String(m.get("model", m["type"])), ps, int(m["level"])), 47, y + (0 if compact else 1), ps, ps))
		var nm := UI.label(String(m["name"]), 9, col.lightened(0.2))
		nm.clip_text = compact
		add_child(UI.place(nm, hx[0], y + (2 if compact else 0), 62 if compact else 140, 12))
		var form := "%s %s" % [Game.form_name(String(m.get("model", m["element"])), int(m["level"])), Game.type_name(m["type"])]
		if compact:
			var fl := UI.label(Game.form_name(String(m.get("model", m["element"])), int(m["level"])), 7, UI.DIM)
			fl.clip_text = true
			add_child(UI.place(fl, hx[0] + 64, y + 4, 60, 10))
		else:
			add_child(UI.place(UI.label(form, 7, UI.DIM), hx[0], y + 11, 140, 10))
		var lv := "Lv %d" % int(m["level"])
		var lcol := UI.TEXT
		if int(r["levels_gained"]) > 0:
			lv = "Lv %d -> %d  UP!" % [int(r["level_before"]), int(m["level"])]
			lcol = UI.WARN
			if Evolution.tier(int(r["level_before"])) < Evolution.tier(int(m["level"])):
				lv = "Lv %d -> %d EVOLVED" % [int(r["level_before"]), int(m["level"])]
		add_child(UI.place(UI.label(lv, 9, lcol), hx[1], y + 3, 100, 12))
		var xp_txt := "+%d" % roundi(float(r["xp"]))
		add_child(UI.place(UI.label(xp_txt, 9, UI.CHARGE), hx[2], y + 3, 80, 12))
		var dmg := "%d" % roundi(float(r["damage"])) if r["deployed"] else "benched"
		add_child(UI.place(UI.label(dmg, 9, UI.TEXT if r["deployed"] else UI.FAINT), hx[3], y + 3, 70, 12))
		add_child(UI.place(UI.label(str(int(r["kills"])), 9, UI.TEXT), hx[4], y + 3, 60, 12))
		if r["mvp"]:
			add_child(UI.place(UI.rich("{crown} MVP", 10, UI.WARN), hx[5], y + 2, 70, 12))
		y += row
	var lo := UI.rich("Unspent {bolt}%d  ->  +%d {xp} each" % [int(res["leftover"]), roundi(float(res["leftover_share"]))], 8, UI.CHARGE)
	add_child(UI.place(lo, 46, y + 2, 300, 12))

	# Salvage and draft summary
	var cy := maxi(y + 22, 214)
	add_child(UI.place(UI.panel(), 40, cy, 560, 76))
	add_child(UI.place(UI.rich("{salvage} SALVAGE BANKED", 8, UI.ACCENT), 50, cy + 5, 200, 10))
	var discovery: Dictionary = res.get("discovery", {})
	if not discovery.is_empty():
		var reg := Game.region(String(discovery["region"]))
		var el := UI.rich("{leaf} A NEW COMPANION IS WAITING AT CAMP", 7, Game.type_color(String(reg["type"])).lightened(0.25), HORIZONTAL_ALIGNMENT_RIGHT)
		add_child(UI.place(el, 250, cy + 5, 340, 10))
	var earned: Dictionary = res["points"]
	var x := 50
	if earned.is_empty():
		add_child(UI.place(UI.label("None. Salvage is banked each time a wave is cleared.", 8, UI.DIM), 50, cy + 20, 400, 12))
	var shown := Game.type_order.filter(func(t): return earned.has(t))
	shown.sort_custom(func(a, b): return int(earned[a]) > int(earned[b]))
	for t in shown:
		var col := Game.type_color(t)
		add_child(UI.place(UI.portrait(t, 18), x, cy + 18, 18, 18))
		add_child(UI.place(UI.label("+%d" % int(earned[t]), 9, col.lightened(0.2)), x + 21, cy + 17, 44, 12))
		add_child(UI.place(UI.label(Game.type_name(t), 6, UI.DIM), x + 21, cy + 29, 46, 9))
		x += 68
	var rx: Dictionary = res.get("reactions", {})
	if rx.is_empty():
		add_child(UI.place(UI.label("No reactions this run: pair elements that react.", 7, UI.DIM), 50, cy + 44, 540, 10))
	else:
		var parts := []
		var total := 0
		for r in Game.reactions["reactions"]:
			if rx.has(r["id"]):
				parts.append("%s%s %s x%d" % [UI.salvage_icon(String(r["pair"][0])), UI.salvage_icon(String(r["pair"][1])), r["name"], int(rx[r["id"]])])
				total += int(rx[r["id"]])
		add_child(UI.place(UI.rich("REACTIONS %d   " % total + "   ".join(parts), 7, UI.TEXT), 50, cy + 44, 540, 10))
	var drafted: Array = res["cards"]
	if not drafted.is_empty():
		var names := []
		for id in drafted:
			for c in Game.cards:
				if c["id"] == id:
					names.append(String(c["name"]))
		add_child(UI.place(UI.label("Drafted: " + ", ".join(names), 7, UI.FAINT), 50, cy + 58, 540, 10))

	if String(res.get("run_id", "")) != "":
		var conds := []
		for id in res.get("mutators", []):
			conds.append("{%s}%s" % [String(Game.mutator(String(id)).get("icon", "wave")), Game.mutator(String(id))["name"]])
		var rl := UI.rich("RUN %s   %s" % [String(res["run_id"]), "  ".join(conds)], 6, UI.FAINT, HORIZONTAL_ALIGNMENT_RIGHT)
		add_child(UI.place(rl, 300, 22, 300, 10))

	if res["first_clear"] and String(stage.get("log", "")) != "":
		add_child(UI.place(UI.wrap_label("Log: " + String(stage["log"]), 460, 7, UI.DIM), 46, 322, 460, 30))

	add_child(UI.place(UI.primary(UI.button("MEET CREATURE" if not discovery.is_empty() else "CONTINUE", _continue, 9)), 520, 330, 110, 24))


func _continue() -> void:
	main.goto("hub")
