extends Node
## Shared data for the Crossing simulation and its 3D views.
const ROSTER = preload("res://data/crossing_roster.json")
const TYPES = preload("res://data/types.json")
var scavenge: Dictionary = preload("res://data/scavenge.json").data.duplicate(true)


func model(id: String) -> Dictionary:
	return ROSTER.data.get(id, {})


func model_name(id: String) -> String:
	return model(id).get("name", id)


func type_color(id: String) -> Color:
	return Color(TYPES.data.types[id].color)
