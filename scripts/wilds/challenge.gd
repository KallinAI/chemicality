extends RefCounted
## A clearing uses existing study, movement, dash and pistol input. Timed
## attempts restart on leaving. Earned objectives are held until extraction.
const Park = preload("res://scripts/wilds/sanctuary.gd")
const Wild = preload("res://scripts/scavenge/wild_view.gd")
const BLUE = Color("#65dfff")
const GOLD = Color("#ffbe45")
const GREEN = Color("#67f6a9")
const RED = Color("#ff6148")
const INK = Color("#34404d")
const POLLEN_TIME := 5.5
const PROMPTS = [
	"Hold right-click on the stray to gain its trust",
	"Walk into the gold flowers to collect pollen",
	"Stand still and hold right-click on a herd member",
	"Gather blue buds between waves",
	"Keep the wanderer in sight with right-click",
	"Take the spark from the gold spire",
	"Watch the stones flash, then shoot in order",
	"Shoot two moving orbs",
	"Turn all four lights gold",
	"Use Space to dash through the lit gate",
	"Keep enemies out of the green nest",
	"Lure the Titan into the gold rocks or defeat it",
	"Defeat the pack",
	"Shoot a gold crystal to free a flier",
	"Shoot red spikes and spare the green rings"
]
var kind: int
var slot: int
var center: Vector2
var variant: int
var active = false
var done = false
var group = []
var backup = []
var sprung = false
var round_index = 0
var interrupted = false
var pads = []
var warning = {}
var strike = preload("res://scripts/wilds/strike.gd").new()
var echo_until := 0.0
var pulse_at = 0.0
var study_tip = ""
var green_spore = -1
var latch
var actors = []
var sites = []
var objects = []
var lights = []
var flower_rings = []
var pollen
var pollen_ring
var beacon
var tide
var bits = 0
var progress = 0
var pattern = []
var elapsed = 0.0
var left = 0.0
var last_shot = -10.0
var lock = -1
var focus = 0.0
var charge = 0.0
var faults = 0
var flash = -1
var last_pos: Vector2
var stage = 0
var show_until = 0.0
var lost_focus := 0.0
var surge_passed := false
var studied = []
var preview = []
var crowns = []
var gate_light
var ready_to_watch := false
var carried := false
var close_enough := false
var sprouting = []
var last_switch = -1
var marked_lights = []
var light_goal = 9


func _init(which: int, column: int, at: Vector2, seed_value: int):
	kind = which
	slot = column
	center = at
	variant = seed_value
	var rng = RandomNumberGenerator.new()
	rng.seed = variant
	for i in 4:
		pattern.append(rng.randi_range(0, 2))
	if pattern[1] == pattern[0]:
		pattern[1] = (pattern[0] + 1) % 3
	if pattern[2] == pattern[1]:
		pattern[2] = (pattern[1] + 2) % 3
	if kind == 8:
		bits = [0, 3, 5, 6, 9, 10, 12][variant % 7]
		light_goal = [9, 6, 3, 12, 5, 10][posmod(variant / 7, 6)]


func spawn(w) -> void:
	# These packs have their own wake condition. Reserve their IDs up front
	# so returning through a pass cannot respawn a defeated attacker.
	if kind in [0, 10, 12]:
		var flank = ["skitter", "crawler"] if kind == 0 else ["brute", "skitter", "shardwing"]
		if w.reserve.sector > 0:
			flank.append("skitter" if kind == 0 else "crawler")
		var locations = [center + Vector2(-11, 10), center + Vector2(10, -9), center + Vector2(0, 15), center + Vector2(13, 4)]
		w.pack(flank, locations)
		backup = w.flocks.back()
		for e in backup:
			e.dormant = true
			e.mission_reserve = true
	var kinds = []
	match kind:
		10:
			kinds = ["skitter", "crawler", "skitter", "crawler"]
		11:
			kinds = ["titan"]
		12:
			kinds = ["crawler", "skitter", "skitter", "shardwing"]
		13:
			kinds = ["shardwing", "shardwing"]
	if kinds.is_empty():
		return
	var pts = []
	for i in kinds.size():
		var angle = PI * 1.5 + i * TAU / kinds.size()
		pts.append(center + Vector2.from_angle(angle) * (13 if i == 0 or kind == 10 else 9))
	w.pack(kinds, pts)
	group = w.flocks.back()
	if kind == 11:
		var e = group.front()
		e.guardian = true
		e.hp = 690
		e.max_hp = e.hp
		e.damage = 32
		e.max_shield = 380.0
		e.shield = e.max_shield
		e.speed = 3.85
		e.charge = e.charge.merged({"range": [3.0, 25.0], "every": 3.0, "damage": 33.0, "speed": 21.0, "crash_stun": 2.4}, true)
		e.slam = e.slam.merged({"damage": 27.0, "windup": 0.86}, true)
	if kind == 13:
		for e in group:
			e.channeling = true


func release_pack(w):
	sprung = true
	for e in backup:
		if e.hp > 0:
			e.dormant = false
			e.mission_reserve = false
			e.awake = true
			w.field._burst(w.level.on_floor(e.pos, 1.0), RED, 12, .14, 2.6)


func save() -> Dictionary:
	return {
		"bits": bits,
		"progress": progress if kind in [0, 4, 14] else 0,
		"charge": charge,
		"faults": faults,
		"sprung": sprung,
		"round": round_index
	}


func lit(w, p: Vector2, h: float, col: Color, radius: float):
	var node = w.facet(radius, col, w.field.world)
	node.position = w.level.on_floor(p, h)
	objects.append(node)
	return node


func animal(w, r, p: Vector2):
	var actor = Wild.new(w.game.model(r.id), p, w.level)
	w.field.world.add_child(actor)
	actor.rig.scale *= 1.75
	actor.skin.set_shader_parameter("shoulder_view", true)
	actors.append({"view": actor, "at": p, "start": p})


