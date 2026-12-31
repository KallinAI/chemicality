extends RefCounted
## Carve roads and clearings into the grid shared by navigation and terrain.
var level


func oasis(center: Vector2, radii: Vector2, value := 1) -> void:
	var low = ((center - radii * 1.1) * 0.5).floor()
	var high = ((center + radii * 1.1) * 0.5).ceil()
	for y in range(maxi(2, low.y), mini(level.size - 2, high.y + 1)):
		for x in range(maxi(2, low.x), mini(level.size - 2, high.x + 1)):
			var p = Vector2(x * 2 + 1, y * 2 + 1) - center
			if (p / radii).length() <= 1.0 + 0.043 * sin(p.angle() * 5.0 + center.x):
				level.grid[y * level.size + x] = value


func path(points: Array, width: float) -> void:
	for i in range(1, points.size()):
		var p: Vector2 = points[i - 1]
		while p.distance_to(points[i]) > 0.2:
			oasis(p, Vector2.ONE * width)
			p = p.move_toward(points[i], 3.0)
		oasis(points[i], Vector2.ONE * width)


func island(p: Vector2, x: float, y: float) -> void:
	oasis(p, Vector2(x, y))
