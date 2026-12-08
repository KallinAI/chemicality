extends RefCounted
## Enemy poses are derived from distance along the route, so pausing, slowing and replaying
## the battle also pauses, slows and replays their gait.

const Icons = preload("res://scripts/icons.gd")
const CHASSIS = preload("res://assets/art/expedition/hostile-chassis-v1.png")
const TITAN = preload("res://assets/art/expedition/titan-overhead-v1.png")
const SKITTER = preload("res://assets/art/expedition/skitter-v2.png")
const BRUTE = preload("res://assets/art/expedition/brute-v2.png")
const MESH_GRID := Vector2i(6, 10)
const TEXTURES := {"brute": BRUTE, "skitter": SKITTER, "titan": TITAN}
const BODY_LENGTHS := {"warden": 20.0, "behemoth": 21.0, "colossus": 22.0}
# Tight source rectangles keep all seven chassis at comparable scale and preserve their pivots.
const REGIONS := {
	"crawler": Rect2(101, 97, 432, 400),
	"warden": Rect2(695, 56, 488, 490),
	"colossus": Rect2(16, 667, 596, 517),
	"behemoth": Rect2(753, 605, 378, 626),
	"titan": Rect2(98, 25, 1118, 1141),
}


static var mesh_uvs := _mesh_uvs()
static var mesh_indices := _mesh_indices()


static func heading(b, e) -> Vector2:
	# A short window blends across corners using this enemy's own lane.
	var near: Vector2 = b.pos_at(e.dist - 6.0, e.lane)
	var far: Vector2 = b.pos_at(e.dist + 6.0, e.lane)
	if near.is_equal_approx(far):
		far = e.pos
	return Vector2.DOWN if near.is_equal_approx(far) else near.direction_to(far)


static func draw(c: CanvasItem, b, e, hovered: bool) -> void:
	var texture: Texture2D = TEXTURES.get(e.kind, CHASSIS)
	var source: Rect2 = REGIONS.get(e.kind, Rect2(Vector2.ZERO, texture.get_size()))
	var direction := heading(b, e)
	var turn := direction.angle() - PI / 2.0
	var p: Vector2 = e.pos
	var r: float = e.radius
	var heavy: bool = e.boss or e.elite
	var length: float = BODY_LENGTHS.get(e.kind, maxf(14.0, r * 2.0))
	var footprint := source.size * (length / maxf(source.size.x, source.size.y))
	var body := Rect2(-footprint / 2.0, footprint)
	var distance: float = e.dist
	var phase_offset := float(e.uid % 13) * 0.47
	var tint := Color.WHITE.lerp(Color("#fff4de"), clampf(e.flash * 3.5, 0.0, 0.6))

	var drift := sin(distance * 0.27 + phase_offset) * 0.8 if e.kind == "skitter" else 0.0
	c.draw_set_transform(p + direction.orthogonal() * drift, turn)
	if e.kind == "brute":
		c.draw_texture_rect_region(texture, body, source, tint)
		_draw_treads(c, body, distance)
	else:
		_draw_rig(c, e.kind, texture, source, body, tint, distance, phase_offset)

	c.draw_set_transform(Vector2.ZERO)
	# Use a stable screen-space anchor so the readout stays clear of feet and armor as they turn.
	_draw_readouts(c, b.time, e, p - Vector2(0, footprint.length() / 2.0 + 3.0), length, heavy, hovered)


static func _mesh_uvs() -> PackedVector2Array:
	var uvs := PackedVector2Array()
	for y in MESH_GRID.y + 1:
		for x in MESH_GRID.x + 1:
			uvs.append(Vector2(x, y) / Vector2(MESH_GRID))
	return uvs


static func _mesh_indices() -> PackedInt32Array:
	var indices := PackedInt32Array()
	var row := MESH_GRID.x + 1
	for y in MESH_GRID.y:
		for x in MESH_GRID.x:
			var i := y * row + x
			indices.append_array(PackedInt32Array([i, i + 1, i + row, i + 1, i + row + 1, i + row]))
	return indices


