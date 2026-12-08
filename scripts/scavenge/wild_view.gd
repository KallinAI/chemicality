extends Node3D
## Field companions share articulated anatomical rigs. Species pigment, markings, and scale
## follow their field-guide art. Local forward is -Z.

const SKIN = preload("res://assets/art/scavenge/wild-skin.gdshader")
const SCULPT_SKIN = preload("res://assets/art/scavenge/field-creature.gdshader")
const SCULPTS := {
	"Li": "cinderkit", "Na": "brineback", "Mg": "glimmermoth", "Ti": "anvilwing",
	"Ne": "lanternray", "Cf": "fissionhorn-cf",
}
const ANATOMY := {"bird": "bird", "jelly": "jelly", "beetle": "beetle", "serpent": "serpent",
	"crystal": "crystal", "orb": "orb", "crawler": "stag", "blob": "slug"}
const SHAPES := {
	"voidbell": ["Og"], "phaseorb": ["Cn"], "etchweaver": ["Ts"], "flashquake": ["Fr"], "tracewing": ["Tc"],
	"fox": ["Kr","Ir","Pd","Gr","Pu","Dm"], "hare": ["Rb","Ge"], "ram": ["K","Sm","Ta","Np"],
	"stag": ["Sr","Dy","Nb"], "ferret": ["Cu","O","Nt"], "turtle": ["Ca","Hf","Pb","Hs"],
	"pangolin": ["Fe","Zr","Fm","Mc"], "crab": ["B","Sc","Si","Ds"], "toad": ["Cl","Br","Ba","Cs","U","I"],
	"cap": ["Sb","Th","Pm","Bk","Md"], "ray": ["He"], "whale": ["Xe"], "moth": ["Po","Ga"],
}
const PALETTES = preload("res://data/field_pigments.json")

const Level = preload("res://scripts/scavenge/level.gd")
var level: Level
var skin := ShaderMaterial.new()
var rig: Node3D
var joints: Array[MeshInstance3D] = []
var family: String
var last_pos: Vector2
var stride := 0.0
var gait := 0.0
var first := true
var facing := 0.0


func _init(model: Dictionary, at: Vector2, ground: Level) -> void:
	level = ground
	var id := String(model["id"])
	var look: Dictionary = model["look"]
	family = ANATOMY.get(look["body"], "beetle")
	for shape: String in SHAPES:
		if id in SHAPES[shape]:
			family = shape
			break
	family = SCULPTS.get(id, family)
	var packed := load("res://assets/art/scavenge/field/wild-%s.glb" % family) as PackedScene
	rig = packed.instantiate()
	last_pos = at
	var size := clampf(float(look.get("size", 1.0)), 0.78, 1.32)
	if String(model["rarity"]) == "legendary":
		size *= 1.16
	rig.scale = Vector3.ONE * size * 1.19
	add_child(rig)
	if SCULPTS.has(id):
		skin.shader = SCULPT_SKIN
		skin.set_shader_parameter("flame_tail", id == "Li")
		skin.set_shader_parameter("swimming_disc", id == "Ne")
		skin.set_shader_parameter("fur", id in ["Li", "Cf", "Mg"])
		skin.set_shader_parameter("amphibian", id == "Na")
		skin.set_shader_parameter("surface_detail", preload("res://assets/art/scavenge/armor-wear-v1.png"))
		skin.set_shader_parameter("hide_roughness", {"Li": 0.90, "Na": 0.57, "Ne": 0.48, "Ti": 0.49}.get(id, 0.80))
		skin.set_shader_parameter("hide_metallic", 0.36 if id == "Ti" else 0.0)
	else:
		skin.shader = SKIN
		var colors: Array = PALETTES.data.get(id, [Game.type_color(model["class"]),Color("#ded0bd"),Color("#d5b277")])
		skin.set_shader_parameter("hide", Color(colors[0]))
		skin.set_shader_parameter("belly", Color(colors[1]))
		skin.set_shader_parameter("crest", Color(colors[2]))
		skin.set_shader_parameter("marking", ["stripes","spots","rings"].find(look.get("pattern","spots")))
		skin.set_shader_parameter("fur",family in ["fox","hare","ferret","ram","stag","bird","moth","tracewing"])
		skin.set_shader_parameter("abyssal",family == "voidbell")
		skin.set_shader_parameter("phase", float(id.hash() % 103) * 0.117)
	skin.set_shader_parameter("coat",preload("res://assets/art/scavenge/field/guard-hair.jpg"))
	for piece: MeshInstance3D in rig.find_children("*","MeshInstance3D",true,false):
		piece.material_override = skin
		if piece.name != &"Body":
			joints.append(piece)
	var shadow := preload("res://scripts/scavenge/terrain.gd").ground_light(Vector2.ZERO, size * 0.52, Color(0.04,0.03,0.05,0.76), false)
	add_child(shadow)


func pose(at: Vector2, observer: Vector2, time: float, dt: float, startled: float, greeting: float, calmed: bool) -> void:
	skin.set_shader_parameter("companion", calmed)
	var delta := at - last_pos
	last_pos = at
	position = level.on_floor(at)
	var moving := delta.length_squared() > 0.000001
	gait = move_toward(gait, 1.0 if moving else 0.0, dt * 7.0)
	stride += delta.length() * 11.0
	var heading := delta if moving else observer - at
	if heading.length_squared() > 0.00001:
		var angle := atan2(-heading.x, -heading.y)
		# Let the animal notice the player, then settle. Orbiting it still reveals its flanks.
		if first:
			facing = angle + 0.65
		elif moving or startled > 0.0 or greeting > 0.0:
			facing = rotate_toward(facing, angle, dt * (4.6 if moving else 1.9))
	basis = level.floor_basis(at) * Basis(Vector3.UP,facing)
	first = false
	var flight := family in ["moth","bird","ray","whale","jelly","orb","voidbell","phaseorb","tracewing","glimmermoth","lanternray","anvilwing"]
	rig.position.y = (0.16 + sin(time*2.4)*0.048 if flight else 0.0) + gait*absf(sin(stride))*0.042 + sin(PI*greeting)*0.13
	rig.rotation.x = startled * -0.085
	for joint in joints:
		var label := String(joint.name)
		if label.begins_with("Leg"):
			var odd := (label.ends_with("1") != label.contains("L"))
			joint.rotation.x = sin(stride + (PI if odd else 0.0)) * gait * 0.48
		elif label.begins_with("Wing"):
			var beat := sin(time*(6.9 if family in ["moth","glimmermoth"] else 3.7) + gait) * (0.22 + startled*0.19)
			joint.rotation.z = (beat + 0.08) * (-1.0 if label.ends_with("L") else 1.0)
		elif label.begins_with("Tendril"):
			joint.rotation.z = sin(time*2.9 + label.to_int()*0.88) * 0.15
		elif label == "Lure":
			joint.rotation.z = sin(time * 2.2) * 0.09
		elif label == "Tail":
			joint.rotation.y = sin(time*3.2 + gait) * (0.17 + gait*0.13)
		elif label == "Orbit":
			joint.rotation.y = time * 0.68
		elif label == "Head":
			joint.rotation.z = sin(time*1.4)*0.035 + sin(greeting*PI)*0.22
			joint.rotation.y = sin(time*1.24)*0.10
