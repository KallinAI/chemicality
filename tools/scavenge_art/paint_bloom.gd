extends SceneTree
## Bake the same hand and 3D corolla into a 4x4 first-person flipbook.
## godot --path . --fixed-fps 60 --script tools/scavenge_art/paint_bloom.gd
const SIZE := Vector2i(512,384)

func _initialize() -> void:
	call_deferred("paint")


func paint() -> void:
	var stage := SubViewport.new()
	stage.size = SIZE
	stage.transparent_bg = true
	stage.own_world_3d = true
	stage.msaa_3d = Viewport.MSAA_4X
	stage.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	root.add_child(stage)
	var sun := DirectionalLight3D.new()
	stage.add_child(sun)
	sun.rotation_degrees = Vector3(-43.0, -38.0, 0.0)
	sun.light_color = Color("#fff1d4")
	sun.light_energy = 1.35
	var sky := Environment.new()
	sky.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	sky.ambient_light_color = Color("#a4c4e9")
	sky.ambient_light_energy = 0.56
	var camera := Camera3D.new()
	camera.environment = sky
	stage.add_child(camera)
	camera.projection = Camera3D.PROJECTION_ORTHOGONAL
	camera.size = 0.675
	var target := Vector3(0, 0.058, -0.056)
	camera.position = target + Vector3(-1.15, 1.31, 1.15)
	camera.look_at(target)
	var pilot = load("res://scripts/scavenge/pilot_view.gd").new({"id":"cinder"})
	stage.add_child(pilot)
	var hand: Node3D = pilot.glove
	hand.reparent(stage, false)
	hand.transform = pilot.emitter.transform.affine_inverse()
	pilot.hide()
	var image := Image.create_empty(SIZE.x * 4, SIZE.y * 4, false, Image.FORMAT_RGBA8)
	print("Socket ", camera.unproject_position(pilot.emitter.port.global_position) / Vector2(SIZE))
	print("Rear ", camera.unproject_position(Vector3(0,0.05,0.15)) / Vector2(SIZE))
	for frame in 16:
		pilot.emitter.open_bloom(frame / 15.0)
		await RenderingServer.frame_post_draw
		var cel := stage.get_texture().get_image()
		cel.convert(Image.FORMAT_RGBA8)
		cel.fix_alpha_edges()
		image.blit_rect(cel, Rect2i(Vector2i.ZERO,SIZE), Vector2i(frame % 4, frame >> 2) * SIZE)
		await process_frame
	var result := image.save_webp("res://assets/art/scavenge/ember-bloom.webp", true, 0.95)
	stage.queue_free()
	await process_frame
	quit(result)
