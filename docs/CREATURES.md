# Field companions

The field guide shows one companion for each lead attack and automatic skill pairing. Support fires independently. Shoot its mint diamond with the pistol within 3.6 seconds for a follow-up. Each follow-up has an eight-second cooldown. Support bonds are separate upgrades. Your first bond pad offers your lead’s signature, your support’s signature and a utility upgrade. Solo runs have a pistol choice in the support lane.

| Companion | Lead attack | Automatic skill | Lead bond | Support bond | Joins after | Shoot the mark |
| --- | --- | --- | --- | --- | --- | --- |
| Cinderkit | Ember Bloom | Rush | Firebreak | Backdraft | Starter | Burst around the target |
| Chalkshell | Crystal Strike | Guard | Shell Shock | Dig In | Starter | Absorb 80% of the next direct hit within five seconds |
| Lanternray | Star Pulse | Stillness | Steady Light | Cool Light | Starter | Stun nearby light enemies |
| Coppercoil | Spark Arc | Guard | Long Circuit | Live Wire | The Echo Bed | Arc to two other enemies |
| Mireling | Star Pulse | Mend | Fresh Targets | Forager | Buried Signals | Restore 12 HP |
| Needletail | Crystal Strike | Rush | Skewer | Slipstream | Cold Start | Hit harder below half health |
| Echohare | Spark Arc | Mend | Return Signal | Echo | Break the Loop | Ready the lead attack |
| Fissioncub | Ember Bloom | Stillness | Meltdown | Redline | Lost Coordinates | Attach a delayed blast |

The four illustrated forms appear at levels 1, 5, 12 and 20. Both companions keep XP and individual training. Only the current expedition keeps the bond choices. Release a recruit at camp and you can find it again on a supply trip.

Existing saves keep their original companions, levels, names and training. The [element registry](../data/elements.json) and original model files remain available for those saves. A legacy partner draws the signature for its combat pairing. Supply trips can recover any starter or earned recruit missing from a legacy team.

## Artwork and tests

Keep the build ID, file name and element entry aligned. Check the creature’s drawn forms and 3D field model. After changing an atlas or its framing, run `python3 tools/art/portrait_bounds.py`. Regenerate preload lists with `python3 tools/performance_resources.py` after changing screen dependencies. Use `godot --headless -- --autotest` to check registry coverage, field assets, combat, progression and training.
