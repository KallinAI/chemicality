extends Node
## Slice field generation on the game thread, including single-threaded Web builds.
signal work_frame
signal work_slice
signal view_drawn
signal progress(message: String)

const ANIMATION_SLICE_USEC := 3500
var prioritize_animation := false
var deadline_usec := 0
var viewport: SubViewport
var terrain_faces: Array[TriangleMesh] = []
var terrain_bounds: Array[AABB] = []
var browser_indicator: JavaScriptObject
var browser: JavaScriptObject
var idle_callback: JavaScriptObject
var idle_request := -1
var cancelled := false


func _ready() -> void:
	RenderingServer.frame_post_draw.connect(_on_view_drawn)
	if OS.has_feature("web"):
		# A compositor animation can keep moving during a synchronous driver link.
		var page := JavaScriptBridge.get_interface("document")
		browser_indicator = page.createElement("div")
		browser_indicator.className = "scavenge-loading"
		browser_indicator.setAttribute("role", "progressbar")
		browser_indicator.setAttribute("aria-label", "Preparing Scavenge")
		page.body.appendChild(browser_indicator)
		browser = JavaScriptBridge.get_interface("window")
		if browser.requestIdleCallback != null:
			idle_callback = JavaScriptBridge.create_callback(_on_idle)


func _exit_tree() -> void:
	# Wake nested terrain builders so their suspended stacks release mesh buffers.
	cancelled = true
	if idle_request >= 0:
		browser.cancelIdleCallback(idle_request)
	work_frame.emit()
	work_slice.emit()
	view_drawn.emit()
	if browser_indicator != null:
		browser_indicator.remove()


func finish_spin() -> void:
	prioritize_animation = false


func _process(dt: float) -> void:
	if get_parent().is_queued_for_deletion():
		return
	# Leave room for input and the armory at both 30 and 120 Hz.
	var slice_seconds := clampf(dt * 0.75, 0.005, 0.028)
	var budget := ANIMATION_SLICE_USEC if prioritize_animation else roundi(slice_seconds * 1_000_000)
	deadline_usec = Time.get_ticks_usec() + budget
	work_slice.emit()
	work_frame.emit()


func next_frame() -> bool:
	var drawn := Engine.get_frames_drawn()
	if not cancelled:
		await work_frame
	# An idle callback can request a draw between engine frames.
	if not cancelled and Engine.get_frames_drawn() == drawn:
		await work_frame
	return not cancelled


func checkpoint() -> bool:
	if not cancelled and Time.get_ticks_usec() >= deadline_usec:
		if idle_callback != null and idle_request < 0:
			idle_request = int(browser.requestIdleCallback(idle_callback))
		await work_slice
	return not cancelled


## Use spare browser time between animation frames for CPU work. Shader
## preparation still waits for an actual draw through draw_view().
func _on_idle(args: Array) -> void:
	idle_request = -1
	if cancelled or not can_process() or get_parent().is_queued_for_deletion():
		return
	# An idle deadline lets the survey use spare time without borrowing the next draw.
	var margin := 3000 if prioritize_animation else 1500
	var spare := mini(8000, floori(float(args[0].timeRemaining()) * 1000.0) - margin)
	if spare > 1500:
		deadline_usec = Time.get_ticks_usec() + spare
		work_slice.emit()


func refresh_view() -> void:
	viewport.render_target_update_mode = SubViewport.UPDATE_ONCE


func draw_view() -> bool:
	if cancelled:
		return false
	if DisplayServer.get_name() == "headless":
		return await next_frame()
	refresh_view()
	await view_drawn
	return not cancelled


func _on_view_drawn() -> void:
	if can_process():
		view_drawn.emit()


## The generator still has the triangle list in CPU memory before indexing.
## Building the shot trace here avoids reading each render mesh back from WebGL.
func add_terrain_faces(vertices: PackedVector3Array) -> void:
	if vertices.is_empty():
		return
	var faces := TriangleMesh.new()
	faces.create_from_faces(vertices)
	terrain_faces.append(faces)
	var bounds := AABB(vertices[0], Vector3.ZERO)
	for vertex: Vector3 in vertices:
		bounds = bounds.expand(vertex)
	terrain_bounds.append(bounds.grow(0.002))
