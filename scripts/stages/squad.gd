extends RefCounted
## Encounters are independent of equipment. Found species leave the route even
## when both of their positions are occupied. Only equipped animals can fire.
const Profile = preload("res://scripts/stages/progress.gd")
const Wild = preload("res://scripts/scavenge/wild_view.gd")
const POWER = {
	"Li": 13, "Mg": 10, "Ca": 17, "Ge": 12, "Pu": 16, "Ne": 11, "Ti": 19, "Tc": 14,
	"Rb": 12, "Re": 17, "F": 12, "Tb": 10, "Xe": 18, "O": 11, "Sr": 13, "Es": 11
}
const RATE = {
	"Li": .86, "Mg": 1.11, "Ca": 1.46, "Ge": 1.1, "Pu": 1.6, "Ne": 1.05, "Ti": 1.5, "Tc": 1.2,
	"Rb": .95, "Re": 1.55, "F": 1.06, "Tb": 1.24, "Xe": 1.52, "O": .98, "Sr": 1.1, "Es": 1.12
}
var waiting := []
var fighters := []
var traces := []
var closest = {}


func place(w):
	for id in w.course.encounters:
		var p = w.course.encounters[id]
		var actor = Wild.new(w.game.model(id), p, w.level)
		w.field.world.add_child(actor)
		actor.skin.set_shader_parameter("shoulder_view", true)
		actor.rest_scale *= 1.64
		actor.rig.scale = Vector3.ONE * actor.rest_scale
		actor.pose(p, w.sim.pos, 0, .01)
		var ring = w.course.art.ring(w, p, 1.6, Color(w.GOLD, .68))
		waiting.append({"id": id, "actor": actor, "at": p, "ring": ring})


func deploy(w):
	for id in w.profile.team:
		join(w, id, w.sim.pos)


func join(w, id, p):
	var flying = id in Profile.AIR
	var side = -1.0 if w.profile.group(flying).find(id) == 0 else 1.0
	var actor = w.field._partner_actor({"model": id}, p)
	# Use the rig's existing sight-line fade when a turn pulls a wing or
	# tail between the camera and its target.
	actor.skin.set_shader_parameter("shoulder_view", false)
	var place = flank(w.sim, side, flying)
	var at = place if p == w.sim.pos and w.sim._clear_path(p, place, .25) else p
	actor.last_pos = at
	if flying:
		actor.shadow.mesh.material.set_shader_parameter("tint", Color(.02, .025, .06, .38))
	var hue = w.game.type_color(w.game.model(id)["class"]).lightened(.3)
	fighters.append(
		{
			"id": id,
			"at": at,
			"actor": actor,
			"hue": hue,
			"air": flying,
			"side": side,
			"ready": w.sim.time + .15 * fighters.size(),
			"focus": Vector2.INF,
			"fired": -1.0,
			"shots": 0
		}
	)


func flank(s, side, flying):
	var ahead = s.forward()
	return s.pos + ahead * (1.3 if flying else 1.75) + ahead.orthogonal() * side * (2.35 if flying else 2.1)


func step(w, dt):
	var s = w.sim
	closest = {}
	var best = 17.0
	for animal in waiting.duplicate():
		var d = animal.at.distance_to(s.pos)
		animal.actor.visible = d < 64.0
		if not animal.actor.visible:
			continue
		animal.actor.pose(animal.at, s.pos, s.time, dt)
		if d > best or not w.level.line_of_sight(s.pos, animal.at):
			continue
		if d <= 3.25:
			waiting.erase(animal)
			animal.ring.queue_free()
			animal.actor.queue_free()
			if w.profile.recruit(animal.id):
				var active = animal.id in w.profile.team
				if active:
					join(w, animal.id, animal.at)
				w.field._burst(w.level.on_floor(animal.at, .7), w.GOLD, 12, .09, 2.3)
				w.say(w.game.model_name(animal.id) + (" joined you" if active else " found   ·   Swap at the shop"), w.GOLD)
			continue
		best = d
		closest = animal
	for trace in traces.duplicate():
		trace.life -= dt
		if trace.life <= 0:
			trace.node.queue_free()
			traces.erase(trace)
		else:
			trace.node.scale.x = trace.life * .38
			trace.node.scale.z = trace.life * .38
	for pet in fighters:
		var place = flank(s, pet.side, pet.air)
		if not s._clear_path(s.pos, place, .25):
			place = s.pos.lerp(place, .43)
		pet.at = s._move_partner(pet.at, place, dt, 1.55)
		var focus = pet.focus if s.time - pet.fired < .42 else pet.at + s.forward() * 7
		pet.actor.pose(pet.at, focus, s.time, dt, s.time - pet.fired)
		if pet.air:
			pet.actor.position.y = w.level.floor_height(pet.at) + 1.8 + .17 * sin(s.time * 1.9 + pet.side * 1.8)
			# The airborne rig rises, but its soft shadow stays on the trail.
			pet.actor.shadow.global_transform = Transform3D(
				w.level.floor_basis(pet.at).scaled(Vector3.ONE * 1.35), w.level.on_floor(pet.at, .016)
			)
		if s.time >= pet.ready:
			shoot(w, pet)


