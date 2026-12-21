import {test} from "node:test";
import assert from "node:assert/strict";
import {DatabaseSync} from "node:sqlite";
import {readFileSync} from "node:fs";
import {handleDaily, purgeDaily, dayOf, MAX_SCORE} from "./daily.mjs";
import {sha256Hex} from "./accounts.mjs";
import {isDaily} from "./game-routing.mjs";

const NOW = Date.parse("2026-12-16T12:00:00Z");
const token = name => "s_" + name.padEnd(43, "x");

async function environment(t) {
  const db = new DatabaseSync(":memory:");
  for (const file of ["0002_cloud_saves.sql", "0003_accounts.sql", "0004_leaderboard.sql", "0005_daily.sql", "0006_split_games.sql"]) db.exec(readFileSync(new URL("./migrations/" + file, import.meta.url), "utf8"));
  t.after(() => db.close());
  for (const [id, username] of [["a", "Alpha"], ["b", "Bravo"], ["c", null]]) {
    db.prepare("INSERT INTO accounts (id, email, created_at, username) VALUES (?, ?, 0, ?)").run(id, id + "@example.com", username);
    db.prepare("INSERT INTO sessions (key, account_id, created_at, expires_at) VALUES (?, ?, 0, ?)").run(await sha256Hex(token(id)), id, NOW * 2);
  }
  const env = {RUN_LOGS: {prepare(sql) {
    return {bind(...args) {return {
      async run() {return {meta: {changes: Number(db.prepare(sql).run(...args).changes)}};},
      async first() {return db.prepare(sql).get(...args) ?? null;},
      async all() {return {results: db.prepare(sql).all(...args)};},
    };}};
  }}};
  const submit = (who, body, now = NOW, headers = {}) => handleDaily(new Request("https://vanillak.games/api/chemicality/daily", {method: "POST",
    headers: {Origin: "https://vanillak.games", "Content-Type": "application/json", ...(who ? {Authorization: "Bearer " + token(who)} : {}), ...headers},
    body: JSON.stringify(body)}), env, now);
  const read = async (who, day) => (await handleDaily(new Request("https://vanillak.games/api/chemicality/daily" + (day ? "?day=" + day : ""),
    {headers: who ? {Authorization: "Bearer " + token(who)} : {}}), env, NOW)).json();
  return {db, env, submit, read};
}

test("the day's board keeps each named player's best score and ranks ties by who got there first", async t => {
  const {submit, read} = await environment(t);
  const day = dayOf(NOW);
  assert.equal((await submit("a", {day, score: 3000, waves: 15, victory: true})).status, 200);
  assert.equal((await submit("b", {day, score: 3000, waves: 15, victory: true}, NOW + 5)).status, 200);
  // A lower score never replaces a better one, and a better one does.
  await submit("a", {day, score: 1200, waves: 9, victory: false}, NOW + 10);
  assert.deepEqual((await read("b")).top.map(row => [row.rank, row.name, row.score]), [[1, "Alpha", 3000], [2, "Bravo", 3000]]);
  const view = await (await submit("b", {day, score: 3400, waves: 15, victory: true}, NOW + 20)).json();
  assert.deepEqual(view.top.map(row => row.name), ["Bravo", "Alpha"]);
  assert.deepEqual(view.me, {rank: 1, name: "Bravo", score: 3400});
  // Players without a username can submit but are not listed, and readers who are signed out get no rank.
  assert.equal((await submit("c", {day, score: 6000, waves: 15, victory: true})).status, 200);
  assert.deepEqual((await read()).top.map(row => row.name), ["Bravo", "Alpha"]);
  assert.equal((await read()).me, null);
  assert.equal((await read("c")).me, null);
});

test("scores need a session, the game's own origin, today's or yesterday's day and a possible value", async t => {
  const {submit, read} = await environment(t);
  const day = dayOf(NOW);
  assert.equal((await submit(null, {day, score: 100, waves: 1})).status, 401);
  assert.equal((await submit("a", {day, score: 100, waves: 1}, NOW, {Origin: "https://example.com"})).status, 403);
  assert.equal((await submit("a", {day, score: 100, waves: 1}, NOW, {"Content-Type": "text/plain"})).status, 415);
  for (const bad of [{day: "2026-12-14", score: 100, waves: 1}, {day: "2026-12-17", score: 100, waves: 1}, {day: "today", score: 100, waves: 1},
    {day, score: MAX_SCORE + 1, waves: 1}, {day, score: -1, waves: 1}, {day, score: 10.5, waves: 1}, {day, score: "9", waves: 1}, {day, score: 100, waves: 99}]) {
    assert.equal((await submit("a", bad)).status, 400, JSON.stringify(bad));
  }
  assert.equal((await submit("a", {day: "2026-12-15", score: 100, waves: 1})).status, 200);
  assert.deepEqual((await read("a")).top, []);
  assert.equal((await read("a", "2026-12-15")).me.score, 100);
  assert.equal((await handleDaily(new Request("https://vanillak.games/api/chemicality/daily?day=nope"), {RUN_LOGS: {}}, NOW)).status, 400);
  assert.equal((await handleDaily(new Request("https://vanillak.games/api/chemicality/daily"), {}, NOW)).status, 503);
});

test("old days are purged and the route is recognised", async t => {
  const {db, env, submit} = await environment(t);
  await submit("a", {day: dayOf(NOW), score: 100, waves: 1});
  db.prepare("INSERT INTO daily_scores (day, account_id, score, waves, victory, at) VALUES ('2026-09-01', 'a', 5, 1, 0, 0)").run();
  await purgeDaily(env, NOW);
  assert.deepEqual(db.prepare("SELECT day FROM daily_scores").all().map(row => row.day), [dayOf(NOW)]);
  assert.equal(isDaily("/api/chemicality/daily"), true);
  assert.equal(isDaily("/api/chemicality/daily/x"), false);
});

test("the new Daily Defense starts empty even if the same account has an old score", async t => {
  const {env, submit, read} = await environment(t);
  const day = dayOf(NOW);
  await submit("a", {day, score: 2300, waves: 10});
  const url = "https://vanillak.games/api/v2/chain-reaction/daily";
  const headers = {Origin: "https://vanillak.games", "Content-Type": "application/json", Authorization: "Bearer " + token("a")};
  const empty = await handleDaily(new Request(url, {headers}), env, NOW);
  assert.deepEqual(await empty.json(), {day, top: [], me: null});
  const fresh = await handleDaily(new Request(url, {headers, method: "POST", body: JSON.stringify({day, score: 50, waves: 1})}), env, NOW);
  assert.equal((await fresh.json()).me.score, 50);
  assert.equal((await read("a")).me.score, 2300);
});
