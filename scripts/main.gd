extends Control
## Root of the game. Owns the theme and swaps between screens.
##
## Dev flags (pass after `--`):
##   --autotest          run every stage headlessly with a bot and print balance numbers
##   --demo              fresh in-memory game, jump into a stage with the bot playing
##   --screen=<name>     fresh in-memory game, open a screen (title, hub, bench, stage)
##   --playtest=<dir>    click through the real UI, assert results, save screenshots to <dir>
##   --replay=<RUN_ID>   re-run a logged stage exactly. Add --verify (or run headless) to just check
##                       it reproduces; add --shots=<dir> to screenshot the replay at each wave.

const UI = preload("res://scripts/ui.gd")
const SCREENS := {
	"title": preload("res://scripts/screens/title.gd"),
	"hub": preload("res://scripts/screens/hub.gd"),
	"bench": preload("res://scripts/screens/bench.gd"),
	"stage": preload("res://scripts/screens/stage_screen.gd"),
	"results": preload("res://scripts/screens/results.gd"),
	"guide": preload("res://scripts/screens/field_guide.gd"),
	"journal": preload("res://scripts/screens/journal.gd"),
}

var current: Control = null


func _ready() -> void:
	theme = UI.make_theme()
	_fit_window()
	var args := OS.get_cmdline_user_args()
	if "--autotest" in args:
		Game.persist = false
		add_child(preload("res://scripts/dev/autotest.gd").new())
		return
	for a in args:
		if a.begins_with("--drawn-review="):
			Game.persist = false
			var drawn_review = preload("res://scripts/dev/drawn_review.gd").new()
			drawn_review.out_dir = a.get_slice("=", 1)
			add_child(drawn_review)
			return
		if a.begins_with("--creature-showcase="):
			Game.persist = false
			var showcase = preload("res://scripts/dev/creature_showcase.gd").new()
			showcase.out_dir = a.get_slice("=", 1)
			add_child(showcase)
			return
		if a.begins_with("--presentation-test"):
			Game.persist = false
			var presentation = preload("res://scripts/dev/presentation_test.gd").new()
			if a.contains("="):
				presentation.out_dir = a.get_slice("=", 1)
			add_child(presentation)
			return
		if a.begins_with("--replay="):
			Game.persist = false
			var rp = preload("res://scripts/dev/replay.gd").new()
			rp.run_id = a.trim_prefix("--replay=")
			rp.headless = "--verify" in args or DisplayServer.get_name() == "headless"
			for b in args:
				if b.begins_with("--shots="):
					rp.shots_dir = b.trim_prefix("--shots=")
			add_child(rp)
			return
		if a.begins_with("--playtest"):
			Game.persist = false
			Game.save = {}
			goto("title")
			var pt = preload("res://scripts/dev/playtest.gd").new()
			if a.contains("="):
				pt.out_dir = a.get_slice("=", 1)
			add_child(pt)
			return
		if a == "--demo" or a.begins_with("--screen="):
			Game.persist = false
			Game.new_game(Game.random_names(3))
			var stage: Dictionary = Game.stages[0]
			if a == "--demo":
				goto("stage", {"stage": stage, "bot": true})
			else:
				var screen := a.trim_prefix("--screen=")
				goto(screen, {"stage": stage})
			return
	goto("title")


## Open the window at the largest integer multiple of 640x360 that fits the screen.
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


func goto(screen: String, params: Dictionary = {}) -> void:
	if current != null:
		current.queue_free()
	var s: Control = SCREENS[screen].new()
	s.set_anchors_preset(Control.PRESET_FULL_RECT)
	s.set("main", self)
	s.set("params", params)
	current = s
	add_child(s)
