extends Node
## Run a visible build with -- --scavenge-performance (no fixed-fps flag).
## The same seed and movement sequence exercise the start and occupied beacon room.
@onready var main = get_parent()
var frame_started := 0
var draw_started := 0


func _ready() -> void:
	get_tree().process_frame.connect(func(): frame_started = Time.get_ticks_usec())
	RenderingServer.frame_pre_draw.connect(func(): draw_started = Time.get_ticks_usec())
	call_deferred("campaign")

func campaign() -> void:
	Game.new_game(["Pip", "Rivet", "Moss"], ["Li", "Na", "Ne"])
	var chapters := PackedStringArray()
	for argument in OS.get_cmdline_user_args():
		if argument.begins_with("--perf-chapters="):
			chapters = argument.trim_prefix("--perf-chapters=").split(",", false)
	for rid: String in ["nw", "n", "ne", "e", "se", "s", "sw", "w"]:
		for suffix: String in ["1", "1b", "2", "2b", "3", "3b"]:
			var id := rid + suffix
			var stage := Game.stage_by_id(id)
			Game.apply_results({"stage":stage, "victory":true, "rows":[], "leftover":0,
				"points":{}, "core_hp":20, "core_max":20, "waves_cleared":10, "waves_total":10})
			if Game.field_slot(stage):
				var chapter := int(Game.field_mission(id).chapter)
				if not chapters.is_empty() and not chapters.has(str(chapter)):
					Game.bank_scavenge({"state":"extracted","field_mission":id,"survivor":chapter==1},rid)
					continue
				if not await play(id, rid, chapter, 2012 + chapter * 13):
					get_tree().quit(1)
					return
	print("PERF complete")
	main.current.queue_free()
	main.current = null
	# Let the audio mixer release the final field voices before exit.
	await get_tree().create_timer(0.7).timeout
	get_tree().quit()

func play(id: String, rid: String, chapter: int, seed_value: int) -> bool:
	var launch := Time.get_ticks_usec()
	await main.goto("scavenge", {"region":rid, "seed":seed_value, "field_mission":id})
	await get_tree().process_frame
	var field = main.current
	while field.overlay.deploy.disabled:
		await get_tree().process_frame
	var ready := Time.get_ticks_usec()
	if field.sim.time != 0.0 or not field.camera.position.is_equal_approx(field.sim.eye_position()) or field.preparing_optics:
		push_error("Preparation did not restore the untouched spawn: chapter=%d" % chapter)
		return false
	if field.companion_actor == null or field.sim.attack.is_empty() or not field.sim.pending_cast.is_empty():
		push_error("Expected a ready companion before entering combat in chapter %d" % chapter)
		return false
	field._begin()
	var field_frames: PackedFloat64Array = await sample_frames(field, 360, true, ready, chapter)
	if field.sim.time < 1.0 or field.paused or field_frames.size() != 360:
		push_error("Performance run stopped: chapter=%d state=%s paused=%s time=%.2f frames=%d" % [chapter, field.sim.state, field.paused, field.sim.time, field_frames.size()])
		return false
	print("PERF %02d load=%.3f through_start=%.3f %s viewport=%s" % [chapter, (ready-launch)/1e6,
		(Time.get_ticks_usec()-launch)/1e6, frame_stats(field_frames), field.world_view.size])
	# Exercise all three extraction packs together while turning and directing casts.
	for wave: Dictionary in field.sim.cfg.extraction.waves:
		field.sim._send_wave(wave.pack, 0, true)
	var combat_frames: PackedFloat64Array = await sample_frames(field, 540, false, 0, chapter)
	if combat_frames.size() != 540:
		push_error("Combat sample stopped: chapter=%d state=%s frames=%d" % [chapter, field.sim.state, combat_frames.size()])
		return false
	print("COMBAT %02d frames=%d %s viewport=%s kills=%d xp=%d" % [chapter, combat_frames.size(), frame_stats(combat_frames),
		field.world_view.size, field.sim.kills, field.sim.companion_xp])
	Game.bank_scavenge({"state":"extracted","field_mission":id,"survivor":chapter==1},rid)
	return true

func sample_frames(field, count: int, traverse: bool, previous: int = 0, chapter: int = 0) -> PackedFloat64Array:
	var samples := PackedFloat64Array()
	var update_samples := PackedFloat64Array()
	var draw_samples := PackedFloat64Array()
	var between_samples := PackedFloat64Array()
	var hitches: Array[Dictionary] = []
	if previous == 0:
		previous = Time.get_ticks_usec()
	for frame in count:
		if field.sim.state != "playing" or field.paused:
			break
		field.sim.hp = field.sim.max_hp
		if traverse and frame == 180:
			field.sim.pos = field.sim.exit_pos() + Vector2(2, 0)
		field.keys = {KEY_W:traverse and frame < 180, KEY_D:not traverse,
			KEY_RIGHT:true, field.KEY_MOUSE_FIRE:true}
		await RenderingServer.frame_post_draw
		var now := Time.get_ticks_usec()
		var elapsed := (now - previous) / 1000.0
		var update_start := maxi(previous, frame_started)
		var draw_start := maxi(update_start, draw_started)
		var update := (draw_start - update_start) / 1000.0
		var draw := (now - draw_start) / 1000.0
		var between := (update_start - previous) / 1000.0
		samples.append(elapsed)
		update_samples.append(update)
		draw_samples.append(draw)
		between_samples.append(between)
		if elapsed >= 50.0:
			hitches.append({"frame":frame, "ms":elapsed, "update":update, "draw":draw, "between":between})
		previous = now
		await get_tree().process_frame
	var phase := "start" if traverse else "combat"
	if not samples.is_empty():
		print("PHASES %02d %s update[%s] draw[%s] between[%s] hitches=%d" % [chapter, phase,
			frame_stats(update_samples, false), frame_stats(draw_samples, false), frame_stats(between_samples, false), hitches.size()])
		hitches.sort_custom(func(a: Dictionary, b: Dictionary): return a.ms > b.ms)
		for i in mini(5, hitches.size()):
			print("HITCH %02d %s %s" % [chapter, phase, hitches[i]])
	return samples


func frame_stats(samples: PackedFloat64Array, include_rate := true) -> String:
	var duration := 0.0
	for dt in samples:
		duration += dt
	samples.sort()
	var count := samples.size()
	var rate := "fps=%.1f " % (1000 * count / duration) if include_rate and duration > 0.0 else ""
	return rate + "p95=%.1f p99=%.1f max=%.1f" % [samples[ceili(count * 0.95) - 1],
		samples[ceili(count * 0.99) - 1], samples[-1]]
