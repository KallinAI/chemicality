#!/usr/bin/env python3
"""List online playtests, download a JSONL run for the replay tool, summarise them all (--report), or save
them all for the difficulty lab (--dump DIR, see tools/balance/lab.py)."""
import argparse
import json
from datetime import datetime, timezone
from pathlib import Path
from cloudflare import Cloudflare
from report import render, summarise

# Logs are up to 512 KiB each, so the report reads them a few at a time.
PAGE = 20


def _filter(stage=None, days=None, now=None):
    where, params = [], []
    if stage:
        where.append("stage = ?")
        params.append(stage)
    if days:
        now = now if now is not None else datetime.now(timezone.utc).timestamp()
        where.append("created_at >= ?")
        params.append(int((now - days * 86400) * 1000))
    return ("WHERE " + " AND ".join(where) if where else ""), params


def stored_rows(api, columns, stage=None, days=None, now=None):
    """Every stored run, oldest first, with the given columns."""
    clause, params = _filter(stage, days, now)
    offset = 0
    while True:
        rows = api.query(f"SELECT {columns} FROM runs {clause} ORDER BY created_at, id LIMIT ? OFFSET ?", params + [PAGE, offset])
        yield from rows
        if len(rows) < PAGE:
            return
        offset += PAGE


def stored_logs(api, stage=None, days=None, now=None):
    """Every stored run log, oldest first."""
    for row in stored_rows(api, "log", stage, days, now):
        yield row["log"]


def dump(api, out, stage=None, days=None):
    """Save each stored run as <id>.jsonl, plus index.json with when and on which build it was played."""
    out.mkdir(parents=True, exist_ok=True)
    index = []
    for row in stored_rows(api, "id, created_at, build, stage, complete, truncated, log", stage, days):
        (out / f'{row["id"]}.jsonl').write_text(row["log"])
        index.append({k: row[k] for k in ("id", "created_at", "build", "stage", "complete", "truncated")})
    (out / "index.json").write_text(json.dumps(index, indent=1) + "\n")
    return len(index)


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--token-file", required=True)
    parser.add_argument("--limit", type=int, default=20)
    parser.add_argument("--stage", help="Only list runs for this stage ID")
    parser.add_argument("--run", help="Download this online run UUID")
    parser.add_argument("--output", type=Path, help="JSONL destination for --run")
    parser.add_argument("--report", action="store_true", help="Summarise stored runs: win rates, where runs die, pick rates")
    parser.add_argument("--dump", type=Path, metavar="DIR", help="Save every stored run (with --stage/--days, just those) to DIR")
    parser.add_argument("--days", type=int, help="With --report or --dump, only runs from the last N days")
    parser.add_argument("--json", type=Path, help="With --report, also save the summary as JSON (logs are deleted after 30 days)")
    args = parser.parse_args()
    if not 1 <= args.limit <= 100:
        parser.error("--limit must be between 1 and 100")
    if bool(args.run) != bool(args.output):
        parser.error("use --run and --output together")
    api = Cloudflare(args.token_file)
    if args.dump:
        print(f"Saved {dump(api, args.dump, args.stage, args.days)} runs to {args.dump}")
        return
    if args.report:
        summary = summarise(stored_logs(api, args.stage, args.days))
        if args.json:
            args.json.parent.mkdir(parents=True, exist_ok=True)
            args.json.write_text(json.dumps(summary, indent=2) + "\n")
            print(f"Saved the summary to {args.json}")
        print(render(summary))
        return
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
