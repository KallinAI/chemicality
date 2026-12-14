extends Node3D
## Each hand prop has its own silhouette and a light contact authored in model space.
const Sim = preload("res://scripts/scavenge/sim.gd")
const FINISH = preload("res://assets/art/scavenge/flight-finish.gdshader")
const WeaponArt = preload("res://scripts/scavenge/weapon_art.gd")
const MODELS := {
	"arc": preload("res://assets/art/scavenge/field/flight-arc.glb"),
	"ferrite": preload("res://assets/art/scavenge/field/flight-ferrite.glb"),
	"neon": preload("res://assets/art/scavenge/field/flight-neon.glb"),
	"cinder": preload("res://assets/art/scavenge/field/flight-cinder.glb")
}

var port: Node3D
var rotor: Node3D
var pack: Node3D
var slot: Vector3
var glow := ShaderMaterial.new()
var heart: Node3D
var petals: Array[Node3D] = []
var magma: ShaderMaterial
var _opening := -1.0


func _init(kind: String) -> void:
	var model := MODELS[kind].instantiate() as Node3D
	add_child(model)
	port = model.find_child("Port", true, false)
	if kind == "neon":
		var disc: Node3D = model.find_child("Disc", true, false)
		disc.position = Vector3(0, 0.076, -0.19)
		disc.rotation.x = -0.93
		rotor = disc.get_node("Orbit")
	elif kind == "ferrite":
		pack = model.find_child("Crystal", true, false)
		slot = pack.position
	elif kind == "cinder":
		heart = model.find_child("Heart", true, false)
		for i in 10:
			petals.append(model.find_child("Petal%d" % i, true, false))
		magma = ShaderMaterial.new()
		magma.shader = FINISH
		magma.set_shader_parameter("molten", true)
		magma.set_shader_parameter("wear", preload("res://assets/art/scavenge/armor-wear-v1.png"))
	var metal := ShaderMaterial.new()
	for mat in [metal, glow]:
		mat.shader = FINISH
		if kind != "cinder":
			mat.set_shader_parameter("painting", WeaponArt.MODELS[kind].texture)
		mat.set_shader_parameter("wear", preload("res://assets/art/scavenge/armor-wear-v1.png"))
	glow.set_shader_parameter("luminous", true)
	for part: MeshInstance3D in model.find_children("*", "MeshInstance3D", true, false):
		for i in part.mesh.get_surface_count():
			var material := part.mesh.surface_get_material(i)
			var finish := glow if material.resource_name == "signal" else metal
			part.set_surface_override_material(i, magma if material.resource_name == "magma" else finish)


func open_bloom(opening: float) -> void:
	if is_equal_approx(opening, _opening):
		return
	_opening = opening
	for i in petals.size():
		var theta := TAU * i / petals.size()
		var hinge := Vector3(sin(theta), 0.0, -cos(theta))
		var folded := -1.02 if i % 2 == 0 else -0.75
		var travel := opening if i % 2 == 0 else smoothstep(0.0, 0.92, opening)
		petals[i].basis = Basis(hinge, lerpf(folded, 0.54, travel))
	var charge := smoothstep(0.05, 0.70, opening)
	heart.scale = Vector3.ONE * (0.36 + 0.64 * charge)
	heart.position.y = lerpf(0.073, 0.157, charge)
	magma.set_shader_parameter("energy", 0.38 + 0.93 * opening)
	glow.set_shader_parameter("energy", 0.14 + opening * 1.08)


func animate(sim: Sim, recoil: float, spin: float) -> void:
	if rotor != null:
		rotor.rotation.z = spin
	var phase := sim.reload_progress()
	if heart != null:
		open_bloom(WeaponArt.bloom_opening(recoil, phase))
		return
	if pack != null:
		var out := smoothstep(WeaponArt.RELEASE, WeaponArt.PICKUP, phase)
		var inward := smoothstep(WeaponArt.PICKUP + 0.04, WeaponArt.SEAT, phase)
		var lift := out - inward
		pack.position = slot + Vector3(-0.17, 0.072, 0.095) * lift
		pack.rotation.x = lift * 0.46
		pack.visible = lift < 0.965
	var depleted := smoothstep(0.10, 0.25, phase) * (1.0 - smoothstep(0.62, 0.84, phase))
	glow.set_shader_parameter("energy", (1.0 - depleted) * (0.83 + 0.47 * recoil + sim.spool * 0.20))
	glow.set_shader_parameter("heat", sim.heat)
