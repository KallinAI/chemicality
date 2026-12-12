extends Node3D
## Survey equipment stays at its field site; its lamps record local progress.
const Terrain = preload("res://scripts/scavenge/terrain.gd")
const AMBER := Color("#ffb349")
const BLUE := Color("#67d9ef")
const GREEN := Color("#65ed9f")
const STEEL := Color("#4f626c")
var lamps: Array[MeshInstance3D] = []
var dishes: Array[Node3D] = []
var payloads: Array[Node3D] = []
var strips: Array[Node3D] = []
var indicators: Array[StandardMaterial3D] = []
var displayed_site := -2
var displayed_step := -1
var displayed_live := false
var equipment: Array[Node3D] = []
var operation_views := {}
var authored_view: Node3D

func _init(sim) -> void:
	var route = sim.fieldwork
	if not route.authored.is_empty():
		authored_view = preload("res://scripts/scavenge/listening_yard_view.gd").new(sim)
		add_child(authored_view)
		return
	for i in route.steps.size():
		var action: String = route.steps[i]["action"]
		var base := Node3D.new()
		add_child(base)
		equipment.append(base)
		base.visible = not route.steps[i].get("reuse_site", false)
		var site: Vector2 = route.sites[i]
		base.position = sim.level.on_floor(site)
		var unit: Node3D
		if action not in ["intercept", "sequence", "boost", "escort"]:
			unit = Terrain.instrument(Terrain.CACHE if action in ["salvage","decode","recover","assault"] else Terrain.RELAY)
		else:
			unit = Node3D.new()
		base.add_child(unit)
		var cargo := Terrain.instrument(preload("res://assets/art/scavenge/field/reactor-cell.glb"))
		base.add_child(cargo)
		cargo.position = Vector3(0.5,0.5,0.0)
		cargo.scale *= 0.8
		payloads.append(cargo)
		var sockets := Node3D.new()
		base.add_child(sockets)
		strips.append(sockets)
		if route.operations.has(i):
			_build_operation(sim, i, base)
		match action:
			"intercept":
				sockets.add_child(_courier())
				sockets.add_child(_recorder())
			"track":
				var marker := Node3D.new()
				_part(marker, globe_mesh(), BLUE, Vector3.ZERO, true)
				var ring := _ring(marker, 0.35, 0.41, BLUE, Vector3.ZERO)
				ring.rotation.z = PI / 3
				sockets.add_child(marker)
			"sequence":
				var plinth := Terrain.instrument(Terrain.CACHE)
				plinth.scale = Vector3(0.72, 0.46, 0.72)
				base.add_child(plinth)
				_box(base, Vector3(0.13, 2.6, 0.13), STEEL, Vector3(0,1.3,0))
				for j in 3:
					var key := Node3D.new()
					sockets.add_child(key)
					key.position = route.panel_position(sim.level, i, j) - base.position
					_part(key, globe_mesh(), [BLUE,AMBER,GREEN][j], Vector3.ZERO, true)
					_ring(key, 0.19, 0.23, STEEL, Vector3(0,-0.19,0), false)
					var numeral := Label3D.new()
					numeral.text = str(j + 1)
					numeral.billboard = BaseMaterial3D.BILLBOARD_ENABLED
					numeral.pixel_size = 0.0075
					numeral.font_size = 40
					numeral.outline_size = 8
					key.add_child(numeral)
			"boost":
				var gate := Node3D.new()
				sockets.add_child(gate)
				_ring(gate, 0.95, 1.06, BLUE, Vector3(0,0.20,0))
				for j in 3:
					var angle := j * TAU / 3
					var foot := Vector3(cos(angle), 0.0, sin(angle)) * 1.08
					var post := Terrain.instrument(preload("res://assets/art/scavenge/field/reactor-cell.glb"))
					post.scale = Vector3(0.9,1.2,0.9)
					post.position = foot
					gate.add_child(post)
					_box(gate, Vector3(0.13,0.80,0.13), STEEL, foot + Vector3.UP * 0.42)
					_box(gate, Vector3(0.16, 0.14, 0.16), AMBER, foot + Vector3.UP * 0.84, true)
		if action == "recover":
			var other: Vector2 = route.readers[i][1]
			var crate := Terrain.instrument(Terrain.CACHE)
			base.add_child(crate)
			crate.position = sim.level.on_floor(other) - base.position
			add_child(Terrain.ground_light(other, 1.65, Color(BLUE,0.5), true, sim.level))
			for point: Vector2 in route.readers[i]:
				var tape := _recorder()
				sockets.add_child(tape)
				tape.position = sim.level.on_floor(point, 1.2) - base.position
		if action in ["decode","isolate"]:
			for point: Vector2 in route.readers[i]:
				var strip := Terrain.instrument(preload("res://assets/art/scavenge/field/reactor-cell.glb"))
				sockets.add_child(strip)
				strip.position = sim.level.on_floor(point,1.45 if action == "isolate" else 0.25) - base.position
				strip.scale *= 0.56
				if action == "isolate":
					var filament := MeshInstance3D.new()
					filament.mesh = globe_mesh()
					strip.add_child(filament)
		dishes.append(unit.find_child("Dish", true, false) as Node3D)
		var lamp := MeshInstance3D.new()
		var globe := SphereMesh.new()
		globe.radius = 0.13
		globe.height = 0.26
		var material := StandardMaterial3D.new()
		material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		globe.material = material
		lamp.mesh = globe
		lamp.position.y = 1.7
		lamp.visible = action not in ["intercept", "sequence", "boost"]
		base.add_child(lamp)
		lamps.append(lamp)
		indicators.append(material)
		if action not in ["intercept", "boost", "escort"]:
			var radius := 6.0 if action in ["assault", "defend"] else (3.0 if sim.rule_is("irradiated") else 1.65)
			var boundary := Terrain.ground_light(route.sites[i], radius, Color(BLUE,0.5), true, sim.level)
			boundary.position -= base.position
			base.add_child(boundary)


