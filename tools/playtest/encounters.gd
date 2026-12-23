extends SceneTree
## Run fourth sectors through the actual field screen, including camera and objectives.
## Pass 1-based expedition numbers after --. With screenshots and a renderer,
## write frames into the directory named by D.
const Bot = preload("res://scripts/dev/scavenge_bot.gd")
const STEP := 1.0/30.0
var main
var game
var pictures := false
var args := OS.get_cmdline_user_args()
var failed := false


func _initialize() -> void:
	call_deferred("run")


func run() -> void:
	game = root.get_node("Game")
	game.persist = false
	main = load("res://scenes/main.tscn").instantiate()
	root.add_child(main)
	await process_frame
	pictures = args.has("screenshots")
	var requested := Array(args).filter(func(s): return s.is_valid_int())
	for i in 8:
		if requested.is_empty() or str(i+1) in requested:
			await visit(i)
	main.queue_free()
	await process_frame
	OS.delay_msec(650)
	await process_frame
	quit(int(failed))


func frame(name: String) -> void:
	if not pictures:
		return
	await process_frame
	await RenderingServer.frame_post_draw
	var path := OS.get_environment("D").path_join(name+".png")
	if root.get_texture().get_image().save_png(path) != OK:
		failed = true


func visit(tier: int) -> void:
	game.new_game(["Ash","Lime","Jet"])
	var route := ["nw","n","ne","e","se","s","sw","w"]
	for i in tier:
		var rid: String = route[i]
		game.choose_region(rid)
		game.bank_scavenge({"state":"extracted","field_mission":rid+"-2","expedition":true,"survivor":true}, rid)
		for member in game.save.machines:
			game.add_xp(member,150)
	var region: String = route[tier]
	game.choose_region(region)
	var trip = game.Expedition.new(game,region,2012+tier*53)
	trip.sector = 3
	trip.branch = "shelter"
	trip.picks = ["Firebreak","Dig In","Reprieve"]
	trip.lead = game.save.machines[0].duplicate()
	trip.support = game.save.machines[1].duplicate()
	await main.goto("scavenge",{"region":region, "run":trip,"partner_id":trip.lead.id,"support_id":trip.support.id})
	var field = main.current
	while not field.started:
		await process_frame
	field.set_process(false)
	var sim = field.sim
	var bot := Bot.new(sim)
	bot.detour_to_pads = false
	var shots := {}
	var frames := 0
	var charge_frames := 0
	while sim.state=="playing" and sim.time<240.0:
		var controls := bot.chapter_controls()
		sim.look(controls.turn,controls.lift)
		var move: Vector2 = controls.move
		field.keys = {KEY_W:move.y>0,KEY_S:move.y<0,KEY_A:move.x<0,KEY_D:move.x>0,field.KEY_MOUSE_FIRE:controls.fire}
		field.dash_queued = controls.dash
		field._process(STEP)
		frames+=1
		if not field._showing_pilot() or field.camera.position.distance_to(sim.eye_position()) < 0.45 or not field._rendering_world:
			push_error("Lost the third-person view")
			failed = true
			break
		var event = sim.encounter()
		if tier==3 and sim.dynamics.leader.get("running_fault",false):
			var boss: Dictionary = sim.dynamics.leader
			var actor = field.sprites.get(boss.id)
			if actor==null or not actor.is_visible_in_tree() or actor.at.distance_to(boss.pos)>0.1:
				push_error("Faultbreaker did not follow the charge")
				failed = true
				break
			charge_frames+=1
			if pictures and not shots.has("fault") and field.camera.is_position_in_frustum(actor.global_position):
				shots.fault = true
				await frame("fault")
		if event!=null and event.started and event.elapsed>0.6:
			var id := "stage%d-%d" % [tier+1,sim.dynamics.phase]
			if event.count>0:
				id += "-next"
			if not shots.has(id) and (event.target>=0 or event.elapsed>2.0):
				shots[id]=true
				await frame(id)
		if frames%600==0:
			await process_frame
	var pass_case: bool = sim.state=="extracted" and sim.fieldwork.passage.done and (trip.info.boss=="" or sim.dynamics.breaks==2)
	if tier==3:
		pass_case = pass_case and charge_frames>30
		print("Charge frames ",charge_frames)
	print("ENCOUNTER ",tier+1," ",sim.state," ",snappedf(sim.time,0.1),"s ",field.objective.text," frames ",frames)
	if not pass_case:
		failed = true
		push_error("Failed %d at %s" % [tier+1,sim.pos])
	await main.goto("title")
