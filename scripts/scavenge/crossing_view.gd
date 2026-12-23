extends Node3D
## Each visible strike surface follows the same simulation point as the shot ray.
## Structures grow from the canyon floor. Only the inner signal changes colour.
const Crawler = preload("res://scripts/scavenge/crawler_view.gd")
const Terrain = preload("res://scripts/scavenge/terrain.gd")
const JADE := Color("#50ffc8")
const GOLD := Color("#ffba37")
const ICE := Color("#72ebff")
const SALT := Color("#f3ecd1")
const DANGER := Color("#ff4f55")
const BASALT := Color("#182638")
const BRONZE := Color("#c06e37")
const PLATE := Color("#386274")
const SONG := [Color("#59e3ff"),Color("#ffb348"),Color("#df94ff")]
var models := []
var owner_event
var _last := 0.0
var _paint := {}
var _meshes := {}


func _metal(color: Color, glow := false) -> StandardMaterial3D:
	var key := color.to_html()+str(glow)
	if _paint.has(key):
		return _paint[key]
	var mat := StandardMaterial3D.new()
	mat.albedo_color = color
	mat.metallic = 0.28 if not glow else 0.0
	mat.roughness = 0.46
	mat.emission_enabled = glow
	mat.emission = color
	mat.emission_energy_multiplier = 0.82
	_paint[key] = mat
	return mat


func _piece(parent: Node3D, mesh: Mesh, pos: Vector3, mat: StandardMaterial3D) -> MeshInstance3D:
	var p := MeshInstance3D.new()
	p.mesh = mesh
	p.position = pos
	p.material_override = mat
	p.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(p)
	return p


func _fan(n: Node3D, at: Vector3, base: float, tip: float, height: float, paint: StandardMaterial3D, sides := 7) -> MeshInstance3D:
	var key := Vector4(base,tip,height,sides)
	if not _meshes.has(key):
		var mesh := CylinderMesh.new()
		mesh.top_radius = tip
		mesh.bottom_radius = base
		mesh.height = height
		mesh.radial_segments = sides
		mesh.rings = 1
		_meshes[key] = mesh
	return _piece(n,_meshes[key],at,paint)


func _hoop(n: Node3D, at: Vector3, r: float, thick: float, paint: StandardMaterial3D) -> MeshInstance3D:
	var key := Vector2(r,thick)
	if not _meshes.has(key):
		var mesh := TorusMesh.new()
		mesh.inner_radius = r-thick
		mesh.outer_radius = r+thick
		mesh.rings = 36
		mesh.ring_segments = 6
		_meshes[key] = mesh
	return _piece(n,_meshes[key],at,paint)


func _box(n: Node3D, at: Vector3, size: Vector3, paint: StandardMaterial3D) -> MeshInstance3D:
	if not _meshes.has(size):
		var mesh := BoxMesh.new()
		mesh.size = size
		_meshes[size] = mesh
	return _piece(n,_meshes[size],at,paint)


func _gem(n: Node3D, signal_mat: StandardMaterial3D, radius: float) -> void:
	# Twinned, asymmetric terminations and an inset band.
	_fan(n,Vector3.UP*radius*0.57,radius*0.75,0.04,radius*1.14,signal_mat,6)
	_fan(n,Vector3.DOWN*radius*0.48,0.02,radius*0.75,radius*0.96,signal_mat,6)
	_hoop(n,Vector3.ZERO,radius*0.79,0.056,_metal(BASALT))
	_hoop(n,Vector3(0,0.12,0),radius*0.83,0.022,_metal(SALT,true))


