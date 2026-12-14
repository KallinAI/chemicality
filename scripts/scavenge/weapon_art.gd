extends TextureRect
## Registration points on the first-person paintings. The bore and rear sight
## define the line to the crosshair even as each sized chassis sways or recoils.
const COILS = preload("res://assets/art/scavenge/field-coils.gdshader")
const MODELS := {
	"arc": {
		"texture": preload("res://assets/art/scavenge/arc-pistol-v3.png"),
		"muzzle": Vector2(0.125, 0.056), "rear": Vector2(0.500, 0.325),
		"vents": [Vector2(0.355, 0.249), Vector2(0.547, 0.254)],
		"cell": Vector4(0.398, 0.212, 0.432, 0.263), "radius": 0.042,
		"weight": 0.84, "tilt": 0.32, "height": 156.0, "offset": 71.0, "kick": 7.0, "flash": 0.11,
	},
	"ferrite": {
		"texture": preload("res://assets/art/scavenge/ferrite-rail-v1.webp"),
		"muzzle": Vector2(0.027, 0.089), "rear": Vector2(0.815, 0.476),
		"vents": [Vector2(0.330, 0.244), Vector2(0.531, 0.417)],
		"cell": Vector4(0.217, 0.157, 0.428, 0.265), "radius": 0.022,
		"weight": 1.20, "tilt": 0.21, "height": 211.0, "offset": 65.0, "kick": 12.0, "flash": 0.11,
	},
	"neon": {
		"texture": preload("res://assets/art/scavenge/neon-cyclotron-v1.webp"),
		"muzzle": Vector2(0.437, 0.351), "rear": Vector2(0.745, 0.693),
		"vents": [Vector2(0.27, 0.43), Vector2(0.55, 0.56)],
		"cell": Vector4(0.436, 0.351, 0.438, 0.351), "radius": 0.085,
		"weight": 1.00, "tilt": 0.20, "height": 191.0, "offset": 123.0, "kick": 3.6, "flash": 0.071,
	},
	"cinder": {
		"texture": preload("res://assets/art/scavenge/cinder-scattergun-v1.webp"),
		"muzzle": Vector2(0.055, 0.22), "rear": Vector2(0.782, 0.555),
		"vents": [Vector2(0.449, 0.282), Vector2(0.421, 0.409)],
		"cell": Vector4(0.365, 0.242, 0.499, 0.293), "radius": 0.032,
		"weight": 1.34, "tilt": 0.26, "height": 208.0, "offset": 81.0, "kick": 14.0, "flash": 0.12,
	},
}

# Coordinates below are in the source paintings. The glove and the contents of
# each socket can travel independently while preserving the painted perspective.
const EMBER_UPPER := [
	Vector2(239, 131), Vector2(264, 105), Vector2(283, 104), Vector2(451, 148),
	Vector2(442, 172), Vector2(429, 212), Vector2(425, 229), Vector2(251, 183), Vector2(233, 164)]
const EMBER_LOWER := [
	Vector2(215, 221), Vector2(232, 201), Vector2(251, 198), Vector2(429, 243),
	Vector2(413, 263), Vector2(400, 302), Vector2(396, 319), Vector2(228, 277), Vector2(208, 253)]
const GOLD_PACK := [
	Vector2(90, 69), Vector2(102, 58), Vector2(350, 133), Vector2(395, 149),
	Vector2(375, 167), Vector2(353, 200), Vector2(83, 92), Vector2(83, 81)]
const FERRITE_SLEEVE := [
	Vector2(0, 408), Vector2(0, 288), Vector2(110, 209), Vector2(132, 184),
	Vector2(145, 163), Vector2(157, 142), Vector2(165, 138), Vector2(173, 145),
	Vector2(177, 160), Vector2(178, 195), Vector2(196, 214), Vector2(217, 238),
	Vector2(223, 263), Vector2(228, 277), Vector2(234, 294), Vector2(239, 305),
	Vector2(239, 324), Vector2(254, 408)]
const CINDER_SLEEVE := [
	Vector2(0, 455), Vector2(0, 340), Vector2(109, 322), Vector2(96, 272),
	Vector2(101, 260), Vector2(116, 260), Vector2(130, 268), Vector2(161, 313),
	Vector2(184, 332), Vector2(207, 359), Vector2(239, 382), Vector2(256, 395),
	Vector2(250, 423), Vector2(250, 455)]
