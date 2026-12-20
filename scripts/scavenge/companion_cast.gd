extends MultiMeshInstance3D
## A companion's attack is one continuous gesture. The motes are depth-tested
## in the field and share one material and draw, including the impact.

const WildView = preload("res://scripts/scavenge/wild_view.gd")
const FADE := 0.22
const HEAL := Color("#56ffd0")
const LIMIT := 36
var event: Dictionary
var windup := 0.16
var contact := 0.0
var arrived := false
var target: Vector3
var origin := Vector3.INF
enum Shape { FLARE, BRINE, LANTERN }
var _shape := Shape.FLARE
var _hot: Color
var _edge: Color
var _lamp := OmniLight3D.new()
var _eye: Vector3
var _screen: Basis
var _used := 0
static var _spark: QuadMesh


func _init(family: String, pigment: Color) -> void:
	_edge = pigment
	match family:
		"cinderkit": _edge = Color("#ff5214")
		"brineback":
			_shape = Shape.BRINE
			_edge = Color("#249bdc")
		"lanternray":
			_shape = Shape.LANTERN
			_edge = Color("#ed52b8")
	_hot = _edge.lightened(0.68)
	if family == "cinderkit":
		_hot = Color("#ffdb54")
	if _spark == null:
		_spark = _spark_mesh()
	cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	multimesh = MultiMesh.new()
	multimesh.transform_format = MultiMesh.TRANSFORM_3D
	multimesh.use_colors = true
	multimesh.mesh = _spark
	multimesh.instance_count = LIMIT
	multimesh.visible_instance_count = 0
	_lamp.light_color = _edge
	_lamp.omni_range = 1.6
	_lamp.light_energy = 0.0
	add_child(_lamp)


static func _spark_mesh() -> QuadMesh:
	var haze := GradientTexture2D.new()
	haze.width = 32
	haze.height = 32
	haze.fill = GradientTexture2D.FILL_RADIAL
	haze.fill_from = Vector2(0.5, 0.5)
	haze.fill_to = Vector2(1.0, 0.5)
	haze.gradient = Gradient.new()
	haze.gradient.offsets = PackedFloat32Array([0.0, 0.28, 0.64, 1.0])
	haze.gradient.colors = PackedColorArray([Color.WHITE, Color(1,1,1,0.84), Color(1,1,1,0.22), Color(1,1,1,0)])
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.vertex_color_use_as_albedo = true
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.albedo_texture = haze
	var spark := QuadMesh.new()
	spark.size = Vector2.ONE
	spark.material = mat
	return spark


func prepare_sample(at: Vector3) -> void:
	# Even an idle lamp selects the point-light shader for nearby samples.
	_lamp.hide()
	multimesh.set_instance_transform(0, Transform3D(Basis.IDENTITY, at))
	multimesh.visible_instance_count = 1


func begin(shot: Dictionary) -> void:
	event = shot
	target = shot.to
	origin = Vector3.INF
	arrived = false
	var reach: float = shot.from.distance_to(target)
	windup = 0.055 if shot.has("contact") else 0.16
	contact = shot.get("contact", windup + clampf(0.08 + reach * 0.014, 0.11, 0.21))


func pose_actor(actor: WildView, age: float) -> void:
	var t := age - windup
	actor.brace = smoothstep(-windup, -0.03, t) * (1.0 - smoothstep(-0.03, 0.0, t))
	actor.spring_out = smoothstep(-0.05, 0.024, t) * (1.0 - smoothstep(0.024, 0.26, t))


func _mote(at: Vector3, along: Vector3, length: float, width: float, tint: Color) -> void:
	# Project onto the view plane so even a foreshortened spark retains a core.
	var right := along.slide(_screen.z)
	if right.length_squared() < 0.00001:
		right = _screen.x
	else:
		right = right.normalized()
	var up := _screen.z.cross(right)
	var extent := Basis(right * length, up * width, _screen.z)
	tint.a *= smoothstep(1.2, 2.1, at.distance_to(_eye))
	multimesh.set_instance_transform(_used, Transform3D(extent, at))
	multimesh.set_instance_color(_used, tint)
	_used += 1


func _glow(at: Vector3, energy: float, tint: Color) -> void:
	_lamp.position = at
	_lamp.light_color = tint
	_lamp.light_energy = energy


func _kindle(mouth: Vector3, age: float) -> void:
	var heat := smoothstep(0.0, windup, age)
	if heat <= 0.0:
		_lamp.light_energy = 0.0
		return
	var at := mouth + mouth.direction_to(target) * 0.066
	_glow(at, heat * 1.65, _edge)
	_mote(at, _screen.x, 0.51 * heat, 0.44 * heat, Color(_edge, 0.64))
	for i in 6:
		var ray := _screen.x.rotated(_screen.z, i * 2.4 + heat * 1.8)
		var pos := at + ray * (0.04 + (1.0 - heat) * (0.13 + i * 0.025))
		_mote(pos, ray, 0.070, 0.024, Color(_hot, heat))
	_mote(at, _screen.x, 0.19 * heat, 0.14 * heat, _hot)
	_mote(at, _screen.x, 0.09 * heat, 0.085 * heat, Color.WHITE)


