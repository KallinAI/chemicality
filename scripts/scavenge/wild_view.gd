extends Node3D
## Field companions share articulated anatomical rigs. Species pigment, markings, and scale
## follow their field-guide art. Local forward is -Z.

const SKIN = preload("res://assets/art/scavenge/wild-skin.gdshader")
const SCULPT_SKIN = preload("res://assets/art/scavenge/field-creature.gdshader")
const SCULPTS := {
	"Li": "cinderkit", "Na": "brineback", "Mg": "glimmermoth", "Ti": "anvilwing",
	"Ne": "lanternray", "Cf": "fissionhorn-cf",
	"K": "kettlehorn", "Ca": "chalkshell", "Fe": "lodestone", "B": "prismite",
	"Ge": "echohare", "Si": "glassweaver", "Cs": "sunbelly", "Cl": "mireling",
	"I": "sporefin", "Xe": "starwhale",
	"Sr": "rosemane", "Ba": "bellroot", "Cu": "coppercoil", "Nt": "needletail",
	"Fu": "buckyorb", "Pu": "fissioncub", "Gr": "sootling", "Dm": "crownfang",
	"Kr": "miragefox", "Th": "embercap", "U": "glowmoss", "F": "vipersprig",
	"Au": "auricrow", "Po": "witherwing", "Br": "bogpuffer", "Sb": "hexcap",
	"Ar": "dreamdrift", "H": "puffjack", "Be": "flashquill", "Al": "foilback",
	"He": "floatfin", "N": "frostgill", "O": "cinderlung", "P": "wickspine",
	"S": "sulfurrow", "Sc": "clipclaw", "V": "forkcrest", "Cr": "chrometail",
	"Mn": "rattlelink", "Co": "blueplume", "Ni": "shieldpecker", "Zn": "flakejaw",
	"Ga": "meltmidge", "As": "veiladder", "Se": "sunlens", "Rb": "fusehare",
	"Y": "longfeather", "Zr": "zirconback", "Nb": "arcantler", "Mo": "milljaw",
	"Tc": "tracewing-tc", "Ru": "forkfin", "Rh": "mirrormantle", "Pd": "sievekit",
	"Ag": "silverswift", "Cd": "duskrail", "In": "indiglow", "Sn": "tinskip",
	"Te": "signalspindle", "La": "lensling", "Ce": "sparkplow", "Pr": "prismjay",
	"Nd": "magnetmaw", "Pm": "lanternmold", "Sm": "hammerhoof", "Eu": "redbeacon",
	"Gd": "scanwing", "Tb": "verdantick", "Dy": "dynamoose", "Ho": "coilharp",
	"Er": "fiberfin", "Tm": "threadseer", "Yb": "quickquill", "Lu": "brightfinder",
	"Hf": "platemole", "Ta": "guardhorn", "W": "anvilneedle", "Re": "rhenowl",
	"Os": "gravityshell", "Ir": "splinterlynx", "Pt": "catalyss", "Hg": "mirrorpool",
	"Tl": "veilslug", "Pb": "leadfoot", "Bi": "stepglass", "At": "etchfang",
	"Rn": "mistbell", "Fr": "flashquake-fr", "Ra": "radialume", "Ac": "blueghost",
	"Pa": "thinstreak", "Np": "siltbeast", "Am": "meterling",
	"Cm": "mossrelay", "Bk": "junctioncap", "Es": "afterbolt", "Fm": "cradlegrub",
	"Md": "endcap", "No": "pulsarling", "Lr": "lockflare", "Rf": "railshear",
	"Db": "twinrail", "Sg": "keelspire", "Bh": "shieldchime", "Hs": "crushshell",
	"Mt": "escortbane", "Ds": "deepstrike", "Rg": "raystalk", "Cn": "phaseorb-cn",
	"Nh": "backflash", "Fl": "heavygleam", "Mc": "staggercrag", "Lv": "facetgale",
	"Ts": "etchweaver-ts", "Og": "voidbell-og",
}
const HIDE_ROUGHNESS := {
	"Li": 0.90, "Na": 0.57, "Ne": 0.48, "Ti": 0.49, "Fe": 0.53, "Xe": 0.56,
	"Cs": 0.59, "I": 0.57, "Si": 0.32, "B": 0.46, "H": 0.42, "Ar": 0.41,
	"Sc": 0.70, "Mn": 0.70, "As": 0.55, "Ga": 0.28, "He": 0.42, "N": 0.57, "Cr": 0.46, "Se": 0.48,
	"Cu": 0.70, "Br": 0.64, "U": 0.61, "F": 0.57, "Fu": 0.54, "Au": 0.55,
	"Cd": 0.68, "In": 0.48, "Sn": 0.65, "Te": 0.56, "La": 0.44,
	"Eu": 0.56, "Tb": 0.44, "Ho": 0.64,
	"Ac": 0.42, "Ra": 0.64, "Lu": 0.47, "Tm": 0.51, "Hg": 0.29, "Tl": 0.49, "At": 0.53,
	"No": 0.46, "Bh": 0.52, "Rf": 0.52, "Rg": 0.50, "Cn": 0.42,
	"Fl": 0.42, "Lv": 0.65, "Ts": 0.51, "Og": 0.47,
}
const ANATOMY := {"bird": "bird", "jelly": "jelly", "beetle": "beetle", "serpent": "serpent",
	"crystal": "crystal", "orb": "orb", "crawler": "stag", "blob": "slug"}
