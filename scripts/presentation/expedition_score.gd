extends Node
## Short baked voices share one clock with the screen. No looping music stream
## or global player survives a pause, departure or return to camp.
const Bank = preload("res://scripts/scavenge/sound_bank.gd")
const TAPS := [1.0, 1.5, 1.125] # D, A, E. The unanswered ninth belongs to the ridge.
const BEAT := 0.32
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
	"camp":        ["metal", 0.85, "warble", 0.95, "hull", 1.0],
}
const VOICE := {
	"alkali": 1.29, "alkaline": 0.85, "transition": 0.72, "metalloid": 1.07,
	"carbon": 0.66, "halogen": 1.18, "noble": 1.48, "radioactive": 0.92,
}

static var bank: Bank
var surface := ""
var partner := ""
var _habitat: Array = []
var _players: Array[AudioStreamPlayer] = []
var _notes: Array[Array] = []
var _rng := RandomNumberGenerator.new()
var _wind := 0.0
var _call := 0.0
var _resonance := 0.0
var _music := 0.0
var _quiet := 0.0
var _greeting := 0.0
var _progress := 0
var _bar := 0
var _camp := false


static func library() -> Bank:
	if bank == null:
		bank = load("res://assets/audio/scavenge.res")
	return bank


func _ready() -> void:
	library()
	# Wind and the sustained harmony may overlap the entire answer.
	for i in 10:
		var player := AudioStreamPlayer.new()
		add_child(player)
		_players.append(player)
	set_process(false)


func stop() -> void:
	set_process(false)
	_notes.clear()
	_habitat = []
	for player in _players:
		player.stop()


func pause_field(paused: bool) -> void:
	set_process(not paused)
	for player in _players:
		player.stream_paused = paused


func _land(region: String, progress: int) -> void:
	stop()
	_camp = region == "camp"
	_habitat = BIOMES.get(region, BIOMES.transition)
	surface = _habitat[Biome.GROUND]
	_progress = progress
	_bar = 0
	_wind = 0.0
	_quiet = 0.0
	_greeting = 0.0
	_call = _rng.randf_range(4.8, 8.5)
	_resonance = _rng.randf_range(1.7, 3.5)
	_music = 0.12 if _camp else 3.0
	set_process(true)


func camp(cores: int, settled: bool) -> void:
	_land("camp", maxi(1, cores) if settled else 0)


func field(region: String, chapter: int, creature: String) -> void:
	_land(region, ceili(chapter * 0.5) if chapter > 1 else 0)
	partner = creature


func _process(delta: float) -> void:
	_greeting -= delta
	_quiet -= delta
	for i in range(_notes.size() - 1, -1, -1):
		var note := _notes[i]
		note[0] -= delta
		if note[0] <= 0.0:
			_play(note[1], note[2], note[3])
			_notes.remove_at(i)
	if _habitat.is_empty():
		if _notes.is_empty():
			set_process(false)
		return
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
			_after(1.8, _habitat[Biome.CALL], pitch * 0.75, 0.041)
		_call = _rng.randf_range(12.0, 24.0)
	if _resonance <= 0.0:
		var tone := float(_habitat[Biome.RESONANCE_PITCH]) * (1.5 if _rng.randf() < 0.35 else 1.0)
		_play(_habitat[Biome.RESONANCE], tone, _rng.randf_range(0.045, 0.092))
		_resonance = _rng.randf_range(3.0, 8.2)
	if _music <= 0.0:
		_phrase()
		_music = 6.4 if _camp else _rng.randf_range(11.0, 18.0)


func _phrase() -> void:
	var root: float = [1.0, 0.84375, 0.66667, 0.75][_bar % 4]
	var level := 0.185 if _camp else 0.125
	_play("choir", root, level)
	if _progress > 0:
		_after(0.65, "choir", root * 1.5, level * 0.51)
	if _camp and _bar % 4 == 0:
		_signal(0.7, 0.19)
		if _progress > 0:
			_after(2.62, "glass", 1.25, 0.17)
			_after(3.10, "glass", 1.0, 0.13)
	elif _progress >= 4:
		_after(1.6, "glass", root * 1.5, level * 0.63)
		_after(2.56, "glass", root * 2.0, level * 0.41)
	_bar += 1


func hush() -> void:
	_quiet = 2.2


func greet(creature: String) -> void:
	if _greeting > 0.0 or creature.is_empty():
		return
	var pitch: float = VOICE.get(creature, 1.0)
	_play("purr" if pitch < 0.95 else "chirrup", pitch * _rng.randf_range(0.94, 1.06), 0.26)
	_greeting = 0.8


func tap(index: int) -> void:
	_play("hull", TAPS[index], 0.36)


func reply(delay := 0.31) -> void:
	for i in TAPS.size():
		_after(delay + i * 0.18, "glass", TAPS[i], 0.17)
	if not partner.is_empty():
		var pitch: float = VOICE.get(partner, 1.0)
		_after(delay + 0.54, "purr" if pitch < 0.95 else "chirrup", pitch, 0.19)


func _signal(delay: float, level: float) -> void:
	for i in TAPS.size():
		_after(delay + i * BEAT, "hull", TAPS[i], level)


func rescue() -> void:
	_progress = maxi(_progress, 1)
	_signal(0.15, 0.26)
	_after(0.93, "choir", 1.0, 0.23)
	_after(1.42, "glass", 1.25, 0.23)
	_after(1.90, "glass", 1.0, 0.18)


func echo_song() -> void:
	_signal(0.12, 0.25)
	_after(0.8, "choir", 0.66667, 0.23)
	_after(1.1, "choir", 1.0, 0.19)
	reply(1.15)


func return_home() -> void:
	set_process(true)
	_signal(0.08, 0.28)
	_after(0.67, "choir", 1.0, 0.22)
	_after(1.05, "glass", 1.0, 0.22)


func ending(call_at: float, reply_at: float, latch_at: float) -> void:
	set_process(true)
	_after(0.1, "wind", 1.1, 0.11)
	_after(0.55, "armory_latch", 0.65, 0.22)
	_after(1.35, "chassis_land", 0.75, 0.32)
	_signal(call_at, 0.46)
	for i in TAPS.size():
		_after(reply_at + i * BEAT, "hull", TAPS[i] * 0.75, 0.43)
	var pitch: float = VOICE.get(partner, 1.0)
	_after(reply_at + 0.83, "purr" if pitch < 0.95 else "chirrup", pitch, 0.25)
	_after(latch_at, "chassis_land", 0.69, 0.4)
	_after(latch_at, "wind", 1.50, 0.29)
	_after(latch_at, "choir", 1.0, 0.25)
	_after(latch_at + 0.35, "choir", 1.5, 0.18)
	_after(latch_at + 0.64, "glass", 1.25, 0.25)
	_after(latch_at + 0.96, "glass", 1.5, 0.22)
	_after(latch_at + 1.6, "glass", 2.0, 0.26)
	_after(latch_at + 2.1, "glass", 1.0, 0.18)


func _after(delay: float, clip: String, pitch: float, level: float) -> void:
	_notes.append([delay, clip, pitch, level])


func _play(clip: String, pitch: float, level: float) -> void:
	for player in _players:
		if not player.playing:
			player.stream = bank.clips[clip]
			player.pitch_scale = pitch
			player.volume_linear = level
			player.play()
			return
