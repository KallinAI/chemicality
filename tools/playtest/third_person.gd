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


func check_commands(first_person: bool) -> void:
	game.field_third_person = not first_person
	var field = await deploy(197)
	var board = field.overlay
	board.companions.select(2)
	board.companions.item_selected.emit(2)
	while board.deploy.disabled:
		await process_frame
	field._begin()
	var sim = field.sim
	var special = field.special
	check(sim.companion.model == "Ne" and sim.attack.name == "Star Pulse" and special.attack.text == sim.attack.name
		and special.key.text == "LEFT CLICK" and field.lead_card.status.text.contains("Auto"),
		"the lead card separates the left-click attack from automatic fire")
	check(special.cue.visible and special.cue.text.contains("pistol") and special.cue.text.contains(sim.companion.name)
		and special.cue.text.contains("Hold to repeat"), "the opening hint teaches both actions on the same click")
	check(field.lead_card.level.text == "LV %d" % sim.companion.level and field.lead_card.progress.text == game.xp_progress(sim.companion),
		"the HUD shows the selected companion's level and XP")
	check(field._showing_pilot() != first_person, "the camera choice survives partner selection")
	var aiming := false
	var shots := 0
	var launches := 0
	var visible_cast := false
	var click := InputEventMouseButton.new()
	click.button_index = MOUSE_BUTTON_LEFT
	click.pressed = true
	field._input(click)
	click.pressed = false
	field._input(click)
	field._process(STEP)
	check(not sim.pending_cast.is_empty() and sim.last_shot == sim.time and field.pistol_target == sim.pending_cast.trace.at
		and field.heat_meter.size.x > 0.0, "a quick click between frames fires both attacks at the same mark")
	check(special.cue.text == "%s used Star Pulse" % sim.companion.name and special.cue.visible
		and special.charge < 1.0 and field.lead_card.status.text.contains("Special"),
		"a tap names the attack that actually launched and starts its recharge")
	for frame in 12:
		field._process(STEP)
	check(sim.attack_cooldown == 0.0 and sim.pending_cast.is_empty(), "a tap does not keep attacking")
	check(special.charge == 1.0 and is_equal_approx(special.meter.size.x, 108.0), "the special refills when ready")
	click.pressed = true
	field._input(click)
	for frame in 30:
		field._process(STEP)
		if not first_person:
			aiming = aiming or field.pilot.ready_pose > 0.9
		for event in sim.events:
			if event.type == "pistol_shot":
				shots += 1
			if event.type == "companion_attack":
				launches += 1
				check(event.from.distance_to(sim.cast_origin()) < 0.4 and not event.from.is_equal_approx(sim.eye_position()),
					"the cast originates at the companion")
		visible_cast = visible_cast or (field.companion_cast.origin.is_finite() and field.companion_cast.multimesh.visible_instance_count > 0)
	check(launches >= 3 and visible_cast, "holding the command produces repeated visible casts")
	check(shots >= 3 and (first_person or aiming), "the pilot raises the pistol and keeps firing")
	click.pressed = false
	field._input(click)
	for frame in 20:
		field._process(STEP)
	check(sim.attack_cooldown == 0.0 and field.pilot.ready_pose == 0.0, "releasing the command returns to rest")
	for frame in 20:
		field._process(STEP)
	check(not special.cue.visible and special.key.visible and special.attack.text == "Star Pulse",
		"the command fades but the binding and attack name remain")
	var impact: Callable = sim.static_impact
	sim.static_impact = func(origin: Vector3, _ray: Vector3, reach: float) -> float:
		return 0.0 if origin.is_equal_approx(sim.cast_origin()) else reach
	click.pressed = true
	field._input(click)
	field._process(STEP)
	check(sim.pending_cast.is_empty() and special.cue.text.contains("clear shot") and special.charge == 1.0
		and sim.last_shot == sim.time, "a blocked special explains the obstruction while the pilot still fires")
	sim.static_impact = impact
	for frame in 6:
		field._process(STEP)
	check(special.cue.text.contains("used Star Pulse") and special.charge < 1.0,
		"a held click replaces the blocked hint after the lead finds a clear shot")
	click.pressed = false
	field._input(click)