const RELEASE := 0.18
const PICKUP := 0.43
const SEAT := 0.735
const SECOND_SEAT := 0.805

var lean := 0.0
var travel := 0.0
var _angles: Vector2
var _momentum := Vector2.ZERO
var _swing := Vector2.ZERO
var _dash := 0.0
var _finish := ShaderMaterial.new()
var _model: Dictionary


func _init(model: Dictionary, view_size: Vector2, tint: Color, angles: Vector2) -> void:
	_model = model
	_angles = angles
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	texture = model.texture
	size = view_size
	pivot_offset = Vector2(model.muzzle) * size
	_finish.shader = COILS
	_finish.set_shader_parameter("painting", texture)
	_finish.set_shader_parameter("cell_a", model.cell)
	_finish.set_shader_parameter("tint", tint)
	_finish.set_shader_parameter("aspect", size.aspect())
	_finish.set_shader_parameter("radius", model.radius)
	_finish.set_shader_parameter("orbital", model == MODELS.neon)
	_finish.set_shader_parameter("pack", model == MODELS.cinder or model == MODELS.ferrite)
	_finish.set_shader_parameter("twin", model == MODELS.cinder)
	_finish.set_shader_parameter("tip", model.muzzle)
	material = _finish


func advance(dt: float, angles: Vector2, dashing: bool, stride: float, pace: float, strafe: float) -> void:
	var delta := Vector2(angle_difference(_angles.x, angles.x), angles.y - _angles.y)
	_angles = angles
	# A damped spring carries a little weight through a sudden stop, including a dash landing.
	var weight: float = _model.weight
	_dash = move_toward(_dash, float(dashing), dt * (8.0 if dashing else 5.5))
	var target := Vector2(sin(stride * PI) * pace * 0.54 + strafe * 0.58, _dash)
	target += (delta / maxf(0.001, dt)).limit_length(3.5) * Vector2(0.29, 0.26)
	var frequency := 18.0 / weight
	var decay := exp(-frequency * dt)
	var impulse := (_momentum + frequency * (_swing - target)) * dt
	_momentum = (_momentum - frequency * impulse) * decay
	_swing = target + (_swing - target + impulse) * decay
	if target == Vector2.ZERO and _swing.length_squared() + _momentum.length_squared() < 0.00001:
		_swing = Vector2.ZERO
		_momentum = Vector2.ZERO
	lean = _swing.x * 0.066 + _swing.y * 0.045 + _dash * 0.072
	travel = _swing.y * 7.0 + _dash * 6.0 + _momentum.y * 0.58


func present(pose: Transform2D, zoom: float, opening: float, heat: float, flash: float, spin: float, phase := 0.0) -> void:
	position = pose.origin - pivot_offset
	rotation = pose.get_rotation()
	scale = pose.get_scale()
	_finish.set_shader_parameter("free_hand", phase >= 0.065 and phase <= 0.965)
	self_modulate.a = 1.0 - zoom
	_finish.set_shader_parameter("light_angle", _swing.x + 0.4 * _swing.y + opening + flash * 0.3)
	_finish.set_shader_parameter("opening", opening)
	_finish.set_shader_parameter("heat", heat)
	_finish.set_shader_parameter("flash", flash)
	_finish.set_shader_parameter("spin", spin)


func reload_pose(rest: Transform2D, phase: float) -> Transform2D:
	var twins := _model == MODELS.cinder
	var display := smoothstep(0.04, 0.27, phase) - smoothstep(0.81, 1.0, phase)
	var knock := _impact(phase, SEAT) + (_impact(phase, SECOND_SEAT) if twins else 0.0)
	var tilt := (-0.21 if twins else 0.14) * display + knock * 0.028
	var lift := Vector2(-24, 34) if twins else Vector2(-14, -7)
	var pivot := rest.origin + lift * display + knock * Vector2(3, 4)
	var scale_up := 1.0 + (0.09 if twins else 0.16) * display
	return Transform2D(rest.get_rotation() + tilt, pivot).scaled_local(Vector2.ONE * scale_up)


static func _impact(phase: float, at: float) -> float:
	return smoothstep(at - 0.024, at, phase) - smoothstep(at, at + 0.066, phase)


