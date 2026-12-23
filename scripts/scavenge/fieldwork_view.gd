extends Node3D
## Survey equipment stays at its field site; its lamps record local progress.
const Crawler = preload("res://scripts/scavenge/crawler_view.gd")
const Terrain = preload("res://scripts/scavenge/terrain.gd")
const Detail = preload("res://scripts/scavenge/environment_detail.gd")
const GRAPHITE := Color("#202b37")
const COPPER := Color("#db5424")
const IVORY := Color("#f3deaf")
static var fittings: Dictionary[String, ArrayMesh] = {}
const AMBER := Color("#ffb349")
const BLUE := Color("#67d9ef")
const GREEN := Color("#65ed9f")
const STEEL := Color("#4f626c")
var lamps: Array[MeshInstance3D] = []
var dishes: Array[Node3D] = []
var payloads: Array[Node3D] = []
var strips: Array[Node3D] = []
var displays := {}
var indicators: Array[StandardMaterial3D] = []
var displayed_site := -2
var displayed_step := -1
var displayed_live := false
var equipment: Array[Node3D] = []
var operation_views := {}
var authored_view: Node3D
var carriers := {}
var herd := []
var last_time := 0.0
const CrossingView = preload("res://scripts/scavenge/crossing_view.gd")
var crossing_view: CrossingView

func _init(sim) -> void:
	var route = sim.fieldwork
	if route.passage != null or (sim.dynamics!=null and sim.dynamics.sector==4):
		crossing_view = CrossingView.new()
		add_child(crossing_view)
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
		if action=="passage":
			# The event owns its own active sites and beacons.
			base.hide()
			continue
		var site: Vector2 = route.sites[i]
		base.position = sim.level.on_floor(site)
		var unit: Node3D
		if action in ["recover", "decode"]:
			unit = _instrument("cradle")
			if action == "decode":
				var reader := _instrument("record")
				reader.position.y = 1.125
				unit.add_child(reader)
				displays[i] = [reader]
		elif action not in ["intercept", "sequence", "boost", "escort"]:
			unit = Terrain.instrument(Terrain.CACHE if action in ["salvage", "assault"] else Terrain.RELAY)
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
				if route.steps[i].get("carrier", false):
					var animal := _collared()
					carriers[i] = animal
					sockets.add_child(animal)
				else:
					sockets.add_child(_courier())
				sockets.add_child(_instrument("record"))
			"track":
				var marker := Node3D.new()
				_part(marker, globe_mesh(), BLUE, Vector3.ZERO, true)
				marker.add_child(_instrument("gimbal"))
				_ring(marker, 0.35, 0.41, IVORY, Vector3.ZERO, false)
				_ring(marker, 0.44, 0.47, BLUE, Vector3.ZERO).rotation.z = PI / 3
				sockets.add_child(marker)
			"sequence":
				base.add_child(_instrument("repeater"))
				_box(base, Vector3(0.13, 2.6, 0.13), STEEL, Vector3(0,1.3,0))
				for j in 3:
					var key := Node3D.new()
					sockets.add_child(key)
					key.position = route.panel_position(sim.level, i, j) - base.position
					_part(key, globe_mesh(), [BLUE,AMBER,GREEN][j], Vector3.ZERO, true)
					_ring(key, 0.24, 0.31, GRAPHITE, Vector3(0,-0.14,0), false)
					_ring(key, 0.26, 0.29, IVORY, Vector3(0,0.12,0), false)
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
			var crate := _instrument("cradle")
			base.add_child(crate)
			crate.position = sim.level.on_floor(other) - base.position
			add_child(Terrain.ground_light(other, 1.65, Color(BLUE,0.5), true, sim.level))
			displays[i] = []
			for point: Vector2 in route.readers[i]:
				var tape := _instrument(route.steps[i].get("prop", "record"))
				sockets.add_child(tape)
				displays[i].append(tape)
				tape.position = sim.level.on_floor(point, 1.125) - base.position
		if action in ["decode","isolate"]:
			for point: Vector2 in route.readers[i]:
				var strip := Terrain.instrument(preload("res://assets/art/scavenge/field/reactor-cell.glb"))
				sockets.add_child(strip)
				strip.position = sim.level.on_floor(point,1.45 if action == "isolate" else 0.25) - base.position
				strip.scale *= 0.56
				if action == "isolate":
					if route.steps[i].get("choice", false):
						var side := sockets.get_child_count() - 1
						var label := _label(strip, ["DEN  /  shortcut","NEST  /  clear pack","ROOT  /  silence"][side], Vector3.UP * (1.3 if side != 1 else 2.5))
						label.pixel_size = 0.011
						label.modulate = [GREEN,AMBER,BLUE][side]
					if route.steps[i].get("chime", false):
						var gem := CylinderMesh.new()
						gem.radial_segments = 5
						gem.bottom_radius = 0.27
						gem.top_radius = 0
						gem.height = 1.25
						_part(strip, gem, BLUE, Vector3(0,0.35,0), true)
						_part(strip, gem, BLUE, Vector3(0,-0.35,0), true).rotation.z = PI
						_ring(strip,0.36,0.41,IVORY,Vector3.ZERO)
					var filament := MeshInstance3D.new()
					filament.mesh = globe_mesh()
					strip.add_child(filament)
		dishes.append(unit.find_child("Dish", true, false) as Node3D)
		var lamp := MeshInstance3D.new()
		var globe := SphereMesh.new()
		globe.radius = 0.071
		globe.height = 0.142
		globe.radial_segments = 10
		globe.rings = 5
		var material := StandardMaterial3D.new()
		material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		globe.material = material
		lamp.mesh = globe
		lamp.position.y = 0.67 if action in ["salvage", "assault"] else 1.72
		lamp.visible = action in ["assault", "salvage", "install", "defend"]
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
		if sim.dynamics != null and sim.dynamics.tier == 4:
			for i in 3:
				var animal := _collared()
				animal.scale = Vector3.ONE * (0.6 + 0.10 * i)
				animal.hide()
				add_child(animal)
				herd.append(animal)
		var sled := _courier(true)
		sled.position.y = 0.8
		base.add_child(sled)
		for point in range(0, operation.path.size(), 3):
			add_child(Terrain.ground_light(operation.path[point], 0.24, Color(BLUE, 0.6), true, sim.level))
		var dock: Vector2 = operation.path[-1]
		add_child(Terrain.ground_light(dock, 2.0, Color(GREEN, 0.65), true, sim.level))
		_label(self, "SURVEY DOCK", sim.level.on_floor(dock, 2.4))
	var cage := _instrument("gimbal")
	cage.position.y = 1.35
	base.add_child(cage)
	_ring(cage, 0.36, 0.4, IVORY, Vector3.ZERO, false)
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
	operation_views[index] = {"cage":cage, "core":core, "label":label, "relay_labels":relay_labels, "relay_lights":relay_lights}


