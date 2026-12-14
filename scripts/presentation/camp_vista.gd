extends Control
## Animated camp at the foot of the ridge. Coordinates are in the 640 × 360 survey viewport.

const Art = preload("res://scripts/art.gd")
const Evolution = preload("res://scripts/evolution.gd")
const CoreArt = preload("res://scripts/presentation/core_art.gd")
const SignalLight = preload("res://scripts/presentation/ridge_signal.gd")
const VALLEY = preload("res://assets/art/expedition/camp-valley.webp")
const SHIP = preload("res://assets/art/expedition/survey-ship-v1.png")
const REACTOR = preload("res://assets/art/expedition/reactor-v1.png")
const SHELTER = preload("res://assets/art/expedition/ridge-shelter.webp")
const ROCK = preload("res://assets/art/scavenge/field/alluvial-floor.jpg")
const SPORES = preload("res://assets/art/scavenge/mineral-growth-1-v1.png")
const FANS = preload("res://assets/art/scavenge/mineral-growth-2-v1.png")
const SALVAGE = preload("res://assets/art/scavenge/survey-equipment-v1.png")
const DISH := Rect2(275, 10, 61, 73)
const SIGNAL_START := 1.15
const RIDGE := Vector2(326, 157)
const WRECK := Rect2(17, 76, 237, 159)
const GENERATOR := Rect2(539, 151, 78, 85)
const FIRE := Vector2(309, 268)
const AMBER := Color("#ff912d")
const ICE := Color("#8cf4ff")
const RESTS := [Vector2(242,280), Vector2(380,274), Vector2(181,261),
	Vector2(444,292), Vector2(115,286), Vector2(516,266), Vector2(567,291),
	Vector2(302,224), Vector2(78,244)]

var age := 0.0
var settled := false
var waiting := false
var signaling := false
var first_turn := false
var cores: Array[String] = []
var recovered: Array[Dictionary] = []
var crew: Array[Dictionary] = []
var greeted := -1
var greeting_at := 0.0
var glow := GradientTexture2D.new()
var grit := PackedVector2Array()
var ground := PackedVector2Array()
var uvs := PackedVector2Array()
var shades := PackedColorArray()
var sky_lights := PackedVector2Array()


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	var rng := RandomNumberGenerator.new()
	rng.seed = 896
	glow.fill = GradientTexture2D.FILL_RADIAL
	glow.fill_from = Vector2(0.5, 0.5)
	glow.fill_to = Vector2(1, 0.5)
	glow.width = 128
	glow.height = 128
	glow.gradient = Gradient.new()
	glow.gradient.offsets = PackedFloat32Array([0.0, 0.18, 0.48, 0.77, 1.0])
	glow.gradient.colors = PackedColorArray([Color.WHITE, Color(1, 1, 1, 0.74), Color(1, 1, 1, 0.27), Color(1, 1, 1, 0.06), Color(1, 1, 1, 0.0)])
	for i in 112:
		grit.append(Vector2(rng.randf_range(0, 640), rng.randf_range(226, 316)))
	for i in 64:
		sky_lights.append(Vector2(rng.randf_range(0, 640), rng.randf_range(0, 108)))
	# A rough lip breaks up the seam where the nearby ledge meets the valley painting.
	for x in range(0, 641, 8):
		var y := 214 + 15 * sin(x * 0.009) + rng.randf_range(-2.0, 2.0)
		ground.append(Vector2(x, y))
		uvs.append(Vector2(x / 640.0, (y - 198) / 225.0))
		shades.append(Color("#7590af"))
	for x in [640.0, 0.0]:
		ground.append(Vector2(x, 360))
		uvs.append(Vector2(x / 640.0, 1.0))
		shades.append(Color("#1d2335"))