const SHAPES := {
	"voidbell": ["Og"], "phaseorb": ["Cn"], "etchweaver": ["Ts"], "flashquake": ["Fr"], "tracewing": ["Tc"],
	"fox": ["Ir","Pd"], "hare": ["Rb"], "ram": ["Sm","Ta","Np"],
	"stag": ["Dy","Nb"], "ferret": ["O"], "turtle": ["Hf","Pb","Hs"],
	"pangolin": ["Zr","Fm","Mc"], "crab": ["Sc","Ds"],
	"cap": ["Pm","Bk","Md"], "ray": ["He"], "moth": ["Ga"],
}
const PALETTES = preload("res://data/field_pigments.json")

const Level = preload("res://scripts/scavenge/level.gd")
# The companion comes back every chapter. Keep the two rigs used last, newest at the end.
const RECENT_RIGS := 2
static var _recent_rigs: Dictionary[String, PackedScene] = {}
var level: Level
var skin := ShaderMaterial.new()
var rig: Node3D
var rest_scale := 1.0
var joints: Array[MeshInstance3D] = []
var family: String
var eager := false
var deliberate := false
var last_pos: Vector2
var stride := 0.0
var gait := 0.0
var first := true
var facing := 0.0
# How each animated joint moves, read from its name on the first pose, and what the rig
# was last given, so a pose only writes what changed.
enum Move {LEG, HEAD, TENDRIL, TAIL, WING_BEAT, WING_LIFT, WING_SHIVER, EAR, FLIPPER, CLAW, NECK, MANDIBLE, CAP, LURE, WHALE_TAIL, ORBIT}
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
var _calmed := false
var _faced := NAN
var _lift := NAN
var _flinch := NAN
var _leg_stride := NAN
var _leg_gait := NAN
var _cast_joint: MeshInstance3D
var _cast_point: Vector3
var brace := 0.0
var spring_out := 0.0
var echo_posture := 0.0
var _heat := 0.0


## The rig a creature wears in the field. Callers can ask before building a view, so the
## browser build can fetch that one model first (wild_packs.gd).
static func family_of(model: Dictionary) -> String:
	var id := String(model["id"])
	var shared: String = ANATOMY.get(model["look"]["body"], "beetle")
	for shape: String in SHAPES:
		if id in SHAPES[shape]:
			shared = shape
			break
	return SCULPTS.get(id, shared)


