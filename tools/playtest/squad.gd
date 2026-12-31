extends "res://tools/playtest/stages.gd"
## Exercise the second half of the roster through the real shop and field.
const JOINTS = {
	"Rb": "EarL", "Re": "WingL", "F": "Tail", "Tb": "Tendril1",
	"Xe": "FlipperL", "O": "LegL1", "Sr": "LegL0", "Es": "WingR"
}
var fighters := {}


func run():
	await setup()
	var p = Profile.read("")
	p.clears = 8
	for id in Profile.ARRIVALS:
		check(p.recruit(id), "recruited " + id)
	p.path = temp
	w.profile = p
	for offset in [4, 6]:
		w.prepare()
		await ready()
		check(w.mode == "shop", "shop ready")
		swap_team(offset)
		click(w.ui.NEXT)
		check(w.mode == "field", "entered with selected squad")
		deploy_checks()
		if offset == 4:
			first_four()
		else:
			last_four()
		fighters.clear()
		w.field.sfx.end_field()
		p.clears += 4
	DirAccess.remove_absolute(ProjectSettings.globalize_path(temp))
	# The last volley queues sounds immediately before teardown. Fixed FPS
	# advances simulated time faster than the audio thread mixes the stop.
	OS.delay_msec(100)
	await stop()


func swap_team(offset):
	var ui = w.ui
	var p = w.profile
	click(ui.tab_rect(2))
	click(ui.group_rect(0))
	click(ui.pet_rect(offset))
	tap(KEY_RIGHT)
	check(ui.pet_group == 1 and ui.selected == "", "switching groups cancels a pending swap")
	var expected = []
	for page in 2:
		var group = Profile.GROUND if page == 0 else Profile.AIR
		click(ui.group_rect(page))
		var active = p.group(page == 1)
		for slot in 2:
			var current = group.find(active[slot])
			var next = offset + slot
			# Swap in both directions without an intervening draw.
			for i in 3:
				click(ui.pet_rect(current if slot == 0 else next))
				click(ui.pet_rect(next if slot == 0 else current))
				check((group[next] in p.team) == (i % 2 == 0) and ui.selected == "", "rapid swap " + group[next])
			expected.append(group[next])
	check(p.team.size() == 4 and expected.all(func(id): return id in p.team), "both groups updated")
	check(Profile.read(temp).team == p.team, "last swap persisted")


func deploy_checks():
	w.course.packs.clear()
	w.sim.enemies.clear()
	tick()
	var start = {}
	for pet in w.squad.fighters:
		fighters[pet.id] = pet
		var part = pet.actor.rig.find_child(JOINTS[pet.id], true, false)
		check(part != null, "authored joint " + pet.id)
		start[pet.id] = part.basis
	check(fighters.size() == 4 and w.profile.team.all(func(id): return id in fighters), "four selected rigs deployed")
	w.field.keys = {KEY_W: true}
	tick(50)
	w.field.keys.clear()
	for pet in w.squad.fighters:
		var part = pet.actor.rig.find_child(JOINTS[pet.id], true, false)
		check(not start[pet.id].is_equal_approx(part.basis), "animated joint " + pet.id)
		var above = pet.actor.position.y - w.level.floor_height(pet.at)
		check(above > 1.55 if pet.air else absf(above) < .01, "formation " + pet.id)
	var target = enemy(6)
	target.stagger = 1.0
	tick(8)
	check(target.hp < target.max_hp and w.squad.fighters.all(func(f): return f.shots > 0), "automatic fire")
	for pet in w.squad.fighters:
		pet.shots = 0
	w.sim.enemies.clear()


func enemy(distance, kind = "brute"):
	var s = w.sim
	var e = s._spawn(kind, s.pos + s.forward() * distance, true)
	e.max_hp = 1000.0
	e.hp = e.max_hp
	return e


func shoot(id, expected):
	var pet = fighters[id]
	var before = expected.hp
	var shots = pet.shots
	w.squad.shoot(w, pet)
	check(pet.shots == shots + 1 and expected.hp < before, "damaged intended target " + id)
	return before - expected.hp


func first_four():
	var s = w.sim
	var near = enemy(4)
	var normal = shoot("Rb", near)
	check(s.dash() and shoot("Rb", near) > normal, "Fusehare dash bonus")
	var far = enemy(16)
	enemy(22)
	check(shoot("Re", far) > w.squad.POWER.Re, "Rhenowl prefers the farthest enemy in range")
	var charging = enemy(7)
	charging.rush_time = 1
	shoot("F", charging)
	check(charging.rush_time == 0 and charging.stagger > 0, "Vipersprig stops a rushing brute")
	s.hp = s.max_hp - 3
	for i in 10:
		shoot("Tb", near)
		var missing = 3 if i < 4 else (1 if i < 9 else 0)
		check(s.hp == s.max_hp - missing, "Verdantick heals every fifth shot up to maximum HP")


func last_four():
	var s = w.sim
	var light = enemy(5, "crawler")
	var distance = s.pos.distance_to(light.pos)
	shoot("Xe", light)
	check(s.pos.distance_to(light.pos) > distance and w.level.is_open(w.level.cell_at(light.pos)), "Starwhale push")
	var heavy = enemy(4)
	var at = heavy.pos
	shoot("Xe", heavy)
	check(heavy.pos == at, "heavy enemies resist the push")
	var normal = shoot("O", heavy)
	s.pistol_heat = .8
	check(shoot("O", heavy) > normal, "Cinderlung heat bonus")
	var behind = enemy(-4)
	check(shoot("Sr", behind) > w.squad.POWER.Sr, "Rosemane protects the rear")
	normal = shoot("Es", heavy)
	for scale in [1, 2, 1]:
		check(is_equal_approx(shoot("Es", heavy), normal * scale), "Afterbolt doubles only every third shot")
