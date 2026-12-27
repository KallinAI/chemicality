extends RefCounted
## Build the route equipment as shared, single-surface meshes. Coordinates are
## local to the base of the object. Positive Z faces the approaching player.
const SHELL = Color(.72, .79, .82, 0)
const MID = Color(.27, .36, .44, 0)
const RAIL = Color(.092, .16, .22, 0)
const SEAM = Color(.039, .068, .103, 0)
const BRASS = Color(.89, .51, .23, .035)
const GREEN = Color(.034, .99, .44, .91)
const GOLD = Color(1.0, .48, .042, .92)
const CORE = Color(.62, 1.0, .92, .96)
var surface := SurfaceTool.new()


func _init():
	surface.begin(Mesh.PRIMITIVE_TRIANGLES)


func mesh(material: ShaderMaterial) -> ArrayMesh:
	surface.set_material(material)
	surface.index()
	return surface.commit()


func face(a: Vector3, b: Vector3, c: Vector3, d: Vector3, color: Color):
	surface.set_color(color)
	surface.set_normal((b - a).cross(c - a).normalized())
	surface.add_vertex(a)
	surface.add_vertex(c)
	surface.add_vertex(b)
	if d != a:
		surface.add_vertex(a)
		surface.add_vertex(d)
		surface.add_vertex(c)


func tier(y: float, top: float, radius: float, neck: float, color: Color, x := 0.0, sides := 8):
	var foot := Vector3(x, y, 0)
	var head := Vector3(x, top, 0)
	for i in sides:
		var t := TAU * (i - .5) / sides
		var a := Vector3(cos(t), 0, sin(t))
		var b := Vector3(cos(t + TAU / sides), 0, sin(t + TAU / sides))
		face(foot + a * radius, head + a * neck, head + b * neck, foot + b * radius, color)
		face(head, head + b * neck, head + a * neck, head, color)
		face(foot, foot + a * radius, foot + b * radius, foot, color)


# Extrude a rectangular rail between two points in the face of the gate.
func bar(p: Vector2, q: Vector2, z: float, width: float, depth: float, color: Color):
	var delta := p.direction_to(q).orthogonal() * width * .5
	var near := Vector3.BACK * depth
	var a := Vector3(p.x - delta.x, p.y - delta.y, z - depth * .5)
	var b := Vector3(p.x + delta.x, p.y + delta.y, a.z)
	var c := Vector3(q.x + delta.x, q.y + delta.y, a.z)
	var d := Vector3(q.x - delta.x, q.y - delta.y, a.z)
	face(a, d, c, b, color)
	face(a + near, b + near, c + near, d + near, color)
	face(a, b, b + near, a + near, color)
	face(b, c, c + near, b + near, color)
	face(c, d, d + near, c + near, color)
	face(d, a, a + near, d + near, color)


func post(fork: bool):
	var lamp := GOLD if fork else GREEN
	tier(-.18, .13, .37, .33, RAIL)
	tier(.13, .18, .33, .285, SHELL)
	tier(.18, .24, .262, .262, lamp)
	tier(.24, .32, .30, .28, RAIL)
	tier(.32, .78, .25, .165, MID)
	tier(.78, .82, .168, .168, BRASS)
	tier(.82, .98, .17, .20, SEAM)
	tier(.98, 1.04, .2, .245, SHELL)
	tier(1.04, 1.18, .225, .225, lamp)
	tier(1.18, 1.24, .255, .255, RAIL)
	tier(1.24, 1.72, .25, .25, SEAM)
	tier(1.72, 1.80, .27, .21, SHELL)
	tier(1.80, 1.84, .21, .17, lamp)
	for hand in [-1, 1]:
		var x: float = hand
		bar(Vector2(x * .19, .28), Vector2(x * .09, .76), .11, .068, .135, SHELL)
		bar(Vector2(x * .24, 1.18), Vector2(x * .24, 1.70), 0, .046, .22, lamp)
		for side in [-1, 1]:
			var z: float = .244 * side
			bar(Vector2(x * .177, 1.44), Vector2(0, 1.612), z, .081, .025, lamp)
			var y := 1.296 if fork else 1.465
			bar(Vector2(x * .177, 1.296 if not fork else 1.47), Vector2(0, y), z, .061, .025, lamp)


const CENTER = Vector3(0, 2.45, 0)


func arc(start: float, end: float, radius: float, width: float, z: float, depth: float, color: Color):
	var count := ceili((end - start) / 6.0)
	var center := CENTER + Vector3.BACK * (z - depth * .5)
	var front := Vector3.BACK * depth
	for i in count:
		var u := deg_to_rad(lerpf(start, end, float(i) / count))
		var v := deg_to_rad(lerpf(start, end, float(i + 1) / count))
		var f := Vector3(cos(u), sin(u), 0)
		var g := Vector3(cos(v), sin(v), 0)
		var a := center + f * radius
		var b := a + f * width
		var d := center + g * radius
		var c := d + g * width
		face(a + front, b + front, c + front, d + front, color)
		face(d, c, b, a, color)
		face(d, a, a + front, d + front, color)
		face(b, c, c + front, b + front, color)
		if i == 0:
			face(a, b, b + front, a + front, color)
		if i == count - 1:
			face(c, d, d + front, c + front, color)


func gate():
	arc(-42, 222, 2.92, .60, 0, .76, RAIL)
	arc(-42, 222, 2.77, .15, 0, .68, GREEN)
	arc(-42, 222, 2.72, .05, 0, .49, CORE)
	arc(-42, 222, 3.52, .06, 0, .54, BRASS)
	for i in 11:
		var a := -42.0 + i * 24
		arc(a + .65, a + 23.35, 3.10, .47, 0, .89, MID if i % 3 else SHELL)
		arc(a + 2, a + 22, 3.55, .11, 0, .72, RAIL)
		arc(a + 2, a + 22, 2.945, .068, 0, .80, GREEN)
		arc(a + 9, a + 15, 3.14, .34, 0, .925, SEAM)
		arc(a + 11, a + 13, 3.18, .26, 0, .96, GREEN if i % 2 else BRASS)
	for side in [-1, 1]:
		var x: float = 3.11 * side
		tier(-.83, .24, .90, .85, SEAM, x)
		tier(.24, .36, .85, .72, MID, x)
		tier(.36, .45, .72, .70, GREEN, x)
		tier(.45, .94, .73, .64, RAIL, x)
		tier(.94, 1.06, .65, .62, SHELL, x)
		tier(1.06, 1.26, .58, .52, RAIL, x)
		for z in [-.43, .43]:
			bar(Vector2(x, .88), Vector2(x * 1.045, 2.66), z, .39, .34, MID)
			bar(Vector2(x * 1.02, 1.18), Vector2(x * 1.046, 2.32), z * 1.41, .15, .036, GREEN)
		bar(Vector2(x * 1.18, .20), Vector2(x * 1.11, 2.04), 0, .33, .91, RAIL)
		bar(Vector2(x * 1.225, .26), Vector2(x * 1.18, 1.36), 0, .17, .72, BRASS)
		var point := Vector2(.63 * side, 5.8)
		bar(Vector2(0, 5.17), point, 0, .22, 1.05, SEAM)
		bar(point, Vector2(0, 6.43), 0, .22, 1.05, SEAM)
		bar(Vector2(0, 5.17), point, 0, .096, 1.10, GREEN)
		bar(point, Vector2(0, 6.43), 0, .096, 1.10, GREEN)
	bar(Vector2(-.13, 5.67), Vector2(.13, 5.93), 0, .37, 1.13, CORE)