func _init(model: Dictionary, at: Vector2, ground: Level, equipped := false) -> void:
	level = ground
	var id := String(model["id"])
	var look: Dictionary = model["look"]
	eager = look.get("motion") in ["pounce", "flutter"]
	deliberate = look.get("motion") in ["stomp", "coil"]
	family = family_of(model)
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
	if String(model["rarity"]) == "legendary":
		size *= 1.16
	rest_scale = minf(size * 0.88, 0.94) if equipped else size * 1.19
	rig.scale = Vector3.ONE * rest_scale
	add_child(rig)
	if SCULPTS.has(id):
		skin.shader = SCULPT_SKIN
		skin.set_shader_parameter("flame_tail", id == "Li")
		skin.set_shader_parameter("swimming_disc", id == "Ne")
		skin.set_shader_parameter("pearl", id in ["H", "Ar", "He", "As", "Se", "Te", "La", "Tb", "Eu", "Lu", "Rn", "Er", "No", "Bh", "Cn", "Fl", "Og"])
		skin.set_shader_parameter("fur", id in ["Li", "Cf", "Mg", "Ge", "K", "Sr", "Cu", "Nt", "Pu", "Gr", "Dm", "Kr", "Po", "Rb", "Nb", "Pd", "Dy", "Sm", "Ta", "Ir", "Np", "Bi", "Ds"])
		skin.set_shader_parameter("amphibian", id in ["Na", "Cs", "Cl", "I", "U", "Br", "F", "In", "Pm", "Tl", "At", "Ts"])
		skin.set_shader_parameter("surface_detail", preload("res://assets/art/scavenge/armor-wear-v1.png"))
		skin.set_shader_parameter("hide_roughness", HIDE_ROUGHNESS.get(id, 0.80))
		skin.set_shader_parameter("hide_metallic", 0.36 if id in ["Ti", "Fe", "Fu"] else 0.0)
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
	var source := &"Lure" if family == "lanternray" else &"Head"
	for piece: MeshInstance3D in rig.find_children("*","MeshInstance3D",true,false):
		piece.material_override = skin
		if piece.name != &"Body":
			joints.append(piece)
		if equipped and (piece.name == source or (piece.name == &"Body" and _cast_joint == null)):
			_cast_joint = piece
	if equipped:
		# Local points on the mouths of the two starters and the third's lantern.
		# Rigs without a head project from the front of the mantle.
		var bounds := _cast_joint.get_aabb()
		_cast_point = Vector3(0, bounds.position.y + bounds.size.y * 0.42, bounds.position.z - 0.01)
		match family:
			"cinderkit": _cast_point = Vector3(0, 0.071, -0.365)
			"brineback": _cast_point = Vector3(0, 0.041, -0.301)
			"lanternray": _cast_point = Vector3(0.151, 0.225, -0.332)
			"anvilwing": _cast_point = Vector3(0, 0.018, -0.312)
	var shadow := preload("res://scripts/scavenge/terrain.gd").ground_light(Vector2.ZERO, size * 0.52, Color(0.04,0.03,0.05,0.76), false)
	add_child(shadow)


func cast_origin() -> Vector3:
	return _cast_joint.to_global(_cast_point)


func greeting_phase(seconds: float) -> float:
	if eager and seconds >= 0.35 and seconds < 0.72:
		return (seconds - 0.35) / 0.37
	var duration := 0.30 if eager else (0.72 if deliberate else 0.48)
	return seconds / duration if seconds >= 0 and seconds < duration else 0.0


