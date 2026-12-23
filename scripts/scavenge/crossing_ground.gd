extends RefCounted
## The fourth sector descends through the foothills to a wide, traversable basin.
## Keep the approach seeded. The central sight lines, animal paths and exit are
## authored in metres and shared with the encounter simulation.
const CENTER := Vector2(59, 37)
const ENTRY := Vector2(59, 55)
const SPAN := 59


static func build(level, rng: RandomNumberGenerator, kind: String) -> void:
	level.mission_layout = kind
	var flip := -1 if rng.randi() % 2 else 1
	var spine := PackedVector2Array([Vector2(29,53)])
	# Give each approach a different silhouette and room cadence.
	var bends: Array = {
		"choir":[-8,-14,-7,3,9], "nursery":[7,14,9,-3,-6],
		"winding":[-12,-17,-10,6,12], "fault":[4,11,16,9,4],
		"herd":[-6,5,11,5,-6], "flock":[-10,-3,6,14,8],
		"runway":[7,2,-6,-12,-4], "boarding":[-10,-13,-5,6,13],
	}[kind]
	for i in bends.size():
		spine.append(Vector2(29 + flip * bends[i] + rng.randi_range(-1,1), 50 - i * 4))
	spine.append(Vector2(29,27))
	for i in spine.size():
		var c := Vector2i(spine[i])
		_oval(level, c, 4 + i % 2, 3 + int(i == 0))
		if i > 0:
			_lane(level, Vector2i(spine[i-1]), c, 2)
		if i == spine.size()-1:
			break
		level.rooms.append(Rect2i(c-Vector2i(3,2),Vector2i(7,5)))
		if i == 0:
			level.start = c
			continue
		var pack: Array = [["crawler","skitter"],["brute","skitter"],["crawler","skitter","skitter"],["shardwing","crawler"]][rng.randi_range(0,3)]
		var cells: Array[Vector2i] = [c + Vector2i(2,1), c + Vector2i(-2,-1), c + Vector2i(1,-1)]
		level.packs.append({"room":i, "kinds":pack.duplicate(), "cells":cells.slice(0,pack.size())})
		level.pickups.append({"kind":"medkit" if i in [2,5] else "cache", "cell":c+Vector2i(-1,1)})
	var mid: Vector2i = level.cell_at(CENTER)
	# No walls inside the moving objectives. Deep cuts along the outside provide
	# flank cover, health and material for the next attack.
	match kind:
		"runway", "flock":
			_oval(level, mid, 11, 13)
			for side in [-1,1]:
				for bay in [-6,0,6]:
					_oval(level, mid + Vector2i(10*side, bay), 5, 2)
		"herd","boarding":
			_oval(level, mid, 13, 12)
			for side in [-1,1]:
				_oval(level, mid + Vector2i(11*side,-6),7,6)
				_oval(level, mid + Vector2i(12*side,6),6,5)
		_:
			_oval(level, mid, 12, 12)
			for i in 6:
				var angle := i*TAU/6.0 + (0.27 if kind in ["choir","winding"] else 0.0)
				_oval(level, mid+Vector2i((Vector2.from_angle(angle)*12.0).round()), 4, 4)
	for side in [-1,1]:
		# Blind corners lead ambushing packs into the arena on foot.
		var gate := mid + Vector2i(side * 9, 0)
		_lane(level,gate,gate+Vector2i(side*10,0),1)
		_lane(level,gate + Vector2i(side*10,0),gate + Vector2i(side*10,6),1)
		level.pickups.append({"kind":"medkit","cell":mid+Vector2i(side*8,side*2)})
		level.pickups.append({"kind":"cache","cell":mid+Vector2i(-side*7,side*5)})
	level.exit = Vector2i(29,4)
	_lane(level,mid,level.exit,2)
	_oval(level,level.exit,5,3)
	level.rooms.append(Rect2i(level.exit-Vector2i(2,2),Vector2i(5,5)))
	level._separate_room_packs()


static func _lane(level, a: Vector2i, b: Vector2i, width: int) -> void:
	var length := maxi(absi(a.x-b.x), absi(a.y-b.y))
	for j in length+1:
		var cell := Vector2i(Vector2(a).lerp(Vector2(b), float(j)/maxi(1,length)).round())
		_oval(level, cell, width, width)


static func _oval(level, at: Vector2i, rx: int, ry: int) -> void:
	for y in range(-ry,ry+1):
		for x in range(-rx,rx+1):
			if Vector2(float(x)/rx,float(y)/ry).length_squared() <= 1.01:
				level._carve(at + Vector2i(x,y))
