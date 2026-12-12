import {test} from "node:test";
import assert from "node:assert/strict";
import {createRunLogClient} from "./assets/run-logs.mjs";

const start = {ev: "start", tick: 0, t: 0, w: 0, run: "R-0001"};
const action = {ev: "action", tick: 60, t: 1, w: 1, action: "wave"};
const end = {ev: "end", tick: 600, t: 10, w: 1, victory: true};
const queueKey = "vanillak.towers.pending-runs.v1";

function setup(t, overrides = {}) {
  const values = new Map();
  const storage = {getItem: key => values.get(key), setItem: (key, value) => values.set(key, value), removeItem: key => values.delete(key)};
  const calls = [];
  let nextTimer = 0;
  const timers = new Map();
  const timerDelays = new Map();
  const client = createRunLogClient({build: "0123456789abcdef", storage,
    uuid: () => "55555555-5555-4555-8555-555555555555",
    fetch: async (url, options) => {calls.push({url, options, payload: JSON.parse(options.body)});return {ok: true};},
    setTimer: (callback, delay) => {timers.set(++nextTimer, callback);timerDelays.set(nextTimer, delay);return nextTimer;},
    clearTimer: timer => timers.delete(timer), ...overrides});
  t.after(() => client.dispose());
  const record = event => client.record(JSON.stringify(event));
  return {client, calls, values, storage, record, timers, timerDelays};
}

test("a burst of gameplay events persists once without writing storage in record", t => {
  const values = new Map();
  let writes = 0;
  const {record, timers, timerDelays} = setup(t, {storage: {
    getItem: key => values.get(key),
    setItem: (key, value) => { values.set(key, value); writes++; },
    removeItem: key => values.delete(key),
  }});
  record(start);
  for (let tick = 1; tick <= 200; tick++) record({...action, tick});
  assert.equal(writes, 0);
  const storageTimers = [...timers].filter(([id]) => timerDelays.get(id) === 1000);
  assert.equal(storageTimers.length, 1);
  const [id, callback] = storageTimers[0];
  timers.delete(id);
  callback();
  assert.equal(writes, 1);
  const entries = JSON.parse(values.get(queueKey));
  const events = entries[0].log.trim().split("\n").map(JSON.parse);
  assert.equal(events.length, 201);
  assert.equal(events.at(-1).tick, 200);
});

test("closing before the storage timer fires preserves the latest queued events", t => {
  const {client, record, values, timers} = setup(t);
  record(start);
  record(action);
  client.dispose();
  assert.equal(timers.size, 0);
  assert.equal(JSON.parse(values.get(queueKey))[0].log.trim().split("\n").length, 2);
});

test("uploads periodic snapshots and a finished run with one stable anonymous run ID", async t => {
  const {client, record, calls, values} = setup(t);
  record(start);
  await client.flush();
  record(action);
  record(end);
  await client.flush({keepalive: true});
  assert.equal(calls.length, 2);
  assert.equal(calls[0].payload.id, calls[1].payload.id);
  assert.equal(calls[1].url, "/api/chemicality/runs");
  assert.equal(calls[1].options.credentials, "omit");
  assert.equal(calls[1].options.keepalive, true);
  assert.equal(calls[1].payload.log.split("\n").filter(Boolean).length, 3);
  assert.equal(values.has(queueKey), false);
});

test("failed uploads survive reload and retry without changing their ID", async t => {
  const first = setup(t, {fetch: async () => {throw Error("offline");}});
  first.record(start);
  first.record(end);
  await first.client.flush();
  assert.equal(JSON.parse(first.values.get(queueKey)).length, 1);
  first.client.dispose();
  const second = setup(t, {storage: first.storage});
  await second.client.flush();
  assert.equal(second.calls.length, 1);
  assert.equal(second.calls[0].payload.id, "55555555-5555-4555-8555-555555555555");
  assert.equal(first.values.has(queueKey), false);
});

test("new events arriving during an upload are retained for the next snapshot", async t => {
  let finish;
  const sent = [];
  const {client, record} = setup(t, {fetch: (_url, options) => {
    sent.push(JSON.parse(options.body));
    return sent.length === 1 ? new Promise(resolve => {finish = resolve;}) : Promise.resolve({ok: true});
  }});
  record(start);
  const inFlight = client.flush();
  record(action);
  record(end);
  finish({ok: true});
  await inFlight;
  await client.flush();
  assert.equal(sent.length, 2);
  assert.ok(sent[1].log.includes('"ev":"end"'));
});

test("opt-out clears pending data and starts fresh only on the next run after opt-in", async t => {
  const {client, record, calls, values} = setup(t);
  record(start);
  client.setEnabled(false);
  record(action);
  await client.flush();
  assert.equal(calls.length, 0);
  assert.equal(values.has(queueKey), false);
  client.setEnabled(true);
  record(action);
  await client.flush();
  assert.equal(calls.length, 0);
  record(start);
  record(end);
  await client.flush();
  assert.equal(calls.length, 1);
});

test("blocked browser storage does not stop logging or gameplay", async t => {
  const fail = () => {throw Error("storage unavailable");};
  const {client, record, calls} = setup(t, {storage: {getItem: fail, setItem: fail, removeItem: fail}});
  assert.doesNotThrow(() => {record(start);record(end);});
  await client.flush();
  assert.equal(calls.length, 1);
});

test("oversized logs stay bounded and are explicitly marked truncated", async t => {
  const {client, record, calls} = setup(t);
  record(start);
  record({...action, extra: "x".repeat(600000)});
  record(end);
  await client.flush();
  assert.equal(calls.length, 1);
  assert.equal(calls[0].payload.truncated, true);
  assert.ok(calls[0].payload.log.length < 512 * 1024);
});

test("invalid local input and permanent server rejection cannot create retry loops", async t => {
  const {client, record, values, timers} = setup(t, {fetch: async () => ({ok: false, status: 400})});
  assert.doesNotThrow(() => client.record("invalid JSON"));
  record(start);
  await client.flush();
  assert.equal(values.has(queueKey), false);
  assert.equal(timers.size, 0);
});


test("an in-game opt-out is remembered after reloading, and opt-in starts with the next stage", async t => {
  const first = setup(t);
  first.record(start);
  first.record(action);
  first.client.setEnabled(false);
  assert.equal(first.values.get("vanillak.towers.share-runs.v1"), "off");
  assert.equal(first.values.has(queueKey), false);
  first.client.dispose();
  const reloaded = setup(t, {storage: first.storage});
  assert.equal(reloaded.client.enabled, false);
  reloaded.record(start);
  await reloaded.client.flush();
  assert.equal(reloaded.calls.length, 0);
  reloaded.client.setEnabled(true);
  reloaded.record(action);
  await reloaded.client.flush();
  assert.equal(reloaded.calls.length, 0);
  reloaded.record(start);
  reloaded.record(end);
  await reloaded.client.flush();
  assert.equal(reloaded.calls.length, 1);
  assert.equal(first.values.get("vanillak.towers.share-runs.v1"), "on");
});