func pose(at: Vector2, observer: Vector2, time: float, dt: float, startled: float, greeting: float, calmed: bool, aiming := false) -> void:
	if first:
		_plan_motion()
	if first or calmed != _calmed:
		_calmed = calmed
		skin.set_shader_parameter("companion", calmed)
	var delta := at - last_pos
	last_pos = at
	var moving := delta.length_squared() > 0.000001
	gait = move_toward(gait, 1.0 if moving else 0.0, dt * 7.0)
	stride += delta.length() * 11.0
	var interest := (1.0 - smoothstep(2.2, 6.5, at.distance_to(observer))) * (1.0 - gait) if not calmed else 0.0
	var heading := observer - at if aiming or not moving else delta
	if heading.length_squared() > 0.00001:
		var angle := atan2(-heading.x, -heading.y)
		# Let the animal notice the player, then settle. Orbiting it still reveals its flanks.
		if aiming:
			facing = rotate_toward(facing, angle, dt * (22.0 if brace > 0.0 else 13.0))
		elif first:
			facing = angle + 0.65
		elif moving or startled > 0.0 or greeting > 0.0 or interest > 0.1:
			facing = rotate_toward(facing, angle, dt * (4.6 if moving else 1.9))
	# The footing follows only where the animal stands and faces, so a still one keeps its own.
	if first or delta != Vector2.ZERO or facing != _faced:
		_faced = facing
		transform = Transform3D(level.floor_basis(at) * Basis(Vector3.UP,facing), level.on_floor(at))
	first = false
	# A crouch during interference and an upward glance during the reply.
	# Keep the launch pose in control of the muzzle while the companion is casting.
	var echo := echo_posture * (1.0 - maxf(brace, spring_out))
	var cower := maxf(0.0, -echo)
	startled = maxf(startled, cower)
	var lift := (0.16 + sin(time*2.4)*0.048 if _flies else 0.0) + gait*absf(sin(stride))*0.042 + sin(PI*greeting) * (0.035 if deliberate else 0.13)
	lift += (0.115 if _flies else 0.057) * spring_out - 0.038 * brace + echo * (0.13 if _flies else 0.045)
	if lift != _lift:
		_lift = lift
		rig.position.y = lift
	var flinch := startled * -0.085 + interest * (0.10 + 0.028 * sin(time * 3.1))
	flinch += spring_out * 0.081 - brace * 0.095 + echo * 0.125
	if deliberate and greeting > 0.0:
		flinch -= sin(PI*greeting) * 0.18
	if flinch != _flinch:
		_flinch = flinch
		rig.rotation.x = flinch
	if _cast_joint != null and skin.shader == SCULPT_SKIN:
		var heat := maxf(brace, spring_out * 0.68)
		if _heat != heat:
			_heat = heat
			skin.set_shader_parameter("cast_heat", heat)
	if _breathes:
		var pulse := sin(time * 2.4) * 0.039
		rig.scale = Vector3(1.0 + pulse, 1.0 - pulse, 1.0 + pulse) * rest_scale
	if _hops:
		var spring := maxf(0.0, sin(stride)) * gait
		rig.position.y += spring * 0.095
		rig.rotation.x -= spring * 0.10
		# The hop is added to what the rig holds, so the next pose sets both again.
		_lift = NAN
		_flinch = NAN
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
			var pitch := rest.x + interest * 0.13 - brace * 0.22 + spring_out * 0.14 + echo * 0.32
			var look := 1.0 - maxf(brace, spring_out)
			joint.rotation = Vector3(pitch, sin(time*1.24)*0.10 * look, sin(time*1.4)*0.035 + sin(greeting*PI)*0.22 + interest * 0.17 + cower * sin(time * 27.0) * 0.13)
		elif move == Move.TENDRIL:
			joint.rotation = Vector3(rest.x, rest.y, sin(time*2.9 + _offsets[index]) * 0.15)
		elif move == Move.TAIL:
			joint.rotation = Vector3(rest.x + 0.26 * brace - 0.33 * spring_out - echo * 0.30, sin(time*3.2 + gait) * (0.17 + gait*0.13), rest.z)
		elif move == Move.WING_BEAT:
			var beat := sin(time*_wing_rate + gait) * (0.22 + startled*0.19) + 0.38 * brace - 0.46 * spring_out
			joint.rotation = Vector3(rest.x, rest.y, (beat + 0.08) * _sides[index])
		elif move == Move.WING_LIFT:
			# Folded flight feathers open briefly on a hop or when startled.
			var spread := 0.21 * sin(greeting * PI) + interest * 0.075 + 0.023 * sin(time * 2.2) + 0.14 * gait * absf(sin(stride)) + 0.32 * startled + 0.48 * spring_out
			joint.rotation = Vector3(rest.x, rest.y, spread * _sides[index])
		elif move == Move.WING_SHIVER:
			var shiver := 0.035 * sin(time * 3.1) + startled * 0.10
			joint.rotation = Vector3(rest.x, rest.y, shiver * _sides[index])
		elif move == Move.EAR:
			var listen := sin(time * 2.6 + _offsets[index])
			var twitch := pow(maxf(0.0, listen), 8.0) * interest
			joint.rotation = Vector3(listen * 0.05 - startled * 0.18 + twitch * 0.31 + echo * 0.34, rest.y, rest.z)
		elif move == Move.FLIPPER:
			joint.rotation = Vector3(rest.x, rest.y, sin(time * 1.85 + gait) * 0.17 * _sides[index])
		elif move == Move.CLAW:
			joint.rotation = Vector3(sin(time * 2.1) * 0.05 - startled * 0.22, rest.y, rest.z)
		elif move == Move.NECK:
			joint.rotation = Vector3(rest.x, sin(time * 1.15) * 0.09, sin(time * 1.5 + gait) * 0.10)
		elif move == Move.MANDIBLE:
			var gape := sin(time * 2.7) * 0.055 + startled * 0.19
			joint.rotation = Vector3(rest.x, gape * _sides[index], rest.z)
		elif move == Move.CAP:
			joint.rotation = Vector3(rest.x, rest.y, sin(time * 2.4 + gait) * (0.035 + gait * 0.06))
		elif move == Move.LURE:
			joint.rotation = Vector3(rest.x + 0.22 * brace - 0.26 * spring_out - echo * 0.38, rest.y, sin(time * 2.2) * 0.09)
		elif move == Move.WHALE_TAIL:
			joint.rotation = Vector3(sin(time * 1.85 + gait) * (0.16 + gait * 0.12), rest.y, rest.z)
		else:
			joint.rotation = Vector3(rest.x, time * 0.68, rest.z)