func place(w, r) -> void:
	var a = r.art
	stage = r.sector
	# Later crossings use a longer echo sequence and a steeper orbit.
	if kind == 6:
		if stage == 0:
			pattern.resize(3)
		elif stage == 2:
			pattern.append((pattern.back() + 1 + variant % 2) % 3)
	done = (int(w.trip.work.get(r.sector, 0)) & (1 << slot)) != 0
	if w.recalled.has("tasks"):
		var saved = w.recalled.tasks[slot]
		bits = saved.bits
		progress = saved.progress
		charge = saved.charge
		faults = saved.faults
		round_index = saved.round
		if saved.sprung and not done:
			release_pack(w)
		if kind == 11 and bits and group:
			group[0].shield = 0
	var tint = r.COLORS[slot]
	var mark = center + Vector2(0, -16)
	beacon = a.pivot(w, mark)
	a.piece(beacon, "post", Vector3.UP * 3.8, Vector3(.36, 8, .36), INK)
	for hand in [-1, 1]:
		var x = hand * 2.4
		var lean = hand * .38
		a.piece(beacon, "post", Vector3(x, 3.4, 0), Vector3(.84, 9, .84), INK, 0, Vector3(0, 0, lean))
		a.piece(beacon, "post", Vector3(x * 1.07, 3.4, .16), Vector3(.26, 9.36, .26), tint, .54, Vector3(0, 0, lean))
		a.piece(beacon, "bud", Vector3(x * 1.43, 1.13, 0), Vector3(2.4, 3.45, 2.4), a.TRIM, .03)
	for i in slot + 1:
		a.piece(
			beacon, "hoop", Vector3.UP * (8.0 + i * 1.25), Vector3.ONE * (4.4 - i * .83), tint, 1.5, Vector3(.19, i * .5, 0)
		)
	a.piece(beacon, "bud", Vector3.UP * 9, Vector3(1.5, 5.7, 1.5), tint, .55)
	if slot == 0:
		for h in [-1, 1]:
			a.piece(beacon, "bud", Vector3(1.45 * h, 8.65, 0), Vector3(1.65, 6.45, 1.65), tint, .35, Vector3(0, 0, -h * .93))
	elif slot == 1:
		a.piece(beacon, "beam", Vector3.UP * 10, Vector3(3.24, 3.24, .7), INK, .0, Vector3(0, 0, PI / 4))
		a.piece(beacon, "beam", Vector3.UP * 10, Vector3(2.45, 2.45, .86), tint, .52, Vector3(0, 0, PI / 4))
	else:
		for h in [-1, 1]:
			a.piece(beacon, "beam", Vector3(1.15 * h, 9.14, 0), Vector3(.8, 5.4, .7), tint, .51, Vector3(0, 0, h * -.55))
	for i in 6:
		a.bloom(w, mark + Vector2.from_angle(i * TAU / 6) * 1.95, tint, 1.2)
	if done:
		if kind == 13:
			for e in group:
				e.channeling = false
		beacon.scale = Vector3.ONE * .37
		return
	var flip = 1 if variant % 2 else -1
	match kind:
		0:
			sites = [center + Vector2(12 * flip, 11)]
			animal(w, r, center + Vector2(-10 * flip, -6))
			if sprung:
				actors[0].at = center
			pads.append(a.ring(w, center, 4, GOLD))
			pads[0].visible = not sprung
			for i in 6:
				a.bloom(w, center + Vector2.from_angle(i * TAU / 6) * 3.9, GOLD, .85)
			a.arch(w, sites[0], center, GREEN)
			a.ring(w, sites[0], 4, Color(GREEN, .8))
		1, 3:
			if kind == 1:
				# Keep the center below the shoulder camera so the next flower is visible.
				for i in 4:
					a.bloom(w, center + Vector2.from_angle(i * PI / 2) * 1.3, GOLD, 1.05)
				pollen_ring = a.ring(w, center, 2.6, GOLD)
				pollen = a.pivot(w, center)
				for i in 8:
					var mote = w.facet(.034 + (i % 3) * .008, Color("#ff9c16"), pollen)
					var offset = Vector2.from_angle(i * TAU / 8) * (.8 + .22 * (i % 2))
					mote.position = Vector3(offset.x, 1.35 + .21 * ((i * 3) % 5), offset.y)
			else:
				tide = a.ring(w, center, 16, Color(RED, .92))
				tide.hide()
				pads.append(a.ring(w, center, 3.5, GREEN))
				for i in 6:
					a.bloom(w, center + Vector2.from_angle(i * TAU / 6) * 3.4, GREEN, .9)
			for i in 3:
				var p = center + Vector2.from_angle(i * TAU / 3 + variant % 12 * .28) * 12
				sites.append(p)
				var delivered = kind == 1 and (bits & (1 << i)) != 0
				var bud = a.bloom(w, p, GREEN if delivered else BLUE, .9 if delivered else 2.0)
				objects.append(bud)
				bud.visible = delivered or (bits & (1 << i)) == 0
				var ring = a.ring(w, p, 2.15, Color(BLUE, .52))
				ring.visible = (bits & (1 << i)) == 0
				flower_rings.append(ring)
		2:
			for i in 3:
				animal(w, r, center + Vector2.from_angle(i * TAU / 3 + variant) * 8.0)
				studied.append(a.ring(w, actors[i].at, 1.55, GREEN))
				studied.back().visible = (bits & (1 << i)) != 0
		4:
			animal(w, r, track_point(0))
			sites.append(center + Vector2(-14 * flip, -8))
			pads.append(a.ring(w, sites[0], 3.3, GOLD))
			pads[0].visible = progress == 1
			for i in 8:
				var p = track_point(-i * .19)
				lit(w, p, 0.18, GOLD, .19).scale = Vector3(.85, .54, 1.55)
		5, 9:
			gate_light = a.pivot(w, center)
			for j in 2:
				a.piece(
					gate_light,
					"bud",
					Vector3.UP * (.47 * j),
					Vector3(.88, 1, .88),
					GOLD if j else INK,
					.65,
					Vector3(0, 0, PI if not j else 0.0)
				)
			# Each course has comparable leg lengths with different sight
			# lines. The lock is always visible from the second hoop.
			var courses = [
				[Vector2(-12, 10), Vector2(11, 4), Vector2(-6, -9), Vector2(13, -12)],
				[Vector2(-14, 8), Vector2(6, 13), Vector2(14, -7), Vector2(-7, -13)],
				[Vector2(0, 16), Vector2(-15, 1), Vector2(4, -11), Vector2(15, 6)]
			]
			for p in courses[posmod(variant / 8, courses.size())]:
				sites.append(center + Vector2(p.x * flip, p.y).rotated((variant % 8) * PI / 4))
			if kind == 5:
				pads.append(a.ring(w, center, 3.6, GREEN))
				pads[0].hide()
				w.shard(sites[0], GOLD, 4)
				a.ring(w, sites[0], 2.5, Color(GOLD, .7))
			else:
				latch = w.facet(1.18, RED, w.field.world)
				latch.position = w.level.on_floor(sites[2], 1.8)
				latch.hide()
			for i in 4:
				if i > 0:
					for step_index in 6:
						var path_point = sites[i - 1].lerp(sites[i], (step_index + 1) / 7.0)
						w.shard(path_point, BLUE, .37 + .14 * step_index)
				var parent = a.pivot(w, sites[i])
				objects.append(parent)
				if kind == 5 and i == 0:
					continue
				var dir = sites[i] - sites[i - 1] if i else Vector2.UP
				parent.rotation.y = atan2(dir.x, dir.y)
				for col in [INK, GOLD]:
					var hoop = a.piece(
						parent,
						"hoop",
						Vector3.UP * 1.75,
						Vector3.ONE * 4.8,
						col,
						.95 if col == GOLD else 0.0,
						Vector3(PI / 2, 0, 0)
					)
					if col == GOLD:
						hoop.scale *= 1.06
				a.ring(w, sites[i], 2.45, Color(BLUE, .65))
			highlight_gate()
		6, 7, 8, 13:
			if kind == 7:
				for side in [-1, 1]:
					var spot = center + Vector2(10 * side, 10)
					sites.append(spot)
					pads.append(a.ring(w, spot, 4.2, GOLD))
					for j in 5:
						var delta = Vector2.from_angle(j * TAU / 5) * 4.1
						a.piece(pads.back(), "bud", Vector3(delta.x, .72, delta.y), Vector3(.65, 1.65, .65), GOLD, .8)
				show_pad()
			var n = 3 if kind == 6 else (2 if kind == 13 else 4)
			for i in n:
				var p = center + Vector2((i - (n - 1) * .5) * 6.3, -3)
				sites.append(p)
				var h = 3 if kind in [6, 8] else 5
				if kind in [6, 8]:
					var pillar = a.pivot(w, p)
					a.piece(pillar, "post", Vector3.UP, Vector3(1.3, 2.1, 1.3), INK)
					a.piece(pillar, "hoop", Vector3.UP * h, Vector3.ONE * 3.26, BLUE, .6, Vector3(PI / 2, 0, 0))
					var glow = w.facet(1.11, GOLD, w.field.world)
					glow.position = w.level.on_floor(p, h)
					glow.visible = kind == 8 and (bits & (1 << i)) != 0
					lights.append(glow)
					if kind == 8:
						var rim = a.piece(pillar, "hoop", Vector3.UP * h, Vector3.ONE * 3.83, GOLD, 1, Vector3(PI / 2, 0, 0))
						rim.hide()
						preview.append(rim)
						var mark_light = a.piece(
							pillar, "beam", Vector3.UP * 5.65, Vector3(.93, .93, .93), GOLD, .72, Vector3(0, 0, PI / 4)
						)
						mark_light.visible = round_index == 1 and (light_goal & (1 << i)) != 0
						marked_lights.append(mark_light)
				var core = lit(w, p, h, BLUE if kind in [6, 8] else GOLD, 1.02)
				# Dark bands keep bright targets legible against the sky.
				if kind in [7, 13]:
					a.piece(core, "hoop", Vector3.ZERO, Vector3.ONE * 2.51, INK, .0, Vector3(.39, 0, .3))
					a.piece(core, "hoop", Vector3.ZERO, Vector3.ONE * 2.52, INK, .0, Vector3(PI / 2, .3, .1))
					a.piece(core, "hoop", Vector3.ZERO, Vector3.ONE * 2.5, INK, .0, Vector3(0, .3, PI / 2))
					core.mesh.material.emission_energy_multiplier = .46
				if kind in [7, 13]:
					core.visible = (bits & (1 << i)) == 0
			if kind == 13:
				for i in group.size():
					group[i].channeling = (bits & (1 << i)) == 0
		10:
			a.ring(w, center, 6.5, Color(GREEN, .9))
			for i in 7:
				var p = center + Vector2.from_angle(i * TAU / 7) * 6.4
				lights.append(a.bloom(w, p, GREEN, .82))
				lights.back().hide()
			animal(w, r, center)
		11:
			for i in 2:
				var p = center + Vector2(-4 + 8 * i, -3 + i * 6)
				sites.append(p)
				var spire = a.pivot(w, p)
				a.piece(spire, "bud", Vector3.UP * 1.84, Vector3(3.3, 5.3, 3.3), GOLD, .68)
				a.piece(spire, "hoop", Vector3.UP * 1.05, Vector3.ONE * 3.8, RED, .65, Vector3(.3, 0, .2))
				objects.append(spire)
				spire.visible = (bits & (1 << i)) == 0
		12:
			for i in 5:
				w.shard(center + Vector2.from_angle(i * TAU / 5) * 14.5, RED, 2.5)
		14:
			sprouting = a.sapling(w, center)
			for i in 8:
				sprouting[i].visible = i < progress
			a.ring(w, center, 7.2, Color(GREEN, .77))
			for i in 3:
				var orb = lit(w, center, 3.6, RED, .84)
				orb.hide()
				var spikes = Node3D.new()
				orb.add_child(spikes)
				for j in 8:
					var angle = j * PI / 4
					var axis = Vector3(-sin(angle), cos(angle), 0)
					a.piece(spikes, "bud", axis * 1.05, Vector3(.56, 1, .52), Color("#b63531"), .26, Vector3(0, 0, angle))
				var halo = a.piece(orb, "hoop", Vector3.ZERO, Vector3.ONE * 3.3, GREEN, .9, Vector3(PI / 2, 0, 0))
				halo.hide()
				crowns.append([spikes, halo])
				sites.append(-float(i) * 2)
	for actor in actors:
		actor.view.pose(actor.at, w.sim.pos, w.sim.time, .01, 0, 0, false)


