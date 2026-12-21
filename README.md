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
| `M` / Move button, then open ground | Move the selected creature for 35% of a deploy; it keeps its upgrades and needs 1.5s to settle |
| `T` / targeting button | Cycle targeting: first, last, strongest, weakest |
| `D` | Show or hide the field draft |
| `F` / top-bar buttons in defense | Cycle speed 1x / 2x / 3x |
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
- **Native traits.** Each region's own natives carry one trait tied to their element (`natives` in `enemies.json`):
  Volatile (alkali) dazes creatures beside it when it dies, Flaring (earth) speeds up at low health, Tempered
  (transition) caps any single hit at 40% of its health, Jamming (metalloid) silences actives and auras beside it,
  Bonded (carbon) takes less damage in pairs, Shrouded (halogen) shrugs off long-range hits, Inert (noble) ignores
  slows and stuns, and Irradiating (radioactive) leaves fallout that slows attacks. Traits start a few waves in, once the squad is out, and slightly
  earlier on later wave sets. A save's first region has none: its squad is still three creatures.
  Hover a native to read its trait.
- **Boss mechanics.** The Titan stomps and dazes creatures near it, the Warden rallies a pack at 66% and 33% health,
  the Behemoth charges at 75%, 50% and 25%, and the Colossus sieges the creature that has hurt it most. Each warns
  before it lands, so moving a creature or holding an active answers it (`bosses` in `enemies.json`). Bosses in a
  save's first region keep to walking. A boss that reaches the reactor damages it by the share of health it has
  left: a Warden down to a fifth of its health costs 3 of the reactor's 20, an untouched one its full 12.
- **Pressures.** After your first clear, the squad screen offers optional harder conditions (tougher or faster
  natives, plating, regeneration, a cracked reactor, extra elite affixes). Each one adds XP and salvage for that run,
  and the screen keeps your best count per stage (`pressures` in `mutators.json`).
- **Daily defense.** After your first clear, open it from camp or the title menu. Everyone gets the same stage,
  eight creatures at a fixed level and one pressure each UTC day. The first two creatures counter the local
  element. You can deploy three before the first wave. Daily enemies have a cap on the map's health multiplier,
  and campaign modifiers stay off. Try again for free to improve your score from waves held, core health,
  unspent Charge and pace. The daily grants no XP, salvage or cells. Signed-in browser players share a board
  for the day (`daily` in `economy.json`).
- **Defense sound.** Reactions, leaks, elite and boss arrivals, boss warnings, the draft and wave results each have
  a cue. Settings has a Defense sound switch. `godot --headless --script tools/defense_audio/bake_sounds.gd`
  rebuilds `assets/audio/defense.res` after changing a cue.
- **Stage difficulty.** Enemy health, traits, waves and Charge scaling come from the stage and its region's wave set.
  Clearing other stages does not make old stages harder. Opening stages have gentler enemies every time you play them.
- **Squads of 8.** Bring up to 8 creatures into a stage (`bench_size` in `economy.json`). Each deploy costs more than the
  last, so the 7th and 8th are a real investment.
- **Leveling and forms.** XP needed grows slowly (0.8% per level), so a creature you field often reaches its second form
  around the end of the third region, its third around the end of the sixth, and its fourth in the last. Levels add damage,
  range and deploy cost with diminishing returns (`level_curve`): +21% damage at Lv 2, +43% at Lv 10, +60% at Lv 25,
  +76% at Lv 50, +87% at Lv 75, +96% at Lv 100.
- **Crash landing.** Name the three creatures on the ridge and take the controls. Follow the trail to the power pack,
  walk over it, then stay by the field radio until it comes online. Camp opens with every region available.
- **Random starters.** Each new game gives you three common creatures of different elements, including a pair that can
  trigger a reaction. Place that pair where both can hit the same enemy. The pool in `machines.json` allows at most one
  support creature and one late bloomer. The map suggests the region your squad counters best.
