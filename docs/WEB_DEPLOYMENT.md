# VanillaK Games deployment

[Chemicality](https://vanillak.games/chemicality/) and [Chain Reaction](https://vanillak.games/chain-reaction/) have separate Godot projects. This repository owns the [homepage](https://vanillak.games/), shared authentication, Worker, migrations and static asset packaging. Old `/towers` and `/towers/` links go to Chain Reaction with the query string intact.

## Build and deploy

Use Godot 4.7.2 with the matching export templates, Python 3 with Pillow and Node 24 or newer. Both projects include a single-threaded [Web template](../tools/web/godot/README.md). From the Chemicality root with the other checkout at `../chain-reaction`, run the following on the media server.

```sh
npm ci --prefix web
python3 ../chain-reaction/tools/web/build.py
python3 tools/web/build.py
python3 -m unittest discover -s tools/web -p 'test_*.py'
npm test --prefix web
node tools/web/browser_bench.mjs split
node tools/web/browser_bench.mjs input
python3 tools/web/deploy.py --dry-run
python3 tools/web/deploy.py
node tools/web/browser_bench.mjs split --site=https://vanillak.games
```

Use `--defense-export PATH` when the Chain Reaction web export is elsewhere. `--skip-export` assembles the site from existing exports. `--export-only` exports only Chemicality. `--bundle-wild` embeds all field models. For release, keep the separate model packs and existing `export/site` and `export/downloads.json` so older tabs can continue loading.

The deployment helper reads `~/.config/vanillak/cloudflare-deploy-token` or a file given with `--token-file`. Keep credentials out of source and the site. A live deploy snapshots DNS locally, applies D1 migrations, then publishes the main Worker and the domain redirect Worker. Dry runs omit database and DNS changes.

## Saves and scores

The VanillaK login and username are shared. The Google callback and email link carry an allowlisted game ID so the sign-in returns to the right game. Each title remembers its own session, pending uploads, base revision and sync code. The browser exports give Godot separate IndexedDB databases. A shared database could cause one tab’s filesystem sync to remove files from the other game.

| Game | API root | Account save pointer |
| --- | --- | --- |
| Chemicality | `/api/v2/chemicality` | `expedition_save_key` |
| Chain Reaction | `/api/v2/chain-reaction` | `chain_save_key` |
| Original combined build | `/api/chemicality` | `save_key` |

`/save` accepts saves only for the requested game. Each game has a separate `/leaderboard`. Chemicality awards 250 points per unique mission. Chain Reaction scores stage depth, route and reactor health. Both award points for species and levels. Update `web/defense-scores.json` when stage IDs or point values change. Keep the shared species mapping in sync across repositories.

Chain Reaction has `/api/v2/chain-reaction/daily`, a fresh `chain_daily_scores` table and an optional [playtest log uploader](PLAYTEST_LOGS.md). The historical daily endpoint remains for old clients. Migration 0006 adds columns and a table without copying or replacing existing saves.

## Distribution

Both shells load the same site assets under `/assets/`. Each has its own hashed build directory. `web/worker.mjs` joins immutable chunks for virtual `.pck` and `.wasm` downloads using `export/downloads.json`. Keep both game build paths, legacy asset paths, redirect paths and `/api/*` in `assets.run_worker_first`.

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
