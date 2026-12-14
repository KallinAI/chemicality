extends Node3D
## Field suit, driven by the same travel and step cadence as first-person movement.
const Sim = preload("res://scripts/scavenge/sim.gd")
const Terrain = preload("res://scripts/scavenge/terrain.gd")
const CANVAS = preload("res://assets/art/scavenge/flight-cloth.gdshader")
const SUIT = preload("res://assets/art/scavenge/field/flight-pilot.glb")
const Equipment = preload("res://scripts/scavenge/pilot_equipment.gd")

var body := Terrain.instrument(SUIT)
var shadow := Terrain.ground_light(Vector2.ZERO, 0.60, Color(0.02, 0.014, 0.028, 0.62), false)
var chest: Node3D
var helmet: Node3D
var symbiont: ShaderMaterial
var arm: Node3D
var glove: Node3D
var support: Node3D
var hand: Node3D
var emitter: Equipment
var legs: Array[Leg] = []
var dash := 0.0
var ready_pose := 0.0
var socket := Vector3.ZERO

class Leg:
	var thigh: Node3D
	var shin: Node3D
	var boot: Node3D

	func _init(rig: Node3D, side: String) -> void:
		thigh = rig.find_child(side + "Thigh", true, false)
		shin = rig.find_child(side + "Shin", true, false)
		boot = rig.find_child(side + "Boot", true, false)

	func stride(phase: float, travel: Vector3, bounce: float, pace: float) -> void:
		# Plant the sole for the short support phase and lift it on the return.
		var plant := minf(1.0, phase / 0.61)
		var swing := clampf((phase - 0.61) / 1.39, 0.0, 1.0)
		var foot := travel * (0.39 - 0.78 * (plant - smoothstep(0.0, 1.0, swing)))
		foot.x *= 0.72
		foot += Vector3(0.052, 0, 0.076) * signf(thigh.position.x) * (1.0 - pace)
		var lift := sin(swing * PI) * pace
		var drop := 0.726 + bounce - 0.245 * lift
		var bend := acos(clampf(Vector3(foot.x, drop, foot.z).length() / 0.726, 0.0, 1.0))
		var roll := atan2(foot.x, drop)
		thigh.rotation = Vector3(atan2(-foot.z, drop) + bend, 0, roll)
		shin.rotation.x = -2.0 * bend
		boot.rotation = Vector3(-thigh.rotation.x + 2.0 * bend - lift * 0.57, 0, -roll)


func _init(weapon: Dictionary) -> void:
	add_child(shadow)
	add_child(body)
	chest = body.find_child("Torso", true, false)
	helmet = body.find_child("Helmet", true, false)
	arm = body.find_child("LeftArm", true, false)
	glove = body.find_child("LeftGlove", true, false)
	support = body.find_child("RightArm", true, false)
	hand = body.find_child("RightGlove", true, false)
	emitter = Equipment.new(weapon.id)
	emitter.position = Vector3(0, 0.065, -0.286)
	glove.add_child(emitter)
	for side in ["Left", "Right"]:
		legs.append(Leg.new(body, side))
	var layers := {}
	for layer in ["canvas", "nacre", "vein", "visor"]:
		var mat := ShaderMaterial.new()
		mat.shader = CANVAS
		mat.set_shader_parameter("layer", layers.size())
		mat.set_shader_parameter("wear", preload("res://assets/art/scavenge/armor-wear-v1.png"))
		layers[layer] = mat
	symbiont = layers.vein
	for part: MeshInstance3D in body.find_children("*", "MeshInstance3D", true, false):
		for i in part.mesh.get_surface_count():
			var finish := part.mesh.surface_get_material(i).resource_name
			if layers.has(finish):
				part.set_surface_override_material(i, layers[finish])


func pose(sim: Sim, dt: float, step: float, pace: float, recoil: float, focus: Vector3, spin: float, reach: float, since_cast: float) -> void:
	position = sim.level.on_floor(sim.pos)
	shadow.basis = sim.level.floor_basis(sim.pos)
	var f := sim.forward()
	body.basis = Basis.looking_at(Vector3(f.x, 0, f.y))
	var travel := body.basis.inverse() * Vector3(sim.velocity.x, 0, sim.velocity.y)
	travel = travel.normalized() * pace
	var cycle := cos(PI * step) * pace
	dash = move_toward(dash, float(sim.dash_time > 0.0), dt * 10.0)
	ready_pose = move_toward(ready_pose, float(sim.firing or sim.shot_cooldown > 0.0), dt * 7.5)
	var breath := sin(sim.time * 2.9)
	var bounce := -0.032 - pace * (0.025 + 0.044 * sin(TAU * step)) - 0.105 * dash
	body.position.y = bounce
	legs[0].stride(step, travel, bounce, pace)
	legs[1].stride(fposmod(step + 1.0, 2.0), travel, bounce, pace)
	var reload_motion := sin(PI * sim.reload_progress())
	var kick := sin(PI * recoil)
	var distance := sim.eye_position().distance_to(focus)
	var close := maxf(1.0 - smoothstep(1.0, 4.8, distance), 1.0 - smoothstep(0.40, 0.95, reach))
	chest.rotation = Vector3(sim.pitch * 0.31 + 0.02 * breath + 0.15 * travel.z - dash * 0.40 + 0.065 * kick,
		0.12 + cycle * 0.075 + 0.22 * reload_motion, -0.13 * travel.x)
	helmet.rotation = Vector3(sim.pitch * 0.69 - 0.09 * travel.z + dash * 0.22, -chest.rotation.y, 0.04 * cycle)
	symbiont.set_shader_parameter("pulse", 1.0 - smoothstep(0.05, 0.55, since_cast))
	arm.rotation = Vector3(0.81 + 0.14 * ready_pose + 0.34 * sim.pitch - 0.09 * cycle - 0.16 * kick - 0.52 * close - 0.47 * reload_motion, 0.07, -0.38)
	glove.rotation = Vector3(sim.pitch * 0.69 - arm.rotation.x + 0.025 + 0.14 * reload_motion - 0.26 * close, -0.16 - 0.2 * reload_motion, 0.155 - 0.82 * reload_motion)
	support.rotation = Vector3(-0.12 + cycle * 0.64 + 0.69 * reload_motion, 0, 0.18 - 0.68 * reload_motion)
	hand.rotation.x = -0.94 + pace * 0.65 + reload_motion * 0.85
	# Aim with the wrist so a short tap never detaches the tool from the grip.
	var toward := sim.eye_position() + sim.sight_direction() * maxf(4.6, distance) - glove.global_position
	if ready_pose > 0.0 and toward.length_squared() > 0.25:
		var aim := Basis.looking_at(toward) * Basis(Vector3.RIGHT, -0.075 + kick * 0.09 - close * 0.23)
		glove.global_basis = glove.global_basis.slerp(aim, ready_pose * (1.0 - reload_motion))
	emitter.animate(sim, recoil, spin)
	socket = emitter.port.global_position