func _label(parent: Node3D, words: String, at: Vector3) -> Label3D:
	var label := Label3D.new()
	label.text = words
	label.position = at
	label.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	label.pixel_size = 0.005
	label.font_size = 32
	label.outline_size = 7
	parent.add_child(label)
	return label


func _build_operation(sim, index: int, base: Node3D) -> void:
	var operation = sim.fieldwork.operations[index]
	if operation.action == "escort":
		var sled := _courier()
		sled.position.y = 0.8
		base.add_child(sled)
		for point in range(0, operation.path.size(), 3):
			add_child(Terrain.ground_light(operation.path[point], 0.24, Color(BLUE, 0.6), true, sim.level))
		var dock: Vector2 = operation.path[-1]
		add_child(Terrain.ground_light(dock, 2.0, Color(GREEN, 0.65), true, sim.level))
		_label(self, "SURVEY DOCK", sim.level.on_floor(dock, 2.4))
	var core := _part(base, globe_mesh(), BLUE, Vector3(0, 1.35, 0), true)
	var label := _label(base, "", Vector3(0, 2.3, 0))
	var relay_labels: Array[Label3D] = []
	var relay_lights: Array[MeshInstance3D] = []
	for i in operation.switches.size():
		var relay := Node3D.new()
		base.add_child(relay)
		relay.position = sim.level.on_floor(operation.switches[i]) - base.position
		_box(relay, Vector3(0.2, 1.3, 0.2), STEEL, Vector3(0, 0.65, 0))
		var light := _part(relay, globe_mesh(), BLUE if i == 0 else AMBER, Vector3(0, 1.25, 0), true)
		relay_lights.append(light)
		relay_labels.append(_label(relay, "", Vector3(0, 2.0, 0)))
		var boundary := Terrain.ground_light(operation.switches[i], 3.5, Color(BLUE if i == 0 else AMBER, 0.45), true, sim.level)
		boundary.position -= base.position
		base.add_child(boundary)
	operation_views[index] = {"core":core, "label":label, "relay_labels":relay_labels, "relay_lights":relay_lights}


