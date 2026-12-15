extends RefCounted

const SKY = preload("res://assets/art/scavenge/expedition-sky.gdshader")
const STARS = preload("res://assets/art/scavenge/night-sky-v1.png")
const CLOUDS = preload("res://assets/art/scavenge/field/high-clouds.jpg")
const AZIMUTH := -37.0
const ELEVATION := [27.0, 36.0, 23.0, 24.0, 28.0, 33.0, 19.0, 31.0]
const ROCK_COLORS := [
	Color("#b58c6b"), Color("#b4aa8f"), Color("#ac6950"), Color("#827598"),
	Color("#50677e"), Color("#59857a"), Color("#8a6996"), Color("#95935f"),
]
const SKYLIGHT := ["a4d3ef", "b2d5e7", "92b9eb", "a6a9ec", "a8afde", "8bc7cc", "b298ec", "b0c8b6"]
const ATMOSPHERE := ["#317c9c", "#4a8a9f", "#265d7b", "#373971", "#393150", "#165660", "#292255", "#31434b"]
const HORIZON := ["#dfc5b3", "#bddee7", "#e7a171", "#c99acb", "#dc7962", "#75baa0", "#a67ac7", "#b1bc7e"]
const CLOUD_COVER := [0.25, 0.51, 0.29, 0.32, 0.54, 0.65, 0.33, 0.47]
const SUN_ENERGY := [1.22, 1.12, 1.39, 1.17, 1.07, 0.87, 0.94, 1.04]


static func build(scene: Node3D, climate: int, forward: Vector2, sun_shadows: bool) -> Environment:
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
	var horizon := forward.rotated([-0.39, -0.72, 0.15, -0.26, -1.08, 2.13, 0.31, 1.57][climate])
	panorama.set_shader_parameter("moon_dir", Vector3(horizon.x, 0.46, horizon.y).normalized())
	var sky := Sky.new()
	sky.radiance_size = Sky.RADIANCE_SIZE_128
	sky.process_mode = Sky.PROCESS_MODE_INCREMENTAL if OS.has_feature("web") else Sky.PROCESS_MODE_QUALITY
	sky.sky_material = panorama
	var environment := Environment.new()
	environment.background_mode = Environment.BG_SKY
	environment.sky = sky
	environment.ambient_light_source = Environment.AMBIENT_SOURCE_SKY
	environment.ambient_light_color = Color(SKYLIGHT[climate])
	environment.ambient_light_sky_contribution = 0.49
	environment.ambient_light_energy = 0.78 if climate == 4 else 0.67
	environment.tonemap_mode = Environment.TONE_MAPPER_ACES
	environment.tonemap_exposure = 1.0
	environment.tonemap_white = 6.0
	environment.fog_enabled = true
	environment.fog_light_color = Color(HORIZON[climate])
	environment.fog_light_energy = 0.78
	environment.fog_density = [0.0061, 0.0075, 0.0051, 0.0069, 0.0055, 0.0085, 0.0052, 0.0064][climate]
	environment.fog_aerial_perspective = 0.65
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
	sun.light_color = Color("#ffdfbc") if climate in [0, 2, 7] else Color("#f8f1e8")
	sun.light_energy = SUN_ENERGY[climate]
	sun.light_specular = 0.46 if climate in [3, 5, 6, 7] else 0.65
	sun.shadow_enabled = sun_shadows
	sun.directional_shadow_mode = DirectionalLight3D.SHADOW_ORTHOGONAL
	sun.directional_shadow_max_distance = 28.0
	sun.shadow_bias = 0.1
	sun.shadow_normal_bias = 0.62
	sun.shadow_blur = 1.22
	sun.shadow_opacity = 0.82
	scene.add_child(sun)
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
