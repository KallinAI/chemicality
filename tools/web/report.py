#!/usr/bin/env python3
"""Summarise playtest run logs: win rate by stage, the wave where runs die, creature and card pick rates.

  python3 tools/web/report.py "$HOME/Library/Application Support/Godot/app_userdata/Towers/runs"
  python3 tools/web/report.py runs/ --json summary.json   # also keep the numbers as JSON

Reads the JSONL the game writes for every defense (scripts/battle/run_log.gd). For runs uploaded
from browsers, use tools/web/logs.py --report, which feeds the same summary from the log database.
Online logs are deleted after 30 days; --json keeps the totals for longer comparisons.
"""
import argparse
import json
from collections import Counter, defaultdict
from pathlib import Path


def parse(text):
    """One run's events, skipping lines cut off mid-upload."""
    events = []
    for line in text.splitlines():
        line = line.strip()
        if not line:
            continue
        try:
            event = json.loads(line)
        except ValueError:
            continue
        if isinstance(event, dict):
            events.append(event)
    return events


def _run(events):
    """What one run contributes, or None when it has no start line."""
    start = next((e for e in events if e.get("ev") == "start"), None)
    if start is None:
        return None
    end = next((e for e in reversed(events) if e.get("ev") == "end"), None)
    waves_total = len(start.get("waves", []))
    run = {
        "stage": str(start.get("stage", "?")),
        "tier": int(start.get("tier", 0)),
        "daily": bool(start.get("plain", False)),
        "version": str(start.get("version", "?")),
        "pressures": [str(p) for p in start.get("pressures", [])],
        "mutators": [str(m) for m in start.get("mutators", [])],
        "bench": [str(b.get("model", "?")) for b in start.get("bench", [])],
        "waves_total": waves_total,
        "complete": end is not None,
        "victory": bool(end and end.get("victory")),
        "offered": Counter(),
        "bought": Counter(),
        "moves": 0,
        "leaks": Counter(),
        "units": [],
    }
    waves_done = 0
    core = int(start.get("core", 0))
    last_wave_leaks = Counter()
    for e in events:
        ev = e.get("ev")
        if ev == "draft_offer":
            run["offered"].update(str(c) for c in e.get("cards", []))
        elif ev == "action" and e.get("ok"):
            if e.get("action") == "card" and e.get("card"):
                run["bought"][str(e["card"])] += 1
            elif e.get("action") == "move":
                run["moves"] += 1
        elif ev == "wave_start":
            last_wave_leaks = Counter()
        elif ev == "wave_end":
            waves_done = max(waves_done, int(e.get("number", 0)))
            core = int(e.get("core", core))
        elif ev == "leak":
            last_wave_leaks[str(e.get("kind") or "unknown")] += 1
            core = int(e.get("core", core))
    if end is not None:
        waves_done = int(end.get("waves_cleared", waves_done))
        core = int(end.get("core", core))
        run["core_max"] = int(end.get("core_max", 0))
        run["units"] = [{"model": str(u.get("model", "?")), "deployed": bool(u.get("deployed")), "damage": float(u.get("damage", 0))}
                        for u in end.get("units", [])]
    run["waves_cleared"] = waves_done
    run["core"] = core
    # A finished loss with the reactor standing was a retreat; the wave it ended on is the next one.
    run["retreat"] = run["complete"] and not run["victory"] and core > 0
    run["died_on"] = waves_done + 1 if run["complete"] and not run["victory"] and not run["retreat"] else 0
    if run["died_on"]:
        run["leaks"] = last_wave_leaks
    return run


def _rate(part, whole):
    return round(part / whole, 3) if whole else 0.0


