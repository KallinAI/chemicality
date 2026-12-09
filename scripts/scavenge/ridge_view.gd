extends Node3D
## The field half of the exchange across the valley.

const Sim = preload("res://scripts/scavenge/sim.gd")
const Terrain = preload("res://scripts/scavenge/terrain.gd")
const SignalLight = preload("res://scripts/presentation/ridge_signal.gd")
const POD = preload("res://assets/art/scavenge/field/ridge-pod.glb")
const CHUTE = preload("res://assets/art/scavenge/field/orange-chute.glb")
const SURVEYOR = preload("res://assets/art/scavenge/field/ridge-surveyor.glb")

var pod: Node3D
var person: Node3D
var dish: Node3D
var lamp_arm: Node3D
var wave_arm: Node3D
var left_leg: Node3D
var right_leg: Node3D
var left_shin: Node3D
var right_shin: Node3D
var helmet: Node3D
var crouch := 0.0
var radio_light: MeshInstance3D
var hand_lamp: MeshInstance3D
var home_light: MeshInstance3D
static var halo: GradientTexture2D


func build(sim: Sim, wreck: Node3D, settled: bool) -> void:
	var mast := Terrain.instrument(Terrain.RELAY)
	mast.position = Vector3(0, 1.03, 0.56)
	mast.scale = Vector3.ONE * 0.47
	wreck.add_child(mast)
	dish = mast.find_child("Dish", true, false)
	home_light = _light(dish, Vector3(0.14, 0.29, -0.08), SignalLight.HOME)
	if settled:
		_pitch_shelter(sim)
	elif sim.rescue != Sim.Rescue.ABSENT:
		var level := sim.level
		var facing := atan2(sim.surveyor_facing.x, sim.surveyor_facing.y)
		pod = Terrain.instrument(POD)
		pod.position = level.on_floor(level.ridge_pod, -0.025)
		pod.basis = level.floor_basis(level.ridge_pod) * Basis(Vector3.UP, facing)
		add_child(pod)
		var cloth := Terrain.instrument(CHUTE)
		var behind := level.ridge_pod - sim.surveyor_facing * 1.10
		cloth.position = level.on_floor(behind)
		cloth.basis = level.floor_basis(behind) * Basis(Vector3.UP, facing)
		add_child(cloth)
		add_child(Terrain.ground_light(level.ridge_pod, 1.28, Color(0.13, 0.08, 0.06, 0.66), false, level))
		_rig_person()
		var radio := Terrain.instrument(Terrain.RELAY)
		radio.name = "FieldRadio"
		radio.position = level.on_floor(sim.radio_at + Vector2.UP * 0.7)
		radio.basis = level.floor_basis(sim.radio_at).scaled_local(Vector3.ONE * 0.62)
		add_child(radio)
		radio_light = _light(radio.find_child("Dish", true, false), Vector3(0.14, 0.29, -0.08), SignalLight.HOME)
		add_child(Terrain.ground_light(sim.radio_at, 1.8, SignalLight.HOME, true, level))
	sync(sim, 0.0)


func _pitch_shelter(sim: Sim) -> void:
	var level := sim.level
	var best := -INF
	var pitch_at := level.lander_at
	for i in 16:
		var candidate := level.lander_at + Vector2.from_angle(TAU * i / 16.0) * 3.4
		var towards := candidate.direction_to(sim.start_pos())
		var clearance := 0.0
		for j in 8:
			var probe := candidate + Vector2.from_angle(TAU * j / 8.0) * 1.85
			clearance += float(level.footprint_open(probe, 0.12))
		var score := clearance * 4.0 + minf(candidate.distance_to(sim.start_pos()), 4.0) - absf(towards.dot(level.lander_bow))
		if score > best:
			best = score
			pitch_at = candidate
	var entrance := pitch_at.direction_to(sim.start_pos())
	var cloth := Terrain.instrument(CHUTE)
	cloth.position = level.on_floor(pitch_at)
	cloth.basis = level.floor_basis(pitch_at) * Basis(Vector3.UP, atan2(entrance.x, entrance.y))
	add_child(cloth)
	add_child(Terrain.ground_light(pitch_at, 1.75, Color(0.14, 0.07, 0.05, 0.60), false, level))
	var resident := Terrain.instrument(SURVEYOR)
	var step := pitch_at + entrance * 1.05 + Vector2(entrance.y, -entrance.x) * 1.36
	resident.position = level.on_floor(step)
	resident.rotation.y = atan2(entrance.x, entrance.y) - 0.70
	resident.find_child("LampArm", true, false).rotation.z = 0.42
	resident.find_child("WaveArm", true, false).rotation.z = -0.68
	add_child(resident)


