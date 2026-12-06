# Scavenge artwork

The first-person scene uses painted artwork, regional terrain materials, and the same map cells as
the run simulation. The [manifest](prompts.json) records the built-in ImageGen prompts and references.

- **Arc Pistol.** The front aperture and rear sight are registered on the [three-quarter sprite](arc-pistol-v3.png). The
  viewmodel pivots around the crosshair, and the tracer connects the aperture to the world impact.
- **Enemy projectiles.** A faceted slug and tapered wake follow the simulated projectile. The
  color follows the attacker's emitter, and the impact spray lands on the survivor or the rock.
- **Hostiles.** The 3D chassis share designs with the tower-defense enemies. Wild companions use
  the painted species art.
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
- **Canyon.** The two geology and distant ridge atlases follow the board class
  order. The first holds Alkali, Earth, Metals, and Metalloid. The second holds Lattice, Halogen,
  Noble, and Radioactive. Regional dressing uses a separate seeded random stream.
- **Survey equipment.** The atlas holds the wreck, extraction beacon, cache, and medkit in reading order.

The Blender files have an export collection and a hidden collection with individual castings and
panels. Export the selected rig, armor, and emitter as binary glTF with skins enabled and Y up.
Include the separate Tread mesh for Brute. Godot drives the rigid bones and animates the treads.
