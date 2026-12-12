# Tower-defense mineral life

The TD hostiles belong to the geological ecology in [FPS art direction](FPS_ART_DIRECTION.md).
Their overhead bodies use broad cleavage planes, overlapping shale, fibrous stone joints,
and exposed stress seams. There are no tracks, steel linkages, pistons, or chassis overlays.
These are separately authored overhead silhouettes; the finished FPS meshes are untouched.

| Kind | Recognition at battle scale | Locomotion |
| --- | --- | --- |
| Crawler | Six splayed roots around overlapping shale scutes; split leading aperture | Alternating tripods |
| Skitter | Narrow asymmetric blade with three widely spaced contacts | Three-phase rapid gait and existing lateral drift |
| Brute | Broad layered mantle with two chalk feeding lobes | Peristaltic peripheral foot lobes |
| Titan | Four substantial buttresses around an off-center hollow carapace | Opposed planted steps |
| Warden | Broad, tapering shell fan and two long cleaved flanks | Bracing shell spread over small stone feet |
| Behemoth | Elongated mantle ending in a split mineral prow | Travelling foot pulse and forward feeding-lobe extension |
| Colossus | Wide accretion colony with four anchors and a central geode fissure | Staggered heavy steps |

## Authoring

Run `python3 tools/art/td_mineral_hostiles.py` with Python 3 and Pillow. The helper
constructs deterministic mineral geometry and bakes it with fixed overhead lighting.
It writes only `assets/art/expedition/td-mineral-hostiles-v1.png` and prints its checksum,
byte count, per-frame alpha bounds, and distinct-pose counts. It needs no source models,
Blender, GPU, network service, or FPS asset edits.

The atlas has seven rows in the table's order and sixteen gait frames per row. Each
96×96 cell has an 80px nominal centered body and an 8px transparent gutter. Bounds are
fit once across the complete cycle, never independently per frame. Fixed geometry seeds
prevent facet flicker. The importer enables mipmaps and alpha-edge repair; retain the
gutters to keep neighboring poses out of minified silhouettes.

`scripts/battle/enemy_view.gd` selects a pose by route distance and the existing UID phase
offset. Pause, stun, slow, speed changes, and deterministic replay therefore stay coupled
to movement. The geometry is baked: drawing an enemy needs one atlas rectangle, without
mesh construction, polygon triangulation, texture readback, or per-kind material creation.
The obsolete mechanical cutout rig and its UID are removed.

The prior nominal body lengths (14–22 logical pixels, with existing elite scaling),
center pivot, route heading, skitter drift, hit flash, screen-space readout anchors, element
marks, health bars, shield arcs, and boss/elite icons remain. Simulation radii and behavior
are untouched. TD enemies have no separate attack-windup state; the forward split apertures
and feeding lobes communicate direction without inventing an attack telegraph.

## Validation

The generator checks all 112 poses for nonempty alpha bounds and a transparent frame
border, and checks sixteen distinct poses for each kind. Regenerating must produce the
same PNG bytes. A full-cycle pose must render identically to phase zero.

Judge the running stage renderer at its 640×360 logical size, normally displayed at
1280×720. Include all seven kinds, route corners, deployed companion attacks, hit flashes,
a damaged target, an elite, and a shielded boss. Check both 1× and 3× stage speed and verify
that stopping route distance stops the pose. A magnified atlas is useful for authoring;
it cannot establish battle readability or browser frame pacing.

This atlas is 1536×672 (1,032,192 source pixels), 442,938 PNG bytes, and 680,200 imported
texture bytes with mipmaps under Godot 4.7.2. The former four TD textures total 3,349,004
source pixels, 3,274,070 PNG bytes, and 3,461,804 imported bytes. Old source images are kept
for historical references; packaging can omit them once no runtime references remain.
