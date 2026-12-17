# Browser performance

The release build loads screens and their dependencies in slices. Portrait framing is generated offline; the guide constructs only nearby rows. Tower-defense trails use textured geometry, and TD enemies share one mineral sprite atlas. Scavenge rehearses its first draws before enabling Set Out. Navigating away suspends preparation; cancelling navigation restores it without spending cells or changing the saved squad.

## Reproducible checks

Pass development flags after `--`:

- `--trace-performance`: record phase timings during manual play.
- `--navigation-performance`: exercise cancellation, guide scrolling, stage payment, settings pause, 100 mixed TD enemies with friendly attacks, the same crowd carrying native traits over 30 fallout patches (`td.crowd_traits`), background loading of the defense sound, and Scavenge entry/combat. Uses an in-memory save.
- `--navigation-performance --navigation-menu-only`: stop before combat and field preparation.
- `--scavenge-performance --perf-chapters=2,14`: measure preparation, first playable frames, and combat for the two chapters.
- `--perf-web-warmup`: additionally exercise browser preparation on the native renderer. This validates control flow, not browser performance.
- `--presentation-test=/tmp/towers-preparation-check --preparation-only`: verify pause, resume and cancellation of preparation callbacks.

Before export, build.py verifies `tools/art/portrait_bounds.py --check` and `tools/performance_resources.py --check`. Regenerate the corresponding data whenever source art framing or preload dependencies change.

## Browser benchmark

Desktop and headless runs miss WebGL shader compiles and browser input stalls. Before a deploy,
run the exported build in headless Chrome on the media server's GPU, each mode in a fresh profile:

```sh
node tools/web/browser_bench.mjs scavenge --chapters=1,2,14  # field preparation, first frames and combat
node tools/web/browser_bench.mjs nav                         # every screen, with the navigation checks
node tools/web/browser_bench.mjs input                       # camp, Set Out, pointer lock, walking and turning
```

It serves `export/site` the way the Worker does (`--site=https://vanillak.games` tests the live site
instead; requests to `/api/` are refused, so nothing is uploaded). `--cpu=4` throttles the CPU, and
`--trace-shaders` logs each WebGL program link over 6 ms with its defines. A mode fails on a script
error, a failed navigation check or not finishing; `input` also fails on a long task or a frame over
100 ms while walking and turning. `scavenge` and `nav` quit the game when they finish, and Godot's
audio shutdown can then throw a `currentTime` TypeError; errors after completion are printed and
ignored.

`TIMING` records separate script/resource loads, screen construction, shader realization, preparation draws and gameplay. `PHASES` splits update, draw and time between frames. Assess preparation duration alongside playable-frame latency: moving a stall before Set Out does not make loading responsive.

## Scavenge movement and browser lighting

Run `godot --headless --fixed-fps 60 --script tools/playtest/third_person.gd`
to check a close pass and a turn along cover. The test compares successive
camera directions and offsets from the moving player. A consistent frame
rate alone missed an 82° turn in one frame on seed 198. The two chapter
routes in `tools/playtest/scavenge_chapters.gd` also check the aim point
and sight line throughout play.

In a fresh browser, run `--scavenge-performance --perf-chapters=1,2,14`.
Keep the same tab through all three fields. The first field picks sun
shadows and ambient occlusion for the session. Resolution and antialiasing
can recover independently. Switching lighting after recovery used to force
WebGL to compile fresh programs when the player first turned past cover.
Check the first field as well as the return to full resolution. The
navigation test forces a slow first load and checks lighting after recovery.

On the media server in Chrome at 1280×720 with a GeForce RTX 3060, one
release candidate run started at 640×360 and returned to 1280×720 for
chapters 2 and 14. There was one frame over 50 ms in 2,700 sampled frames,
57 ms at the start of chapter 1. The last two fields took 4.2 and 4.1
seconds to prepare. The first took 14.5 seconds. Times exclude the initial
game download and depend on browser and driver caches.

Also click Set Out from camp and check pointer lock before walking and
turning. Chrome can pause briefly while taking the mouse. In one run the
first frame interval was 217 ms and the following movement sample averaged
60 FPS. The scripted chapter test runs without a click and misses this step.

## December 15, 2026 Scavenge checks

The first enabled Set Out button emits `scavenge.ready` with times in seconds.
The total starts at the navigation request. Settings displays this breakdown
until the next completed entry or the end of the session. The test below used
a new browser session, an in-memory starter save, 250 ms in camp, region
`nw`, seed 198, Li as the companion, and Ti as the encounter. Both actors
had to be present and the simulation clock had to remain at zero.

