extends SceneTree
## godot --headless --fixed-fps 60 --script tools/playtest/third_person.gd

const STEP := 1.0 / 30.0
var main
var game
var failures := 0


func _initialize() -> void:
	call_deferred("run")


func check(ok: bool, message: String) -> void:
	if not ok:
		failures += 1
		push_error(message)


func deploy(seed_value: int, touchdown := false):
	await main.goto("scavenge", {"region": "nw", "seed": seed_value, "wild": "", "touchdown": touchdown})
	await process_frame
	var field = main.current
	while field.overlay.deploy.disabled:
		await process_frame
	field.set_process(false)
	return field


func check_loadout(seed_value: int, kind: String) -> void:
	var field = await deploy(seed_value)
	field._begin()
	var sim = field.sim
	var tool = field.pilot.emitter
	var bloom := kind == "cinder"
	var refills: bool = sim.weapon.has("capacity")
	check(sim.weapon.id == kind and field._showing_pilot(), "Wrong field equipment for " + kind)
	check(tool.get_parent() == field.pilot.glove and field.pilot.glove.name == "LeftGlove", "Lost the left-hand grip for " + kind)
	check((tool.pack != null) == (kind == "ferrite"), "Unexpected detachable pack for " + kind)
	var resting := Basis.IDENTITY
	if bloom:
		check(tool.petals.size() == 10 and tool.heart != null, "Bloom model is missing the core or petals")
		check(field.held_art.texture is AtlasTexture, "First person is missing the animated bloom")
		resting = tool.petals[0].basis
	else:
		check(tool.glow.get_shader_parameter("painting") == field.held_art.texture, "Mismatched armory art for " + kind)
	if refills:
		sim.ammo_left = 1
	field.keys[field.KEY_MOUSE_FIRE] = true
	var lifted := false
	var folded := false
	var flared := false
	var spinning := false
	var hot := false
	for frame in 88:
		field._process(STEP)
		if frame == (2 if refills else 26):
			field.keys.clear()
		if tool.rotor != null and absf(tool.rotor.rotation.z) > 0.01:
			spinning = true
		hot = hot or sim.heat > 0.0
		if tool.pack != null and tool.pack.visible and not tool.pack.position.is_equal_approx(tool.slot):
			lifted = true
		if bloom and sim.reload_progress() < 0.1 and not tool.petals[0].basis.is_equal_approx(resting):
			flared = true
		if bloom and not folded and sim.reload_progress() > 0.43:
			folded = tool.heart.scale.x < 0.5 and not tool.petals[0].basis.is_equal_approx(resting)
			field._switch_view()
			field._process(STEP)
			check(field.held_art.visible and field.held_art.texture.region.position == Vector2.ZERO, "Bloom reopened during a view change")
			field._switch_view()
		if field._showing_pilot() and not field.pilot.socket.is_equal_approx(tool.port.global_position):
			check(false, "Light contact lost the moving model for " + kind)
			break
	if refills:
		check(sim.ammo_left == int(sim.weapon.capacity), "Incomplete reload for " + kind)
		if bloom:
			check(flared and folded and tool.petals[0].basis.is_equal_approx(resting), "Bloom failed to flare, fold and reopen")
		else:
			check(lifted and tool.pack.visible and tool.pack.position.is_equal_approx(tool.slot), "Cell failed to return for " + kind)
	else:
		check(hot, "Missing heat cycle for " + kind)
	check(spinning == (kind == "neon"), "Unexpected rotor motion for " + kind)


func check_turning(seed_value: int, frames: int) -> void:
	# The two routes cross a creature at point-blank range and turn past
	# a contact in cover. Check the camera on both entry and release.
	var field = await deploy(seed_value)
	field._begin()
	var last_offset := Vector3.ZERO
	var last_view := Vector3.ZERO
	var shift := 0.0
	var angle := 0.0
	for frame in frames:
		field.sim.hp = field.sim.max_hp
		field.keys = {KEY_W: frame < 240 or frame > 470, KEY_D: frame >= 240 and frame < 470, KEY_RIGHT: frame >= 80}
		field._process(1.0 / 60.0)
		var offset: Vector3 = field.camera.position - field.sim.eye_position()
		var view: Vector3 = -field.camera.basis.z
		if frame > 0:
			shift = maxf(shift, offset.distance_to(last_offset))
			angle = maxf(angle, rad_to_deg(view.angle_to(last_view)))
		last_offset = offset
		last_view = view
	check(field.sim.state == "playing" and field.sim.time > frames / 60.0 - 0.1, "Movement test ended before the close pass")
	check(shift < 0.40 and angle < 5.0, "Seed %d camera jumped %.2f m or %.2f degrees in one frame" % [seed_value, shift, angle])


