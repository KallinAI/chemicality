# Chemicality

[Play Chemicality](https://vanillak.games/chemicality/) on a desktop browser.

Chemicality is a third-person exploration shooter made in Godot 4.7.2. The camera stays behind the pilot on foot, including while aiming.

## The Crossing

Start solo with an Arc Pistol and cross 16 stages, from Orchid Pass to Glowfall. Follow the green posts to the far gate, take a gold detour for supplies, or approach a creature to recruit it. You can slip past enemies or fight for a safer path. Each crossing opens the shop. [The Crossing guide](docs/CROSSING.md) covers controls, weapon ranges, companions and local saves.

[Chain Reaction](https://vanillak.games/chain-reaction/) is the standalone tower defense game in the same world.

## Development

Open `project.godot` in Godot 4.7.2 or run `godot --path .`. The game runs from this repository alone. The stage tests use in-memory profiles and temporary saves.

```sh
godot --headless --import
godot --headless --fixed-fps 60 --script tools/playtest/stages.gd -- --playtest-stages
godot --headless --fixed-fps 60 --script tools/playtest/squad.gd -- --playtest-stages
godot --headless --fixed-fps 60 --script tools/playtest/crossing_routes.gd -- --playtest-stages --series
godot --headless --fixed-fps 60 --script tools/playtest/crossing_routes.gd -- --playtest-stages style=range
godot --headless --fixed-fps 60 --script tools/playtest/crossing_routes.gd -- --playtest-stages style=cut
python3 tools/web/build.py
node tools/web/browser_bench.mjs stages --combat
node tools/web/browser_bench.mjs stages --combat --squad
node tools/web/browser_bench.mjs stages --combat --squad=16
```

Use `python3 tools/web/build.py --export-only` for a standalone Chemicality export. The full web build and browser checks use a separate Chain Reaction export. See [deployment](docs/WEB_DEPLOYMENT.md) for setup.

The route test reports simulation time, damage and finish state. Use `--series` to shop and carry recruits between stages. The `style=range` pilot stops at the edge of pistol range and shoots without dodging. The `style=cut` pilot attempts the shortest path without firing. These two probes use separate loadouts for each stage. A death is a result, and a stalled route is a test failure.

- `scripts/stages/course.gd` builds each route and places packs and hazards. `scripts/stages/second_leg.gd` supplies the layouts for stages 9–16.
- `scripts/stages/run.gd` connects gameplay, weapons, timers and the shop to the shared field simulation.
- `scripts/stages/progress.gd` saves upgrades, companions and clears locally.

See the [companion guide](docs/CREATURES.md), [field art notes](docs/FPS_ART_DIRECTION.md) and [browser performance checks](docs/PERFORMANCE.md).

This repository also hosts the shared [VanillaK Games website and Worker](docs/WEB_DEPLOYMENT.md).