func _sync_operation(sim, index: int) -> void:
	var operation = sim.fieldwork.operations[index]
	var view: Dictionary = operation_views[index]
	if operation.action == "escort":
		equipment[index].position = sim.level.on_floor(operation.at)
		for i in herd.size():
			var offset: float = operation.traveled + (1 + i) * 1.9
			var creature: Node3D = herd[i]
			creature.visible = offset < operation.length
			if not creature.visible:
				continue
			var at: Vector2 = operation.path[0]
			for j in range(1, operation.path.size()):
				var next: Vector2 = operation.path[j]
				var leg := at.distance_to(next)
				if offset <= leg:
					_follow_path(creature, sim, at.move_toward(next, offset), at.direction_to(next), 1.7 * creature.scale.x)
					break
				offset -= leg
				at = next
	var color := Color("#ff6957") if operation.disabled else (AMBER if operation.brake_locked else GREEN.lerp(BLUE, operation.integrity / 100.0))
	if operation.echo_shield:
		color = Color("#70ffe3")
	var cage: MeshInstance3D = view.cage
	var pace := 2.4 if operation.echo_shield else (1.5 if operation.companion_repair else 0.37)
	cage.rotation.y = fmod(cage.rotation.y + maxf(0.0, sim.time - float(view.get("last_sync", sim.time))) * pace, TAU)
	view.last_sync = sim.time
	cage.rotation.x = sin(sim.time * 1.35) * (0.19 if operation.companion_repair else 0.055)
	view.core.material_override.albedo_color = color
	view.core.material_override.emission = color
	view.core.scale = Vector3.ONE * (1.0 + 0.12 * sin(sim.time * (8.0 if operation.disabled else 3.0)))
	var text := "%s · %d%%" % ["SLED" if operation.action == "escort" else "CORE", roundi(operation.integrity)]
	if operation.echo_shield:
		text += "\nECHO SHIELD"
	elif operation.brake_locked and not operation.disabled:
		text += "\nSHOOT GOLD LATCH"
	elif operation.companion_repair:
		text += "\n%s REPAIRING" % String(sim.companion.name).to_upper()
	elif operation.integrity < 100.0 and not sim.companion.is_empty():
		text += "\nCLEAR HOSTILES" if operation.blocked else "\nSTAY WITHIN 6m"
	elif operation.disabled:
		text += "\nFACE CORE · CEASE FIRE TO REPAIR"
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
	mat.emission_energy_multiplier = 0.23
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