func shoot(w, pet):
	var s = w.sim
	var id = pet.id
	var origin = pet.actor.cast_origin()
	var target = {}
	var best = INF
	var reach = 17.0 if id == "Re" else (14.0 if pet.air else 10.0)
	var facing = s.forward() if id == "Sr" else Vector2.ZERO
	for e in s.enemies:
		if not e.awake or e.hp <= 0:
			continue
		var d = pet.at.distance_to(e.pos)
		if d > reach:
			continue
		var score = d
		if (
			(id == "Mg" and e.kind == "crawler")
			or (id == "Ne" and e.kind == "shardwing")
			or (id == "Ti" and e.kind in ["brute", "titan"])
			or (id == "F" and e.rush_time > 0)
			or (id == "Sr" and facing.dot(e.pos - s.pos) < 0)
		):
			score -= 20
		elif id == "Tc":
			score = e.hp + d * .1
		elif id == "Re":
			score = -d
		if score >= best or not w.level.line_of_sight(pet.at, e.pos):
			continue
		var at = w.level.on_floor(e.pos, s.aim_height(e))
		var distance = origin.distance_to(at)
		if s._static_stop(origin, origin.direction_to(at), distance).distance + .12 < distance:
			continue
		target = e
		best = score
	if target.is_empty():
		pet.ready = s.time + .13
		return
	pet.ready = s.time + RATE[id] * (1.0 - .1 * w.profile.levels[4])
	pet.fired = s.time
	pet.shots += 1
	pet.focus = target.pos
	var power = POWER[id] * (1.0 + .25 * w.profile.levels[3])
	var end = w.level.on_floor(target.pos, s.aim_height(target))
	var bonus = (
		(id == "Ne" and target.kind == "shardwing")
		or (id == "Ti" and target.kind in ["brute", "titan"])
		or (id == "Tc" and target.hp < target.max_hp * .4)
		or (id == "Rb" and s.dash_ready > s.cfg.player.dash.cooldown - .5)
		or (id == "Re" and pet.at.distance_to(target.pos) > 10.0)
		or (id == "Sr" and facing.dot(target.pos - s.pos) < 0)
	)
	if id == "Mg" and target.kind == "crawler" and target.spit_windup:
		target.spit_lane = null
		target.spit_timer = maxf(target.spit_timer, .63)
	if id == "Ti" and target.shield > 0:
		target.shield = maxf(0, target.shield - power)
	if id == "Ca" and target.charge_state == "":
		target.stagger = maxf(target.stagger, .48)
	if id == "F" and target.rush_time > 0:
		target.rush_time = 0.0
		target.stagger = maxf(target.stagger, .35)
	if id == "O":
		power *= 1.0 + .65 * s.pistol_heat
	if id == "Es" and pet.shots % 3 == 0:
		power *= 2.0
	hit(w, target, power * (1.65 if bonus else 1.0), origin, end, pet.hue)
	if id == "Tb" and pet.shots % 5 == 0 and s.hp < s.max_hp:
		s.hp = minf(s.max_hp, s.hp + 2.0)
		w.field._burst(w.level.on_floor(s.pos, .7), w.MINT, 7, .055, 1.4)
	if id == "Xe" and target.hp > 0 and not target.poise:
		var push = s.pos.direction_to(target.pos) * .95
		target.pos = s._slide(target.pos, push, target.radius * .8)
	if id in ["Ge", "Pu"]:
		for other in s.enemies.duplicate():
			if other.id == target.id or not other.awake or other.pos.distance_to(target.pos) > (5.8 if id == "Ge" else 3.1):
				continue
			if w.level.line_of_sight(target.pos, other.pos):
				hit(w, other, power * .63, end, w.level.on_floor(other.pos, s.aim_height(other)), pet.hue)
				if id == "Ge":
					break


func hit(w, e, amount, from, to, hue):
	var s = w.sim
	var node = w.course.art.piece(
		w.field.world, "beam", (from + to) * .5, Vector3(.036, maxf(.01, from.distance_to(to)), .036), hue, 1.65
	)
	node.quaternion = Quaternion(Vector3.UP, (to - from).normalized())
	traces.append({"node": node, "life": .115})
	s._damage(e, amount, false, s.Strike.COVER)
	e.flash = .1
	w.field._burst(to, hue, 4, .052, 1.45)
	if e.hp <= 0:
		s._kill(e, s.Strike.COVER)