func arrange(rescued: bool, has_mission: bool, first: bool, exhibits: Array[Dictionary], kit: Array[Dictionary]) -> void:
	settled = rescued
	waiting = has_mission
	first_turn = first
	recovered = kit
	age = 0.0
	greeted = -1
	cores.clear()
	for exhibit in exhibits:
		if exhibit.core:
			cores.append(exhibit.type)
	signaling = not cores.is_empty() or Game.ridge_waiting(Game.ridge_region())
	crew.clear()
	var squad := Game.bench_machines()
	var partner := Game.machine_by_id(int(Game.save.get("field_companion", -1)))
	if not partner.is_empty() and not squad.has(partner):
		squad.append(partner)
	for i in mini(RESTS.size(), squad.size()):
		var m: Dictionary = squad[i]
		var model := Game.model(m.model)
		var look := Evolution.appearance(model, m.level)
		var height := 2.85 if RESTS[i].y > 270 else (2.35 if RESTS[i].y > 245 else 1.85)
		var fit := maxf(1.0, float(look.get("size", 1.0)))
		crew.append({"m":m, "model":model, "zoom":height / fit, "air":model.get("animation", {}).get("airborne", false)})
	queue_redraw()


func companion_at(at: Vector2) -> int:
	for i in crew.size():
		if at.distance_to(RESTS[i] - Vector2(0,25)) < 27:
			return i
	return -1


func greet(i: int) -> void:
	greeted = i
	greeting_at = age


func _draw() -> void:
	var drift := Vector2(2.5 * sin(age * 0.6), 1.4 * cos(age * 0.74))
	draw_texture_rect(VALLEY, Rect2(Vector2(-4, -9) + drift, Vector2(648, 281)), false, Color("#b7d2ee"))
	_sky()
	draw_polygon(ground, shades, uvs, ROCK)
	for i in grit.size():
		var p := grit[i]
		var line := Vector2(1.6 + 0.95 * (i % 5), -0.5 - 0.25 * (i % 2))
		draw_line(p, p + line, Color("#10131da0"), 2.2, true)
		draw_line(p - Vector2(0, 1), p + line, Color("#acadbf85"), 0.8, true)
	_fringe()
	_wreck()
	_station()
	_fire()
	_companions()
	_foreground()
	_fade(302, 342, Color("#06121e"), 0.98)
	draw_rect(Rect2(0, 342, 640, 18), Color("#06121efa"))
	_fade(0, 48, Color("#04101b"), 0.78, true)


func _fade(top: float, bottom: float, color: Color, strength: float, invert := false) -> void:
	var a := Color(color, strength if invert else 0.0)
	var b := Color(color, 0.0 if invert else strength)
	draw_polygon(PackedVector2Array([Vector2(0, top), Vector2(640, top), Vector2(640, bottom), Vector2(0, bottom)]),
		PackedColorArray([a, a, b, b]))


func _sky() -> void:
	for i in sky_lights.size():
		var glow := 0.38 + 0.32 * sin(i * 6.7 + age * 1.45)
		draw_circle(sky_lights[i], 0.25 + i % 3 * 0.15, Color(ICE, glow), true, -1, true)
	var pass_time := fposmod(age + 0.75, 13.0)
	if pass_time < 2.0:
		var head := Vector2(402, 12) + Vector2(-98, 39) * pass_time
		var brightness := sin(pass_time * PI / 2)
		draw_polyline_colors(PackedVector2Array([head, head + Vector2(38, -15)]),
			PackedColorArray([Color(ICE, brightness), Color(ICE, 0)]), 1.1, true)
		_glint(head, 6, ICE, brightness * 0.5)
	# The distant flock banks as a group, with staggered wing beats.
	for i in 5:
		var body := Vector2(fposmod(315 + age * 11 - 8 * i, 690) - 20, 121 + 5 * sin(age * 0.52 + i) - i * 1.8)
		var tip := Vector2(3.8, 2.1 * sin(age * 5.4 + i))
		draw_polyline(PackedVector2Array([body - Vector2(tip.x, -tip.y), body, body + tip]), Color("#0a1d29"), 0.85, true)


func _asset(sheet: Texture2D, cell: int, foot: Vector2, side: float, tint := Color.WHITE, bend := 0.0) -> void:
	var src := Rect2(Vector2(cell % 2, floori(cell / 2.0)) * sheet.get_size() / 2, sheet.get_size() / 2)
	draw_set_transform(foot, bend)
	draw_texture_rect_region(sheet, Rect2(-side / 2, -side, side, side), src.grow(-1), tint)
	draw_set_transform(Vector2.ZERO)