func _collared() -> Node3D:
	var root := Node3D.new()
	var animal := Crawler.new()
	animal.position.y = -1.7
	root.add_child(animal)
	_box(root, Vector3(0.08, 0.95, 0.08), STEEL, Vector3(0, -0.50, 0))
	_box(root, Vector3(0.38, 0.28, 0.37), AMBER, Vector3.ZERO, true)
	_ring(root, 0.33, 0.38, AMBER, Vector3.ZERO, true)
	return root


func _follow_path(node: Node3D, sim, at: Vector2, heading: Vector2, height: float) -> void:
	node.global_position = sim.level.on_floor(at, height)
	if not heading.is_zero_approx():
		node.rotation.y = atan2(-heading.x, -heading.y)
	var animal := node.get_child(0) as Crawler
	animal.pose({"speed":2.5,"flash":0.0,"stagger":0.0}, maxf(0.001,sim.time-last_time), 0.0, 0.0)


func _courier(survey := false) -> Node3D:
	var drone := Node3D.new()
	drone.add_child(_instrument("sled" if survey else "courier"))
	for side: float in [-1.0, 1.0]:
		for end: float in [-1.0, 1.0]:
			var hub := Vector3(side * 0.54, 0.36, end * 0.43)
			_ring(drone, 0.17, 0.235, STEEL, hub, false)
			_ring(drone, 0.152, 0.174, BLUE, hub - Vector3.UP * 0.043)
	if not survey:
		_box(drone, Vector3(0.35, 0.19, 0.41), AMBER, Vector3.ZERO, true)
	return drone

# Bake the small fittings into one shared surface per instrument. They never need
# separate physics bodies or per-frame transforms.
static func _instrument(kind: String) -> MeshInstance3D:
	if not fittings.has(kind):
		var st := Detail._surface()
		match kind:
			"cradle":
				_cradle(st)
			"gimbal":
				_gimbal(st)
			"repeater":
				_repeater(st)
			"sled", "courier":
				_airframe(st, kind == "sled")
			_:
				_cartridge(st, kind)
		st.set_material(Detail.alloy(true))
		fittings[kind] = st.commit()
	var part := MeshInstance3D.new()
	part.mesh = fittings[kind]
	return part


static func _airframe(st: SurfaceTool, survey: bool) -> void:
	var frame := Transform3D.IDENTITY
	Detail._box(st, frame, Vector3(0, 0.24, 0), Vector3(0.57, 0.32, 1.07), GRAPHITE)
	for side: float in [-1.0, 1.0]:
		var x := side * 0.245
		Detail._box(st, frame, Vector3(x, 0.24, 0), Vector3(0.093, 0.23, 1.13), IVORY)
		if survey:
			Detail._beam(st, frame, Vector3(x, 0.08, 0.41), Vector3(x, -0.30, 0.28), 0.067, STEEL)
			Detail._beam(st, frame, Vector3(x, 0.08, -0.41), Vector3(x, -0.30, -0.28), 0.067, STEEL)
			Detail._box(st, frame, Vector3(x, -0.30, 0), Vector3(0.115, 0.085, 1.19), GRAPHITE)
			Detail._beam(st, frame, Vector3(x, -0.30, -0.55), Vector3(x, -0.18, -0.8), 0.11, COPPER)
		var face := Transform3D(Basis(Vector3.UP, PI if side < 0 else 0.0), Vector3(0, 0.23, side * 0.55))
		Detail._plate(st, face, Vector2(0.40, 0.245), COPPER)
		for i in 3:
			Detail._box(st, face, Vector3(0.098 * (i - 1), 0, 0.021), Vector3(0.051, 0.092, 0.016), Color(BLUE, 0.25))
		for end: float in [-1.0, 1.0]:
			var p := Vector3(x, 0.29, end * 0.43)
			var hub := Vector3(side * 0.54, 0.36, end * 0.43)
			Detail._beam(st, frame, p, hub, 0.076, IVORY)
			Detail._tube(st, frame, hub - Vector3.UP * 0.12, hub + Vector3.UP * 0.06, 0.10, COPPER)
			Detail._tube(st, frame, hub - Vector3.UP * 0.134, hub - Vector3.UP * 0.12, 0.077, Color(BLUE, 0.1))


