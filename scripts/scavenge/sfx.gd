extends Node
## Ten reusable voices share the baked mono clips across every expedition.
const Bank = preload("res://scripts/scavenge/sound_bank.gd")
static var bank: Bank
const VOICES := 10
var voices: Array[AudioStreamPlayer] = []
var rng := RandomNumberGenerator.new()


func _ready() -> void:
	if bank == null:
		bank = load("res://assets/audio/scavenge.res")
	rng.state = bank.playback_rng_state
	for i in VOICES:
		var p := AudioStreamPlayer.new()
		p.bus = "Master"
		add_child(p)
		voices.append(p)


func play(name: String, volume := 1.0) -> void:
	if not bank.clips.has(name) or volume <= 0.02:
		return
	var voice: AudioStreamPlayer = voices[0]
	for v in voices:
		if not v.playing:
			voice = v
			break
	voice.stream = bank.clips[name]
	voice.volume_db = linear_to_db(clampf(volume, 0.0, 1.0)) - 6.0
	voice.pitch_scale = rng.randf_range(0.94, 1.06)
	voice.play()
