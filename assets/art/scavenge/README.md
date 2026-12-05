# Scavenge artwork

The first-person scene uses painted artwork, regional terrain materials, and the same map cells as
the run simulation. The [manifest](prompts.json) records the built-in ImageGen prompts and references.

- **Arc Pistol.** The front aperture and rear sight are registered on the rear-view sprite. The
  viewmodel pivots around the crosshair, and the tracer connects the aperture to the world impact.
- **Hostiles.** Crawler, skitter, brute, and guardian each have a six-cel atlas. Cels in reading order
  show rest, two stride poses, wind-up, strike, and stagger. All share a 240-pixel cell and a
  222-pixel ground line. Wild companions use their species’ existing painted sprites.
- **Canyon.** The two geology, mineral growth, and distant ridge atlases follow the board class
  order. The first holds Alkali, Earth, Metals, and Metalloid. The second holds Lattice, Halogen,
  Noble, and Radioactive. Regional dressing uses a separate seeded random stream.
- **Survey equipment.** The atlas holds the wreck, extraction beacon, cache, and medkit in reading order.
