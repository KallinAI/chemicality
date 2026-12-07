extends RefCounted
## Registration points on the first-person paintings. The bore and rear sight
## define the line to the crosshair even as each sized chassis sways or recoils.
const MODELS := {
	"arc": {
		"texture": preload("res://assets/art/scavenge/arc-pistol-v3.png"),
		"muzzle": Vector2(0.125, 0.056), "rear": Vector2(0.500, 0.325),
		"vents": [Vector2(0.355, 0.249), Vector2(0.547, 0.254)],
		"height": 156.0, "offset": 71.0, "kick": 7.0, "flash": 0.11,
	},
	"ferrite": {
		"texture": preload("res://assets/art/scavenge/ferrite-rail-v1.webp"),
		"muzzle": Vector2(0.027, 0.089), "rear": Vector2(0.815, 0.476),
		"vents": [Vector2(0.330, 0.244), Vector2(0.531, 0.417)],
		"height": 211.0, "offset": 65.0, "kick": 12.0, "flash": 0.11,
	},
	"neon": {
		"texture": preload("res://assets/art/scavenge/neon-cyclotron-v1.webp"),
		"muzzle": Vector2(0.437, 0.351), "rear": Vector2(0.745, 0.693),
		"vents": [Vector2(0.27, 0.43), Vector2(0.55, 0.56)],
		"height": 191.0, "offset": 123.0, "kick": 3.6, "flash": 0.071,
	},
	"cinder": {
		"texture": preload("res://assets/art/scavenge/cinder-scattergun-v1.webp"),
		"muzzle": Vector2(0.055, 0.22), "rear": Vector2(0.782, 0.555),
		"vents": [Vector2(0.449, 0.282), Vector2(0.421, 0.409)],
		"height": 208.0, "offset": 81.0, "kick": 14.0, "flash": 0.12,
	},
}
