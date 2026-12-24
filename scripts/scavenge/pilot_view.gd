extends Node3D
## The field suit follows the survivor's stride and reacts to their partner on the simulation clock.
const Sim = preload("res://scripts/scavenge/sim.gd")
const Terrain = preload("res://scripts/scavenge/terrain.gd")
const CANVAS = preload("res://assets/art/scavenge/flight-cloth.gdshader")
const SUIT = preload("res://assets/art/scavenge/field/flight-pilot.glb")
const PISTOL = preload("res://assets/art/scavenge/field/flight-arc.glb")
const FINISH = preload("res://assets/art/scavenge/flight-finish.gdshader")

enum Gesture { PUMP, VICTORY, WAVE }
const CHEER_DURATION := 1.65
const PRAISE := ["Nice one!", "Yes!", "Great shot!"]

var body := Terrain.instrument(SUIT)
var shadow := Terrain.contact_shadow(0.69, Color(0.02, 0.014, 0.028, 0.62))
var chest: Node3D
var helmet: Node3D
var layers := {}
var aim_ray := Vector3.ZERO
var arm: Node3D
var glove: Node3D
var pistol := PISTOL.instantiate() as Node3D
var port: Node3D
var support: Node3D
var hand: Node3D
var legs: Array[Leg] = []
var dash := 0.0
var ready_pose := 0.0
var running := 0.0
var glance := 0.0
var wave := 0.0
var cheer_at := -10.0
var cheer_text := ""
var gesture := Gesture.PUMP
var _praise := 0

class Leg:
	var thigh: Node3D
	var shin: Node3D
	var boot: Node3D

	func _init(rig: Node3D, side: String) -> void:
		thigh = rig.find_child(side + "Thigh", true, false)
		shin = rig.find_child(side + "Shin", true, false)
		boot = rig.find_child(side + "Boot", true, false)

	func stride(phase: float, travel: Vector3, bounce: float, pace: float, run: float) -> void:
		# Plant the sole for the short support phase and lift it on the return.
		var contact := lerpf(0.61, 0.43, run)
		var plant := minf(1.0, phase / contact)
		var swing := clampf((phase - contact) / (2.0 - contact), 0.0, 1.0)
		var foot := travel * (0.39 - 0.78 * (plant - smoothstep(0.0, 1.0, swing)))
		foot.x *= 0.72
		foot += Vector3(0.052, 0, 0.076) * signf(thigh.position.x) * (1.0 - pace)
		var lift := sin(swing * PI) * pace
		var drop := 0.726 + bounce - lerpf(0.245, 0.175, run) * lift
		var bend := acos(clampf(Vector3(foot.x, drop, foot.z).length() / 0.726, 0.0, 1.0))
		var roll := atan2(foot.x, drop)
		thigh.rotation = Vector3(atan2(-foot.z, drop) + bend, 0, roll)
		shin.rotation.x = -2.0 * bend
		boot.rotation = Vector3(-thigh.rotation.x + 2.0 * bend - lift * 0.57, 0, -roll)


func _init() -> void:
	add_child(shadow)
	add_child(body)
	chest = body.find_child("Torso", true, false)
	helmet = body.find_child("Helmet", true, false)
	arm = body.find_child("LeftArm", true, false)
	glove = body.find_child("LeftGlove", true, false)
	support = body.find_child("RightArm", true, false)
	hand = body.find_child("RightGlove", true, false)
	for side in ["Left", "Right"]:
		legs.append(Leg.new(body, side))
	for layer in ["canvas", "nacre", "vein", "visor", "alloy"]:
		var mat := ShaderMaterial.new()
		mat.shader = CANVAS
		mat.set_shader_parameter("layer", layers.size())
		mat.set_shader_parameter("wear", preload("res://assets/art/scavenge/armor-wear-v1.png"))
		layers[layer] = mat
	for part: MeshInstance3D in body.find_children("*", "MeshInstance3D", true, false):
		for i in part.mesh.get_surface_count():
			var finish := part.mesh.surface_get_material(i).resource_name
			part.set_surface_override_material(i, layers["alloy" if finish == "matte" else finish])
	glove.add_child(pistol)
	pistol.position = Vector3(0, 0.065, -0.286)
	port = pistol.find_child("Port", true, false)
	for layer in ["metal", "signal"]:
		var mat := ShaderMaterial.new()
		mat.shader = FINISH
		mat.set_shader_parameter("painting", preload("res://assets/art/scavenge/arc-pistol-v3.png"))
		mat.set_shader_parameter("wear", preload("res://assets/art/scavenge/armor-wear-v1.png"))
		mat.set_shader_parameter("luminous", layer == "signal")
		layers[layer] = mat
	for part: MeshInstance3D in pistol.find_children("*", "MeshInstance3D", true, false):
		for i in part.mesh.get_surface_count():
			var finish := part.mesh.surface_get_material(i).resource_name
			part.set_surface_override_material(i, layers.signal if finish == "signal" else layers.metal)