func _make(p: Dictionary, i: int, sim) -> Dictionary:
	var n := Node3D.new()
	add_child(n)
	var signal_mat := _metal(GOLD,true).duplicate() as StandardMaterial3D
	var fixed := Node3D.new()
	var head := Node3D.new()
	n.add_child(fixed)
	n.add_child(head)
	var label := Label3D.new()
	label.font_size = 32
	label.outline_size = 9
	label.pixel_size = 0.0075
	label.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	label.visibility_range_end = 34.0
	n.add_child(label)
	var ground: MeshInstance3D
	var creature
	var base: Color = GOLD
	var tag_lift := 1.25
	var foot := 0.0
	match p.shape:
		"runner","mother","calf","rush":
			creature = Crawler.new()
			fixed.add_child(creature)
			creature.scale = Vector3.ONE*float({"mother":1.94,"runner":1.18,"calf":0.78,"rush":0.97}[p.shape])
			if p.shape=="runner":
				_fan(head,Vector3.DOWN*0.35,0.28,0.36,0.58,_metal(BASALT))
				_gem(head,signal_mat,0.55)
			elif p.shape!="rush":
				base = ICE
				_hoop(fixed,Vector3.UP*0.64,0.58,0.064,signal_mat)
				for side in [-1,1]:
					_fan(fixed,Vector3(0.42*side,0.92,0),0.18,0.015,0.65,_metal(ICE)).rotation.z = -0.44*side
			foot = 0.86
		"reed","spire","bud","perch","bell":
			base = SONG[i%3] if p.shape=="reed" else (DANGER if p.shape=="bud" else GOLD)
			var h: float = p.y
			var radius := 0.84 if p.shape!="perch" else 0.4
			_fan(fixed,Vector3.UP*(h*0.31),0.64,0.32,h*0.74,_metal(BASALT))
			for j in 6:
				var angle := TAU*j/6.0
				var blade := Node3D.new()
				fixed.add_child(blade)
				blade.rotation.y = angle
				var high := (1.0+0.35*sin(j*2.0))*h
				var mineral := _fan(blade,Vector3(0.75,0.42*high,0),0.28,0.04,high,_metal(PLATE if j%2 else BRONZE),5)
				mineral.rotation.z = -0.24
				_fan(blade,Vector3(0.75+high*0.117,0.89*high,0),0.084,0.0,0.32,signal_mat,5).rotation.z = -0.24
			_gem(head,signal_mat,radius)
			_hoop(head,Vector3.ZERO,0.98,0.04,signal_mat).rotation.x = PI/2
			foot = 2.75 if p.shape=="perch" else 1.4
			if p.shape=="bell":
				_fan(head,Vector3.UP*0.74,0.88,0.36,0.44,_metal(BRONZE))
				_hoop(head,Vector3.DOWN*0.43,0.84,0.08,_metal(SALT))
		"egg","rotor","meteor","note":
			base = DANGER if p.shape in ["meteor","note"] else GOLD
			_gem(head,signal_mat,0.66 if p.shape=="egg" else 0.88)
			_hoop(head,Vector3.ZERO,0.98,0.056,_metal(BRONZE)).rotation.x = 0.65
			_hoop(head,Vector3.ZERO,1.08,0.035,signal_mat).rotation.z = 0.87
			if p.shape=="meteor":
				for j in 4:
					_fan(head,Vector3(j*0.12-0.15,1.43,0.0),0.16,0.01,1.64+sin(j),_metal(GOLD,true),5)
		"drone":
			base = ICE
			_box(head,Vector3.ZERO,Vector3(0.56,0.22,0.69),_metal(BRONZE))
			_box(head,Vector3(0,0.04,-0.38),Vector3(0.42,0.12,0.17),signal_mat)
			_box(head,Vector3(0,0,0.02),Vector3(1.35,0.085,0.14),_metal(PLATE))
			for side in [-1,1]:
				var pod := Vector3(0.72*side,0.0,0.0)
				_hoop(head,pod,0.31,0.07,_metal(SALT))
				_hoop(head,pod+Vector3.DOWN*0.055,0.28,0.022,signal_mat)
				_fan(head,pod,0.14,0.09,0.18,_metal(BASALT))
			_fan(head,Vector3.DOWN*0.12,0.15,0.18,0.12,signal_mat)
			tag_lift = 0.53
		"coil":
			_fan(n,Vector3.UP,1.15,0.66,2.6,_metal(BASALT),10)
			for k in 6:
				_hoop(head,Vector3.UP*(0.48+k*0.39),1.15-k*0.055,0.104,signal_mat)
			_fan(head,Vector3.UP*3.24,0.72,0.02,1.35,_metal(ICE,true))
			base = DANGER
		"vane","dock":
			base = ICE if p.shape=="dock" else GOLD
			for side in [-1,1]:
				_fan(fixed, Vector3(side*2.0,1.55,0),0.34,0.09,3.6,_metal(PLATE))
				_fan(fixed, Vector3(side*2.0,3.1,0),0.34,0.1,0.88,signal_mat)
				for k in 3:
					_box(fixed,Vector3(1.94*side,0.45+k*0.4,0),Vector3(0.51,0.16,0.17),_metal(SALT)).rotation.z = -0.42*side
			_hoop(fixed,Vector3.UP*1.65,1.82,0.08,signal_mat).rotation.x = PI/2
			_gem(head,signal_mat,0.65)
			tag_lift = 2.4
			foot = 2.0
		"pod":
			base = ICE
			head.add_child(Terrain.instrument(preload("res://assets/art/scavenge/field/ridge-pod.glb")))
			head.get_child(0).scale *= 0.8
			_hoop(head, Vector3.DOWN*0.13,1.04,0.07,signal_mat)
			tag_lift = 2.1
			foot = 1.2
		"tag":
			_hoop(head,Vector3.ZERO,0.49,0.06,signal_mat).rotation.x = PI/2
			_fan(head,Vector3.ZERO,0.0,0.22,0.55,signal_mat)
			tag_lift = 0.6
		"vent","pool","pit","eye":
			if p.shape=="vent":
				_gem(head,signal_mat,0.58)
			base = ICE if p.shape in ["pool","eye"] else GOLD
			foot = 3.35 if p.shape=="eye" else (2.55 if p.shape=="pit" else (1.65 if p.shape=="vent" else 3.3))
			for j in 12:
				var r := Vector2.from_angle(j*PI/6.0)*foot
				var at := Vector3(r.x,0.14+float(j%3)*0.12,r.y)
				_fan(fixed,at,0.22,0.05,0.45+j%3*0.22,signal_mat,5)
			if p.shape=="vent":
				_hoop(fixed,Vector3.UP*0.16,1.26,0.10,_metal(BRONZE))
			if p.shape=="eye":
				_fan(fixed,Vector3(0,2.1,0),0.11,0.02,4.2,signal_mat)
		"wave":
			base = DANGER
			foot = 1.0
		"tether":
			base = DANGER if owner_event.kind=="Brood Matron" else ICE
			_fan(head,Vector3.ZERO,0.065,0.065,1.0,signal_mat)
		"line":
			base = DANGER
			for side in [-1,1]:
				_box(head,Vector3(side*1.55,0.0,-0.5),Vector3(0.16,0.18,1),signal_mat)
			for j in 8:
				for side in [-1,1]:
					_box(head,Vector3(side*0.37,0.025,-0.06-j*0.12),Vector3(0.74,0.08,0.014),signal_mat).rotation.y = -0.42*side
	if p.shape=="bud":
		foot = 7.5
	if foot>0.0:
		ground = Terrain.ground_light(p.at,foot,Color(base,0.88),true,sim.level)
		add_child(ground)
	return {"root":n,"head":head,"fixed":fixed,"label":label,"mat":signal_mat,
		"creature":creature,"base":base,"ground":ground,"lift":tag_lift,"shade":Color.TRANSPARENT}


