#!/usr/bin/env python3
"""One-time migration (v3 -> v4): turn each v3 machine into a placeholder creature file
data/creatures/<id>.json in the composable format (see docs/CREATURES.md), and convert cards and
conditions to the same modifier vocabulary. Placeholders reproduce the v3 behavior; the designer
replaces them. It overwrites only creature files still marked "placeholder": true.

Already applied (2026-11-28). It reads the v3 data/machines.json, which no longer exists in that
form, so running it again just stops."""
import hashlib, json, os, sys

ROOT = os.path.dirname(os.path.dirname(os.path.dirname(os.path.abspath(__file__))))
D = lambda *p: os.path.join(ROOT, "data", *p)
mach = json.load(open(D("machines.json")))
upg = json.load(open(D("upgrades.json")))
if "classes" not in mach:
    sys.exit("Already migrated: data/machines.json has no v3 classes/models. Nothing to do.")
classes, models = mach["classes"], mach["models"]

BODIES = {"alkali": ["orb", "beetle"], "alkaline": ["jelly", "bird"], "transition": ["crawler", "beetle"],
          "metalloid": ["crystal", "bird"], "carbon": ["crystal", "serpent"], "halogen": ["blob", "serpent"],
          "noble": ["jelly", "orb"], "radioactive": ["blob", "crawler"]}

def look_for(mid, cls):
    h = hashlib.sha256(mid.encode()).digest()
    pick = lambda i, opts: opts[h[i] % len(opts)]
    rarity = models[mid]["rarity"]
    return {"body": pick(0, BODIES[cls]), "size": round(0.85 + (h[1] % 8) * 0.04 + (0.1 if rarity == "rare" else 0), 2),
            "eyes": 1 + h[2] % 3, "legs": pick(3, [0, 2, 4, 6]), "spikes": h[4] % 6, "tail": h[5] % 2 == 0,
            "horns": h[6] % 3, "pattern": pick(7, ["none", "spots", "stripes", "rings"]),
            "hue": round(((h[8] % 17) - 8) / 100.0, 2), "glow": rarity != "common"}

def attack_for(m, behavior):
    eff = []
    a = {}
    if behavior == "burst":
        a = {"delivery": "bolt", "speed": m["proj_speed"]}
        eff.append({"type": "splash", "radius": m["splash"], "mult": m["splash_falloff"]})
        if "brittle" in m: eff.append({"type": "mark", "amount": m["brittle"], "time": m["brittle_time"]})
        if "chain_explode" in m: eff.append({"type": "burst_on_kill", "mult": m["chain_explode"], "radius": m["chain_radius"]})
    elif behavior == "chain":
        a = {"delivery": "chain", "jumps": m["chains"], "jump_range": m["chain_range"], "falloff": m["falloff"]}
        if "slow" in m: eff.append({"type": "slow", "amount": m["slow"], "time": m["slow_time"], "primary_only": True})
        if "kill_charge" in m: eff.append({"type": "charge_on_kill", "amount": m["kill_charge"]})
    elif behavior == "corrode":
        a = {"delivery": "bolt", "speed": m["proj_speed"]}
        eff.append({"type": "dot", "dps": m["dot"], "time": m["dot_time"], "stacks": m.get("dot_stacks", 1), "kind": "acid"})
        eff.append({"type": "shred", "armor": m["shred"]})
        if "acid_splash" in m: eff.append({"type": "splash", "radius": m["acid_splash"], "mult": 0.0})
        if "puddle_dps" in m: eff.append({"type": "field", "dps": m["puddle_dps"], "time": m["puddle_time"], "radius": m["puddle_radius"], "kind": "acid"})
    elif behavior == "beam":
        a = {"delivery": "beam", "ramp_rate": m["ramp_rate"], "ramp_max": m["ramp_max"], "keep_ramp": 0, "targets": m.get("beams", 1)}
        if "sear" in m: eff.append({"type": "splash", "radius": m["sear_radius"], "mult": m["sear"], "full_ramp_only": True, "carry_effects": False})
    elif behavior == "flare":
        a = {"delivery": "pulse"}
        eff.append({"type": "slow", "amount": m["slow"], "time": m["slow_time"]})
        if "armor_strip" in m: eff.append({"type": "shred", "armor": m["armor_strip"]})
        if "stun_every" in m: eff.append({"type": "stun", "time": m["stun_time"], "every": m["stun_every"]})
    elif behavior == "signal":
        a = {"delivery": "bolt", "speed": m["proj_speed"]}
        eff.append({"type": "mark", "amount": m["mark"], "time": m["mark_time"]})
    elif behavior == "pierce":
        a = {"delivery": "line", "speed": m["proj_speed"], "pierce": m["pierce"], "targets": m["shards"], "spread": m.get("spread", 10)}
    elif behavior == "decay":
        a = {"delivery": "lob", "speed": m["proj_speed"]}
        eff.append({"type": "splash", "radius": m["field_radius"], "mult": 1.0, "carry_effects": False})
        eff.append({"type": "field", "dps": m["field_dps"], "time": m["field_time"], "radius": m["field_radius"], "kind": "rad"})
        eff.append({"type": "fallout", "damage": m["fallout"], "radius": 26, "field_dps": 0})
    a.setdefault("targets", 1)
    a["targeting"] = "first"
    a["effects"] = eff
    return a