func leave(w):
	cancel_warning()
	strike.clear()
	echo_until = 0
	active = false
	lock = -1
	focus = 0.0
	lost_focus = 0
	ready_to_watch = false
	last_switch = -1
	interrupted = false
	for rim in preview:
		rim.hide()
	elapsed = 0.0
	pulse_at = 0.0
	left = 0.0
	if kind == 1:
		update_pollen(w)
	if kind == 3:
		tide.hide()
		surge_passed = false
	if kind == 4 and progress == 1:
		progress = 2
		pads[0].hide()
	if kind == 14:
		close_enough = false
	if kind == 6:
		for light in lights:
			light.hide()
	if kind in [5, 6, 9]:
		progress = 0
	if kind in [5, 9]:
		highlight_gate()
		if kind == 5:
			pads[0].hide()
		else:
			latch.hide()


func prompt() -> String:
	return PROMPTS[kind]


func retry_tip():
	match kind:
		0, 12:
			return (
				"Shoot a violet bloom as the pack closes in."
				if kind == 12
				else "Clear the ambush before leading the stray onward."
			)
		1:
			return "Dash into blue flowers to keep your pollen."
		3:
			return "Dash through the tide or wait on the green island."
		6:
			return "Wait for the full pattern before firing."
		7:
			return "Shoot from the edge of the gold ring, then move."
		8, 10:
			return "Step sideways as soon as the red strip appears."
		11:
			return "Line up a gold rock, then dodge the charge."
		13:
			return "Break both crystals quickly to stun the fliers."
		14:
			return "Dash into the wave as it reaches your feet."
	return "Bring one win home before risking a second."


