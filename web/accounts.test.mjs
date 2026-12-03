import {test} from "node:test";
import assert from "node:assert/strict";
import {DatabaseSync} from "node:sqlite";
import {readFileSync} from "node:fs";
import {handleAuth} from "./accounts.mjs";
import {handleSave} from "./cloud-saves.mjs";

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
  for (const file of ["0002_cloud_saves.sql", "0003_accounts.sql"]) db.exec(readFileSync(new URL("./migrations/" + file, import.meta.url), "utf8"));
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
    };}};
  }}};
  const post = (path, data, extra = {}, now = 1000) => handleAuth(new Request("https://vanillak.games" + path, {method: "POST",
    headers: {Origin: "https://vanillak.games", "Content-Type": "application/json", ...extra}, body: JSON.stringify(data)}), env, now, send);
  const saveRequest = (method, token, data) => handleSave(new Request("https://vanillak.games/api/chemicality/save", {method,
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