func check_pilot_reactions() -> void:
	game.save.field_companion = game.save.machines[0].id
	var field = await deploy(197)
	field._begin()
	var sim = field.sim
	var pilot = field.pilot
	sim.enemies.clear()
	var idle_wave := false
	var start: Vector2 = sim.pos
	var aim: Vector3 = sim.sight_direction()
	for i in 95:
		field._process(STEP)
		idle_wave = idle_wave or (pilot.wave > 0.8 and absf(pilot.glance) > 0.1 and pilot.support.rotation.x > 0.75)
	check(idle_wave and pilot.wave == 0.0, "the pilot waves back at an idle partner and settles")
	var kill := {"type":"kill", "kind":"crawler"}
	pilot.react(kill, sim)
	var first: float = pilot.cheer_at
	for i in 12:
		field._process(STEP)
	check(pilot.support.rotation.x > 2.0 and pilot.cheer_text.contains(sim.companion.name)
		and field._cheer_anchor().is_finite(), "a defeat earns a fist pump and a bubble over the helmet")
	pilot.react(kill, sim)
	check(pilot.cheer_at == first, "consecutive defeats share a single cheer")
	check(sim.pos == start and sim.sight_direction() == aim and sim.kills == 0 and sim.attack_cooldown == 0.0,
		"pilot gestures have no effect on aim, movement or combat")
	field._pause()
	check(not field._cheer_anchor().is_finite(), "the pause menu hides the bubble")
	field._resume()
	field.keys[MOUSE_BUTTON_RIGHT] = true
	for i in 8:
		field._process(STEP)
	check(not field._cheer_anchor().is_finite(), "focusing clears the sightline")
	field.keys.clear()
	for i in 45:
		field._process(STEP)
	check(pilot.support.rotation.x < 0.3 and sim.time > first + pilot.CHEER_DURATION,
		"the cheer ends on the field clock")
	pilot.react({"type":"kill", "kind":"titan"}, sim)
	check(pilot.gesture == pilot.Gesture.VICTORY and pilot.cheer_at == sim.time, "the guardian gets a victory cheer")


func check_field_progress() -> void:
	var partner = game.save.machines[0]
	game.save.field_companion = partner.id
	partner.xp = game.xp_to_next(1) - 1
	var field = await deploy(197)
	check(field.overlay.class_nameplate.text.contains(game.xp_progress(partner)), "the briefing shows permanent progress")
	field._begin()
	var sim = field.sim
	sim.events.clear()
	sim._kill(sim.enemies.front())
	for event in sim.events:
		field._react(event)
	check(field.pilot.gesture == field.pilot.Gesture.VICTORY and field.pilot.cheer_at == sim.time,
		"a level-up celebration takes priority over a kill on the same frame")
	field._say("+6 cells")
	field._update_hud()
	check(field.lead_card.level.text == "LV 2" and field.lead_card.progress.text == game.xp_progress(sim.companion)
		and field.lead_card.meter.size.x > 0 and field.upgrade_panel.visible and field.upgrade_title.text.contains("level 2"),
		"the new level stays visible when cells are picked up on the same frame")
	field._abandon()
	field._finish()
	check(partner.level == 2 and partner.xp == sim.companion.xp and field.overlay.get_children().any(
		func(child): return child is Label and child.text == field._xp_report()), "the result shows XP and credits it only once")


