import {test} from "node:test";
import assert from "node:assert/strict";
import {createCloudSaveClient} from "./assets/cloud-save.mjs";

const stateKey = "vanillak.chemicality.cloud-save.v1";
const CODE = "ABCDEFGHJKMN";

// A tiny in-memory stand-in for the save endpoint.
function server() {
  const saves = new Map();
  const calls = [];
  let offline = false;
  async function fetch(url, options) {
    if (offline) throw new Error("offline");
    const body = options.body ? JSON.parse(options.body) : null;
    calls.push({method: options.method, body, auth: options.headers.Authorization});
    const code = options.headers.Authorization?.slice(7);
    const reply = (status, data) => ({status, json: async () => data});
    if (options.method === "POST") {
      saves.set(CODE, {version: 1, updated: 1, save: body.save});
      return reply(201, {code: CODE, version: 1});
    }
    const row = saves.get(code);
    if (!row) return reply(404, {error: "Unknown sync code"});
    if (options.method === "GET") return reply(200, row);
    if (body.base !== row.version) return reply(409, row);
    saves.set(code, {version: row.version + 1, updated: 2, save: body.save});
    return reply(200, {version: row.version + 1});
  }
  return {saves, calls, fetch, set offline(value) { offline = value; }};
}

function browser(t, remote, values = new Map()) {
  const storage = {getItem: key => values.get(key), setItem: (key, value) => values.set(key, value), removeItem: key => values.delete(key)};
  const timers = new Map();
  let next = 0;
  const client = createCloudSaveClient({storage, fetch: remote.fetch, now: () => 5,
    setTimer: callback => { timers.set(++next, callback); return next; }, clearTimer: id => timers.delete(id)});
  t.after(() => client.dispose());
  return {client, values, timers};
}

test("creating a code uploads the save, and later saves upload against the cloud version", async t => {
  const remote = server();
  const {client, values} = browser(t, remote);
  assert.equal((await client.start()).result, "off");
  assert.deepEqual(await client.create("save-1"), {result: "ok", code: CODE});
  client.push("save-2");
  assert.equal(client.status, "pending");
  await client.flush();
  assert.equal(remote.saves.get(CODE).save, "save-2");
  assert.equal(remote.calls.at(-1).body.base, 1);
  assert.equal(client.status, "synced");
  assert.equal(JSON.parse(values.get(stateKey)).base, 2);
});

test("a second browser links with the code and picks up newer progress on its next start", async t => {
  const remote = server();
  const a = browser(t, remote);
  await a.client.create("save-1");
  const b = browser(t, remote);
  assert.equal((await b.client.link("abcd-efgh-jkmn")).save, "save-1");
  a.client.push("save-2");
  await a.client.flush();
  const reopened = browser(t, remote, b.values);
  assert.deepEqual(await reopened.client.start(), {result: "cloud", save: "save-2", updated: 2});
  assert.equal((await reopened.client.start()).result, "same");
});

test("when both browsers saved new progress, neither upload overwrites the other until the player chooses", async t => {
  const remote = server();
  const a = browser(t, remote);
  await a.client.create("save-1");
  const b = browser(t, remote);
  await b.client.link(CODE);
  a.client.push("from-a");
  await a.client.flush();
  let offered = null;
  b.client.onConflict = save => { offered = save; };
  b.client.push("from-b");
  await b.client.flush();
  assert.equal(offered, "from-a");
  assert.equal(b.client.status, "conflict");
  assert.equal(remote.saves.get(CODE).save, "from-a");
  b.client.resolve("local", "from-b");
  await b.client.flush();
  assert.equal(remote.saves.get(CODE).save, "from-b");
  assert.equal(b.client.status, "synced");
});

test("an offline save stays marked unsent across a reload, so the game resends it", async t => {
  const remote = server();
  const first = browser(t, remote);
  await first.client.create("save-1");
  remote.offline = true;
  first.client.push("save-2");
  await first.client.flush();
  assert.equal(first.client.status, "offline");
  assert.equal(first.timers.size, 1);
  remote.offline = false;
  const reloaded = browser(t, remote, first.values);
  assert.equal((await reloaded.client.start()).result, "local");
  reloaded.client.push("save-2", 0);
  await reloaded.client.flush();
  assert.equal(remote.saves.get(CODE).save, "save-2");
});

test("bad and unknown codes do not link, and unlinking forgets the code", async t => {
  const remote = server();
  const {client, values} = browser(t, remote);
  assert.equal((await client.link("short")).result, "invalid");
  assert.equal((await client.link("ZZZZZZZZZZZZ")).result, "unknown");
  await client.create("save-1");
  client.unlink();
  assert.equal(client.code, "");
  assert.equal(values.has(stateKey), false);
});

