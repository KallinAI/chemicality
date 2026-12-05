import {test} from "node:test";
import assert from "node:assert/strict";
import {DatabaseSync} from "node:sqlite";
import {readFileSync} from "node:fs";
import {handleSave, newCode, normalizeCode} from "./cloud-saves.mjs";

const url = "https://vanillak.games/api/chemicality/save";
const save = (stages = 1) => JSON.stringify({version: 3, machines: [{id: 1, name: "Flint"}], total_stages: stages});
const send = (method, {code, body, origin = "https://vanillak.games"} = {}) => new Request(url, {
  method, body: body === undefined ? undefined : JSON.stringify(body),
  headers: {...(origin ? {Origin: origin} : {}), ...(body ? {"Content-Type": "application/json"} : {}),
    ...(code ? {Authorization: "Bearer " + code} : {})},
});

function environment(t) {
  const db = new DatabaseSync(":memory:");
  for (const file of ["0002_cloud_saves.sql", "0003_accounts.sql", "0004_leaderboard.sql"]) db.exec(readFileSync(new URL("./migrations/" + file, import.meta.url), "utf8"));
  t.after(() => db.close());
  return {db, RUN_LOGS: {prepare(sql) {
    return {bind(...args) {return {
      async run() {return {meta: {changes: Number(db.prepare(sql).run(...args).changes)}};},
      async first() {return db.prepare(sql).get(...args) ?? null;},
    };}};
  }}};
}

test("codes are 12 unambiguous characters and accept any case or dashes", () => {
  const code = newCode();
  assert.match(code, /^[2-9A-HJKMNP-Z]{12}$/);
  assert.equal(normalizeCode(code.toLowerCase().replace(/(.{4})(?=.)/g, "$1-")), code);
  assert.equal(normalizeCode("ABCD-EFGH-IJKL"), null);
  assert.equal(normalizeCode("ABCD"), null);
});

test("a created save can be read back with its code and is stored only under a hash", async t => {
  const env = environment(t);
  const created = await handleSave(send("POST", {body: {save: save()}}), env, 1000);
  assert.equal(created.status, 201);
  const {code, version} = await created.json();
  assert.equal(version, 1);
  const row = env.db.prepare("SELECT key FROM saves").get();
  assert.doesNotMatch(row.key, new RegExp(code));
  const read = await handleSave(send("GET", {code: code.toLowerCase(), origin: null}), env);
  assert.equal(read.status, 200);
  assert.equal(read.headers.get("Cache-Control"), "no-store");
  assert.deepEqual(await read.json(), {version: 1, updated: 1000, save: save()});
});

test("an update must name the version it replaces, so two browsers cannot overwrite each other", async t => {
  const env = environment(t);
  const {code} = await (await handleSave(send("POST", {body: {save: save(1)}}), env)).json();
  const first = await handleSave(send("PUT", {code, body: {base: 1, save: save(2)}}), env, 2000);
  assert.equal(first.status, 200);
  assert.deepEqual(await first.json(), {version: 2});
  const stale = await handleSave(send("PUT", {code, body: {base: 1, save: save(9)}}), env, 3000);
  assert.equal(stale.status, 409);
  assert.deepEqual(await stale.json(), {version: 2, updated: 2000, save: save(2)});
});

test("unknown codes, foreign origins and malformed saves are refused", async t => {
  const env = environment(t);
  assert.equal((await handleSave(send("GET", {code: newCode()}), env)).status, 404);
  assert.equal((await handleSave(send("GET", {code: "nope"}), env)).status, 404);
  assert.equal((await handleSave(send("POST", {body: {save: save()}, origin: "https://evil.example"}), env)).status, 403);
  assert.equal((await handleSave(send("POST", {body: {save: "{}"}}), env)).status, 400);
  assert.equal((await handleSave(send("POST", {body: {save: "x".repeat(1024 * 1024 + 1)}}), env)).status, 413);
  assert.equal((await handleSave(send("DELETE"), env)).status, 405);
  assert.equal(env.db.prepare("SELECT count(*) n FROM saves").get().n, 0);
});
