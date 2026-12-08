extends RefCounted
## Rigid atlas cutouts. Coordinates are relative to each boss's tight source rectangle.
## Walkers have parented hip, knee and ankle pivots. The art between joints never scales.

const TITAN := {
	"hull": [0.5, 0, 0.64, 0.09, 0.69, 0.21, 0.68, 0.32, 0.72, 0.41, 0.67, 0.54,
		0.61, 0.68, 0.5, 0.72, 0.39, 0.68, 0.33, 0.54, 0.28, 0.41, 0.32, 0.32, 0.31, 0.21, 0.36, 0.09],
	"front": {
		"hip": Vector2(0.31, 0.42), "knee": Vector2(0.13, 0.65), "ankle": Vector2(0.13, 0.84),
		"upper": [0.31, 0.30, 0.37, 0.37, 0.35, 0.49, 0.26, 0.55, 0.20, 0.67, 0.07, 0.67,
			0.05, 0.59, 0.065, 0.49, 0.055, 0.38, 0.19, 0.30],
		"lower": [0.07, 0.60, 0.17, 0.59, 0.23, 0.68, 0.20, 0.85, 0.075, 0.88, 0.02, 0.76],
		"foot": [0.065, 0.80, 0.19, 0.80, 0.235, 0.91, 0.23, 1, 0, 1, 0, 0.89],
	},
	"rear": {
		"hip": Vector2(0.35, 0.19), "knee": Vector2(0.28, 0.12), "ankle": Vector2(0.255, 0.22),
		"upper": [0.20, 0.04, 0.33, 0.04, 0.41, 0.15, 0.36, 0.27, 0.26, 0.22, 0.21, 0.16],
		"lower": [0.21, 0.105, 0.31, 0.12, 0.32, 0.23, 0.22, 0.27, 0.17, 0.21],
		"foot": [0.20, 0.195, 0.29, 0.195, 0.31, 0.30, 0.17, 0.30, 0.17, 0.24],
	},
}
const COLOSSUS := {
	"hull": [0.50, 0, 0.61, 0.06, 0.68, 0.21, 0.70, 0.39, 0.67, 0.53, 0.59, 0.67, 0.5, 0.73,
		0.41, 0.67, 0.33, 0.53, 0.30, 0.39, 0.32, 0.21, 0.39, 0.06],
	"front": {
		"hip": Vector2(0.34, 0.52), "knee": Vector2(0.23, 0.66), "ankle": Vector2(0.19, 0.88),
		"upper": [0.33, 0.47, 0.40, 0.55, 0.34, 0.67, 0.18, 0.72, 0.14, 0.65, 0.21, 0.54],
		"lower": [0.19, 0.60, 0.29, 0.60, 0.33, 0.73, 0.29, 0.9, 0.10, 0.92, 0.08, 0.77],
		"foot": [0.105, 0.86, 0.29, 0.86, 0.32, 1, 0.07, 1],
	},
	"rear": {
		"hip": Vector2(0.31, 0.23), "knee": Vector2(0.12, 0.44), "ankle": Vector2(0.09, 0.59),
		"upper": [0.10, 0.02, 0.33, 0.02, 0.39, 0.17, 0.35, 0.34, 0.27, 0.49, 0.08, 0.47, 0.01, 0.32],
		"lower": [0.05, 0.40, 0.20, 0.43, 0.20, 0.57, 0.16, 0.65, 0.01, 0.63, 0, 0.49],
		"foot": [0.01, 0.565, 0.17, 0.565, 0.18, 0.67, 0, 0.67],
	},
}
const WARDEN := {
	"hull": [0.16, 0, 0.84, 0, 0.83, 0.23, 0.77, 0.44, 0.68, 0.69, 0.57, 0.93,
		0.42, 0.93, 0.32, 0.69, 0.23, 0.44, 0.17, 0.23],
	"plate": [0.14, 0.16, 0.18, 0.17, 0.27, 0.31, 0.245, 0.42, 0.32, 0.61, 0.39, 0.83,
		0.41, 1, 0.34, 0.98, 0.23, 0.86, 0.13, 0.70, 0.015, 0.47, 0, 0.29],
}
const BEHEMOTH := {
	"hull": [0.14, 0, 0.86, 0, 0.91, 0.22, 1, 0.37, 0.99, 0.52, 0.84, 0.66, 0.75, 0.71,
		0.70, 0.54, 0.63, 0.49, 0.55, 0.50, 0.49, 0.48, 0.39, 0.52, 0.30, 0.54, 0.25, 0.71,
		0.16, 0.66, 0.01, 0.52, 0, 0.37, 0.09, 0.22],
	"bit": [0.27, 0.46, 0.73, 0.46, 0.77, 0.59, 0.66, 0.76, 0.52, 1, 0.47, 1, 0.34, 0.76, 0.23, 0.59],
	"drive": [0.01, 0.03, 0.33, 0.02, 0.31, 0.19, 0.23, 0.29, 0.02, 0.26, 0, 0.15],
}

