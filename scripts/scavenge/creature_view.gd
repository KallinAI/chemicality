extends Node3D
## Follows a hostile's movement, attack cues and final landing.

const Sim = preload("res://scripts/scavenge/sim.gd")
const Terrain = preload("res://scripts/scavenge/terrain.gd")
const CrawlerView = preload("res://scripts/scavenge/crawler_view.gd")
const ShardwingView = preload("res://scripts/scavenge/shardwing_view.gd")
const RiggedHostile = preload("res://scripts/scavenge/rigged_hostile.gd")
# Narrow the larger forms slightly without moving the reactor targets vertically.
const BODY_WIDTH := {"crawler": 0.92, "brute": 0.96, "titan": 0.90}
const IMPACT_PHASE := 0.62
const FALL_TIME := {"crawler": 0.86, "skitter": 0.78, "brute": 1.05, "titan": 1.45, "shardwing": 1.06}

var rig := Node3D.new()
var crawler: CrawlerView
var wing: ShardwingView
var shadow: MeshInstance3D
var fall_height := 0.0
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
	shadow = Terrain.contact_shadow(width * 1.76, Color(0.01, 0.02, 0.03, 0.65))
	add_child(shadow)
	rig.scale.x = BODY_WIDTH.get(kind, 1.0)
	add_child(rig)
	if kind == "shardwing":
		wing = ShardwingView.new()
		rig.add_child(wing)
		_fly(enemy.get("altitude", 1.25))
	elif kind == "crawler":
		crawler = CrawlerView.new()
		rig.add_child(crawler)
	else:
		hostile = RiggedHostile.new(kind)
		rig.add_child(hostile)
	if enemy.has("role"):
		_crest(enemy)
	_place(at)


func _crest(enemy: Dictionary) -> void:
	var boss := bool(enemy.guardian)
	var color := Color(Sim.Dynamics.TINTS[enemy.role])
	var mat := StandardMaterial3D.new()
	mat.albedo_color = color
	mat.emission_enabled = true
	mat.emission = color
	mat.emission_energy_multiplier = 0.65
	var count := 7 if boss else (3 if enemy.role in ["Warden", "Mender"] else 1)
	var top := 0.28 if kind == "shardwing" else float(enemy.height)
	for i in count:
		var gem := MeshInstance3D.new()
		var crystal := CylinderMesh.new()
		var a := float(i - count / 2)
		crystal.radial_segments = 5
		crystal.rings = 1
		crystal.top_radius = 0.0
		crystal.bottom_radius = 0.14 if boss else 0.078
		crystal.height = (0.88 - 0.13 * absf(a)) if boss else 0.34 - 0.09 * absf(a)
		crystal.material = mat
		gem.mesh = crystal
		gem.position = Vector3(a * (0.21 if boss else 0.12), top * 0.79 + crystal.height * 0.38, 0.02)
		gem.rotation.z = -a * 0.23
		rig.add_child(gem)
	if not boss:
		var label := Label3D.new()
		label.text = String(enemy.role).to_upper()
		label.position.y = top + 0.44
		label.font_size = 28
		label.outline_size = 8
		label.modulate = color
		label.pixel_size = 0.005
		label.billboard = BaseMaterial3D.BILLBOARD_ENABLED
		label.visibility_range_end = 13.0
		rig.add_child(label)


func _place(point: Vector2) -> void:
	if level == null:
		position = Vector3(point.x, 0, point.y)
	elif wing != null:
		# A banked hillside tilts the shadow, but altitude is measured straight up.
		position = level.on_floor(point)
		shadow.basis = level.floor_basis(point)
	else:
		transform = Transform3D(level.floor_basis(point), level.on_floor(point))


func _fly(height: float) -> void:
	rig.position.y = height
	var high := smoothstep(0.32, 2.7, height)
	shadow.scale = Vector3(1.02 + 0.35 * high, 1.0, 0.75 + 0.42 * high)
	shadow.mesh.material.set_shader_parameter("tint", Color(0.01, 0.02, 0.03, 0.65 - high * 0.35))


## Draw a second pass only on the struck actor, for the lifetime of the pulse.
func flash_shield(hit: Vector3, time: float) -> void:
	if wing != null:
		shield_until = time + SHIELD_FLASH
		wing.shield(1.0)
		return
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
	if wing != null:
		wing.shield(0.0)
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
		elif wing != null:
			wing.shield((shield_until - time) / SHIELD_FLASH)
		else:
			shield_material.set_shader_parameter("phase", 1.0 - (shield_until-time) / SHIELD_FLASH)
			var origin := level.on_floor(enemy["pos"]) if level != null else global_position
			shield_material.set_shader_parameter("impact", origin + shield_contact)
	if wing == null and not first and not enemy["awake"]:
		return
	var next: Vector2 = enemy["pos"]
	var travel := next - at
	if next != at:
		at = next
		_place(at)
	if wing != null and (travel != Vector2.ZERO or rig.position.y != enemy.altitude):
		_fly(enemy.altitude)
	# Sliding back after a hit shouldn't make a startled animal spin to face its own tail.
	var recoiling := float(enemy["flash"]) > 0.0 and float(enemy["stagger"]) > 0.0
	var facing := travel if not recoiling and travel.length_squared() > 0.00001 else target - at
	var charging := String(enemy["charge_state"])
	if wing != null:
		# Keep the eye on the player while backing out of a pass.
		if enemy.dive_dir != Vector2.ZERO:
			facing = enemy.dive_dir
		elif enemy.cooldown > 0.0:
			facing = target - at
	elif charging != "" or (kind == "titan" and float(enemy["stagger"]) > 0.0):
		facing = enemy["charge_dir"]
	if facing.length_squared() > 0.0001 and (enemy["awake"] or (first and wing != null)):
		var weight := 1.0 if first else minf(dt * 12.0, 1.0)
		var heading: float = rig.rotation.y
		var desired := atan2(-facing.x, -facing.y)
		var yaw := rotate_toward(heading, desired, 6.8 * dt) if wing != null and not first else lerp_angle(heading, desired, weight)
		if not is_equal_approx(heading, yaw):
			rig.rotation.y = yaw

	# Keep roots and visible limbs responsive. Outside the view, articulated
	# shadows still get a pose at 20 Hz, staggered across the pack.
	var offset := (int(enemy["id"]) % 5) * 0.01
	if not first and floori((time + offset) * 20.0) == floori((last_rig_time + offset) * 20.0):
		var height := Sim.hit_height(enemy)
		var center := position + basis.y * Sim.aim_height(enemy)
		var radius := 1.3 if wing != null else Sim.hit_radius(enemy) + height * 0.65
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
	if wing != null:
		var phase := fposmod(time * 3.0 + float(enemy.id) * 0.38, 1.0)
		wing.pose(phase, enemy.bank, enemy.dive, clampf(enemy.flash * 10.0, 0.0, 1.0), tension)
	elif crawler != null:
		crawler.pose(enemy, pose_dt, tension, recoil)
	else:
		hostile.pose(enemy, pose_dt, tension, recoil)


func begin_fall(hit_position: Vector2, observer: Vector3, id: int) -> void:
	landing = hit_position
	fall_height = rig.position.y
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
		_place(point)
		if progress >= 0.30:
			at = landing
	if wing != null:
		var descent := minf(progress / IMPACT_PHASE, 1.0)
		var bounce := sin(PI * smoothstep(IMPACT_PHASE, 1.0, progress))
		_fly(lerpf(fall_height, 0.22, descent * descent) + 0.09 * bounce)
		wing.collapse(progress, fall_side)
	elif crawler != null:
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
