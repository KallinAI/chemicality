# Browser performance

The release build loads screens and their dependencies in slices. Portrait framing is generated offline; the guide constructs only nearby rows. Tower-defense trails use textured geometry, and TD enemies share one mineral sprite atlas. Scavenge rehearses its first draws before enabling Set Out. Navigating away suspends preparation; cancelling navigation restores it without spending cells or changing the saved squad.

## Reproducible checks

Pass development flags after `--`:

- `--trace-performance`: record phase timings during manual play.
- `--navigation-performance`: exercise cancellation, guide scrolling, stage payment, settings pause, 100 mixed TD enemies with friendly attacks, and Scavenge entry/combat. Uses an in-memory save.
- `--navigation-performance --navigation-menu-only`: stop before combat and field preparation.
- `--scavenge-performance --perf-chapters=2,14`: measure preparation, first playable frames, and combat for the two chapters.
- `--perf-web-warmup`: additionally exercise browser preparation on the native renderer. This validates control flow, not browser performance.
- `--presentation-test=/tmp/towers-preparation-check --preparation-only`: verify pause, resume and cancellation of preparation callbacks.

Before export, build.py verifies `tools/art/portrait_bounds.py --check` and `tools/performance_resources.py --check`. Regenerate the corresponding data whenever source art framing or preload dependencies change.

`TIMING` records separate script/resource loads, screen construction, shader realization, preparation draws and gameplay. `PHASES` splits update, draw and time between frames. Assess preparation duration alongside playable-frame latency: moving a stall before Set Out does not make loading responsive.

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

| First visit | d8c9037 | With changes |
| --- | ---: | ---: |
| Hardware graphics, 0.5 Mbit/s | 25.2 s | 14.1 s |
| Software graphics, 4× CPU slowdown, 1 Mbit/s | 26.5 s | 20.1 s |

The second condition used SwiftShader and CPU throttling from camp onward.
In the new build the field took 15.2 seconds after the armory opened. Both
creatures arrived during setup. The worst frame in the first 36 combat frames
was still 339 ms. Recheck play immediately after launch as well as time to
Set Out. Repeat visits can reuse the scene programs and both creature packs.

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