func status(w = null) -> String:
	if done:
		return "Clearing complete"
	var s = w.sim if w else null
	var count = Park.bits(bits)
	match kind:
		0:
			if not progress:
				if s and s.pos.distance_to(actors[0].at) > 20:
					return "Approach the stray"
				return prompt()
			if sprung and backup.any(func(e): return e.hp > 0):
				return "Protect the stray   ·   Clear the ambush"
			if s and s.pos.distance_to(actors[0].at) > 13:
				return "Go back for the stray"
			return "Lead it through the green arch" if sprung else "Lead it into the gold ring"
		1:
			if left == POLLEN_TIME and not carried:
				return "Pollen collected   ·   Walk into a blue flower"
			if left > 0:
				var tip = "Walk into blue   ·   Dash to keep pollen" if count < 2 else "Reach the last blue flower"
				if carried and count == 1:
					tip = "Pollen kept   ·   Dash through another blue flower"
				return "%d/3   ·   %s   ·   %.1f s" % [count, tip, maxf(.1, left)]
			if bits:
				return "%d/3 pollinated   ·   Return to gold for pollen" % count
		2:
			var tip = study_tip
			if tip == "":
				tip = (
					"Hold right-click to study"
					if lock >= 0 and lost_focus == 0
					else ["Aim at a herd member", "Give the herd space", "Move close to the last one"][count]
				)
			return "%d/3   ·   %s" % [count, tip]
		3:
			if tide and tide.visible and not surge_passed:
				return "Wave incoming   ·   Dash through it or shelter in green"
			if bits == 7:
				return "Bring the buds back to the green island"
			return "%d/3   ·   Gather the blue buds" % count
		4:
			if not progress and s and s.pos.distance_to(actors[0].at) > 20:
				return "Follow the tracks to the wanderer"
			if progress == 2:
				return "Trail found   ·   Get close to chase again"
			if progress:
				return "Race to the gold ring   ·   %.1f s" % left
			return "Track it for 3 s   ·   Hold right-click"
		5, 9:
			if not progress:
				return prompt()
			var move = "Dash between lit hoops" if kind == 5 else "Space   ·   Dash through the lit gate"
			if kind == 9 and latch.visible:
				move = "Shoot the red lock"
			if kind == 5 and progress == 4:
				move = "Bring the spark to green"
			return "%d/4   ·   %s   ·   %.1f s" % [progress, move, left]
		6:
			if interrupted:
				return "Clear nearby enemies to see the pattern again"
			if not ready_to_watch:
				if not close_enough:
					return "Move closer to the stones"
				return "Step back to see all three stones" if s and s.pos.distance_to(center) < 7 else "Face all three stones"
			var how = "in reverse" if round_index else "in order"
			if elapsed < show_until:
				return "Watch   ·   Then shoot " + how
			if echo_until > elapsed:
				return "Shoot in reverse   ·   %d/%d   ·   %.1f s" % [progress, pattern.size(), echo_until - elapsed]
			if round_index:
				return "Shoot in reverse   ·   First shot starts the clock"
			return "Shoot %s   ·   %d/%d" % [how, progress, pattern.size()]
		7:
			var move = "Shoot the moving orbs"
			if orb_count() >= 2 and s and s.pos.distance_to(sites[pad_index()]) > 4.2:
				move = "Step into the lit gold ring"
			return "%d/4   ·   %s" % [orb_count(), move]
		8:
			if strike.mark:
				return "Watch for diamonds"
			if round_index:
				return "Leave only the lights under diamonds gold"
			return prompt() + "   ·   One shot flips three"
		10:
			if sprung and backup.any(func(e): return e.hp > 0):
				return "Defeat the flankers to restart the shield"
			if (group + backup).any(
				func(e): return e.hp > 0 and not e.get("dormant", false) and (sprung or center.distance_to(e.pos) < 6.5)
			):
				return "Clear the nest of enemies"
			var verb = "Hold the ring" if s and s.pos.distance_to(center) <= 6.5 else "Stand in the green ring"
			return "%s   ·   Shield %d%%" % [verb, int(charge * 100 / 7)]
		11:
			if group and group[0].charge_state == "aim":
				return "Charge coming   ·   Dash sideways"
			if bits:
				return "Armor down   ·   Finish it or bait one more charge"
		12:
			var n = (group + backup if sprung else group).filter(func(e): return e.hp > 0).size()
			return ("Flankers   ·   " if sprung else "Defeat the pack   ·   ") + str(n) + " left"
		13:
			if count == 1 and left > 0 and group.all(func(e): return e.hp > 0):
				return "Break the other crystal to stun both   ·   %.1f s" % left
			if group.any(func(e): return e.hp > 0 and not e.channeling):
				return "Defeat the exposed flier" if count == 1 else "Defeat the fliers"
			return "Shoot the remaining crystal" if count else prompt()
		14:
			if not close_enough:
				return "Approach the tree to defend it"
			return "%d/8   ·   Shoot spikes, spare rings   ·   Tree %d/3" % [progress, 3 - faults]
	return prompt()


