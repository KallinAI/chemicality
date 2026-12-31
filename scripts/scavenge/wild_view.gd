extends Node3D
## Field companions share articulated anatomical rigs. Species pigment, markings, and scale
## follow their field-guide art. Local forward is -Z.

const WildPacks = preload("res://scripts/scavenge/wild_packs.gd")
const SCULPT_SKIN = preload("res://assets/art/scavenge/field-creature.gdshader")
const HIDE_ROUGHNESS := {"Li": 0.90, "Ne": 0.48, "Ti": 0.49, "Xe": 0.56, "F": 0.57, "Tb": 0.44}
const Level = preload("res://scripts/scavenge/level.gd")
const Profile = preload("res://scripts/stages/progress.gd")
# Keep a full squad and the next recruit warm between stages.
const RECENT_RIGS := 5
static var _recent_rigs: Dictionary[String, PackedScene] = {}
var level: Level
var skin := ShaderMaterial.new()
var rig: Node3D
var shadow: MeshInstance3D
var rest_scale := 1.0
var joints: Array[MeshInstance3D] = []
var family: String
var last_pos: Vector2
var stride := 0.0
var gait := 0.0
var first := true
var facing := 0.0
# How each animated joint moves, read from its name on the first pose, and what the rig
# was last given, so a pose only writes what changed.
enum Move {LEG, HEAD, TENDRIL, TAIL, WING_BEAT, EAR, FLIPPER, LURE, WHALE_TAIL}
var _movers: Array[MeshInstance3D] = []
var _moves := PackedInt32Array()
var _sides := PackedFloat64Array()
var _offsets := PackedFloat64Array()
var _rests := PackedVector3Array()
var _flies := false
var _breathes := false
var _hops := false
var _weaves := false
var _wing_rate := 3.7
var _faced := NAN
var _lift := NAN
var _flinch := NAN
var _leg_stride := NAN
var _leg_gait := NAN
var _cast_joint: MeshInstance3D
var _cast_point: Vector3
var _heat := 0.0


func _init(model: Dictionary, at: Vector2, ground: Level, equipped := false) -> void:
	level = ground
	var id := String(model["id"])
	var look: Dictionary = model["look"]
	_flies = id in Profile.AIR
	_breathes = id == "Tb"
	_hops = id == "Rb"
	_weaves = id == "F"
	_wing_rate = 6.9 if id == "Mg" else (5.4 if id == "Es" else 3.7)
	family = WildPacks.family_of(model)
	var packed: PackedScene = _recent_rigs.get(family)
	if packed == null:
		packed = load("res://assets/art/scavenge/field/wild-%s.glb" % family)
	_recent_rigs.erase(family)
	_recent_rigs[family] = packed
	if _recent_rigs.size() > RECENT_RIGS:
		_recent_rigs.erase(_recent_rigs.keys()[0])
	rig = packed.instantiate()
	last_pos = at
	var size := clampf(float(look.get("size", 1.0)), 0.78, 1.32)
	rest_scale = minf(size * 0.88, 0.94) if equipped else size * 1.19
	rig.scale = Vector3.ONE * rest_scale
	add_child(rig)
	skin.shader = SCULPT_SKIN
	skin.set_shader_parameter("flame_tail", id == "Li")
	skin.set_shader_parameter("swimming_disc", id == "Ne")
	skin.set_shader_parameter("companion", equipped)
	skin.set_shader_parameter("pearl", id == "Tb")
	skin.set_shader_parameter("fur", id in ["Li", "Mg", "Ge", "Sr", "Pu", "Rb"])
	skin.set_shader_parameter("amphibian", id == "F")
	skin.set_shader_parameter("surface_detail", preload("res://assets/art/scavenge/armor-wear-v1.png"))
	skin.set_shader_parameter("hide_roughness", HIDE_ROUGHNESS.get(id, 0.80))
	skin.set_shader_parameter("hide_metallic", 0.36 if id == "Ti" else 0.0)
	skin.set_shader_parameter("coat",preload("res://assets/art/scavenge/field/guard-hair.jpg"))
	var source := &"Lure" if family == "lanternray" else &"Head"
	for piece: MeshInstance3D in rig.find_children("*","MeshInstance3D",true,false):
		piece.material_override = skin
		if piece.name != &"Body":
			joints.append(piece)
		if equipped and (piece.name == source or (piece.name == &"Body" and _cast_joint == null)):
			_cast_joint = piece
	if equipped:
		# Rigs without a head project from the front of the mantle.
		var bounds := _cast_joint.get_aabb()
		_cast_point = Vector3(0, bounds.position.y + bounds.size.y * 0.42, bounds.position.z - 0.01)
		match family:
			"cinderkit": _cast_point = Vector3(0, 0.071, -0.365)
			"lanternray": _cast_point = Vector3(0.151, 0.225, -0.332)
			"anvilwing": _cast_point = Vector3(0, 0.018, -0.312)
	shadow = preload("res://scripts/scavenge/terrain.gd").contact_shadow(size * 0.72, Color(0.04, 0.03, 0.05, 0.76))
	add_child(shadow)


func cast_origin() -> Vector3:
	return _cast_joint.to_global(_cast_point)