Chrome ran at 960×540. Creature files were delayed by 300 ms plus their size
at the stated rate per request. Timing excludes the initial site and engine
download. These are individual runs against local release fixtures with an
automated entry script. The graphics driver can reuse shaders between runs.

The initial pass at `3fa60e0` reduced creature transfers and graphics setup.

| First visit | d8c9037 | 3fa60e0 |
| --- | ---: | ---: |
| Hardware graphics, 0.5 Mbit/s | 25.2 s | 14.1 s |
| Software graphics, 4× CPU slowdown, 1 Mbit/s | 26.5 s | 20.1 s |

The second condition used SwiftShader and CPU throttling from camp onward.
In the new build the field took 15.2 seconds after the armory opened. Both
creatures arrived during setup. The worst frame in the first 36 combat frames
was still 339 ms. Recheck play immediately after launch as well as time to
Set Out. Repeat visits can reuse the scene programs and both creature packs.

### Older hardware

The follow-up stopped drawing camp underneath the loading screen and started
monitoring frame pacing during the armory. Cancel restores the previous screen
and its keyboard focus. Before this change, drawing the loading screen over
camp consumed 7.1 of the 10.2 seconds spent opening the armory on this machine.

The same route ran in headless Chrome on an Intel Core i5-3570K under Linux
with SwiftShader and 0.5 Mbit/s per creature file. CPU throttling began in camp.
Each run used a separate browser session. The test invoked game navigation
directly, with pointer lock disabled. The table measures the complete wait
until Set Out first became available.

| Additional CPU slowdown | d8c9037 | With both changes |
| --- | ---: | ---: |
| None | 36.1 s | 18.2 s |
| 3.5× | 50.7 s | 27.8 s |
| 6× | 72.1 s | 37.9 s |

Under the heaviest slowdown the new build spent 14.7 s opening the armory
and 23.1 s preparing the field. The downloads overlapped this work. Both
creatures were present. The first run with no CPU throttle still had a
0.98 s combat frame on the software renderer. The measurements describe
these test conditions. A player's wait can differ with their hardware,
browser cache, downloads and encounter.

## December 12, 2026 validation

Staged browser build: `1f4268c8f26de4ed`; core download about 69.8 MiB. Desktop browser at 1280×720, temporary no-store preview served through SSH. Network duration is not a production benchmark. Fresh game loads do not guarantee an empty graphics-driver cache.

| Workload | Result |
| --- | --- |
| Automated navigation | 11 assertions passed |
| 100 TD enemies plus friendly attacks, 300 frames | p95 10.2 ms, max 10.4 ms, no frame ≥50 ms |
| FPS fire/turn, 240 frames | p95 10.4 ms, max 16.6 ms, no frame ≥50 ms |
| FPS chapters 2/14, 360 start + 540 combat frames each | about 120 FPS; maximum 25.9 ms; no frame ≥50 ms |
| Manual guide/category/scrolling | no browser long task ≥50 ms |
| Back during field preparation | returned to hub in 45.8 ms; no old preparation work resumed |
| Manual Set Out, pointer lock, firing/turning | no runtime errors or long tasks |

The final exported shader-preparation paths also passed native rendering checks. There were 47 focused navigation/UI/lifecycle checks, 59 web tests, four packaging tests, and passing exported unit/creature suites. Unit-suite shutdown still reports five ObjectDB instances; this is not evidence of active-session memory stability. Long sessions and weaker devices were not measured.

## Remaining loading stalls

Loading is not lag-free. The final manual startup had a 453 ms main-thread task; first hub and TD entry still had roughly 50–70 ms tasks. First Scavenge draws reached 159 ms in the chapter test. Chapter preparation took 5.559 and 2.993 seconds, including weapon selection.

An empty project using the exact browser engine still produced a 305 ms startup task. Separately, WebGL instrumentation showed repeated synchronous shader-status checks accumulating within a single draw. The pinned Godot source confirms that ShaderGLES3 initializes its internal variants synchronously; the WebGL path has no binary shader cache and no exposed asynchronous compilation setting. Game scripts can separate material submissions but cannot yield inside one driver compilation. Do not claim that prewarming eliminates this cost.

Engine reference: https://raw.githubusercontent.com/godotengine/godot/ed1daf0bf/drivers/gles3/shader_gles3.cpp (compile/link checks at 283–397, WebGL cache branch at 502–508, variant initialization at 649–661).

Automated entry may receive a pointer-lock rejection because it lacks a user gesture; manual clicking must be checked separately. One intermediate automated runner produced an engine audio error after quit. Final manual play had no errors.
