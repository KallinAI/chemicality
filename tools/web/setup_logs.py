#!/usr/bin/env python3
"""Create the private Free-plan playtest database, bind it, and apply its schema."""
import argparse
import json
import os
import subprocess
from cloudflare import Cloudflare, ROOT


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--token-file", required=True)
    args = parser.parse_args()
    api = Cloudflare(args.token_file)
    databases = api.request("/d1/database")
    database = next((db for db in databases if db["name"] == "towers-playtests"), None)
    if database is None:
        database = api.request("/d1/database", {"name": "towers-playtests"})
    database_id = database.get("uuid") or database.get("id")
    if not database_id:
        raise SystemExit("Cloudflare did not return a database ID.")
    config = api.config
    bindings = [binding for binding in config.get("d1_databases", []) if binding.get("binding") != "RUN_LOGS"]
    bindings.append({"binding": "RUN_LOGS", "database_name": "towers-playtests",
                     "database_id": database_id, "migrations_dir": "migrations"})
    config["d1_databases"] = bindings
    (ROOT / "web/wrangler.jsonc").write_text(json.dumps(config, indent=2) + "\n")
    env = dict(os.environ)
    env["CLOUDFLARE_API_TOKEN"] = api._token
    env["CLOUDFLARE_ACCOUNT_ID"] = config["account_id"]
    env["WRANGLER_SEND_METRICS"] = "false"
    subprocess.run([str(ROOT / "web/node_modules/.bin/wrangler"), "d1", "migrations", "apply",
                    "towers-playtests", "--remote", "--config", "wrangler.jsonc"],
                   cwd=ROOT / "web", env=env, check=True, stdin=subprocess.DEVNULL)
    print(f"Private playtest database ready: towers-playtests ({database_id}). No plan upgrade was requested.")


if __name__ == "__main__":
    main()
