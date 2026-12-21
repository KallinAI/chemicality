# Online playtest logs

Chain Reaction browser runs upload to `POST https://vanillak.games/api/chain-reaction/runs`, which writes
to the private `towers-playtests` Cloudflare D1 database in the personal VanillaK
account. The previous `/api/towers/runs` and `/api/chemicality/runs` endpoints remain aliases for open tabs. The standalone shooter sends no defense logs.
There is no public read endpoint. The Cloudflare API token never reaches
the browser, the exported game, or Git.

The existing desktop JSONL logs remain local. Automated tests and replays never
upload runs. Only normal browser gameplay uses the uploader.

## Data and delivery

- Logs contain the game build, stage, squad, seed, player actions, wave summaries,
  and outcome. Their original JSONL is retained for the existing replay tool.
- Each run gets a random UUID. The log database stores no account details, IP
  address, user agent, referrer, or persistent player identifier. Cloudflare uses
  the connection IP transiently for its upload rate limiter.
- Checkpoints upload at the start, after waves, at the end, and at most 15 seconds
  after other events. Hidden or closing tabs attempt a final upload; a browser
  crash or an interrupted connection can still leave an incomplete run.
- Failed uploads retry with backoff. A bounded browser queue survives reloads:
  at most 8 runs / 1 MiB of raw log data. Acknowledged complete runs leave the
  queue. If browser storage is unavailable, retries work only in the current tab.
  Queue writes are batched for up to one second instead of serializing the entire
  queue on every gameplay action. Upload checkpoints and tab lifecycle flushes
  persist pending events immediately; a crash can lose the latest unflushed second.
- A run is limited to 512 KiB. Oversized runs are marked truncated, never presented
  as complete replays. Duplicate or older checkpoints cannot replace a finished
  run. Different tabs and repeated local `R-0001` IDs have different upload UUIDs.
- The remembered “Share gameplay logs” switch is always accessible in Settings,
  from the title menu or the in-stage `...` button. Opening Settings pauses the
  stage and restores its previous pause state when closed. The loading screen
  also has the same preference. Browser
  Global Privacy Control / Do Not Track disable collection by default. Opting out
  clears pending uploads; it does not remove logs that were already received.
- A daily scheduled job deletes logs more than 30 days after their first upload.
  An incomplete run is a useful checkpoint, not a guaranteed reproducible replay.

Logging failures do not interrupt gameplay or change saves. The uploader has no
player login, and submissions are not proof of game outcomes.

## Set up once

Add **Account > D1 > Edit** to the existing Cloudflare deployment token. Keep its
other Worker and zone permissions. Then run:

```sh
python3 tools/web/setup_logs.py --token-file /absolute/path/to/private-token
python3 tools/web/build.py
npm test --prefix web
python3 tools/web/deploy.py --token-file /absolute/path/to/private-token
```

Setup reuses or creates `towers-playtests`, writes its actual UUID into
`web/wrangler.jsonc`, and applies `web/migrations/`. It does not upgrade the plan.
The deploy helper refuses to publish uploads without the database binding.
Workers Free and D1 daily/storage limits still apply; see the current
[D1 pricing](https://developers.cloudflare.com/d1/platform/pricing/) and
[D1 limits](https://developers.cloudflare.com/d1/platform/limits/).

## Retrieve and replay

List recent runs, optionally filtering by stage:

```sh
python3 tools/web/logs.py --token-file /absolute/path/to/private-token --limit 20
python3 tools/web/logs.py --token-file /absolute/path/to/private-token --stage nw1
```

Download a run using its UUID from the listing:

```sh
python3 tools/web/logs.py --token-file /absolute/path/to/private-token \
  --run RUN-UUID --output /tmp/towers-run.jsonl
godot --headless --path ../chain-reaction -- --replay=/tmp/towers-run.jsonl
```

Summarise every stored run: win rate by stage, the wave where lost runs end, and how often each creature and
field-draft card was picked, with the win rate of the runs that used it.

```sh
python3 tools/web/logs.py --token-file /absolute/path/to/private-token --report
python3 tools/web/logs.py --token-file /absolute/path/to/private-token --report --stage nw1 --days 7 --json /tmp/report.json
python3 tools/web/report.py "$HOME/Library/Application Support/Godot/app_userdata/ChainReaction/runs"   # the same report from local run logs
```

Uploaded logs are deleted after 30 days, so save the JSON summary when you want to compare builds over time.
Runs that were cut off before they ended count toward pick rates and appear as unfinished.

For completed runs, use the same game build/data revision for exact replay.
The database is also visible in Cloudflare under **Storage & databases > D1 >
towers-playtests > Studio**. Reads require authenticated Cloudflare access.