func react(event: Dictionary, sim: Sim) -> void:
	var now := sim.time
	# A single cast can cause several defeats and a level-up on the same step.
	if event.type == "level_up":
		cheer_text = "Woohoo!"
		gesture = Gesture.VICTORY
	elif now == cheer_at:
		return
	elif event.type == "calmed":
		cheer_text = "Hey, friend!"
		gesture = Gesture.WAVE
	elif event.type == "kill" and event.kind == "titan":
		cheer_text = "We did it!"
		gesture = Gesture.VICTORY
	elif now < cheer_at + 6.0:
		return
	elif event.type == "kill" and event.get("companion", true):
		var fighter := sim.support if event.get("support", false) else sim.companion
		var partner := String(fighter.get("name", ""))
		cheer_text = PRAISE[_praise]
		if _praise == 0 and not partner.is_empty() and partner.length() <= 8:
			cheer_text = "Go, %s!" % partner
		_praise = (_praise + 1) % PRAISE.size()
		gesture = Gesture.PUMP
	elif event.type == "companion_call" and event.skill in ["Guard", "Mend"]:
		cheer_text = "Thanks!"
		gesture = Gesture.WAVE
	else:
		return
	cheer_at = now


func pose(sim: Sim, dt: float, step: float, pace: float, since_cast: float, focus: Vector3, camera_reach: float, camera: Camera3D, wilds := false) -> void:
	position = sim.level.on_floor(sim.pos)
	shadow.basis = sim.level.floor_basis(sim.pos)
	var f := sim.forward()
	body.basis = Basis.looking_at(Vector3(f.x, 0, f.y))
	var travel := body.basis.inverse() * Vector3(sim.velocity.x, 0, sim.velocity.y)
	travel = travel.normalized() * pace
	var cycle := cos(PI * step) * pace
	dash = move_toward(dash, float(sim.dash_time > 0.0), dt * 10.0)
	var since_shot := sim.time - sim.last_shot
	ready_pose = move_toward(ready_pose, float(sim.firing or since_shot < 0.32), dt * 10.0)
	var kick := sin(PI * clampf(since_shot / 0.15, 0.0, 1.0))
	var breath := sin(sim.time * 2.9)
	var age := sim.time - cheer_at
	var cheering := age < CHEER_DURATION and gesture != Gesture.WAVE
	var dip := sin(PI * clampf(age / 0.24, 0.0, 1.0)) if cheering else 0.0
	var pump := smoothstep(0.10, 0.34, age) * (1.0 - smoothstep(0.55, 1.03, age)) if cheering else 0.0
	var target := smoothstep(2.5, 6.8, sim.velocity.dot(f)) if wilds and sim.dash_time <= 0 else 0.0
	running = move_toward(running, target, dt * 5.0)
	var bounce := -0.032 - pace * (0.025 + lerpf(0.044, 0.022, running) * sin(TAU * step)) - 0.105 * dash
	bounce += (0.024 * pump - 0.055 * dip + 0.008 * breath) * (1.0 - pace) * (1.0 - dash)
	body.position.y = bounce
	legs[0].stride(step, travel, bounce, pace, running)
	legs[1].stride(fposmod(step + 1.0, 2.0), travel, bounce, pace, running)
	# The camera can slide behind the helmet even when the target is far away.
	var eye := sim.eye_position()
	var distance := eye.distance_to(focus)
	var closest := Geometry3D.get_closest_point_to_segment(eye, camera.global_position, focus)
	var near_suit := distance < 1.5 or closest.distance_squared_to(eye) < 0.75 * 0.75
	var ray := camera.to_local(focus).normalized() if near_suit else Vector3.ZERO
	if ray != aim_ray:
		aim_ray = ray
		for material: ShaderMaterial in layers.values():
			material.set_shader_parameter("aim_ray", ray)
	var clearance := minf(smoothstep(0.35, 0.96, camera_reach), smoothstep(1.0, 5.5, distance))
	var close := 1.0 - clearance
	chest.rotation = Vector3(sim.pitch * 0.31 + 0.02 * breath + 0.15 * travel.z - dash * 0.40 + 0.065 * kick,
		0.12 + 0.075 * cycle, -0.13 * travel.x)
	helmet.rotation = Vector3(sim.pitch * 0.69 - 0.09 * travel.z + dash * 0.22, -chest.rotation.y, 0.04 * cycle)
	layers.vein.set_shader_parameter("pulse", 1.0 - smoothstep(0.05, 0.55, since_cast))
	layers.signal.set_shader_parameter("heat", sim.pistol_heat)
	layers.signal.set_shader_parameter("energy", 0.83 + 0.55 * kick)
	arm.rotation = Vector3(0.81 + 0.14 * ready_pose + 0.34 * sim.pitch - 0.09 * cycle - 0.16 * kick - 0.52 * close, 0.07, -0.38)
	glove.rotation = Vector3(sim.pitch * 0.69 - arm.rotation.x + 0.025 - 0.26 * close, -0.16, 0.155)
	support.rotation = Vector3(-0.12 + cycle * 0.64, 0, 0.18)
	hand.rotation = Vector3(-0.94 + pace * 0.65, 0, 0)
	if running > 0.0:
		var carry := running * (1.0 - ready_pose) * (1.0 - dash)
		chest.rotation.x -= 0.095 * carry
		helmet.rotation.x += 0.075 * carry
		arm.rotation += Vector3(-0.2 + 0.055 * cycle, 0.19, 0.11) * carry
		glove.rotation += Vector3(0.03, 0.23, -0.1) * carry
		support.rotation.x += (-0.13 - cycle * 0.33) * running
		hand.rotation.x -= 0.32 * running
	if cheering or wave > 0.0 or glance != 0.0:
		_gesture(sim, dt, camera_reach, pump, dip)
	# Aim after the torso turns so a cheer never pulls the pistol off target.
	if ready_pose > 0.0:
		var toward := eye + sim.sight_direction() * maxf(4.6, distance) - glove.global_position
		var aim := Basis.looking_at(toward) * Basis(Vector3.RIGHT, -0.075 + kick * 0.09 - close * 0.23)
		glove.global_basis = glove.global_basis.slerp(aim, ready_pose)


