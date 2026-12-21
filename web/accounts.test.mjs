import {test} from "node:test";
import assert from "node:assert/strict";
import {DatabaseSync} from "node:sqlite";
import {readFileSync} from "node:fs";
import {handleAuth} from "./accounts.mjs";
import {handleSave} from "./cloud-saves.mjs";
import {handleLeaderboard} from "./leaderboard.mjs";

const CLIENT = "test-client.apps.googleusercontent.com";
const save = n => JSON.stringify({machines: [{id: n}]});
const b64 = data => Buffer.from(typeof data === "string" ? data : JSON.stringify(data)).toString("base64url");

// One RSA key stands in for Google's signing key.
const pair = await crypto.subtle.generateKey({name: "RSASSA-PKCS1-v1_5", modulusLength: 2048, publicExponent: new Uint8Array([1, 0, 1]), hash: "SHA-256"}, true, ["sign", "verify"]);
const jwk = {...await crypto.subtle.exportKey("jwk", pair.publicKey), kid: "k1", alg: "RS256", use: "sig"};
async function idToken(claims) {
  const head = b64({alg: "RS256", kid: "k1", typ: "JWT"});
  const body = b64({iss: "https://accounts.google.com", aud: CLIENT, exp: 2e9, email_verified: true, ...claims});
  const signature = await crypto.subtle.sign("RSASSA-PKCS1-v1_5", pair.privateKey, new TextEncoder().encode(head + "." + body));
  return `${head}.${body}.${Buffer.from(signature).toString("base64url")}`;
}

function environment(t) {
  const db = new DatabaseSync(":memory:");
  for (const file of ["0002_cloud_saves.sql", "0003_accounts.sql", "0004_leaderboard.sql", "0006_split_games.sql"]) db.exec(readFileSync(new URL("./migrations/" + file, import.meta.url), "utf8"));
  t.after(() => db.close());
  const emails = [];
  const send = async (url, options) => {
    if (url.includes("googleapis")) return Response.json({keys: [jwk]});
    emails.push(JSON.parse(options.body));
    return new Response("{}", {status: 200});
  };
  const env = {GOOGLE_CLIENT_ID: CLIENT, RESEND_API_KEY: "re_test", RUN_LOGS: {prepare(sql) {
    return {bind(...args) {return {
      async run() {return {meta: {changes: Number(db.prepare(sql).run(...args).changes)}};},
      async first() {return db.prepare(sql).get(...args) ?? null;},
      async all() {return {results: db.prepare(sql).all(...args)};},
    };}};
  }}};
  const post = (path, data, extra = {}, now = 1000) => handleAuth(new Request("https://vanillak.games" + path, {method: "POST",
    headers: {Origin: "https://vanillak.games", "Content-Type": "application/json", ...extra}, body: JSON.stringify(data)}), env, now, send);
  const saveRequest = (method, token, data, game = "") => handleSave(new Request("https://vanillak.games/api/" + (game ? "v2/" + game : "chemicality") + "/save", {method,
    headers: {Authorization: "Bearer " + token, ...(data ? {Origin: "https://vanillak.games", "Content-Type": "application/json"} : {})},
    body: data ? JSON.stringify(data) : undefined}), env, 2000);
  return {db, env, emails, post, saveRequest};
}

test("a verified Google sign-in starts a session that can create and read the account's save", async t => {
  const {post, saveRequest} = environment(t);
  const response = await post("/api/auth/google", {id_token: await idToken({email: "Kallin@Example.com"})});
  assert.equal(response.status, 200);
  const {token, email} = await response.json();
  assert.equal(email, "kallin@example.com");
  assert.equal((await saveRequest("GET", token)).status, 404);
  assert.deepEqual(await (await saveRequest("PUT", token, {base: 0, save: save(1)})).json(), {version: 1});
  assert.deepEqual(await (await saveRequest("PUT", token, {base: 1, save: save(2)})).json(), {version: 2});
  assert.equal((await (await saveRequest("GET", token)).json()).save, save(2));
});

test("Google tokens for another app, unverified emails, expired or forged tokens are refused", async t => {
  const {post} = environment(t);
  for (const claims of [{aud: "someone-else"}, {email_verified: false}, {exp: 0}, {iss: "https://evil.example"}]) {
    assert.equal((await post("/api/auth/google", {id_token: await idToken({email: "a@example.com", ...claims})})).status, 401, JSON.stringify(claims));
  }
  const good = await idToken({email: "a@example.com"});
  const forged = good.split(".").slice(0, 2).join(".") + "." + b64("not a signature");
  assert.equal((await post("/api/auth/google", {id_token: forged})).status, 401);
});