func _sync_operation(sim, index: int) -> void:
	var operation = sim.fieldwork.operations[index]
	var view: Dictionary = operation_views[index]
	if operation.action == "escort":
		equipment[index].position = sim.level.on_floor(operation.at)
	var color := Color("#ff6957") if operation.disabled else (AMBER if operation.brake_locked else GREEN.lerp(BLUE, operation.integrity / 100.0))
	view.core.material_override.albedo_color = color
	view.core.material_override.emission = color
	view.core.scale = Vector3.ONE * (1.0 + 0.12 * sin(sim.time * (8.0 if operation.disabled else 3.0)))
	var text := "%s · %d%%" % ["SLED" if operation.action == "escort" else "CORE", roundi(operation.integrity)]
	if operation.disabled:
		text += "\nFACE CORE · CEASE FIRE TO REPAIR"
	elif operation.brake_locked:
		text += "\nSHOOT GOLD LATCH"
	elif operation.integrity < 100.0:
		text += "\nFACE CLOSE · CEASE FIRE TO REPAIR"
	if view.label.text != text:
		view.label.text = text
	for i in view.relay_labels.size():
		var words := "SHIELD · slow / protected" if i == 0 else "DRIVE · fast / exposed"
		words += "\nROUTED" if operation.power_mode == i else "\nSHOOT LIGHT WITHIN RING"
		if view.relay_labels[i].text != words:
			view.relay_labels[i].text = words
		view.relay_lights[i].scale = Vector3.ONE * (1.3 if operation.power_mode == i else 0.8)

func _part(parent: Node3D, mesh: Mesh, color: Color, at: Vector3, lit := false) -> MeshInstance3D:
	var part := MeshInstance3D.new()
	part.mesh = mesh
	var mat := StandardMaterial3D.new()
	mat.albedo_color = color
	mat.emission_enabled = lit
	mat.emission = color
	mat.emission_energy_multiplier = 0.42
	part.material_override = mat
	part.position = at
	parent.add_child(part)
	return part

func _box(parent: Node3D, dims: Vector3, color: Color, at: Vector3, lit := false) -> void:
	var shape := BoxMesh.new()
	shape.size = dims
	_part(parent, shape, color, at, lit)

func _ring(parent: Node3D, inner: float, outer: float, color: Color, at: Vector3, lit := true) -> MeshInstance3D:
	var ring := TorusMesh.new()
	ring.inner_radius = inner
	ring.outer_radius = outer
	ring.rings = 16
	ring.ring_segments = 6
	return _part(parent, ring, color, at, lit)

func _courier() -> Node3D:
	var drone := Node3D.new()
	var fuselage := Terrain.instrument(Terrain.CACHE)
	fuselage.scale = Vector3(0.58,0.46,0.72)
	fuselage.position.y = 0.14
	drone.add_child(fuselage)
	for side: float in [-1.0,1.0]:
		for end: float in [-1.0,1.0]:
			var hub := Vector3(side * 0.54, 0.43, end * 0.43)
			_box(drone, Vector3(0.43,0.09,0.13), STEEL, Vector3(side * 0.40,0.43,end * 0.43))
			_ring(drone, 0.20, 0.26, STEEL.lightened(0.2), hub, false)
			_box(drone, Vector3(0.38, 0.04, 0.065), BLUE, hub, true)
	_box(drone, Vector3(0.36,0.25,0.42), AMBER, Vector3.ZERO, true)
	return drone

func _recorder() -> Node3D:
	var tape := MeshInstance3D.new()
	var shell := BoxMesh.new()
	shell.size = Vector3(0.72, 0.4, 0.16)
	var enamel := StandardMaterial3D.new()
	enamel.albedo_color = AMBER
	enamel.emission_enabled = true
	enamel.emission = AMBER.darkened(0.5)
	shell.material = enamel
	tape.mesh = shell
	var reel := CylinderMesh.new()
	reel.top_radius = 0.105
	reel.bottom_radius = 0.105
	reel.height = 0.18
	reel.radial_segments = 12
	var metal := StandardMaterial3D.new()
	metal.albedo_color = Color("#384957")
	reel.material = metal
	for x in [-0.17, 0.17]:
		var spool := MeshInstance3D.new()
		spool.mesh = reel
		spool.rotation.x = PI / 2
		spool.position.x = x
		tape.add_child(spool)
	return tape

