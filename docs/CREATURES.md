# Field companions

The [element roster](../data/elements.json) maps 118 species to 121 playable builds. Carbon has four builds. `data/creatures/<id>.json` defines a build’s name, element class, rarity, description, portrait and forms. Builds have their own discovery records. The leaderboard counts each species once at its highest level.

Class determines the lead special and skill. See `field_attack` and `field_skill` in `scripts/scavenge/sim.gd`. The lead fires with the player and support attacks automatically. Each companion earns XP and carries individual `power` and `haste` ranks. The damage multiplier combines growth with purchased training. Bond pads apply to the current outing only.

Common and Uncommon companions share a home with their elemental class. Rare and Legendary companions roam. The odds, encounter cooldown and calming rules are in `data/scavenge.json` and `scripts/game.gd`. The briefing selects from the full roster, including companions beyond the eight displayed at camp.

## Artwork and tests

Keep the build ID, file name and element entry aligned. Check the creature’s drawn forms and 3D field model. After changing an atlas or its framing, run `python3 tools/art/portrait_bounds.py`. Regenerate preload lists with `python3 tools/performance_resources.py` after changing screen dependencies. Use `godot --headless -- --autotest` to check registry coverage, field assets, combat, progression and training.