func _fringe() -> void:
	var sway := sin(age * 1.3)
	_asset(FANS, 0, Vector2(5, 227), 99, Color("#95b5c1"), sway * 0.03)
	_asset(SPORES, 2, Vector2(234, 230), 47, Color("#95adbf"))
	_asset(FANS, 1, Vector2(367, 226), 41, Color("#7d9a9e"), sway * 0.045)
	_asset(SPORES, 1, Vector2(621, 218), 98, Color("#bfac9b"), -sway * 0.025)
	_asset(FANS, 0, Vector2(519, 212), 76, Color("#74919e"))
	_asset(FANS, 2, Vector2(634, 232), 63, Color("#a899aa"), sway * 0.03)


func _foreground() -> void:
	var sway := sin(age * 1.6)
	_asset(SPORES, 2, Vector2(59, 326), 90, Color("#93acbe"))
	_asset(FANS, 2, Vector2(0, 335), 130, Color("#8fa1ac"), sway * 0.045)
	_asset(FANS, 0, Vector2(89, 354), 71, Color("#678196"))
	_asset(FANS, 1, Vector2(619, 332), 103, Color("#758e95"), sway * 0.035)
	_asset(SPORES, 1, Vector2(647, 319), 100, Color("#f3bc8c"))
	for i in 23:
		var rise := fposmod(age * 0.15 + i * 0.41, 1.0)
		var at := Vector2(320 + (294 - i % 4 * 18) * (-1 if i % 2 else 1), 304 - rise * 115)
		at.x += 9 * sin(i * 74 + age * 1.7)
		draw_circle(at, 0.65 + (i % 4) * 0.23, Color(ICE, sin(PI * rise) * 0.8), true, -1, true)


func _wreck() -> void:
	var turn := smoothstep(0.16, 1.09, age) if first_turn else float(signaling)
	var t := age - SIGNAL_START
	_shadow(Vector2(129, 222), Vector2(122, 18))
	var lamp := draw_ship(self, WRECK, turn)
	if signaling and t >= 0:
		_glint(lamp, 16.0, SignalLight.HOME, SignalLight.flashes(t))
		if not settled and t >= SignalLight.REPLY_DELAY:
			_glint(RIDGE, 18.0, SignalLight.LAMP, SignalLight.flashes(t, true))
	if waiting:
		var phase := fposmod(age * 0.7, 1.0)
		draw_arc(RIDGE, 7 + phase * 8, 0, TAU, 36, Color(SignalLight.LAMP, 1.0 - phase), 1.2, true)
		draw_arc(RIDGE, 5.5, 0, TAU, 24, SignalLight.LAMP, 1.5, true)
		draw_circle(RIDGE, 2.0, Color.WHITE, true, -1, true)
	if cores.is_empty():
		for i in 13:
			var u := fposmod(i / 13.0 + age * 0.33, 1.0)
			var p := Vector2(184, 123) + Vector2(19 * u + sin(i * 2.3 + age) * 3, -57 * u)
			_glow(p, 8 + 13 * u, Color("#65606a"), 0.35 * (1.0 - u))
		_glint(Vector2(179, 126), 17, AMBER, 0.34 + 0.25 * sin(9 * age))
	else:
		_glint(Vector2(76, 176), 22, ICE, 0.37 + 0.12 * sin(age * 3))
		for i in cores.size():
			var at := Vector2(84 + 8.9 * i, 195 - 3.4 * i)
			draw_line(at, at + Vector2(3, -1.5), Game.type_color(cores[i]).lightened(0.4), 2.2, true)
	if cores.size() >= 4:
		_glint(Vector2(207, 135), 32, ICE, 0.44 + 0.14 * sin(3 * age))
	if cores.size() == Game.type_order.size():
		_glint(Vector2(241, 196), 16, SignalLight.HOME, 0.65)
		_glint(Vector2(54, 102), 16, SignalLight.HOME, 0.65)

