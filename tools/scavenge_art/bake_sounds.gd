extends SceneTree
## Regenerate the shipped PCM bank with godot --headless --script tools/scavenge_art/bake_sounds.gd.
const Bank = preload("res://scripts/scavenge/sound_bank.gd")
const RATE := 22050
var rng := RandomNumberGenerator.new()

func _initialize() -> void:
	var bank := Bank.new()
	var streams := bank.clips
	rng.seed = 5
	# An electric zap: a falling square sweep, crackle (noise switched on and off at a buzzing rate)
	# and a short snap of noise at the front.
	streams["shot"] = _clip(0.2, _zap)
	streams["crit"] = _clip(0.16, func(t, d): return (sin(TAU * 1760.0 * t) * 0.35 + sin(TAU * 2640.0 * t) * 0.2 + _noise() * 0.25 * _env(t, 0.03, 0.001, 2.0)) * _env(t, d, 0.001, 1.8))
	streams["overheat"] = _clip(0.45, func(t, d): return (_sq(t, lerpf(420.0, 90.0, t / d)) * 0.25 + _noise() * 0.2) * _env(t, d, 0.005, 1.2))
	streams["dash"] = _clip(0.16, func(t, d):
		return (sin(TAU * (270.0 - 710.0 * t) * t) * 0.42 + _noise() * 0.29) * _env(t, d, 0.008, 1.8))
	streams["vent"] = _clip(0.4, func(t, d): return (_noise() * 0.25 + sin(TAU * 880.0 * t) * 0.15 * (1.0 - t / d)) * _env(t, d, 0.04, 1.5))
	streams["slam"] = _clip(0.55, func(t, d): return (sin(TAU * lerpf(95.0, 32.0, t / d) * t) * 0.9 + _noise() * 0.45 * _env(t, 0.15, 0.001, 2.0)) * _env(t, d, 0.002, 1.4))
	streams["charge"] = _clip(0.5, func(t, d): return (_sq(t, 62.0 + sin(TAU * 11.0 * t) * 14.0) * 0.28 + _noise() * 0.18) * _env(t, d, 0.08, 0.9))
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
	for side in ["left", "right"]:
		var weight := 1.0 if side == "left" else 0.90
		streams["step_" + side] = _clip(0.16, func(t, d):
			var heel := sin(TAU * 78.0 * weight * t) * _env(t, 0.08, 0.006, 2.0)
			var grit := _noise() * _env(t, d, 0.023, 2.6)
			return 0.63 * heel + 0.46 * grit)
	streams["empty"] = _clip(0.05, func(t, d): return _noise() * 0.1 * _env(t, d, 0.001, 3.0))
	bank.playback_rng_state = rng.state
	# Body contact followed by two short rattles from the loosened plates.
	streams["chassis_land"] = _clip(0.29, func(t, _duration):
		var thump := (0.67 * sin(TAU * 67.0 * t) + 0.30 * _noise()) * exp(-26.0 * t)
		var plates := 0.0
		for onset: float in [0.034, 0.084]:
			var age: float = t - onset
			if age >= 0.0:
				plates += (0.20 * sin(TAU * 790.0 * age) + 0.12 * _noise()) * exp(-71.0 * age)
		return thump + plates)
	# Short, dry ratchet clicks slow with the physical wheel. A low latch and
	# two ringing notes mark the draw settling into its detent.
	streams["armory_tick"] = _clip(0.043, func(t, _d):
		return (0.32 * _noise() + 0.32 * sin(TAU * 1650.0 * t)) * exp(-106.0 * t))
	streams["armory_latch"] = _clip(0.32, func(t, _d):
		var ring := 0.27 * sin(TAU * 659.0 * t) + 0.15 * sin(TAU * 988.0 * t)
		return 0.51 * _noise() * exp(-55.0 * t) + ring * exp(-13.0 * t))
	streams["shot_ferrite"] = _clip(0.28, func(t, d):
		var slug := 0.67 * sin(TAU * (160.0 - 280.0 * t) * t)
		return (slug + 0.22 * _noise()) * _env(t, d, 0.002, 2.6) + 0.19 * sin(TAU * 790.0 * t) * exp(-24.0 * t))
	streams["shot_neon"] = _clip(0.105, func(t, d):
		var chirp := sin(TAU * (1090.0 - 5100.0 * t) * t) + 0.32 * sin(TAU * 1720.0 * t)
		return (chirp * 0.48 + _noise() * 0.18) * _env(t, d, 0.001, 2.3))
	streams["shot_cinder"] = _clip(0.29, func(t, d):
		var blast := 0.61 * _noise() + 0.34 * sin(TAU * (108.0 - 170.0 * t) * t)
		return blast * _env(t, d, 0.002, 2.1))
	streams["pack_release"] = _clip(0.24, func(t, d):
		var rattle := (0.49 * _noise() + 0.32 * sin(TAU * 390.0 * t)) * exp(-85.0 * t)
		var slide := _noise() * 0.36 + 0.16 * sin(TAU * (590.0 - 950.0 * t) * t)
		return rattle + slide * _env(t, d, 0.046, 1.6))
	streams["pack_seat"] = _clip(0.25, func(t, _d):
		var body := 0.65 * sin(TAU * 118.0 * t) + 0.28 * _noise()
		var click := 0.32 * sin(TAU * 832.0 * t) + 0.35 * _noise()
		return body * exp(-27.0 * t) + click * exp(-130.0 * absf(t - 0.037)))
	streams["pack_draw"] = _clip(0.30, func(t, d):
		var metal := sin(TAU * (185.0 + t * 540.0) * t)
		return (metal * 0.24 + _noise() * 0.16) * _env(t, d, 0.14, 0.65))
	_landscape(streams)
	streams.windup_shardwing = _clip(0.56, _wing_call, 16000)
	streams.wing_dive = _clip(0.62, _wing_dive, 16000)
	var err := ResourceSaver.save(bank, "res://assets/audio/scavenge.res", ResourceSaver.FLAG_COMPRESS)
	quit(0 if err == OK else 1)


