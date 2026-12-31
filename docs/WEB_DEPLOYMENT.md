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
node tools/web/browser_bench.mjs stages --combat
node tools/web/browser_bench.mjs stages --combat --squad
node tools/web/browser_bench.mjs stages --combat --squad=16
python3 tools/web/deploy.py --dry-run
python3 tools/web/deploy.py
node tools/web/browser_bench.mjs split --site=https://vanillak.games
```

Use `--defense-export PATH` when the Chain Reaction web export is elsewhere. `--skip-export` assembles the site from existing exports. `--export-only` exports only Chemicality. `--bundle-wild` embeds the roster’s companion models. For release, keep the separate model packs and existing `export/site` and `export/downloads.json` so older tabs can continue loading.

The [browser checks](PERFORMANCE.md) exercise the release build with a fresh browser profile. The Crossing uses the same launch path for local and hosted runs.

The deployment helper reads `~/.config/vanillak/cloudflare-deploy-token` or a file given with `--token-file`. Keep credentials out of source and the site. A live deploy snapshots DNS locally, applies D1 migrations, then publishes the main Worker and the domain redirect Worker. Dry runs omit database and DNS changes.

## Saves and scores

Chemicality saves progress locally in `chemicality-crossing-v1.json`. It has no cloud save or leaderboard. The two games use separate IndexedDB databases so syncing files in one tab cannot delete the other game’s progress. Keep the `vanillak.chemicality.v2:` prefix stable when updating the Godot Web template.

VanillaK sign-in, sync codes and cloud saves support Chain Reaction and earlier combined builds. Google and email sign-in links carry an allowlisted game ID to return players to the right game. Historical save records remain in the database.

| Game | API root | Account save pointer |
| --- | --- | --- |
| Chain Reaction | `/api/v2/chain-reaction` | `chain_save_key` |
| Original combined build | `/api/chemicality` | `save_key` |

Both API roots expose `/save` and `/leaderboard`. Chain Reaction scores stage depth, route, reactor health, species and levels. Update `web/defense-scores.json` when stage IDs or point values change. Keep the shared species mapping in `data/elements.json` in sync across repositories.

Chain Reaction has `/api/v2/chain-reaction/daily`, a fresh `chain_daily_scores` table and an optional [playtest log uploader](PLAYTEST_LOGS.md). The historical daily endpoint remains for old clients. Migration 0006 adds columns and a table without copying or replacing existing saves.

## Distribution

Both shells load the same site assets under `/assets/`. Each has its own hashed build directory. `web/worker.mjs` joins immutable chunks for virtual `.pck` and `.wasm` downloads using `export/downloads.json`. Keep both game build paths, legacy asset paths, redirect paths and `/api/*` in `assets.run_worker_first`.

The Crossing loads models for recruited companions and new encounters before each stage. The build reads the families in `data/crossing_roster.json` and writes each matching `assets/art/scavenge/field/wild-*.glb` as a separate pack in `export/site/chemicality/packs/`. Content hashes identify these files and let the game verify each download. The generated `data/wild_packs.json` manifest exists in the project only during the export. A failed download offers a retry before the stage begins. Source runs use local models. The `--bundle-wild` option includes them in the game pack.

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
