# Scavenge artwork

The first-person scene uses painted artwork, regional terrain materials, and the same map cells as
the run simulation. The [manifest](prompts.json) records the built-in ImageGen prompts and references.

- **Arc Pistol.** The front aperture and rear sight are registered on the [three-quarter sprite](arc-pistol-v3.png). The
  viewmodel pivots around the crosshair, and the tracer connects the aperture to the world impact.
- **Enemy projectiles.** A faceted slug and tapered wake follow the simulated projectile. The
  color follows the attacker's emitter, and the impact spray lands on the survivor or the rock.
- **Hostiles.** The 3D chassis share designs with the tower-defense enemies. Wild companions use articulated [field models](field/) with pigments sampled from their species portraits. The six legendary creatures have individual models.
- **Crawler.** [Blender source](crawler-source/crawler.blend), [painted enamel](crawler-source/blue-steel-v1.png),
  and [runtime model](crawler-v2.glb). Six claws plant in alternating groups, and the optic
  changes color as the projectile charges.
- **Skitter.** [Blender source](skitter-source/skitter.blend), [painted metals](skitter-source/skitter-metals-v1.png),
  [runtime model](skitter-v3.glb), and [tower-defense sprite](../expedition/skitter-v2.png).
  Two arched spring legs carry the needle-shaped chassis, with a small stabilizing contact at the
  rear. Skitter banks into its flanks and loads one spring before it strikes. The board sprite
  was painted from the rig's Tower-defense sprite camera.
- **Brute.** [Blender source](brute-source/brute.blend), [painted metals](brute-source/brute-metals-v1.png),
  [runtime model](brute-v3.glb), and [tower-defense sprite](../expedition/brute-v2.png).
  A stepped red hull rides inside the exposed tracks. The furnace and hinged split plow
  respond to the hit that primes the rush. The Blender file's Tower-defense sprite camera
  supplied the geometry and framing for the painted overhead sprite.
- **Titan.** [Blender source](titan-source/titan.blend), [painted bronze and jade](titan-source/titan-materials-v1.png),
  [runtime model](titan-v3.glb), and [tower-defense sprite](../expedition/titan-v2.png).
  The bronze frame holds a slatted reactor below three uneven mineral clusters. Titan's short rear
  legs take its weight while the two hammer shoes lift for the slam. The frame drops to brace for a
  charge, and the reactor sputters after a crash. The board sprite was painted from the rig's
  Tower-defense sprite camera.
- **Canyon.** The near cliffs are jointed meshes with dipping beds, chipped rims and fallen wedges of the same stone. The exported material combines scanned rock faces with the regional palette. Soil, deposited sediment and shallow brine keep their painted surfaces. The [cliff material baker](../../../tools/scavenge_art/cliff_faces.py) packs a color map and a normal-and-cavity map for each rock family.
- **Rock scans.** James Ray Cock, Dario Barresi and Jenelle van Heerden made [Cliff Side](https://polyhaven.com/a/cliff_side). Amal Kumar made [Marble Cliff 04](https://polyhaven.com/a/marble_cliff_04) and [Marble Cliff 06](https://polyhaven.com/a/marble_cliff_06). Dimitrios Savva made [Rock Face 04](https://polyhaven.com/a/rock_face_04). Poly Haven distributes the scans under [CC0](https://polyhaven.com/license).
- **Banks and ridges.** Agave, sedge, bracket colonies, and shale accumulate at the foot of the rock. Salt polygons and stepped halite mark the flats. Chalk cuts and rust mesas carry the natural arches. Silicon sprays, graphite blades, mangrove roots, luminous veilcaps, and steaming fumaroles identify the other provinces. The [regional specimens](../../../tools/scavenge_art/provinces.py) use NumPy. The [habitat models](../../../tools/scavenge_art/habitat.py) use NumPy. The [outcrop sculptor](../../../tools/scavenge_art/outcrops.py) also uses SciPy, scikit-image, and fast-simplification. The [surface baker](../../../tools/scavenge_art/sediment.py) builds the relief and cloud textures with NumPy and Pillow.
- **Survey equipment.** The lander, articulated relay, cell cache and medical case are full 3D models. Their [model sources](../../../tools/scavenge_art/) regenerate the shipped glTF files. Run `survey.py` or `wildlife.py` with Python and NumPy. `pigments.py` also uses Pillow to sample the field-guide portraits.
- **Reactor cells.** A fallen chassis ejects a [cartridge](field/reactor-cell.glb) with a luminous charge chamber, copper contacts and ceramic end collars. The collars rest flat on the canyon floor. The [survey equipment modeller](../../../tools/scavenge_art/survey.py) generates the mesh.

The Blender files have an export collection and a hidden collection with individual castings and
panels. Export the selected rig, armor, and emitter as binary glTF with skins enabled and Y up.
Include the separate Tread mesh for Brute. Godot drives the rigid bones and animates the treads.
