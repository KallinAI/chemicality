# Chemicality (v0.5)

Strange creatures. Eight cores. One way home.

A creature defense game about named, persistent elemental companions from the periodic table. Element
classes react with each other, and the campaign covers 49 stages around a crash site.

**118 elemental species, one for every element.** The [element roster](data/elements.json)
maps each species to its combat build. See the [bestiary](docs/BESTIARY.md) for creature kits and
[Designing creatures](docs/CREATURES.md) for the authoring guide and development squads.

All 358 forms have painted sprites. Common and Uncommon creatures evolve at levels 25, 50,
and 75. Rare and Legendary creatures gain strength in a single form, and every rarity can
reach level 100. The field guide previews each companion’s forms, attacks and active.

The original 32 builds have drawn attack cels. The expansion uses painted sprites animated by
Godot’s creature mesh. See the [artwork guide](assets/art/CREATURES.md) for the atlases and
generation prompts.

Eight painted biomes, illustrated enemies, a reactor and crashed survey ship, cinematic title
scenery, and a shaded planetary survey map surround the companions. All artwork ships in
`assets/art/`; the native game downloads nothing as it runs. The browser build fetches a
field creature's model when a Scavenge run needs it ([web deployment](docs/WEB_DEPLOYMENT.md)).
[Creature artwork and prompts](assets/art/CREATURES.md)
and [environment artwork](assets/art/README.md) document the built-in generation workflow.

## Play

Browser: **https://vanillak.games/chemicality/** (old `/towers/` links redirect here). The studio homepage is
**https://vanillak.games/**. See [web deployment](docs/WEB_DEPLOYMENT.md) for builds,
Cloudflare setup, and browser save behavior.

```sh
godot --path ~/Documents/towers
```

Or open Godot, choose **Import**, select `project.godot`, then press **F5**.
The window opens at the largest integer multiple of 640x360 that fits your screen.

### Controls

| Input | Action |
| --- | --- |
| Drag a reserve creature onto open ground | Snap to the grid and deploy it |
| Click a squad creature (or `1`-`8`), then open ground | Deploy without dragging |
| Settings (title menu or in-stage `...`) | Change online gameplay log sharing; pauses the stage |
| Click a deployed creature | Select it: range, stats, upgrade paths, targeting, active |
| `Space` | Start the next wave, or call it early for bonus Charge (this closes an open draft) |
| `Q` | Fire the selected creature's active ability |
| `T` / targeting button | Cycle targeting: first, last, strongest, weakest |
| `D` | Show or hide the field draft |
| `F` / top-bar buttons | Cycle speed 1x / 2x / 3x |
| `P` | Pause |
| `Esc` / right-click | Cancel selection |
| Hover an enemy | Its type, HP, armor, shield, traits, residues, and your squad's multipliers against it |

## How it plays

- **8 classes, unique creatures.** Each element group is a class. The class sets the element, type chart, reactions,
  and salvage. Each creature in it has its own attack, active and upgrades. Examples from the roster:
  - **Alkali:** Cinderkit, Brineback, Kettlehorn, and Sunbelly mix rapid sparks, salt artillery, close defense, and solar clusters.
  - **Transition:** armor-stripping Lodestone, chaining Coppercoil, elite hunter Anvilwing, and gold-gathering Auricrow.
  - **Halogen (F, Cl, Br, I):** acid.
  - **Noble:** Lanternray and Starwhale channel light, Dreamdrift controls crowds, and Miragefox fires at multiple targets.
  - **Earth (Mg, Ca, Sr, Ba; the alkaline earth metals):** slowing and stunning flares.
  - **Metalloid (B, Si, Ge, Sb):** support auras and target marks. Aura creatures share the XP of the creatures they boost.
  - **Carbon (graphite, fullerene, nanotube, diamond):** piercing shards.
  - **Radioactive (Th, U, Pu, Po):** radiation fields whose kills burst in chain reactions.
- **Elemental reactions.** Every direct hit leaves its element's residue on the enemy for 3s. Hitting it with an element
  that reacts triggers a named reaction. There are 12, listed in `data/reactions.json`, for example:
  - Alkali + Halogen: **Salt Burst**
  - Transition + Halogen: **Galvanic Corrosion**
  - Noble + Transition: **Plasma Arc**
  - Carbon + Radioactive: **Moderated Fission**
  - Metalloid + Earth: **Vitrify**

  The squad screen and the stage sidebar list the reactions your squad can trigger.
- **Upgrade paths.** Each creature has its own 2 paths of 4 tiers. One path can reach its tier-4 capstone; the other
  stops at tier 2. Costs rise per tier, so you can't max out every creature.
- **Field draft.** After every 3rd cleared wave (`draft_every`), 4 cards in their class's color, only ones that apply to
  your squad and none you've already seen this stage. Cards last the rest of the stage. Buy any number with Charge (each
  costs 15% more than the last), or reroll. The draft closes when the next wave starts. 48 cards in `cards.json`.
