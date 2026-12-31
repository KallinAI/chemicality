extends Node
## Ten reusable voices share the baked mono clips during each stage.
const Bank = preload("res://scripts/scavenge/sound_bank.gd")
const FieldPreparation = preload("res://scripts/scavenge/field_preparation.gd")
const Score = preload("res://scripts/scavenge/crossing_score.gd")
var bank: Bank
var score := Score.new()
const VOICES := 10
var voices: Array[AudioStreamPlayer] = []
var rng := RandomNumberGenerator.new()


func _ready() -> void:
	bank = Score.library()
	add_child(score)
	rng.state = bank.playback_rng_state
	for i in VOICES:
		var p := AudioStreamPlayer.new()
		p.bus = "Master"
		add_child(p)
		voices.append(p)


## Upload the remaining clips before combat.
func prepare_samples(prep: FieldPreparation) -> void:
	if OS.has_feature("web"):
		for clip: AudioStreamWAV in bank.clips.values():
			if not AudioServer.is_stream_registered_as_sample(clip):
				if not await prep.checkpoint():
					return
				AudioServer.register_stream_as_sample(clip)


func start_field(sim) -> void:
	score.field(sim.etype)


func pause_field(paused: bool) -> void:
	score.pause_field(paused)
	for voice in voices:
		voice.stream_paused = paused


func end_field() -> void:
	score.stop()
	for voice in voices:
		voice.stop()


func react(ev: Dictionary) -> void:
	match ev.type:
		"pistol_shot":
			score.hush()
			play("shot", 0.75)
		"overheat":
			play("overheat", 0.6)
		"hurt", "windup":
			score.hush()


func play(name: String, volume := 1.0, pitch := 0.0) -> void:
	# Creature contacts use the same two dry samples with an explicit pitch.
	if pitch == 0.0 and name in ["step_left", "step_right"] and not score.surface.is_empty():
		name = name.replace("step", score.surface)
		pitch = rng.randf_range(0.88, 1.13)
		volume *= rng.randf_range(0.85, 1.05)
	if not bank.clips.has(name) or volume <= 0.02:
		return
	var voice: AudioStreamPlayer = voices[0]
	for v in voices:
		if not v.playing:
			voice = v
			break
	voice.stream = bank.clips[name]
	voice.volume_db = linear_to_db(clampf(volume, 0.0, 1.0)) - 6.0
	voice.pitch_scale = pitch if pitch > 0.0 else rng.randf_range(0.94, 1.06)
	voice.play()
