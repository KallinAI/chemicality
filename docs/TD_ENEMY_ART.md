# Tower-defense mineral life

The Crawler, Skitter, Brute and Titan use their animated [first-person rigs](FPS_ART_DIRECTION.md).
An offline Godot scene records each walk from eight angles. A low three-quarter view keeps
faces and foot placement visible even as an enemy follows a horizontal lane. The light and
camera stay fixed to the battlefield during turns.

| Kind | Recognition at battle scale | Locomotion |
| --- | --- | --- |
| Crawler | Teal scutes, split face and amber pores | Six splayed legs in alternating tripods |
| Skitter | Red, with two ivory-tipped quills | Quick three-foot gait with lateral drift |
| Brute | Copper mantle and two pale feeding lobes | Twelve smaller lobes pulse along the flanks |
| Titan | Tall violet shell with a turquoise fissure | Opposite pairs of heavy planted feet |
| Warden | Green mineral fan, amber eyes and raised pincers | Four feet brace as the fan spreads |
| Behemoth | Amber dorsal ridges and a pair of upturned tusks | Six feet support the heaving mantle |
| Colossus | Blue geode chest and frost-tipped spires | Weight shifts onto the leading knuckles |

## Authoring

Use Godot 4.7.2 with a graphics context, Python 3 and Pillow. Set `GODOT` if the executable
is outside the search path. Start with an imported project and rerun the bake when a field
rig, a material or one of the three tower-only forms changes.

```sh
godot --headless --import
python3 tools/art/td_mineral_hostiles.py
godot --headless --import
```

On a Linux machine without a display, run the middle command with
`LIBGL_ALWAYS_SOFTWARE=1 xvfb-run -a python3 tools/art/td_mineral_hostiles.py`.
The first and final imports can run headless. The middle command needs the Compatibility
renderer to capture the mineral shader, lighting, limb contacts and stress seams.

`tools/art/td_field_bake.gd` instantiates the same actors as the field, advances them
through a full stride to settle foot contacts and captures a second stride.
`tools/art/td_boss.gd` builds the three tower-only bodies with the same mineral finish.
The packer fits one pivot and scale across every view of a species and uses a shared
palette for its walk. The only game asset it writes is
`assets/art/expedition/td-mineral-hostiles-v1.png`.

## Atlas and playback

Each species occupies four rows in table order. Every row holds twelve poses for a
straight heading followed by six poses for the adjacent diagonal. Rows start facing down,
right, up and left. The briefer corner transitions use alternate frames of the full stride.
Each cell measures 56 × 56 pixels with a nominal 48-pixel body and a transparent gutter.
The 1008 × 1568 atlas is drawn near native resolution at 1280 × 720. Its import uses
bilinear filtering without a mip chain.

`scripts/battle/enemy_view.gd` picks a heading from the enemy’s lane and a pose from
distance and a stable phase offset. Two atlas draws produce a ground shadow and the body.
The hover area follows the visible size. Collision radii, route timing and damage remain
in the battle simulation.

## Validation

The packer checks all 504 cells for unique poses within each species, clear borders and
unclipped source renders. Use the same Godot, renderer and Pillow versions when comparing
checksums across builds.

Inspect actual battles at 640 × 360 and 1280 × 720. Check each species from the front,
on horizontal paths and around corners. Include a shielded boss, an elite, hit flashes
and a tightly packed wave. Check 1× and 3× speed and verify that pausing stops the gait.
