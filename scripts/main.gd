extends Control

const UI = preload("res://scripts/ui.gd")
const Crossing = preload("res://scripts/stages/run.gd")

var current: Control


func _ready() -> void:
	theme = UI.make_theme()
	_fit_window()
	current = Crossing.new()
	current.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(current)


func _fit_window() -> void:
	if OS.has_feature("web") or DisplayServer.get_name() == "headless":
		return
	if DisplayServer.window_get_mode() != DisplayServer.WINDOW_MODE_WINDOWED:
		return
	var screen := DisplayServer.window_get_current_screen()
	var usable := DisplayServer.screen_get_usable_rect(screen)
	var s := maxi(1, int(minf(usable.size.x * 0.9 / 640.0, usable.size.y * 0.9 / 360.0)))
	var win := Vector2i(640 * s, 360 * s)
	DisplayServer.window_set_size(win)
	DisplayServer.window_set_position(usable.position + (usable.size - win) / 2)
