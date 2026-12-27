extends RefCounted

const SKY = preload("res://assets/art/scavenge/expedition-sky.gdshader")
const STARS = preload("res://assets/art/scavenge/night-sky-v1.png")
const CLOUDS = preload("res://assets/art/scavenge/field/high-clouds.jpg")
const AZIMUTH := -37.0
const ELEVATION := [21.0, 41.0, 18.0, 16.0, 15.0, 29.0, 13.0, 24.0]
const ROCK_COLORS := [
	Color("#b58c6b"), Color("#b4aa8f"), Color("#ac6950"), Color("#827598"),
	Color("#50677e"), Color("#59857a"), Color("#8a6996"), Color("#95935f"),
]
const SKYLIGHT := ["83c2dc", "74add1", "759ecc", "8095db", "98c2f6", "68bfc0", "a396d9", "b6ad80"]
const ATMOSPHERE := ["#087da0", "#134d9a", "#085174", "#191645", "#20172c", "#073640", "#0e1049", "#221535"]
const HORIZON := ["#fed5a3", "#a8e4fb", "#ffb589", "#f69960", "#ff6531", "#99d9a1", "#9446bb", "#cfcd58"]
const CLOUD_COVER := [0.20, 0.46, 0.42, 0.24, 0.61, 0.58, 0.17, 0.52]
const SUN_ENERGY := [1.26, 1.15, 1.51, 1.35, 1.46, 1.04, 0.80, 1.24]
const SUN_COLORS := ["ffdaa2", "fff0cf", "ffcf99", "ffb570", "ff924d", "fff0aa", "bdc0ff", "e4ff8f"]
const SKY_BEARING := [0.045, -0.59, 0.121, 0.20, 0.17, 0.29, -0.35, 0.34]
const SKY_HEIGHT := [0.306, 0.44, 0.359, 0.328, 0.325, 0.342, 0.29, 0.36]


