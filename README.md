# Chemicality

[Play Chemicality](https://vanillak.games/chemicality/) on a desktop browser.

A distress signal brings your survey ship down on an uncharted planet. Find Mara, team up with elemental creatures and find a way home. Chemicality is a third-person shooter made in Godot 4.7.2.

## From the crash to lift-off

- Name three companions and follow the radio signal to Wreck Camp.
- Choose any of eight regions on the survey map. Your route sets the environment for each pair of story missions. Finish both to recover a core and choose the next region.
- Choose a lead and optionally a support companion in the briefing. Move with WASD, dash with Space, focus with right-click and fire the Arc Pistol and lead special with left-click. Press Esc to pause.
- Extract to bank cells. Spend them in **Train** at Wreck Camp. Attack power adds 8% damage per rank in either slot. Special recharge shortens the lead cooldown by 5% per rank. Each track has five ranks costing 20, 45, 75, 110 and 150 cells. Training stays with that individual. Bond pads still give temporary boosts.
- Revisit a completed mission or take a supply trip to gather cells, meet wild creatures and level your team. Completing Final Handshake with the eighth core triggers lift-off. The survey stays available afterward.

[Chain Reaction](https://vanillak.games/chain-reaction/) is the standalone tower defense game in the same world. Both games accept the same VanillaK account. Each starts fresh with its own companions, progress, sync codes and leaderboard. The original combined save remains separate.

## Development

Open `project.godot` in Godot 4.7.2 or run `godot --path .`. The game runs from this repository alone. The test commands below use in-memory campaigns.

```sh
godot --headless --import
godot --headless -- --autotest
godot --headless --fixed-fps 60 --script tools/playtest/camp.gd
godot --headless --fixed-fps 60 --script tools/playtest/third_person.gd
godot --headless --fixed-fps 60 --script tools/playtest/scavenge_presentation.gd
godot --headless --fixed-fps 60 --script tools/playtest/scavenge_chapters.gd -- --duo
godot --headless --fixed-fps 60 --script tools/playtest/scavenge_chapters.gd -- --alternate
python3 tools/web/build.py --export-only
```

- `scripts/game.gd` owns the route, training, creature roster and save format.
- `data/regions.json` and `data/scavenge.json` define regions, mission order, combat, sightings and training.
- `scripts/screens/hub.gd` and `training.gd` run the camp and survey. `scripts/scavenge/` contains the field simulation and rendering.
- [Companions](docs/CREATURES.md) · [Field art](docs/FPS_ART_DIRECTION.md) · [Browser performance](docs/PERFORMANCE.md)

This repository also hosts the shared [VanillaK Games website and Worker](docs/WEB_DEPLOYMENT.md). Publishing the full site requires a separate Chain Reaction export.
