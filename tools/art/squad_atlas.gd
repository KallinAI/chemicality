extends SceneTree
## Pack the Crossing roster into one small texture for the squad menu.
## Run with godot --headless --script tools/art/squad_atlas.gd.
const TILE := 128


func _initialize():
	var atlas := Image.create(TILE * 4, TILE * 4, false, Image.FORMAT_RGBA8)
	var roster: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://data/crossing_roster.json"))
	for id in roster:
		var model = JSON.parse_string(FileAccess.get_file_as_string("res://data/creatures/%s.json" % id))
		var look: Dictionary = model.look
		var page := Image.new()
		var bytes := FileAccess.get_file_as_bytes("res://assets/art/" + look.atlas)
		if page.load_png_from_buffer(bytes) != OK:
			quit(1)
			return
		var cols := int(look.get("atlas_columns", 4))
		var size := page.get_size() / Vector2i(cols, int(look.get("atlas_rows", 2)))
		var src := int(look.sprite)
		var tile := page.get_region(Rect2i(Vector2i(src % cols, src / cols) * size, size))
		var bounds := tile.get_used_rect()
		tile = tile.get_region(bounds)
		tile.convert(Image.FORMAT_RGBA8)
		var scale := float(TILE - 8) / maxi(bounds.size.x, bounds.size.y)
		tile.resize(roundi(bounds.size.x * scale), roundi(bounds.size.y * scale), Image.INTERPOLATE_LANCZOS)
		if not look.get("faces_right", false):
			tile.flip_x()
		var i := int(roster[id].look.sprite)
		var origin := Vector2i(i % 4, i / 4) * TILE + (Vector2i.ONE * TILE - tile.get_size()) / 2
		atlas.blit_rect(tile, Rect2i(Vector2i.ZERO, tile.get_size()), origin)
	var error := atlas.save_png("res://assets/art/scavenge/squad.png")
	quit(0 if error == OK else 1)