func kit_position(i: int) -> Vector2:
	if i == 0:
		return Vector2(414, 230)
	return Vector2(432 + 12 * ((i - 1) % 8), 232 - 12 * floori((i - 1) / 8.0))


func socket(i: int) -> Vector2:
	return Vector2(578, 191) + Vector2.from_angle(PI * (0.88 + i * 1.24 / 7.0)) * 42


func _station() -> void:
	if settled:
		_shadow(Vector2(452, 224), Vector2(83, 11))
		_glow(Vector2(448, 195), 69, AMBER, 0.58)
		draw_texture_rect(SHELTER, Rect2(365, 125, 174, 111), false, Color("#f4dbc4"))
		_glint(Vector2(442, 178), 21.0, Color("#ffd582"), 0.55 + 0.12 * sin(age * 4))
		# A display on Mara's wrist throws a cool light up into her visor.
		var flash := smoothstep(0.25, 0.75, sin(age * 1.5))
		_glint(Vector2(468, 189), 12, ICE, 0.64 * flash)
	else:
		_shadow(Vector2(453, 227), Vector2(49, 8))
		_asset(SALVAGE, 2, Vector2(455, 230), 49, Color("#b5bbc2"))
		_asset(SALVAGE, 3, Vector2(482, 234), 29, Color("#afbac5"))
	_asset(SALVAGE, 1, Vector2(404, 228), 56, Color("#abbfc7"))
	_glint(Vector2(404, 207), 19, ICE, 0.32 + 0.12 * sin(age * 2.2))
	if not recovered.is_empty():
		_asset(SALVAGE, 3, kit_position(0), 25)
		if recovered.size() > 1:
			var width := mini(8, recovered.size() - 1) * 12 + 4
			var height := 13 if recovered.size() < 10 else 25
			_shadow(Vector2(424 + width / 2.0, 236), Vector2(width / 2.0 + 8, 5))
			for i in ceili((recovered.size() - 1) / 8.0):
				for j in ceili((width - 4) / 24.0):
					_asset(SALVAGE, 2, Vector2(438 + j * 24, 236 - 11 * i), 29, Color("#987f70"))
			draw_rect(Rect2(425, 233 - height, width, height), Color("#111e20b0"))
			for i in range(1, recovered.size()):
				draw_set_transform(kit_position(i), 0, Vector2(0.66, 0.66))
				_draw_keepsake(Vector2.ZERO, recovered[i].chapter)
				draw_set_transform(Vector2.ZERO)
	_shadow(Vector2(578, 232), Vector2(47, 9))
	if not cores.is_empty():
		var line := PackedVector2Array([Vector2(119, 202), Vector2(159, 223), Vector2(265, 237),
			Vector2(368, 230), Vector2(498, 242), Vector2(566, 231)])
		draw_polyline(line, Color("#221d20"), 4.3, true)
		draw_polyline(line, Color("#78533b"), 1.7, true)
		draw_polyline(line, Color("#bc8a62"), 0.55, true)
		for i in range(1, line.size() - 1):
			_glint(line[i], 6, AMBER, 0.39 + 0.2 * sin(age * 2.2 + i))
		if cores.size() >= 4:
			_lanterns()
	draw_texture_rect(REACTOR, GENERATOR, false, Color("#b6b5ad") if cores.is_empty() else Color("#dfd1bd"))
	if not cores.is_empty():
		var chamber := GENERATOR.position + GENERATOR.size * Vector2(0.505, 0.432)
		var cls := String(cores.back())
		_glow(chamber, 34, Game.type_color(cls), 0.66 + 0.11 * sin(age * 2.0))
		CoreArt.crystal(self, cls, chamber, 24)
		for i in cores.size():
			var at := socket(i)
			_glow(at, 11, Game.type_color(cores[i]), 0.41)
			CoreArt.socket(self, cores[i], at, 6.2, true)


