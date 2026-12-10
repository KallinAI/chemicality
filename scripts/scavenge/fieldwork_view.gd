extends Node3D
## Survey equipment stays at its field site; its lamps record local progress.
const Terrain = preload("res://scripts/scavenge/terrain.gd")
const AMBER := Color("#ffb349")
const BLUE := Color("#67d9ef")
const GREEN := Color("#65ed9f")
var lamps: Array[MeshInstance3D] = []
var dishes: Array[Node3D] = []
var payloads: Array[Node3D] = []
var strips: Array[Node3D] = []
var indicators: Array[StandardMaterial3D] = []
var displayed_site := -2
var displayed_step := -1
var displayed_live := false

func _init(sim) -> void:
	var route = sim.fieldwork
	for i in route.steps.size():
		var action: String = route.steps[i]["action"]
		var base := Node3D.new()
		add_child(base)
		var site: Vector2 = route.sites[i]
		base.position = sim.level.on_floor(site)
		var unit := Terrain.instrument(Terrain.CACHE if action in ["salvage","decode"] else Terrain.RELAY)
		base.add_child(unit)
		var cargo := Terrain.instrument(preload("res://assets/art/scavenge/field/reactor-cell.glb"))
		base.add_child(cargo)
		cargo.position = Vector3(0.5,0.5,0.0)
		cargo.scale *= 0.8
		payloads.append(cargo)
		var sockets := Node3D.new()
		base.add_child(sockets)
		strips.append(sockets)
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
		base.add_child(lamp)
		lamps.append(lamp)
		indicators.append(material)
		add_child(Terrain.ground_light(site, 3.0 if sim.rule_is("irradiated") else 1.65, Color(BLUE,0.5), true, sim.level))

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
	var route = sim.fieldwork
	var live: bool = sim.working_route()
	var cursor := int(route.fuse_hits) if live and route.steps[route.index].action == "isolate" else floori(route.work / 5.0)
	if route.index != displayed_site or live != displayed_live or cursor != displayed_step:
		displayed_site = route.index
		displayed_step = cursor
		displayed_live = live
		for i in lamps.size():
			var done: bool = i < route.index
			var selected: bool = live and i == route.index
			var action: String = route.steps[i].action
			payloads[i].visible = (action == "salvage" and not done) or (action == "install" and done)
			indicators[i].albedo_color = GREEN if done else (AMBER if selected else BLUE.darkened(0.65))
			if not selected:
				lamps[i].scale = Vector3.ONE * 0.8
			for j in strips[i].get_child_count():
				var strip := strips[i].get_child(j) as Node3D
				strip.visible = not done and (not selected or j >= cursor)
				if action == "isolate":
					strip.get_child(-1).visible = selected and j == cursor
	if not live:
		return
	var i: int = route.index
	lamps[i].scale = Vector3.ONE * (1.3 + 0.3*sin(sim.time*4.5))
	if dishes[i] != null:
		dishes[i].rotation.y = sim.time * (0.7 if route.work == 0 else 0.16)
	if cursor < strips[i].get_child_count():
		var current := strips[i].get_child(cursor) as Node3D
		current.rotation.y = sim.time * 2.0
		current.scale = Vector3.ONE * (0.85 + sin(sim.time*5)*0.13)