def active_for(cls, m):
    a = classes[cls]["active"]
    base = {"name": a["name"], "desc": a["desc"], "cost": a["cost"], "cooldown": a["cooldown"]}
    i = a["id"]
    if i == "detonate": base.update({"target": "cluster", "radius": a["radius"], "effects": [{"type": "damage", "mult": a["mult"]}]})
    elif i == "overcharge": base.update({"target": "self", "duration": a["duration"], "effects": [{"type": "buff", "rate": 1.0, "jumps": 3}]})
    elif i == "acid_cloud": base.update({"target": "all_in_range", "effects": [{"type": "dot", "dps": a["dot"], "time": a["dot_time"], "kind": "acid"}, {"type": "shred", "armor": a["shred"]}]})
    elif i == "supernova": base.update({"target": "self", "duration": a["duration"], "effects": [{"type": "buff", "ramp_full": True, "range": a["range_mult"] - 1.0}]})
    elif i == "flashbang": base.update({"target": "all_in_range", "effects": [{"type": "stun", "time": a["stun"]}]})
    elif i == "uplink": base.update({"target": "self", "duration": a["duration"], "effects": [{"type": "buff", "aura": 1.0, "aura_global": True}]})
    elif i == "shard_storm": base.update({"target": "self", "effects": [{"type": "shards", "count": a["shards"], "mult": a["mult"], "pierce": m.get("pierce", 3) + 2}]})
    elif i == "meltdown": base.update({"target": "self", "effects": [{"type": "field", "dps": round(m["field_dps"] * a["mult"], 1), "time": a["duration"], "radius": 0, "kind": "rad"}]})
    return base

def eff_of(att, t):
    return next((e for e in att["effects"] if e["type"] == t), None)