- **New creatures start at level 1** and level up at the normal XP rate.
- **One region at a time.** Pick any of the 8 directions from the crash site. Once you clear a region's first
  stage you're committed: the other directions stay locked until you clear all six defenses and extract from the field chapter after 3B. Then pick the next.
  Cleared stages can always be replayed. Each region's stages, in order:
  - **1A, 1B:** openers with a Titan.
  - **2A:** a Warden guards the region's element core.
  - **2B:** a Titan.
  - **3A:** two lanes and a Warden.
  - **3B:** two lanes and a Behemoth. Beating it masters the class: +10% damage for that class's creatures, forever.

  Each region gets harder with how many regions you've already secured: `tier_waves` in `economy.json` gives the wave
  set for the 1st through 8th region (now ring-1 waves for regions 1-3, ring-2 for 4-6, ring-3 for 7-8), and `tier_hp`
  adds a health step for each region so that no two regions in a row are equally tough. Within a
  region, `hp_mult` in `stages.json` rises from 0.8 to 1.45 toward the Behemoth. The opening defense lasts eight
  waves. Other Titan patrols last 12, 15 or 17 waves and grant extra XP on victory to prepare the squad for full-length boss fights. Securing all 8 regions unlocks
  **The Beacon**, the finale.
- **Campaign field missions.** Sixteen chapters follow your route through the regions. The surveyor’s rescue leads to courier interceptions, recording hunts, moving signal locks, numbered circuits and dash gates. Clear the guards to take mission equipment. You can outrun pursuers during deliveries. Uplink defenses require holding the marked area and defeating every wave. Enemies contest the upload, and leaving the area pauses it. Shorter routes connect objectives, while faster skitters, predictive crawler fire and mixed packs keep movement important. Body hits cannot permanently stagger light enemies. Weak-point hits can still interrupt them. Most chapters end when you reach pickup with the job done. The opening defense reveals Mara's signal. Bring her home before 1B. In the other seven regions, the first field chapter follows the Warden at 2A. Complete the second chapter after 3B to secure each region. The sixteenth chapter opens the Beacon finale.
- **Shardwings.** Watch for a turquoise wing fan and a rising double call. Sidestep when the amber eye flares, then turn to catch the low climb. Your companion tracks them in the air. After the opening defense, small flocks bank through bends and dive along the lane. Every tower can hit them.
- **Following the signal.** The camp, map and field briefing explain why the next assignment matters. Radio calls connect each field mission to the defense that unlocks it. In the field, watch your companion and the taps above the objective. The flight recorder and landing survey play on the chapter reports. The journal keeps the full account. The first Beacon victory plays a short departure that you can skip with Enter or Esc.
- **Reactor cells.** Your first extraction from each chapter restores enough reserve for two standard patrols in that region, or the Beacon after chapter 16. This is in addition to the cells you collect. A replay only banks what you collect. Losing a paid defense refunds at least 60% of the stake, rising to a full refund on the last wave.
- **Escape operations.** Restore the wreck's transmitter, protect the reply decoder and keep the final guidance uplink alive. Saboteurs attack machinery. Intercept them or interrupt their windups. Stay within 6 m of cleared equipment and your companion repairs it. Disabled equipment keeps its progress. Escort calibration and landing-survey sleds along marked routes, clearing blockages and directing your companion to strike the gold latch on the landing sled's brake. Power-routing missions let you choose slower, shielded charging or three-times-faster exposed charging by approaching and targeting the separate relay controls. Select **Brief** before you set out for the story context and full objectives.
- **The Echo Bed.** Silence the ringing filament. Stand beside the wild caller to earn its trust and open two passages without waking the flank guards. You can also tune the western resonator for shelter or fracture the front seam. Carry the echo shard to the north analyser and extract to bring the caller home. In Final Handshake, stay within 6 m of the working uplink. Your companion sings to the creatures at camp. Their reply shields it for six seconds while you stay close.
- **The planet.** Copper arches grow in Rust Hollow, salt ribs span the flats and suspended colonies trail filaments into Brine Marsh. Each region has its own ground, light, silhouettes and sound. The taps you hear on the hull return at the ridge, at camp and at lift-off.
- **Field camera.** Field runs stay over the survivor’s shoulder, including when zooming or moving through tight spaces. The camera slides along cover and eases back out when a creature passes close to the survivor. The shoulder crystal lights up when a companion attacks. First-person play is temporarily disabled.
- **Heavy field enemies.** The Brute rushes after two hits and rolls forward into its swipe. Dodge across its path. The Titan leads a steady strafe during its warning, then commits to the marked lane. Change direction once the lane locks or dash clear.
- **FPS presentation and performance.** Cleaved mineral fans, hollow accretion colonies, scanned gravel and fractured geological creatures form an alien wilderness. Manufactured objects are crash wreckage and portable survival equipment. The four shared enemy species use the same mineral anatomy in both modes. The [tower defense atlas](docs/TD_ENEMY_ART.md) captures each moving body from eight angles. Sky lighting, atmospheric depth and contact occlusion accompany adaptive 3D resolution, which recovers after sustained headroom. Terrain hit tests reject distant sections before testing triangles. Browser exports omit superseded portraits, legacy hostile meshes and obsolete scenery models. See the [FPS art and encounter direction](docs/FPS_ART_DIRECTION.md).
- **Companion combat.** Pick a lead in the Scavenge briefing. Add a second companion under **Support** or choose **Go solo**. Selecting your support as lead swaps their roles. Your team is remembered after the run. The opening crash stays solo. Left-click to fire the Arc Pistol and direct the lead’s special at the same target. Hold to repeat each as it becomes ready. The pistol cools between bursts and vents automatically when full. Your lead keeps attacking while the pistol vents. The bar under the attack name refills with the ring around the crosshair. A message names the attack when it launches or tells you when the lead needs a clear shot. Hold right-click to focus. Move with WASD and dash with Space. Your lead moves closer if blocked. Direct it at marked equipment the same way you target enemies. Support independently fires at nearby awake enemies within 12 m, even while you aim. Both need a clear shot. Only the lead uses its field skill, works on equipment and takes bond pad upgrades.
- **Pilot reactions.** The pilot waves back when your companion checks in, thanks them for healing or protection, and cheers after a takedown or level-up. Hold focus to hide the speech bubble. Gestures leave aiming and movement under your control.
- **Field XP.** Each defeated enemy grants its usual XP once. Solo, the lead earns it all. In a pair, XP is split in proportion to each companion’s damage to health and shields, with at least 1 XP each. If the pistol deals all the damage, both share the reward evenly. When one reaches the level cap, the other earns the entire reward. Both XP bars update in combat and leveling increases damage immediately. The report shows each share. Even if you fall or turn back, you keep the XP. Bond pad upgrades reset between outings.
- **Field attacks.** Metals and Metalloid companions use Spark Arc to chain lightning between enemies. Lattice and Earth use Crystal Strike for heavy hits and knockback. Noble and Halogen use Star Pulse for rapid attacks. Alkali and Radioactive use Ember Bloom to strike a group, even when you aim at the ground between them. Step onto the first bond pad to upgrade the attack for this outing. Reach the second before time runs out to upgrade it again.
- **Field companions.** Greet your lead at camp to see who it helped bring home. Quick creatures bounce twice when they answer, while heavier companions dip their heads. In the field your companion notices nearby wild creatures and looks back when you stop. It runs ahead on the left, follows in tight passages and stays visible beside the survivor. You can see its pulses reach enemies and damaged equipment. It marks your path, helps befriend wild creatures twice as fast, boosts the surveyor’s radio and repairs uncontested equipment within sight and 6 m. Skills trigger automatically. Running triggers Rush (Alkali and Lattice), taking a hit triggers Guard (Earth and Metals), losing 16 HP triggers Mend (Metalloid and Halogen) and nearby threats trigger Stillness (Noble and Radioactive). Earning a wild creature’s trust refreshes the skill after its current effect ends and cuts the cooldown from 18 to 12 seconds for the rest of that outing.
- **Wild creature discoveries.** Scavenge runs can reveal a creature. Common creatures live in their class's region,
  and local Uncommon creatures become eligible after two stages there. Rare and Legendary creatures can appear on
  ordinary outings. Story sightings start at 20% and rise to 50% after dry extractions. Supply trips have a 55% chance, with a local encounter guaranteed in a region where you have cleared a defense and have yet to meet any resident. After a sighting, one quiet extraction comes first. The Echo Bed's caller is always present on the first playthrough. Calm a creature and extract to meet it at camp, where you can name it and bring it along at
  level 1 or let it go. Pending reveals are saved until you decide.