func _lanterns() -> void:
	var last := Vector2(173, 113)
	for i in range(1, 15):
		var t := float(i) / 14.0
		var at := Vector2(173 + 283 * t, 113 + 25 * t + (14 + sin(age * 1.2)) * sin(PI * t))
		draw_line(last, at, Color("#100f15"), 1.15, true)
		if i % 2:
			draw_line(at, at + Vector2(0, 4), Color("#4d4132"), 1.8, true)
			_glint(at + Vector2(0, 5), 11, Color("#ffc663"), 0.65 + 0.12 * sin(1.7 * age + i))
		last = at


func _fire() -> void:
	var pulse := 0.54 + 0.08 * sin(9 * age) + 0.06 * sin(14.5 * age)
	draw_set_transform(FIRE, 0.0, Vector2(1.0, 0.43))
	_glow(Vector2.ZERO, 168, AMBER, pulse * 1.25)
	draw_set_transform(Vector2.ZERO)
	_shadow(FIRE, Vector2(29, 6.7))
	for i in 11:
		var stone := FIRE + Vector2.from_angle(i * TAU / 11.0) * Vector2(21, 6)
		draw_line(stone, stone + Vector2(4, -1.5), Color("#30262b"), 8.5, true)
		draw_line(stone - Vector2(2, 1), stone + Vector2(4, -2.7), Color("#654538"), 5.2, true)
		draw_line(stone - Vector2(1, 2), stone + Vector2(3, -4), Color("#b77a4c"), 1.7, true)
	_glow(FIRE - Vector2(0, 14), 69, AMBER, pulse)
	# Overlapping hot filaments rise from a bed of coals. Faster tips drift with the wind.
	for layer in 3:
		var color: Color = [Color("#ff4a08cc"), Color("#ffb113ea"), Color("#fff3b4f7")][layer]
		for i in 7:
			var offset := (i - 3) * (4.0 - 0.35 * layer)
			var base := FIRE + Vector2(offset, -3 + layer)
			var wave := age * (6 + i % 3) + i * 3.09
			var height := (31 - absf(offset) * 1.35) * (1 - layer * 0.26) * (0.88 + 0.24 * sin(wave))
			var radius := 4.2 - 0.43 * layer
			var shape := PackedVector2Array()
			for j in 13:
				var step := (j if j <= 6 else 12 - j) / 6.0
				var curl := (3.2 * sin(wave * 0.7 - step * 6.5) + 3) * step
				var edge := radius * (1 - step) * (1 if j > 6 else -1)
				shape.append(base + Vector2(curl + edge, -height * step))
			draw_colored_polygon(shape, color)
	_glow(FIRE - Vector2(0, 10), 23, Color("#ffdc72"), 0.7)
	for i in 3:
		var end := FIRE + Vector2(-9 + i * 10, 3 + i % 2)
		var start := end + Vector2(-7, -3)
		draw_line(start, end, Color("#39232a"), 5.5, true)
		draw_line(start - Vector2(0, 2), end - Vector2(0, 2), Color("#ee6216"), 1.7, true)
		_glow(end, 5, AMBER, 0.8)
	for i in 16:
		var u := fposmod(age * (0.55 + i % 4 * 0.11) + i * 0.129, 1.0)
		var ember := FIRE + Vector2(12 * sin(i * 6.67 + age * 2) + 6 * u, -15 - u * 51)
		draw_line(ember, ember - Vector2(0.5, 2.3), Color("#ffda80", 1.0 - u), 1.2, true)


func _companions() -> void:
	for i in crew.size():
		var pet := crew[i]
		var clock := age + i * 2.7
		var u := fposmod(clock * 0.14, 1.0)
		var hop := sin(PI * minf(u * 11, 1.0)) * (5 + i % 3)
		var at: Vector2 = RESTS[i] + Vector2(4 * sin(clock * 1.45) if pet.air else 0.0, 0)
		var aim := Vector2(signf(FIRE.x - at.x), -0.1)
		var greet_time := age - greeting_at if i == greeted else 10.0
		var lift := 2.0 * sin(clock * 2.6) if pet.air else hop
		if greet_time < 0.9:
			lift += 9.0 * sin(greet_time / 0.9 * PI)
		_shadow(at, Vector2(25, 6))
		at.y -= 6 * pet.zoom + lift
		var attentive := 0.51 if u > 0.87 or greet_time < 0.55 else 0.0
		Art.creature(self, at, pet.model, pet.zoom, aim, clock, 0.0, 1.0, pet.m.level, attentive)


