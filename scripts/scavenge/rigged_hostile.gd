extends Node3D
## Poses the three rigid Blender chassis. Bone lengths and neutral poses come from the model.

const ArmorFinish = preload("res://scripts/scavenge/armor_finish.gd")

const MODELS := {
	"skitter": "res://assets/art/scavenge/skitter-v3.glb",
	"brute": "res://assets/art/scavenge/brute-v3.glb",
	"titan": "res://assets/art/scavenge/titan-v3.glb",
}
const SPAN := 0.474
const ROLLER := 0.266
const TREAD_CENTER := 0.323
const TREAD_SPREAD := 0.485
const TREAD_COUNT := 26
# Advancing one link pitch produces the same belt. Cache poses at sub-millimetre intervals.
const BELT_PHASES := 128
static var _belt_buffers: Dictionary[int, PackedFloat32Array] = {}
static var _models: Dictionary[String, PackedScene] = {}


class Leg:
	var upper: int
	var shin: int
	var toe: int
	var hip: Vector3
	var knee_pole: Vector3
	var rest_foot: Transform3D
	var thigh_length: float
	var shin_length: float
	var group: int
	var contact: Vector3
	var lift_off: Vector3
	var swing_start: float
	var swinging := false


var _kind: String
var _skeleton: Skeleton3D
var _chassis: int
var _chassis_rest: Transform3D
var _body: Transform3D
var _frame_inverse: Transform3D
var _bone_axes: Transform3D
var _unaxis: Transform3D
var _legs: Array[Leg] = []
var _appendages: Array[int] = []
var _mounts: Array[Transform3D] = []
var _emitter: Array[StandardMaterial3D] = []
var _emission: Array[float] = []
var _treads: Array[MultiMesh] = []
var _tread_travel := Vector2.ZERO
var _last_pulse := -1.0
var _brute_load := 0.0
var _skitter_bank := 0.0
var _floor_pose := Transform3D.IDENTITY
var _has_floor_pose := false
var _phase := 0.0
var _lamp_paint: Array[Color] = []
var _loose_links: Array[Transform3D] = []
var _collapse_start: Transform3D
var _collapsing := false


func _init(kind: String) -> void:
	_kind = kind


func _ready() -> void:
	if not _models.has(_kind):
		_models[_kind] = load(MODELS[_kind])
	var model := _models[_kind].instantiate() as Node3D
	add_child(model)
	_skeleton = model.find_child("Skeleton3D", true, false) as Skeleton3D
	_chassis = _skeleton.find_bone("Chassis")
	var chassis_bone_rest := _skeleton.get_bone_global_rest(_chassis)
	_bone_axes = Transform3D(chassis_bone_rest.basis, Vector3.ZERO)
	_unaxis = _bone_axes.affine_inverse()
	_chassis_rest = chassis_bone_rest * _unaxis
	_body = _chassis_rest
	var root := _skeleton.get_bone_parent(_chassis)
	_frame_inverse = _skeleton.get_bone_global_rest(root).affine_inverse()
	var lights := model.find_child("Emitter", true, false) as MeshInstance3D
	for i in lights.mesh.get_surface_count():
		var material := lights.mesh.surface_get_material(i).duplicate() as StandardMaterial3D
		lights.set_surface_override_material(i, material)
		_emitter.append(material)
		_emission.append(material.emission_energy_multiplier)

	var armor := model.find_child("Armor", true, false) as MeshInstance3D
	ArmorFinish.apply(armor.mesh)
	match _kind:
		"skitter":
			_use_appendage("Dorsal")
			_use_legs([0, 1, 0])
		"brute":
			_use_appendage("PlowL")
			_use_appendage("PlowR")
			var tread := model.find_child("Tread", true, false) as MeshInstance3D
			ArmorFinish.apply(tread.mesh)
			tread.visible = false
			_add_belt(tread.mesh, -TREAD_SPREAD)
			_add_belt(tread.mesh, TREAD_SPREAD)
		"titan":
			_use_appendage("Exhaust")
			_use_legs([0, 1, 1, 0])


func _use_appendage(bone_name: String) -> void:
	var bone := _skeleton.find_bone(bone_name)
	_appendages.append(bone)
	_mounts.append(_chassis_rest.affine_inverse() * _skeleton.get_bone_global_rest(bone) * _unaxis)