func _zap(t: float, d: float) -> float:
	var sweep := _sq(t, lerpf(1500.0, 160.0, pow(t / d, 0.4))) * 0.3
	var crackle := _noise() * 0.32 * (0.5 + 0.5 * _sq(t, 140.0 + 60.0 * sin(TAU * 30.0 * t)))
	return (sweep + crackle) * _env(t, d, 0.001, 2.2) + _noise() * 0.35 * _env(t, 0.03, 0.0005, 3.0)


func _clip(duration: float, wave: Callable, rate := RATE) -> AudioStreamWAV:
	var n := int(duration * rate)
	var data := PackedByteArray()
	data.resize(n * 2)
	for i in n:
		var t := float(i) / rate
		data.encode_s16(i * 2, int(clampf(float(wave.call(t, duration)), -1.0, 1.0) * 32767.0))
	var s := AudioStreamWAV.new()
	s.format = AudioStreamWAV.FORMAT_16_BITS
	s.mix_rate = rate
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


## Low, slowly evolving sounds can use fewer samples without losing their upper
## partials. Only these short building blocks ship, never a full soundtrack.
func _landscape(clips: Dictionary) -> void:
	rng.seed = 1771
	clips.wind = _clip(5.3, _gust, 12000)
	clips.choir = _reflections(_clip(5.8, _chord, 12000), 0.119)
	clips.glass = _reflections(_clip(2.35, _bell, 16000), 0.16)
	clips.hull = _reflections(_clip(0.86, _knock, 16000), 0.067)
	clips.drop = _clip(0.96, _brine, 16000)
	clips.keening = _clip(2.04, _cry, 12000)
	clips.warble = _clip(1.21, _warble, 16000)
	clips.chirrup = _clip(0.47, _voice.bind(false), 16000)
	clips.purr = _clip(0.70, _voice.bind(true), 16000)
	clips.impact = _clip(2.22, _landing)
	for ground: String in ["salt", "dust", "brine", "metal"]:
		for side: String in ["left", "right"]:
			clips[ground + "_" + side] = _clip(0.224, _footfall.bind(ground, side == "left"))
	clips.descent = _clip(2.01, _descent, 12000)


# Two low-pass poles allow noise to move in broad, air-like bands. Start each
# new recording at rest so one clip never depends on the previous clip's tail.
var _low := 0.0
var _mid := 0.0


func _air(t: float, slow: float, fast: float) -> float:
	if t == 0.0:
		_low = 0.0
		_mid = 0.0
	var n := _noise()
	_low = lerpf(_low, n, slow)
	_mid = lerpf(_mid, n, fast)
	return _mid - _low


func _wing_call(t: float, d: float) -> float:
	var second := t >= 0.18
	var beat := t - 0.18 if second else t
	var note := (640.0 if second else 490.0) + 850.0 * beat
	var phase := TAU * beat * note + 0.55 * sin(TAU * beat * 26.0)
	var chime := sin(phase) + 0.4 * sin(phase * 1.51) + 0.25 * sin(phase * 2.03)
	var air := _air(t, 0.03, 0.39)
	return (chime * 0.14 + air * 0.13) * _env(beat, d - 0.18 if second else 0.16, 0.027, 1.12)


func _wing_dive(t: float, d: float) -> float:
	var sweep := smoothstep(0.0, d, t)
	var whistle := sin(TAU * t * (450.0 - 280.0 * t))
	var wings := 0.85 + 0.15 * cos(TAU * t * 13.0)
	var rush := _air(t, 0.018, lerpf(0.62, 0.105, sweep))
	return (rush * 0.68 * wings + whistle * 0.058) * _env(t, d, 0.29, 1.44)


