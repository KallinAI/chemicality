extends Node3D
## Rigid links and fitted armor from the Crawler's Blender scene.

const ArmorFinish = preload("res://scripts/scavenge/armor_finish.gd")
const MODEL := preload("res://assets/art/scavenge/crawler-v2.glb")
const SpitView = preload("res://scripts/scavenge/spit_view.gd")
const UPPER_LENGTH := 0.258
const LOWER_LENGTH := 0.326
const STRIDE := 0.48
const STANCE := 0.56
const HIPS := [Vector3(0.237, -0.078, -0.281), Vector3(0.301, -0.076, 0.024), Vector3(0.248, -0.090, 0.285)]
const FEET := [Vector3(0.350, 0.042, -0.554), Vector3(0.590, 0.042, 0.024), Vector3(0.522, 0.042, 0.504)]
const BEND := [-1.02, 0.0, 0.67]
const TOE_ANGLE := [0.24, 1.16, 2.36]


class Leg:
	var upper: int
	var lower: int
	var toe: int
	var contact: Vector3
	var lift_off: Vector3
	var swing_start: float
	var swinging := false


var _legs: Array[Leg] = []
var _optic: Array[StandardMaterial3D] = []
var _optic_energy: Array[float] = []
var _last_light := -1.0
var _last_spit := -1.0
var _optic_color: Array[Color] = []
var _skeleton: Skeleton3D
var _body_bone: int
var _to_bone_parent: Transform3D
var _bone_axes: Transform3D
var _body: Transform3D
var _lens_paint: Array[Color] = []
var _fall_start: Transform3D
var _collapsing := false
var _ride_height: float
var _phase := 0.0
var _floor_pose := Transform3D.IDENTITY
var _has_floor_pose := false


func _ready() -> void:
	var model := MODEL.instantiate()
	add_child(model)
	var armor := model.find_child("CrawlerArmor", true, false) as MeshInstance3D
	ArmorFinish.apply(armor.mesh)
	_skeleton = model.find_child("Skeleton3D", true, false) as Skeleton3D
	_body_bone = _skeleton.find_bone("Shell")
	var shell_rest := _skeleton.get_bone_global_rest(_body_bone)
	_body = Transform3D(Basis.IDENTITY, shell_rest.origin)
	_ride_height = _body.origin.y
	# The Shell and leg bones are siblings under the same fixed root bone.
	var parent := _skeleton.get_bone_parent(_body_bone)
	_to_bone_parent = _skeleton.get_bone_global_rest(parent).affine_inverse()
	# Blender's bone axes are rotated relative to the rigid parts they drive.
	_bone_axes = Transform3D(shell_rest.basis, Vector3.ZERO)
	var lens := model.find_child("Lens", true, false) as MeshInstance3D
	for i in lens.mesh.get_surface_count():
		var surface := lens.mesh.surface_get_material(i).duplicate() as StandardMaterial3D
		lens.set_surface_override_material(i, surface)
		_optic.append(surface)
		_optic_energy.append(surface.emission_energy_multiplier)
		_optic_color.append(surface.emission)
	for i in 6:
		var leg := Leg.new()
		leg.upper = _skeleton.find_bone("Leg%dUpper" % i)
		leg.lower = _skeleton.find_bone("Leg%dLower" % i)
		leg.toe = _skeleton.find_bone("Leg%dFoot" % i)
		_legs.append(leg)
		_pose_linkage(i, _home(i))


func pose(enemy: Dictionary, dt: float, tension: float, recoil: float) -> void:
	var floor_pose := global_transform
	var travel := floor_pose.origin.distance_to(_floor_pose.origin)
	var turn := floor_pose.basis.z.angle_to(_floor_pose.basis.z)
	var pace := maxf(travel, turn * 0.34) if _has_floor_pose else 0.0
	var stride_speed := maxf(float(enemy["speed"]), 0.1)
	var gait := clampf(pace / maxf(dt * stride_speed, 0.001), 0.0, 1.0)
	_phase = fposmod(_phase + minf(pace / STRIDE, 0.24), 1.0)
	var spit := 0.0
	if enemy.get("spit_windup", false):
		spit = 1.0 - clampf(float(enemy["spit_timer"]) / 0.38, 0.0, 1.0)
	var brace := maxf(tension, smoothstep(0.0, 1.0, spit))
	var rock := sin(_phase * TAU) * gait
	var pitch := 0.11 * brace - 0.16 * recoil + 0.10 * float(enemy["stagger"] > 0.0)
	var height := _ride_height + 0.013 * absf(rock) - 0.041 * brace - 0.028 * recoil
	_pose_body(Vector3(pitch, 0.0, 0.033 * rock), height)
	var to_local_floor := floor_pose.affine_inverse()
	for i in _legs.size():
		var leg := _legs[i]
		var home := _home(i)
		var floor_home := floor_pose * home
		var phase := fposmod(_phase + (i % 2) * 0.5, 1.0)
		if not _has_floor_pose:
			leg.contact = floor_home
		elif pace < 0.0007:
			leg.contact.y = move_toward(leg.contact.y, floor_home.y, dt * 0.80)
			leg.swinging = false
		elif phase >= STANCE:
			if not leg.swinging:
				leg.lift_off = leg.contact
				leg.swing_start = phase
				leg.swinging = true
			var lift := (phase - leg.swing_start) / (1.0 - leg.swing_start)
			# The touchdown leads the body. While planted, the contact stays in world space.
			var step := ((floor_home - _floor_pose * home) / maxf(pace, 0.001)).limit_length()
			var landing := floor_home + step * STRIDE * STANCE * 0.47 * gait
			leg.contact = leg.lift_off.lerp(landing, smoothstep(0.0, 1.0, lift))
			leg.contact.y += sin(lift * PI) * (0.041 + 0.043 * gait)
		elif leg.swinging:
			leg.swinging = false
			leg.contact.y = floor_home.y
		# A hit can move the body farther than a normal step in one frame.
		leg.contact = floor_home + (leg.contact - floor_home).limit_length(0.20)
		_pose_linkage(i, to_local_floor * leg.contact)
	_has_floor_pose = true
	_floor_pose = floor_pose
	_set_optic(1.0 + 0.85 * brace + 1.4 * recoil + 2.5 * float(enemy["flash"]), spit)