static func _cradle(st: SurfaceTool) -> void:
	var frame := Transform3D.IDENTITY
	Detail._tube(st, frame, Vector3.DOWN * 0.06, Vector3.UP * 0.18, 0.48, GRAPHITE)
	Detail._tube(st, frame, Vector3.UP * 0.18, Vector3.UP * 0.25, 0.41, COPPER)
	Detail._tube(st, frame, Vector3.UP * 0.25, Vector3.UP * 0.86, 0.15, STEEL)
	for side: float in [-1.0, 1.0]:
		Detail._beam(st, frame, Vector3(side * 0.13, 0.29, 0), Vector3(side * 0.47, 0.85, 0), 0.105, IVORY)
		Detail._box(st, frame, Vector3(side * 0.47, 0.86, 0), Vector3(0.12, 0.13, 0.51), COPPER)
		Detail._box(st, frame, Vector3(side * 0.47, 0.93, 0), Vector3(0.05, 0.018, 0.47), BLUE)
	Detail._box(st, frame, Vector3(0, 0.82, 0), Vector3(0.94, 0.095, 0.43), GRAPHITE)


static func _cartridge(st: SurfaceTool, kind: String) -> void:
	var frame := Transform3D.IDENTITY
	var jacket := COPPER if kind == "record" else (Color("#158995") if kind == "cipher" else Color("#bd8e28"))
	Detail._box(st, frame, Vector3.ZERO, Vector3(0.89, 0.50, 0.32), GRAPHITE)
	Detail._box(st, frame, Vector3(0, 0.21, 0), Vector3(0.94, 0.10, 0.39), jacket)
	Detail._box(st, frame, Vector3(0, -0.21, 0), Vector3(0.94, 0.09, 0.39), jacket)
	Detail._box(st, frame, Vector3(0, 0.348, 0), Vector3(0.41, 0.056, 0.07), IVORY)
	for side: float in [-1.0, 1.0]:
		Detail._box(st, frame, Vector3(side * 0.18, 0.30, 0), Vector3(0.045, 0.10, 0.06), STEEL)
		Detail._box(st, frame, Vector3(side * 0.41, 0, 0), Vector3(0.08, 0.47, 0.38), IVORY)
		var face := Transform3D(Basis(Vector3.UP, PI if side < 0 else 0.0), Vector3.ZERO)
		Detail._plate(st, face.translated_local(Vector3(0, 0, 0.164)), Vector2(0.73, 0.31), Color("#11212b"))
		if kind == "record":
			for x: float in [-0.19, 0.19]:
				var p := Vector3(x, 0, 0.17)
				for r in 3:
					Detail._tube(st, face, p, p + Vector3.BACK * (0.03 + r * 0.012), 0.14 - r * 0.046, [STEEL, IVORY, GRAPHITE][r])
		else:
			for i in 11:
				var h := 0.07 + 0.20 * absf(sin(i * 1.77)) if kind == "wind" else (0.21 if i % 3 == 0 else 0.12)
				Detail._box(st, face, Vector3((i - 5) * 0.056, 0, 0.19), Vector3(0.031, h, 0.027), BLUE if i % 3 else AMBER)
		for i in 3:
			Detail._box(st, face, Vector3(0.12 * (i - 1), -0.211, 0.2), Vector3(0.072, 0.034, 0.01), IVORY)
	if kind == "wind":
		for i in 5:
			var x := (i - 2) * 0.153
			Detail._tube(st, frame, Vector3(x, 0.24, 0), Vector3(x, 0.44 + 0.065 * i, 0), 0.042, COPPER)
	elif kind == "cipher":
		for i in 4:
			Detail._box(st, frame, Vector3(0, 0.26 + i * 0.053, 0), Vector3(0.81 - i * 0.084, 0.039, 0.28), IVORY if i % 2 else STEEL)