func _gesture(sim: Sim, dt: float, camera_reach: float, pump: float, dip: float) -> void:
	var arm_clearance := (1.0 - dash) * smoothstep(0.18, 0.70, camera_reach)
	var lift := pump * arm_clearance
	if lift > 0.0:
		support.rotation = support.rotation.lerp(Vector3(2.26, -0.17, 0.56), lift)
		hand.rotation.x = lerpf(hand.rotation.x, -0.72, lift)
	chest.rotation.z += 0.13 * lift - 0.08 * dip
	helmet.rotation.x += 0.12 * lift - 0.20 * dip
	var turn := sim.companion_at - sim.pos
	var angle := clampf(angle_difference(sim.yaw, turn.angle()), -0.85, 0.85)
	var interest := maxf(wave, lift * 0.62)
	glance = move_toward(glance, -angle * interest, dt * 3.6)
	chest.rotation.y += glance * 0.30
	helmet.rotation.y += glance * 0.70
	helmet.rotation.x -= wave * (0.24 + 0.09 * sin(sim.time * 8.0))
	var hello := wave * arm_clearance * (1.0 - pump)
	if hello > 0.0:
		support.rotation = support.rotation.lerp(Vector3(1.22, -0.24, 0.69), hello)
		hand.rotation = hand.rotation.lerp(Vector3(0.26, 0.40 * sin(sim.time * 12.0), 0), hello)


func greet_partner(checking: bool, now: float, dt: float) -> void:
	var replying := gesture == Gesture.WAVE and now - cheer_at < 1.05
	var idle := checking and now - cheer_at > CHEER_DURATION
	wave = move_toward(wave, float(replying or idle), dt * 4.0)