func check_duo() -> void:
	game.new_game(["Scout", "Pip", "Nova"], ["Ge", "Li", "Xe"])
	var lead = game.save.machines[0]
	var support = game.save.machines[2]
	lead.xp = game.xp_to_next(1) - 1
	support.xp = lead.xp
	var field = await deploy(197)
	var board = field.overlay
	check(board.support_id == -1 and board.supports.get_item_index(lead.id) == -1,
		"the briefing starts solo and excludes the lead from support")
	board.supports.select(2)
	board.supports.item_selected.emit(2)
	check(board.support_id == support.id and board.support_portrait.creature_id == support.model
		and board.support_progress.text.contains(game.xp_progress(support)), "support selection shows its portrait and XP")
	for index in [2, 0]:
		board.companions.select(index)
		board.companions.item_selected.emit(index)
		check(board.selected_id == game.save.machines[index].id and board.support_id == game.save.machines[2 - index].id,
			"promoting support swaps roles without duplicating a companion")
	while board.deploy.disabled:
		await process_frame
	field._begin()
	var sim = field.sim
	await process_frame
	check(is_equal_approx(field.lead_card.meter.size.x, 108.0 * game.xp_fraction(sim.companion))
		and is_equal_approx(field.support_card.meter.size.x, 108.0 * game.xp_fraction(sim.support)),
		"the first drawn frame keeps both starting XP fractions")
	check(field.support_actor != null and field.support_actor.skin.get_shader_parameter("shoulder_view")
		and sim.support_at.distance_to(sim.companion_at) > 0.9, "the second fighter deploys on its own flank")
	sim.enemies.clear()
	var target = sim._spawn("crawler", sim.pos + sim.forward() * 4.0, true)
	target.hp = 1.0
	sim.companion_cooldown = 10.0
	var visible := false
	for tick in 45:
		field._process(STEP)
		visible = visible or field.support_cast.multimesh.visible_instance_count > 0
	check(visible and sim.kills == 1 and sim.support_xp > sim.companion_xp and sim.companion_xp > 0,
		"an independent support cast hits and shares XP")
	check(field.special.cue.text.contains("left-click") and field.special.charge == 1.0,
		"support firing never claims the lead used a special")
	check(field.upgrade_panel.visible and field.upgrade_detail.text.contains("Nova") and field.upgrade_detail.text.contains("Scout")
		and field.lead_card.level.text == "LV 2" and field.support_card.level.text == "LV 2"
		and field.support_card.progress.text == game.xp_progress(sim.support),
		"both level-ups appear together on the HUD")
	field._abandon()
	field._finish()
	check(lead.level == 2 and support.level == 2 and lead.xp == sim.companion.xp and support.xp == sim.support.xp,
		"turning back credits both companions exactly once")
	for secondary in [true, false]:
		check(field.overlay.get_children().any(func(node): return node is Label and node.text == field._xp_report(secondary)),
			"the report shows each share")
	game.save = JSON.parse_string(game.save_text())
	game._normalize()
	field = await deploy(197)
	board = field.overlay
	check(board.support_id == support.id and field.sim.support.level == 2, "the next briefing remembers support and XP")
	board.supports.select(0)
	board.supports.item_selected.emit(0)
	while board.deploy.disabled:
		await process_frame
	field._begin()
	check(field.support_actor == null and field.support_card == null and field.sim.support.is_empty()
		and game.save.field_support == -1, "clearing support returns to solo")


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
	check(not game.field_first_person_enabled and field.view_button == null, "Disabled view choice appeared in the briefing")
	var key := InputEventKey.new()
	key.physical_keycode = KEY_V
	key.pressed = true
	field._input(key)
	check(game.field_third_person, "V changed the view in the briefing")
	field._begin()
	check(field._showing_pilot(), "Launch did not honor the briefing view")
	var sim = field.sim
	check(field.companion_actor.visible and field.companion_actor.skin.get_shader_parameter("shoulder_view"), "Companion still uses the first-person fade")
	var to_pilot: Vector3 = sim.eye_position() - field.camera.position
	var setback: float = to_pilot.dot(sim.sight_direction())
	check(setback >= 1.9 and setback <= 2.4, "Expected a close shoulder view in the open")
	check(field.pilot.pistol.get_parent() == field.pilot.glove and field.pilot.pistol.is_ancestor_of(field.pilot.port)
		and field.pilot.hand.get_child_count() == 0, "the pilot carries the Arc Pistol and keeps a hand free to cheer")
	var hit: Vector3 = sim.trace_shot().at
	var screen: Vector2 = field.reticle * field.world_view.get_visible_rect().size / field.SCREEN_SIZE
	var ray: Vector3 = field.camera.project_ray_normal(screen)
	check(ray.dot(field.camera.position.direction_to(hit)) > 0.99999, "Crosshair missed the contact point")
	var origin: Vector2 = sim.pos
	var elapsed: float = sim.time
	field._input(key)
	check(field._showing_pilot(), "V enabled first person on foot")
	check(sim.trace_shot().at.is_equal_approx(hit) and sim.time == elapsed and sim.pos == origin, "V changed the simulation")
	field._pause()
	check(field.view_button == null, "Disabled view choice appeared in pause")
	field._resume()
	check(field._showing_pilot(), "Pause changed the view")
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
		check(field._showing_pilot() and offset.length() > 0.5, "Lost third person at a wall")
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
	check(field._showing_pilot(), "Field did not retain the camera choice")
	field.keys[MOUSE_BUTTON_RIGHT] = true
	for i in 10:
		field._process(STEP)
	check(field.aim_zoom > 0.99 and field._showing_pilot()
		and field.reticle.distance_to(field.CROSSHAIR) < 0.1, "Focus failed to center the target in shoulder view")
	field.keys.clear()
	for i in 10:
		field._process(STEP)
	check(field._showing_pilot(), "Focus left the pilot hidden")
	field = await deploy(197, true)
	field._begin()
	check(field.flight != null and not field._showing_pilot() and not field.hud.visible, "Pilot inside the cockpit view")
	var cockpit_click := InputEventMouseButton.new()
	cockpit_click.button_index = MOUSE_BUTTON_LEFT
	cockpit_click.pressed = true
	field._input(cockpit_click)
	cockpit_click.pressed = false
	field._input(cockpit_click)
	for i in 100:
		field._process(STEP)
		if field.flight == null:
			break
	check(field.flight == null and field.hud.visible and field._showing_pilot(), "View missing on the first frame after impact")
	field._process(STEP)
	check(field.sim.pending_cast.is_empty(), "a cockpit click does not issue an attack on landing")
	# Exercise the preserved view code separately from the shipping setting.
	game.field_first_person_enabled = true
	field = await deploy(197)
	field._input(key)
	key.echo = true
	field._input(key)
	check(not game.field_third_person and field.view_button.text.begins_with("First"), "Briefing toggle repeated or lost its label")
	field._begin()
	check(not field._showing_pilot() and field.reticle == field.CROSSHAIR and not field._cheer_anchor().is_finite(),
		"first person uses the center of the screen with no pilot or speech bubble")
	check(not field.companion_actor.skin.get_shader_parameter("shoulder_view"), "First-person companion cover did not return")
	field._pause()
	field.view_button.pressed.emit()
	field._resume()
	check(field._showing_pilot(), "Pause menu choice did not apply on resume")
	await check_commands(true)
	await check_commands(false)
	game.field_first_person_enabled = false
	await check_pilot_reactions()
	await check_field_progress()
	await check_duo()
	print("Third person: briefing, aim, pause, cover, turning, focus, crash and companion commands. Failures: ", failures)
	main.queue_free()
	await process_frame
	OS.delay_msec(650)
	await process_frame
	quit(int(failures > 0))
