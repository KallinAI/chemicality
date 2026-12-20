extends SceneTree

const Sim = preload("res://scripts/scavenge/sim.gd")
const Bot = preload("res://scripts/dev/scavenge_bot.gd")
const View = preload("res://scripts/scavenge/listening_yard_view.gd")
const Mission = preload("res://scripts/scavenge/listening_operation.gd")
var failures := 0


func _initialize() -> void:
	call_deferred("run_checks")


func check(passed: bool, message: String) -> void:
	if not passed:
		failures += 1
	print("PASS " if passed else "FAIL ", message)


func _face(sim, point: Vector3) -> void:
	var aim: Vector3 = point - sim.eye_position()
	sim.yaw = Vector2(aim.x, aim.z).angle()
	sim.pitch = atan2(aim.y, Vector2(aim.x, aim.z).length())


func _fire(sim, point: Vector3) -> void:
	_face(sim, point)
	sim.companion = {"type":"transition"}
	sim.fieldwork.strike_equipment(sim, sim.eye_position(), sim.sight_direction())


func _cavity_connected(sim, radius: float) -> bool:
	var area := Rect2(34, 25, 14, 16)
	var stride := 0.25
	var width := int(area.size.x / stride) + 1
	var height := int(area.size.y / stride) + 1
	var start := Vector2i((Vector2(41, 33) - area.position) / stride)
	var visited := PackedByteArray()
	visited.resize(width * height)
	var queue: Array[Vector2i] = [start]
	visited[start.y * width + start.x] = 1
	var cursor := 0
	while cursor < queue.size():
		var at := queue[cursor]
		cursor += 1
		if at.x == 0 or at.y == 0 or at.x == width - 1 or at.y == height - 1:
			return true
		for direction: Vector2i in [Vector2i.LEFT, Vector2i.RIGHT, Vector2i.UP, Vector2i.DOWN]:
			var next := at + direction
			var index := next.y * width + next.x
			if visited[index] == 1:
				continue
			visited[index] = 1
			if sim.level.footprint_open(area.position + Vector2(next) * stride, radius):
				queue.append(next)
	return false


func _visual_checks(sim) -> void:
	var view := View.new(sim)
	root.add_child(view)
	var meshes := view.find_children("*", "MeshInstance3D", true, false)
	var triangles := 0
	for part: MeshInstance3D in meshes:
		for surface in part.mesh.get_surface_count():
			var arrays: Array = part.mesh.surface_get_arrays(surface)
			triangles += (arrays[Mesh.ARRAY_INDEX].size() if arrays[Mesh.ARRAY_INDEX] != null else arrays[Mesh.ARRAY_VERTEX].size()) / 3
	print("MISSION GEOMETRY meshes=", meshes.size(), " triangles=", triangles)
	check(meshes.size() <= 40 and triangles <= 20000, "mineral geometry stays within material-batch and triangle budgets")
	check(view.find_children("*", "Label3D", true, false).is_empty(), "colony has no floating or stencilled labels")
	for item: Dictionary in view.moving.values():
		check(item.node.get_parent() == view, "moving plate has its own branch outside static colony")
		if not item.solid.enabled:
			check(item.node.position.y + float(item.height) < float(item.floor), "open fissure retracts completely into its root")
	view.free()