func _use_legs(groups: Array) -> void:
	var body_inverse := _chassis_rest.affine_inverse()
	for i in groups.size():
		var leg := Leg.new()
		leg.upper = _skeleton.find_bone("Leg%dUpper" % i)
		leg.shin = _skeleton.find_bone("Leg%dLower" % i)
		leg.toe = _skeleton.find_bone("Leg%dFoot" % i)
		var hip := _skeleton.get_bone_global_rest(leg.upper).origin
		var knee := _skeleton.get_bone_global_rest(leg.shin).origin
		leg.rest_foot = _skeleton.get_bone_global_rest(leg.toe) * _unaxis
		leg.hip = body_inverse * hip
		leg.thigh_length = hip.distance_to(knee)
		leg.shin_length = knee.distance_to(leg.rest_foot.origin)
		var line := (leg.rest_foot.origin - hip).normalized()
		var stride := knee - hip
		leg.knee_pole = body_inverse.basis * (stride - line * stride.dot(line)).normalized()
		leg.group = groups[i]
		_legs.append(leg)


func pose(enemy: Dictionary, dt: float, tension: float, recoil: float) -> void:
	var floor := global_transform
	var travel := floor.origin - _floor_pose.origin if _has_floor_pose else Vector3.ZERO
	var turn := _floor_pose.basis.z.signed_angle_to(floor.basis.z, Vector3.UP) if _has_floor_pose else 0.0
	var pace := maxf(travel.length(), absf(turn) * (0.43 if _kind == "titan" else 0.23))
	var speed := clampf(pace / maxf(dt * float(enemy["speed"]), 0.001), 0.0, 1.0)
	var light := 1.0 + tension * 1.45 + recoil * 1.25 + float(enemy["flash"]) * 2.0
	match _kind:
		"skitter":
			var stride := 0.73
			_phase = fposmod(_phase + minf(pace / stride, 0.25), 1.0)
			var lateral := travel.dot(floor.basis.x) / maxf(dt * float(enemy["speed"]), 0.001)
			var turn_lean := clampf(turn * 1.7 - lateral * 0.21, -0.24, 0.24)
			_skitter_bank = lerpf(_skitter_bank, turn_lean, 1.0 - exp(-14.0 * dt))
			var step := sin(_phase * TAU) * speed
			var load_amount := smoothstep(0.0, 1.0, tension)
			var spring_side := signf(float(enemy["flank"]))
			# Load the leg on the flanking side while the claws hold their contacts.
			var roll := _skitter_bank + step * 0.071 - spring_side * 0.34 * load_amount
			_set_body(Vector3(0.14 * load_amount - 0.22 * recoil, 0.0, roll),
				Vector3(spring_side * 0.056 * load_amount, 0.022 * absf(step) - 0.073 * load_amount
					+ 0.037 * recoil, -0.103 * recoil))
			_set_appendage(0, Vector3(0.26 * load_amount - 0.10 * recoil, 0.0, -0.49 * roll))
			_step_legs(floor, pace, speed, dt, stride, 0.54, 0.105)
			light += load_amount * 0.493
		"brute":
			var rush := float(enemy["rush_time"]) > 0.0
			var trigger: Dictionary = enemy["rush"]
			# The first qualifying hit loads the tool. The next hit starts the existing rush.
			var primed := (
				not trigger.is_empty()
				and float(enemy["rush_ready"]) <= 0.0
				and int(enemy["hits"]) >= maxi(1, int(trigger["after_hits"]) - 1)
			)
			var load_target := 1.0 if rush else maxf(0.60 * float(primed), 0.81 * tension)
			_brute_load = move_toward(_brute_load, load_target, dt * (5.8 if load_target > _brute_load else 3.2))
			var bumps := sin(_tread_travel.x * TAU / 0.14) * speed
			_set_body(Vector3(-0.035 * _brute_load + 0.03 * tension - 0.026 * recoil, 0.0, -turn * 0.16),
				Vector3(0.0, bumps * 0.005 - 0.016 * _brute_load, -0.018 * float(rush)))
			var blade_pitch := -0.079 * _brute_load + 0.052 * tension
			for i in _appendages.size():
				_set_appendage(i, Vector3(blade_pitch, 0.0, 0.0))
			_roll_treads(-travel.dot(floor.basis.z), turn)
			light += _brute_load * 1.914
		"titan":
			light = _pose_titan(enemy, dt, floor, pace, speed, tension, recoil)
	_pulse(light)
	_floor_pose = floor
	_has_floor_pose = true


