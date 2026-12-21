// Sign-in for cloud saves: Google (an ID token checked against Google's keys) or a one-time
// link emailed through Resend. Either one starts a session whose token the browser keeps and
// sends instead of a sync code.
const encoder = new TextEncoder();
const SESSION_MS = 365 * 24 * 60 * 60 * 1000;
const LINK_MS = 15 * 60 * 1000;
const LINK_COOLDOWN_MS = 60 * 1000;
const GOOGLE_ISSUERS = ["accounts.google.com", "https://accounts.google.com"];
const SITE = "https://vanillak.games";

function reply(status, body, extra = {}) {
  return Response.json(body, {status, headers: {"Cache-Control": "no-store", ...extra}});
}

const base64url = bytes => btoa(String.fromCharCode(...bytes)).replace(/\+/g, "-").replace(/\//g, "_").replace(/=+$/, "");
const unbase64url = text => Uint8Array.from(atob(text.replace(/-/g, "+").replace(/_/g, "/")), c => c.charCodeAt(0));
const newToken = prefix => prefix + base64url(crypto.getRandomValues(new Uint8Array(32)));

export const isSessionToken = token => /^s_[A-Za-z0-9_-]{43}$/.test(token);

export async function sha256Hex(text) {
  const digest = await crypto.subtle.digest("SHA-256", encoder.encode(text));
  return [...new Uint8Array(digest)].map(b => b.toString(16).padStart(2, "0")).join("");
}

export function normalizeEmail(text) {
  const email = String(text ?? "").trim().toLowerCase();
  return email.length <= 254 && /^[^\s@]+@[^\s@]+\.[^\s@]+$/.test(email) ? email : null;
}

// Public names on the leaderboard: letters, numbers and underscores, and never an email.
const RESERVED = ["admin", "administrator", "moderator", "vanillak", "chemicality", "support", "system", "guest", "anonymous", "null", "undefined"];
const BLOCKED = ["fuck", "shit", "cunt", "nigg", "fag", "rape", "nazi", "hitler", "whore", "slut", "bitch", "cock", "pussy", "penis", "vagina", "retard"];

export function checkUsername(text) {
  const name = String(text ?? "").trim();
  if (!/^[A-Za-z0-9_]{3,16}$/.test(name)) return {error: "invalid"};
  const lower = name.toLowerCase();
  if (RESERVED.includes(lower) || BLOCKED.some(word => lower.includes(word))) return {error: "blocked"};
  return {name};
}

const bearer = request => request.headers.get("Authorization")?.replace(/^Bearer\s+/i, "") ?? "";

export async function sessionAccount(db, token, now, column = "save_key") {
  if (!["save_key", "expedition_save_key", "chain_save_key"].includes(column)) throw new Error("Unknown save slot");
  if (!isSessionToken(token)) return null;
  return db.prepare(`SELECT a.id, a.email, a.${column} AS save_key, a.username FROM sessions s JOIN accounts a ON a.id = s.account_id
    WHERE s.key = ? AND s.expires_at > ?`).bind(await sha256Hex(token), now).first();
}

async function startSession(db, email, now) {
  await db.prepare("INSERT INTO accounts (id, email, created_at) VALUES (?, ?, ?) ON CONFLICT(email) DO NOTHING")
    .bind(crypto.randomUUID(), email, now).run();
  const account = await db.prepare("SELECT id, username FROM accounts WHERE email = ?").bind(email).first();
  const token = newToken("s_");
  await db.prepare("INSERT INTO sessions (key, account_id, created_at, expires_at) VALUES (?, ?, ?, ?)")
    .bind(await sha256Hex(token), account.id, now, now + SESSION_MS).run();
  return reply(200, {token, email, username: account.username ?? ""});
}

// Google's signing keys rotate; keep them for an hour and refetch when an unknown key appears.
let googleKeys = {};
let googleKeysAt = 0;
async function googleKey(kid, now, send) {
  if (!googleKeys[kid] || now - googleKeysAt > 3600 * 1000) {
    const response = await send("https://www.googleapis.com/oauth2/v3/certs");
    googleKeys = Object.fromEntries((await response.json()).keys.map(key => [key.kid, key]));
    googleKeysAt = now;
  }
  return googleKeys[kid];
}

export async function verifyGoogleToken(idToken, clientId, now, send = fetch) {
  const [head, body, signature] = String(idToken).split(".");
  if (!signature) return null;
  const header = JSON.parse(new TextDecoder().decode(unbase64url(head)));
  const claims = JSON.parse(new TextDecoder().decode(unbase64url(body)));
  const jwk = header.alg === "RS256" ? await googleKey(header.kid, now, send) : null;
  if (!jwk) return null;
  const key = await crypto.subtle.importKey("jwk", jwk, {name: "RSASSA-PKCS1-v1_5", hash: "SHA-256"}, false, ["verify"]);
  if (!await crypto.subtle.verify("RSASSA-PKCS1-v1_5", key, unbase64url(signature), encoder.encode(head + "." + body))) return null;
  if (!GOOGLE_ISSUERS.includes(claims.iss) || claims.aud !== clientId || claims.exp * 1000 < now || claims.email_verified !== true) return null;
  return normalizeEmail(claims.email);
}

function linkEmail(link, title) {
  const text = `Open this link to sign in to ${title} and load your cloud save:\n\n${link}\n\nIt works once and expires in 15 minutes. If you didn't ask for it, ignore this email.`;
  const html = `<div style="font-family:Arial,sans-serif;font-size:16px;line-height:1.5;color:#1b2a30">
<p>Open this link to sign in to <b>${title}</b> and load your cloud save:</p>
<p><a href="${link}" style="display:inline-block;padding:12px 20px;background:#e2bf82;color:#0b141c;text-decoration:none;border-radius:4px;font-weight:bold">Sign in to ${title}</a></p>
<p style="color:#5b6b70;font-size:14px">It works once and expires in 15 minutes. If you didn't ask for it, ignore this email.</p></div>`;
  return {text, html};
}

async function body(request) {
  try { return await request.json(); } catch { return null; }
}

export async function handleAuth(request, env, now = Date.now(), send = fetch) {
  const url = new URL(request.url);
  const db = env.RUN_LOGS;
  if (url.pathname === "/api/auth/google/start" && request.method === "GET") {
    // A same-origin URL for the popup, so the page doesn't need to know the client ID.
    const nonce = url.searchParams.get("nonce") || "";
    if (!env.GOOGLE_CLIENT_ID || !/^[A-Za-z0-9_-]{16,64}$/.test(nonce)) return reply(400, {error: "Google sign-in unavailable"});
    const google = new URL("https://accounts.google.com/o/oauth2/v2/auth");
    google.search = new URLSearchParams({client_id: env.GOOGLE_CLIENT_ID, redirect_uri: SITE + "/auth/google.html",
      response_type: "id_token", scope: "openid email", nonce, prompt: "select_account"}).toString();
    const game = url.searchParams.get("game");
    if (["chemicality", "chain-reaction"].includes(game)) google.searchParams.set("state", game);
    return Response.redirect(google.href, 302);
  }
  if (url.pathname === "/api/auth/me" && request.method === "GET") {
    if (!db) return reply(503, {error: "Sign-in unavailable"});
    try {
      const account = await sessionAccount(db, bearer(request), now);
      return account ? reply(200, {email: account.email, username: account.username ?? ""}) : reply(401, {error: "Signed out"});
    } catch {
      return reply(503, {error: "Sign-in unavailable"});
    }
  }
  if (request.method !== "POST") return reply(405, {error: "Unsupported"}, {Allow: "POST"});
  if (request.headers.get("Origin") !== url.origin) return reply(403, {error: "Origin rejected"});
  if (!db) return reply(503, {error: "Sign-in unavailable"});
  const data = await body(request);
  try {
    switch (url.pathname) {
      case "/api/auth/google": {
        const email = env.GOOGLE_CLIENT_ID ? await verifyGoogleToken(data?.id_token, env.GOOGLE_CLIENT_ID, now, send).catch(() => null) : null;
        return email ? startSession(db, email, now) : reply(401, {error: "Google sign-in failed"});
      }
      case "/api/auth/email": {
        const email = normalizeEmail(data?.email);
        if (!email) return reply(400, {error: "Invalid email"});
        if (!env.RESEND_API_KEY) return reply(503, {error: "Email sign-in unavailable"});
        if (env.AUTH_EMAILS && !(await env.AUTH_EMAILS.limit({key: "email:" + (request.headers.get("CF-Connecting-IP") || "local")})).success) {
          return reply(429, {error: "Please wait a minute"}, {"Retry-After": "60"});
        }
        // One email a minute per address, without revealing whether one was just sent.
        const recent = await db.prepare("SELECT 1 FROM email_links WHERE email = ? AND created_at > ?").bind(email, now - LINK_COOLDOWN_MS).first();
        if (recent) return reply(202, {ok: true});
        const token = newToken("e_");
        await db.prepare("INSERT INTO email_links (key, email, created_at, expires_at) VALUES (?, ?, ?, ?)")
          .bind(await sha256Hex(token), email, now, now + LINK_MS).run();
        const game = ["chemicality", "chain-reaction"].includes(data.game) ? data.game : "";
        const title = game === "chain-reaction" ? "Chain Reaction" : "Chemicality";
        const message = linkEmail(`${SITE}/auth/email.html?t=${token}` + (game ? "&game=" + game : ""), title);
        const sent = await send("https://api.resend.com/emails", {method: "POST",
          headers: {Authorization: "Bearer " + env.RESEND_API_KEY, "Content-Type": "application/json"},
          body: JSON.stringify({from: `${title} <login@vanillak.games>`, to: [email], subject: `Your ${title} sign-in link`, ...message})});
        return sent.ok ? reply(202, {ok: true}) : reply(502, {error: "Couldn't send the email"});
      }
      case "/api/auth/email/verify": {
        const token = String(data?.token ?? "");
        if (!/^e_[A-Za-z0-9_-]{43}$/.test(token)) return reply(400, {error: "Invalid link"});
        const link = await db.prepare("DELETE FROM email_links WHERE key = ? AND expires_at > ? RETURNING email")
          .bind(await sha256Hex(token), now).first();
        return link ? startSession(db, link.email, now) : reply(410, {error: "This link has expired or was already used"});
      }
      case "/api/auth/username": {
        const account = await sessionAccount(db, bearer(request), now);
        if (!account) return reply(401, {error: "Signed out"});
        const {name, error} = checkUsername(data?.username);
        if (error) return reply(400, {error});
        const taken = await db.prepare("SELECT 1 FROM accounts WHERE username = ? COLLATE NOCASE AND id != ?").bind(name, account.id).first();
        if (taken) return reply(409, {error: "taken"});
        try {
          await db.prepare("UPDATE accounts SET username = ? WHERE id = ?").bind(name, account.id).run();
        } catch {
          return reply(409, {error: "taken"});  // Lost a race for the same name (unique index).
        }
        return reply(200, {username: name});
      }
      case "/api/auth/signout": {
        const token = bearer(request);
        if (isSessionToken(token)) await db.prepare("DELETE FROM sessions WHERE key = ?").bind(await sha256Hex(token)).run();
        return reply(200, {ok: true});
      }
    }
    return reply(404, {error: "Not found"});
  } catch {
    return reply(503, {error: "Sign-in unavailable"});
  }
}

export async function purgeAuth(env, now = Date.now()) {
  if (!env.RUN_LOGS) return;
  await env.RUN_LOGS.prepare("DELETE FROM sessions WHERE expires_at < ?").bind(now).run();
  await env.RUN_LOGS.prepare("DELETE FROM email_links WHERE expires_at < ?").bind(now).run();
}