- **Wreck Camp.** Use the ship to open the survey map, the radio to read your journal and the reactor to inspect your camp record. The launch button shows the next assignment. Mara pitches her shelter after the rescue. Your squad gathers by the fire as the ship gains power, recovered instruments accumulate and the Beacon comes online.
- **Field guide.** Every species by element, including its forms and attacks. Species you haven't met show as
  silhouettes. Region book icons show progress for local species.
- **Salvage.** Defeated natives drop salvage of their element. A stage you have already cleared can be replayed for
  its region's salvage instead of reactor cells (the launch button reads REPLAY), so farming a stage doesn't need a
  scavenge run first. A lost replay refunds salvage on the same scale as cells (`stage_cost.salvage` in `scavenge.json`).

## Run logs

Every stage you play gets a run ID (for example `R-0007`). It's shown at the bottom-left of the map and on the results
screen; mention it when you give feedback. Logs are in
`~/Library/Application Support/Godot/app_userdata/Towers/runs/`. Each records the seed, region wave set, conditions and squad,
plus every action, reaction, leak and level-up, a summary for each wave, and the result. New runs replay exactly. Runs recorded before the removal of global difficulty scaling may diverge (the replay reports changed data):

```sh
godot --headless --path . -- --replay=R-0007                 # verify it reproduces
godot --path . -- --replay=R-0007 --shots=/tmp/r7            # watch it; screenshot each wave
```

