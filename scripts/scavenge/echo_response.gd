extends MultiMeshInstance3D
## The ground throws the pilot's transmission back. Once the circuit opens,
## the same three notes arrive vertically and the companion listens for a reply.
const WildView = preload("res://scripts/scavenge/wild_view.gd")
const Sfx = preload("res://scripts/scavenge/sfx.gd")
const ROCK := Color("#ff4433")
const EDGE := Color("#ff9966")
const ORBIT := Color("#75f5eb")
const NOTE := Color("#e9ffff")
const PERIOD := 5.7
const FIRST_TAP := 0.85
const TAPS := [0.0, 0.32, 0.64]
const ANSWER := [0.0, 0.32, 1.06]

var _started := -1.0
var _reply := -1.0
var _next := 0
var _cycle := -1
var _center := Vector2.ZERO
var _eye: Vector3
var _used := 0
var _lamp := OmniLight3D.new()


static func applies(sim) -> bool:
	return sim.fieldwork != null and sim.mission.get("chapter", 0) in [5, 6, 7, 8, 12, 16]


func _init() -> void:
	cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	multimesh = MultiMesh.new()
	multimesh.transform_format = MultiMesh.TRANSFORM_3D
	multimesh.use_colors = true
	multimesh.mesh = _flake()
	multimesh.instance_count = 128
	multimesh.visible_instance_count = 0
	_lamp.omni_range = 3.4
	_lamp.light_energy = 0.0
	add_child(_lamp)


func sync(sim, partner: WildView, sound: Sfx) -> void:
	var field = sim.fieldwork
	var chapter := int(sim.mission.chapter)
	_eye = sim.eye_position()
	_used = 0
	_lamp.light_energy = 0.0
	if partner != null:
		partner.echo_posture = 0.0
	var live: bool = field.active()
	match chapter:
		5:
			# Once it starts, the rock keeps broadcasting even if the core fails.
			if _started >= 0.0 or not live or (field.operation() != null and not field.operation().disabled):
				_feedback(sim, partner, sound, field.sites[-1])
		6:
			_feedback(sim, partner, sound, field.sites[0])
		7:
			if live:
				_feedback(sim, partner, sound, field.sites[-1])
			else:
				_receive(sim, partner, sound, TAPS)
		8:
			if not live:
				_receive(sim, partner, sound, ANSWER)
		12:
			if field.index > 0:
				_receive(sim, partner, sound, TAPS)
		16:
			var uplink = field.operation()
			if uplink != null and uplink.echo_shield:
				_shelter(uplink.target(sim.level), sim.time, uplink.shield_until, partner)
	if multimesh.visible_instance_count != _used:
		multimesh.visible_instance_count = _used


func _feedback(sim, partner: WildView, sound: Sfx, mast: Vector2) -> void:
	if _started < 0.0:
		_started = sim.time
	var age: float = sim.time - _started - 0.42
	if age < 0.0:
		return
	var cycle := floori(age / PERIOD)
	age -= cycle * PERIOD
	if age > 1.57:
		return
	var animal: Vector2 = sim.companion_at if partner != null else sim.pos
	if cycle != _cycle:
		_cycle = cycle
		_next = 0
		# A remote mast resonates through the nearest seam in the colony.
		_center = mast if animal.distance_squared_to(mast) < 42.0 and sim.level.line_of_sight(animal, mast) else animal + sim.forward() * 2.1
	while _next < TAPS.size() and age >= TAPS[_next]:
		sound.play("hull", 0.43, [0.61, 0.91, 0.69][_next])
		if _next == 0:
			sound.play("glass", 0.24, 0.61)
			sound.play("glass", 0.24, 0.64)
		elif _next == 1 and partner != null:
			sound.play("purr" if partner.deliberate else "chirrup", 0.49, 0.78)
		_next += 1
	var impact := age - 0.16
	var flinch := smoothstep(0.0, 0.08, impact) * (1.0 - smoothstep(0.64, 1.30, impact))
	if partner != null:
		partner.echo_posture = -flinch * (0.83 + 0.17 * cos(impact * TAU / 0.32))
	_lamp.position = sim.level.on_floor(animal, 0.92)
	_lamp.light_color = ROCK
	_lamp.light_energy = flinch * 1.45
	# Irregular rising mineral teeth leave the floor clear between wavefronts.
	for strand in 2:
		var t := (age - strand * 0.32) / 1.18
		if t <= 0.0 or t >= 1.0:
			continue
		var power := sin(PI * pow(t, 0.76))
		var radius := (0.42 + t * 9.3) if strand == 0 else (0.40 + t * 1.32)
		var base := _center if strand == 0 else animal
		var previous: Vector3
		for i in 42:
			var ray := Vector2.from_angle(i * TAU / 42.0 + strand)
			var tooth := 0.5 + 0.5 * sin(i * 4.6 + 0.3)
			var site := base + ray * (radius + 0.17 * tooth)
			var foot: Vector3 = sim.level.on_floor(site, 0.055)
			if strand == 0 and i > 0:
				var segment := foot - previous
				_shard(foot - segment * 0.5, segment, segment.length() * 1.3, 0.045 * power, Color(ROCK, power))
			previous = foot
			var length := (0.08 + 0.43 * tooth) * power
			var at := foot + Vector3.UP * (0.47 * length)
			var lean := Vector3(ray.x * 0.42, 1, ray.y * 0.42)
			_shard(at, lean, length, (0.025 + tooth * 0.035) * power, Color(ROCK.lerp(EDGE, tooth), power))