static var parts := {}


static func draw(c: CanvasItem, kind: String, tex: Texture2D, source: Rect2, body: Rect2,
		tint: Color, distance: float, phase: float) -> void:
	if not parts.has(kind):
		parts[kind] = _cut_parts(kind, source, tex.get_size())
	var rig: Dictionary = parts[kind]
	match kind:
		"titan", "colossus":
			var spread := 0.5 if kind == "titan" else 0.25
			var stride_length := 18.0 if kind == "titan" else 19.0
			var travel := distance / stride_length + phase / TAU
			for side in 2:
				_draw_leg(c, tex, body, tint, rig.rear[side], travel + float(side) * 0.5 + spread, side, true)
				_draw_leg(c, tex, body, tint, rig.front[side], travel + float(side) * 0.5, side, false)
			_draw_part(c, tex, body, tint, rig.hull, Transform2D.IDENTITY)
		"warden":
			var cycle := cos(distance * TAU / 20.0 + phase)
			var brace := smoothstep(0.05, 0.75, cycle)
			_draw_part(c, tex, body, tint, rig.hull, Transform2D.IDENTITY)
			for side in 2:
				var pivot := _point(body, Vector2(0.225 if side == 0 else 0.775, 0.31))
				var joint := _pivot(lerpf(0.34, -0.34, side) * brace, pivot)
				var socket := _point(body, Vector2(0.37 if side == 0 else 0.63, 0.46))
				var piston := _point(body, Vector2(0.21 if side == 0 else 0.79, 0.54))
				c.draw_line(socket, joint * piston, Color("#34333a"), 2, true)
				c.draw_line(socket, joint * piston, Color("#9e9e94"), 0.6, true)
				_draw_part(c, tex, body, tint, rig.plate[side], joint)
		"behemoth":
			var rotation := distance * TAU / 7.0 + phase
			for side in 2:
				var offset := Vector2(0, cos(rotation * 0.5 + side * PI) * 0.6)
				_draw_part(c, tex, body, tint, rig.drive[side], Transform2D(0, offset))
			var thrust := smoothstep(-0.35, 0.8, sin(rotation * 0.5)) * body.size.y * 0.13
			var socket := _point(body, Vector2(0.5, 0.49))
			var extension := Transform2D(0, Vector2(0, thrust))
			c.draw_line(socket, extension * _point(body, Vector2(0.5, 0.65)), Color("#4f4850"), body.size.x * 0.31, true)
			_draw_part(c, tex, body, tint, rig.bit, extension)
			var shine := Vector2(cos(rotation) * body.size.x * 0.09, thrust)
			c.draw_line(_point(body, Vector2(0.43, 0.68)) + shine, _point(body, Vector2(0.55, 0.64)) + shine,
				Color("#dbc1a0"), 0.7, true)
			_draw_part(c, tex, body, tint, rig.hull, Transform2D.IDENTITY)


