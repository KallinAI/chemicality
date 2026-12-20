# VanillaK Games deployment

The public homepage lives at **https://vanillak.games/**. The Godot game lives at
**https://vanillak.games/chemicality/**. Old `/towers` and `/towers/` links redirect here, preserving query strings. The source repository remains private.

## Build and deploy

Install Godot **4.7.2** and its matching standard export templates through the
editor's **Manage Export Templates** screen. The single-thread release uses the
[project's Web template](../tools/web/godot/README.md). Normal exports need no
compiler setup. Node 24 and Python 3 with Pillow are also used.

From the repository root:

```sh
npm ci --prefix web
python3 tools/web/build.py
python3 -m unittest discover -s tools/web -p 'test_*.py'
npm test --prefix web
python3 tools/web/deploy.py
```

The deploy helper reads the token from `~/.config/vanillak/cloudflare-deploy-token`
and passes it to Wrangler through its process environment. With `XDG_CONFIG_HOME`
set, it uses the `vanillak` directory under that location. Store the file with
mode `0600` inside a `0700` directory. Use `--token-file /path/to/private-token`
to select a different credential for one deployment.

The deployment token needs the following permissions.

- Account Settings: Read
- Workers Scripts: Edit
- D1: Edit (for private gameplay log storage)
- Zone: Read
- DNS: Edit
- Workers Routes: Edit

Limit account access to the personal Cloudflare account and zone access to the
two VanillaK domains. No registrar administration, R2, or billing permissions are
needed. Deployment stays on the existing Free plan. Run
`python3 tools/web/setup_logs.py --token-file /absolute/path/to/private-token`
once to create/bind the playtest database before the first deployment with uploads.

`--dry-run` on the deploy helper validates the bundles without publishing.
`--skip-export` on the build helper reassembles the website from the last export
when only the homepage changes. Godot shell or game changes require a full build.
`--bundle-wild` on the build helper keeps the wild creature models inside the game
pack instead of shipping them as separate packs (see below).

Full builds verify the baked portrait bounds and screen resource lists. After changing
creature atlases or evolution layouts, regenerate `data/portrait_bounds.json` with
`python3 tools/art/portrait_bounds.py`. After changing a screen's preload dependencies,
run `python3 tools/performance_resources.py`. These files let menus frame portraits
without reading pixels back from the GPU and prepare screen assets across frames.

## What ships

- `web/index.html`, `style.css`, and the existing game artwork form the homepage.
- The studio homepage uses the approved amber-K logo in `web/assets/brand/`.
  Its cream, cocoa, and amber palette is separate from the Chemicality game's own UI.
  Homepage-only changes can use `--skip-export`; they do not require a game export.
- `web/game-shell.html` is the full-page Godot loading screen. Godot substitutes
  its configuration during export; the build helper adds versioned asset paths.
- `export_presets.cfg` is generated from runtime scripts and the atlas names in
  creature JSON. Raw JSON is included explicitly because it is loaded with
  `FileAccess`. Unreferenced historical artwork, documentation, review videos,
  tools, dependencies, and credentials stay out of the game pack. Animated
  creatures ship their active animation atlas, not the superseded static portraits.
  Creatures without an animation atlas retain every painted form.
- A Scavenge run can show a lead, optional support and a wild encounter. All three use models from
  `assets/art/scavenge/field/wild-*.glb`. The models stay
  out of the game pack. The build helper writes each one as its own small pack in
  `export/site/chemicality/packs/`, named with a hash of its content, and lists
  them in the game pack as `data/wild_packs.json`. That file exists in the project
  only during the export and is ignored by Git. Packed scenes use the visible mesh
  to cast shadows so the browser only needs one copy of the geometry. The scene
  stores its path inside the pack so changing the build folder leaves the content
  hash intact. Camp starts fetching the equipped lead and support in parallel.
  Choosing a field starts the encounter download.
  The game verifies each pack against the hash in its name and loads it beside
  the game pack. SET OUT waits for them.
  A download gets 30 seconds, including one automatic retry. If the wild
  encounter fails to load, the run can proceed without it. Both selected fighters
  must load. If a pack fails, the briefing names the slot. Retry, change that
  companion or clear optional support. Running from source uses local models.
  `--bundle-wild` includes them in the game pack and skips separate downloads.
- `export/site/` contains the public files. `export/downloads.json` describes the
  two virtual game downloads. Both are ignored by Git.
- `web/worker.mjs` serves the large game files; regular assets are served directly
  by Cloudflare without running the Worker.
- Selective `assets.run_worker_first` routing must include `/chemicality/builds/*`, the legacy
  `/towers/builds/*`, the game redirect paths, and `/api/*`. The virtual `.pck` and `.wasm` URLs need the Worker before
  Static Assets can return a missing-file response.
- `/api/chemicality/runs` (and the legacy `/api/towers/runs` alias) accepts private playtest log uploads into D1. Browser retries,
  retention, opt-out, and authenticated retrieval are documented in
  [PLAYTEST_LOGS.md](PLAYTEST_LOGS.md).
- `/api/chemicality/daily` serves the daily defense board. `GET ?day=YYYY-MM-DD` returns the day's top 20 and the
  signed-in player's rank. `POST` takes a signed-in player's score for today or yesterday (UTC) and keeps their
  best. Scores live in `daily_scores` (`web/migrations/0005_daily.sql`, applied by the deploy helper) and are
  deleted after 60 days. The server only bounds the score; it does not replay the run.
- `web/redirect.mjs` sends `.com`, its `www` hostname, `www.vanillak.games`, and
  plain HTTP on the main domain to canonical HTTPS, preserving paths and queries.

The export is single threaded and uses WebGL 2. It does not require cross-origin
isolation or a service worker. Browser-only fractional scaling allows the fixed
game interface to fit the available window. Desktop scaling stays as configured
in the native game.

## Large files and cost

Cloudflare Static Assets permits [files up to 25 MiB](https://developers.cloudflare.com/workers/platform/limits/). The game pack and engine
exceed that before compression. The build helper compresses each, stores it in
content-addressed parts no larger than 16 MiB, and the Worker streams the parts as
one ordinary `.pck` or `.wasm` HTTP response. `encodeBody: "manual"` prevents
Cloudflare from compressing the gzip stream twice. The browser decompresses it
normally; no custom browser download protocol or paid storage is needed.

The creature packs are ordinary static assets under `/chemicality/packs/`. The
largest is under 2 MiB, well under the file limit, and Cloudflare serves them
without running the Worker. Only a request for a pack that is not there reaches
the Worker, as a miss. The build helper prints compressed transfer sizes.

After Set Out first becomes available, Settings shows the most recent Scavenge
wait in this session. Briefing covers opening the screen. Field includes setup
and graphics preparation. Creature wait measures the extra time spent waiting
for models after the field is ready. Overlapping work counts once. Closing the game clears
the measurements. No timing report is sent to the server.

The browser starts with a lighter 640×360 view without multisampling or sun
shadows if decoding bundled assets takes at least two seconds, or if the briefing
sustains fewer than 28 frames per second while surveying the field. Time spent
waiting for the network does not trigger this setting. Sustained fast frames
restore resolution and multisampling.
Sun shadows return on the next visit after recovery to avoid shader compilation
during combat.

The [Free plan's dynamic request allowance](https://developers.cloudflare.com/workers/platform/limits/) applies to the two virtual downloads,
redirects, and Worker-handled misses. Ordinary static asset requests are [free and
unlimited](https://developers.cloudflare.com/workers/static-assets/billing-and-limitations/). This is a free-tier deployment, with those request limits still in
effect; it does not automatically enable a paid plan.

Versioned filenames and immutable caches keep a game's files together. Subsequent
local builds retain earlier parts, creature packs and download entries so existing tabs can finish
loading during an update. A clean build on another machine starts with the latest
version only; an older tab may need a reload after that deployment.

## Domains

Both domains stay registered at Wix. Cloudflare is their DNS provider.

| Domain | Cloudflare nameservers |
| --- | --- |
| `vanillak.games` | `felicity.ns.cloudflare.com`, `june.ns.cloudflare.com` |
| `vanillak.com` | `jasper.ns.cloudflare.com`, `ulla.ns.cloudflare.com` |

Each registrar entry must use its own assigned pair. Cloudflare activation must
finish before that domain's public traffic can work. The `.com` Worker routes are
already deployed; changing the correct nameservers is a registrar-side step.

The root DNS records are proxied originless addresses used for Worker routes.
`www.vanillak.games` is bound directly to the redirect Worker as a Custom Domain.
This also avoids the previous Wix CNAME routing. A local snapshot of the original
DNS records is kept in `export/dns-before-first-deploy.json`.

The Workers account has the `vanillak-games.workers.dev` subdomain registered,
which Cloudflare requires before accepting cron schedules. Both deployed Workers
keep their `workers.dev` and preview URLs disabled; traffic uses the custom domains.

## Verification and saves

`python3 -m unittest discover -s tools/web -p 'test_*.py'` checks which creature
artwork enters the export. `npm test --prefix web` covers streaming reconstruction, cache validation, HEAD
requests, incomplete assets, rejected writes, and canonical redirects. The unit
and creature suites can also run from the exported pack:

```sh
godot --headless --path /tmp --main-pack "$PWD/export/web/towers/index.pck" -- --autotest --test=unit,creatures
```

With the wild models left out, the unit suite checks instead that the list in the
pack names a pack for every creature. To check that the packs are fetched and
built into a field, serve the built site and start the game from the exported pack
with the address of the packs:

```sh
python3 -m http.server 8123 --bind 127.0.0.1 --directory export/site &
godot --headless --fixed-fps 60 --path /tmp --main-pack "$PWD/export/web/towers/index.pck" \
  --script "$PWD/tools/playtest/wild_packs.gd" -- --wild-packs=http://127.0.0.1:8123/chemicality/packs/
```

That check runs outside a browser. After a deployment, also start one Scavenge
run in a browser and check that both selected companions appear.

Verify live downloads after deployment by decompressing the HTTP responses once
and comparing their hashes to the corresponding local `.pck` and `.wasm`. A
successful page request alone does not verify the game downloads.

The browser buffers the complete WebAssembly engine and checks its decoded size
and SHA-256 against the exported `fileHashes` before compilation. A partial or
corrupt response receives one fresh download attempt. The Godot module factory
uses buffered instantiation and propagates initialization failures to the loading
screen instead of leaving its promise pending. Check actual browser startup as
well as file hashes; the shell adapter targets the pinned Godot 4.7.2 export API.

Progress uses Godot's browser `user://` storage (IndexedDB). Saves belong to that
browser and origin; they do not synchronize with native saves, other browsers, or
devices. Clearing site data removes the browser save. The application adds no
accounts or multiplayer services. Cloudflare's zone settings can add a separate
analytics beacon to served HTML, independently of the site's source.

## Chemicality rename compatibility

The Godot project title, title screen, loading shell and homepage use Chemicality.
The original desktop user directory is pinned explicitly, including the lowercase
`godot` directory on Linux/BSD, so existing saves and run logs are still found.
Web keeps the same origin, `/userfs` IndexedDB mount, and the lowercase legacy
`godot/app_userdata/Towers` directory inside it. The existing localStorage
sharing preference and queued-run keys remain unchanged.

New builds and the sitemap use `/chemicality/`. The old game URLs redirect with
query strings intact, and the Worker still accepts old upload URLs and serves
previous immutable build/chunk URLs for already-open tabs. Export artifacts and
the private database keep their existing internal names. The rename does not move
the Git repository or replace its history.