func run_checks() -> void:
	var cfg: Dictionary = root.get_node("Game").scavenge
	var early = Sim.new(cfg, 2038, "transition", 0, "Ti", false, cfg.campaign_missions[1])
	_fire(early, early.level.on_floor(Mission.FEED, 1.45))
	var colony = early.fieldwork.authored_operation()
	check(colony.feed_cut and not colony.entered, "the filament is reachable before entering the yard")
	early.events.clear()
	early.pos = Mission.FEED + Vector2.DOWN * 4.0
	early.fieldwork.advance(early, 0.1)
	check(early.events.is_empty() and colony.caller_waiting, "crossing the threshold after an early cut keeps the caller cue")
	for region in ["transition", "noble"]:
		for route in ["protected", "direct", "caller"]:
			var sim = Sim.new(cfg, 2038, region, 0, "Ti" if route == "caller" else "", false, cfg.campaign_missions[1])
			var field = sim.fieldwork
			var mission = field.authored_operation()
			check(sim.level.mission_layout == "listening_yard", region + " uses authored yard")
			check(not sim._clear_path(Vector2(41, 40), Vector2(41, 35), 0.35), "sealed south door blocks movement")
			check(not sim.level.line_of_sight(Vector2(41, 40), Mission.RECORDER), "sealed receiver blocks sight")
			check(not _cavity_connected(sim, 0.08), "closed cavity has no diagonal corner bypass")
			var watertight := true
			for n in 120:
				var ray := Vector3(cos(n * TAU / 120), 0, sin(n * TAU / 120))
				watertight = watertight and sim.level.mission_ray(sim.level.on_floor(Vector2(41, 33), 1.0), ray, 12.0) < 12.0
			check(watertight, "closed mineral perimeter blocks shots through every seam")
			sim.pos = Mission.FEED + Vector2(0, 4)
			field.advance(sim, 0.1)
			_fire(sim, sim.level.on_floor(Mission.FEED, 1.45))
			check(mission.feed_cut and mission.beat == 1, "shooting the ringing filament silences lure")
			field.advance(sim, 60.0)
			check(mission.alarm_pulses == 0 and mission.beat == 1, "cut carrier cancels alarm and idle time cannot advance objectives")
			if route == "caller":
				check(mission.caller_waiting and mission.station() == Mission.CALLER and sim.wild.pos == Mission.CALLER, "the wild caller is the marked third route")
				sim.pos = Mission.CALLER + Vector2.DOWN
				sim.companion = {"type":"transition"}
				sim.call_cooldown = 12.0
				var defenders: int = sim.enemies.size()
				sim._update_wild(1.5)
				field.advance(sim, 0.1)
				check(sim.wild.calmed and sim.call_cooldown == sim.call_left, "a companion halves the time to earn trust and refreshes its skill")
				check(mission.choice == route and mission.beat == 2 and not sim.mission_ready(), "the caller opens the colony without skipping delivery")
				check(sim._clear_path(Vector2(41, 40), Vector2(41, 35), 0.35) and sim._clear_path(Vector2(39, 30), Vector2(39, 26), 0.35), "the caller opens both passages")
				check(sim.enemies.size() == defenders and not sim.enemies.any(func(e): return e.get("mission_group") == "breach" and e.awake), "singing keeps the flank reserve dormant and summons no ambush")
			elif route == "protected":
				sim.pos = Mission.SERVICE + Vector2(1.7, 0)
				_face(sim, sim.level.on_floor(Mission.SERVICE, 1.35))
				field.advance(sim, 0.1)
				check(mission.service_used and mission.choice == route, "facing the resonator engages protected route")
				check(sim._clear_path(Vector2(35, 33), Vector2(39, 33), 0.35), "west service door opens")
				check(not sim._clear_path(Vector2(41, 40), Vector2(41, 35), 0.35), "protected route keeps south door sealed")
				check(not sim.level.line_of_sight(Vector2(33, 43), Vector2(40, 43)), "raised baffle breaks hostile sight")
				check(not sim.level.line_of_sight(Vector2(33, 39), Vector2(44, 43)), "upper plate shelters the walk from resonator to western fissure")
				var flow: PackedInt32Array = sim.level.distances(sim.level.cell_at(Mission.RECORDER))
				var entry: Vector2i = sim.level.cell_at(Mission.SERVICE + Vector2(1.6, 0))
				check(flow[entry.y * sim.level.size + entry.x] > 0, "protected fissure fits the enemy and route flow grid")
			else:
				sim.pos = Mission.BREACH + Vector2(0, 4)
				_fire(sim, sim.level.on_floor(Mission.BREACH, 1.45))
				check(mission.direct_used and mission.choice == route, "shooting exposed seam chooses direct route")
				check(sim._clear_path(Vector2(41, 40), Vector2(41, 35), 0.35), "direct south door opens")
				check(sim.level.line_of_sight(Vector2(33, 43), Vector2(40, 43)), "direct route leaves firing lane exposed")
				check(sim.level.line_of_sight(Vector2(33, 39), Vector2(44, 43)), "direct route leaves upper approach exposed")
				check(sim.enemies.any(func(e): return e.get("mission_group", "") == "breach" and e.awake), "direct breach wakes finite flank reserve")
			check(_cavity_connected(sim, 0.35), route + " route connects the player footprint through the cavity")
			if OS.get_cmdline_user_args().has("--visuals") and region == "transition":
				_visual_checks(sim)
			var remaining: int = sim.enemies.size()
			sim.pos = Mission.RECORDER
			field.advance(sim, 0.1)
			check(mission.carrying and mission.beat == 3, "physical echo pickup begins pursuit")
			check(sim.enemies.filter(func(e): return e.get("mission_group", "") == "pursuit" and e.awake).size() == 3, "pickup wakes three complementary pursuit enemies")
			field.advance(sim, 100.0)
			sim._reinforce(1000.0)
			check(field.active() and sim.enemies.size() == remaining, "waiting never completes delivery or adds endless pursuit")
			sim.pos = Mission.UPLINK + Vector2(0, 1)
			field.advance(sim, 0.1)
			check(not field.active() and mission.completed, "physical delivery completes without a hidden hold or kill requirement")
			if route == "caller":
				sim.state = "abandoned" if region == "transition" else "extracted"
				check(sim.result().creature == ("" if sim.state == "abandoned" else "Ti"), "the caller only comes home on extraction")
	if OS.get_cmdline_user_args().has("--bot"):
		for route in ["protected", "direct", "caller"]:
			var sim = Sim.new(cfg, 2038, "transition", 0, "Ti" if route == "caller" else "", false, cfg.campaign_missions[1])
			sim.companion = {"type":"transition", "name":"Rivet"}
			var bot := Bot.new(sim, false)
			bot.listening_route = route
			var damage := 0.0
			for tick in 30 * 220:
				if not sim.working_route() or sim.state != "playing":
					break
				var control: Dictionary = bot.chapter_controls()
				sim.step(1.0 / 30.0, control.move, control.turn, control.lift, control.fire, control.dash)
				for event: Dictionary in sim.events:
					if event.type == "hurt":
						damage += float(event.get("damage", 0.0))
			print("BOT ", route, " state=", sim.state, " time=", snappedf(sim.time, 0.1), " hp=", snappedf(sim.hp, 0.1), " damage=", damage, " pos=", sim.pos, " beat=", sim.fieldwork.authored[0].beat, " kills=", sim.kills)
			check(not sim.working_route() and sim.state == "playing" and sim.fieldwork.authored[0].choice == route, route + " bot completes authored route using ordinary inputs")
	if OS.get_cmdline_user_args().has("--reckless"):
		for route in ["protected", "direct"]:
			var sim = Sim.new(cfg, 2038, "transition", 0, "", false, cfg.campaign_missions[1])
			sim.companion = {"type":"transition", "name":"Rivet"}
			var bot := Bot.new(sim, false)
			var mission = sim.fieldwork.authored_operation()
			var damage := 0.0
			for tick in 30 * 150:
				if not sim.working_route() or sim.state != "playing":
					break
				bot._paths.clear()
				var goal: Vector2 = mission.station()
				var target := Vector3.INF
				var fire := false
				if mission.beat == 0:
					target = mission.target(sim.level)
					fire = true
				elif mission.beat == 1:
					if route == "direct":
						goal = mission.BREACH + Vector2(0, 3)
						target = sim.level.on_floor(mission.BREACH, 1.45)
						fire = true
					else:
						target = sim.level.on_floor(mission.SERVICE, 1.35)
				var waypoint: Vector2 = bot._chapter_waypoint(goal)
				var direction: Vector2 = sim.pos.direction_to(waypoint)
				if target.is_finite():
					_face(sim, target)
					fire = fire and sim.eye_position().distance_to(target) < 17.0
				else:
					sim.yaw = direction.angle()
					sim.pitch = 0.0
				if sim.pos.distance_to(goal) < 0.4:
					direction = Vector2.ZERO
				var forward: Vector2 = sim.forward()
				var movement := Vector2(direction.dot(Vector2(-forward.y, forward.x)), direction.dot(forward))
				sim.step(1.0 / 30.0, movement, 0, 0, fire, false)
				for event: Dictionary in sim.events:
					if event.type == "hurt":
						damage += float(event.get("damage", 0.0))
			print("RECKLESS ", route, " state=", sim.state, " time=", snappedf(sim.time, 0.1), " hp=", snappedf(sim.hp, 0.1), " damage=", damage, " pos=", sim.pos, " beat=", mission.beat, " kills=", sim.kills, " delivered=", not sim.working_route())
	print("LISTENING CHECKS failures=", failures)
	quit(int(failures > 0))
