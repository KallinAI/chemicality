extends Node3D
## A hot, tumbling slug with a tapered ion trail. Local -Z follows the flight direction.

const Level = preload("res://scripts/scavenge/level.gd")
const FLIGHT_HEIGHT := 0.75
const CRAWLER_CHARGE := Color("#6bff9a")
const ATTACK_COLORS := {
	"crawler": CRAWLER_CHARGE, "skitter": Color("#83e8ff"),
	"brute": Color("#ffb05c"), "titan": Color("#ffd181"),
}
const SLUG := [
	Vector3(-0.16, 0.025, 0.020), Vector3(-0.11, 0.092, 0.084),
	Vector3(-0.025, 0.121, 0.105), Vector3(0.075, 0.102, 0.094),
	Vector3(0.18, 0.068, 0.061), Vector3(0.32, 0.025, 0.036), Vector3(0.44, 0.0, 0.0),
]

static var _slug_mesh: ArrayMesh
static var _wake_mesh: ArrayMesh
static var _slug_materials: Dictionary[Color, StandardMaterial3D] = {}
static var _wake_materials: Dictionary[Color, StandardMaterial3D] = {}

var _body: MeshInstance3D
var _wake: MeshInstance3D
var _phase: float
var level: Level


static func color_for(projectile: Dictionary) -> Color:
	return ATTACK_COLORS.get(projectile.get("kind", ""), CRAWLER_CHARGE)


static func point(projectile: Dictionary, ground: Level = null) -> Vector3:
	var at: Vector2 = projectile["pos"]
	var launch: Vector2 = projectile.get("launch", at)
	var height := lerpf(float(projectile.get("launch_height", FLIGHT_HEIGHT)), FLIGHT_HEIGHT,
		smoothstep(0.0, 1.3, launch.distance_to(at)))
	return ground.on_floor(at,height) if ground != null else Vector3(at.x,height,at.y)


func _init(projectile: Dictionary, ground: Level = null) -> void:
	level = ground
	var velocity: Vector2 = projectile["vel"]
	rotation.y = atan2(-velocity.x, -velocity.y)
	_phase = fposmod(float(projectile["id"]) * 1.618, TAU)
	var color := color_for(projectile)
	if _slug_mesh == null:
		_slug_mesh = _make_slug()
		_wake_mesh = _make_wake()
	_body = _part(_slug_mesh, color.lerp(Color.WHITE, 0.38), false)
	_wake = _part(_wake_mesh, color, true)
	pose(projectile, 0.0)


func pose(projectile: Dictionary, time: float) -> void:
	position = point(projectile,level)
	var travel: Vector2 = projectile["pos"] - projectile.get("launch", projectile["pos"])
	var turn := time * 5.8 + _phase
	_body.rotation.z = turn
	var pulse := sin(turn * 2.3) * 0.08
	_body.scale = Vector3(1.0 + pulse, 1.0 - pulse, 1.0)
	_wake.rotation.z = turn * 0.54
	_wake.scale.z = clampf(travel.length(), 0.24, 1.0)


func _part(mesh: Mesh, color: Color, additive: bool) -> MeshInstance3D:
	var node := MeshInstance3D.new()
	node.mesh = mesh
	node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var materials := _wake_materials if additive else _slug_materials
	if not materials.has(color):
		var mat := StandardMaterial3D.new()
		mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		mat.cull_mode = BaseMaterial3D.CULL_DISABLED
		mat.albedo_color = color
		mat.vertex_color_use_as_albedo = true
		if additive:
			mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
			mat.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
		materials[color] = mat
	node.material_override = materials[color]
	add_child(node)
	return node


static func _make_slug() -> ArrayMesh:
	var surface := SurfaceTool.new()
	surface.begin(Mesh.PRIMITIVE_TRIANGLES)
	var sides := 9
	var rings: Array[PackedVector3Array] = []
	for i in SLUG.size():
		var profile: Vector3 = SLUG[i]
		var ring := PackedVector3Array()
		for side in sides:
			var angle := (side + i * 0.23) * TAU / sides
			var wobble := 1.0 + 0.16 * sin(i * 4.3 + side * 8.2)
			ring.append(Vector3(cos(angle) * profile.y, sin(angle) * profile.z, profile.x) * Vector3(wobble, wobble, 1.0))
		rings.append(ring)
	for i in rings.size() - 1:
		for side in sides:
			var next := (side + 1) % sides
			var vein := 0.50 + 0.28 * sin(side * 1.4 + i * 0.5)
			var highlight := vein + (0.28 if i < 3 else 0.09)
			_face(surface, rings[i][side], rings[i][next], rings[i + 1][side], Color.WHITE * highlight)
			_face(surface, rings[i + 1][side], rings[i][next], rings[i + 1][next], Color.WHITE * vein)
	for side in sides:
		_face(surface, Vector3(0.0, 0.0, SLUG[0].x), rings[0][side], rings[0][(side + 1) % sides], Color.WHITE)
	return surface.commit()


static func _make_wake() -> ArrayMesh:
	var surface := SurfaceTool.new()
	surface.begin(Mesh.PRIMITIVE_TRIANGLES)
	for strand in 5:
		var spin := strand * TAU / 5.0
		var radius := Vector3(cos(spin), sin(spin), 0.0)
		var edge := Vector3(-radius.y, radius.x, 0.0)
		var shoulder := radius * 0.108 + Vector3.BACK * 0.02
		var elbow := radius.rotated(Vector3.BACK, 0.62) * 0.075 + Vector3.BACK * (0.34 + 0.08 * (strand % 2))
		var tip := radius.rotated(Vector3.BACK, 1.0) * 0.038 + Vector3.BACK * (0.76 + 0.12 * (strand % 3))
		for vertex in [shoulder - edge * 0.043, shoulder + edge * 0.051, elbow + edge * 0.029,
				shoulder - edge * 0.043, elbow + edge * 0.029, elbow - edge * 0.014,
				elbow - edge * 0.014, elbow + edge * 0.029, tip]:
			var opacity := 0.52 * (1.0 - smoothstep(0.03, tip.z, vertex.z))
			surface.set_color(Color(1.0, 0.95, 0.77, opacity))
			surface.add_vertex(vertex)
		# Broken fragments behind the continuous part of the wake.
		var ember := elbow.lerp(tip, 0.52) + radius * 0.09
		_face(surface, ember - edge * 0.013, ember + edge * 0.014, ember + Vector3.BACK * 0.094,
			Color(1.0, 0.96, 0.68, 0.45))
	return surface.commit()


static func _face(surface: SurfaceTool, a: Vector3, b: Vector3, c: Vector3, color: Color) -> void:
	surface.set_color(color)
	surface.add_vertex(a)
	surface.add_vertex(b)
	surface.add_vertex(c)