func globe_mesh() -> SphereMesh:
	var mesh := SphereMesh.new()
	mesh.radius = 0.28
	mesh.height = 0.56
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.albedo_color = AMBER
	mesh.material = mat
	return mesh


func sync(sim) -> void:
	if authored_view != null:
		authored_view.sync(sim)
		return
	var route = sim.fieldwork
	var live: bool = sim.working_route()
	var cursor := floori(route.work / route.STRIP_SECONDS)
	if live and route.searching():
		cursor = route.recovered + 1
	elif live and route.steps[route.index].action == "isolate":
		cursor = route.fuse_hits
	elif live and route.steps[route.index].action == "intercept":
		cursor = int(route.dropped)
	if route.index != displayed_site or live != displayed_live or cursor != displayed_step:
		displayed_site = route.index
		displayed_step = cursor
		displayed_live = live
		for i in lamps.size():
			var done: bool = i < route.index
			var selected: bool = live and i == route.index
			var action: String = route.steps[i].action
			var replaced: bool = i + 1 < route.steps.size() and route.steps[i + 1].get("reuse_site", false) and route.index > i
			equipment[i].visible = not replaced and (not route.steps[i].get("reuse_site", false) or route.index >= i)
			payloads[i].visible = (action in ["salvage", "assault"] and not done) or (action in ["install", "defend"] and done)
			indicators[i].albedo_color = GREEN if done else (AMBER if selected else BLUE.darkened(0.65))
			if not selected:
				lamps[i].scale = Vector3.ONE * 0.8
			for j in strips[i].get_child_count():
				var strip := strips[i].get_child(j) as Node3D
				if action == "recover":
					strip.visible = selected and j != route.recovered
				elif action == "intercept":
					strip.visible = selected and j == cursor
				elif action in ["sequence", "track", "boost"]:
					strip.visible = selected
				else:
					strip.visible = not done and (not selected or j >= cursor)
				if action == "isolate":
					strip.get_child(-1).visible = selected and j == cursor
	if not live:
		return
	var i: int = route.index
	if operation_views.has(i):
		_sync_operation(sim, i)
	if route.steps[i].action in ["assault", "defend"]:
		indicators[i].albedo_color = Color("#ff6957") if route.jammed else AMBER.lerp(GREEN, route.work / route.duration())
	lamps[i].scale = Vector3.ONE * (1.3 + 0.3*sin(sim.time*4.5))
	if dishes[i] != null:
		dishes[i].rotation.y = sim.time * (0.7 if route.work == 0 else 0.16)
	var action: String = route.steps[i].action
	if action == "track":
		var marker := strips[i].get_child(0) as Node3D
		marker.global_position = route.aim_point(sim.level)
		marker.rotation.y = sim.time * 2.4
	elif action == "sequence":
		var eye: Vector3 = sim.eye_position()
		for key: Node3D in strips[i].get_children():
			# Print each numeral on the face of its lens, including from behind the mast.
			var numeral := key.get_child(-1) as Label3D
			numeral.position = key.global_position.direction_to(eye) * 0.31
	elif action == "intercept":
		var part := strips[i].get_child(cursor) as Node3D
		part.global_position = sim.level.on_floor(route.courier_at, 0.48 if route.dropped else 1.7)
		if not route.dropped:
			part.rotation.y = sim.time * 0.64
	elif action == "recover":
		for tape: Node3D in strips[i].get_children():
			tape.rotation.y = sim.time * 1.7
	elif action in ["decode", "isolate"] and cursor < strips[i].get_child_count():
		var current := strips[i].get_child(cursor) as Node3D
		current.rotation.y = sim.time * 2.0
		current.scale = Vector3.ONE * (0.85 + sin(sim.time*5)*0.13)