func sync(sim) -> void:
	var active = sim.encounter()
	if active != owner_event:
		for child in get_children():
			child.hide()
			child.queue_free()
		models.clear()
		owner_event = active
		if active != null:
			for i in active.parts.size():
				models.append(_make(active.parts[i],i,sim))
	if active == null:
		return
	var dt := clampf(sim.time-_last,0.001,0.09)
	_last = sim.time
	for i in models.size():
		var v: Dictionary = models[i]
		var p: Dictionary = active.parts[i]
		var root: Node3D = v.root
		root.visible = p.show
		var ground: MeshInstance3D = v.ground
		if ground != null:
			ground.visible = p.show
		if not p.show:
			continue
		var head: Node3D = v.head
		var fixed: Node3D = v.fixed
		var label: Label3D = v.label
		var pulse := 0.5+0.5*sin(sim.time*5.0+i)
		var lit: bool = p.lit or (p.shape not in ["reed","bud"] and (active.target==i or p.at.distance_squared_to(active.goal)<0.1))
		var tint: Color = v.base
		if p.shape in ["vane","pit","vent","pool","perch","bud","note","bell","eye"] and not lit:
			tint = PLATE
		if p.shape=="vane" and active.dash and lit:
			tint = JADE
		if p.safe:
			tint = JADE
		if p.flash>0.0:
			tint = tint.lerp(Color.WHITE,minf(1.0,p.flash*2.3))
		if tint!=v.shade:
			v.mat.albedo_color = tint
			v.mat.emission = tint
			label.modulate = tint.lightened(0.30)
			v.shade = tint
		v.mat.emission_energy_multiplier = 0.36 + (0.62+0.6*pulse if lit else 0.0)+p.flash*3.0
		root.position = sim.level.on_floor(p.at)
		if not p.heading.is_zero_approx():
			root.rotation.y = atan2(-p.heading.x,-p.heading.y)
		if ground != null:
			ground.position = root.position+Vector3.UP*0.032
			ground.mesh.material.set_shader_parameter("tint",Color(tint,0.98 if lit or p.shape=="wave" else 0.57))
			if p.shape=="wave":
				ground.scale = Vector3(maxf(0.05,p.scale),1.0,maxf(0.05,p.scale))
		head.position = Vector3.UP*p.y
		label.position.y = p.y + v.lift
		label.visible = p.shape!="reed" and p.tag != "" and (lit or p.shape in ["runner","calf","spire","bud","mother"])
		if label.text!=p.tag:
			label.text = p.tag
		if v.creature != null:
			if sim.pos.distance_squared_to(p.at)<39.0*39.0:
				v.creature.pose({"speed":8.0 if p.shape=="rush" else 4.2,"flash":0.0,"stagger":0.0},dt,0.0,0.0)
			continue
		match p.shape:
			"line":
				head.scale.z = maxf(0.1,p.scale)
				var end: Vector2 = p.at+p.heading*p.scale
				var rise: float = sim.level.floor_height(end)-root.position.y
				head.rotation.x = atan2(rise,p.scale)
			"tether":
				var begin: Vector3 = root.position+Vector3.UP*p.y
				var span: Vector3 = p.end-begin
				head.global_transform = Transform3D(Basis(Quaternion(Vector3.UP,span.normalized())).scaled_local(Vector3(1,maxf(0.001,span.length()),1)),begin+span*0.5) if span.length()>0.01 else Transform3D(Basis.IDENTITY,begin)
			"rotor","note","egg","meteor","bud","spire","bell","reed":
				head.rotation.y = sim.time*(1.8 if p.shape=="meteor" else 0.65)+i*0.57
				head.scale = Vector3.ONE*(1.0+0.04*pulse+0.51*p.flash)
			"pool","pit","vent","eye":
				fixed.basis = root.basis.inverse()*sim.level.floor_basis(p.at)*root.basis
			"vane","dock":
				head.visible = p.shape=="vane" and lit and not active.dash and not p.safe
				head.rotation.y = sim.time
			"drone":
				head.position.y += 0.055*sin(sim.time*3.4)
				head.rotation.z = 0.09*sin(sim.time*2.7)
			"pod":
				head.position.y += 0.09*sin(sim.time*2.3+i)
				head.rotation.z = 0.05*sin(sim.time*2.7)
