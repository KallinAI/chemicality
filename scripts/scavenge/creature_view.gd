extends Node3D
## Positions a hostile on the canyon floor and supplies the simulation's movement and attack cues.

const Sim = preload("res://scripts/scavenge/sim.gd")
const Terrain = preload("res://scripts/scavenge/terrain.gd")
const CrawlerView = preload("res://scripts/scavenge/crawler_view.gd")
const RiggedHostile = preload("res://scripts/scavenge/rigged_hostile.gd")
# Narrow the larger forms slightly without moving the reactor targets vertically.
const BODY_WIDTH := {"crawler": 0.92, "brute": 0.96, "titan": 0.90}
const FALL_TIME := {"crawler": 0.33, "skitter": 0.29, "brute": 0.52, "titan": 0.74}

var rig := Node3D.new()
var crawler: CrawlerView
var hostile: RiggedHostile
var level: Terrain.Level
var kind: String
var at: Vector2
var last_time := -1.0
var strike_at := -10.0


func _init(enemy: Dictionary, ground: Terrain.Level = null) -> void:
	level = ground
	kind = String(enemy["kind"])
	at = enemy["pos"]
	var width := Sim.hit_radius(enemy)
	add_child(Terrain.ground_light(Vector2.ZERO, width * 1.54, Color(0.01, 0.02, 0.03, 0.65), false))
	rig.scale.x = BODY_WIDTH.get(kind, 1.0)
	add_child(rig)
	if kind == "crawler":
		crawler = CrawlerView.new()
		rig.add_child(crawler)
	else:
		hostile = RiggedHostile.new(kind)
		rig.add_child(hostile)
	position = level.on_floor(at) if level != null else Vector3(at.x,0,at.y)
	if level != null:
		basis = level.floor_basis(at)


func strike(time: float) -> void:
	strike_at = time


func update_pose(enemy: Dictionary, time: float, target: Vector2, windup_length: float) -> void:
	if time == last_time:
		return
	var first := last_time < 0.0
	var dt := clampf(time - last_time, 0.0, 0.05)
	last_time = time
	if not first and not enemy["awake"]:
		return
	var next: Vector2 = enemy["pos"]
	var travel := next - at
	at = next
	position = level.on_floor(at) if level != null else Vector3(at.x,0,at.y)
	if level != null:
		basis = level.floor_basis(at)
	var facing := travel if travel.length_squared() > 0.00001 else target - at
	var charging := String(enemy["charge_state"])
	if charging != "" or (kind == "titan" and float(enemy["stagger"]) > 0.0):
		facing = enemy["charge_dir"]
	if facing.length_squared() > 0.0001 and enemy["awake"]:
		var weight := 1.0 if first else minf(dt * 12.0, 1.0)
		rig.rotation.y = lerp_angle(rig.rotation.y, atan2(-facing.x, -facing.y), weight)

	var windup := float(enemy["windup"])
	if enemy["slamming"]:
		windup_length = float(enemy["slam"]["windup"])
	if charging == "aim":
		windup = float(enemy["charge_time"])
		windup_length = float(enemy["charge"]["windup"])
	var tension := clampf(1.0 - windup / windup_length, 0.0, 1.0) if windup > 0.0 else 0.0
	var recoil := 1.0 - smoothstep(0.0, 0.21, time - strike_at)
	if crawler != null:
		crawler.pose(enemy, dt, tension, recoil)
	else:
		hostile.pose(enemy, dt, tension, recoil)


func fall(progress: float) -> void:
	if crawler != null:
		crawler.collapse(progress)
	else:
		hostile.collapse(progress)