- **Open grid placement.** Drag reserve creatures onto any open ground on the 20 px grid. Each creature occupies a 2×2 footprint. Paths, the beacon and occupied footprints block placement. Invalid drops cost nothing. Vents and their bonuses have been removed.
- **Conditions.** Each run rolls weather-like modifiers (Acid Rain, Ion Storm, Swarm, Volatile Air and more). Harder wave
  sets roll more of them. The squad screen shows them before you launch.
- **Stage difficulty.** Enemy health, traits, waves and Charge scaling come from the stage and its region's wave set.
  Clearing other stages does not make old stages harder. Opening stages have gentler enemies every time you play them.
- **Squads of 8.** Bring up to 8 creatures into a stage (`bench_size` in `economy.json`). Each deploy costs more than the
  last, so the 7th and 8th are a real investment.
- **Leveling and forms.** XP needed grows slowly (0.8% per level), so a creature you field often reaches its second form
  around the end of the third region, its third around the end of the sixth, and its fourth in the last. Levels add damage,
  range and deploy cost with diminishing returns (`level_curve`): +21% damage at Lv 2, +43% at Lv 10, +60% at Lv 25,
  +76% at Lv 50, +87% at Lv 75, +96% at Lv 100.
- **Random starters.** A new game rolls 3 commons of different elements (at most one support creature and one
  late bloomer; rules in `machines.json`). The map suggests the region they counter best, and each region's opening stage has a gentler HP setting, so any trio can win its opener.
- **New creatures start at level 1** and level up at the normal XP rate.
- **Campaign: one region at a time.** Pick any of the 8 directions from the crash site. Once you clear a region's first
  stage you're committed: the other directions stay locked until you clear all six defenses and extract from the field chapter after 3B. Then pick the next.
  Cleared stages can always be replayed. Each region's stages, in order:
  - **1A, 1B:** openers with a Titan.
  - **2A:** a Warden guards the region's element core.
  - **2B:** a Titan.
  - **3A:** two lanes and a Warden.
  - **3B:** two lanes and a Behemoth. Beating it masters the class: +10% damage for that class's creatures, forever.

  Each region gets harder with how many regions you've already secured: `tier_waves` in `economy.json` gives the wave
  set for the 1st through 8th region (now ring-1 waves for regions 1-3, ring-2 for 4-6, ring-3 for 7-8). Within a
  region, `hp_mult` in `stages.json` rises from 1.0 to 1.45 toward the Behemoth. Securing all 8 regions unlocks
  **The Beacon**, the finale.
- **Campaign field missions.** Sixteen chapters follow your route through the regions. The surveyor’s rescue leads to courier interceptions, recording hunts, moving signal locks, numbered circuits and dash gates. Assaults require clearing enemy squads; uplink defenses require holding the marked area and defeating every wave. Enemies contest the upload, and leaving the area pauses it. Shorter routes connect objectives, while faster skitters, predictive crawler fire and mixed packs keep movement important. Body shots cannot permanently stagger light enemies; weak-point hits can still interrupt them. Most chapters end when you reach pickup with the job done. Complete the chapter after each Warden at 2A to reach 2B, and the chapter after each Behemoth at 3B to secure the region. The sixteenth chapter opens the Beacon finale.
- **Escape operations.** Restore the wreck's transmitter, protect the reply decoder and keep the final guidance uplink alive. Saboteurs attack machinery; interrupt their windups or intercept them up close. Face a damaged core within 2.6m without firing to repair it. Disabled equipment keeps its progress. Escort calibration and landing-survey sleds along marked routes, clearing blockages and releasing the landing sled's brake by shooting its gold latch. Power-routing missions let you choose slower, shielded charging or three-times-faster exposed charging by approaching and shooting the separate relay controls. Read **Brief** in the armory for the story context and full objectives.
- **The Echo Bed.** The second chapter enters a living mineral colony. Break its ringing filament, tune a western resonator for sheltered access or fracture the exposed entrance, recover an echo shard, and carry it to a portable analyser. Mineral membranes change physical cover and passages. The shard preserves a ship's evacuation call without establishing when it was transmitted; later salvaged logs supply that missing evidence.
- **FPS presentation and performance.** Cleaved mineral fans, hollow accretion colonies, scanned gravel and fractured geological creatures form an alien wilderness. Manufactured objects are crash wreckage and portable survival equipment. FPS creatures retain their combat hit regions and attack cues while using separate mineral anatomy. Sky lighting, atmospheric depth and contact occlusion accompany adaptive 3D resolution, which recovers after sustained headroom. Terrain hit tests reject distant sections before testing triangles. Browser exports omit superseded portraits, legacy hostile meshes and obsolete scenery models. See the [FPS art and encounter direction](docs/FPS_ART_DIRECTION.md).
- **Field companions.** Choose one of your named creatures at the Scavenge armory. It follows behind you and automatically fires at nearby, alerted enemies with a clear line of sight. You can still calm a wild creature and bring it home on the same run.
- **Wild creature discoveries.** Scavenge runs can reveal a creature. Common creatures live in their class's region,
  and local Uncommon creatures become eligible after two stages there. Rare and Legendary creatures can appear on
  any eligible outing. Sighting odds start at 20%, rise with dry extractions and cap at 50%. After a sighting, one quiet extraction resets the odds. Calm a creature and extract to meet it at camp, where you can name it and bring it along at
  level 1 or let it go. Pending reveals are saved until you decide.
