import {gameScope} from "./game-routing.mjs";
// The leaderboard: signed-in players with a username, ranked by their save's score (score.mjs).
// Sync-code saves have no name and stay off it. A session token, when sent, adds the player's own
// rank and how their score splits between stages and squad.
import {sessionAccount} from "./accounts.mjs";
import {scoreSave, SCORE_VERSION} from "./score.mjs";

export const TOP = 50;

function reply(status, body) {
  return Response.json(body, {status, headers: {"Cache-Control": "no-store"}});
}

const parse = text => { try { return JSON.parse(text); } catch { return null; } };

// Saves uploaded before scores existed, or scored under older rules, are scored again here.
async function rescore(db, now, game) {
  const {results} = await db.prepare(`SELECT s.key, s.save FROM saves s JOIN accounts a ON a.${game.column} = s.key
    WHERE a.username IS NOT NULL AND (s.score_version IS NULL OR s.score_version != ?)`).bind(SCORE_VERSION).all();
  for (const row of results) {
    const {score, stages, creatures} = scoreSave(parse(row.save));
    await db.prepare(`UPDATE saves SET score_at = CASE WHEN score IS ? THEN score_at ELSE ? END, score = ?, stages = ?, creatures = ?,
      score_version = ? WHERE key = ?`).bind(score, now, score, stages, creatures, SCORE_VERSION, row.key).run();
  }
}

export async function handleLeaderboard(request, env, now = Date.now()) {
  const game = gameScope(request);
  if (!game) return reply(404, {error: "Unknown game"});
  if (request.method !== "GET") return reply(405, {error: "Unsupported"});
  const db = env.RUN_LOGS;
  if (!db) return reply(503, {error: "Leaderboard unavailable"});
  try {
    await rescore(db, now, game);
    const {results} = await db.prepare(`SELECT a.username AS name, s.score, s.stages, s.creatures FROM accounts a JOIN saves s ON s.key = a.${game.column}
      WHERE a.username IS NOT NULL ORDER BY s.score DESC, s.score_at ASC LIMIT ?`).bind(TOP).all();
    const top = results.map((row, i) => ({rank: i + 1, ...row}));
    let me = null;
    const token = request.headers.get("Authorization")?.replace(/^Bearer\s+/i, "") ?? "";
    const account = token ? await sessionAccount(db, token, now, game.column) : null;
    if (account?.username && account.save_key) {
      const mine = await db.prepare("SELECT score, score_at, save FROM saves WHERE key = ?").bind(account.save_key).first();
      if (mine) {
        const ahead = await db.prepare(`SELECT COUNT(*) AS n FROM accounts a JOIN saves s ON s.key = a.${game.column}
          WHERE a.username IS NOT NULL AND (s.score > ? OR (s.score = ? AND s.score_at < ?))`).bind(mine.score, mine.score, mine.score_at).first();
        const {score, stages, creatures, stagePoints, squadPoints} = scoreSave(parse(mine.save));
        me = {rank: ahead.n + 1, name: account.username, score, stages, creatures, stagePoints, squadPoints};
      }
    }
    return reply(200, {top, me});
  } catch {
    return reply(503, {error: "Leaderboard unavailable"});
  }
}
