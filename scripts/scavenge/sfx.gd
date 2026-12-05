extends Node
## Scavenge run sound effects, synthesized at startup (the game ships no audio files). Each sound
## is a short mono clip built from tones and noise; play() picks a free voice from a small pool.

const RATE := 22050
const VOICES := 10

var streams := {}
var voices: Array[AudioStreamPlayer] = []
var rng := RandomNumberGenerator.new()


func _ready() -> void:
	rng.seed = 5
	for i in VOICES:
		var p := AudioStreamPlayer.new()
		p.bus = "Master"
		add_child(p)
		voices.append(p)
	streams["shot"] = _clip(0.16, func(t, d): return _sq(t, lerpf(1100.0, 180.0, pow(t / d, 0.5))) * 0.45 * _env(t, d, 0.002, 2.5) + _noise() * 0.25 * _env(t, 0.05, 0.001, 3.0))
	streams["hit"] = _clip(0.1, func(t, d): return (sin(TAU * 150.0 * t) * 0.8 + _noise() * 0.4) * _env(t, d, 0.001, 3.0))
	streams["kill"] = _clip(0.32, func(t, d): return (_noise() * 0.6 + _sq(t, lerpf(260.0, 60.0, t / d)) * 0.35) * _env(t, d, 0.002, 1.6))
	streams["hurt"] = _clip(0.24, func(t, d): return (_sq(t, 85.0) * 0.5 + _noise() * 0.3) * _env(t, d, 0.004, 1.8))
	streams["pickup"] = _clip(0.22, func(t, d): return sin(TAU * (880.0 if t < 0.08 else 1320.0) * t) * 0.4 * _env(t, d, 0.004, 1.4))
	streams["medkit"] = _clip(0.3, func(t, d): return sin(TAU * lerpf(520.0, 1040.0, t / d) * t) * 0.35 * _env(t, d, 0.01, 1.2))
	streams["windup_crawler"] = _clip(0.25, func(t, d):
		return sin(TAU * (108.0 + 60.0 * t) * t) * (0.19 + 0.10 * sin(TAU * 21.0 * t)) * _env(t, d, 0.035, 1.25))
	streams["windup_skitter"] = _clip(0.23, func(t, d):
		return (_noise() * 0.16 + sin(TAU * 830.0 * t) * 0.13) * pow(0.5 + 0.5 * cos(TAU * 14.0 * t), 3.0) * _env(t, d, 0.007, 1.0))
	streams["windup_brute"] = _clip(0.30, func(t, d):
		return (sin(TAU * (100.0 - 130.0 * t) * t) * 0.31 + _noise() * 0.095) * _env(t, d, 0.05, 0.9))
	streams["windup_titan"] = _clip(0.38, func(t, d):
		return (sin(TAU * 72.0 * t) * 0.24 + sin(TAU * (196.0 - 28.0 * t) * t) * 0.15) * _env(t, d, 0.06, 1.1))
	streams["greeting"] = _clip(0.36, func(t, d):
		return (sin(TAU * (480.0 + 170.0 * t) * t) * 0.16 + sin(TAU * 710.0 * t) * 0.06) * _env(t, d, 0.03, 1.35))
	streams["spit"] = _clip(0.14, func(t, d): return (sin(TAU * lerpf(600.0, 220.0, t / d) * t) * 0.4 + _noise() * 0.2) * _env(t, d, 0.003, 2.0))
	streams["splat"] = _clip(0.12, func(t, d): return _noise() * 0.3 * _env(t, d, 0.001, 2.5))
	streams["spawn"] = _clip(0.6, func(t, d): return _sq(t, 55.0 + sin(TAU * 6.0 * t) * 8.0) * 0.18 * _env(t, d, 0.15, 1.0))
	streams["extract"] = _clip(0.7, func(t, d): return sin(TAU * [523.0, 659.0, 784.0, 1047.0][mini(3, int(t / 0.14))] * t) * 0.35 * _env(t, d, 0.01, 0.9))
	streams["empty"] = _clip(0.05, func(t, d): return _noise() * 0.1 * _env(t, d, 0.001, 3.0))


## Plays a sound; `volume` 0..1 (quieter for things far away).
func play(name: String, volume := 1.0) -> void:
	if not streams.has(name) or volume <= 0.02:
		return
	var voice: AudioStreamPlayer = voices[0]
	for v in voices:
		if not v.playing:
			voice = v
			break
	voice.stream = streams[name]
	voice.volume_db = linear_to_db(clampf(volume, 0.0, 1.0)) - 6.0
	voice.pitch_scale = rng.randf_range(0.94, 1.06)
	voice.play()


func _clip(duration: float, wave: Callable) -> AudioStreamWAV:
	var n := int(duration * RATE)
	var data := PackedByteArray()
	data.resize(n * 2)
	for i in n:
		var t := float(i) / RATE
		data.encode_s16(i * 2, int(clampf(float(wave.call(t, duration)), -1.0, 1.0) * 32767.0))
	var s := AudioStreamWAV.new()
	s.format = AudioStreamWAV.FORMAT_16_BITS
	s.mix_rate = RATE
	s.stereo = false
	s.data = data
	return s


## Attack then exponential-ish decay to silence at `d`.
static func _env(t: float, d: float, attack: float, curve: float) -> float:
	if t < attack:
		return t / attack
	return pow(maxf(0.0, 1.0 - (t - attack) / maxf(0.001, d - attack)), curve)


static func _sq(t: float, freq: float) -> float:
	return 1.0 if fmod(t * freq, 1.0) < 0.5 else -1.0


func _noise() -> float:
	return rng.randf_range(-1.0, 1.0)