func run() -> void:
	game = root.get_node("Game")
	game.persist = false
	main = load("res://scenes/main.tscn").instantiate()
	root.add_child(main)
	await process_frame
	game.new_game(["Pip", "Rivet", "Moss"], ["Li", "Na", "Ne"])
	var field = await deploy(197)
	check(not game.field_first_person_enabled and field.view_button == null, "Disabled view choice appeared in the armory")
	var key := InputEventKey.new()
	key.physical_keycode = KEY_V
	key.pressed = true
	field._input(key)
	check(game.field_third_person, "V changed the view in the armory")
	field._begin()
	check(field._showing_pilot() and not field.held_art.visible, "Launch did not honor the armory view")
	var sim = field.sim
	check(field.companion_actor.visible and field.companion_actor.skin.get_shader_parameter("shoulder_view"), "Companion still uses the first-person fade")
	var to_pilot: Vector3 = sim.eye_position() - field.camera.position
	var setback: float = to_pilot.dot(sim.sight_direction())
	check(setback >= 1.9 and setback <= 2.4, "Expected a close shoulder view in the open")
	var tip: Vector2 = field._project(field.pilot.socket)
	var head: Vector2 = field._project(field.pilot.helmet.global_position)
	check(tip.x < head.x - 40.0 and tip.distance_to(field.reticle) > 16.0 and Rect2(Vector2.ZERO, field.SCREEN_SIZE).has_point(tip),
		"The tool must clear the pilot and leave the crosshair unobstructed")
	var hit: Vector3 = sim.trace_shot().at
	var screen: Vector2 = field.reticle * field.world_view.get_visible_rect().size / field.SCREEN_SIZE
	var ray: Vector3 = field.camera.project_ray_normal(screen)
	check(ray.dot(field.camera.position.direction_to(hit)) > 0.99999, "Crosshair missed the contact point")
	var origin: Vector2 = sim.pos
	var elapsed: float = sim.time
	field._input(key)
	check(field._showing_pilot() and not field.held_art.visible, "V enabled first person on foot")
	check(sim.trace_shot().at.is_equal_approx(hit) and sim.time == elapsed and sim.pos == origin, "V changed the simulation")
	field._pause()
	check(field.view_button == null, "Disabled view choice appeared in pause")
	field._resume()
	check(field._showing_pilot() and not field.held_art.visible, "Pause changed the view")
	var trace: Callable = sim.static_impact
	# Place a solid surface 45 cm behind the eye, leaving forward sight intact.
	var forward: Vector3 = sim.sight_direction()
	var wall := func(_origin: Vector3, direction: Vector3, limit: float) -> float:
		var backward := -direction.dot(forward)
		return minf(0.45 / backward, limit) if backward > 0.0 else limit
	var settled := Vector3.ZERO
	for i in 90:
		sim.static_impact = wall if i >= 30 or i % 6 < 3 else trace
		field._present_camera(STEP)
		var offset: Vector3 = field.camera.position - sim.eye_position()
		check(field._showing_pilot() and not field.held_art.visible and offset.length() > 0.5, "Lost third person at a wall")
		if sim.static_impact == wall:
			check(-offset.dot(forward) < 0.45, "Camera went through close cover")
		if i == 70:
			settled = offset
		elif i > 70:
			check(offset.distance_to(settled) < 0.001, "Stationary camera jittered against cover")
	sim.static_impact = trace
	for i in 20:
		field._present_camera(STEP)
	check(field._showing_pilot() and field.shoulder.reach > 0.97, "Shoulder view did not recover in open space")
	await check_turning(198, 240)
	await check_turning(2116, 560)
	field = await deploy(205)
	field._begin()
	check(field.sim.weapon.has("scope_fov") and field._showing_pilot(), "Scoped field did not retain the camera choice")
	field.keys[MOUSE_BUTTON_RIGHT] = true
	for i in 10:
		field._process(STEP)
	check(field.aim_zoom > 0.99 and field._showing_pilot() and not field.held_art.visible
		and field.reticle.distance_to(field.CROSSHAIR) < 0.1, "Scope failed to center the target in shoulder view")
	field.keys.clear()
	for i in 10:
		field._process(STEP)
	check(field._showing_pilot() and not field.held_art.visible, "Scope left the pilot hidden")
	field = await deploy(197, true)
	field._begin()
	check(field.flight != null and not field._showing_pilot() and not field.hud.visible, "Pilot inside the cockpit view")
	for i in 100:
		field._process(STEP)
		if field.flight == null:
			break
	check(field.flight == null and field.hud.visible and field._showing_pilot(), "View missing on the first frame after impact")
	# Exercise the preserved view code separately from the shipping setting.
	game.field_first_person_enabled = true
	field = await deploy(197)
	field._input(key)
	key.echo = true
	field._input(key)
	check(not game.field_third_person and field.view_button.text.begins_with("First"), "Armory toggle repeated or lost its label")
	field._begin()
	check(not field._showing_pilot() and field.held_art.visible and field.reticle == field.CROSSHAIR, "First-person overlays did not return")
	check(not field.companion_actor.skin.get_shader_parameter("shoulder_view"), "First-person companion cover did not return")
	field._pause()
	field.view_button.pressed.emit()
	field._resume()
	check(field._showing_pilot() and not field.held_art.visible, "Pause menu choice did not apply on resume")
	await check_loadout(197, "arc")
	await check_loadout(205, "ferrite")
	await check_loadout(200, "neon")
	await check_loadout(198, "cinder")
	game.field_first_person_enabled = false
	print("Third person: armory, aim, pause, cover, turning, scope, crash, companion and all four loadouts. Failures: ", failures)
	main.queue_free()
	await process_frame
	OS.delay_msec(650)
	await process_frame
	quit(int(failures > 0))