func draw_reload(canvas: CanvasItem, pose: Transform2D, phase: float) -> void:
	if phase < 0.065 or phase > 0.965:
		return
	var base := pose.translated_local(-pivot_offset).scaled_local(size / texture.get_size())
	var twins := _model == MODELS.cinder
	var pivot := Vector2(338, 166) if twins else Vector2(232, 122)
	var packs := [EMBER_UPPER, EMBER_LOWER] if twins else [GOLD_PACK]
	for polygon in packs:
		_patch(canvas, base, polygon, Color(0.098, 0.088, 0.084))
		var lip := base * PackedVector2Array(polygon)
		lip.append(lip[0])
		canvas.draw_polyline(lip, Color("#211614"), 1.4, true)
		for i in range(1, 7):
			var p := lip[1].lerp(lip[3], i / 7.0)
			var q := lip[-3].lerp(lip[-4], i / 7.0)
			canvas.draw_line(p, q, Color("#59463d"), 1.15, true)
	for i in packs.size():
		var delay := i * (SECOND_SEAT - SEAT)
		var t := clampf((phase - RELEASE - delay) / 0.33, 0.0, 1.0)
		if t < 1.0:
			var drop := Vector2(-668 * t, -215 * t + 668 * t * t)
			if not twins:
				drop = Vector2(-420 * t * t, -724 * t + 195 * t * t)
			var angle := (1.8 if i == 0 else -2.3) * t
			var spent := _carry(base, pivot + Vector2(-23, 93) * i, drop, angle, 1.0 + 0.20 * t)
			var fade := 1.0 - smoothstep(0.68, 1.0, t)
			_mineral_pack(canvas, spent, packs[i], Color(0.55, 0.45, 0.40, fade), t * 1.8)
	var palm := Vector2(137, 326) if twins else Vector2(179, 188)
	var grip := Vector2(299, 268) if twins else Vector2(183, 135)
	var pull := smoothstep(0.075, 0.37, phase)
	var bring := smoothstep(0.385, 0.615, phase)
	var push := smoothstep(0.613, SEAT, phase)
	var back := smoothstep(SECOND_SEAT if twins else SEAT + 0.041, 0.965, phase)
	var pocket := Vector2(-358, 470) if twins else Vector2(-413, 621)
	var lifted := Vector2(-244, -48) if twins else Vector2(-91, -120)
	var aim := pocket.lerp(lifted, bring)
	var angle := lerpf(-0.83, -0.20 if twins else 0.12, bring)
	if phase >= 0.385:
		var grip_pose := _carry(base, grip, aim * (1.0 - push), angle * (1.0 - push), 1.0 + 0.26 * (1.0 - push))
		var close := 1.0 - smoothstep(0.595, SEAT, phase)
		_grip(canvas, grip_pose, twins, close, false)
		for i in packs.size():
			var press := smoothstep(0.613 + i * 0.038, SEAT + i * (SECOND_SEAT - SEAT), phase)
			var travel := 1.0 - press
			var pack := _carry(base, grip, aim * travel, angle * travel, 1.0 + 0.26 * travel)
			_mineral_pack(canvas, pack, packs[i], Color.WHITE, travel)
		_grip(canvas, grip_pose, twins, close, true)
	var waypoint := (grip + aim * (1.0 - push)).lerp(palm, back)
	var wrist := palm.lerp(waypoint, pull)
	var turn := angle * pull * (1.0 - push) + 0.29 * (pull - back)
	var arm := _carry(base, palm, wrist - palm, turn, 1.0 + 0.22 * (pull - back))
	var glove := CINDER_SLEEVE if twins else FERRITE_SLEEVE
	var tail := [glove[0], glove[-1], Vector2(glove[-1].x, 640), Vector2(0, 640)]
	_patch(canvas, arm, tail, Color.WHITE, true)
	_patch(canvas, arm, glove, Color.WHITE)


static func _carry(base: Transform2D, pivot: Vector2, offset: Vector2, angle: float, magnification: float) -> Transform2D:
	var part := Transform2D(angle, pivot + offset).scaled_local(Vector2.ONE * magnification)
	return base * part.translated_local(-pivot)


