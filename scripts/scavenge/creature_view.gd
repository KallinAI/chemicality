extends Node3D
## A hostile's painted poses are driven by the sim's gait, wind-up, strike, and stagger.

const Sim = preload("res://scripts/scavenge/sim.gd")
const Terrain = preload("res://scripts/scavenge/terrain.gd")

const PAINT := {
	"crawler": preload("res://assets/art/scavenge/crawler-v1.png"),
	"skitter": preload("res://assets/art/scavenge/skitter-v1.png"),
	"brute": preload("res://assets/art/scavenge/brute-v1.png"),
	"titan": preload("res://assets/art/scavenge/titan-v1.png"),
}
# Visible body dimensions of the first cel, excluding the atlas gutters.
const REST_PIXELS := {"crawler": Vector2(182, 140), "skitter": Vector2(133, 183),
	"brute": Vector2(181, 162), "titan": Vector2(172, 174)}
const STRIDE_METERS := {"crawler": 0.90, "skitter": 0.56, "brute": 1.24, "titan": 1.65}
const GAIT := [1, 0, 2, 0]
const WINDUP := 3
const STRIKE := 4
const STAGGER := 5

var sprite: Sprite3D
var shadow: MeshInstance3D
var kind := ""
var at := Vector2.ZERO
var phase := 0.0
var distance_walked := 0.0
var last_pose_time := -1.0
var strike_until := 0.0
var base_width := 1.0
var foot_pivot := 0.0
var stride := 1.0
var color := Color.WHITE


func _init(enemy: Dictionary, accent: Color) -> void:
	kind = String(enemy["kind"])
	at = enemy["pos"]
	phase = int(enemy["id"]) * 1.91
	stride = STRIDE_METERS[kind]
	color = Color.WHITE.lerp(accent, 0.11)
	sprite = Sprite3D.new()
	sprite.texture = PAINT[kind]
	sprite.region_enabled = true
	sprite.billboard = BaseMaterial3D.BILLBOARD_FIXED_Y
	sprite.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR
	sprite.alpha_cut = SpriteBase3D.ALPHA_CUT_DISCARD
	sprite.alpha_scissor_threshold = 0.35
	var rest: Vector2 = REST_PIXELS[kind]
	sprite.pixel_size = Sim.hit_height(enemy) / rest.y
	base_width = clampf(Sim.hit_radius(enemy) * 2.28 / (sprite.pixel_size * rest.x), 0.76, 1.0)
	foot_pivot = (Terrain.BASELINE - Terrain.CELL_PIXELS * 0.5) * sprite.pixel_size
	sprite.modulate = color
	add_child(sprite)
	shadow = Terrain.ground_light(Vector2.ZERO, Sim.hit_radius(enemy) * 1.55, Color(0.02, 0.022, 0.037, 0.64), false)
	add_child(shadow)
	position = Vector3(at.x, 0, at.y)
	_pose(0, 1.0, 1.0, 0.0)


func strike(time: float) -> void:
	strike_until = time + (0.19 if kind == "titan" or kind == "brute" else 0.15)


func update_pose(enemy: Dictionary, time: float, camera_right: Vector2, body_windup: float) -> void:
	if time == last_pose_time:
		return
	last_pose_time = time
	var next: Vector2 = enemy["pos"]
	var move := next - at
	at = next
	position = Vector3(at.x, 0, at.y)
	sprite.modulate = color
	var frame := 0
	var breath := sin(time * (2.6 if kind == "crawler" else 3.3) + phase) * 0.024
	var lift := 0.0
	var width := 1.0 - breath * 0.45
	var height := 1.0 + breath
	var windup_left := float(enemy["windup"])
	if enemy["slamming"]:
		body_windup = float(enemy["slam"]["windup"])
	if enemy["charge_state"] == "aim":
		windup_left = float(enemy["charge_time"])
		body_windup = float(enemy["charge"]["windup"])

	if float(enemy["stagger"]) > 0.0:
		frame = STAGGER
		height = 0.92
		sprite.modulate = color.lerp(Color("#ffd8d0"), minf(0.75, float(enemy["flash"]) * 7.5))
	elif windup_left > 0.0:
		frame = WINDUP
		var tension := clampf(1.0 - windup_left / body_windup, 0.0, 1.0)
		height = 1.0 + tension * (0.10 if kind == "titan" else 0.06)
		if enemy["charge_state"] == "aim":
			height = 1.0 - 0.13 * tension
			width = 1.0 + 0.11 * tension
		sprite.modulate = color.lerp(Color("#ffcc9e"), tension * 0.55)
	elif enemy["charge_state"] == "run":
		frame = STRIKE
		width = 1.09
		height = 0.95
	elif time < strike_until:
		frame = STRIKE
	elif bool(enemy.get("spit_windup", false)):
		frame = WINDUP
	elif move.length_squared() > 0.00002:
		distance_walked += move.length()
		var cycle := fposmod(distance_walked / stride, 1.0)
		frame = GAIT[mini(3, int(cycle * GAIT.size()))]
		lift = absf(sin(cycle * TAU)) * (0.10 if kind == "skitter" else 0.035)
		if absf(move.dot(camera_right)) > 0.009:
			sprite.flip_h = move.dot(camera_right) > 0.0

	_pose(frame, width, height, lift)


func fall(progress: float) -> void:
	sprite.alpha_cut = SpriteBase3D.ALPHA_CUT_DISABLED
	sprite.modulate = Color(color.lerp(Color("#a3b8cc"), 0.45), 1.0 - progress)
	_pose(STAGGER, 1.0 + progress * 0.16, 1.0 - progress * progress * 0.82, 0.0)


func _pose(frame: int, width: float, height: float, lift: float) -> void:
	sprite.region_rect = Rect2(Vector2(frame % 3, frame / 3) * Terrain.CELL_PIXELS,
		Vector2.ONE * Terrain.CELL_PIXELS)
	sprite.scale = Vector3(base_width * width, height, 1.0)
	sprite.position.y = foot_pivot * height + lift