func _receive(sim, partner: WildView, sound: Sfx, taps: Array) -> void:
	if _reply < 0.0:
		_reply = sim.time
		_next = 0
		sound.clear_carrier()
	var t: float = sim.time - _reply - FIRST_TAP
	if t > 2.65:
		return
	while _next < taps.size() and t >= taps[_next]:
		sound.tap(_next)
		_next += 1
	var rise := smoothstep(-0.52, 0.03, t) * (1.0 - smoothstep(1.4, 2.45, t))
	if partner != null:
		partner.echo_posture = rise
	var tracking: bool = sim.mission.chapter == 12
	var mast: Vector3 = sim.level.on_floor(sim.fieldwork.sites[0 if tracking else -1], 1.99)
	var pickup: Vector3 = sim.level.on_floor(sim.fieldwork.sites[-1] if tracking else sim.exit_pos(), 1.99)
	var base: Vector3 = sim.level.on_floor(sim.companion_at, 0.8) if partner != null else mast
	_lamp.position = base + Vector3.UP * 0.58
	_lamp.light_color = ORBIT
	_lamp.light_energy = 0.79 * rise
	for i in taps.size():
		var age: float = t - taps[i]
		if age < -0.45 or age > 1.08:
			continue
		var strength := smoothstep(-0.45, -0.08, age) * (1.0 - smoothstep(0.22, 1.08, age))
		var descent := pow(maxf(0.0, -age) / 0.45, 2)
		# Someone already running home sees the same reply at the pickup
		# dish as someone still looking at the fuses.
		for j in 14:
			var angle := j * TAU / 14.0 + age
			var ray := Vector3(cos(angle), 0, sin(angle))
			var offset := 0.23 + 0.76 * descent + 1.95 * maxf(0.0, age)
			var height := 6.6 * descent + 0.06 * cos(angle * 3.0) + 0.12 * i
			var point := ray * offset + Vector3.UP * height
			var streak := Vector3.UP * (0.15 + descent * 4.0) + ray.cross(Vector3.UP) * (0.10 + maxf(0.0, age))
			_shard(mast + point, streak, streak.length(), 0.044 * strength, Color(ORBIT, strength))
			_shard(pickup + point, streak, streak.length(), 0.044 * strength, Color(ORBIT, strength))
		if partner == null:
			continue
		for j in 12:
			var a := TAU * j / 12 + t + i
			var ray := Vector3(cos(a), 0, sin(a))
			var spread := 0.43 + 0.51 * descent + 0.84 * maxf(age, 0)
			var y := 4.8 * descent + 0.09 * cos(a * 3.0 + i) + 1.18 * maxf(0.0, age)
			var color := NOTE if j % 3 == 0 else ORBIT
			_shard(base + ray * spread + Vector3.UP * y, Vector3.UP, (0.10 + descent * 1.6) * strength, 0.028 * strength, Color(color, strength))


func _shelter(at: Vector3, time: float, end: float, partner: WildView) -> void:
	var power := smoothstep(0, 0.65, end - time)
	if partner != null:
		partner.echo_posture = power * 0.6
	for i in 3:
		var age := fposmod((end - time) * 0.39 + i / 3.0, 1.0)
		var height := age * 1.9
		var radius := sqrt(4.0 - height * height)
		for j in 29:
			var a := TAU * j / 29 + age * 1.12
			var ray := Vector3(cos(a), 0, sin(a))
			var pos := at + ray * radius + Vector3.UP * (height - 0.45)
			_shard(pos, ray.cross(Vector3.UP), 0.18, 0.018, Color(ORBIT, sin(PI * age) * power * 0.72))


func _shard(at: Vector3, direction: Vector3, length: float, radius: float, tint: Color) -> void:
	tint.a *= smoothstep(1.1, 2.3, at.distance_to(_eye))
	if minf(length, radius) < 0.001 or tint.a < 0.02:
		return
	var basis := Basis(Quaternion(Vector3.UP, direction.normalized())).scaled_local(Vector3(radius, length, radius))
	multimesh.set_instance_transform(_used, Transform3D(basis, at))
	multimesh.set_instance_color(_used, tint)
	_used += 1


func _flake() -> ArrayMesh:
	var surface := SurfaceTool.new()
	surface.begin(Mesh.PRIMITIVE_TRIANGLES)
	for i in 4:
		var a := Vector3.RIGHT.rotated(Vector3.UP, i * TAU / 4)
		var b := Vector3.RIGHT.rotated(Vector3.UP, (i + 1) * TAU / 4)
		for point in [a, b, Vector3.UP * 0.5, b, a, Vector3.DOWN * 0.5]:
			surface.set_color(Color.WHITE if point.y >= 0 else Color(0.8, 0.5, 0.3, 0.2))
			surface.add_vertex(point)
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.vertex_color_use_as_albedo = true
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	surface.set_material(mat)
	return surface.commit()
