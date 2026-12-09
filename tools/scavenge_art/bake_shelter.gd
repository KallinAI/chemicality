extends SceneTree
## Bake the actual field canopy and its owner for the 2D command-center view.
## godot --rendering-method gl_compatibility --script tools/scavenge_art/bake_shelter.gd

func _initialize() -> void:
	_bake.call_deferred()


func _bake() -> void:
	var viewport := SubViewport.new()
	viewport.size = Vector2i(420, 282)
	viewport.world_3d = World3D.new()
	viewport.transparent_bg = true
	viewport.msaa_3d = Viewport.MSAA_4X
	root.add_child(viewport)
	var environment := Environment.new()
	environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	environment.ambient_light_color = Color("#c1cccf")
	environment.ambient_light_energy = 0.90
	viewport.world_3d.environment = environment
	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-49, -34, 0)
	sun.light_color = Color("#fff1d0")
	sun.light_energy = 1.20
	viewport.add_child(sun)
	var terrain = load("res://scripts/scavenge/terrain.gd")
	var canopy: Node3D = terrain.instrument(preload("res://assets/art/scavenge/field/orange-chute.glb"))
	viewport.add_child(canopy)
	var person: Node3D = terrain.instrument(preload("res://assets/art/scavenge/field/ridge-surveyor.glb"))
	person.position = Vector3(1.36, 0, 1.05)
	person.rotation.y = -0.70
	person.find_child("LampArm", true, false).rotation.z = 0.42
	person.find_child("WaveArm", true, false).rotation.z = -0.68
	viewport.add_child(person)
	var camera := Camera3D.new()
	viewport.add_child(camera)
	camera.projection = Camera3D.PROJECTION_ORTHOGONAL
	camera.size = 3.20
	camera.position = Vector3(3.4, 2.35, 5.5)
	camera.look_at(Vector3(0, 0.9, 0))
	viewport.render_target_update_mode = SubViewport.UPDATE_ONCE
	await RenderingServer.frame_post_draw
	var picture := viewport.get_texture().get_image()
	var saved := picture.save_webp("res://assets/art/expedition/ridge-shelter.webp", false, 0.93)
	# The camp window occupies only half the screen, including in the Web build.
	var valley := Image.load_from_file("res://assets/art/title-world-v3.png")
	valley.resize(900, roundi(900.0 * valley.get_height() / valley.get_width()), Image.INTERPOLATE_LANCZOS)
	var backdrop := valley.save_webp("res://assets/art/expedition/camp-valley.webp", true, 0.86)
	quit(0 if saved == OK and backdrop == OK else 1)
