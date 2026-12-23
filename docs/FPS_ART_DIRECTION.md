# Third-person field art and encounters

The pilot explores a mineral wilderness of crystalline life, moving rock,
and unfamiliar anatomy. The player is stranded inside a living geological ecology.
Realism comes from weight, fracture, erosion, material response and coherent growth.
The user explicitly rejected the industrial outpost and robot direction. Human buildings,
factory machinery and armored robot enemies are not the reference for this world.

Judge changes in the running Compatibility renderer from behind the pilot, with
the normal field lighting, companion and HUD. Check that the pilot stays visible
when focusing, turning and backing into cover. A model lineup can reveal shape problems,
but cannot establish whether an enemy reads during combat. A completed bot route proves
that a mission can be completed, not that its pacing or choices are enjoyable.

## Environment

Rock bedding, fractures and fallen scree should follow the same geology. Break up the
grid silhouette with shared eroded boundaries; avoid isolated noise on every vertex.
Ground texture scale must agree with visible gravel, footprints and equipment. Blend
deposits across sheltered banks and open drainage lanes, with clear walking routes.
Vegetation forms colonies in suitable pockets rather than an evenly scattered carpet.

Large mineral fans, cleaved ribs, accretion colonies and hollow geodes establish the
world's silhouette. Small inclusions and fines support those forms; decorative crystal
cones and rainbow spikes do not establish an alien ecology. Human equipment appears
as stranded wreckage and portable survival instruments, never an unexplained settlement.
Visible bulk must agree with movement and attack collision, including passages and
mineral cover that change during a mission.

## Hostiles

Field hostiles use their own meshes while retaining the simulation's attack cues and hit
regions. Anatomy grows from the same mineral processes as the terrain: overlapping
scutes, fractured carapaces, fibrous mineral joints and interlocking stone locomotors.
Avoid metal chassis, pistons, tracks, screens, humanoid golems and decorative gem crowns.
Stress seams and exposed inclusions communicate charge, damage and weak points at
combat distance. Each species needs a distinct silhouette and convincing weight.

Fracture and abrasion belong on exposed edges and load-bearing surfaces. Weathered
basalt, slate, chalk, quartz and mica have distinct roughness and scale. Small specular
facets and restrained luminous seams contrast with broad matte forms. Check foot
planting, recoil and heavy attack preparation in motion, as well as standing poses.

## Lighting and cost

The sky, direct light, reflected light and fog should describe the same conditions.
Preserve readable shadows and restrained highlights. Use small contact occlusion to
ground objects, without hiding weak geometry under darkness, bloom or thick fog.
The adaptive viewport can release contact occlusion below 1.5 times logical resolution.

Batch static detail by material and sector. Reuse shared enemy materials and rigs.
Keep visual-only ground debris below the movement footprint and use the authored
mission solids for moving cover. Check the browser build itself after integration;
native rendering and headless timing do not establish browser frame pacing.

## The Echo Bed

The mineral colony is the reference encounter: silence a resonating lure, tune the
western node for sheltered access or fracture the exposed entrance, recover an echo
shard, and break contact to reach a portable analyser. Route choices change mineral
passages, firing lanes and enemy pressure. The shard holds Kestrel's undated evacuation
call; later evidence establishes when it was transmitted. Pursuit is finite, the objective
is physical delivery, and the player can recover from a poor route choice.

Further chapter redesigns should give the player a new tactical problem and advance
the escape story. Avoid adding another sequence of disconnected consoles merely to
increase the mechanic count.
