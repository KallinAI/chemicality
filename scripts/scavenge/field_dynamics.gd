extends RefCounted
## Rules layered over the region. Every area strike is telegraphed in world space.
const BOSSES := {"Brood Matron":"crawler", "Faultbreaker":"titan", "Stormcaller":"shardwing", "The Conductor":"titan"}
const TINTS := {"Mortar":"ff9960", "Warden":"64d4ff", "Mender":"7fffc4", "Spark":"f085cb",
	"Brood Matron":"b3ff66", "Faultbreaker":"ffac55", "Stormcaller":"70cfff", "The Conductor":"ff698e"}
var teamwork := preload("res://scripts/scavenge/teamwork.gd").new()
var tier: int
var sector: int
var danger: bool
var boss: String
var leader := {}
var phase := 0
const BossCounter = preload("res://scripts/scavenge/boss_counter.gd")
var counter: BossCounter
var breaks := 0
var boss_at := -1.0
var boss_seconds := 0.0
var special_at := 0.0
var pulse_at := 7.0
var remaining := 0.0
var hazards := []
var tally := {}
var _serial := 0
var _last_lure := -1
var _stampede := 0
var _clock_warned := false
var knocked_out := []
var visited := {}
var _active := false
var _drop_time := -INF


func _init(spec: Dictionary, cfg: Dictionary) -> void:
	tier = spec.tier
	sector = spec.sector
	boss = spec.boss
	danger = spec.danger
	if cfg.mission_layout != "listening_yard" and not (tier == 0 and sector == 0):
		cfg.map_size = 53 if sector in [0, 4] else (57 if danger or sector == 3 else 55)
		cfg.rooms = 14 if not danger else 16
		cfg.enemy_limit = 80
		cfg.reinforce_every = 26 if danger else 38
		cfg.medkits = 5 if not danger else 3
		cfg.room_packs = [["crawler","skitter"], ["crawler","crawler","skitter"], ["brute","skitter"], ["skitter","skitter","skitter"]]
		if danger or tier >= 4:
			cfg.room_packs.append(["brute","crawler","skitter"])
	if sector == 3 and cfg.mission_layout != "":
		cfg.crossing = cfg.mission_layout
		cfg.map_size = preload("res://scripts/scavenge/crossing_ground.gd").SPAN
		cfg.reinforce_every = 9999
	if boss != "":
		cfg.guardian = BOSSES[boss]
	if tier == 6:
		remaining = (31.0 if danger else 42.0) if sector == 2 else 33.0


func configure(enemy: Dictionary) -> void:
	# Keep a mix of recognizable threats in each room.
	if (tier == 0 and sector in [0, 4]) or enemy.kind == "titan":
		return
	if int(enemy.id) % (3 if danger else 4) != 0:
		return
	match enemy.kind:
		"crawler":
			enemy.role = "Mortar" if int(enemy.id) % 5 < 3 else "Mender"
			if enemy.role == "Mortar":
				enemy.spit = {}
		"skitter": enemy.role = "Spark"
		"brute": enemy.role = "Warden"
		"shardwing": enemy.role = "Mender"
	enemy.special = 0.8
	enemy.hp *= 1.25
	enemy.max_hp = enemy.hp


func crown(enemy: Dictionary) -> void:
	if boss == "":
		return
	leader = enemy
	leader.role = boss
	leader.mission_reserve = true
	leader.dormant = true
	leader.poise = true
	leader.hp = [0, 900, 0, 1150, 0, 1050, 0, 1400][tier]
	leader.max_hp = leader.hp
	if boss == "The Conductor":
		leader.charge = leader.charge.merged({"every":5.2, "damage":19.0}, true)
	if boss == "Faultbreaker":
		leader.charge = leader.charge.merged({"every":2.5,"crash_stun":2.6,"range":[2.3,20.0]}, true)


func mark(sim, at: Vector2, reach: float, delay: float, power: float, kind: String) -> void:
	if not sim.level.is_open(sim.level.cell_at(at)):
		return
	_serial += 1
	hazards.append({"id":_serial,"at":at,"radius":reach,"time":delay,"left":delay,"power":power,"kind":kind})
	sim.events.append({"type":"warning_area", "area":hazards.back()})


func _advance_areas(sim, dt: float) -> void:
	for i in range(hazards.size()-1, -1, -1):
		var area: Dictionary = hazards[i]
		area.left -= dt
		if area.left > 0.0:
			continue
		hazards.remove_at(i)
		sim.events.append({"type":"impact_area", "area":area})
		if sim.pos.distance_to(area.at) < area.radius and sim.level.line_of_sight(area.at, sim.pos):
			if area.kind == "slip" and not sim.dodging():
				var push := Vector2.from_angle(float(area.id) * 2.4)
				for n in 6:
					sim.pos = sim._slide(sim.pos, push * 0.36, sim.cfg.player.radius)
			sim._hurt(area.power, area.at)
			if sim.state != "playing":
				return


