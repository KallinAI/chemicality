import {test} from "node:test";
import assert from "node:assert/strict";
import {readFileSync} from "node:fs";
import {gameRedirect, isRunUpload} from "./game-routing.mjs";

test("old game bookmarks and the slashless new URL retain their query strings", () => {
  for (const path of ["/towers", "/towers/", "/chemicality"]) {
    const response = gameRedirect(new Request(`https://vanillak.games${path}?from=friend&mode=play`));
    assert.equal(response.status, 301);
    assert.equal(response.headers.get("Location"), "https://vanillak.games/chemicality/?from=friend&mode=play");
  }
});

test("the canonical page and old immutable assets never redirect", () => {
  for (const path of ["/chemicality/", "/chemicality/builds/old/index.wasm", "/towers/builds/old/index.pck", "/towers/chunks/old.bin", "/"]) {
    assert.equal(gameRedirect(new Request(`https://vanillak.games${path}`)), null);
  }
});

test("both new clients and already-open game tabs can upload logs", () => {
  assert.equal(isRunUpload("/api/chemicality/runs"), true);
  assert.equal(isRunUpload("/api/towers/runs"), true);
  for (const path of ["/api/runs", "/api/chemicality/runs/list", "/chemicality/"]) assert.equal(isRunUpload(path), false);
});

test("Cloudflare routes redirects and both generations of virtual downloads through the Worker", () => {
  const config = JSON.parse(readFileSync(new URL("./wrangler.jsonc", import.meta.url)));
  for (const path of ["/api/*", "/towers", "/towers/", "/chemicality", "/chemicality/builds/*", "/towers/builds/*"]) {
    assert.ok(config.assets.run_worker_first.includes(path), `${path} must reach the Worker before Static Assets`);
  }
});