def summarise(logs):
    """Aggregate an iterable of run log texts into plain numbers (JSON-ready)."""
    runs = [r for r in (_run(parse(text)) for text in logs) if r is not None]
    done = [r for r in runs if r["complete"]]
    stages = defaultdict(lambda: {"runs": 0, "finished": 0, "wins": 0, "retreats": 0, "waves": 0, "core_left": 0.0, "died_on": Counter(), "leaks": Counter()})
    tiers = defaultdict(lambda: {"finished": 0, "wins": 0})
    creatures = defaultdict(lambda: {"picked": 0, "deployed": 0, "wins": 0, "finished": 0, "top_damage": 0, "damage_share": 0.0})
    cards = defaultdict(lambda: {"offered": 0, "bought": 0, "runs": 0, "wins": 0})
    pressures = defaultdict(lambda: {"finished": 0, "wins": 0})
    for r in runs:
        s = stages[r["stage"]]
        s["runs"] += 1
        for model in set(r["bench"]):
            creatures[model]["picked"] += 1
        if not r["complete"]:
            continue
        s["finished"] += 1
        s["wins"] += r["victory"]
        s["retreats"] += r["retreat"]
        s["waves"] += r["waves_cleared"]
        if r["victory"] and r.get("core_max"):
            s["core_left"] += r["core"] / r["core_max"]
        if r["died_on"]:
            s["died_on"][r["died_on"]] += 1
            s["leaks"].update(r["leaks"])
        if not r["daily"]:
            tiers[r["tier"]]["finished"] += 1
            tiers[r["tier"]]["wins"] += r["victory"]
        total = sum(u["damage"] for u in r["units"]) or 1.0
        top = max(r["units"], key=lambda u: u["damage"], default=None)
        for u in r["units"]:
            if not u["deployed"]:
                continue
            c = creatures[u["model"]]
            c["deployed"] += 1
            c["finished"] += 1
            c["wins"] += r["victory"]
            c["damage_share"] += u["damage"] / total
            c["top_damage"] += u is top
        for card in r["offered"]:
            cards[card]["offered"] += r["offered"][card]
        for card in r["bought"]:
            cards[card]["bought"] += r["bought"][card]
            cards[card]["runs"] += 1
            cards[card]["wins"] += r["victory"]
        for p in r["pressures"] or ["(none)"]:
            pressures[p]["finished"] += 1
            pressures[p]["wins"] += r["victory"]

    def stage_row(name, s):
        losses = s["finished"] - s["wins"] - s["retreats"]
        worst = s["died_on"].most_common(1)
        return {"stage": name, "runs": s["runs"], "finished": s["finished"], "wins": s["wins"], "win_rate": _rate(s["wins"], s["finished"]),
                "retreats": s["retreats"], "losses": losses, "avg_waves": round(s["waves"] / s["finished"], 1) if s["finished"] else 0.0,
                "avg_core_left": _rate(s["core_left"], s["wins"]), "dies_on_wave": worst[0][0] if worst else 0,
                "died_on": {str(w): n for w, n in sorted(s["died_on"].items())}, "leaked_at_death": dict(s["leaks"].most_common(4))}

    return {
        "runs": len(runs),
        "finished": len(done),
        "wins": sum(r["victory"] for r in done),
        "win_rate": _rate(sum(r["victory"] for r in done), len(done)),
        "retreats": sum(r["retreat"] for r in done),
        "daily_runs": sum(r["daily"] for r in runs),
        "moves_per_run": round(sum(r["moves"] for r in done) / len(done), 2) if done else 0.0,
        "versions": dict(Counter(r["version"] for r in runs).most_common()),
        "stages": sorted((stage_row(name, s) for name, s in stages.items()), key=lambda row: (-row["runs"], row["stage"])),
        "tiers": [{"tier": t, "finished": v["finished"], "win_rate": _rate(v["wins"], v["finished"])} for t, v in sorted(tiers.items())],
        "creatures": sorted(({"model": m, "pick_rate": _rate(c["picked"], len(runs)), "picked": c["picked"], "deployed": c["deployed"],
                              "win_rate": _rate(c["wins"], c["finished"]), "avg_damage_share": _rate(c["damage_share"], c["finished"]),
                              "top_damage": c["top_damage"]} for m, c in creatures.items()), key=lambda row: (-row["picked"], row["model"])),
        "cards": sorted(({"card": k, "offered": c["offered"], "bought": c["bought"], "pick_rate": _rate(c["bought"], c["offered"]),
                          "win_rate": _rate(c["wins"], c["runs"])} for k, c in cards.items()), key=lambda row: (-row["bought"], -row["offered"], row["card"])),
        "pressures": [{"pressure": p, "finished": v["finished"], "win_rate": _rate(v["wins"], v["finished"])}
                      for p, v in sorted(pressures.items(), key=lambda item: -item[1]["finished"])],
    }


