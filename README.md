# Chemicality

[Play Chemicality](https://vanillak.games/chemicality/) on a desktop browser.

Chemicality is a third-person exploration shooter made in Godot 4.7.2. The camera stays behind the pilot on foot, including while aiming.

## The Crossing

The stage playtest starts with an empty squad and an Arc Pistol. Follow the green trail to the far gate, take a gold detour for supplies, or approach a creature to recruit it. Each crossing opens the shop. [The Crossing guide](docs/CROSSING.md) covers the controls, shop, squad and separate save.

## The Wilds

Use `godot --path . -- --wilds` to open **Lantern Vale**. Build a sanctuary for 30 species with one of eight companions. Explore four connected regions, study a Glimmermoth and follow it to your first pearl. Return through the blue beam to open Moonflower Vale.

Use **Sanctuary** at camp to see the goals, plan a sighting or visit a reserve. Each reserve has three connected areas. Completing any two challenges and returning safely restores an area. The first restored area gives a species a home. [The field guide](docs/WILDS.md) explains the creatures, controls and win condition.

Wilds progress is local to this device or browser. The operating system and browser profiles each keep their own journal. Select **Story** at camp to continue your campaign with its original local and cloud saves.

## Story

A distress signal brings your survey ship down on an uncharted planet. Find Mara, team up with elemental creatures and find a way home.

- Name Cinderkit, Chalkshell and Lanternray, then follow the radio signal to Wreck Camp.
- Choose any of eight regions on the survey map. Your route sets the terrain and regional hazards. Each expedition covers five sectors in one outing. Bring back its core to open the next region.
- Choose a lead and optionally a support companion in the briefing. Move with WASD, dash with Space, focus with right-click and fire the Arc Pistol and lead special with left-click. Press Esc to pause.
- Hit the diamond marked by your support to trigger its [follow-up](docs/CREATURES.md). Dash through an attack to cool your pistol and charge a countershot for three seconds. You can also burst incoming spit with a pistol round.
- At each safe crossing, use A or D to pick a lane and walk forward onto a bond pad with W. You can also click a card. The four upgrades last until you get back to camp.
- Before sector three, choose the sheltered route for extra healing or face stronger packs for 80 more cells. Each expedition also has a separate 60-cell challenge.
- The fourth sector opens into a special encounter. Four expeditions also have a guardian that changes its attack twice. At the beacon in the final sector, pick up the core and follow the new objective to the landing site. High risk also brings a tougher trip back.
- Extract to bank cells. Death or retreat keeps all earned XP and a quarter of the haul. The next attempt starts at the first sector. Spend cells in **Train** at Wreck Camp. Attack power adds 8% damage per rank in either slot. Special recharge shortens the lead cooldown by 5% per rank. Each track has five ranks costing 20, 45, 75, 110 and 150 cells. Training stays with that individual.
- See all five sector times when you return. The survey map keeps separate best times for sheltered and high-risk clears. The clock runs during field play, including combat and objectives. Loading, briefing, menus, pauses and bond choices are excluded.
- Replay a completed expedition or take a supply trip to gather cells and recover missed recruits. Completing Final Handshake with the eighth core triggers lift-off. The survey stays available afterward.

[Chain Reaction](https://vanillak.games/chain-reaction/) is the standalone tower defense game in the same world. Both games accept the same VanillaK account. Each starts fresh with its own companions, progress, sync codes and leaderboard. The original combined save remains separate.

## Development

Open `project.godot` in Godot 4.7.2 or run `godot --path .`. The game runs from this repository alone. The test commands below use in-memory campaigns.

```sh
godot --headless --import
godot --headless --fixed-fps 60 --script tools/playtest/stages.gd -- --playtest-stages
godot --headless --fixed-fps 60 --script tools/playtest/crossing_routes.gd -- --playtest-stages --series
node tools/web/browser_bench.mjs stages
godot --headless --script tools/playtest/wilds.gd -- --playtest-wilds
godot --headless --script tools/playtest/sanctuary.gd -- --playtest-wilds
godot --headless --fixed-fps 60 --script tools/playtest/reserve_routes.gd -- --playtest-wilds
godot --headless -- --autotest
godot --headless --script tools/playtest/expedition_rules.gd
godot --headless --script tools/playtest/expeditions.gd -- matched
godot --headless --script tools/playtest/expeditions.gd -- risk matched
godot --headless --fixed-fps 60 --script tools/playtest/encounters.gd -- --playtest
godot --headless --script tools/playtest/expeditions.gd -- risk reverse
godot --headless --script tools/playtest/expeditions.gd -- slow seed=7301
godot --headless --fixed-fps 60 --script tools/playtest/expedition_ui.gd -- tier=3 --playtest
godot --headless --fixed-fps 60 --script tools/playtest/expedition_ui.gd -- tier=7 risk practice seed=7301 --playtest
godot --headless --fixed-fps 60 --script tools/playtest/expedition_ui.gd -- tier=7 risk expect-loss --playtest
godot --headless --fixed-fps 60 --script tools/playtest/camp.gd
godot --headless --fixed-fps 60 --script tools/playtest/third_person.gd
godot --headless --fixed-fps 60 --script tools/playtest/scavenge_presentation.gd
godot --headless --fixed-fps 60 --script tools/playtest/scavenge_chapters.gd -- --duo
godot --headless --fixed-fps 60 --script tools/playtest/scavenge_chapters.gd -- --alternate
python3 tools/web/build.py --export-only
```

Wilds checks include companion selection, gates in both directions, return and defeat, journal migration, habitat changes, a family reunion and a continuous four-region outing. The sanctuary checks exercise all 15 encounter types, terrain connectivity, journal upgrades, victory and continued play. The longer reserve test starts with a catalog fixture and drives the wildlife and skill routes through every area. Set ONLY=Mg to run just the Glimmermoth reserve. Times count simulation steps during active play. The scripted pilot knows the routes. For the assembled web release, run `node tools/web/browser_bench.mjs wilds` in a headless Chrome environment. It checks pointer lock, return, save isolation, reload and the Story switch.

To practice without changing campaign progress, run `godot --path . -- --playtest-expedition=4`. Choose 1 through 8. The UI integration test takes a zero-based tier from 0 through 7. The older chapter tests still cover the opening and closing story encounters individually.

The campaign script emits a TIMING row for every attempt with its five sector times or the sectors reached before failure. Use `matched` on both routes to hold the initial seed, companion selections and pad indices constant. Sector content and later XP can differ. The `slow` run adds aim delay and limits turning. In the UI script, `expect-loss` introduces a lethal rock impact in sector four to exercise the defeat screen and partial payout.

- `data/expeditions.json` defines the eight outings, their alternate routes, bosses, challenges and recruits. `data/bonds.json` lists the upgrade pools.
- `scripts/scavenge/expedition.gd` carries the crew and rewards between sectors. Camp records the two original story milestones together at final extraction so previous saves keep their progress.
- `scripts/scavenge/crossing.gd` handles the shared encounter state and ray contacts. The individual basin scripts define each encounter. `boss_counter.gd` handles the playable guard breaks, `core_run.gd` the return with the core, and `teamwork.gd` the support marks and counters.
- `scripts/game.gd` owns the route, training, creature roster and save format.
- `data/regions.json` and `data/scavenge.json` define regions, story encounters, combat, supply trips and training.
- `scripts/screens/hub.gd` and `training.gd` run the camp and survey. `scripts/scavenge/` contains the field simulation and rendering.
- [Companions](docs/CREATURES.md) · [Field art](docs/FPS_ART_DIRECTION.md) · [Browser performance](docs/PERFORMANCE.md)

This repository also hosts the shared [VanillaK Games website and Worker](docs/WEB_DEPLOYMENT.md). Publishing the full site requires a separate Chain Reaction export.
