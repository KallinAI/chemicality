extends RefCounted
## A local route chosen on the paper map. Only a few moths at the front of
## the trail are drawn in the world, leaving the distant skyline clear.
const Park = preload("res://scripts/wilds/sanctuary.gd")
const AIR = Color("#40e1c0")
const EDGE = Color("#143847")
const LIGHT = Color("#ffe593")
var goal := Vector2.INF
var title := ""
var route := PackedVector2Array()
var distance := PackedInt32Array()
var start := Vector2.INF
var moths = []
var groves = []
var wind := 0.0
var wake := 0.0
var glimpse := -1
var watching := 0.0
var age := 0.0
var restored_at := Vector2.INF


func clear():
	goal = Vector2.INF
	start = Vector2.INF
	route.clear()
	distance.clear()
	title = ""
	for moth in moths:
		moth.hide()


func choose(w, point: Vector2, name: String):
	var same = goal == point
	clear()
	if same:
		return
	goal = point
	title = name
	age = 0
	distance = w.level.distances(w.level.cell_at(goal))
	trace(w)


# Follow decreasing grid distances, then cut corners only when the entire
# player footprint fits. A route can be recomputed after any detour.
func trace(w):
	var s = w.sim
	start = s.pos
	route = PackedVector2Array([start])
	var radius = s.cfg.player.radius
	if s._clear_path(start, goal, radius):
		route.append(goal)
		return
	var level = w.level
	var cell = level.cell_at(start)
	var last = level.cell_at(goal)
	var walk = PackedVector2Array([level.center_of(cell)])
	while cell != last:
		var p = level.downhill(cell, distance)
		var next = level.cell_at(p)
		if next == cell:
			clear()
			return
		walk.append(p)
		cell = next
	walk.append(goal)
	var step = 0
	while step < walk.size():
		var current = route[-1]
		var j = step
		# Prefer the path center on turns, giving a running pilot room to steer.
		for k in range(step + 1, walk.size()):
			if not s._clear_path(current, walk[k], radius + .27):
				break
			j = k
		if not s._clear_path(current, walk[j], radius):
			clear()
			return
		if current != walk[j]:
			route.append(walk[j])
		step = j + 1


func along(meters: float) -> Vector2:
	for j in range(1, route.size()):
		var span = route[j - 1].distance_to(route[j])
		if span >= meters:
			return route[j - 1].move_toward(route[j], meters)
		meters -= span
	return goal


# Two curved lobes share a dark outer rim. The warm wing pattern is readable
# against the sunlit salt as well as in a shadowed canyon.
func wing_mesh():
	var surface = SurfaceTool.new()
	surface.begin(Mesh.PRIMITIVE_TRIANGLES)
	var edge = Color("#193843")
	for lobe in 2:
		var outline = (
			[
				Vector3(0, .02, -.16),
				Vector3(.48, .62, -.46),
				Vector3(.94, .73, -.55),
				Vector3(1.02, .49, -.36),
				Vector3(.80, .16, -.08),
				Vector3(.41, .04, .07)
			]
			if lobe == 0
			else [
				Vector3(.02, .04, -.04),
				Vector3(.69, .14, -.09),
				Vector3(.77, -.12, .2),
				Vector3(.46, -.34, .49),
				Vector3(.26, -.26, .48),
				Vector3(.1, -.07, .23)
			]
		)
		var hub = Vector3(.55, .29, -.1) if lobe == 0 else Vector3(.38, -.025, .27)
		var tip = Color("#ffb23d") if lobe == 0 else Color("#14cfb5")
		for i in outline.size():
			var a = outline[i]
			var b = outline[(i + 1) % outline.size()]
			var c = a.lerp(hub, .26)
			var d = b.lerp(hub, .26)
			surface.set_color(edge)
			for p in [a, b, c, b, d, c]:
				surface.add_vertex(p)
			surface.set_color(tip if i % 3 else tip.darkened(.28))
			surface.add_vertex(c)
			surface.add_vertex(d)
			surface.set_color(Color("#fff4ab"))
			surface.add_vertex(hub)
	var material = StandardMaterial3D.new()
	material.vertex_color_use_as_albedo = true
	material.vertex_color_is_srgb = true
	material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	material.cull_mode = BaseMaterial3D.CULL_DISABLED
	surface.set_material(material)
	return surface.commit()