Shared browser logs can be summarised by stage: win rate, the wave where losses end, and creature and card pick rates.
See [playtest logs](docs/PLAYTEST_LOGS.md).

## Tuning

Balance lives in `data/*.json`, with no code changes needed:

| File | Contents |
| --- | --- |
| `economy.json` | Charge, squad size, deploy and move costs and economy scaling, wave set and health step per region (`tier_waves`, `tier_hp`), XP curve and level scaling, crits, cards, mastery, the daily defense |
| `creatures/*.json` | One file per creature: stats, attack, active, passives, upgrade paths, look ([guide](docs/CREATURES.md)) |
| `machines.json` | The starting creatures for a new game |
| `upgrades.json` | Upgrade tier costs and the one-capstone rule |
| `reactions.json` | The 12 reactions |
| `mutators.json` | Conditions, how many each wave set's ring rolls, and the optional pressures |
| `cards.json` | Field draft cards |
| `enemies.json` | Enemy kinds (bosses: Titan, Warden, Behemoth, Colossus), traits, each region's native trait and each boss's mechanic |
| `waves.json` | Wave sets for rings 1-3 and the finale, each with its `ring` and `hp_scale` |
| `stages.json` | Regions and all 49 stages: paths, lanes, unlock chain, boss, HP, and legacy creature rewards |
| `types.json` | The element chart |
| `scavenge.json` | Field runs, and what a defense costs in cells or, for a cleared stage, salvage (`stage_cost`) |

## Tests

Run only what your change needs:

