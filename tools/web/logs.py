#!/usr/bin/env python3
"""List online playtests or download a JSONL run for the existing replay tool."""
import argparse
from datetime import datetime, timezone
from pathlib import Path
from cloudflare import Cloudflare


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--token-file", required=True)
    parser.add_argument("--limit", type=int, default=20)
    parser.add_argument("--stage", help="Only list runs for this stage ID")
    parser.add_argument("--run", help="Download this online run UUID")
    parser.add_argument("--output", type=Path, help="JSONL destination for --run")
    args = parser.parse_args()
    if not 1 <= args.limit <= 100:
        parser.error("--limit must be between 1 and 100")
    if bool(args.run) != bool(args.output):
        parser.error("use --run and --output together")
    api = Cloudflare(args.token_file)
    if args.run:
        rows = api.query("SELECT log, complete, truncated FROM runs WHERE id = ?", [args.run])
        if not rows:
            raise SystemExit("That run was not found (logs are retained for 30 days).")
        args.output.parent.mkdir(parents=True, exist_ok=True)
        args.output.write_text(rows[0]["log"])
        state = "complete" if rows[0]["complete"] else "truncated" if rows[0]["truncated"] else "incomplete"
        print(f"Saved {state} run to {args.output}")
        if state == "complete":
            print(f"Replay: godot --headless --path . -- --replay={args.output.resolve()}")
        return
    where = "WHERE stage = ?" if args.stage else ""
    rows = api.query(f"SELECT id, created_at, build, stage, waves, victory, complete, truncated "
                     f"FROM runs {where} ORDER BY created_at DESC LIMIT ?",
                     ([args.stage] if args.stage else []) + [args.limit])
    if not rows:
        print("No uploaded runs yet.")
    for row in rows:
        at = datetime.fromtimestamp(row["created_at"] / 1000, timezone.utc).strftime("%Y-%m-%d %H:%M UTC")
        state = ("win" if row["victory"] else "loss/retreat") if row["complete"] else "truncated" if row["truncated"] else "incomplete"
        print(f'{row["id"]}  {at}  {row["stage"]:12}  waves={row["waves"]:<3} {state:12} build={row["build"]}')


if __name__ == "__main__":
    main()
