# The Crossing field artwork

Review assets from behind the pilot using the game’s lighting and the [field art guide](../../../docs/FPS_ART_DIRECTION.md). The [art manifest](prompts.json) records the prompts and references for painted sources.

## Pilot, equipment and companions

The pilot and Arc Pistol use the articulated models in [field/](field/). [flight_pilot.py](../../../tools/scavenge_art/flight_pilot.py) and [flight_tools.py](../../../tools/scavenge_art/flight_tools.py) generate the pilot and equipment. [survey.py](../../../tools/scavenge_art/survey.py) builds the supply cache, medical case and dropped cell. Check the muzzle and tracer together as the player aims, turns and backs into cover.

Each entry in [crossing_roster.json](../../../data/crossing_roster.json) has a model family and a portrait. The family selects `field/wild-<family>.glb`. The `look.sprite` index selects a portrait in `squad.png`. Rebuild the atlas with [squad_atlas.gd](../../../tools/art/squad_atlas.gd) after changes to the source art. [pigments.py](../../../tools/scavenge_art/pigments.py) prints palette samples from the art library for reference. It requires Pillow and NumPy. Models are generated offline with the [field art tools](../../../tools/scavenge_art/).

## Hostiles

[fps_hostiles.py](../../../tools/scavenge_art/fps_hostiles.py) generates the four mineral enemies in `fps-*-v1.glb`. It reads the original crawler, skitter, brute and titan skeletons and preserves joint names and inverse bind matrices. Keep those source rigs available when regenerating the meshes.

The original Blender files contain an export collection and a hidden collection with individual castings and panels. Export the selected rig, armor and emitter as binary glTF with skins enabled and Y up. Keep Brute’s separate tread mesh in the source rig. The mineral version uses alternating foot lobes.

`armor-surface.gdshader` describes mineral grain, cleaved laminae and inclusions. `armor_finish.gd` shares these surfaces between actors. Each actor controls its own stress seams and attack pulses. A projectile’s visible slug and wake follow the simulated flight path.

## Terrain and light

The [cliff material baker](../../../tools/scavenge_art/cliff_faces.py) packs scanned color, normal and cavity maps. The [surface baker](../../../tools/scavenge_art/sediment.py) builds relief and cloud textures with NumPy and Pillow.

`sediment.gdshader` maps the soil at physical scale. Vertex green encodes bank proximity for deposited scree and vertex red retains cliff shade. `canyon.gdshader` keeps each scanned color map aligned to its relief and preserves face projection at bevels. `mineral_forms.gd` batches cleaved fans, porous colonies and hollow geodes by material and terrain sector.

`field_lighting.gd` and `crossing-sky.gdshader` share daylight direction, sky illumination and atmospheric depth. Check the gate and trail markers at each stage’s lighting and at lower adaptive resolutions.

## Scan credits

- **Rock scans.** James Ray Cock, Dario Barresi and Jenelle van Heerden made [Cliff Side](https://polyhaven.com/a/cliff_side). Amal Kumar made [Marble Cliff 04](https://polyhaven.com/a/marble_cliff_04) and [Marble Cliff 06](https://polyhaven.com/a/marble_cliff_06). Dimitrios Savva made [Rock Face 04](https://polyhaven.com/a/rock_face_04). Poly Haven distributes the scans under [CC0](https://polyhaven.com/license).
- **Ground scan.** Dario Barresi made [Gravelly Sand](https://polyhaven.com/a/gravelly_sand), distributed by Poly Haven under [CC0](https://polyhaven.com/license). Its original 1K diffuse, OpenGL normal and material maps supply a registered 2.5-metre surface. The files ship with the game. Playing requires no connection to Poly Haven.