static func _repeater(st: SurfaceTool) -> void:
	var frame := Transform3D.IDENTITY
	Detail._tube(st, frame, Vector3.DOWN * 0.06, Vector3.UP * 0.21, 0.55, GRAPHITE)
	Detail._tube(st, frame, Vector3.UP * 0.21, Vector3.UP * 0.35, 0.47, COPPER)
	for j in 3:
		var y := 0.82 + j * 0.87
		for side: float in [-1.0, 1.0]:
			Detail._beam(st, frame, Vector3(side * 0.28, y - 0.5, 0), Vector3(side * 0.41, y, 0), 0.079, STEEL)
			Detail._beam(st, frame, Vector3(side * 0.41, y, 0), Vector3(side * 0.28, y + 0.39, 0), 0.064, IVORY)
			Detail._tube(st, frame, Vector3(side * 0.40, y, -0.087), Vector3(side * 0.40, y, 0.087), 0.095, COPPER)
		Detail._tube(st, frame, Vector3(0, y - 0.40, 0), Vector3(0, y - 0.26, 0), 0.193, GRAPHITE)


static func _gimbal(st: SurfaceTool) -> void:
	for i in 6:
		var frame := Transform3D(Basis(Vector3.UP, i * TAU / 6), Vector3.ZERO)
		var p := Vector3(0.385, 0, 0)
		Detail._box(st, frame, p, Vector3(0.14, 0.105, 0.17), COPPER if i % 2 else STEEL)
		Detail._box(st, frame, p + Vector3.RIGHT * 0.072, Vector3(0.01, 0.043, 0.095), IVORY)
		Detail._beam(st, frame, Vector3.RIGHT * 0.201, p, 0.048, GRAPHITE)
		var hinge := Vector3(0.34, 0.095 if i % 2 else -0.095, 0)
		var claw := Vector3(0.23, hinge.y * 2.26, 0)
		Detail._tube(st, frame, p, hinge, 0.036, GRAPHITE)
		Detail._beam(st, frame, hinge, claw, 0.038, COPPER)
		Detail._box(st, frame, claw, Vector3(0.051, 0.067, 0.064), Color("#75e2f1", 0.12))
		for side: float in [-1.0, 1.0]:
			Detail._box(st, frame, Vector3(0.46, 0.001, side * 0.057), Vector3(0.014, 0.048, 0.015), GRAPHITE)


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
	if crossing_view != null:
		crossing_view.sync(sim)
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
					strip.get_child(-1).visible = selected and (j == cursor or route.steps[i].get("choice", false))
	if not live or route.steps[route.index].action != "escort":
		for animal in herd:
			animal.hide()
	if not live or route.in_passage():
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
		part.global_position = sim.level.on_floor(route.courier_at, 0.26 if route.dropped else 1.7)
		if not route.dropped:
			if carriers.has(i):
				var next: Vector2 = route.patrols[i][route.patrol_step]
				_follow_path(part, sim, route.courier_at, route.courier_at.direction_to(next), 1.7)
			else:
				part.rotation.y = sim.time * 0.64
	elif action in ["recover", "decode"]:
		# Pivot each display in its fixed socket, keeping the readout legible from either approach.
		for tape: Node3D in displays[i]:
			var eye: Vector3 = sim.eye_position() - tape.global_position
			tape.rotation.y = atan2(eye.x, eye.z)
	if route.steps[i].get("choice", false):
		for j in 3:
			var gem := strips[i].get_child(j) as Node3D
			var size := 1.05 if route.echo.selected == j else 0.72
			gem.scale = Vector3.ONE * (size + sin(sim.time*4 + j)*0.04)
	elif action in ["decode", "isolate"] and cursor < strips[i].get_child_count():
		var current := strips[i].get_child(cursor) as Node3D
		current.rotation.y = sim.time * 2.0
		current.scale = Vector3.ONE * (0.85 + sin(sim.time*5)*0.13)
	last_time = sim.time