func _fly(progress: float) -> void:
	var distance := origin.distance_to(target)
	var lift := minf(0.46, distance * 0.14) * (1.32 if _shape == Shape.BRINE else 1.0)
	var head := origin.lerp(target, progress) + Vector3.UP * (lift * 4.0 * progress * (1.0 - progress))
	var tangent := target - origin + Vector3.UP * (4.0 * lift * (1.0 - 2.0 * progress))
	var side := _screen.z.cross(tangent).normalized()
	# Only the leading part of the arc burns. The tail cannot extend back
	# through the animal as it runs toward the target.
	var tail := minf(distance * progress, 0.54 + 0.045 * distance)
	_glow(head, 2.25, _edge)
	_mote(head, tangent, 0.62, 0.47, Color(_edge, 0.64))
	for i in range(8, -1, -1):
		var lag := float(i) / 8.0
		var t := maxf(0.0, progress - lag * tail / maxf(distance, 0.01))
		var at := origin.lerp(target, t) + Vector3.UP * (4.0 * lift * t * (1.0 - t))
		var r := 1.0 - lag * 0.80
		var wave := sin(lag * 7.0 - progress * 12.0) * lag
		match _shape:
			Shape.BRINE:
				var drop := at + side * (0.19 * lag * sin(i * 2.4)) - Vector3.UP * (0.14 * lag * lag)
				_mote(drop, tangent, 0.26 * r, 0.24 * r, _edge)
				_mote(drop + _screen.y * 0.024 * r, tangent, 0.14 * r, 0.070 * r, _hot)
			Shape.LANTERN:
				var split := side * (0.14 * wave)
				_mote(at + split, tangent, 0.33 * r, 0.145 * r, _edge)
				_mote(at - split, tangent, 0.28 * r, 0.115 * r, Color("#aedaff"))
				_mote(at + split, tangent, 0.19 * r, 0.076 * r, _hot)
			Shape.FLARE:
				var bend := side * (0.036 * wave)
				_mote(at + bend, tangent, 0.44 * r, 0.27 * r, Color(_edge, r))
				_mote(at - bend, tangent, 0.31 * r, 0.122 * r, _hot.lerp(_edge, lag))
				var curl := sin(i * 2.35 + progress * 4.0) * (0.08 + 0.16 * lag)
				_mote(at + side * curl, tangent, 0.11 * r, 0.036 * r, _hot)
	_mote(head, tangent, 0.23, 0.083, Color("#fffef2"))


func _scatter(phase: float) -> void:
	var remaining := 1.0 - phase
	var away := target.direction_to(origin)
	_glow(target + away * 0.13, remaining * remaining * 3.5, _edge)
	_mote(target, _screen.x, 0.85, 0.85, Color(_edge, remaining * remaining))
	_mote(target, _screen.x, 0.48 * remaining, 0.36 * remaining, _hot)
	for i in 12:
		var ray := _screen.x.rotated(_screen.z, 2.4 * i) + away * 0.52
		var at := target + ray * (0.04 + (0.62 + 0.24 * sin(i * 4.25)) * (1.0 - remaining * remaining))
		at.y -= 0.24 * phase * phase
		_mote(at, ray - Vector3.UP * phase, 0.22 * remaining, 0.052 * remaining, _hot.lerp(_edge, phase))


func _repair(mouth: Vector3, core: Vector3, time: float) -> void:
	var across := _screen.z.cross(core - mouth).normalized()
	for i in 2:
		var t := fposmod(time * 1.4 + i * 0.5, 1.0)
		for j in 7:
			var f := t - j * 0.022
			if f <= 0:
				continue
			var at := mouth.lerp(core, f)
			at += across * sin(PI * f) * (0.18 if i == 0 else -0.18)
			var radius := (1.0 - j * 0.135) * sin(f * PI) * 0.21
			_mote(at, core - mouth, radius * 1.45, radius, HEAL.lightened(0.7 if j == 0 else 0.0))
	var pulse := 0.7 + 0.3 * cos(time * 17.6)
	_glow(core, pulse, HEAL)
	_mote(core, _screen.x, 0.47, 0.47, Color(HEAL, pulse))


func sync(camera: Camera3D, actor: WildView, age: float, core: Vector3, time: float) -> bool:
	var active := not event.is_empty() and age < contact + FADE
	if not active and not core.is_finite():
		if _used > 0:
			_used = 0
			multimesh.visible_instance_count = 0
			_lamp.light_energy = 0.0
		return false
	_screen = camera.global_basis
	_eye = camera.global_position
	_used = 0
	var landed := false
	if not active:
		_repair(actor.cast_origin(), core, time)
	elif age < windup:
		_kindle(actor.cast_origin(), age)
	else:
		if not origin.is_finite():
			origin = actor.cast_origin()
		if age < contact:
			_fly((age - windup) / (contact - windup))
		else:
			landed = not arrived
			arrived = true
			_scatter((age - contact) / FADE)
	multimesh.visible_instance_count = _used
	return landed