# A small turn cue is useful for a single, off-camera target. Never choose
# an enemy, solve a puzzle or dictate which of several flowers to visit.
func destination(w):
	match kind:
		0:
			if not progress or w.sim.pos.distance_to(actors[0].at) > 13:
				return actors[0].at
			if not sprung:
				return center
			if backup.all(func(e): return e.hp <= 0):
				return sites[0]
		1:
			if left <= 0:
				return center
			if Park.bits(bits) == 2:
				for i in 3:
					if not bits & (1 << i):
						return sites[i]
		2:
			if Park.bits(bits) == 2:
				for i in 3:
					if not bits & (1 << i):
						return actors[i].at
		3:
			if bits == 7:
				return center
		4:
			return sites[0] if progress == 1 else actors[0].at
		5, 9:
			return center if progress == 4 else sites[progress]
		6, 8:
			return center + Vector2(0, -3)
		7:
			if orb_count() >= 2 and w.sim.pos.distance_to(sites[pad_index()]) > 4.2:
				return sites[pad_index()]
		10:
			return center
		13:
			if bits in [1, 2] and (left > 0 or group.all(func(e): return e.channeling or e.hp <= 0)):
				var ore = objects[1 if bits == 1 else 0].position
				return Vector2(ore.x, ore.z)
		14:
			if not close_enough:
				return center
	return Vector2.INF


func finish(w, r):
	if done:
		return
	cancel_warning()
	strike.clear()
	for pad in pads:
		pad.hide()
	done = true
	active = false
	focus = 0
	beacon.scale = Vector3.ONE * .37
	if gate_light:
		gate_light.hide()
	for diamond in marked_lights:
		diamond.hide()
	for rim in preview:
		rim.hide()
	if kind == 1:
		pollen.hide()
		pollen_ring.hide()
	if kind == 3:
		tide.hide()
	if kind in [7, 11, 13, 14]:
		for obj in objects:
			obj.hide()
	if kind != 8:
		for glow in lights:
			glow.show()
	# A living patch replaces the tall marker. The plant can be seen from
	# the path back across the clearing and does not cover the return beam.
	for j in 7:
		var p = center + Vector2.from_angle(j * TAU / 7) * 3.0
		var flower = r.art.bloom(w, p, GREEN if j % 2 else GOLD, 1.2 + .2 * (j % 3))
		r.grow(flower, j * .08)
	if actors.is_empty():
		w.country.pet(w, r.id, center + Vector2(1.1, .72), 1.5)
	w.field._burst(w.level.on_floor(w.sim.pos, 1.4), GREEN, 22, .13, 2.8)
	r.complete(w, slot)


func step(w, r, dt: float, gap: float):
	var s = w.sim
	if not active:
		active = true
		w.hint_left = 0
		last_pos = s.pos
		last_shot = s.last_shot
		if kind == 6:
			show_until = 1.0 + pattern.size() * .9
		if kind == 4 and progress == 1:
			begin_chase(w, actors[0])
	elapsed += dt
	if strike.mark:
		strike.step(w, dt)
		if s.state != "playing":
			return
	if not warning.is_empty():
		update_warning(w, dt)
		if s.state != "playing":
			return
	if kind == 1 and left > 0 and left <= dt:
		w.say("Pollen faded   ·   Return to the gold flowers", GOLD)
	left = maxf(0, left - dt)
	match kind:
		0, 2, 4:
			study(w, r, dt)
		1, 3:
			garden(w, r, gap, dt)
		5, 9:
			relay(w, r)
		6, 7, 8:
			shooting(w, r)
		10, 11, 12, 13:
			defend(w, r, gap, dt)
		14:
			swarm(w, r, gap, dt)
	last_shot = s.last_shot
	last_pos = s.pos


# A red seed lands where the pilot was standing. Its ring fills before impact,
# so running, dashing and waiting for a safe shooting window are all viable.
func incoming(w, r, at):
	if strike.mark or not warning.is_empty() or elapsed < pulse_at:
		return
	var radius = 4.0 + .35 * stage
	var life = 1.7 - .14 * stage
	var seed_node = w.facet(.39, RED, w.field.world)
	seed_node.position = w.level.on_floor(at, 7)
	warning = {
		"at": at, "ring": r.art.ring(w, at, radius, RED), "seed": seed_node, "life": life, "duration": life, "radius": radius
	}
	pulse_at = elapsed + life + 1.15


func update_warning(w, dt):
	warning.life -= dt
	var fraction = clampf(warning.life / warning.duration, 0, 1)
	warning.seed.position = w.level.on_floor(warning.at, .34 + 6.7 * fraction)
	warning.ring.mesh.material.set_shader_parameter("fuse_remaining", fraction)
	if warning.life <= 0:
		w.field._burst(warning.seed.position, RED, 18, .18, 3)
		if w.sim.pos.distance_to(warning.at) < warning.radius:
			w.sim._hurt(19 + 2 * stage, warning.at)
		cancel_warning()


func cancel_warning():
	if not warning.is_empty():
		warning.ring.queue_free()
		warning.seed.queue_free()
		warning = {}


func orb_count():
	return Park.bits(bits) + ((bits >> 3) & 1)


func pad_index():
	return (variant + orb_count()) % 2


func show_pad():
	for i in pads.size():
		pads[i].visible = orb_count() in [2, 3] and i == pad_index()


func track_point(angle):
	# The same track drives the footprints and the animal. Its pace varies
	# at the turns, giving a patient observer time to catch up.
	var pace = angle + .21 * sin(angle * 2)
	var p = Vector2.from_angle(pace) * 12
	match variant % 3:
		1:
			p = Vector2(13 * cos(pace), 7 * sin(pace * 2))
		2:
			p = Vector2.from_angle(pace) * (10 + 3.1 * sin(pace * 3))
	return center + p.rotated((variant % 8) * PI / 4)


func begin_chase(w, animal):
	progress = 1
	pads[0].show()
	var den = sites[0]
	# The clock covers either starting angle. Getting a head start while
	# tracking gives the player more time to make the last turn.
	left = maxf(w.sim.pos.distance_to(den) / (4.9 + stage * .24), animal.at.distance_to(den) / 5.6) + 1.4 - .18 * stage
	w.hint_left = 0


