import {test} from "node:test";
import assert from "node:assert/strict";
import {DatabaseSync} from "node:sqlite";
import {readFileSync} from "node:fs";
import {receiveRun, purgeOldRuns} from "./run-uploads.mjs";

const id = "55555555-5555-4555-8555-555555555555";
const start = {ev: "start", tick: 0, t: 0, w: 0, run: "R-0001", stage: "nw1", seed: 123,
  version: "0.4", data_hash: "123456", bench: [{id: 0, name: "Spark", model: "Na", type: "alkali", level: 1, xp: 0}]};
const action = {ev: "action", tick: 60, t: 1, w: 1, action: "wave", ok: true};
const end = {ev: "end", tick: 600, t: 10, w: 1, victory: true, waves_cleared: 1, core: 20};
const payload = (events = [start, action, end], extra = {}) => ({schema: 1, id, build: "0123456789abcdef",
  truncated: false, log: events.map(event => JSON.stringify(event)).join("\n") + "\n", ...extra});
const request = (data, options = {}) => new Request("https://vanillak.games/api/towers/runs", {
  method: "POST", headers: {Origin: "https://vanillak.games", "Content-Type": "application/json"},
  body: JSON.stringify(data), ...options,
});

function environment(t) {
  const db = new DatabaseSync(":memory:");
  db.exec(readFileSync(new URL("./migrations/0001_run_logs.sql", import.meta.url), "utf8"));
  t.after(() => db.close());
  return {db, RUN_LOGS: {prepare(sql) {
    return {bind(...args) {return {async run() {return db.prepare(sql).run(...args);}};}};
  }}};
}

test("stores a replayable run privately and derives its summary from the events", async t => {
  const env = environment(t);
  const data = payload();
  const response = await receiveRun(request(data), env, 1234567);
  assert.equal(response.status, 202);
  assert.equal(response.headers.get("Cache-Control"), "no-store");
  const row = env.db.prepare("SELECT * FROM runs").get();
  assert.equal(row.log, data.log);
  assert.equal(row.stage, "nw1");
  assert.equal(row.waves, 1);
  assert.equal(row.victory, 1);
  assert.equal(row.complete, 1);
  assert.equal(row.created_at, 1234567);
  assert.equal(row.event_count, 3);
  assert.equal(row.ticks, 600);
  assert.equal("ip" in row, false);
});

test("retries and out-of-order snapshots cannot duplicate or roll back a run", async t => {
  const env = environment(t);
  for (const data of [payload([start]), payload(), payload([start, action]), payload()]) {
    assert.equal((await receiveRun(request(data), env)).status, 202);
  }
  const rows = env.db.prepare("SELECT * FROM runs").all();
  assert.equal(rows.length, 1);
  assert.equal(rows[0].event_count, 3);
  assert.equal(rows[0].complete, 1);
  assert.equal(rows[0].log, payload().log);
});

test("marks a size-limited snapshot as truncated even when its event count is unchanged", async t => {
  const env = environment(t);
  await receiveRun(request(payload([start])), env);
  await receiveRun(request(payload([start], {truncated: true})), env);
  const row = env.db.prepare("SELECT * FROM runs").get();
  assert.equal(row.truncated, 1);
  assert.equal(row.complete, 0);
});

test("rejects public reads, foreign origins and malformed replay data before writing", async t => {
  const env = environment(t);
  assert.equal((await receiveRun(new Request("https://vanillak.games/api/towers/runs"), env)).status, 405);
  assert.equal((await receiveRun(request(payload(), {headers: {Origin: "https://other.example", "Content-Type": "application/json"}}), env)).status, 403);
  assert.equal((await receiveRun(request(payload(), {headers: {Origin: "https://vanillak.games", "Content-Type": "text/plain"}}), env)).status, 415);
  for (const data of [payload([], {}), payload([action, end]), payload([start, end, action]),
    payload([start, {...action, tick: -1}]), payload([start, {...end, victory: "yes"}]),
    payload([start], {id: "not-a-uuid"}), payload([start], {build: 1234567890123456})]) {
    assert.equal((await receiveRun(request(data), env)).status, 400);
  }
  assert.equal(env.db.prepare("SELECT COUNT(*) AS n FROM runs").get().n, 0);
});

test("bounds streamed bodies even without a content-length header", async t => {
  const env = environment(t);
  const stream = new ReadableStream({start(controller) {
    controller.enqueue(new Uint8Array(600000));
    controller.enqueue(new Uint8Array(600000));
    controller.close();
  }});
  assert.equal((await receiveRun(request(null, {body: stream, duplex: "half"}), env)).status, 413);
  assert.equal(env.db.prepare("SELECT COUNT(*) AS n FROM runs").get().n, 0);
});

test("temporary database or rate-limit failures leave uploads retryable", async t => {
  const env = environment(t);
  assert.equal((await receiveRun(request(payload()), {})).status, 503);
  assert.equal((await receiveRun(request(payload()), {...env, RUN_LOGS: {prepare() {throw Error("offline");}}})).status, 503);
  const response = await receiveRun(request(payload()), {...env, LOG_UPLOADS: {limit: async () => ({success: false})}});
  assert.equal(response.status, 429);
  assert.equal(response.headers.get("Retry-After"), "60");
});

test("retention deletes old logs and preserves recent runs", async t => {
  const env = environment(t);
  const now = Date.now();
  await receiveRun(request(payload()), env, now - 31 * 86400000);
  const recent = "66666666-6666-4666-8666-666666666666";
  await receiveRun(request(payload([start], {id: recent})), env, now);
  await purgeOldRuns(env, now);
  assert.deepEqual(env.db.prepare("SELECT id FROM runs").all().map(row => row.id), [recent]);
});