func collapse(progress: float, side: float) -> void:
	if not _collapsing:
		for lens in _optic:
			_lens_paint.append(lens.albedo_color)
		_fall_start = _body
		_collapsing = true
	var kick := sin(PI * smoothstep(0.0, 0.32, progress))
	var drop := smoothstep(0.18, 0.62, progress)
	var bounce := sin(PI * smoothstep(0.62, 0.83, progress))
	var rest := Transform3D(Basis.from_euler(Vector3(-0.22, 0.0, side * 0.43)),
		Vector3(0.0, _ride_height - 0.24, 0.0))
	_body = _fall_start.interpolate_with(rest, drop)
	_body.origin.y += 0.09 * kick + 0.04 * bounce
	_body.basis *= Basis(Vector3.RIGHT, 0.22 * kick)
	_pose_bone(_body_bone, _body)
	var floor_to_local := _floor_pose.affine_inverse()
	for i in _legs.size():
		var foot := _home(i)
		var previous := floor_to_local * _legs[i].contact if _has_floor_pose else foot
		var fold := smoothstep(0.12 + 0.06 * (i % 3), 0.69, progress)
		foot.x *= 0.72 if _side(i) == side else 1.23
		foot.z += 0.09 * drop
		foot.y += 0.12 * sin(PI * fold)
		_pose_linkage(i, previous.lerp(foot, fold))
	for i in _optic.size():
		_optic[i].albedo_color = _lens_paint[i].lerp(Color("#16232a"), smoothstep(0.25, 0.86, progress))
	_set_optic((1.0 - smoothstep(0.16, 0.84, progress)) * (1.0 + 2.4 * kick))


func _pose_body(rotation_in: Vector3, height: float) -> void:
	_body = Transform3D(Basis.from_euler(rotation_in), Vector3(0.0, height, 0.0))
	_pose_bone(_body_bone, _body)


func _set_optic(multiplier: float, spit := 0.0) -> void:
	if multiplier == _last_light and spit == _last_spit:
		return
	_last_light = multiplier
	_last_spit = spit
	for i in _optic.size():
		_optic[i].emission_energy_multiplier = _optic_energy[i] * multiplier
		_optic[i].emission = _optic_color[i].lerp(SpitView.CRAWLER_CHARGE, spit * 0.80)


static func _side(index: int) -> float:
	return -1.0 if index < 3 else 1.0


static func _home(index: int) -> Vector3:
	var foot: Vector3 = FEET[index % 3]
	foot.x *= _side(index)
	return foot


func _pose_linkage(index: int, contact: Vector3) -> void:
	var leg := _legs[index]
	var station := index % 3
	var side := _side(index)
	var socket: Vector3 = HIPS[station]
	socket.x *= side
	var hip := _body * socket
	var gap := contact - hip
	var length := clampf(gap.length(), LOWER_LENGTH - UPPER_LENGTH + 0.005, UPPER_LENGTH + LOWER_LENGTH - 0.005)
	var line := gap.normalized()
	var pole := Vector3(side, 0.24, BEND[station])
	var bend := (pole - line * pole.dot(line)).normalized()
	var along := (UPPER_LENGTH * UPPER_LENGTH - LOWER_LENGTH * LOWER_LENGTH + length * length) / (2.0 * length)
	var knee := hip + line * along + bend * sqrt(maxf(0.0, UPPER_LENGTH * UPPER_LENGTH - along * along))
	var hinge := line.cross(bend)
	var ankle := hip + line * length
	_link(leg.upper, hip, knee, hinge)
	_link(leg.lower, knee, ankle, hinge)
	var toe_yaw := Basis(Vector3.UP, -side * float(TOE_ANGLE[station]))
	_pose_bone(leg.toe, Transform3D(toe_yaw, ankle))


func _link(bone: int, from: Vector3, to: Vector3, hinge: Vector3) -> void:
	var axis := (to - from).normalized()
	_pose_bone(bone, Transform3D(Basis(hinge, axis, hinge.cross(axis)), from))


func _pose_bone(bone: int, local_transform: Transform3D) -> void:
	var next := _to_bone_parent * local_transform * _bone_axes
	if not _skeleton.get_bone_pose(bone).is_equal_approx(next):
		_skeleton.set_bone_pose(bone, next)