// Sign-in pages leave a session token in the stored state with `fresh` set.
function signedIn(t, remote, token, hasCloudSave) {
  if (hasCloudSave) remote.saves.set(token, {version: 4, updated: 9, save: "account-save"});
  const values = new Map([[stateKey, JSON.stringify({code: token, account: "p@example.com", base: 0, dirty: false, synced: 0, fresh: true})]]);
  return browser(t, remote, values);
}

test("signing in to an account with a save offers that save, and keeping this browser's uploads over it", async t => {
  const remote = server();
  const {client} = signedIn(t, remote, "s_session", true);
  assert.equal(client.account, "p@example.com");
  assert.deepEqual(await client.start(), {result: "fresh", save: "account-save", updated: 9});
  client.resolve("local", "browser-save");
  await client.flush();
  assert.equal(remote.saves.get("s_session").save, "browser-save");
  assert.equal((await client.start()).result, "same");
});

test("signing in to a new account uploads this browser's save as the first version", async t => {
  const remote = server();
  const original = remote.fetch;
  remote.fetch = async (url, options) => {
    // The real server creates an account's save on its first upload, from version 0.
    if (options.method === "PUT" && !remote.saves.has("s_new") && JSON.parse(options.body).base === 0) {
      remote.saves.set("s_new", {version: 1, updated: 3, save: JSON.parse(options.body).save});
      return {status: 200, json: async () => ({version: 1})};
    }
    return original(url, options);
  };
  const {client} = browser(t, remote, new Map([[stateKey, JSON.stringify({code: "s_new", account: "p@example.com", base: 0, dirty: false, synced: 0, fresh: true})]]));
  assert.equal((await client.start()).result, "fresh-empty");
  client.push("browser-save", 0);
  await client.flush();
  assert.equal(remote.saves.get("s_new").save, "browser-save");
  assert.equal(client.status, "synced");
});

test("an expired session signs the browser out", async t => {
  const remote = server();
  remote.fetch = async () => ({status: 401, json: async () => ({error: "Signed out"})});
  const {client, values} = signedIn(t, remote, "s_old", false);
  assert.equal((await client.start()).result, "signed-out");
  assert.equal(client.account, "");
  assert.equal(values.has(stateKey), false);
});

test("the daily board reads for anyone, and a signed-in player's run is posted with their session", async t => {
  const calls = [];
  let status = 200;
  const remote = {fetch: async (url, options) => {
    calls.push({url, method: options.method ?? "GET", auth: options.headers.Authorization, body: options.body});
    return {status, ok: status === 200, text: async () => '{"top":[]}', json: async () => ({})};
  }};
  const guest = browser(t, remote).client;
  assert.deepEqual(await guest.dailyBoard("2026-12-16"), {result: "ok", text: '{"top":[]}'});
  assert.deepEqual(calls[0], {url: "/api/chemicality/daily?day=2026-12-16", method: "GET", auth: undefined, body: undefined});
  // Without an account there is nothing to post under.
  assert.deepEqual(await guest.submitDaily({day: "2026-12-16", score: 10}), {result: "off", text: ""});
  assert.equal(calls.length, 1);

  const values = new Map([[stateKey, JSON.stringify({code: "s_token", account: "p@example.com", base: 1, dirty: false, synced: 0, fresh: false})]]);
  const player = browser(t, remote, values).client;
  assert.deepEqual(await player.submitDaily({day: "2026-12-16", score: 10}), {result: "ok", text: '{"top":[]}'});
  assert.deepEqual(calls[1], {url: "/api/chemicality/daily", method: "POST", auth: "Bearer s_token", body: '{"day":"2026-12-16","score":10}'});
  status = 503;
  assert.deepEqual(await player.dailyBoard("2026-12-16"), {result: "offline", text: ""});
  status = 401;
  assert.equal((await player.submitDaily({day: "2026-12-16", score: 10})).result, "signed-out");
  assert.equal(player.account, "");
});

test("sharing a browser leaves the other game's sync state and the old code alone", async t => {
  const values = new Map([[stateKey, "old"]]);
  const storage = {getItem: key => values.get(key), setItem: (k, v) => values.set(k, v), removeItem: key => values.delete(key)};
  const calls = [];
  for (const game of ["chain-reaction", "chemicality"]) {
    const fetch = async (url, options) => {
      calls.push(url);
      return new Response(JSON.stringify({code: CODE, version: 1}), {status: 201});
    };
    const client = createCloudSaveClient({game, storage, fetch});
    t.after(() => client.dispose());
    assert.equal((await client.start()).result, "off");
    assert.equal((await client.create("progress")).result, "ok");
    assert.equal(calls.at(-1), "/api/v2/" + game + "/save");
  }
  assert.equal(values.get(stateKey), "old");
  assert.equal(values.size, 3);
  for (const game of ["chemicality", "chain-reaction"]) assert.equal(JSON.parse(values.get("vanillak." + game + ".cloud-save.v2")).code, CODE);
});