def conv_tier(old, m, att, passives):
    """v3 class upgrade mods -> v4 per-creature mods (flat units) / added effects."""
    mods, add, addp = {}, [], []
    def has(t): return eff_of(att, t) is not None
    for k, v in old.items():
        if k == "dmg_mult": mods["damage"] = v
        elif k == "rate_mult": mods["rate"] = v
        elif k == "range_mult": mods["range"] = v
        elif k == "crit_add": mods["crit"] = v
        elif k == "splash_mult": mods["splash.radius"] = round(eff_of(att, "splash")["radius"] * v)
        elif k == "blast_slow": add.append({"type": "slow", "amount": v, "time": 1.5})
        elif k == "blast_field":
            sp = eff_of(att, "splash")
            add.append({"type": "field", "dps": round(m["damage"] * v, 1), "time": 3, "radius": round(sp["radius"] * 0.7), "kind": "fire"})
        elif k == "extra_shots": mods["targets"] = v
        elif k == "cluster_every": add.append({"type": "cluster", "count": 4, "mult": 0.5, "radius": round(eff_of(att, "splash")["radius"] * 0.6), "every": v})
        elif k == "chains_add": mods["attack.jumps"] = v
        elif k == "arc_stun": add.append({"type": "stun", "time": v})
        elif k == "storm_every": add.append({"type": "nova", "mult": 0.7, "radius": 0, "every": v})
        elif k == "chain_range_mult": mods["attack.jump_range"] = round(att["jump_range"] * v)
        elif k == "arc_shred": add.append({"type": "shred", "armor": v})
        elif k == "no_falloff": mods["attack.falloff"] = round(1.0 - att["falloff"], 2)
        elif k == "dot_mult": mods["dot.dps"] = round(eff_of(att, "dot")["dps"] * v, 1)
        elif k == "dot_time_add": mods["dot.time"] = v
        elif k == "dot_stacks_add": mods["dot.stacks"] = v
        elif k == "execute": add.append({"type": "execute", "threshold": v})
        elif k == "acid_splash_add":
            if has("splash"): mods["splash.radius"] = v
            else: add.append({"type": "splash", "radius": v, "mult": 0.0})
        elif k == "shred_add": mods["shred.armor"] = v
        elif k == "puddle_on_hit": add.append({"type": "field", "dps": v, "time": 3, "radius": 13, "kind": "acid"})
        elif k == "ramp_max_add": mods["attack.ramp_max"] = v
        elif k == "ramp_rate_mult": mods["attack.ramp_rate"] = round(att["ramp_rate"] * v, 2)
        elif k == "keep_ramp": mods["attack.keep_ramp"] = 1
        elif k == "pierce_line": add.append({"type": "lance", "mult": v})
        elif k == "beams_add": mods["targets"] = v
        elif k == "beam_mark": add.append({"type": "mark", "amount": v, "time": 0.5})
        elif k == "slow_add": mods["slow.amount"] = v
        elif k == "stun_every":
            if has("stun"): mods["stun.every"] = v - eff_of(att, "stun")["every"] if eff_of(att, "stun").get("every", 0) > v else 0
            else: add.append({"type": "stun", "time": 1.0, "every": v})
        elif k == "pulse_shred":
            if has("shred"): mods["shred.armor"] = v
            else: add.append({"type": "shred", "armor": v})
        elif k == "pulse_brittle": add.append({"type": "mark", "amount": v, "time": 2.0})
        elif k == "aura_mult": mods["aura.strength"] = v
        elif k == "aura_radius_mult": mods["aura.radius"] = round(passives[0]["radius"] * v)
        elif k == "aura_rate_add": mods["aura.rate"] = v
        elif k == "aura_crit_add": mods["aura.crit"] = v
        elif k == "mark_add": mods["mark.amount"] = v
        elif k == "mark_spread": mods["mark.spread"] = v
        elif k == "pierce_add": mods["attack.pierce"] = v
        elif k == "shards_add": mods["targets"] = mods.get("targets", 0) + v
        elif k == "field_dps_mult": mods["field.dps"] = round(eff_of(att, "field")["dps"] * v, 1)
        elif k == "field_time_add": mods["field.time"] = v
        elif k == "field_radius_mult": mods["field.radius"] = round(eff_of(att, "field")["radius"] * v)
        elif k == "fallout_field": mods["fallout.field_dps"] = round(eff_of(att, "field")["dps"] * 0.5, 1)
        elif k == "fallout_mult": mods["fallout.damage"] = round(eff_of(att, "fallout")["damage"] * v, 1)
        elif k == "impact_mult": mods["damage"] = mods.get("damage", 0) + 2.0
        else: raise SystemExit("unmapped upgrade mod " + k)
    mods = {k: v for k, v in mods.items() if v != 0}
    out = {"mods": mods}
    if add: out["add_effects"] = add
    if addp: out["add_passives"] = addp
    return out

def creature(mid):
    m = models[mid]
    cls = m["class"]
    beh = classes[cls]["behavior"]
    stats = {"damage": m["damage"], "rate": round(1.0 / m["interval"], 2) if "interval" in m else 1.0, "range": m["range"]}
    if mid == "Cs": stats.update({"crit": m["overreact_chance"], "crit_mult": m["overreact_mult"]})
    if "crit_add" in m: stats["crit"] = m["crit_add"]
    if m.get("pierce_armor"): stats["armor_pierce"] = True
    att = attack_for(m, beh)
    passives = []
    if beh == "signal":
        passives.append({"type": "aura", "radius": m["aura_radius"], "damage": m.get("aura_dmg", 0), "range": m.get("aura_range", 0),
                         "rate": m.get("aura_rate", 0), "crit": m.get("aura_crit", 0), "strength": 1.0})
    paths = []
    for p in upg["classes"][cls]:
        tiers = []
        for t in p["tiers"]:
            tiers.append(dict({"name": t["name"], "desc": t["desc"]}, **conv_tier(t["mods"], m, att, passives)))
        paths.append({"name": p["name"], "tiers": tiers})
    c = {"id": mid, "class": cls, "name": m["name"], "rarity": m["rarity"], "placeholder": True, "desc": m["desc"],
         "look": look_for(mid, cls), "stats": stats, "attack": att, "active": active_for(cls, m), "passives": passives, "upgrades": paths}
    return c

