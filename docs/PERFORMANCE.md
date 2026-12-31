# Browser performance

The release build opens The Crossing. Test movement, pointer capture, recruitment and combat in the exported game. Desktop and headless Godot runs miss WebGL shader compilation and browser input stalls.

## Release checks

Build the [shared site](WEB_DEPLOYMENT.md) and run these checks in headless Chrome on the media server’s GPU. Each command uses a fresh browser profile.

```sh
node tools/web/browser_bench.mjs stages --combat
node tools/web/browser_bench.mjs stages --combat --squad
node tools/web/browser_bench.mjs stages --combat --squad=16
node tools/web/browser_bench.mjs split
```

The first check pauses and resumes, recruits a companion, reloads, then measures movement and aimed fire. The `--squad` variant verifies recruitment first, then replaces the checkpoint in its temporary Chrome profile with seven clears, three plating upgrades, a Storm Coil and two ground and two flying companions. It times the reload into Skyfall’s shop and samples frame times while running toward the first pack, turning, aiming, firing and strafing.

Use `--squad=16` to load Glowfall with four late recruits, visit both companion pages and fight the first pack. The benchmark reads the current mode, travel distance, shot clock and zoom from the running game. It rejects a paused screen even if the browser reports pointer lock.

The `split` check verifies that Chain Reaction’s guest save survives a Crossing recruitment. All checks use `export/site` by default. Add `--site=https://vanillak.games` to test the deployed site. The browser blocks API requests so tests cannot upload changes.

Use `--cpu=4` to throttle the CPU. Add `--trace-shaders` to log program links over 6 ms during loading and all links after the stage is ready. Compare link timestamps with long tasks in the combat sample. Run timed checks separately from other benchmarks so CPU and GPU contention do not skew the results.

## Reading a combat sample

`CROSSING COMBAT` reports frame times in milliseconds. Compare the median, the 95th percentile and the slowest frame. The `aimed_p95_ms` and `aimed_max_ms` fields cover the part of the run after right-click. A slow aimed frame can be easy to miss in a whole-run average. With shader tracing enabled, the check fails if a program link takes more than 50 ms during combat.

Record the build, GPU, viewport size, CPU throttle and whether the player had a squad. Compare runs on the same hardware and use a fresh profile for each. Driver caches can survive a browser restart. Add `--captures=DIR` to collect screenshots outside the timing window. Create the output directory first.

## Manual checks

Start a stage, press Esc to open the map and press it again to resume. Move, turn into cover and aim through a gap. Check the reticle and shot path as you release aim. Repeat with a full squad and watch for a companion blocking the target. Also check the first turn after recruiting a new companion and the first shot after changing weapons in the shop.