func _pose_titan(enemy: Dictionary, dt: float, floor: Transform3D, pace: float, speed: float,
		tension: float, recoil: float) -> float:
	var charging := String(enemy["charge_state"])
	var brace := smoothstep(0.0, 1.0, tension) if charging == "aim" else 0.0
	var run := float(charging == "run")
	var stagger := float(enemy["stagger"])
	var dazed := smoothstep(0.0, 0.32, stagger)
	var slam := tension if enemy["slamming"] else 0.0
	var crouch := sin(smoothstep(0.0, 0.30, slam) * PI)
	var lower := smoothstep(0.82, 1.0, slam)
	var raised := smoothstep(0.05, 0.72, slam) * (1.0 - lower)
	var impact := maxf(lower, recoil) if charging.is_empty() and dazed == 0.0 else 0.0
	var stride := lerpf(1.03, 2.24, run)
	_phase = fposmod(_phase + minf(pace / stride, 0.26), 1.0)
	var shifting := sin(_phase * TAU) * speed
	var wobble := sin(stagger * 14.0) * dazed
	var pitch := 0.30 * raised - 0.145 * impact - 0.10 * brace - 0.16 * run
	pitch += (0.22 * recoil - 0.071 + 0.025 * wobble) * dazed
	var height := 0.035 * absf(shifting) - 0.074 * crouch + 0.075 * raised
	height -= 0.15 * impact + 0.13 * brace + 0.095 * run + 0.14 * dazed
	var shift := 0.063 * raised - 0.081 * run + 0.103 * dazed * recoil
	_set_body(Vector3(pitch, 0.0, 0.05 * shifting + 0.095 * dazed + 0.028 * wobble),
		Vector3(shifting * 0.023, height, shift))
	# Rear feet hold while the hammer shoes rise. Both are down on the damage frame.
	_step_legs(floor, pace, speed, dt, stride, 0.66 - 0.13 * run, 0.13 + 0.11 * run,
		raised)
	var pressure := maxf(smoothstep(0.0, 0.8, slam), maxf(brace, run))
	_set_appendage(0, Vector3(-0.36 * pressure - 0.17 * dazed, 0.0, 0.0))
	var heat := 1.0 + 1.42 * pressure + 1.26 * impact + float(enemy["flash"])
	return lerpf(heat, 0.37 + 0.15 * sin(stagger * 61.0), dazed)


func _step_legs(floor: Transform3D, pace: float, speed: float, dt: float, stride: float,
		stance: float, lift_height: float, raised_forelegs := 0.0) -> void:
	var to_local_floor := floor.affine_inverse()
	for i in _legs.size():
		var leg := _legs[i]
		var home := leg.rest_foot.origin
		var floor_home := floor * home
		var phase := fposmod(_phase + leg.group * 0.5, 1.0)
		var contact := leg.contact
		if not _has_floor_pose:
			contact = floor_home
		elif pace < 0.0007:
			contact.y = move_toward(contact.y, floor_home.y, dt * 1.2)
			leg.swinging = false
		elif phase >= stance:
			if not leg.swinging:
				leg.lift_off = contact
				leg.swing_start = phase
				leg.swinging = true
			var lift := (phase - leg.swing_start) / (1.0 - leg.swing_start)
			var advance := (floor_home - _floor_pose * home).normalized()
			var landing := floor_home + advance * stride * stance * 0.44 * speed
			contact = leg.lift_off.lerp(landing, smoothstep(0.0, 1.0, lift))
			var leg_lift := lift_height * (0.40 if _kind == "skitter" and i == 2 else 1.0)
			contact.y += sin(lift * PI) * leg_lift * lerpf(0.46, 1.0, speed)
		elif leg.swinging:
			leg.swinging = false
			contact.y = floor_home.y
		contact = floor_home + (contact - floor_home).limit_length(stride * 0.60)
		leg.contact = contact
		var foot := to_local_floor * contact
		var tuck := raised_forelegs if i < 2 else 0.0
		foot += Vector3(0.0, 0.85, 0.06) * tuck
		_place_leg(leg, foot, tuck)