```sh
python3 tools/test.py                  # the suites affected by files changed since the last passing run
python3 tools/test.py unit creatures   # rules, creature validation, every building block, every creature
python3 tools/test.py creatures --creature=K   # one creature after editing data/creatures/K.json
python3 tools/test.py balance --ring=2 --squad=Na:30,Cu:30,Cl:30,Si:28,Ne:28,U:28,Fe:26,Li:26 --tier=3
python3 tools/test.py campaign         # play all 49 defenses and 16 field chapters, recruiting and paying for each attempt
python3 tools/test.py ui               # headless click-through playtest
python3 tools/test.py campaign --tier-hp=1,1.05,1.1,1,1.05,1.1,1,1.05   # try other per-region health steps
python3 tools/balance/lab.py run --positions positions.json --plan natural --out natural.jsonl  # bot difficulty from real squads on fixed seeds (docs/BALANCE_LAB.md)
python3 tools/balance/lab.py check --out /tmp/check  # test the difficulty targets in tools/balance/targets.json (about 35 min)
godot --headless --path . --script tools/balance/daily_sweep.gd -- --days=32  # whether each day's issued squad can clear its daily
node tools/web/browser_bench.mjs input  # the browser build in Chrome: Set Out, pointer lock, walking and turning (docs/PERFORMANCE.md)
godot --headless --fixed-fps 60 --script tools/playtest/third_person.gd  # field camera, cover, cockpit and companion commands
godot --headless --script tools/playtest/shardwing_fps.gd  # flight, aiming, dodge and recovery
godot --headless --script tools/playtest/shardwing_td.gd   # wave composition, movement and targeting
godot --headless --fixed-fps 60 --script tools/playtest/scavenge_chapters.gd  # play and time all 16 field missions
godot --headless --fixed-fps 60 --script tools/playtest/scavenge_chapters.gd -- --duo  # verify both companions’ saved XP through the campaign
godot --headless --fixed-fps 60 --script tools/playtest/scavenge_chapters.gd -- --first-person  # exercise the disabled camera in a test run
godot --headless --fixed-fps 60 --script tools/playtest/scavenge_chapters.gd -- --trail --alternate  # check the reverse route in third person, captions, camp returns and first Beacon departure
godot --headless --script tools/playtest/field_pacing.gd -- 8  # eight seeded first attempts per chapter
godot --headless --script tools/playtest/field_pacing.gd -- 4 --direct --turn-limit --reaction  # skip pad detours and allow time to react
godot --headless --script tools/playtest/scavenge_presentation.gd  # adaptive resolution and mission briefing behavior
godot --headless --fixed-fps 60 --script tools/playtest/scavenge_bench.gd  # CPU cost of deploying and of a frame in all 16, with state fingerprints
godot --headless --fixed-fps 60 --script tools/playtest/wild_packs.gd  # a field with a wild creature and a changed companion (docs/WEB_DEPLOYMENT.md runs it on the browser build's packs)
godot --resolution 1280x720 -- --scavenge-performance  # GPU frame pacing and deployment times for all 16
godot --resolution 1280x720 -- --scavenge-performance --perf-chapters=2,14  # selected fields only
godot --path . -- --presentation-test=/tmp/towers_presentation  # all 358 forms and 121 attacks
```

`balance` runs one Godot process per stage in parallel. Add `--log=1` to write bot run logs you can inspect.
The campaign bot plays every stage on a fresh seed, so one run can lose a stage five times that the next run clears
at once. Judge a balance change from three or four campaign runs, not one, or replay the same battles before and
after with the [difficulty lab](docs/BALANCE_LAB.md).
Dev modes never touch your real save.

### Not yet (from the design doc)

Stacking (Compounds and Molecules), quirks, pair bonds, milestone abilities, the save export code, and defense music.

Animation review capture (add `--review-class=alkali` to inspect a whole family): `godot --path . --fixed-fps 30 -- --drawn-review=/tmp/towers_drawn_review`.
