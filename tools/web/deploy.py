#!/usr/bin/env python3
"""Deploy VanillaK Games using the saved Cloudflare API token."""
import argparse
import json
import os
from pathlib import Path
import subprocess
import urllib.request

ROOT = Path(__file__).resolve().parents[2]


def main():
    config_home = Path(os.environ.get("XDG_CONFIG_HOME") or Path.home() / ".config")
    saved_token = config_home / "vanillak" / "cloudflare-deploy-token"
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--token-file", type=Path, default=saved_token,
                        help="Use this token file in place of the saved deployment credential.")
    parser.add_argument("--dry-run", action="store_true")
    args = parser.parse_args()
    if not args.token_file.is_file():
        parser.error(f"Missing Cloudflare credential at {args.token_file}. Supply a private file with --token-file.")
    config = json.loads((ROOT / "web/wrangler.jsonc").read_text())
    if not args.dry_run and not any(db.get("binding") == "RUN_LOGS" for db in config.get("d1_databases", [])):
        raise SystemExit("Run tools/web/setup_logs.py with a D1-enabled token before deploying gameplay uploads.")
    env = dict(os.environ)
    env["CLOUDFLARE_API_TOKEN"] = args.token_file.read_text().strip()
    env["CLOUDFLARE_ACCOUNT_ID"] = "102ad000730cbf07b74b046d917ca8cd"
    env["WRANGLER_SEND_METRICS"] = "false"
    binary = ROOT / "web/node_modules/.bin/wrangler"
    # Keep a local DNS snapshot before touching domain routes.
    if not args.dry_run:
        snapshot = {}
        for domain, zone_id in [("vanillak.games", "70e9b6799789f5a715d25ddb2b6f2cf2"), ("vanillak.com", "c69e10d4ccfcd1962794233555abe0da")]:
            req = urllib.request.Request(f"https://api.cloudflare.com/client/v4/zones/{zone_id}/dns_records", headers={"Authorization": "Bearer " + env["CLOUDFLARE_API_TOKEN"]})
            with urllib.request.urlopen(req, timeout=20) as response:
                snapshot[domain] = json.load(response)
        target = ROOT / "export/dns-before-first-deploy.json"
        if not target.exists():
            target.write_text(json.dumps(snapshot, indent=2) + "\n")
    # The Worker may need a new table, so the database is migrated before it goes live.
    if not args.dry_run:
        subprocess.run([str(binary), "d1", "migrations", "apply", "towers-playtests", "--remote"],
                       cwd=ROOT / "web", env=env, check=True)
    for config in ["wrangler.jsonc", "wrangler.redirect.jsonc"]:
        command = [str(binary), "deploy", "--config", config]
        if args.dry_run:
            command += ["--dry-run", "--outdir", "../export/worker-dry-run/" + config.split(".")[1]]
        subprocess.run(command, cwd=ROOT / "web", env=env, check=True)


if __name__ == "__main__":
    main()
