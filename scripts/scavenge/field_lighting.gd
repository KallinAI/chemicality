extends RefCounted

const SKY = preload("res://assets/art/scavenge/expedition-sky.gdshader")
const STARS = preload("res://assets/art/scavenge/night-sky-v1.png")
const CLOUDS = preload("res://assets/art/scavenge/field/high-clouds.jpg")
const ELEVATION := [29.0, 39.0, 26.0, 24.0, 28.0, 33.0, 19.0, 31.0]
const ATMOSPHERE := ["#878b9b", "#8299a1", "#96959c", "#808c99", "#7d9294", "#8b9691", "#74738c", "#96988b"]
const HORIZON := ["#b2b5b6", "#bac3c1", "#beb9b4", "#acb5bc", "#b0bbb7", "#bac3b7", "#a2a5b8", "#bdb9ad"]
const CLOUD_COVER := [0.29, 0.57, 0.36, 0.49, 0.64, 0.86, 0.42, 0.69]
const SUN_ENERGY := [1.11, 1.02, 1.19, 1.04, 0.91, 0.73, 0.82, 0.91]


static func build(scene: Node3D, climate: int, forward: Vector2) -> Environment:
	var panorama := ShaderMaterial.new()
	panorama.shader = SKY
	panorama.set_shader_parameter("stars", STARS)
	panorama.set_shader_parameter("clouds", CLOUDS)
	panorama.set_shader_parameter("haze", Color(HORIZON[climate]))
	panorama.set_shader_parameter("atmosphere", Color(ATMOSPHERE[climate]))
	panorama.set_shader_parameter("habitat", climate)
	panorama.set_shader_parameter("cloud_cover", CLOUD_COVER[climate])
	var sun_basis := Basis.from_euler(Vector3(deg_to_rad(-ELEVATION[climate]), deg_to_rad(-37.0), 0.0))
	panorama.set_shader_parameter("sun_direction", sun_basis * Vector3.BACK)
	var horizon := forward.rotated([1.19, -0.72, 0.29, 1.82, -1.08, 2.13, -0.81, 1.57][climate])
	panorama.set_shader_parameter("moon_dir", Vector3(horizon.x, 0.39, horizon.y).normalized())
	var sky := Sky.new()
	sky.radiance_size = Sky.RADIANCE_SIZE_128
	sky.process_mode = Sky.PROCESS_MODE_INCREMENTAL if OS.has_feature("web") else Sky.PROCESS_MODE_QUALITY
	sky.sky_material = panorama
	var environment := Environment.new()
	environment.background_mode = Environment.BG_SKY
	environment.sky = sky
	environment.ambient_light_source = Environment.AMBIENT_SOURCE_SKY
	environment.ambient_light_color = Color("#b5bfca")
	environment.ambient_light_sky_contribution = 0.95
	environment.ambient_light_energy = 0.50
	environment.tonemap_mode = Environment.TONE_MAPPER_ACES
	environment.tonemap_exposure = 1.0
	environment.tonemap_white = 6.0
	environment.fog_enabled = true
	environment.fog_light_color = Color(HORIZON[climate])
	environment.fog_light_energy = 0.78
	environment.fog_density = 0.0055 if climate != 5 else 0.008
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
	sun.light_color = Color("#f8f1e8")
	sun.light_energy = SUN_ENERGY[climate]
	sun.light_specular = 0.65
	sun.shadow_enabled = true
	sun.directional_shadow_mode = DirectionalLight3D.SHADOW_ORTHOGONAL
	sun.directional_shadow_max_distance = 28.0
	sun.shadow_bias = 0.1
	sun.shadow_normal_bias = 1.0
	sun.shadow_opacity = 0.94
	scene.add_child(sun)
	return environment
