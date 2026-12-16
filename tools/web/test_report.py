import json
import unittest

from logs import PAGE, stored_logs
from report import parse, render, summarise


def run(stage, victory, cleared, *, core=20, tier=0, bench=("Na", "Cl"), deployed=("Na",), damage=(900, 100), offered=(), bought=(),
        leaks=(), moves=0, pressures=(), plain=False, finished=True, total=10):
    events = [{"ev": "start", "run": "R-1", "stage": stage, "tier": tier, "version": "0.5.0", "core": 20, "waves": ["w"] * total,
               "bench": [{"model": model} for model in bench], "pressures": list(pressures), "mutators": [], "plain": plain}]
    for wave in range(1, cleared + 1):
        events.append({"ev": "wave_start", "number": wave})
        events.append({"ev": "wave_end", "number": wave, "core": 20})
    if offered:
        events.append({"ev": "draft_offer", "cards": list(offered)})
    for card in bought:
        events.append({"ev": "action", "action": "card", "card": card, "ok": True})
    events.append({"ev": "action", "action": "card", "card": "refused", "ok": False})
    for _ in range(moves):
        events.append({"ev": "action", "action": "move", "ok": True})
    if leaks:
        events.append({"ev": "wave_start", "number": cleared + 1})
        for kind in leaks:
            events.append({"ev": "leak", "kind": kind, "core": 0})
    if finished:
        events.append({"ev": "end", "victory": victory, "core": core, "core_max": 20, "waves_cleared": cleared,
                       "units": [{"model": model, "deployed": model in deployed, "damage": damage[i]} for i, model in enumerate(bench)]})
    return "\n".join(json.dumps(event) for event in events)


class ReportTests(unittest.TestCase):
    def test_stage_win_rates_and_where_runs_die(self):
        logs = [run("nw1", True, 10, core=10), run("nw1", False, 6, core=0, leaks=("brute", "brute", "skitter")),
                run("nw1", False, 6, core=0, leaks=("brute",)), run("nw1", False, 3, core=12), run("nw1", False, 2, finished=False),
                run("se2", True, 10, tier=3)]
        s = summarise(logs)
        self.assertEqual((s["runs"], s["finished"], s["wins"], s["retreats"]), (6, 5, 2, 1))
        nw1 = s["stages"][0]
        self.assertEqual(nw1["stage"], "nw1")
        self.assertEqual((nw1["runs"], nw1["finished"], nw1["wins"], nw1["retreats"], nw1["losses"]), (5, 4, 1, 1, 2))
        self.assertEqual(nw1["win_rate"], 0.25)
        # Both real losses ended on wave 7; the retreat and the unfinished upload are not deaths.
        self.assertEqual(nw1["dies_on_wave"], 7)
        self.assertEqual(nw1["died_on"], {"7": 2})
        self.assertEqual(nw1["leaked_at_death"], {"brute": 3, "skitter": 1})
        self.assertEqual(nw1["avg_core_left"], 0.5)
        self.assertEqual(s["tiers"], [{"tier": 0, "finished": 4, "win_rate": 0.25}, {"tier": 3, "finished": 1, "win_rate": 1.0}])

    def test_creature_and_card_pick_rates(self):
        logs = [run("nw1", True, 10, bench=("Na", "Cl"), deployed=("Na", "Cl"), damage=(300, 100), offered=("volt", "rust", "volt"), bought=("volt",)),
                run("nw1", False, 4, core=0, bench=("Na", "Fe"), deployed=("Na",), damage=(50, 0), offered=("volt", "rust")),
                run("nw1", True, 10, bench=("Fe",), deployed=("Fe",), damage=(10,), bought=("volt",), finished=False)]
        s = summarise(logs)
        creatures = {row["model"]: row for row in s["creatures"]}
        self.assertEqual(creatures["Na"]["picked"], 2)
        self.assertEqual(creatures["Na"]["pick_rate"], 0.667)
        self.assertEqual((creatures["Na"]["deployed"], creatures["Na"]["win_rate"], creatures["Na"]["top_damage"]), (2, 0.5, 2))
        self.assertEqual(creatures["Na"]["avg_damage_share"], 0.875)
        # Benched all run, and the unfinished run's deployment is unknown: picked but never counted as deployed.
        self.assertEqual((creatures["Fe"]["picked"], creatures["Fe"]["deployed"]), (2, 0))
        cards = {row["card"]: row for row in s["cards"]}
        self.assertEqual((cards["volt"]["offered"], cards["volt"]["bought"], cards["volt"]["pick_rate"], cards["volt"]["win_rate"]), (3, 1, 0.333, 1.0))
        self.assertEqual((cards["rust"]["offered"], cards["rust"]["bought"]), (2, 0))
        self.assertNotIn("refused", cards)

    def test_pressures_dailies_and_moves(self):
        logs = [run("nw1", True, 10, pressures=("p_hardened", "p_plated"), moves=2), run("nw1", False, 2, core=0, pressures=("p_hardened",)),
                run("s3", True, 10, tier=5, plain=True)]
        s = summarise(logs)
        pressures = {row["pressure"]: row for row in s["pressures"]}
        self.assertEqual(pressures["p_hardened"], {"pressure": "p_hardened", "finished": 2, "win_rate": 0.5})
        self.assertEqual(pressures["(none)"]["finished"], 1)
        self.assertEqual(s["daily_runs"], 1)
        # The daily's fixed region step is not the player's campaign progress.
        self.assertEqual([row["tier"] for row in s["tiers"]], [0])
        self.assertEqual(s["moves_per_run"], 0.67)

    def test_damaged_logs_are_skipped_not_fatal(self):
        cut = run("nw1", True, 10)[:-40]
        s = summarise(["", "not json\n{\"ev\": \"wave_end\"}", cut, run("nw1", True, 10)])
        self.assertEqual((s["runs"], s["finished"], s["wins"]), (2, 1, 1))
        self.assertEqual(len(parse(cut)), len(parse(run("nw1", True, 10))) - 1)
        text = render(s)
        self.assertIn("WIN RATE BY STAGE", text)
        self.assertIn("nw1", text)
        self.assertEqual(render(summarise([])).splitlines()[0][:6], "0 runs")


class StoredLogTests(unittest.TestCase):
    def test_the_report_reads_every_stored_run_a_page_at_a_time(self):
        logs = [f"log {i}" for i in range(2 * PAGE + 3)]
        calls = []

        class Api:
            def query(self, sql, params):
                calls.append((sql, params))
                limit, offset = params[-2:]
                return [{"log": text} for text in logs[offset:offset + limit]]

        self.assertEqual(list(stored_logs(Api())), logs)
        self.assertEqual([params for _, params in calls], [[PAGE, 0], [PAGE, PAGE], [PAGE, 2 * PAGE]])
        calls.clear()
        list(stored_logs(Api(), stage="nw1", days=7, now=1000000))
        sql, params = calls[0]
        self.assertIn("stage = ? AND created_at >= ?", sql)
        self.assertEqual(params, ["nw1", (1000000 - 7 * 86400) * 1000, PAGE, 0])


if __name__ == "__main__":
    unittest.main()