test("an emailed link signs in once, and Google with the same address reaches the same save", async t => {
  const {post, emails, saveRequest} = environment(t);
  assert.equal((await post("/api/auth/email", {email: "player@example.com"})).status, 202);
  assert.equal(emails.length, 1);
  assert.equal(emails[0].from, "Chemicality <login@vanillak.games>");
  const link = emails[0].text.match(/https:\/\/vanillak\.games\/auth\/email\.html\?t=(\S+)/)[1];
  const first = await post("/api/auth/email/verify", {token: link});
  assert.equal(first.status, 200);
  const {token} = await first.json();
  await saveRequest("PUT", token, {base: 0, save: save(7)});
  assert.equal((await post("/api/auth/email/verify", {token: link})).status, 410);
  const google = await (await post("/api/auth/google", {id_token: await idToken({email: "player@example.com"})})).json();
  assert.equal((await (await saveRequest("GET", google.token)).json()).save, save(7));
});

test("links expire, repeat requests within a minute send nothing, and bad emails are refused", async t => {
  const {post, emails} = environment(t);
  await post("/api/auth/email", {email: "p@example.com"}, {}, 1000);
  assert.equal((await post("/api/auth/email", {email: "p@example.com"}, {}, 30000)).status, 202);
  assert.equal(emails.length, 1);
  const link = emails[0].text.match(/\?t=(\S+)/)[1];
  assert.equal((await post("/api/auth/email/verify", {token: link}, {}, 1000 + 16 * 60 * 1000)).status, 410);
  assert.equal((await post("/api/auth/email", {email: "not an email"})).status, 400);
  assert.equal((await handleAuth(new Request("https://vanillak.games/api/auth/email", {method: "POST",
    headers: {Origin: "https://evil.example"}, body: "{}"}), {}, 1000)).status, 403);
});

test("signing out ends the session", async t => {
  const {post, saveRequest} = environment(t);
  const {token} = await (await post("/api/auth/google", {id_token: await idToken({email: "a@example.com"})})).json();
  await post("/api/auth/signout", {}, {Authorization: "Bearer " + token});
  assert.equal((await saveRequest("GET", token)).status, 401);
});

async function signIn(post, email) {
  return (await (await post("/api/auth/google", {id_token: await idToken({email})})).json()).token;
}
const me = (env, token) => handleAuth(new Request("https://vanillak.games/api/auth/me", {headers: {Authorization: "Bearer " + token}}), env, 1000);
const board = async (env, token, game = "") => (await handleLeaderboard(new Request("https://vanillak.games/api/" + (game ? "v2/" + game : "chemicality") + "/leaderboard",
  {headers: token ? {Authorization: "Bearer " + token} : {}}), env, 3000)).json();

test("players pick a unique username, which sign-in and /me report", async t => {
  const {env, post} = environment(t);
  const a = await signIn(post, "a@example.com");
  const b = await signIn(post, "b@example.com");
  assert.deepEqual(await (await me(env, a)).json(), {email: "a@example.com", username: ""});
  const named = await post("/api/auth/username", {username: "Kallin_1"}, {Authorization: "Bearer " + a});
  assert.deepEqual(await named.json(), {username: "Kallin_1"});
  assert.equal((await (await me(env, a)).json()).username, "Kallin_1");
  assert.equal((await post("/api/auth/username", {username: "kallin_1"}, {Authorization: "Bearer " + b})).status, 409);
  for (const bad of ["ab", "has space", "me@example.com", "x".repeat(17), "Admin", "shithead"]) {
    assert.equal((await post("/api/auth/username", {username: bad}, {Authorization: "Bearer " + b})).status, 400, bad);
  }
  assert.equal((await post("/api/auth/username", {username: "Other"}, {Authorization: "Bearer s_" + "x".repeat(43)})).status, 401);
  // Changing your own name, even only its case, is allowed.
  assert.equal((await post("/api/auth/username", {username: "KALLIN_1"}, {Authorization: "Bearer " + a})).status, 200);
  assert.equal((await (await post("/api/auth/google", {id_token: await idToken({email: "a@example.com"})})).json()).username, "KALLIN_1");
});