func study(w, r, dt):
	var s = w.sim
	study_tip = ""
	var aimed = -1
	var best = 1.0
	for i in actors.size():
		var a = actors[i]
		var gap = s.pos.distance_to(a.at)
		if kind == 0 and progress == 1:
			if sprung and backup.any(func(e): return e.hp > 0):
				a.at = a.at.move_toward(center, dt * 4)
			elif gap <= 14.0 and gap > 1.65 and s.pos.distance_to(center) < 23:
				a.at = a.at.move_toward(s.pos, dt * 5.2)
			if not sprung and a.at.distance_to(center) < 4.0:
				pads[0].hide()
				release_pack(w)
				w.say("Protect the stray   ·   Clear the ambush", RED)
			elif sprung and a.at.distance_to(sites[0]) < 4.5:
				finish(w, r)
		elif kind == 2:
			var observed = (bits & (1 << i)) != 0
			if not observed:
				a.at = a.start + Vector2.from_angle(elapsed * .61 + i) * 2
			studied[i].visible = observed
			if observed:
				studied[i].position = w.level.on_floor(a.at, .02)
		elif kind == 4:
			var angle = elapsed * .38
			if progress == 0:
				a.at = track_point(angle)
			elif progress == 2:
				a.at = a.at.move_toward(track_point(angle), dt * 6.5)
				if a.at.distance_to(sites[0]) > 9 and s.pos.distance_to(a.at) <= 7:
					begin_chase(w, a)
			else:
				a.at = a.at.move_toward(sites[0], dt * 5.6)
				if a.at.distance_to(sites[0]) < 1 and s.pos.distance_to(sites[0]) <= 3.3:
					finish(w, r)
				elif left <= 0:
					progress = 2
					pads[0].hide()
					w.say("It slipped away   ·   Get close to try again", GOLD)
			for j in objects.size():
				var p = track_point(angle - j * .16 - .17)
				objects[j].show()
				if progress == 1:
					p = a.at.lerp(sites[0], (j + 1) / 9.0)
					objects[j].visible = p.distance_to(sites[0]) >= 1.2
				objects[j].position = w.level.on_floor(p, .19)
				var ahead = sites[0] if progress == 1 else track_point(angle - j * .16)
				objects[j].rotation.y = PI / 2 - p.angle_to_point(ahead)
		a.view.pose(a.at, s.pos, s.time, dt, 0, 0, false)
		if done or (kind in [0, 4] and progress == 1) or bits & (1 << i):
			continue
		if gap > (28 if kind == 2 else 20):
			continue
		var aimed_at = w.level.on_floor(a.at, 1.1)
		if w.field.camera.is_position_behind(aimed_at) or not w.level.line_of_sight(s.pos, a.at):
			continue
		var miss = w.field.reticle.distance_to(w.field._project(aimed_at)) / clampf(470.0 / maxf(1, gap), 28, 100)
		if miss < best:
			if kind == 2:
				var near = 14.0 if Park.bits(bits) == 1 else 8.0
				var far = 12.0 if Park.bits(bits) == 2 else 20.0
				if gap < near or gap > far or s.velocity.length() > .4:
					var cue = "Hold still" if gap >= near and gap <= far else ("Step back" if gap < near else "Move closer")
					study_tip = cue + " and hold right-click"
					continue
			best = miss
			aimed = i
	if aimed >= 0:
		study_tip = ""
	# Short slips cost time, not the entire observation. Switching to a
	# different animal or firing still starts a new observation.
	if aimed < 0 and focus > 0 and w.field._down(MOUSE_BUTTON_RIGHT) and not s.firing:
		lost_focus += dt
		if lost_focus > .20:
			focus = maxf(0, focus - dt * .82)
		return
	lost_focus = 0
	if aimed != lock:
		focus = 0.0
	lock = aimed
	if lock < 0 or not w.field._down(MOUSE_BUTTON_RIGHT) or s.firing:
		focus = 0.0
		return
	focus += dt / (3.0 if kind == 4 else 1.15)
	if focus < 1:
		return
	focus = 0
	bits |= 1 << lock
	w.field._burst(w.level.on_floor(actors[lock].at, 1), GREEN, 12, .15, 1.8)
	if kind == 0:
		progress = 1
		w.hint_left = 0
	elif kind == 4:
		begin_chase(w, actors[lock])
	elif bits == 7:
		finish(w, r)
	else:
		studied[lock].show()


func update_pollen(w):
	# The same cloud marks the source, then follows the pilot until the next delivery.
	var carrying = left > 0
	pollen.scale = Vector3.ONE * (.55 if carrying else 1.0)
	pollen.position = w.level.on_floor(w.sim.pos if carrying else center, (.36 if carrying else 0.0) + .13 * sin(elapsed * 2.4))
	pollen.rotation.y = elapsed * 1.6


func garden(w, r, gap, dt):
	var s = w.sim
	if kind == 1:
		if gap < 2.6:
			carried = false
			if left <= 0:
				w.hint_left = 0
				w.field._burst(w.level.on_floor(s.pos, 1.4), GOLD, 12, .07, 2.3)
			left = POLLEN_TIME
		update_pollen(w)
		if left <= 0:
			return
	else:
		# The lit front is the actual impact. Hiding on the island, staying
		# outside or dashing through the approaching ring are all safe.
		var period = 6.2 - stage * .36
		var phase = fposmod(elapsed, period)
		tide.visible = phase >= period - 3.2
		if not tide.visible:
			surge_passed = false
		else:
			var wave = clampf((period - phase) / 2.25, 0, 1)
			tide.mesh.material.set_shader_parameter("fuse_remaining", wave)
			if not surge_passed and wave < 1.0 and gap >= wave * 16.0:
				surge_passed = true
				if gap < 16 and gap > 3.5:
					s._hurt(18, center)
					if s.state != "playing":
						return
		if bits == 7:
			if gap < 3.5 and s.state == "playing":
				finish(w, r)
			return
	for i in 3:
		if bits & (1 << i) or s.pos.distance_to(sites[i]) > 2.35:
			continue
		bits |= 1 << i
		left = 0
		flower_rings[i].hide()
		objects[i].hide()
		if kind == 1:
			carried = bits != 7 and s.dodging()
			if carried:
				left = POLLEN_TIME
			elif bits != 7:
				strike.lane(w, center, s.pos, stage)
			update_pollen(w)
		r.art.bloom(w, sites[i], GREEN, .9 if kind == 1 else 1.6)
		w.field._burst(w.level.on_floor(sites[i], 1), GOLD, 14, .08 if kind == 1 else .18, 2)
		if bits == 7 and kind == 3:
			w.say("Bring the buds to the green island", GREEN)
		elif bits == 7:
			finish(w, r)


func highlight_gate():
	for i in 4:
		if objects[i].get_child_count():
			objects[i].get_child(1).visible = i == progress