func _gust(t: float, d: float) -> float:
	var sweep := 0.5 + 0.5 * sin(3.1 * t + sin(5.4 * t))
	var hiss := _air(t, 0.022, 0.085 + 0.067 * sweep)
	var whistle := sin(TAU * 218.0 * t + 5.0 * sin(3.9 * t) + _low * 2.1)
	var air := _low * 1.71 + hiss * (0.31 + 0.26 * sweep) + 0.065 * sweep * whistle
	return tanh(air) * pow(sin(PI * t / d), 1.1)


func _chord(t: float, d: float) -> float:
	# A softly bowed D and its octave drift in and out of phase at different speeds.
	var a := TAU * 73.416 * t
	var b := a + 0.11 * sin(3.2 * t)
	var low := 0.19 * sin(a) + 0.23 * sin(2.0 * b) + 0.14 * sin(1.996 * a)
	var choir := 0.12 * sin(3.005 * b) + 0.081 * sin(4.0 * a) + 0.054 * sin(5.995 * b)
	var swell := 0.67 + 0.29 * sin(2.82 * t + 0.75 * sin(1.89 * t))
	return (low + choir * swell) * _env(t, d, 0.96, 1.33) * smoothstep(0.0, 0.54, t)


func _bell(t: float, d: float) -> float:
	var a := TAU * 293.665 * t
	var glass := 0.26 * sin(a) + 0.11 * sin(a * 1.994) + 0.082 * sin(a * 1.004)
	var shimmer := 0.18 * sin(a * 3.012) + 0.074 * sin(a * 4.14) + 0.041 * sin(a * 5.997)
	return (glass * exp(-1.63 * t) + shimmer * exp(-6.3 * t)) * _env(t, d, 0.018, 1.2)


func _knock(t: float, d: float) -> float:
	var a := TAU * 293.665 * t
	var skin := (0.42 * _air(t, 0.07, 0.56) + 0.21 * sin(a * 3.98)) * exp(-115.0 * t)
	var ring := 0.37 * sin(a) * exp(-5.9 * t) + 0.21 * sin(a * 2.371) * exp(-18.0 * t) + 0.059 * sin(a * 3.7) * exp(-8.5 * t)
	return (skin + ring + 0.18 * sin(a * 0.5) * exp(-40.0 * t)) * _env(t, d, 0.001, 1.55)


func _brine(t: float, d: float) -> float:
	var sound := 0.0
	for onset: float in [0.0, 0.09, 0.32]:
		var a := t - onset
		if a >= 0:
			var phase := TAU * (296.0 + onset * 715.0 + 690.0 * a) * a
			sound += 0.36 * sin(phase + 0.4 * sin(2.0 * phase)) * a * 72.0 * exp(-28.0 * a)
	return sound * _env(t, d, 0.001, 1.5)


func _cry(t: float, d: float) -> float:
	var a := TAU * (182.0 + 60.0 * t - 23.0 * t * t) * t + 0.76 * sin(TAU * 5.4 * t)
	var chest := sin(a) + 0.29 * sin(2.0 * a) + 0.16 * sin(2.99 * a)
	var breath := 0.76 - 0.42 * exp(-36.0 * (t - 0.88) ** 2)
	return (0.43 * chest + 0.075 * _air(t, 0.04, 0.24)) * breath * _env(t, d, 0.40, 1.2)


func _warble(t: float, d: float) -> float:
	var phase := TAU * (483.0 - 73.0 * t) * t + 4.2 * sin(22.0 * t)
	var throat := sin(phase + 0.23 * sin(phase * 2.0)) + 0.23 * sin(phase * 0.5)
	var pulse := (0.5 - 0.5 * cos(22.0 * t)) ** 1.4
	return 0.37 * throat * pulse * _env(t, d, 0.18, 1.45)


func _voice(t: float, d: float, low: bool) -> float:
	var u := t / d
	var phase := TAU * t * (319.0 + 201.0 * u - 202.0 * u * u) + 0.9 * sin(36.0 * t)
	var yip := 0.27 * sin(phase) + 0.12 * sin(2.0 * phase) + 0.061 * sin(3.08 * phase)
	var trill := 1.0 - 0.86 * exp(-175.0 * (u - 0.46) ** 2)
	if low:
		yip += 0.23 * sin(phase * 0.5)
		trill *= 0.76 + 0.24 * cos(TAU * 25.0 * t)
	else:
		yip += 0.092 * sin(2.01 * phase + 0.7 * sin(86.0 * t))
	return yip * trill * _env(t, d, 0.093, 1.05)


