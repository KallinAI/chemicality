// The daily defense board. Everyone plays the same stage, seed, squad and pressures on a UTC day
// (Game.daily_spec), so a score reflects how the run was played, not what the save holds.
// The game works the score out (Game.daily_score); this keeps each named player's best for the day.
import {sessionAccount} from "./accounts.mjs";

export const TOP = 20;
// The most Game.daily_score can give: every wave of the longest stage, a win, a full reactor,
// the Charge cap and the whole pace bonus (data/economy.json "daily.score").
export const MAX_SCORE = 7000;
const KEEP_DAYS = 60;
const DAY_MS = 24 * 60 * 60 * 1000;

function reply(status, body) {
  return Response.json(body, {status, headers: {"Cache-Control": "no-store"}});
}

export const dayOf = ms => new Date(ms).toISOString().slice(0, 10);
const isDay = text => /^\d{4}-\d{2}-\d{2}$/.test(text) && !Number.isNaN(Date.parse(text + "T00:00:00Z"));

async function board(db, day, account, table) {
  const {results} = await db.prepare(`SELECT a.username AS name, d.score, d.waves, d.victory FROM ${table} d
    JOIN accounts a ON a.id = d.account_id WHERE d.day = ? AND a.username IS NOT NULL ORDER BY d.score DESC, d.at ASC LIMIT ?`).bind(day, TOP).all();
  const top = results.map((row, i) => ({rank: i + 1, name: row.name, score: row.score, waves: row.waves, victory: !!row.victory}));
  let me = null;
  if (account?.username) {
    const mine = await db.prepare(`SELECT score, at FROM ${table} WHERE day = ? AND account_id = ?`).bind(day, account.id).first();
    if (mine) {
      const ahead = await db.prepare(`SELECT COUNT(*) AS n FROM ${table} d JOIN accounts a ON a.id = d.account_id
        WHERE d.day = ? AND a.username IS NOT NULL AND (d.score > ? OR (d.score = ? AND d.at < ?))`).bind(day, mine.score, mine.score, mine.at).first();
      me = {rank: ahead.n + 1, name: account.username, score: mine.score};
    }
  }
  return {day, top, me};
}

export async function handleDaily(request, env, now = Date.now()) {
  if (!["GET", "POST"].includes(request.method)) return reply(405, {error: "Unsupported"});
  const table = new URL(request.url).pathname === "/api/v2/chain-reaction/daily" ? "chain_daily_scores" : "daily_scores";
  const db = env.RUN_LOGS;
  if (!db) return reply(503, {error: "Daily board unavailable"});
  try {
    const token = request.headers.get("Authorization")?.replace(/^Bearer\s+/i, "") ?? "";
    const account = token ? await sessionAccount(db, token, now) : null;
    if (request.method === "GET") {
      const day = new URL(request.url).searchParams.get("day") ?? dayOf(now);
      if (!isDay(day)) return reply(400, {error: "Bad day"});
      return reply(200, await board(db, day, account, table));
    }
    if (request.headers.get("Origin") !== new URL(request.url).origin) return reply(403, {error: "Origin rejected"});
    if (request.headers.get("Content-Type")?.split(";")[0].trim() !== "application/json") return reply(415, {error: "Expected JSON"});
    if (!account) return reply(401, {error: "Sign in"});
    const body = await request.json().catch(() => null);
    const day = String(body?.day ?? "");
    const score = body?.score;
    const waves = body?.waves;
    // A run that started just before midnight UTC may finish after it, so yesterday is still accepted.
    if (!isDay(day) || ![dayOf(now), dayOf(now - DAY_MS)].includes(day)) return reply(400, {error: "Bad day"});
    if (!Number.isInteger(score) || score < 0 || score > MAX_SCORE || !Number.isInteger(waves) || waves < 0 || waves > 40) return reply(400, {error: "Bad score"});
    await db.prepare(`INSERT INTO ${table} (day, account_id, score, waves, victory, at) VALUES (?, ?, ?, ?, ?, ?)
      ON CONFLICT(day, account_id) DO UPDATE SET score = excluded.score, waves = excluded.waves, victory = excluded.victory, at = excluded.at
      WHERE excluded.score > ${table}.score`).bind(day, account.id, score, waves, body.victory ? 1 : 0, now).run();
    return reply(200, await board(db, day, account, table));
  } catch {
    return reply(503, {error: "Daily board unavailable"});
  }
}

export async function purgeDaily(env, now = Date.now()) {
  if (!env.RUN_LOGS) return;
  for (const table of ["daily_scores", "chain_daily_scores"]) {
    await env.RUN_LOGS.prepare(`DELETE FROM ${table} WHERE day < ?`).bind(dayOf(now - KEEP_DAYS * DAY_MS)).run();
  }
}
