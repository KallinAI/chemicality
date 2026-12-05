extends RefCounted
## Form selection follows the authored forms at the companion's current level.

const LEVELS := [1, 25, 50, 75]


static func forms(cd: Dictionary) -> Array:
	var authored: Array = cd.get("evolutions", [])
	return authored if not authored.is_empty() else [{"level": 1, "name": cd.get("name", ""), "look": {}}]


static func tier(cd: Dictionary, level: int) -> int:
	var authored: Array = cd.get("evolutions", [])
	for i in range(authored.size() - 1, 0, -1):
		if level >= int(authored[i]["level"]):
			return i
	return 0


static func form(cd: Dictionary, level: int) -> Dictionary:
	return forms(cd)[tier(cd, level)]


static func appearance(cd: Dictionary, level: int) -> Dictionary:
	var look: Dictionary = cd.get("look", {}).duplicate()
	look.merge(form(cd, level).get("look", {}), true)
	return look


static func form_name(cd: Dictionary, level: int) -> String:
	return String(form(cd, level)["name"])


static func next_level(cd: Dictionary, level: int) -> int:
	var authored: Array = cd.get("evolutions", [])
	var next := tier(cd, level) + 1
	return int(authored[next]["level"]) if next < authored.size() else 0


static func progress_text(cd: Dictionary, level: int) -> String:
	var count := forms(cd).size()
	if count == 1:
		return "%s / Single form" % form_name(cd, level)
	var next := next_level(cd, level)
	return "%s / Form %d of %d%s" % [form_name(cd, level), tier(cd, level) + 1, count,
		" / Evolves at Lv %d" % next if next > 0 else " / Final form"]