# The back of the glove passes behind the bright pack. Only the curled
# fingertips cross its top edge, and they release before it enters the socket.
func _grip(canvas: CanvasItem, hand: Transform2D, twins: bool, close: float, tips: bool) -> void:
	if close <= 0.0:
		return
	var origin := Vector2(286, 110) if twins else Vector2(156, 75)
	var axis := Vector2.from_angle(0.27)
	var sample := Vector2(583, 501) if twins else Vector2(543, 516)
	var normal := Vector2(-axis.y, axis.x)
	if not tips:
		var palm := PackedVector2Array()
		var uv := PackedVector2Array()
		var depth := 191.0 if twins else 133.0
		for i in 20:
			var r := Vector2.from_angle(i * TAU / 20.0)
			palm.append(hand * (origin + axis * (58.0 + r.x * 54.0) + normal * ((0.50 + r.y * 0.53) * depth)))
			uv.append((sample + r * Vector2(18, 16)) / texture.get_size())
		canvas.draw_polygon(palm, PackedColorArray([Color(0.54, 0.54, 0.54, close)]), uv, texture)
		return
	for digit in 4:
		var edge := PackedVector2Array()
		var uv := PackedVector2Array()
		var center := origin + axis * (13.0 + 29.4 * digit) + normal * (9.0 + sin(digit * 1.2) * 3.0)
		var bend := (1.0 - close) * 17.0
		for i in 16:
			var r := Vector2.from_angle(i * TAU / 16.0)
			var grip := signf(r.x) * pow(absf(r.x), 0.78) * (16.5 - digit * 0.5)
			var tip := signf(r.y) * pow(absf(r.y), 0.75) * (24.0 - digit)
			edge.append(hand * (center + axis * (grip - tip * 0.12) + normal * (tip - bend)))
			uv.append((sample + Vector2(16.0 * r.y, -15.0 * r.x)) / texture.get_size())
		canvas.draw_polygon(edge, PackedColorArray([Color(1.12, 1.10, 1.09, close)]), uv, texture)
		edge.append(edge[0])
		canvas.draw_polyline(edge, Color("#140d0b", 0.88 * close), 0.8, true)


func _mineral_pack(canvas: CanvasItem, transform: Transform2D, contour: Array, shade: Color, lift: float) -> void:
	var depth := smoothstep(0.0, 0.23, lift)
	if depth < 0.01:
		_patch(canvas, transform, contour, shade)
		return
	var rim := transform * PackedVector2Array(contour)
	rim.append(rim[0])
	var side := Vector2(-1, 4) * depth
	canvas.draw_colored_polygon(Transform2D(0, side) * rim.slice(0, -1), Color("#402c23", shade.a))
	_patch(canvas, transform, contour, shade)
	canvas.draw_polyline(rim, Color("#3e2b20", shade.a * depth), 1.4, true)
	canvas.draw_line(rim[2], rim[3], Color("#ffdbad", shade.a * depth * 0.85), 1.4, true)
	var twins := _model == MODELS.cinder
	var middle := Vector2(613, 382) if twins else Vector2(515, 126)
	var cap_center: Vector2 = contour[3].lerp(contour[6] if twins else contour[5], 0.5)
	var axis: Vector2 = (contour[6] if twins else contour[5]) - contour[3]
	var edge := PackedVector2Array()
	var uv := PackedVector2Array()
	for i in 16:
		var r := Vector2.from_angle(i * TAU / 16.0)
		edge.append(transform * (cap_center + axis * r.y * 0.51 + axis.orthogonal() * r.x * 0.21))
		uv.append((middle + r * (41.0 if twins else 30.0)) / texture.get_size())
	canvas.draw_polygon(edge, PackedColorArray([Color(shade, shade.a * depth)]), uv, texture)
	edge.append(edge[0])
	canvas.draw_polyline(edge, Color("#241b1b", shade.a * depth), 1.1, true)


func _patch(canvas: CanvasItem, transform: Transform2D, contour: Array, shade: Color, sleeve := false) -> void:
	var coords := PackedVector2Array(contour)
	var vertices := transform * coords
	var dimensions := texture.get_size()
	for i in coords.size():
		# Keep the cuff below the screen while the wrist lifts the fresh pack.
		if sleeve and coords[i].y == dimensions.y:
			vertices[i].y = maxf(vertices[i].y, 383.0)
		coords[i] /= dimensions
	canvas.draw_polygon(vertices, PackedColorArray([shade]), coords, texture)
