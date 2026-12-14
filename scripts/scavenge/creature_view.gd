extends Node3D
## Positions a hostile on the canyon floor and supplies the simulation's movement and attack cues.

const Sim = preload("res://scripts/scavenge/sim.gd")
const Terrain = preload("res://scripts/scavenge/terrain.gd")
const CrawlerView = preload("res://scripts/scavenge/crawler_view.gd")
const RiggedHostile = preload("res://scripts/scavenge/rigged_hostile.gd")
# Narrow the larger forms slightly without moving the reactor targets vertically.
const BODY_WIDTH := {"crawler": 0.92, "brute": 0.96, "titan": 0.90}
const IMPACT_PHASE := 0.62
const FALL_TIME := {"crawler": 0.86, "skitter": 0.78, "brute": 1.05, "titan": 1.45}

var rig := Node3D.new()
var crawler: CrawlerView
var hostile: RiggedHostile
var level: Terrain.Level
var kind: String
var at: Vector2
var last_time := -1.0
var last_rig_time := -1.0
var fall_side := 1.0
var landing: Vector2
var strike_at := -10.0
var cast_contact := -10.0
var shield_parts: Array[Node] = []
var shield_material: ShaderMaterial
var shield_until := -1.0
var shield_contact := Vector3.ZERO
const SHIELD_FLASH := 0.20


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


## Draw a second pass only on the struck actor, for the lifetime of the pulse.
func flash_shield(hit: Vector3, time: float) -> void:
	if shield_material == null:
		shield_parts = rig.find_children("*", "MeshInstance3D", true, false)
		shield_material = ShaderMaterial.new()
		shield_material.shader = preload("res://assets/art/scavenge/shield-impact.gdshader")
	shield_contact = hit - global_position
	shield_until = time + SHIELD_FLASH
	shield_material.set_shader_parameter("impact", hit)
	shield_material.set_shader_parameter("phase", 0.0)
	for part: MeshInstance3D in shield_parts:
		part.material_overlay = shield_material


func clear_shield() -> void:
	for part: MeshInstance3D in shield_parts:
		part.material_overlay = null
	shield_until = -1.0


func strike(time: float) -> void:
	strike_at = time


func update_pose(enemy: Dictionary, time: float, target: Vector2, windup_length: float, frustum: Array[Plane]) -> void:
	if time == last_time:
		return
	var first := last_time < 0.0
	var dt := clampf(time - last_time, 0.0, 0.05)
	last_time = time
	if shield_until >= 0.0:
		if time >= shield_until:
			clear_shield()
		else:
			shield_material.set_shader_parameter("phase", 1.0 - (shield_until-time) / SHIELD_FLASH)
			var origin := level.on_floor(enemy["pos"]) if level != null else global_position
			shield_material.set_shader_parameter("impact", origin + shield_contact)
	if not first and not enemy["awake"]:
		return
	var next: Vector2 = enemy["pos"]
	var travel := next - at
	if next != at:
		at = next
		if level != null:
			# One write, so the rig's parts hear about the move once.
			transform = Transform3D(level.floor_basis(at), level.on_floor(at))
		else:
			position = Vector3(at.x,0,at.y)
	# Sliding back after a hit shouldn't make a startled animal spin to face its own tail.
	var recoiling := float(enemy["flash"]) > 0.0 and float(enemy["stagger"]) > 0.0
	var facing := travel if not recoiling and travel.length_squared() > 0.00001 else target - at
	var charging := String(enemy["charge_state"])
	if charging != "" or (kind == "titan" and float(enemy["stagger"]) > 0.0):
		facing = enemy["charge_dir"]
	if facing.length_squared() > 0.0001 and enemy["awake"]:
		var weight := 1.0 if first else minf(dt * 12.0, 1.0)
		var heading: float = rig.rotation.y
		var yaw := lerp_angle(heading, atan2(-facing.x, -facing.y), weight)
		if not is_equal_approx(heading, yaw):
			rig.rotation.y = yaw

	# Keep roots and visible limbs responsive. Outside the view, articulated
	# shadows still get a pose at 20 Hz, staggered across the pack.
	var offset := (int(enemy["id"]) % 5) * 0.01
	if not first and floori((time + offset) * 20.0) == floori((last_rig_time + offset) * 20.0):
		var height := Sim.hit_height(enemy)
		var center := position + basis.y * height * 0.5
		var radius := Sim.hit_radius(enemy) + height * 0.65
		for plane in frustum:
			if plane.distance_to(center) > radius:
				return
	var pose_dt := dt if first else clampf(time - last_rig_time, 0.0, 0.075)
	last_rig_time = time
	var windup := float(enemy["windup"])
	if enemy["slamming"]:
		windup_length = float(enemy["slam"]["windup"])
	if charging == "aim":
		windup = float(enemy["charge_time"])
		windup_length = float(enemy["charge"]["windup"])
	var tension := clampf(1.0 - windup / windup_length, 0.0, 1.0) if windup > 0.0 else 0.0
	var recoil := 1.0 - smoothstep(0.0, 0.21, time - strike_at)
	# The companion's flinch is timed to the visible contact, independently of player hits.
	var flash := 0.1 - (time - cast_contact)
	if flash > float(enemy["flash"]):
		enemy = enemy.merged({"flash": flash}, true)
	if crawler != null:
		crawler.pose(enemy, pose_dt, tension, recoil)
	else:
		hostile.pose(enemy, pose_dt, tension, recoil)


func begin_fall(hit_position: Vector2, observer: Vector3, id: int) -> void:
	landing = hit_position
	var away := global_position - observer
	var across := away.normalized().dot(rig.global_basis.x.normalized())
	fall_side = -signf(across) if absf(across) > 0.15 else (-1.0 if id % 2 == 0 else 1.0)
	if shield_until >= 0.0:
		clear_shield()


func fall(progress: float) -> void:
	# The simulation has already resolved the killing shot's knockback against
	# the walls. Carry the light chassis to that same landing point.
	if landing != at and level != null:
		var point := at.lerp(landing, smoothstep(0.0, 0.30, progress))
		transform = Transform3D(level.floor_basis(point), level.on_floor(point))
		if progress >= 0.30:
			at = landing
	if crawler != null:
		crawler.collapse(progress, fall_side)
	else:
		hostile.collapse(progress, fall_side)
		if kind == "skitter":
			# Tuck the legs, tip onto the flank, then bounce off the shell.
			var tip := smoothstep(0.07, 0.62, progress)
			var rebound := sin(PI * smoothstep(0.62, 0.93, progress))
			rig.rotation.z = fall_side * (1.35 * tip - 0.24 * rebound)
			rig.position.y = 0.28 * sin(PI * tip) + 0.10 * rebound + 0.08 * tip
		elif kind == "brute":
			# The tracks stay together as the dozer rocks onto its blade.
			var pitch := sin(PI * smoothstep(0.0, 0.62, progress))
			var rebound := sin(PI * smoothstep(0.62, 1.0, progress))
			rig.rotation.x = 0.20 * pitch - 0.075 * rebound
			rig.position.y = 0.12 * pitch + 0.043 * rebound