func pose(at: Vector2, observer: Vector2, time: float, dt: float, since_shot := INF) -> void:
	if first:
		_plan_motion()
	var aiming := _cast_joint != null
	var recoil := 1.0 - smoothstep(0.0, 0.25, since_shot)
	var delta := at - last_pos
	last_pos = at
	var moving := delta.length_squared() > 0.000001
	gait = move_toward(gait, 1.0 if moving else 0.0, dt * 7.0)
	stride += delta.length() * 11.0
	var interest := (1.0 - smoothstep(2.2, 6.5, at.distance_to(observer))) * (1.0 - gait) if not aiming else 0.0
	var heading := observer - at if aiming or not moving else delta
	if heading.length_squared() > 0.00001:
		var angle := atan2(-heading.x, -heading.y)
		# Let the animal notice the player, then settle. Orbiting it still reveals its flanks.
		if aiming:
			facing = rotate_toward(facing, angle, dt * (22.0 if recoil > 0.0 else 13.0))
		elif first:
			facing = angle + 0.65
		elif moving or interest > 0.1:
			facing = rotate_toward(facing, angle, dt * (4.6 if moving else 1.9))
	# The footing follows only where the animal stands and faces, so a still one keeps its own.
	if first or delta != Vector2.ZERO or facing != _faced:
		_faced = facing
		transform = Transform3D(level.floor_basis(at) * Basis(Vector3.UP,facing), level.on_floor(at))
	first = false
	var lift := (0.16 + sin(time * 2.4) * 0.048 if _flies else 0.0) + gait * absf(sin(stride)) * 0.042
	lift += (0.115 if _flies else 0.057) * recoil
	var flinch := interest * (0.10 + 0.028 * sin(time * 3.1)) + recoil * 0.081
	if _hops:
		var spring := maxf(0.0, sin(stride)) * gait
		lift += spring * 0.095
		flinch -= spring * 0.10
	if lift != _lift:
		_lift = lift
		rig.position.y = lift
	if flinch != _flinch:
		_flinch = flinch
		rig.rotation.x = flinch
	if _heat != recoil:
		_heat = recoil
		skin.set_shader_parameter("cast_heat", recoil * 0.68)
	if _breathes:
		var pulse := sin(time * 2.4) * 0.039
		rig.scale = Vector3(1.0 + pulse, 1.0 - pulse, 1.0 + pulse) * rest_scale
	elif _weaves:
		rig.rotation.z = sin(time * 1.65 + stride * 0.45) * (0.024 + gait * 0.047)
	# Legs follow only the walk, so a standing animal keeps the angles they have.
	var striding := stride != _leg_stride or gait != _leg_gait
	_leg_stride = stride
	_leg_gait = gait
	for index in _movers.size():
		var joint := _movers[index]
		var move := _moves[index]
		# A joint turns about one or two axes. The others stay at rest, so one write sets all three.
		var rest := _rests[index]
		if move == Move.LEG:
			if striding:
				joint.rotation = Vector3(sin(stride + _offsets[index]) * gait * 0.48, rest.y, rest.z)
		elif move == Move.HEAD:
			var pitch := rest.x + interest * 0.13 + recoil * 0.14
			var look := sin(time * 1.24) * 0.10 * (1.0 - recoil)
			joint.rotation = Vector3(pitch, look, sin(time * 1.4) * 0.035 + interest * 0.17)
		elif move == Move.TENDRIL:
			joint.rotation = Vector3(rest.x, rest.y, sin(time*2.9 + _offsets[index]) * 0.15)
		elif move == Move.TAIL:
			joint.rotation = Vector3(rest.x - 0.33 * recoil, sin(time*3.2 + gait) * (0.17 + gait*0.13), rest.z)
		elif move == Move.WING_BEAT:
			var beat := sin(time * _wing_rate + gait) * 0.22 - 0.46 * recoil
			joint.rotation = Vector3(rest.x, rest.y, (beat + 0.08) * _sides[index])
		elif move == Move.EAR:
			var listen := sin(time * 2.6 + _offsets[index])
			var twitch := pow(maxf(0.0, listen), 8.0) * interest
			joint.rotation = Vector3(listen * 0.05 - recoil * 0.18 + twitch * 0.31, rest.y, rest.z)
		elif move == Move.FLIPPER:
			joint.rotation = Vector3(rest.x, rest.y, sin(time * 1.85 + gait) * 0.17 * _sides[index])
		elif move == Move.LURE:
			joint.rotation = Vector3(rest.x - 0.26 * recoil, rest.y, sin(time * 2.2) * 0.09)
		elif move == Move.WHALE_TAIL:
			joint.rotation = Vector3(sin(time * 1.85 + gait) * (0.16 + gait * 0.12), rest.y, rest.z)


## Map the authored joints once so the render loop only handles moving parts.
func _plan_motion() -> void:
	for joint in joints:
		var label := String(joint.name)
		var move := Move.LEG
		var offset := 0.0
		if label.begins_with("Leg"):
			var odd := (label.right(1).to_int() % 2 == 1) != label.begins_with("LegL")
			offset = PI if odd else 0.0
		elif label.begins_with("Wing"):
			move = Move.WING_BEAT
		elif label.begins_with("Tendril"):
			move = Move.TENDRIL
			offset = label.to_int()*0.88
		elif label.begins_with("Ear"):
			move = Move.EAR
			offset = 0.8 if label.ends_with("L") else 0.0
		elif label.begins_with("Flipper"):
			move = Move.FLIPPER
		elif label == "Lure":
			move = Move.LURE
		elif label == "Tail":
			move = Move.WHALE_TAIL if family == "starwhale" else Move.TAIL
		elif label == "Head":
			move = Move.HEAD
		else:
			continue
		_movers.append(joint)
		_moves.append(move)
		_sides.append(-1.0 if label.ends_with("L") else 1.0)
		_offsets.append(offset)
		_rests.append(joint.rotation)