func _place_leg(leg: Leg, foot: Vector3, tuck := 0.0) -> void:
	var hip := _body * leg.hip
	var gap := foot - hip
	var a := leg.thigh_length
	var b := leg.shin_length
	var length := clampf(gap.length(), absf(a - b) + 0.004, a + b - 0.004)
	var axis := gap.normalized()
	# The hammer joints fold forward so the lifted elbows stay over the feet.
	var forward_fold := Vector3(leg.knee_pole.x * 0.23, 0.0, -1.0)
	var knee_pole := _body.basis * leg.knee_pole.lerp(forward_fold, tuck)
	var bend := (knee_pole - axis * knee_pole.dot(axis)).normalized()
	var along := (a * a - b * b + length * length) / (2.0 * length)
	var knee := hip + along * axis + sqrt(maxf(0.0, a * a - along * along)) * bend
	var hinge := axis.cross(bend)
	var ankle := hip + axis * length
	# Three bones per leg on every posed frame: written here, a call for each costs more.
	var thigh := (knee - hip).normalized()
	var next := _frame_inverse * Transform3D(Basis(hinge, thigh, hinge.cross(thigh)), hip) * _bone_axes
	if not _skeleton.get_bone_pose(leg.upper).is_equal_approx(next):
		_skeleton.set_bone_pose(leg.upper, next)
	var shin := (ankle - knee).normalized()
	next = _frame_inverse * Transform3D(Basis(hinge, shin, hinge.cross(shin)), knee) * _bone_axes
	if not _skeleton.get_bone_pose(leg.shin).is_equal_approx(next):
		_skeleton.set_bone_pose(leg.shin, next)
	next = _frame_inverse * Transform3D(leg.rest_foot.basis, ankle) * _bone_axes
	if not _skeleton.get_bone_pose(leg.toe).is_equal_approx(next):
		_skeleton.set_bone_pose(leg.toe, next)


func _add_belt(mesh: Mesh, x: float) -> void:
	var belt := MultiMesh.new()
	belt.transform_format = MultiMesh.TRANSFORM_3D
	belt.mesh = mesh
	belt.instance_count = TREAD_COUNT
	var tread := MultiMeshInstance3D.new()
	tread.position.x = x
	tread.multimesh = belt
	add_child(tread)
	_treads.append(belt)
	_place_treads(belt, 0.0)


func _roll_treads(forward: float, turn: float) -> void:
	if absf(forward) + absf(turn) < 0.0001:
		return
	_tread_travel += Vector2(forward - turn * TREAD_SPREAD, forward + turn * TREAD_SPREAD)
	for i in _treads.size():
		_place_treads(_treads[i], _tread_travel[i])


static func _place_treads(belt: MultiMesh, travel: float) -> void:
	const RUN := SPAN * 2.0
	const ARC := PI * ROLLER
	const LOOP := 2.0 * (RUN + ARC)
	var pitch := LOOP / TREAD_COUNT
	var phase := posmod(roundi(fposmod(travel, pitch) * BELT_PHASES / pitch), BELT_PHASES)
	if _belt_buffers.has(phase):
		belt.buffer = _belt_buffers[phase]
		return
	var offset := pitch * phase / BELT_PHASES
	var buffer := PackedFloat32Array()
	buffer.resize(TREAD_COUNT * 12)
	for i in TREAD_COUNT:
		var distance := i * pitch + offset
		var at := Vector3(0, TREAD_CENTER, 0)
		var angle := 0.0
		if distance < RUN:
			at += Vector3(0.0, -ROLLER, -SPAN + distance)
		elif distance < RUN + ARC:
			angle = (distance - RUN) / ROLLER
			at += Vector3(0.0, -cos(angle) * ROLLER, SPAN + sin(angle) * ROLLER)
		elif distance < 2.0 * RUN + ARC:
			angle = PI
			at += Vector3(0.0, ROLLER, SPAN - (distance - RUN - ARC))
		else:
			angle = (distance - 2.0 * RUN - ARC) / ROLLER + PI
			at += Vector3(0.0, -cos(angle) * ROLLER, -SPAN + sin(angle) * ROLLER)
		# MultiMesh stores each 3x4 transform row-major. The link only rotates around X.
		var base := i * 12
		var sine := sin(angle)
		var cosine := cos(angle)
		buffer[base] = 1.0
		buffer[base + 5] = cosine
		buffer[base + 6] = sine
		buffer[base + 7] = at.y
		buffer[base + 9] = -sine
		buffer[base + 10] = cosine
		buffer[base + 11] = at.z
	_belt_buffers[phase] = buffer
	belt.buffer = buffer


func slam_contacts() -> PackedVector3Array:
	return PackedVector3Array([_legs[0].contact, _legs[1].contact])


