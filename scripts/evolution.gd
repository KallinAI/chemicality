extends RefCounted
## Forms derive from persistent level, so existing saves evolve without a migration.

const LEVELS := [1, 25, 50, 75]


static func tier(level: int) -> int:
	return clampi(level / 25, 0, 3)


static func form(cd: Dictionary, level: int) -> Dictionary:
	var forms: Array = cd.get("evolutions", [])
	if forms.is_empty():
		return {"level": 1, "name": cd.get("name", ""), "look": {}}
	var found: Dictionary = forms[0]
	for f in forms:
		if level >= int(f["level"]):
			found = f
	return found


static func appearance(cd: Dictionary, level: int) -> Dictionary:
	var look: Dictionary = cd.get("look", {}).duplicate()
	look.merge(form(cd, level).get("look", {}), true)
	return look


static func form_name(cd: Dictionary, level: int) -> String:
	return String(form(cd, level)["name"])


static func next_level(level: int) -> int:
	return LEVELS[tier(level) + 1] if tier(level) < 3 else 0


static func progress_text(cd: Dictionary, level: int) -> String:
	var next := next_level(level)
	return "%s / Form %d of 4%s" % [form_name(cd, level), tier(level) + 1,
		" / Evolves at Lv %d" % next if next > 0 else " / Final form"]
