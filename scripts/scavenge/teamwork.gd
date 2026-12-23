extends RefCounted
## Short windows earned by normal play. This state belongs to one sector.
const EFFECTS := {
	"alkali":"Fire burst", "alkaline":"Shell guard", "noble":"Stun pack", "transition":"Twin arcs",
	"halogen":"Heal 12 HP", "carbon":"Finisher", "metalloid":"Lead ready", "radioactive":"Time bomb",
}
var dodge_paid := false
var charged_until := 0.0
var tagged := {}
var marked_until := 0.0
var ready_at := 0.0
var guard_until := 0.0
var bomb := {}
var fuse := 0.0


func evade(sim) -> void:
	# Grace frames, a revive, and a dash into empty space don't count.
	if dodge_paid or sim.dash_time <= 0.0:
		return
	dodge_paid = true
	sim.pistol_heat = 0.0
	sim.overheated = false
	charged_until = sim.time + 3.0
	sim.events.append({"type":"counter_ready"})


func mark(sim, enemy: Dictionary) -> void:
	if sim.time < ready_at or enemy.hp <= 0.0 or enemy.get("channeling", false):
		return
	if active(sim):
		return
	tagged = enemy
	marked_until = sim.time + 3.6


func active(sim) -> bool:
	return sim.time < marked_until and not tagged.is_empty() and tagged.hp > 0.0 and not tagged.get("channeling", false)


func tick(sim) -> void:
	if not bomb.is_empty() and (sim.time >= fuse or bomb.hp <= 0.0):
		sim.bond.detonations.append([bomb.pos, 5.4, 48.0, sim.Strike.SUPPORT])
		bomb = {}


func follow_up(sim, enemy: Dictionary, at: Vector3) -> void:
	# The shot that defeats a marked enemy still earns its effect.
	if sim.time >= marked_until or tagged.is_empty() or enemy.id != tagged.id or sim.support.is_empty():
		return
	tagged = {}
	ready_at = sim.time + 8.0
	var family: String = sim.support.type
	sim.dynamics._count("links")
	sim.events.append({"type":"link", "effect":EFFECTS[family], "at":at})
	match family:
		"alkali":
			sim.bond.detonations.append([enemy.pos, 3.6, 32.0, sim.Strike.SUPPORT])
		"alkaline":
			guard_until = sim.time + 5.0
		"noble", "transition":
			var hits := 0
			for other in sim.enemies.duplicate():
				if other.get("dormant", false) or not sim.level.line_of_sight(other.pos, enemy.pos):
					continue
				if family == "noble" and not other.poise and other.pos.distance_to(enemy.pos) < 5.5:
					other.stagger = 1.9
					other.windup = 0.0
					sim.events.append({"type":"arc","from":at,"to":sim.level.on_floor(other.pos,sim.aim_height(other)),"id":other.id})
				elif family == "transition" and other.id != enemy.id and other.pos.distance_to(enemy.pos) < 8.0:
					sim.bond.extra_hit(sim, other, 36.0, sim.Strike.SUPPORT, at)
					hits += 1
					if hits == 2:
						break
		"halogen":
			sim.hp = minf(sim.max_hp, sim.hp + 12.0)
		"carbon":
			var damage := 70.0 if enemy.hp <= enemy.max_hp * 0.5 else 28.0
			sim.bond.extra_hit(sim, enemy, damage, sim.Strike.SUPPORT, at + Vector3.UP)
		"metalloid":
			sim.attack_cooldown = 0.0
		"radioactive":
			bomb = enemy
			fuse = sim.time + 1.35
