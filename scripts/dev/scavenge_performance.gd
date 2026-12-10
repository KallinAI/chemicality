extends Node
## Run a visible build with -- --scavenge-performance (no fixed-fps flag).
## The same seed and movement sequence exercise the start and occupied beacon room.
@onready var main = get_parent()

func _ready() -> void:
	call_deferred("campaign")

func campaign() -> void:
	Game.new_game(["Pip", "Rivet", "Moss"], ["Li", "Na", "Ne"])
	for rid: String in ["nw", "n", "ne", "e", "se", "s", "sw", "w"]:
		for suffix: String in ["1", "1b", "2", "2b", "3", "3b"]:
			var id := rid + suffix
			var stage := Game.stage_by_id(id)
			Game.apply_results({"stage":stage, "victory":true, "rows":[], "leftover":0,
				"points":{}, "core_hp":20, "core_max":20, "waves_cleared":10, "waves_total":10})
			if Game.field_slot(stage):
				var chapter := int(Game.field_mission(id).chapter)
				if not await play(id, rid, chapter, 2012 + chapter * 13):
					get_tree().quit(1)
					return
	print("PERF complete")
	get_tree().quit()

func play(id: String, rid: String, chapter: int, seed_value: int) -> bool:
	var launch := Time.get_ticks_usec()
	main.goto("scavenge", {"region":rid, "seed":seed_value, "field_mission":id})
	await get_tree().process_frame
	var field = main.current
	while field.overlay.deploy.disabled:
		await get_tree().process_frame
	var ready := Time.get_ticks_usec()
	field._begin()
	var field_frames: PackedFloat64Array = await sample_frames(field, 360, true, ready)
	if field.sim.time < 1.0 or field.paused or field_frames.size() != 360:
		push_error("Performance run did not record 360 active field frames")
		return false
	print("PERF %02d load=%.3f %s" % [chapter, (ready-launch)/1e6, frame_stats(field_frames)])
	# Exercise all three normal extraction packs together while turning and firing.
	for wave: Dictionary in field.sim.cfg.extraction.waves:
		field.sim._send_wave(wave.pack, 0, true)
	var combat_frames: PackedFloat64Array = await sample_frames(field, 540, false)
	if combat_frames.is_empty():
		push_error("No combat frames recorded")
		return false
	print("COMBAT %02d frames=%d %s" % [chapter, combat_frames.size(), frame_stats(combat_frames)])
	Game.bank_scavenge({"state":"extracted","field_mission":id,"survivor":chapter==1},rid)
	return true

func sample_frames(field, count: int, traverse: bool, previous: int = 0) -> PackedFloat64Array:
	var samples := PackedFloat64Array()
	if previous == 0:
		previous = Time.get_ticks_usec()
	for frame in count:
		if field.sim.state != "playing" or field.paused:
			break
		if traverse and frame == 180:
			field.sim.pos = field.sim.exit_pos() + Vector2(2, 0)
		field.keys = {KEY_W:traverse and frame < 180, KEY_D:not traverse,
			KEY_RIGHT:true, field.KEY_MOUSE_FIRE:true}
		await RenderingServer.frame_post_draw
		var now := Time.get_ticks_usec()
		samples.append((now - previous) / 1000.0)
		previous = now
		await get_tree().process_frame
	return samples


func frame_stats(samples: PackedFloat64Array) -> String:
	var duration := 0.0
	for dt in samples:
		duration += dt
	samples.sort()
	var count := samples.size()
	return "fps=%.1f p95=%.1f p99=%.1f max=%.1f" % [
		1000 * count / duration, samples[ceili(count * 0.95) - 1],
		samples[ceili(count * 0.99) - 1], samples[-1]]