def render(summary, top=15):
    pct = lambda value: f"{value * 100:5.1f}%"
    lines = [f'{summary["runs"]} runs, {summary["finished"]} finished: {summary["wins"]} wins ({pct(summary["win_rate"]).strip()}), '
             f'{summary["retreats"]} retreats. {summary["daily_runs"]} daily runs. {summary["moves_per_run"]} moves per finished run.',
             "Versions: " + ", ".join(f"{version} x{count}" for version, count in summary["versions"].items()), "",
             "WIN RATE BY STAGE (most played first)",
             f'{"stage":10} {"runs":>5} {"done":>5} {"win":>7} {"retreat":>7} {"waves":>6} {"core left":>9}  dies on wave (count) / what leaked']
    for row in summary["stages"]:
        died = ", ".join(f"{wave} ({count})" for wave, count in row["died_on"].items()) or "-"
        leaked = ", ".join(f"{kind} x{count}" for kind, count in row["leaked_at_death"].items())
        lines.append(f'{row["stage"]:10} {row["runs"]:5} {row["finished"]:5} {pct(row["win_rate"]):>7} {row["retreats"]:7} {row["avg_waves"]:6} '
                     f'{pct(row["avg_core_left"]):>9}  {died}{" / " + leaked if leaked else ""}')
    lines += ["", "WIN RATE BY REGION STEP (campaign runs)"]
    lines += [f'  region {row["tier"] + 1}: {pct(row["win_rate"]).strip()} of {row["finished"]}' for row in summary["tiers"]] or ["  no finished campaign runs"]
    lines += ["", f"CREATURES (top {top} by squads)", f'{"model":8} {"in squads":>9} {"deployed":>8} {"win":>7} {"dmg share":>9} {"top dmg":>7}']
    for row in summary["creatures"][:top]:
        lines.append(f'{row["model"]:8} {pct(row["pick_rate"]):>9} {row["deployed"]:8} {pct(row["win_rate"]):>7} {pct(row["avg_damage_share"]):>9} {row["top_damage"]:7}')
    lines += ["", f"CARDS (top {top} by buys)", f'{"card":24} {"offered":>7} {"bought":>6} {"picked":>7} {"win":>7}']
    for row in summary["cards"][:top]:
        lines.append(f'{row["card"]:24} {row["offered"]:7} {row["bought"]:6} {pct(row["pick_rate"]):>7} {pct(row["win_rate"]):>7}')
    lines += ["", "PRESSURES"]
    lines += [f'  {row["pressure"]:18} {row["finished"]:4} runs  {pct(row["win_rate"]).strip()} won' for row in summary["pressures"]] or ["  none"]
    return "\n".join(lines)


def main():
    parser = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    parser.add_argument("paths", nargs="+", type=Path, help="run .jsonl files, or folders of them")
    parser.add_argument("--json", type=Path, help="also write the summary as JSON here")
    parser.add_argument("--top", type=int, default=15)
    args = parser.parse_args()
    files = []
    for path in args.paths:
        files += sorted(p for p in path.glob("*.jsonl") if p.name != "index.jsonl") if path.is_dir() else [path]
    if not files:
        raise SystemExit("No run logs found.")
    summary = summarise(path.read_text() for path in files)
    if args.json:
        args.json.write_text(json.dumps(summary, indent=2) + "\n")
    print(render(summary, args.top))


if __name__ == "__main__":
    main()