written = 0
for mid in models:
    path = D("creatures", mid + ".json")
    if os.path.exists(path) and not json.load(open(path)).get("placeholder", False):
        print("keeping designer file", path)
        continue
    json.dump(creature(mid), open(path, "w"), indent=2)
    written += 1
print("wrote", written, "placeholder creatures")

# Cards: same modifier vocabulary as upgrades.
CARD_MAP = {
    "alk_mix": {"mods": {"splash.radius": 9}}, "alk_trigger": {"mods": {"rate": 0.2}},
    "alk_shrapnel": {"add_effects": [{"type": "burst_on_kill", "mult": 0.4, "radius": 24}]},
    "tr_mesh": {"mods": {"attack.jumps": 2}}, "tr_volt": {"mods": {"damage": 0.25}},
    "tr_flash": {"add_effects": [{"type": "stun", "time": 0.3}]},
    "ha_conc": {"mods": {"dot.dps": 3}}, "ha_etch": {"mods": {"shred.armor": 1}},
    "ha_contagion": {"add_effects": [{"type": "contagion", "range": 40}]},
    "no_excite": {"mods": {"attack.ramp_rate": 0.35}}, "no_afterglow": {"mods": {"attack.keep_ramp": 1}},
    "no_inversion": {"mods": {"attack.ramp_max": 1}},
    "ak_powder": {"mods": {"damage": 0.3}}, "ak_after": {"mods": {"slow.amount": 0.1}},
    "ak_strobe": {"add_effects": [{"type": "stun", "time": 1.0, "every": 4}]},
    "me_boost": {"mods": {"aura.strength": 0.3}}, "me_repeat": {"mods": {"aura.radius": 18}}, "me_tri": {"mods": {"mark.amount": 0.15}},
    "cb_sharp": {"mods": {"damage": 0.25}}, "cb_splinter": {"mods": {"targets": 1}}, "cb_strain": {"mods": {"attack.pierce": 3}},
    "ra_iso": {"mods": {"field.dps": 2}}, "ra_half": {"mods": {"field.time": 2}}, "ra_runaway": {"mods": {"fallout.damage": 6}},
    "g_crit": {"mods": {"crit": 0.08}}, "g_lens": {"mods": {"range": 0.12}}, "g_overdrive": {"mods": {"damage": 0.25}},
}
cards = json.load(open(D("cards.json")))
for c in cards["cards"]:
    if c["id"] in CARD_MAP:
        new = CARD_MAP[c["id"]]
        c["mods"] = new.get("mods", {})
        if "add_effects" in new: c["add_effects"] = new["add_effects"]
    c["desc"] = c["desc"].replace("machines", "creatures").replace("machine", "creature")
json.dump(cards, open(D("cards.json"), "w"), indent=1)

mut = json.load(open(D("mutators.json")))
KEYS = {"dmg_mult": "damage", "range_mult": "range", "chains_add": "attack.jumps"}
for m in mut["mutators"]:
    for scope, mm in m.get("mods", {}).items():
        m["mods"][scope] = {KEYS.get(k, k): v for k, v in mm.items()}
    m["desc"] = m["desc"].replace("machines", "creatures").replace("machine", "creature")
json.dump(mut, open(D("mutators.json"), "w"), indent=1)

# Class behavior and the shared upgrade paths now live in each creature.
json.dump({"starters": mach["starters"]}, open(D("machines.json"), "w"), indent=2)
json.dump({"costs": upg["costs"], "max_main": upg["max_main"], "max_side": upg["max_side"]}, open(D("upgrades.json"), "w"), indent=2)
print("converted cards, conditions; slimmed machines.json and upgrades.json")