func _wave(sim, pack: Array, where: Vector2) -> void:
	sim.send_field_wave(pack, where, -2, _stampede)
	_stampede += 1


func _specialists(sim, dt: float) -> void:
	for e in sim.enemies:
		if not e.has("special") or not e.awake or e.guardian or e.stagger > 0.0:
			continue
		e.special -= dt
		if e.special > 0.0:
			continue
		e.special = 0.4
		match e.role:
			"Mortar":
				if e.pos.distance_to(sim.pos) < 18.0:
					mark(sim, sim.pos + sim.velocity.limit_length(2.0) * 0.4, 2.15, 1.55, 10.0, "shell")
					e.special = 4.8
			"Warden", "Mender":
				for ally in sim.enemies:
					if not ally.awake or ally == e or ally.guardian or ally.pos.distance_to(e.pos) > 6.5 or not sim.level.line_of_sight(ally.pos, e.pos):
						continue
					if e.role == "Mender":
						if ally.hp >= ally.max_hp:
							continue
						ally.hp = minf(ally.max_hp, ally.hp + 24.0)
					else:
						if ally.shield > 0:
							continue
						ally.max_shield = maxf(ally.max_shield, 22.0)
						ally.shield = 22.0
					sim.events.append({"type":"arc", "from":sim.level.on_floor(e.pos, sim.aim_height(e)), "to":sim.level.on_floor(ally.pos, sim.aim_height(ally)), "id":ally.id})
					e.special = 3.6
					break


func limit_hit(amount: float) -> float:
	if counter != null:
		return 0.0
	if phase == 1 or phase == 2:
		# A critical hit can start a new pattern, but cannot skip it.
		var boundary: float = leader.max_hp * (0.66 if phase == 1 else 0.33)
		return minf(amount, maxf(0.0, leader.hp-boundary))
	return amount


func _advance_boss(sim, dt: float) -> void:
	if leader.is_empty() or leader.hp <= 0.0 or sim.fieldwork.active():
		return
	leader.awake = true
	if counter != null:
		counter.tick(sim,dt)
		if counter.done and sim.state == "playing":
			counter.release(sim)
			counter = null
			breaks += 1
			special_at = sim.time+3.0
		return
	if not _active:
		boss_at = sim.time
		leader.dormant = false
		leader.mission_reserve = false
		# The crew sends one final medical pulse as the arena opens.
		sim.hp = minf(sim.max_hp, sim.hp + (45.0 if tier == 7 else 20.0))
		_active = true
		special_at = sim.time + 1.5
	var next := 1 + int(leader.hp <= 0.66 * leader.max_hp+0.0001) + int(leader.hp <= 0.33 * leader.max_hp+0.0001)
	if next != phase:
		phase = next
		leader.speed += 0.22
		sim.events.append({"type":"boss_phase", "text":"%s  /  phase %d" % [boss, phase]})
		match boss:
			"Brood Matron": _wave(sim, ["skitter","skitter","crawler"], leader.pos)
			"Faultbreaker":
				leader.charge_ready = 0.0
				leader.speed += 0.32
			"Stormcaller": _wave(sim, ["shardwing","skitter"], leader.pos)
			"The Conductor":
				_wave(sim, ["crawler","skitter"] if phase < 3 else ["shardwing","skitter"], leader.pos)
				leader.shield = 60.0
				leader.max_shield = 60.0
		if phase>1:
			counter = BossCounter.new(boss, phase)
			counter.begin(sim,phase)
			return
	if sim.time < special_at or leader.stagger > 0.0:
		return
	special_at = sim.time + 5.6 - 0.7 * phase
	match boss:
		"Brood Matron":
			# Direct fire can interrupt the next clutch by killing the brood.
			var brood := 0
			for e in sim.enemies:
				if e.awake and e.kind == "skitter":
					brood += 1
			if brood > 0:
				leader.hp = minf(leader.max_hp, leader.hp + 36.0 * mini(3, brood))
			else:
				_wave(sim, ["skitter","skitter"], leader.pos)
		"Faultbreaker":
			mark(sim, leader.pos, 4.6, 1.35, 16.0, "fault")
			leader.charge_ready = 0.0
		"Stormcaller", "The Conductor":
			var side: Vector2 = sim.forward().orthogonal()
			for i in range(-phase, phase + 1):
				mark(sim, sim.pos + side * 3.0 * i, 1.85, 1.5 + absf(i) * 0.24, 13.0, "bolt")
			if boss == "The Conductor" and phase >= 2:
				mark(sim, sim.pos + sim.forward() * 3.5, 2.4, 2.15, 14.0, "fault")


