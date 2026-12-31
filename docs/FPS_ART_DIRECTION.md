# Third-person field art and encounters

The pilot explores a mineral wilderness of crystalline life, moving rock,
and unfamiliar anatomy. The routes cut through a living landscape.
Realism comes from weight, fracture, erosion, material response and coherent growth.
Keep human equipment portable and let the geology define the silhouette of each route.

Judge changes in the running Compatibility renderer from behind the pilot, with
the normal field lighting, companion and HUD. Check that the pilot stays visible
when focusing, turning and backing into cover. A model lineup can reveal shape problems,
but cannot establish whether an enemy reads during combat. Play each route to judge its pace and the tradeoffs at forks.

## Environment

Rock bedding, fractures and fallen scree should follow the same geology. Break up the
grid silhouette with shared eroded boundaries. Avoid isolated noise on every vertex.
Ground texture scale must agree with visible gravel, footprints and equipment. Blend
deposits across sheltered banks and open drainage lanes, with clear walking routes.
Vegetation forms colonies in suitable pockets rather than an evenly scattered carpet.

Large mineral fans, cleaved ribs, accretion colonies and hollow geodes establish the
world's silhouette. Small inclusions and fines support those forms. Decorative crystal
cones and rainbow spikes do not establish an alien ecology. Human equipment appears
as stranded wreckage and portable survival instruments, never an unexplained settlement.
Visible bulk must agree with movement and attack collision, especially in narrow passes and around bends.

## Hostiles

Field hostiles use their own meshes while retaining the simulation's attack cues and hit
regions. Anatomy grows from the same mineral processes as the terrain. Give each species overlapping
scutes, fractured carapaces, fibrous mineral joints or interlocking stone limbs.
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
Keep small ground debris clear of the walking route. Test frame pacing with the
[browser checks](PERFORMANCE.md) after integrating new assets.

## Route visibility

Check a green trail marker from both directions at a fork. A player approaching
from a gold supply path should be able to find the main trail again. Test the gate
against the sky and the ground, and check red attack warnings in daylight and shade.
Leave a clear line from the camera to the reticle when a flying companion turns.