static func _draw_leg(c: CanvasItem, tex: Texture2D, body: Rect2, tint: Color,
		leg: Dictionary, travel: float, side: int, rear: bool) -> void:
	var phase := fposmod(travel, 1.0)
	var plant := minf(phase / 0.58, 1.0)
	var swing := smoothstep(0.58, 1.0, phase)
	var lift := sin(swing * PI)
	var sign := -1.0 if side == 0 else 1.0
	var hip_angle := sign * (0.28 - 0.56 * (plant - swing))
	var knee_angle := -sign * lift * 0.54
	var hip_pin := _point(body, leg.hip)
	var knee_pin := _point(body, leg.knee)
	var ankle_pin := _point(body, leg.ankle)
	var hip := _pivot(hip_angle, hip_pin)
	var knee := hip * _pivot(knee_angle, knee_pin)
	var ankle := knee * _pivot(-hip_angle - knee_angle * 0.65, ankle_pin)
	# The steel links remain visible where the armor opens around a bent joint.
	c.draw_line(hip_pin, hip * knee_pin, Color("#56504b"), body.size.x * 0.11, true)
	c.draw_line(hip * knee_pin, knee * ankle_pin, Color("#6b6259"), body.size.x * 0.08, true)
	_draw_part(c, tex, body, tint if not rear else tint.darkened(0.16), leg.foot, ankle)
	_draw_part(c, tex, body, tint, leg.lower, knee)
	_draw_part(c, tex, body, tint, leg.upper, hip)


static func _pivot(angle: float, point: Vector2) -> Transform2D:
	return Transform2D(angle, point - point.rotated(angle))


static func _point(body: Rect2, local: Vector2) -> Vector2:
	return body.position + local * body.size


static func _draw_part(c: CanvasItem, tex: Texture2D, body: Rect2, tint: Color, part: Dictionary,
		pose: Transform2D) -> void:
	var points := PackedVector2Array()
	for point in part.points:
		points.append(pose * _point(body, point))
	RenderingServer.canvas_item_add_triangle_array(c.get_canvas_item(), part.triangles, points,
		PackedColorArray([tint]), part.uvs, PackedInt32Array(), PackedFloat32Array(), tex.get_rid())


static func _cut_parts(kind: String, source: Rect2, texture_size: Vector2) -> Dictionary:
	var design: Dictionary = {"titan": TITAN, "colossus": COLOSSUS, "warden": WARDEN, "behemoth": BEHEMOTH}[kind]
	var rig := {"hull": _cut(design.hull, source, texture_size)}
	match kind:
		"titan", "colossus":
			for pair in ["front", "rear"]:
				rig[pair] = [_cut_leg(design[pair], source, texture_size, false),
					_cut_leg(design[pair], source, texture_size, true)]
		"warden":
			rig.plate = [_cut(design.plate, source, texture_size), _cut(design.plate, source, texture_size, true)]
		"behemoth":
			rig.bit = _cut(design.bit, source, texture_size)
			rig.drive = [_cut(design.drive, source, texture_size), _cut(design.drive, source, texture_size, true)]
	return rig


static func _cut_leg(design: Dictionary, source: Rect2, texture_size: Vector2, mirror: bool) -> Dictionary:
	var limb := {}
	for joint in ["hip", "knee", "ankle"]:
		var uv: Vector2 = design[joint]
		limb[joint] = Vector2(1.0 - uv.x, uv.y) if mirror else uv
	for segment in ["upper", "lower", "foot"]:
		limb[segment] = _cut(design[segment], source, texture_size, mirror)
	return limb


static func _cut(vertices: Array, source: Rect2, texture_size: Vector2, mirror := false) -> Dictionary:
	var points := PackedVector2Array()
	var uvs := PackedVector2Array()
	for i in range(0, vertices.size(), 2):
		var x: float = vertices[i]
		var point := Vector2(1.0 - x if mirror else x, vertices[i + 1])
		points.append(point)
		uvs.append((source.position + point * source.size) / texture_size)
	return {"points": points, "uvs": uvs, "triangles": Geometry2D.triangulate_polygon(points)}