static func _draw_rig(c: CanvasItem, kind: String, texture: Texture2D, source: Rect2, body: Rect2,
		tint: Color, distance: float, phase_offset: float) -> void:
	var vertices := PackedVector2Array()
	var uvs := PackedVector2Array()
	var colors := PackedColorArray([tint])
	var texture_size := texture.get_size()
	var step_length := 12.0
	match kind:
		"crawler": step_length = 10.0
		"skitter": step_length = 15.0
		"titan": step_length = 18.0
		"colossus": step_length = 19.0
		"warden": step_length = 19.0
		"behemoth": step_length = 10.0
	var angle := distance * TAU / step_length + phase_offset
	var stride := sin(angle)
	var lift := cos(angle)
	var has_drill := kind == "behemoth"
	if has_drill:
		colors.clear()
	for uv in mesh_uvs:
		vertices.append(body.position + _rig_position(kind, uv, stride, lift) * body.size)
		uvs.append((source.position + uv * source.size) / texture_size)
		if has_drill:
			# A narrow reflection rolls across the tapered bit while the chassis stays matte.
			var bit := smoothstep(0.57, 0.76, uv.y)
			var glint := 1.0 - smoothstep(0.0, 0.14, absf(uv.x - 0.5 - lift * 0.14))
			colors.append(tint.darkened(bit * (0.18 - glint * (0.13 + 0.05 * stride))))
	RenderingServer.canvas_item_add_triangle_array(c.get_canvas_item(), mesh_indices, vertices,
		colors, uvs, PackedInt32Array(), PackedFloat32Array(), texture.get_rid())


static func _rig_position(kind: String, uv: Vector2, stride: float, lift: float) -> Vector2:
	var side := signf(uv.x - 0.5)
	var hinge := smoothstep(0.15, 0.45, absf(uv.x - 0.5))
	match kind:
		"crawler":
			# The middle foot on one side swings with the opposite front and rear feet.
			var tripod := clampf(absf(uv.y - 0.55) * 7.4 - 1.0, -1.0, 1.0) * side
			return uv + Vector2(-side * maxf(lift * tripod, 0.0) * 0.10,
				stride * tripod * 0.10) * hinge
		"skitter":
			var foot := hinge * smoothstep(0.30, 0.8, uv.y)
			return uv + Vector2(-side * (0.025 + maxf(lift * side, 0.0) * 0.13),
				stride * side * 0.22) * foot
		"titan":
			# Diagonal footfalls. The feet travel farther than their articulated knees.
			var diagonal := side * lerpf(-0.7, 1.0, smoothstep(0.12, 0.88, uv.y))
			return uv + Vector2(-side * maxf(lift * diagonal, 0.0) * 0.12,
				stride * diagonal * 0.21) * hinge
		"colossus":
			# The rear pair follows a quarter-cycle behind the front legs.
			var front := smoothstep(0.30, 0.90, uv.y)
			var reach := side * lerpf(lift, stride, front) * lerpf(0.12, 0.24, front)
			var tuck := maxf(side * lerpf(-stride, lift, front), 0.0)
			return uv + Vector2(-side * tuck * 0.13, reach) * hinge
		"warden":
			# The outer plates open briefly, then lock into the forward wedge.
			var brace := smoothstep(0.15, 0.85, lift)
			var pivot := Vector2(0.5 + side * 0.26, 0.24)
			var plate := smoothstep(0.13, 0.36, absf(uv.x - 0.5))
			var swing := (uv - pivot).rotated(-side * brace * 0.24)
			return uv.lerp(pivot + swing + Vector2(0, brace * 0.025), plate)
		"behemoth":
			var bit := smoothstep(0.55, 1.0, uv.y)
			var rear_drive := (1.0 - smoothstep(0.12, 0.45, uv.y)) * hinge
			return uv + Vector2(0, bit * (stride + 0.3) * 0.10 + rear_drive * side * lift * 0.07)
	return uv


