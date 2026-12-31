extends RefCounted
## The shop selection sets both the weapon profile and its visible barrel.
const Art = preload("res://scripts/stages/landmarks.gd")
const NAMES = ["Arc Pistol", "Storm Coil", "Glass Rifle", "Ember Scattergun"]
const TIPS = ["Steady fire", "Chains between enemies", "Aim for weak spots", "Seven shots at close range"]
const TINT = [Color("#77dfef"), Color("#55efac"), Color("#ae9bff"), Color("#ff8848")]
const PROFILES = [
	{},
	{
		"damage": 8.0,
		"cooldown": .14,
		"heat_per_shot": .06,
		"stagger": .06,
		"knockback": .09,
		"arc_range": 6.25,
		"arc_share": .8
	},
	{"damage": 34.0, "cooldown": .72, "heat_per_shot": .23, "weak_mult": 3.3, "cool_delay": .58, "knockback": .68},
	{"damage": 16.0, "cooldown": .71, "heat_per_shot": .27, "cool_delay": .59, "spread": .065, "knockback": .48}
]
const IRON = Color("#243743")
const BRASS = Color("#ba8055")
var art = Art.new()
var stock: Dictionary
var walk_speed: float
var mount
var muzzle
var gun = 0


func fit_weapon(w, index):
	var s = w.sim
	# Make the equipped weapon and upgrades local to this attempt.
	s.cfg = s.cfg.duplicate()
	s.cfg.player = s.cfg.player.duplicate()
	walk_speed = s.cfg.player.speed
	stock = s.cfg.pistol.duplicate()
	muzzle = w.field.pilot.port.position
	equip(w, index)


func equip(w, index):
	gun = index
	w.sim.cfg.pistol = stock.merged(PROFILES[index], true)
	var pilot = w.field.pilot
	if is_instance_valid(mount):
		mount.hide()
		mount.queue_free()
	pilot.port.position = muzzle
	if index == 0:
		return
	mount = Node3D.new()
	pilot.pistol.add_child(mount)
	mount.position = Vector3(0, .078, -.18)
	var length = barrel(mount, index)
	pilot.port.position.z = mount.position.z - length


func barrel(parent, index):
	var color = TINT[index]
	var length = [.18, .37, .68, .32][index]
	var axis = Vector3(PI / 2, 0, 0)
	art.piece(parent, "beam", Vector3(0, 0, -.09), Vector3(.16, .15, .28), IRON)
	if index == 1:
		art.piece(parent, "post", Vector3(0, 0, -.23), Vector3(.15, .28, .15), IRON, 0, axis)
		for i in 5:
			art.piece(parent, "hoop", Vector3(0, 0, -.12 - .052 * i), Vector3.ONE * .205, color, 1.1, axis)
	elif index == 2:
		art.piece(parent, "beam", Vector3(0, 0, -.38), Vector3(.1, .1, .59), IRON)
		art.piece(parent, "post", Vector3(0, .12, -.08), Vector3(.106, .29, .106), BRASS, 0, axis)
		art.piece(parent, "post", Vector3(0, .12, .07), Vector3(.089, .015, .089), color, .85, axis)
		for side in [-1, 1]:
			art.piece(parent, "beam", Vector3(.053 * side, 0, -.42), Vector3(.02, .034, .42), color, .8)
	else:
		for side in [-1, 1]:
			art.piece(parent, "post", Vector3(.078 * side, .018, -.15), Vector3(.14, .34, .14), IRON, 0, axis)
			for z in [-.21, -.29]:
				art.piece(parent, "hoop", Vector3(.078 * side, .018, z), Vector3.ONE * .175, color, .96, axis)
		art.piece(parent, "beam", Vector3(0, -.084, -.15), Vector3(.27, .06, .19), BRASS)
	return length