func _draw_keepsake(at: Vector2, chapter: int) -> void:
	var metal := Color("#b0b9ae")
	var brass := Color("#ddb476")
	var ink := Color("#273a41")
	match chapter:
		2, 3, 8, 10, 14: # Reels and flight documents
			draw_rect(Rect2(at - Vector2(7,8), Vector2(14,8)), brass if chapter in [3,10,14] else metal)
			if chapter in [2,8]:
				for x in [-3, 3]:
					draw_circle(at + Vector2(x,-4), 2, ink)
			else:
				draw_line(at + Vector2(-4,-5), at + Vector2(4,-5), ink)
				draw_line(at + Vector2(-4,-3), at + Vector2(1,-3), ink)
		5, 7, 9, 11, 13, 15: # Cells, plugs and valves
			draw_rect(Rect2(at - Vector2(4,9), Vector2(8,9)), metal)
			draw_rect(Rect2(at - Vector2(3,11), Vector2(6,3)), brass)
			draw_rect(Rect2(at - Vector2(2,7), Vector2(4,4)), Color("#64aea6"))
		_:
			draw_rect(Rect2(at - Vector2(6,8), Vector2(12,8)), Color("#a28765"))
			draw_rect(Rect2(at - Vector2(3,10), Vector2(6,3)), ink, false)
			draw_line(at + Vector2(-5,-4), at + Vector2(5,-4), brass)


func _glow(center: Vector2, radius: float, color: Color, strength: float) -> void:
	draw_texture_rect(glow, Rect2(center - Vector2.ONE * radius, Vector2.ONE * radius * 2.0), false, Color(color, strength))


func _shadow(at: Vector2, extent: Vector2) -> void:
	draw_set_transform(at, 0.0, extent)
	_glow(Vector2.ZERO, 1.4, Color("#0b0c13"), 0.87)
	draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)


func _glint(at: Vector2, radius: float, color: Color, strength: float) -> void:
	_glow(at, radius, color, 0.11 + strength * 1.0)
	draw_circle(at, 0.65 + strength * 1.3, color.lerp(Color.WHITE, strength * 0.85), true, -1, true)
	if strength > 0.0:
		draw_line(at - Vector2.RIGHT * radius * 0.7, at + Vector2.RIGHT * radius * 0.7, Color(color, strength * 0.58), 0.8, true)


## The dish is isolated above the fuselage in the painted ship sprite. Foreshorten
## its face about the mounting foot while the hull and antenna stay still.
static func draw_ship(canvas: CanvasItem, rect: Rect2, turn: float) -> Vector2:
	var image_size := SHIP.get_size()
	var scale_factor := rect.size / image_size
	var metal := Color("#d5c9b8")
	if turn <= 0.0:
		canvas.draw_texture_rect(SHIP, rect, false, metal)
	else:
		for slice: Rect2 in [Rect2(0, 0, DISH.position.x, image_size.y),
				Rect2(DISH.end.x, 0, image_size.x - DISH.end.x, image_size.y),
				Rect2(DISH.position.x, 0, DISH.size.x, DISH.position.y),
				Rect2(DISH.position.x, DISH.end.y, DISH.size.x, image_size.y - DISH.end.y)]:
			canvas.draw_texture_rect_region(SHIP, Rect2(rect.position + slice.position * scale_factor, slice.size * scale_factor), slice, metal)
		var face := Rect2(DISH.position + Vector2(21.0, 3.0) * turn, DISH.size * Vector2(1.0 - 0.63 * turn, 1.0 - 0.04 * turn))
		canvas.draw_texture_rect_region(SHIP, Rect2(rect.position + face.position * scale_factor, face.size * scale_factor), DISH, metal)
	return rect.position + (Vector2(297, 48) + Vector2(18, 1) * turn) * scale_factor