static func _draw_treads(c: CanvasItem, body: Rect2, distance: float) -> void:
	var tread := Color("#252832")
	tread.a = 0.65
	for side in [-1.0, 1.0]:
		var x: float = body.size.x * 0.37 * side
		for i in 6:
			var y := body.size.y * (fposmod(i + distance * -0.43, 6.0) / 6.0 - 0.5) * 0.69
			c.draw_line(Vector2(x - body.size.x * 0.072, y), Vector2(x + body.size.x * 0.072, y), tread, 0.75, true)


static func _draw_readouts(c: CanvasItem, time: float, e, anchor: Vector2, length: float, heavy: bool, hovered: bool) -> void:
	var width := maxf(17.0, length * 0.85) if heavy else 13.0
	var origin := anchor - Vector2(width / 2.0, 0)
	var show_health: bool = e.hp < e.max_hp or heavy or hovered or e.shield > 0.0
	var element_pos := origin - Vector2(5, 0) if show_health else anchor - Vector2(2, 0)
	var element := Rect2(element_pos, Vector2(4, 2))
	c.draw_rect(element.grow(0.75), Color("#0d141b"))
	c.draw_rect(element, Game.type_color(e.etype))
	if show_health:
		var life := clampf(e.hp / e.max_hp, 0.0, 1.0)
		var bar := Rect2(origin, Vector2(width, 2.0))
		c.draw_rect(bar.grow(0.75), Color("#0d141b"))
		c.draw_rect(Rect2(origin, Vector2(width * life, 2.0)), Color("#ef7566").lerp(Color("#9fd4a7"), life))
		if e.shield > 0.0:
			var shield_origin := origin - Vector2(0, 2.5)
			c.draw_rect(Rect2(shield_origin, Vector2(width, 1.5)), Color("#182f40"))
			c.draw_rect(Rect2(shield_origin, Vector2(width * e.shield / e.max_shield, 1.5)), Color("#83d9ff"))
	if heavy:
		var mark := Icons.tex("skull" if e.boss else "crown")
		c.draw_texture(mark, element_pos - Vector2(9, 3), Color("#ff9a80") if e.boss else Color("#ffd166"))

	# Keep status icons beside the chip when the health bar is hidden.
	var pip := anchor + Vector2(width / 2.0 + 3.0 if show_health else 5.0, 1.0)
	if e.armor > 0.0:
		var shield := PackedVector2Array([pip + Vector2(-1.5, -1.4), pip + Vector2(1.5, -1.4),
			pip + Vector2(1, 0.6), pip + Vector2(0, 1.5), pip + Vector2(-1, 0.6)])
		c.draw_colored_polygon(shield, Color("#d7e2ea"))
		pip.x += 4
	if e.regen > 0.0:
		c.draw_line(pip - Vector2(1.5, 0), pip + Vector2(1.5, 0), Color("#7bd88f"))
		c.draw_line(pip - Vector2(0, 1.5), pip + Vector2(0, 1.5), Color("#7bd88f"))
		pip.x += 4
	if not e.dots.is_empty():
		c.draw_circle(pip, 1.3, Color("#8fdc5a"))
		pip.x += 4
	if not e.tracer.is_empty():
		c.draw_arc(pip, 1.8, 0, TAU, 10, Color("#f6ffa6"), 1.0, true)
		pip.x += 5
	if e.stun_time > 0.0 or e.slow_time > 0.0:
		var status_color := Color("#ffefa1") if e.stun_time > 0.0 else Color("#94dcff")
		c.draw_arc(pip, 1.6, time * 5.0, time * 5.0 + PI * 1.5, 8, status_color, 1.2, true)
		pip.x += 5
	for cls in e.residue:
		c.draw_circle(pip, 1.5, Game.type_color(String(cls)).lightened(0.2))
		pip.x += 4