func lure(sim, at: Vector2) -> void:
	_count("lures")
	sim.events.append({"type":"resonate", "at":at})
	for e in sim.enemies.duplicate():
		var distance: float = e.pos.distance_to(at)
		if e.get("dormant", false) or distance > 17.0 or not sim.level.line_of_sight(e.pos, at):
			continue
		if e.kind == "titan" and distance > 0.5:
			e.awake = true
			e.charge_state = "aim"
			e.charge_time = 0.85
			e.charge_dir = e.pos.direction_to(at)
			e.charge_left = distance + 1.0
			e.lure = at
			e.stagger = 0.0
			e.windup = 0.0
			e.slamming = false
		elif not e.guardian:
			e.awake = true
			e.pos = sim._slide(e.pos, e.pos.direction_to(at) * minf(distance, 1.4), e.radius)
			e.stagger = 1.25


func trample(sim, titan: Dictionary) -> void:
	for other in sim.enemies:
		if other == titan or other.guardian or other.get("trampled", -1) == titan.id or other.pos.distance_to(titan.pos) > 1.9:
			continue
		other.trampled = titan.id
		sim._damage(other, 85.0, false)
		if other.hp <= 0.0:
			knocked_out.append(other)
		other.stagger = 2.0


func _count(key: String) -> void:
	tally[key] = int(tally.get(key, 0)) + 1


func clear_trampled(sim) -> void:
	# Called after the enemy loop. Removing a victim mid-loop would skip a turn.
	for victim in knocked_out:
		if victim in sim.enemies:
			sim._kill(victim)
	knocked_out.clear()


func advance(sim, dt: float) -> void:
	if sector == 4:
		visited[sim.level.cell_at(sim.pos)] = true
	_advance_areas(sim, dt)
	if sim.state != "playing":
		return
	_specialists(sim, dt)
	_advance_boss(sim,dt)
	var field = sim.fieldwork
	if field.active() and field.steps[field.index].get("chime", false) and not field.steps[field.index].get("choice", false) and _last_lure != field.index:
		_last_lure = field.index
		var site: Vector2 = field.sites[field.index]
		for heading in 12:
			var spot := site + Vector2.from_angle(heading * TAU / 12.0) * 4.5
			if sim.level.footprint_open(spot, 0.85) and sim.level.line_of_sight(spot, site) and spot.distance_to(sim.pos) > 4.0:
				var bull: Dictionary = sim._spawn("titan", spot, false)
				bull.hp *= 0.7
				bull.max_hp = bull.hp
				break
	if tier == 6:
		remaining -= dt
		if remaining <= 10.0 and not _clock_warned:
			_clock_warned = true
			sim.events.append({"type":"field_tip","text":"Storm closing  /  Reach the next objective"})
		if remaining < 0.0:
			sim._hurt(2.0 * dt, sim.pos, true)
	if sim.returning == null and not _active and not field.in_passage() and sim.time >= pulse_at and (tier >= 4 or (danger and tier == 2)):
		var mode := tier
		if tier == 7:
			mode = 4 + (field.index + sector) % 3
		if mode == 5:
			if sim.enemies.filter(func(e): return e.awake).size() >= 5:
				pulse_at = sim.time + 4.0
			else:
				_wave(sim, ["skitter","skitter","crawler"] if danger else ["skitter","skitter"], sim.pos)
				sim.events.append({"type":"field_tip","text":"Stampede  /  Flanks closing in"})
				pulse_at = sim.time + (16.0 if danger else 23.0)
		else:
			var speed: Vector2 = sim.velocity.limit_length(3.2)
			var at: Vector2 = sim.pos + speed * 0.5
			mark(sim, at, 2.6, 1.85, 7.0 if mode == 4 else 10.0, "slip" if mode == 4 else "rock")
			pulse_at = sim.time + (5.5 if danger or remaining < 0.0 else 9.5)
	for event in sim.events.duplicate():
		match event.type:
			"hit":
				if event.crit: _count("crits")
			"courier_drop":
				_drop_time = sim.time
				if tier == 1:
					_wave(sim, ["skitter","crawler","skitter"], field.station())
			"station_done":
				var step: Dictionary = field.steps[event.step]
				if step.action == "intercept" and sim.time - _drop_time <= 5.0:
					_count("carriers")
				if step.action == "boost" and remaining > 0.0: _count("gates")
				if tier == 6:
					remaining = maxf(4.0, remaining) + 11.0
					_clock_warned = false
				if tier == 2:
					for e in sim.enemies:
						e.speed = minf(7.0, e.speed * 1.12)
					if field.active():
						_wave(sim, ["crawler","skitter"] if field.index < 2 else ["brute","skitter","skitter"], sim.pos)
