extends RefCounted
## Project interactive objects after camera collision and shoulder zoom have settled.
## The same 640 × 360 reference frame is used for the sight, HUD, and edge arrows.
const INK := Color("#071521")
const MINT := Color("#6affcf")
const AMBER := Color("#ffbf50")
const SKY := Color("#80edff")
const SONG := preload("res://scripts/scavenge/crossing_view.gd").SONG
const SAFE := Rect2(146, 77, 349, 197)


static func _caption(layer: Control, pos: Vector2, text: String, color: Color, size := 9) -> void:
	var font := ThemeDB.fallback_font
	var base := pos.round() + Vector2(-50, size * 0.35)
	layer.draw_string_outline(font, base, text, HORIZONTAL_ALIGNMENT_CENTER, 100, size, 3, INK)
	layer.draw_string(font, base, text, HORIZONTAL_ALIGNMENT_CENTER, 100, size, color)


static func _marker(layer: Control, pos: Vector2, color: Color, diamond := false) -> void:
	var poly := PackedVector2Array()
	if diamond:
		poly = PackedVector2Array([pos + Vector2.UP * 5, pos + Vector2.RIGHT * 5, pos + Vector2.DOWN * 5, pos + Vector2.LEFT * 5, pos + Vector2.UP * 5])
	else:
		poly = PackedVector2Array([pos + Vector2(-5,-4), pos, pos + Vector2(5,-4)])
	layer.draw_polyline(poly, INK, 4.0, true)
	layer.draw_polyline(poly, color, 1.9, true)


static func _chimes(screen, passage) -> void:
	var layer: Control = screen.effects_layer
	for i in 3:
		var world: Vector3 = passage.point(screen.sim.level, i) + Vector3.UP * 1.25
		if screen.camera.is_position_behind(world):
			continue
		var at: Vector2 = screen._project(world).round() + Vector2.UP * 8
		if not Rect2(134, 65, 382, 210).has_point(at):
			continue
		var ring: Dictionary = passage.parts[i]
		var lit: bool = ring.flash > 0.0 or ring.lit
		var r := 10 if lit else 8
		layer.draw_circle(at, r, INK, true, -1.0, true)
		layer.draw_circle(at, r-1, SONG[i], false, 2.25 if lit else 1.0, true)
		if lit:
			layer.draw_circle(at, r+2, Color.WHITE, false, 1.25, true)
		_caption(layer, at, str(i+1), Color.WHITE if lit else SONG[i], 11 if lit else 10)


static func draw(screen) -> void:
	var sim = screen.sim
	var layer: Control = screen.effects_layer
	var team = sim.dynamics.teamwork
	if team.charged_until > sim.time:
		var fraction: float = (team.charged_until - sim.time) / 3.0
		layer.draw_arc(screen.reticle, 19.0, -PI*0.5, -PI*0.5 + TAU*fraction, 48, MINT, 2.0, true)
		_caption(layer, screen.reticle + Vector2(0,-29), "COUNTER", MINT)
	if team.active(sim) and team.tagged in sim.enemies:
		var e: Dictionary = team.tagged
		var above: Vector3 = sim.level.on_floor(e.pos, sim.aim_height(e, 1.0)+0.38)
		if not screen.camera.is_position_behind(above) and sim.level.line_of_sight(e.pos, sim.pos):
			var mark: Vector2 = screen._project(above).round() + Vector2.UP * 5.0
			if Rect2(138, 65, 372, 212).has_point(mark):
				_marker(layer, mark, MINT, true)
	var encounter = sim.encounter()
	if encounter == null or not encounter.started or encounter.done:
		return
	var aim: Vector3 = encounter.aim(sim.level)
	if encounter.kind == "choir":
		_chimes(screen, encounter)
		# Never reveal the answer before the timed musical hint.
		if sim.pos.distance_to(encounter.goal) < 3.3:
			if not aim.is_finite() or not encounter.parts[encounter.target].lit:
				aim = encounter.point(sim.level, 1)
			if not screen.camera.is_position_behind(aim) and SAFE.has_point(screen._project(aim)):
				return
		else:
			aim = Vector3.INF
	var shooting := aim.is_finite()
	var point: Vector3 = aim if shooting else sim.level.on_floor(encounter.goal, 1.0)
	if sim.returning != null and screen.route_turn.is_finite() and not sim.level.line_of_sight(sim.pos,Vector2(point.x,point.z)):
		point = sim.level.on_floor(screen.route_turn,0.6)
		shooting = false
	var delta: Vector2 = Vector2(point.x,point.z) - sim.pos
	if delta.length() < 2.1 and not shooting:
		return
	var color := AMBER if shooting else SKY
	var behind: bool = screen.camera.is_position_behind(point)
	var spot: Vector2 = screen._project(point) if not behind else Vector2.ZERO
	if not behind and SAFE.has_point(spot):
		var pin := spot.round() - Vector2(0, 16 if shooting else 12)
		if pin.distance_to(screen.reticle) > 11:
			_marker(layer, pin, color)
		return
	# Preserve left and right even when the projection flips behind the camera.
	var turn: float = sim.forward().angle_to(delta)
	var x := -1 if turn < 0 else 1
	var side := behind or spot.x < SAFE.position.x or spot.x > SAFE.end.x
	var direction := Vector2(x, 0) if side else (Vector2.UP if spot.y < SAFE.position.y else Vector2.DOWN)
	var tip := Vector2(320,179) + direction * (166.0 if side else 93.0)
	var u := direction.orthogonal()
	var tri := PackedVector2Array([tip-direction*6+u*6, tip, tip-direction*6-u*6])
	layer.draw_polyline(tri, INK, 5.0, true)
	layer.draw_polyline(tri, color, 2.5, true)
	_caption(layer, tip-direction*(26 if side else 16), "%dm" % roundi(delta.length()), color)