## Sort the family and its joints by how they move. Neither changes once the rig is built.
func _plan_motion() -> void:
	_flies = family in ["moth","bird","ray","starwhale","jelly","orb","voidbell","phaseorb","tracewing","glimmermoth","lanternray","anvilwing",
		"auricrow","witherwing","bogpuffer","dreamdrift","puffjack","floatfin","sunlens","lensling","verdantick","tracewing-tc","magnetmaw",
		"fiberfin","brightfinder","anvilneedle","rhenowl","mirrorpool","mistbell","blueghost","thinstreak","meterling",
		"afterbolt","pulsarling","railshear","twinrail","shieldchime","raystalk","phaseorb-cn","etchweaver-ts","voidbell-og"]
	_breathes = family in ["dreamdrift", "puffjack", "floatfin", "lensling", "verdantick", "mirrorpool", "mistbell", "blueghost", "pulsarling", "shieldchime", "heavygleam", "voidbell-og"]
	_hops = family == "fusehare"
	_weaves = family in ["frostgill", "chrometail", "veiladder", "forkfin", "coilharp", "fiberfin", "catalyss", "etchfang", "thinstreak", "railshear", "etchweaver-ts"]
	_wing_rate = 6.9 if family in ["moth","glimmermoth","witherwing"] else 3.7
	var wings := Move.WING_BEAT
	if family in ["mirrormantle", "threadseer"]:
		wings = Move.WING_SHIVER
	elif family in ["longfeather", "blueplume", "forkcrest", "shieldpecker", "prismjay", "scanwing", "silverswift", "quickquill", "escortbane", "facetgale"]:
		wings = Move.WING_LIFT
	for joint in joints:
		var label := String(joint.name)
		var move := Move.LEG
		var offset := 0.0
		if label.begins_with("Leg"):
			var odd := (label.right(1).to_int() % 2 == 1) != label.begins_with("LegL")
			offset = PI if odd else 0.0
		elif label.begins_with("Wing"):
			move = wings
		elif label.begins_with("Tendril"):
			move = Move.TENDRIL
			offset = label.to_int()*0.88
		elif label.begins_with("Ear"):
			move = Move.EAR
			offset = 0.8 if label.ends_with("L") else 0.0
		elif label.begins_with("Claw"):
			move = Move.CLAW
		elif label.begins_with("Flipper"):
			move = Move.FLIPPER
		elif label.begins_with("Mandible"):
			move = Move.MANDIBLE
		elif label == "Neck":
			move = Move.NECK
		elif label == "Cap":
			move = Move.CAP
		elif label == "Lure":
			move = Move.LURE
		elif label == "Tail":
			move = Move.WHALE_TAIL if family == "starwhale" else Move.TAIL
		elif label == "Orbit":
			move = Move.ORBIT
		elif label == "Head":
			move = Move.HEAD
		else:
			continue
		_movers.append(joint)
		_moves.append(move)
		_sides.append(-1.0 if label.ends_with("L") else 1.0)
		_offsets.append(offset)
		_rests.append(joint.rotation)
