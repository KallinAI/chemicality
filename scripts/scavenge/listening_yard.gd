extends RefCounted

static func build(level) -> void:
	level.mission_layout = "listening_yard"
	level.grid.fill(0)
	level.rooms.assign([Rect2i(17, 30, 7, 6), Rect2i(12, 20, 6, 9), Rect2i(18, 19, 6, 9), Rect2i(24, 13, 5, 12), Rect2i(17, 12, 7, 7), Rect2i(18, 7, 7, 5)])
	for room: Rect2i in level.rooms:
		for y in range(room.position.y, room.end.y):
			for x in range(room.position.x, room.end.x):
				level._carve(Vector2i(x, y))
	# The colony's two return lanes remain traversable as its inner membranes retract.
	for y in range(11, 31):
		for x in range(12, 29):
			level._carve(Vector2i(x, y))
	for y in range(8, 13):
		for x in range(19, 25):
			level._carve(Vector2i(x, y))
	level.start = Vector2i(20, 33)
	level.exit = Vector2i(20, 8)
	level.packs.clear()
	level.pickups = [{"kind":"medkit", "cell":Vector2i(15, 25)}, {"kind":"medkit", "cell":Vector2i(26, 14)}, {"kind":"cache", "cell":Vector2i(15, 18)}]
	# Overlapping roots close diagonal joins; the three fissures are the only entrances.
	add(level, "receiver_west", Rect2(36, 28.6, 1.4, 3.4), 4.2)
	add(level, "receiver_west_rear", Rect2(35.9, 35, 1.6, 2), 3.5)
	add(level, "receiver_southwest", Rect2(36.8, 36.3, 1.5, 1.2), 3.0)
	add(level, "receiver_east", Rect2(45, 30.4, 1.3, 3.7), 6.1)
	add(level, "receiver_east_lower", Rect2(44.6, 33.5, 1.4, 3.0), 4.8)
	add(level, "receiver_southeast", Rect2(44, 35.8, 1.3, 1.6), 3.9)
	add(level, "receiver_east_upper", Rect2(42.9, 28.1, 2.4, 2.8), 5.4)
	add(level, "receiver_northwest", Rect2(36.7, 28.0, 1.1, 1.1), 3.8)
	add(level, "receiver_north_l", Rect2(37.3, 27.5, 0.7, 1.4), 3.6)
	add(level, "receiver_north_r", Rect2(40, 27.5, 3.3, 1.2), 4.5)
	add(level, "north_door", Rect2(38, 28, 2, 0.6), 2.65)
	add(level, "receiver_front_l", Rect2(37.5, 36.9, 1.6, 1.1), 3.2)
	add(level, "receiver_front_r", Rect2(42.9, 36.8, 1.8, 1.2), 4.0)
	add(level, "west_door", Rect2(36.5, 32, 0.7, 3), 2.65)
	add(level, "south_door", Rect2(39, 37.5, 4, 0.55), 2.65)
	add(level, "rack", Rect2(40, 29.5, 3, 1.2), 1.25)
	add(level, "shelter_back", Rect2(26.6, 40, 1.1, 6), 3.6)
	add(level, "shelter_north", Rect2(27, 38.8, 4.2, 1.4), 3.0)
	add(level, "shelter_north_tip", Rect2(30.6, 39, 1.4, 1.0), 2.0)
	add(level, "shelter_south", Rect2(27.2, 45.8, 4.4, 1.4), 2.8)
	add(level, "shelter_south_tip", Rect2(31, 45.4, 2.6, 1.0), 1.65)
	add(level, "service_root", Rect2(29.6, 41.7, 1.9, 1.0), 1.55)
	add(level, "compressor", Rect2(47, 35.5, 3, 3), 2.1)
	add(level, "south_barrier", Rect2(35.5, 54, 3, 1), 1.5)
	add(level, "east_barrier", Rect2(48, 47, 4, 1), 1.5)
	add(level, "west_barrier", Rect2(28, 35, 4, 1), 1.5)
	add(level, "baffle_west", Rect2(35.3, 42, 0.6, 3), 2.4, false)
	add(level, "baffle_west_upper", Rect2(34.9, 38, 1, 4), 2.8, false)
	add(level, "baffle_east", Rect2(43, 41, 4, 0.6), 2.4, false)
	add(level, "feed_cabinet", Rect2(40.1, 52.1, 1.8, 1), 1.15)
	add(level, "uplink_cabinet", Rect2(48, 22, 2, 0.8), 1.25)


static func add(level, id: String, rect: Rect2, height: float, enabled := true) -> void:
	level.mission_solids.append({"id":id, "rect":rect, "height":height, "enabled":enabled})