func relay(w, r):
	var target = center if progress >= 4 else sites[progress]
	gate_light.position = w.level.on_floor(target, 4.9 + .28 * sin(elapsed * 4))
	gate_light.rotation.y = elapsed * 2.5
	if kind == 5 and progress == 4:
		if w.sim.pos.distance_to(center) < 3.6:
			finish(w, r)
		elif left <= 0:
			progress = 0
			pads[0].hide()
			highlight_gate()
			w.say("Spark faded   ·   Restart at the spire", GOLD)
		return
	if kind == 5 and progress == 1 and w.sim.pos.distance_to(sites[0]) < 2.55:
		progress = 1
		highlight_gate()
		left = 13.0 - stage * .8
	if left <= 0 and progress > 0:
		progress = 0
		if kind == 9:
			latch.hide()
		highlight_gate()
		w.say("Time ran out   ·   Return to the gold marker", w.GOLD)
	var s = w.sim
	if kind == 9 and latch.visible:
		if s.last_shot > last_shot:
			var delta = latch.position - s.eye_position()
			var ray = s.sight_direction()
			var depth = ray.dot(delta)
			if (
				depth > 0
				and (delta - ray * depth).length() < 1.32
				and depth < s.eye_position().distance_to(w.field.pistol_target) + 1.25
			):
				w.field.pistol_target = latch.position
				w.field._burst(latch.position, GREEN, 14, .18, 2.4)
				latch.hide()
				left = maxf(left, 8.5 - .3 * stage)
				w.say("Gate open   ·   Dash through the last two", GREEN)
		return
	if kind == 9 and s.dash_time <= 0:
		return
	var spot = sites[progress]
	if Geometry2D.get_closest_point_to_segment(spot, last_pos, s.pos).distance_to(spot) > 2.55:
		return
	if progress == 0:
		left = 14.75 - .35 * stage if kind == 9 else 13.0 - stage * .8
		w.hint_left = 0
	w.field._burst(w.level.on_floor(spot, 1.2), GOLD, 16, .12, 2)
	progress += 1
	if kind == 9:
		s.dash_ready = 0.0
	elif progress > 1 and s.dodging():
		left += .75
	highlight_gate()
	if kind == 9 and progress == 2:
		latch.show()
		w.say("Shoot the red lock on gate 3", RED)
	if progress == 4 and kind == 5:
		pads[0].show()
		left = 5.0 - .3 * stage
		w.say("Bring the spark back to the green center", GREEN)
	elif progress == 4:
		finish(w, r)


# Use the same hit ray and occlusion as the pistol. Held fire still works
# across targets, while a single switch needs a fresh trigger press.
func contact(w) -> int:
	var s = w.sim
	if s.last_shot <= last_shot:
		return -1
	var hit = aim_index(w, true)
	if hit >= 0:
		w.field.pistol_target = objects[hit].position
		if kind in [6, 8]:
			if hit == last_switch:
				return -1
			last_switch = hit
		w.field._burst(objects[hit].position, GOLD, 13, .13, 2.5)
	return hit


func aim_index(w, shot: bool):
	var s = w.sim
	var origin = s.eye_position()
	var ray = s.sight_direction()
	var best = minf(origin.distance_to(w.field.pistol_target) + 1.15, 40.0) if shot else 40.0
	var hit = -1
	for i in objects.size():
		var obj = objects[i]
		if not obj.visible:
			continue
		var delta = obj.position - origin
		var depth = delta.dot(ray)
		if depth <= 0 or depth > best or (delta - ray * depth).length() > 1.2:
			continue
		best = depth
		hit = i
	return hit


func shooting(w, r):
	if not w.field._down(w.field.KEY_MOUSE_FIRE):
		last_switch = -1
	if kind == 8:
		if round_index and strike.mark:
			for rim in preview:
				rim.hide()
			return
		if round_index:
			for i in 4:
				marked_lights[i].visible = (light_goal & (1 << i)) != 0
		var hover = aim_index(w, false)
		for i in 4:
			preview[i].visible = hover >= 0 and i != (hover + 2) % 4
	elif kind == 6:
		# Let the player break off to fight. Stray shots cannot enter the
		# pattern during combat and the current round replays for free.
		interrupted = w.sim.enemies.any(
			func(e): return e.awake and e.pos.distance_to(w.sim.pos) < 16 and w.level.line_of_sight(e.pos, w.sim.pos)
		)
		close_enough = w.sim.pos.distance_to(center) < 22
		var watching = close_enough
		for stone in objects:
			if (
				w.field.camera.is_position_behind(stone.position)
				or not Rect2(14, 12, 612, 305).has_point(w.field._project(stone.position))
			):
				watching = false
				break
		# Keep the opening flash until the pilot is actually looking. If
		# interrupted during playback, replay it with the same answer.
		if interrupted or (not watching and (not ready_to_watch or elapsed < show_until)):
			if interrupted:
				progress = 0
				echo_until = 0
			ready_to_watch = false
			show_until = elapsed + .82 + pattern.size() * .9
			for light in lights:
				light.hide()
			return
		ready_to_watch = true
		if echo_until > 0 and elapsed >= echo_until:
			progress = 0
			echo_until = 0
			show_until = elapsed + 1.5 + pattern.size() * .9
			w.say("Echo faded   ·   Watch the same pattern again", GOLD)
		if elapsed < show_until:
			var t = elapsed - show_until + pattern.size() * .9
			var next = pattern[floori(t / .9)] if t >= 0 and t < pattern.size() * .9 and fposmod(t, .9) < .58 else -1
			for i in 3:
				lights[i].visible = i == next
			return
		for i in 3:
			lights[i].visible = i == flash and left > 0
	elif kind in [7, 13]:
		if kind == 7 and orb_count() >= 2 and stage > 0:
			var pad = sites[pad_index()]
			if w.sim.pos.distance_to(pad) < 4.2:
				incoming(w, r, pad)
		for i in objects.size():
			var angle = elapsed * (.73 + stage * .15 + i * .05) + TAU * i / objects.size()
			var p = center + Vector2(cos(angle) * 9.4, sin(angle) * 5.2)
			objects[i].position = w.level.on_floor(p, 5.6 + sin(angle * 2.1) * (1.72 + stage * .32))
	var index = contact(w)
	if index < 0:
		return
	match kind:
		6:
			var expected = pattern[progress] if round_index == 0 else pattern[-1 - progress]
			if expected == index:
				if round_index == 1 and progress == 0:
					echo_until = elapsed + 1.0 + (pattern.size() - 1) * (1.35 - stage * .1)
				flash = index
				left = .35
				progress += 1
				if progress == pattern.size():
					if round_index == 1:
						finish(w, r)
					else:
						round_index = 1
						progress = 0
						show_until = elapsed + 2.5 + pattern.size() * .9
						w.say("Watch again   ·   Shoot in reverse", GOLD)
			else:
				echo_until = 0
				incoming(w, r, w.sim.pos)
				w.say("Dodge the red ring   ·   Watch again", w.GOLD)
				progress = 0
				show_until = elapsed + 2.0 + pattern.size() * .9
		8:
			bits ^= (1 << index) | (1 << posmod(index - 1, 4)) | (1 << posmod(index + 1, 4))
			for i in 4:
				lights[i].visible = (bits & (1 << i)) != 0
			if round_index == 0 and bits == 15:
				round_index = 1
				strike.lane(w, center, w.sim.pos, stage)
			elif round_index == 1 and bits == light_goal:
				finish(w, r)
			elif round_index == 1:
				incoming(w, r, w.sim.pos)
		7, 13:
			if kind == 7 and orb_count() >= 2 and w.sim.pos.distance_to(sites[pad_index()]) > 4.2:
				w.say("Shielded   ·   Shoot from the glowing gold ring", GOLD)
				return
			objects[index].hide()
			bits |= 1 << index
			if kind == 7:
				show_pad()
				if bits == 15:
					finish(w, r)
				elif orb_count() >= 2:
					w.say("Fire from the next gold ring", GOLD)
					if stage == 0:
						incoming(w, r, w.sim.pos)
			else:
				group[index].channeling = false
				group[index].awake = true
				if bits == 3 and group.all(func(e): return e.hp > 0) and left > 0:
					for flier in group:
						flier.stagger = 1.95 - stage * .18
						w.field._burst(w.level.on_floor(flier.pos, w.sim.aim_height(flier)), BLUE, 16, .12, 3.2)
					cancel_warning()
					w.say("Both crystals shattered   ·   Fliers stunned", BLUE)
				elif bits != 3:
					# The first crystal throws a line of shards. You can
					# dodge it while lining up the other crystal for a stun.
					cancel_warning()
					strike.lane(w, group[index].pos, w.sim.pos, stage)
					left = 2.55 - .18 * stage
					w.hint_left = 0