test("the leaderboard ranks named players by score and shows your own rank", async t => {
  const {env, post, saveRequest, db} = environment(t);
  const players = [["a@example.com", "Alpha", {nw1: true}], ["b@example.com", "Bravo", {nw1: true, beacon: true}], ["c@example.com", "", {nw1: true, s1: true}]];
  const tokens = [];
  for (const [email, name, cleared] of players) {
    const token = await signIn(post, email);
    tokens.push(token);
    if (name) await post("/api/auth/username", {username: name}, {Authorization: "Bearer " + token});
    // Creatures of unknown species count for nothing, which keeps these scores to stages alone.
    await saveRequest("PUT", token, {base: 0, save: JSON.stringify({machines: [{id: 1}], cleared})});
  }
  // Sync-code saves have no name and never appear.
  await handleSave(new Request("https://vanillak.games/api/chemicality/save", {method: "POST",
    headers: {Origin: "https://vanillak.games", "Content-Type": "application/json"},
    body: JSON.stringify({save: JSON.stringify({machines: [{id: 1}], cleared: {beacon: true, nw1: true, s1: true}})})}), env, 2000);
  const view = await board(env, tokens[0]);
  assert.deepEqual(view.top, [{rank: 1, name: "Bravo", score: 2100, stages: 2, creatures: 0}, {rank: 2, name: "Alpha", score: 100, stages: 1, creatures: 0}]);
  assert.deepEqual(view.me, {rank: 2, name: "Alpha", score: 100, stages: 1, creatures: 0, stagePoints: 100, squadPoints: 0});
  assert.equal((await board(env, tokens[2])).me, null);
  assert.equal((await board(env)).me, null);
  // Saves from before scores existed, or scored under older rules, are scored when the leaderboard is read.
  db.prepare("UPDATE saves SET score = NULL, stages = NULL, score_version = NULL").run();
  assert.deepEqual((await board(env)).top.map(row => row.score), [2100, 100]);
  db.prepare("UPDATE saves SET score = 5, score_version = 0").run();
  assert.deepEqual((await board(env)).top.map(row => row.score), [2100, 100]);
});

test("one VanillaK login has independent saves and ranks for both games and the old campaign", async t => {
  const {env, post, saveRequest, db} = environment(t);
  const token = await signIn(post, "explorer@example.com");
  await post("/api/auth/username", {username: "Explorer"}, {Authorization: "Bearer " + token});
  const games = ["", "chemicality", "chain-reaction"];
  const saves = [
    JSON.stringify({machines: [{}], cleared: {beacon: true}}),
    JSON.stringify({game: "chemicality", machines: [{}], field_missions: {"nw-1": true, "nw-2": true, unknown: true}}),
    JSON.stringify({game: "chain-reaction", machines: [{}], cleared: {nw1: true}}),
  ];
  for (const [i, game] of games.entries()) {
    assert.equal((await saveRequest("GET", token, null, game)).status, 404);
    assert.deepEqual((await board(env, token, game)).top, []);
    assert.equal((await saveRequest("PUT", token, {base: 0, save: saves[i]}, game)).status, 200);
    assert.equal((await saveRequest("PUT", token, {base: 1, save: saves[(i + 1) % 3]}, game)).status, 400);
    assert.equal((await saveRequest("PUT", token, {base: 0, save: saves[i]}, game)).status, 409);
  }
  assert.equal(db.prepare("SELECT COUNT(*) AS n FROM saves").get().n, 3);
  for (const [i, game] of games.entries()) {
    const row = await (await saveRequest("GET", token, null, game)).json();
    assert.equal(row.save, saves[i]);
    assert.equal(row.version, 1);
    const view = await board(env, token, game);
    assert.equal(view.top.length, 1);
    assert.equal(view.me.score, [2000, 500, 100][i]);
  }
  const {code} = await (await saveRequest("POST", "", {save: saves[2]}, games[2])).json();
  assert.equal((await saveRequest("GET", code, null, games[2])).status, 200);
  assert.equal((await saveRequest("GET", code, null, games[1])).status, 404);
  assert.equal((await saveRequest("GET", code)).status, 404);
});

test("Google and email links return the player to the requesting game", async t => {
  const {env, post, emails} = environment(t);
  const email = "defense@example.com";
  assert.equal((await post("/api/auth/email", {email, game: "chain-reaction"})).status, 202);
  assert.match(emails[0].text, /Chain Reaction/);
  assert.match(emails[0].text, /&game=chain-reaction/);
  for (const game of ["chain-reaction", "chemicality", "unknown"]) {
    const first = new Request("https://vanillak.games/api/auth/google/start?nonce=0123456789abcdef&game=" + game);
    const url = new URL((await handleAuth(first, env)).headers.get("Location"));
    assert.equal(url.searchParams.get("state"), game === "unknown" ? null : game);
  }
});
