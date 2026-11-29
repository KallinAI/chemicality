"""Private Cloudflare API access shared by the playtest setup and download tools."""
import json
from pathlib import Path
import urllib.error
import urllib.request

ROOT = Path(__file__).resolve().parents[2]


class Cloudflare:
    def __init__(self, token_file):
        self.config = json.loads((ROOT / "web/wrangler.jsonc").read_text())
        self._token = Path(token_file).read_text().strip()
        if not self._token:
            raise SystemExit("The Cloudflare token file is empty.")
        self.base = "https://api.cloudflare.com/client/v4/accounts/" + self.config["account_id"]

    def request(self, path, payload=None):
        headers = {"Authorization": "Bearer " + self._token, "Content-Type": "application/json"}
        request = urllib.request.Request(self.base + path, headers=headers,
                                         data=json.dumps(payload).encode() if payload is not None else None)
        try:
            with urllib.request.urlopen(request, timeout=30) as response:
                data = json.load(response)
        except urllib.error.HTTPError as error:
            if error.code in (401, 403):
                raise SystemExit("Cloudflare denied D1 access. Add Account > D1 > Edit to this API token.") from None
            raise SystemExit(f"Cloudflare returned HTTP {error.code}.") from None
        if not data.get("success"):
            raise SystemExit("Cloudflare API failed: " + json.dumps(data.get("errors", [])))
        return data["result"]

    def database_id(self):
        for binding in self.config.get("d1_databases", []):
            if binding.get("binding") == "RUN_LOGS":
                return binding["database_id"]
        raise SystemExit("Run tools/web/setup_logs.py first to configure the private log database.")

    def query(self, sql, params=None):
        result = self.request("/d1/database/" + self.database_id() + "/query", {"sql": sql, "params": params or []})
        if not result or not result[0].get("success"):
            raise SystemExit("D1 query failed.")
        return result[0].get("results", [])
