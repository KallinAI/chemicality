extends SceneTree
## Offline source frames for the TD atlas. Rendering the field actors here keeps their
## articulated gaits, mineral shaders and appendages out of the battle's render loop.

const Crawler = preload("res://scripts/scavenge/crawler_view.gd")
const Hostile = preload("res://scripts/scavenge/rigged_hostile.gd")
const Shardwing = preload("res://scripts/scavenge/shardwing_view.gd")
const Boss = preload("res://tools/art/td_boss.gd")
const KINDS := ["crawler", "skitter", "brute", "titan", "warden", "behemoth", "colossus", "shardwing"]
const STRIDE := [0.48, 0.73, 0.48, 1.03]
const SPAN := [2.5, 1.9, 2.5, 4.1, 2.5, 2.84, 3.2, 2.64]
const HEIGHT := [0.25, 0.34, 0.39, 0.92, 0.46, 0.48, 0.82, 0.0]
# Favor a three-quarter view on horizontal lanes so the facial markings stay visible.
const YAW := [0.0, 40.0, 68.0, 130.0, 180.0, 230.0, 292.0, 320.0]


func _initialize() -> void:
	call_deferred("_bake")


func _light(stage: SubViewport, source: Vector3, tint: Color, energy: float) -> void:
	var lamp := DirectionalLight3D.new()
	lamp.light_color = tint
	lamp.light_energy = energy
	lamp.light_specular = 0.65
	stage.add_child(lamp)
	lamp.look_at_from_position(source, Vector3.ZERO, Vector3.UP)


func _actor(kind: String):
	match kind:
		"crawler": return Crawler.new()
		"skitter", "brute", "titan": return Hostile.new(kind)
		"shardwing": return Shardwing.new()
		_: return Boss.new()


func _bake() -> void:
	var args := OS.get_cmdline_user_args()
	var folder := args[0]
	var frames := int(args[1])
	var stage := SubViewport.new()
	stage.size = Vector2i(256, 256)
	stage.transparent_bg = true
	stage.world_3d = World3D.new()
	stage.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	root.add_child(stage)
	var environment := Environment.new()
	environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	environment.ambient_light_color = Color("#d2e5ff")
	environment.ambient_light_energy = 0.67
	environment.tonemap_mode = Environment.TONE_MAPPER_ACES
	environment.tonemap_white = 6.0
	stage.world_3d.environment = environment
	_light(stage, Vector3(-0.6, 1.0, 0.8), Color("#ffedce"), 1.25)
	_light(stage, Vector3(0.42, 0.65, -1.0), Color("#c7eaff"), 1.03)
	_light(stage, Vector3(0.0, -0.35, 1.0), Color("#b6e6ff"), 0.39)
	var camera := Camera3D.new()
	camera.projection = Camera3D.PROJECTION_ORTHOGONAL
	stage.add_child(camera)
	var enemy := {
		"speed": 1.0, "flash": 0.0, "stagger": 0.0, "flank": 1,
		"rush_time": 0.0, "rush": {}, "charge_state": "", "slamming": false
	}
	for i in KINDS.size():
		camera.size = SPAN[i]
		var field := i < STRIDE.size()
		var step: float = STRIDE[i] / (frames * 4.0) if field else 0.0
		for view in YAW.size():
			var actor = _actor(KINDS[i])
			stage.add_child(actor)
			actor.rotation.y = PI + deg_to_rad(YAW[view])
			var forward: Vector3 = -actor.basis.z
			if field:
				actor.pose(enemy, step, 0.0, 0.0)
				# Let all the planted feet complete a swing before recording the loop.
				for tick in range(4 * frames):
					actor.position += forward * step
					actor.pose(enemy, step, 0.0, 0.0)
			for frame in frames:
				if field:
					for tick in 4:
						actor.position += forward * step
						actor.pose(enemy, step, 0.0, 0.0)
				elif KINDS[i] == "shardwing":
					actor.pose(float(frame) / frames)
				else:
					actor.pose(KINDS[i], float(frame) / frames)
				var target: Vector3 = actor.position + Vector3.UP * HEIGHT[i]
				camera.look_at_from_position(target + Vector3(0.0, 2.8, 6.0), target)
				await process_frame
				await RenderingServer.frame_post_draw
				var path := folder.path_join("%s-%02d-%02d.png" % [KINDS[i], view, frame])
				if stage.get_texture().get_image().save_png(path) != OK:
					push_error("Cannot write " + path)
					quit(1)
					return
			actor.free()
		print("Captured ", KINDS[i])
	stage.free()
	quit()