- **Command center.** The planetary map sits beside the next mission, the region’s six defenses and two field chapters, local guide progress
  and your ready squad. Wreck Camp flies a pennant for each defense, displays recovered field equipment and powers its reactor with the cores you bring home. Select an exhibit or open **Camp record** to see what you earned. **Journal** holds the story and activity notes.
- **Field guide.** Every species by element, including its forms and attacks. Species you haven't met show as
  silhouettes. Region book icons show progress for local species.
- **Salvage.** Defeated natives still drop salvage of their element, but nothing spends it right now.

## Run logs

Every stage you play gets a run ID (for example `R-0007`). It's shown at the bottom-left of the map and on the results
screen; mention it when you give feedback. Logs are in
`~/Library/Application Support/Godot/app_userdata/Towers/runs/`. Each records the seed, region wave set, conditions and squad,
plus every action, reaction, leak and level-up, a summary for each wave, and the result. New runs replay exactly. Runs recorded before the removal of global difficulty scaling may diverge (the replay reports changed data):

```sh
godot --headless --path . -- --replay=R-0007                 # verify it reproduces
godot --path . -- --replay=R-0007 --shots=/tmp/r7            # watch it; screenshot each wave
```

## Tuning

Balance lives in `data/*.json`, with no code changes needed:

| File | Contents |
| --- | --- |
| `economy.json` | Charge, squad size, deploy costs and economy scaling, wave set per region (`tier_waves`), XP curve and level scaling, crits, cards, mastery |
| `creatures/*.json` | One file per creature: stats, attack, active, passives, upgrade paths, look ([guide](docs/CREATURES.md)) |
| `machines.json` | The starting creatures for a new game |
| `upgrades.json` | Upgrade tier costs and the one-capstone rule |
| `reactions.json` | The 12 reactions |
| `mutators.json` | Conditions, and how many each wave set's ring rolls |
| `cards.json` | Field draft cards |
| `enemies.json` | Enemy kinds (bosses: Titan, Warden, Behemoth, Colossus) and traits |
| `waves.json` | Wave sets for rings 1-3 and the finale, each with its `ring` and `hp_scale` |
| `stages.json` | Regions and all 49 stages: paths, lanes, unlock chain, boss, HP, and legacy creature rewards |
| `types.json` | The element chart |

## Tests

Run only what your change needs:

```sh
python3 tools/test.py                  # the suites affected by files changed since the last passing run
python3 tools/test.py unit creatures   # rules, creature validation, every building block, every creature
python3 tools/test.py creatures --creature=K   # one creature after editing data/creatures/K.json
python3 tools/test.py balance --ring=2 --squad=Na:30,Cu:30,Cl:30,Si:28,Ne:28,U:28,Fe:26,Li:26 --tier=3
python3 tools/test.py campaign         # the bot plays the campaign region by region, recruiting as it goes (~1.5 min)
python3 tools/test.py ui               # headless click-through playtest
godot --headless --fixed-fps 60 --script tools/playtest/scavenge_chapters.gd  # play and time all 16 FPS missions
godot --headless --script tools/playtest/scavenge_presentation.gd  # adaptive resolution and mission briefing behavior
godot --headless --fixed-fps 60 --script tools/playtest/scavenge_bench.gd  # CPU cost of deploying and of a frame in all 16, with state fingerprints
godot --headless --fixed-fps 60 --script tools/playtest/wild_packs.gd  # a field with a wild creature and a changed companion (docs/WEB_DEPLOYMENT.md runs it on the browser build's packs)
godot --resolution 1280x720 -- --scavenge-performance  # GPU frame pacing and deployment times for all 16
godot --resolution 1280x720 -- --scavenge-performance --perf-chapters=2,14  # selected fields only
godot --path . -- --presentation-test=/tmp/towers_presentation  # all 358 forms and 121 attacks
```

`balance` runs one Godot process per stage in parallel. Add `--log=1` to write bot run logs you can inspect.
Dev modes never touch your real save.

### Not yet (from the design doc)

Stacking (Compounds and Molecules), quirks, pair bonds, milestone abilities, the save export code, and audio.

Animation review capture (add `--review-class=alkali` to inspect a whole family): `godot --path . --fixed-fps 30 -- --drawn-review=/tmp/towers_drawn_review`.