static func build(scene: Node3D, climate: int, forward: Vector2, sun_shadows: bool, crossing := false) -> Environment:
	var panorama := ShaderMaterial.new()
	panorama.shader = SKY
	panorama.set_shader_parameter("stars", STARS)
	panorama.set_shader_parameter("clouds", CLOUDS)
	panorama.set_shader_parameter("ground_color", ROCK_COLORS[climate])
	panorama.set_shader_parameter("haze", Color(HORIZON[climate]))
	panorama.set_shader_parameter("atmosphere", Color(ATMOSPHERE[climate]))
	panorama.set_shader_parameter("habitat", climate)
	panorama.set_shader_parameter("cloud_cover", CLOUD_COVER[climate])
	var sun_basis := Basis.from_euler(Vector3(deg_to_rad(-ELEVATION[climate]), deg_to_rad(AZIMUTH), 0.0))
	panorama.set_shader_parameter("sun_direction", sun_basis * Vector3.BACK)
	var horizon := forward.rotated(SKY_BEARING[climate])
	panorama.set_shader_parameter("moon_dir", Vector3(horizon.x, SKY_HEIGHT[climate], horizon.y).normalized())
	var sky := Sky.new()
	sky.radiance_size = Sky.RADIANCE_SIZE_128
	sky.process_mode = Sky.PROCESS_MODE_INCREMENTAL if OS.has_feature("web") else Sky.PROCESS_MODE_QUALITY
	sky.sky_material = panorama
	var environment := Environment.new()
	environment.background_mode = Environment.BG_SKY
	environment.sky = sky
	environment.ambient_light_source = Environment.AMBIENT_SOURCE_SKY
	environment.ambient_light_color = Color(SKYLIGHT[climate])
	environment.ambient_light_sky_contribution = 0.32 if climate in [2, 4, 6] else 0.49
	environment.ambient_light_energy = [0.65, 0.62, 0.67, 0.69, 1.04, 0.68, 0.91, 0.67][climate]
	environment.tonemap_mode = Environment.TONE_MAPPER_ACES
	environment.tonemap_exposure = 1.0
	environment.tonemap_white = 6.0
	environment.fog_enabled = true
	environment.fog_light_color = Color(HORIZON[climate])
	environment.fog_light_energy = [0.69, 0.73, 0.67, 0.64, 0.63, 0.68, 0.60, 0.63][climate]
	environment.fog_density = [0.0046, 0.0058, 0.0053, 0.0046, 0.0051, 0.0094, 0.0039, 0.0063][climate]
	environment.fog_aerial_perspective = [0.56, 0.48, 0.45, 0.42, 0.42, 0.55, 0.36, 0.53][climate]
	environment.fog_sky_affect = 0.0
	environment.fog_sun_scatter = 0.12
	# Small-radius occlusion grounds limbs and mineral seams without obscuring their forms.
	environment.ssao_enabled = true
	environment.ssao_radius = 0.55
	environment.ssao_intensity = 2.0
	var atmosphere := WorldEnvironment.new()
	atmosphere.name = "FieldAtmosphere"
	atmosphere.environment = environment
	scene.add_child(atmosphere)
	var sun := DirectionalLight3D.new()
	sun.name = "Sun"
	sun.basis = sun_basis
	sun.light_color = Color(SUN_COLORS[climate])
	sun.light_energy = SUN_ENERGY[climate]
	sun.light_specular = 0.46 if climate in [3, 5, 6, 7] else 0.65
	sun.shadow_enabled = sun_shadows
	sun.directional_shadow_mode = DirectionalLight3D.SHADOW_ORTHOGONAL
	sun.directional_shadow_max_distance = 28.0
	sun.shadow_bias = 0.1
	sun.shadow_normal_bias = 0.62
	sun.shadow_blur = 1.22
	sun.shadow_opacity = 0.91 if climate == 2 else 0.82
	scene.add_child(sun)
	if crossing:
		# Preserve the sky's color in the distance. The route and the backs
		# of enemies need a more neutral fill, especially against dark basalt.
		panorama.set_shader_parameter("crossing", true)
		environment.fog_light_color = Color(["#dfb797", "#8fb4d2", "#eb996d", "#c090a3",
			"#bc564c", "#85c1bb", "#7e83ce", "#c9a67e"][climate])
		environment.fog_density = [.010, .011, .008, .011, .009, .013, .0098, .012][climate]
		environment.fog_aerial_perspective = .22
		environment.fog_sun_scatter = .04
		environment.ambient_light_sky_contribution = .25
		environment.ambient_light_color = Color(["#99b8d9", "#85aeda", "#9cb8f6", "#c3bde7",
			"#a4aed4", "#8ec2d6", "#a1c2f9", "#a2b1c6"][climate])
		environment.ambient_light_energy = [.65, .57, .68, .75, .94, .76, 1.04, .75][climate]
		sun.light_energy *= [.91, .84, .93, .94, .82, .95, 1.22, .91][climate]
		if climate == 6:
			sun.light_color = Color("#d9dfff")
			panorama.set_shader_parameter("moon_dir", Vector3(.49, .244, -1).normalized())
			panorama.set_shader_parameter("haze", Color("#908ad4"))
	_wind(scene, climate)
	return environment


static func _wind(scene: Node3D, climate: int) -> void:
	var dust := MultiMeshInstance3D.new()
	dust.name = "DriftingMinerals"
	dust.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var mat := ShaderMaterial.new()
	mat.shader = preload("res://assets/art/scavenge/mineral-drift.gdshader")
	var tints := ["ffd999", "acefff", "ff9854", "adfaff", "ff5a27", "ceff6a", "63fff6", "e6ff46"]
	mat.set_shader_parameter("tint", Color(tints[climate]))
	mat.set_shader_parameter("speed", [0.59, 0.31, 1.34, 0.29, 0.58, 0.28, 0.32, 0.19][climate])
	mat.set_shader_parameter("rise", [-0.18, -0.34, 0.09, -0.07, 0.86, 0.14, 0.19, 0.29][climate])
	mat.set_shader_parameter("luminous", climate >= 4)
	var quad := QuadMesh.new()
	quad.size = Vector2.ONE
	quad.material = mat
	var motes := MultiMesh.new()
	motes.transform_format = MultiMesh.TRANSFORM_3D
	motes.use_custom_data = true
	motes.mesh = quad
	motes.instance_count = 168
	var rng := RandomNumberGenerator.new()
	rng.seed = 491 + climate
	for i in motes.instance_count:
		motes.set_instance_transform(i, Transform3D.IDENTITY)
		motes.set_instance_custom_data(i, Color(rng.randf(), rng.randf(), rng.randf(), rng.randf()))
	dust.multimesh = motes
	dust.ignore_occlusion_culling = true
	dust.custom_aabb = AABB(Vector3(-256, -20, -256), Vector3(512, 80, 512))
	scene.add_child(dust)
