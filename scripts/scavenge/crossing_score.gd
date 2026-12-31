extends Node
## Ambient sound follows the current stage and falls back during combat.
const Bank = preload("res://scripts/scavenge/sound_bank.gd")
enum Biome { GROUND, WIND, CALL, CALL_PITCH, RESONANCE, RESONANCE_PITCH }
const BIOMES := {
	"alkali":      ["salt", 1.14, "warble", 1.28, "glass", 1.5],
	"alkaline":    ["dust", 1.30, "keening", 1.14, "glass", 0.75],
	"transition":  ["metal", 0.78, "keening", 0.70, "hull", 0.67],
	"metalloid":   ["salt", 0.95, "warble", 0.82, "glass", 1.125],
	"carbon":      ["dust", 0.70, "keening", 0.85, "hull", 0.50],
	"halogen":     ["brine", 0.88, "warble", 0.69, "drop", 1.125],
	"noble":       ["dust", 1.06, "warble", 1.46, "glass", 2.0],
	"radioactive": ["brine", 0.72, "keening", 1.31, "drop", 0.75],
}

static var bank: Bank
var surface := ""
var _habitat: Array = []
var _players: Array[AudioStreamPlayer] = []
var _answer_in := 0.0
var _answer_pitch := 1.0
var _rng := RandomNumberGenerator.new()
var _wind := 0.0
var _call := 0.0
var _resonance := 0.0
var _music := 0.0
var _quiet := 0.0
var _bar := 0


static func library() -> Bank:
	if bank == null:
		bank = load("res://assets/audio/scavenge.res")
	return bank


func _ready() -> void:
	library()
	# Wind and sustained harmony can overlap the wildlife calls.
	for i in 10:
		var player := AudioStreamPlayer.new()
		add_child(player)
		_players.append(player)
	set_process(false)


func stop() -> void:
	set_process(false)
	_answer_in = 0.0
	for player in _players:
		player.stop()


func pause_field(paused: bool) -> void:
	set_process(not paused)
	for player in _players:
		player.stream_paused = paused


func field(region: String) -> void:
	stop()
	_habitat = BIOMES.get(region, BIOMES.transition)
	surface = _habitat[Biome.GROUND]
	_bar = 0
	_wind = 0.0
	_quiet = 0.0
	_call = _rng.randf_range(4.8, 8.5)
	_resonance = _rng.randf_range(1.7, 3.5)
	_music = 3.0
	set_process(true)


func _process(delta: float) -> void:
	_quiet -= delta
	if _answer_in > 0.0:
		_answer_in -= delta
		if _answer_in <= 0.0:
			_play(_habitat[Biome.CALL], _answer_pitch, 0.041)
	_wind -= delta
	if _wind <= 0.0:
		var speed := float(_habitat[Biome.WIND]) * _rng.randf_range(0.86, 1.14)
		_play("wind", speed, 0.103 if _quiet <= 0.0 else 0.055)
		# Each overlapping gust has a different length, so there is no loop seam.
		_wind = bank.clips.wind.get_length() * 0.52 / speed
	if _quiet > 0.0:
		return
	# Freeze the wildlife clock through a fight so that a long encounter cannot
	# release every overdue environmental sound on the same frame.
	_music -= delta
	_call -= delta
	_resonance -= delta
	if _call <= 0.0:
		var pitch := float(_habitat[Biome.CALL_PITCH]) * _rng.randf_range(0.93, 1.07)
		_play(_habitat[Biome.CALL], pitch, 0.075)
		if _rng.randf() < 0.42:
			_answer_in = 1.8
			_answer_pitch = pitch * 0.75
		_call = _rng.randf_range(12.0, 24.0)
	if _resonance <= 0.0:
		var tone := float(_habitat[Biome.RESONANCE_PITCH]) * (1.5 if _rng.randf() < 0.35 else 1.0)
		_play(_habitat[Biome.RESONANCE], tone, _rng.randf_range(0.045, 0.092))
		_resonance = _rng.randf_range(3.0, 8.2)
	if _music <= 0.0:
		var root: float = [1.0, 0.84375, 0.66667, 0.75][_bar % 4]
		_play("choir", root, 0.125)
		_bar += 1
		_music = _rng.randf_range(11.0, 18.0)


func hush() -> void:
	_quiet = 2.2


func _play(clip: String, pitch: float, level: float) -> void:
	for player in _players:
		if not player.playing:
			player.stream = bank.clips[clip]
			player.pitch_scale = pitch
			player.volume_linear = level
			player.play()
			return
