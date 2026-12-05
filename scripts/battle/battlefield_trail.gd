extends Control
## One translucent surface across all lanes, based on distance to the nearest enemy route.

const Visuals = preload("res://scripts/visuals.gd")
const Battle = preload("res://scripts/battle/battle.gd")

# Keep the feathered edge inside half a board tile so adjacent tracks remain distinct.
const EDGE := Battle.TILE * 0.45
const LAMP_SPACING := EDGE - 1.0
const STONE_REPEAT := 96

var battle: Battle
var accent: Color
var stone: Texture2D
var surface: ImageTexture
var entrances: Array[Dictionary] = []


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	var variant: String = Visuals.ORDER[Visuals.slot(battle.region_type)]
	accent = Game.type_color(variant).lerp(Color("#a89578"), 0.65)
	stone = Visuals.texture("expedition/trail-%s-v1.png" % variant)
	surface = _build_surface()
	_build_entrances()


func _draw() -> void:
	Visuals.biome(self, Rect2(Vector2.ZERO, size), battle.region_type, Color("#aabac1"))
	for i in 14:
		draw_rect(Rect2(0, i * 25.0, size.x, 25), Color(0.012, 0.021, 0.04, 0.054 + float(i) * 0.009))
	draw_texture(surface, Vector2.ZERO)
	for gate in entrances:
		var p: Vector2 = gate["pos"]
		var normal: Vector2 = gate["normal"]
		draw_line(p - normal * LAMP_SPACING, p + normal * LAMP_SPACING, Color(accent, 0.44), 1.0, true)
		for side in [-1.0, 1.0]:
			var at := p + normal * float(side) * LAMP_SPACING
			draw_circle(at, 2.8, Color("#151e25"), true, -1, true)
			draw_circle(at, 1.9, Color(accent, 0.6), true, -1, true)


func _build_surface() -> ImageTexture:
	var dimensions := Vector2i(size)
	var distances := PackedFloat32Array()
	distances.resize(dimensions.x * dimensions.y)
	distances.fill(EDGE * EDGE)
	var bounds := Rect2(Vector2.ZERO, size)
	for lane in battle.lanes:
		var points: PackedVector2Array = lane["pts"]
		for i in range(1, points.size()):
			var a := points[i - 1]
			var b := points[i]
			var area := Rect2(a.min(b), (b - a).abs()).grow(EDGE).intersection(bounds)
			for y in range(floori(area.position.y), ceili(area.end.y)):
				for x in range(floori(area.position.x), ceili(area.end.x)):
					var p := Vector2(x + 0.5, y + 0.5)
					var nearest := Geometry2D.get_closest_point_to_segment(p, a, b)
					var index := y * dimensions.x + x
					distances[index] = minf(distances[index], p.distance_squared_to(nearest))

	var texture := stone.get_image()
	texture.resize(STONE_REPEAT, STONE_REPEAT, Image.INTERPOLATE_BILINEAR)
	var image := Image.create_empty(dimensions.x, dimensions.y, false, Image.FORMAT_RGBA8)
	for y in dimensions.y:
		var tex_y := _mirrored_coord(y)
		for x in dimensions.x:
			var distance_sq := distances[y * dimensions.x + x]
			if distance_sq >= EDGE * EDGE:
				continue
			var distance := sqrt(distance_sq)
			var shoulder := smoothstep(4.5, 7.5, distance)
			var rock := texture.get_pixel(_mirrored_coord(x), tex_y)
			var col := rock.lerp(accent, 0.21).lerp(accent.darkened(0.57), shoulder * 0.50)
			col.a = (1.0 - smoothstep(6.0, EDGE, distance)) * 0.69
			image.set_pixel(x, y, col)
	return ImageTexture.create_from_image(image)


static func _mirrored_coord(value: int) -> int:
	return mini(value % (STONE_REPEAT * 2), STONE_REPEAT * 2 - 1 - value % (STONE_REPEAT * 2))


func _build_entrances() -> void:
	var viewport := Rect2(14, 13, size.x - 28, size.y - 42)
	for lane in battle.lanes.size():
		for distance in range(0, floori(battle.lane_len(lane)) - 20, 2):
			var p := battle.pos_at(distance, lane)
			if not viewport.has_point(p):
				continue
			var normal := p.direction_to(battle.pos_at(distance + 5, lane)).orthogonal()
			entrances.append({"pos": p, "normal": normal, "lane": lane})
			break


func draw_entrance_lights(canvas: CanvasItem, time: float) -> void:
	if battle.over:
		return
	var active := PackedByteArray()
	active.resize(battle.lanes.size())
	if battle.wave_idx < battle.waves.size():
		for group in battle.waves[battle.wave_idx]["groups"]:
			active[int(group.get("lane", 0))] = 1
	for wait in battle.pending:
		active[int(wait["lane"])] = 2
	for enemy in battle.enemies:
		if enemy.alive:
			active[enemy.lane] = 2
	for gate in entrances:
		var lane: int = gate["lane"]
		var armed := active[lane] == 2
		var col := Color("#ffc079") if armed else Color("#92c8c5")
		var pulse := 0.5 + 0.5 * sin(time * (9.0 if armed else 3.0))
		var p: Vector2 = gate["pos"]
		var normal: Vector2 = gate["normal"]
		var opacity := 0.19 + pulse * (0.81 if armed else 0.36) if active[lane] > 0 else 0.12
		for side in [-1.0, 1.0]:
			var lamp := p + normal * float(side) * LAMP_SPACING
			canvas.draw_circle(lamp, 1.5, Color(col, opacity), true, -1, true)
			canvas.draw_circle(lamp, 3.3, Color(col, 0.18 * opacity), true, -1, true)