func _descent(t: float, d: float) -> float:
	# The engine runs down as air passing the split hull starts to whistle.
	var u := t / d
	var air := _air(t, 0.024, 0.11 + 0.31 * u)
	var wind := _low * 1.04 + air * (0.14 + u * 0.5)
	var turbine := TAU * t * (149.0 - 45.0 * u) + 0.58 * sin(t * 23.0)
	var whine := TAU * t * (216.0 + u * 98.0) + sin(8.0 * t) + 2.5 * _low
	var drive := 0.19 * sin(turbine) + 0.09 * sin(turbine * 2.07) + 0.07 * sin(turbine * 0.5)
	var stress := 0.085 * sin(whine) + 0.054 * sin(whine * 1.994)
	var volume := (0.38 + 0.62 * u) * smoothstep(0.0, 0.21, t) * smoothstep(0.0, 0.069, d - t)
	return tanh(wind + drive * (1.0 - u) + stress * u) * volume


func _landing(t: float, d: float) -> float:
	var grit := _air(t, 0.025, 0.42)
	var rubble := 0.30 * grit * exp(-4.2 * t) + _low * 1.48
	var force := sin(TAU * (35.0 * t + 4.0 * (1.0 - exp(-20.0 * t))))
	var slam := (force * 0.64 + 0.33 * sin(TAU * 82.0 * t)) * exp(-3.6 * t)
	var rattle := 0.0
	for delay: float in [0.036, 0.09, 0.117, 0.256, 0.413, 0.445, 0.583, 0.951, 1.19]:
		var age := t - delay
		if age > 0.0:
			var plate := 0.22 * sin(TAU * (163.0 - delay * 79.0) * age)
			var splinters := 0.12 * sin(TAU * (940.0 + 320.0 * cos(delay * 81.0)) * age)
			rattle += (plate + splinters + 0.91 * grit) * exp(-33.0 * age - delay * 2.2)
	var scrape := 0.13 * sin(TAU * (205.0 - 52.0 * t) * t + _low) * sin(10.0 * t) * exp(-2.4 * t)
	return tanh((rubble + slam + rattle + scrape) * 1.17) * _env(t, d, 0.0035, 1.24)


func _footfall(t: float, d: float, ground: String, left: bool) -> float:
	var heel := sin(TAU * t * ((121.0 if left else 113.0) - 370.0 * t))
	var toe := 0.087 if left else 0.103
	var grit := _air(t, 0.037, 0.29)
	var noise := 0.11 * grit + 1.21 * _low
	var roll := 0.88 * exp(-43.0 * t) + 0.85 * exp(-63.0 * absf(t - toe))
	match ground:
		"salt":
			noise += 0.24 * _noise() * (0.56 + 0.44 * cos(329.0 * t))
			roll += 0.36 * exp(-145.0 * absf(t - 0.046))
		"metal":
			noise += 0.18 * sin(TAU * 198.0 * t) + 0.11 * sin(TAU * 465.0 * t)
			roll += 0.28 * exp(-79.0 * absf(t - 0.061))
		"brine":
			noise += 0.41 * grit + 0.16 * sin(TAU * (146.0 + 896.0 * t) * t)
			roll += 0.48 * exp(-36.0 * absf(t - 0.129))
	var step := 0.51 * heel * exp(-34.0 * t) + noise * roll
	return step * _env(t, d, 0.005, 0.81)


## Bake short, diffuse reflections into the music. Both channels keep the dry
## attack in phase, so laptop and mono speakers retain the three-note signal.
func _reflections(clip: AudioStreamWAV, amount: float) -> AudioStreamWAV:
	var mono := clip.data
	var n := mono.size() / 2
	var stereo := PackedByteArray()
	stereo.resize(mono.size() * 2)
	var delays := PackedInt32Array()
	var taps: Array[PackedFloat32Array] = []
	for seconds: float in [0.0417, 0.0531, 0.0673, 0.0719]:
		var delay := int(seconds * clip.mix_rate)
		var buffer := PackedFloat32Array()
		buffer.resize(delay)
		delays.append(delay)
		taps.append(buffer)
	for i in n:
		var dry := mono.decode_s16(2 * i) / 32768.0
		var diffuse := 0.0
		var side := 0.0
		for k in 4:
			var pos := i % delays[k]
			var sample := taps[k][pos]
			diffuse += sample
			side += sample if k < 2 else -sample
		var reflected := dry + diffuse * 0.33
		for k in 4:
			var pos := i % delays[k]
			taps[k][pos] = reflected - 0.66 * taps[k][pos]
		var fade := amount * smoothstep(0.0, 0.21, float(n - i - 1) / clip.mix_rate)
		var center := dry + diffuse * fade
		stereo.encode_s16(4 * i, int(clampf(center + side * fade, -1.0, 1.0) * 32767.0))
		stereo.encode_s16(4 * i + 2, int(clampf(center - side * fade, -1.0, 1.0) * 32767.0))
	clip.stereo = true
	clip.data = stereo
	return clip