func _rig_person() -> void:
	person = Terrain.instrument(SURVEYOR)
	add_child(person)
	lamp_arm = person.find_child("LampArm", true, false)
	wave_arm = person.find_child("WaveArm", true, false)
	left_leg = person.find_child("LeftLeg", true, false)
	right_leg = person.find_child("RightLeg", true, false)
	left_shin = person.find_child("LeftShin", true, false)
	right_shin = person.find_child("RightShin", true, false)
	left_shin.reparent(left_leg)
	right_shin.reparent(right_leg)
	helmet = person.find_child("Helmet", true, false)
	hand_lamp = _light(lamp_arm, Vector3(-0.344, -0.10, 0.17), SignalLight.LAMP)


func _light(parent: Node3D, at: Vector3, color: Color) -> MeshInstance3D:
	if halo == null:
		var gradient := Gradient.new()
		gradient.offsets = PackedFloat32Array([0.0, 0.11, 0.24, 0.53, 1.0])
		gradient.colors = PackedColorArray([Color.WHITE, Color.WHITE, Color(1, 1, 1, 0.77), Color(1, 1, 1, 0.18), Color.TRANSPARENT])
		halo = GradientTexture2D.new()
		halo.gradient = gradient
		halo.width = 64
		halo.height = 64
		halo.fill = GradientTexture2D.FILL_RADIAL
		halo.fill_from = Vector2(0.5, 0.5)
		halo.fill_to = Vector2(1.0, 0.5)
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
	mat.billboard_keep_scale = true
	mat.albedo_texture = halo
	mat.albedo_color = color
	var quad := QuadMesh.new()
	quad.material = mat
	var light := MeshInstance3D.new()
	light.mesh = quad
	light.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(light)
	light.position = at
	return light


func sync(sim: Sim, dt: float) -> void:
	var call_light := SignalLight.flashes(sim.time)
	home_light.scale = Vector3.ONE * lerpf(0.35, 4.4, call_light)
	dish.rotation.y = 0.60 + 0.25 * sin(sim.time * 0.55)
	if person == null:
		return
	var waving := sim.rescue == Sim.Rescue.WAVE
	var signalling := sim.rescue == Sim.Rescue.SIGNAL
	var escorting := sim.rescue >= Sim.Rescue.FOLLOW
	var cross_lane := sim.surveyor_at - sim.pos
	var in_sights := cross_lane.length_squared() < 19.0 and cross_lane.normalized().dot(sim.forward()) > 0.78
	var taking_cover := escorting and (in_sights or sim.rescue == Sim.Rescue.TRANSMIT or sim.extracting)
	crouch = move_toward(crouch, float(taking_cover), dt * 5.0)
	person.visible = not escorting or cross_lane.length_squared() >= 1.05
	var stride := sin(sim.surveyor_stride) if sim.surveyor_walking else 0.0
	person.position = sim.level.on_floor(sim.surveyor_at, sim.surveyor_lift + absf(stride) * 0.026 - 0.27 * crouch)
	var facing := atan2(sim.surveyor_facing.x, sim.surveyor_facing.y)
	person.rotation.y = lerp_angle(person.rotation.y, facing, 1.0 if dt == 0.0 else 1.0 - exp(-dt * 9.0))
	person.rotation.x = 0.17 * crouch
	helmet.rotation.x = -0.11 * crouch
	var greeting := 0.0
	var raised_lamp := float(signalling)
	if waving:
		greeting = smoothstep(0.0, 0.60, sim.greeting_time)
		raised_lamp = 1.0 - greeting
	elif sim.rescue == Sim.Rescue.DESCEND:
		greeting = 1.0 - smoothstep(0.0, 0.60, sim.greeting_time)
	lamp_arm.rotation.z = lerpf(0.48, -1.46, raised_lamp)
	wave_arm.rotation.z = lerpf(-0.68, 1.58 + 0.27 * sin(sim.greeting_time * 9.0), greeting)
	left_leg.rotation.x = 0.48 * stride - 0.92 * crouch
	right_leg.rotation.x = -0.48 * stride - 0.92 * crouch
	left_shin.rotation.x = maxf(0.0, -stride) * 0.65 + 1.65 * crouch
	right_shin.rotation.x = maxf(0.0, stride) * 0.65 + 1.65 * crouch
	lamp_arm.rotation.x = -0.29 * stride
	wave_arm.rotation.x = 0.29 * stride
	var answer := SignalLight.flashes(sim.time, true) if signalling else 0.0
	hand_lamp.scale = Vector3.ONE * lerpf(0.12, 1.85, answer)
	radio_light.scale = Vector3.ONE * (1.0 + SignalLight.flashes(sim.time) if sim.rescue <= Sim.Rescue.TRANSMIT else 0.20)