func collapse(progress: float, side: float) -> void:
	if not _collapsing:
		for lamp in _emitter:
			_lamp_paint.append(lamp.albedo_color)
		if _kind == "brute":
			var belt := _treads[0 if side > 0 else 1]
			for link in 6:
				_loose_links.append(belt.get_instance_transform(link))
		_collapse_start = _body
		_collapsing = true
	var kick := sin(PI * smoothstep(0.0, 0.26, progress))
	var drop := smoothstep(0.15, 0.62, progress)
	var bounce := sin(PI * smoothstep(0.62, 0.85, progress))
	var rest := _chassis_rest
	match _kind:
		"skitter":
			rest.origin.y -= 0.13
			rest.basis = Basis.from_euler(Vector3(-0.21, 0.18 * side, 0))
		"brute":
			rest.origin += Vector3(-0.11 * side, -0.11, -0.09)
			rest.basis = Basis.from_euler(Vector3(-0.21, 0.13 * side, 0.30 * side))
		"titan":
			rest.origin += Vector3(-0.37 * side, -0.82, -0.27)
			rest.basis = Basis.from_euler(Vector3(-0.56, 0.14 * side, 0.88 * side))
	_body = _collapse_start.interpolate_with(rest, drop)
	_body.basis *= Basis(Vector3.RIGHT, 0.21 * kick + 0.09 * bounce)
	_body.origin.y += 0.08 * (kick + bounce)
	_set_bone(_chassis, _body)
	var to_local_floor := _floor_pose.affine_inverse()
	for leg in _legs:
		var foot := leg.rest_foot.origin
		var start := to_local_floor * leg.contact if _has_floor_pose else foot
		var fold := smoothstep(0.08 if foot.x * side < 0.0 else 0.28, 0.73, progress)
		if _kind == "skitter":
			foot.x *= 0.68
			foot.y += 0.18 + 0.20 * sin(fold * PI)
		else:
			foot.x *= 1.25
			foot.z += 0.26 * side * signf(foot.x)
		_place_leg(leg, start.lerp(foot, fold))
	for i in _appendages.size():
		match _kind:
			"brute":
				_set_appendage(i, Vector3(-0.41 * drop + 0.18 * kick, 0, side * 0.07 * drop))
			"titan":
				_set_appendage(i, Vector3(-0.46 * drop + 0.31 * kick, 0, 0))
			"skitter":
				_set_appendage(i, Vector3(0.49 * kick - 0.57 * drop, 0, -side * 0.27 * drop))
	if _kind == "brute":
		var belt := _treads[0 if side > 0 else 1]
		for i in _loose_links.size():
			var peel := smoothstep(0.16 + i * 0.046, 0.66 + i * 0.046, progress)
			var link := _loose_links[i]
			var spread := 0.28 + 0.33 * sin(PI * (i + 1) / 7.0)
			link.origin += Vector3(-side * spread * peel, 0.23 * sin(PI * peel), (i - 2.5) * peel * 0.07)
			link.basis = Basis(Vector3.UP, side * (i - 2.5) * 0.25 * peel) * link.basis
			belt.set_instance_transform(i, link)
	for i in _emitter.size():
		_emitter[i].albedo_color = _lamp_paint[i].lerp(Color("#231d1b"), smoothstep(0.28, 0.87, progress))
	_pulse((1.0 + 3.0 * kick) * (1.0 - smoothstep(0.26, 0.88, progress)))


func _set_body(angles: Vector3, offset: Vector3) -> void:
	_body = Transform3D(Basis.from_euler(angles), _chassis_rest.origin + offset)
	_set_bone(_chassis, _body)


func _set_appendage(index: int, angles: Vector3) -> void:
	var attachment := _body * _mounts[index] * Transform3D(Basis.from_euler(angles), Vector3.ZERO)
	_set_bone(_appendages[index], attachment)


func _set_bone(bone: int, transform_in: Transform3D) -> void:
	var next := _frame_inverse * transform_in * _bone_axes
	if not _skeleton.get_bone_pose(bone).is_equal_approx(next):
		_skeleton.set_bone_pose(bone, next)


func _pulse(multiplier: float) -> void:
	if multiplier == _last_pulse:
		return
	_last_pulse = multiplier
	for i in _emitter.size():
		_emitter[i].emission_energy_multiplier = _emission[i] * multiplier
