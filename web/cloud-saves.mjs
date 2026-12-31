import {gameScope} from "./game-routing.mjs";
// Cloud saves keyed by a sync code. Anyone holding the code can read and replace that save,
// so codes are long random secrets and only their hashes are stored.
import {isSessionToken, sessionAccount, sha256Hex} from "./accounts.mjs";
import {scoreSave, SCORE_VERSION} from "./score.mjs";

export const MAX_SAVE_BYTES = 1024 * 1024;
const ALPHABET = "23456789ABCDEFGHJKMNPQRSTUVWXYZ";
const CODE_LENGTH = 12;
const encoder = new TextEncoder();

function reply(status, body, extra = {}) {
  return Response.json(body, {status, headers: {"Cache-Control": "no-store", ...extra}});
}

export function newCode(random = bytes => crypto.getRandomValues(bytes)) {
  let code = "";
  while (code.length < CODE_LENGTH) {
    // Reject bytes past the last whole multiple of the alphabet so every character is equally likely.
    for (const byte of random(new Uint8Array(CODE_LENGTH))) {
      if (byte < 248 && code.length < CODE_LENGTH) code += ALPHABET[byte % ALPHABET.length];
    }
  }
  return code;
}

// Accepts "abcd-efgh-jkmn" or with spaces; returns the canonical code or null.
export function normalizeCode(text) {
  const code = String(text ?? "").toUpperCase().replace(/[\s-]/g, "");
  return code.length === CODE_LENGTH && [...code].every(c => ALPHABET.includes(c)) ? code : null;
}

async function keyFor(code, game) {
  const digest = await crypto.subtle.digest("SHA-256", encoder.encode(game.prefix + "-save:" + code));
  return [...new Uint8Array(digest)].map(b => b.toString(16).padStart(2, "0")).join("");
}

async function readSave(request, game) {
  if (Number(request.headers.get("Content-Length")) > MAX_SAVE_BYTES + 1024) throw 413;
  const text = await request.text();
  if (encoder.encode(text).byteLength > MAX_SAVE_BYTES + 1024) throw 413;
  const body = JSON.parse(text);
  const save = body?.save;
  if (typeof save !== "string" || encoder.encode(save).byteLength > MAX_SAVE_BYTES) throw 413;
  const data = JSON.parse(save);
  if (!data || typeof data !== "object" || Array.isArray(data) || !Array.isArray(data.machines) || !data.machines.length) throw 400;
  if ((data.game ?? "") !== game.id) throw 400;
  return {save, base: body.base, ...scoreSave(data)};
}

export async function handleSave(request, env, now = Date.now()) {
  const game = gameScope(request);
  if (!game) return reply(404, {error: "Unknown game"});
  const allow = {Allow: "GET, POST, PUT"};
  if (!["GET", "POST", "PUT"].includes(request.method)) return reply(405, {error: "Unsupported"}, allow);
  // Browsers omit Origin on same-origin GETs; a GET still needs the code, so only writes check it.
  if (request.method !== "GET") {
    if (request.headers.get("Origin") !== new URL(request.url).origin) return reply(403, {error: "Origin rejected"});
    if (request.headers.get("Content-Type")?.split(";")[0].trim() !== "application/json") return reply(415, {error: "Expected JSON"});
  }
  const db = env.RUN_LOGS;  // The game's one D1 database also holds the saves table.
  if (!db) return reply(503, {error: "Cloud saves unavailable"}, {"Retry-After": "60"});
  try {
    if (env.LOG_UPLOADS && !(await env.LOG_UPLOADS.limit({
      key: "saves:" + (request.headers.get("CF-Connecting-IP") || "local"),
    })).success) return reply(429, {error: "Please retry later"}, {"Retry-After": "60"});
  } catch {
    return reply(503, {error: "Cloud saves unavailable"}, {"Retry-After": "60"});
  }
  // A sync code, or a session token from signing in (accounts.mjs).
  const auth = request.headers.get("Authorization")?.replace(/^Bearer\s+/i, "") ?? "";
  let key = null;
  let account = null;
  if (request.method !== "POST") {
    if (isSessionToken(auth)) {
      try {
        account = await sessionAccount(db, auth, now, game.column);
      } catch {
        return reply(503, {error: "Cloud saves unavailable"}, {"Retry-After": "60"});
      }
      if (!account) return reply(401, {error: "Signed out"});
      key = account.save_key;
    } else {
      const code = normalizeCode(auth);
      if (!code) return reply(404, {error: "Unknown sync code"});
      key = await keyFor(code, game);
    }
  }
  let body = null;
  if (request.method !== "GET") {
    try {
      body = await readSave(request, game);
    } catch (error) {
      return reply(error === 413 ? 413 : 400, {error: "Invalid save"});
    }
  }
  try {
    if (request.method === "POST") {
      const code = newCode();
      await db.prepare("INSERT INTO saves (key, version, created_at, updated_at, save, score, stages, creatures, score_at, score_version) VALUES (?, 1, ?, ?, ?, ?, ?, ?, ?, ?)")
        .bind(await keyFor(code, game), now, now, body.save, body.score, body.stages, body.creatures, now, SCORE_VERSION).run();
      return reply(201, {code, version: 1});
    }
    if (request.method === "PUT") {
      if (!Number.isInteger(body.base) || body.base < 0) return reply(400, {error: "Invalid save"});
      // An account's first upload creates its save.
      if (account && !key && body.base === 0) {
        key = await sha256Hex(game.prefix + "-account-save:" + account.id);
        const created = await db.prepare("INSERT INTO saves (key, version, created_at, updated_at, save, score, stages, creatures, score_at, score_version) VALUES (?, 1, ?, ?, ?, ?, ?, ?, ?, ?) ON CONFLICT(key) DO NOTHING")
          .bind(key, now, now, body.save, body.score, body.stages, body.creatures, now, SCORE_VERSION).run();
        await db.prepare(`UPDATE accounts SET ${game.column} = ? WHERE id = ?`).bind(key, account.id).run();
        if (created.meta.changes === 1) return reply(200, {version: 1});
      }
      // score_at only moves when the score changes, so the first to reach a score keeps the higher rank.
      const result = key ? await db.prepare(`UPDATE saves SET save = ?, version = version + 1, updated_at = ?,
        score_at = CASE WHEN score IS ? THEN score_at ELSE ? END, score = ?, stages = ?, creatures = ?, score_version = ? WHERE key = ? AND version = ?`)
        .bind(body.save, now, body.score, now, body.score, body.stages, body.creatures, SCORE_VERSION, key, body.base).run() : {meta: {changes: 0}};
      if (result.meta.changes === 1) return reply(200, {version: body.base + 1});
    }
    const row = key ? await db.prepare("SELECT version, updated_at, save FROM saves WHERE key = ?").bind(key).first() : null;
    if (!row) return reply(404, {error: account ? "No save yet" : "Unknown sync code"});
    // A PUT reaching here lost a race with another browser: hand back what is stored now.
    return reply(request.method === "PUT" ? 409 : 200, {version: row.version, updated: row.updated_at, save: row.save});
  } catch {
    return reply(503, {error: "Cloud saves unavailable"}, {"Retry-After": "60"});
  }
}