func build(w, r, at):
	var a = r.art
	var mesh = wing_mesh()
	for i in 3:
		var body = a.pivot(w, r.START)
		for side in [-1, 1]:
			var wing = MeshInstance3D.new()
			wing.mesh = mesh
			wing.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			body.add_child(wing)
			wing.scale.x = side
		a.piece(body, "post", Vector3.ZERO, Vector3(.15, .62, .15), EDGE, 0, Vector3(PI / 2, 0, 0))
		body.hide()
		moths.append(body)
	# Wild windflowers mark shortcuts even if the player never opens the map.
	for p in at:
		var reed = a.pivot(w, p)
		for side in [-1, 1]:
			for i in 3:
				a.piece(
					reed,
					"bud",
					Vector3(side * (2.9 + .46 * i), .93 - .17 * i, .29 * i),
					Vector3(.69, 2.7 - i * .58, .55),
					EDGE,
					.03,
					Vector3(0, 0, side * (-.14 - .32 * i))
				)
				a.piece(
					reed,
					"bud",
					Vector3(side * (2.95 + .6 * i), 1.52 - .23 * i, .29 * i),
					Vector3(.47, 2.6 - .64 * i, .48),
					AIR,
					.52,
					Vector3(0, 0, side * (-.14 - .32 * i))
				)
		var leaves = a.pivot(w, p)
		for j in 8:
			a.piece(leaves, "bud", Vector3.ZERO, Vector3(.24, .91, .13), AIR if j % 2 else LIGHT, .58)
		groves.append({"at": p, "leaves": leaves, "cool": 0.0})


func glide(w, dt: float):
	var s = w.sim
	wind = maxf(0, wind - dt)
	# A restored clearing releases a gust as the player leaves it. Waiting
	# to look around or plan a route never spends the boost.
	if restored_at.is_finite() and s.pos.distance_to(restored_at) > 25 and w.in_danger <= 0:
		restored_at = Vector2.INF
		wind = 5.0
		w.field._burst(w.level.on_floor(s.pos, 1), AIR, 18, .13, 3.0)
	for g in groves:
		g.cool = maxf(0, g.cool - dt)
		var gap = s.pos.distance_to(g.at)
		if gap < 3.7 and g.cool <= 0 and s.velocity.length() > 2.6:
			g.cool = 8.0
			wind = 4.1
			s.dash_ready = 0.0
			w.field._burst(w.level.on_floor(s.pos, 1), AIR, 18, .13, 3.0)
		g.leaves.visible = gap < 55 and g.cool <= 0
		if g.leaves.visible:
			for j in 8:
				var leaf = g.leaves.get_child(j)
				var t = fposmod(s.time * .64 + j * .125, 1.0)
				var a = t * 5.2 + j * 2.4
				leaf.position = Vector3(cos(a) * 2.2, .38 + t * 2.3, sin(a) * 2.2)
				leaf.rotation = Vector3(-.32, -a, 1.03)
				leaf.scale = Vector3(.26, 1.1, .16) * (.1 + sin(t * PI))
	if wind > 0 and w.gear.stride > .35:
		wake -= dt
		if wake <= 0:
			w.field._burst(w.level.on_floor(s.pos - s.forward() * .75, .42), AIR, 3, .071, 1.5)
			wake = .16


func step(w, r, dt: float):
	var s = w.sim
	glide(w, dt)
	var watching_now = -1
	if not goal.is_finite():
		# Looking toward an unfinished landmark briefly reveals what is there.
		var best = .16
		var mask = r.mask(w)
		if r.priority < 0 and w.in_danger <= 0 and w.hint_left <= 0:
			for i in 3:
				var offset = r.points[i] + Vector2(0, -16) - s.pos
				var err = absf(angle_difference(s.yaw, offset.angle()))
				if not mask & (1 << i) and err < best and offset.length() < 156:
					best = err
					watching_now = i
		watching = watching + dt if watching_now == glimpse else 0.0
		glimpse = watching_now
		return
	glimpse = -1
	var site = r.points.find(goal)
	if (site >= 0 and (r.encounters[site].done or s.pos.distance_to(goal) < 30)) or s.pos.distance_to(goal) < 2.1:
		clear()
		return
	if start.distance_to(s.pos) > 1.25 or (route.size() > 2 and s.pos.distance_to(route[1]) < .7):
		trace(w)
	if route.size() < 2:
		return
	age += dt
	for i in 3:
		var body = moths[i]
		var t = fposmod(s.time * .38 + i / 3.0, 1)
		var p = along(3 + t * 16)
		body.visible = p.distance_to(goal) > .1 and w.in_danger <= 0 and not s.firing and not w.field._down(MOUSE_BUTTON_RIGHT)
		if body.visible:
			var a = s.time * 2.5 + i * TAU / 3
			var forward = p.direction_to(along(4 + t * 16))
			body.position = w.level.on_floor(p + forward.orthogonal() * sin(a) * .32, .92 + .26 * sin(a))
			body.rotation.y = atan2(-forward.x, -forward.y)
			body.scale = Vector3.ONE * (.02 + 1.09 * sin(t * PI))
			for side in 2:
				body.get_child(side).rotation.z = (side * 2 - 1) * (.08 + .53 * sin(a * 4))


func bearing(w):
	if not goal.is_finite() or route.size() < 2:
		return 0.0
	return angle_difference(w.sim.yaw, w.sim.pos.angle_to_point(along(6)))
