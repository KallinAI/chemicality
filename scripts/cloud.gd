extends Node
## Browser cloud saves. A sync code links browsers to one save; web/assets/cloud-save.mjs does the
## uploading, and this node passes it each save and acts on what it finds in the cloud.

signal changed
## Both this browser and the cloud have new progress; main asks the player which to keep.
signal conflict(cloud_text: String)

var main
## The page's VanillaKCloudSave object (web/game-shell.html), or null off the web.
var bridge
## True until the startup check finishes, so the title screen doesn't continue a save about to be replaced.
var checking := false
var message := ""
var _callbacks := {}


func _ready() -> void:
	if OS.has_feature("web") and Game.persist:
		bridge = JavaScriptBridge.get_interface("VanillaKCloudSave")
	if not available():
		return
	bridge.onConflict(_callback("conflict", func(args): conflict.emit(String(args[0]))))
	Game.saved.connect(func(): bridge.push(Game.save_text(), 3000))
	if String(bridge.code) != "":
		checking = true
		bridge.start(_callback("start", _on_start))


func available() -> bool:
	return bridge != null and bool(bridge.available)


func code() -> String:
	var c := String(bridge.code) if available() else ""
	return "%s-%s-%s" % [c.substr(0, 4), c.substr(4, 4), c.substr(8, 4)] if c.length() == 12 else ""


func status() -> String:
	return String(bridge.status) if available() else "off"


func create() -> void:
	message = "Creating a code..."
	changed.emit()
	bridge.create(Game.save_text(), _callback("create", func(args):
		message = "" if String(args[0]) == "ok" else "Couldn't reach the cloud. Try again in a moment."
		changed.emit()))


func link(text: String) -> void:
	message = "Linking..."
	changed.emit()
	bridge.link(text, _callback("link", func(args):
		match String(args[0]):
			"ok":
				message = ""
				_adopt(String(args[1]))
			"invalid":
				message = "A sync code is 12 letters and numbers, like ABCD-EFGH-JKMN."
			"unknown":
				message = "No save uses that code. Check it and try again."
			_:
				message = "Couldn't reach the cloud. Try again in a moment."
		changed.emit()))


## Calls `fn` with clipboard text. A LineEdit's own paste can't read the clipboard on the web.
func paste(fn: Callable) -> void:
	if not available():
		fn.call(DisplayServer.clipboard_get())
		return
	bridge.paste(_callback("paste", func(args): fn.call(String(args[0]).strip_edges())))


func unlink() -> void:
	bridge.unlink()
	message = ""
	changed.emit()


## The player's choice after a conflict: "cloud" or "local".
func resolve(choice: String, cloud_text: String) -> void:
	bridge.resolve(choice, Game.save_text())
	if choice == "cloud":
		_adopt(cloud_text)
	changed.emit()


func _on_start(args: Array) -> void:
	checking = false
	match String(args[0]):
		"cloud":
			_adopt(String(args[1]))
		"local":
			bridge.push(Game.save_text(), 0)
		"conflict":
			conflict.emit(String(args[1]))
	changed.emit()


func _adopt(text: String) -> void:
	if Game.adopt_save(text) and main != null:
		main.goto("title")


## JavaScript only calls back into Godot through callbacks Godot keeps referenced.
func _callback(key: String, fn: Callable) -> JavaScriptObject:
	_callbacks[key] = JavaScriptBridge.create_callback(fn)
	return _callbacks[key]