func defend(w, r, gap, dt):
	var alive = group.filter(func(e): return e.hp > 0)
	if not sprung and ((kind == 12 and alive.size() <= 2) or (kind == 10 and charge >= 3)):
		release_pack(w)
		if kind == 12:
			strike.lane(w, backup[0].pos, w.sim.pos, stage)
		w.say("Flankers incoming   ·   Check behind you", RED)
	if sprung:
		alive += backup.filter(func(e): return e.hp > 0)
	if gap < 19:
		for e in alive:
			e.awake = true
	if kind == 10:
		var clear = alive.all(func(e): return center.distance_to(e.pos) > 6.5)
		if clear and gap < 6.5:
			var previous = charge
			charge += dt if not sprung or alive.is_empty() else 0.0
			for threshold in [1.0, 4.75]:
				if previous < threshold and charge >= threshold:
					strike.lane(w, center, w.sim.pos, stage)
		for i in 7:
			lights[i].visible = charge >= i + 1
		if charge >= 7:
			finish(w, r)
		return
	if alive.is_empty():
		finish(w, r)
		return
	if kind == 11:
		var bull = alive.front()
		if bull.shield <= 0 and not bits and not sprung and bull.charge_state == "" and bull.windup <= 0:
			sprung = true
			strike.wave(w, bull.pos, stage)
			# Don't ask for two dashes in the same cooldown.
			bull.charge_ready = maxf(bull.charge_ready, strike.delay + w.sim.pos.distance_to(bull.pos) / strike.speed)
		if bull.charge_state != "run":
			return
		for i in 2:
			if bits & (1 << i) or bull.pos.distance_to(sites[i]) > 3.3:
				continue
			objects[i].hide()
			bits |= 1 << i
			w.sim._end_charge(bull)
			bull.stagger = 3.0
			bull.shield = 0.0
			w.field._burst(w.level.on_floor(sites[i], 1.8), GOLD, 24, .24, 5.3)
			if bits == 3:
				bull.hp = 0.0
				w.sim._kill(bull)
				finish(w, r)
			else:
				w.say("Armor broken   ·   Finish it or bait one more charge", w.GOLD)
			break
	elif kind == 13 and bits != 3:
		if gap < 20 and elapsed > 2.0 and left <= 0:
			incoming(w, r, w.sim.pos)
		shooting(w, r)


func swarm(w, r, gap, dt):
	close_enough = gap <= 19 or close_enough
	if not close_enough:
		return
	for i in 3:
		sites[i] += dt
		if sites[i] < 0:
			continue
		var t = sites[i] / (5.6 - .6 * stage - (.8 if i == 1 else 0.0))
		var angle = variant % 4 + i * TAU / 3 + t * (-1.5 if i == 1 else 1.4)
		var at = center + Vector2.from_angle(angle) * (1 - t) * 16
		objects[i].visible = true
		objects[i].rotation.y = atan2(w.sim.pos.x - at.x, w.sim.pos.y - at.y)
		objects[i].rotation.z = elapsed * 1.8
		objects[i].position = w.level.on_floor(at, 3.5 + (1 - t) * 3.0 + sin(angle * 4) * .65)
		if t >= 1.0:
			w.field._burst(objects[i].position, GREEN if i == green_spore else RED, 14, .27, 3.1)
			objects[i].hide()
			sites[i] = -.85
			if i == green_spore:
				set_green(-1)
				faults = maxi(0, faults - 1)
				w.sim.hp = minf(w.sim.max_hp, w.sim.hp + 8)
				continue
			faults += 1
			incoming(w, r, w.sim.pos)
			if faults >= 3:
				progress = 0
				for bud in sprouting:
					bud.hide()
				faults = 0
				w.say("Tree struck   ·   Defense restarted", w.RED)
	var index = contact(w)
	if index < 0:
		return
	objects[index].hide()
	sites[index] = -1.75
	if index == green_spore:
		set_green(-1)
		incoming(w, r, w.sim.pos)
		w.say("Let green spores through to heal", GREEN)
		return
	progress += 1
	sprouting[progress - 1].show()
	r.grow(sprouting[progress - 1], 0)
	if progress in [2, 5]:
		if green_spore < 0:
			set_green(index)
		if warning.is_empty():
			strike.wave(w, center, stage)
	if progress == 8:
		finish(w, r)


func set_green(index):
	green_spore = index
	for i in 3:
		var color = GREEN if index == i else RED
		objects[i].mesh.material.albedo_color = color
		objects[i].mesh.material.emission = color
		crowns[i][0].visible = index != i
		crowns[i][1].visible = index == i
