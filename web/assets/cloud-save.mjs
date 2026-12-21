// Keeps one browser's save in step with the cloud copy for its sync code. Each upload names
// the cloud version it was based on, so progress from another browser is never overwritten
// silently: the server refuses the upload and the player chooses which save to keep.
// A signed-in browser keeps its session token where a sync code would go; the sign-in pages
// (web/auth/) write it with `fresh` set, and the first start() decides which save to keep.
export const STATE_KEY = "vanillak.chemicality.cloud-save.v1";
export function stateKeyFor(game) {
  return game ? `vanillak.${game}.cloud-save.v2` : STATE_KEY;
}

export function createCloudSaveClient({game = "", storage = null, fetch: send = globalThis.fetch,
  setTimer = setTimeout, clearTimer = clearTimeout, now = Date.now} = {}) {
  const root = game ? "/api/v2/" + game : "/api/chemicality";
  const stateKey = stateKeyFor(game);
  const blank = () => ({code: "", account: "", base: 0, dirty: false, synced: 0, fresh: false});
  let state = blank();
  function load() {
    state = blank();
    try {
      const saved = JSON.parse(storage?.getItem(stateKey) || "null");
      if (saved && typeof saved.code === "string" && Number.isInteger(saved.base)) state = {...state, ...saved};
    } catch { /* Fall back to an unlinked browser. */ }
  }
  load();
  let status = state.code ? "pending" : "off";
  let latest = null;  // Save text waiting to upload; lost on reload, so the game resends it after start().
  let conflict = null;
  let timer = null;
  let pending = null;
  let retryDelay = 15000;
  let onConflict = () => {};

  function persist() {
    try {
      if (state.code) storage?.setItem(stateKey, JSON.stringify(state));
      else storage?.removeItem(stateKey);
    } catch { /* Without storage the link lasts for this session only. */ }
  }

  async function request(method, {code = state.code, body, keepalive = false} = {}) {
    const headers = {};
    if (code) headers.Authorization = "Bearer " + code;
    if (body) headers["Content-Type"] = "application/json";
    const response = await send(root + "/save", {
      method, headers, mode: "same-origin", credentials: "omit",
      body: body ? JSON.stringify(body) : undefined,
      keepalive: Boolean(keepalive && body && JSON.stringify(body).length < 60000),
      signal: AbortSignal.timeout(10000),
    });
    let data = null;
    try { data = await response.json(); } catch { /* Error pages need not be JSON. */ }
    return {status: response.status, data};
  }

  function forget(next) {
    if (timer !== null) { clearTimer(timer); timer = null; }
    state = blank();
    latest = null;
    conflict = null;
    status = next;
    persist();
  }

  function schedule(delay) {
    if (!state.code || latest === null || conflict) return;
    if (timer !== null) clearTimer(timer);
    timer = setTimer(() => { timer = null; void flush(); }, delay);
  }

  async function upload(keepalive) {
    if (!state.code || latest === null || conflict) return;
    const sent = latest;
    try {
      const {status: code, data} = await request("PUT", {body: {base: state.base, save: sent}, keepalive});
      if (code === 200) {
        state.base = data.version;
        state.synced = now();
        if (latest === sent) { latest = null; state.dirty = false; }
        status = state.dirty ? "pending" : "synced";
        retryDelay = 15000;
        schedule(3000);  // A save made during the upload still needs sending.
      } else if (code === 409) {
        conflict = data;
        status = "conflict";
        onConflict(data.save, data.updated);
      } else if (code === 401) {
        forget("signed-out");
      } else if (code === 404) {
        status = "missing";
      } else {
        throw new Error("Cloud save unavailable");
      }
    } catch {
      status = "offline";
      retryDelay = Math.min(retryDelay * 2, 300000);
      schedule(retryDelay);
    }
    persist();
  }

  function flush({keepalive = false} = {}) {
    if (timer !== null) { clearTimer(timer); timer = null; }
    if (pending) return pending.then(() => flush({keepalive}));
    pending = upload(keepalive).finally(() => { pending = null; });
    return pending;
  }

  return {
    get code() { return state.code; },
    get status() { return status; },
    get synced() { return state.synced; },
    get account() { return state.account; },
    set onConflict(callback) { onConflict = callback; },

    // Called once the game has loaded its local save. "cloud" means another browser saved
    // newer progress and this one had nothing new, so the game should switch to it.
    async start() {
      if (!state.code) return {result: "off"};
      try {
        const {status: code, data} = await request("GET");
        if (code === 401) { forget("signed-out"); return {result: "signed-out"}; }
        // A new account has no save yet: the game uploads its own if it has one.
        if (code === 404 && state.account) {
          state = {...state, fresh: false, base: 0};
          status = "synced";
          persist();
          return {result: "fresh-empty"};
        }
        if (code === 404) { status = "missing"; return {result: "missing"}; }
        if (code !== 200) throw new Error("Cloud save unavailable");
        // Just signed in: the game keeps the account's save unless this browser has its own.
        if (state.fresh) {
          state.fresh = false;
          persist();
          conflict = data;
          status = "conflict";
          return {result: "fresh", save: data.save, updated: data.updated};
        }
        if (data.version === state.base) {
          status = state.dirty ? "pending" : "synced";
          return {result: state.dirty ? "local" : "same"};
        }
        if (data.version > state.base && !state.dirty) {
          state.base = data.version;
          state.synced = now();
          status = "synced";
          persist();
          return {result: "cloud", save: data.save, updated: data.updated};
        }
        conflict = data;
        status = "conflict";
        return {result: "conflict", save: data.save, updated: data.updated};
      } catch {
        status = "offline";
        return {result: "offline"};
      }
    },

    async create(save) {
      try {
        const {status: code, data} = await request("POST", {code: "", body: {save}});
        if (code !== 201) throw new Error("Cloud save unavailable");
        state = {code: data.code, base: data.version, dirty: false, synced: now()};
        latest = null;
        conflict = null;
        status = "synced";
        persist();
        return {result: "ok", code: data.code};
      } catch {
        return {result: "offline"};
      }
    },

    // Links this browser to an existing code; the game replaces its save with the cloud copy.
    async link(text) {
      const code = String(text ?? "").toUpperCase().replace(/[\s-]/g, "");
      if (!/^[2-9A-HJKMNP-Z]{12}$/.test(code)) return {result: "invalid"};
      try {
        const {status: reply, data} = await request("GET", {code});
        if (reply === 404) return {result: "unknown"};
        if (reply !== 200) throw new Error("Cloud save unavailable");
        state = {code, base: data.version, dirty: false, synced: now()};
        latest = null;
        conflict = null;
        status = "synced";
        persist();
        return {result: "ok", save: data.save};
      } catch {
        return {result: "offline"};
      }
    },

    unlink() { forget("off"); },

    // Re-reads the link after a sign-in page in another window changed it.
    reload() {
      if (timer !== null) { clearTimer(timer); timer = null; }
      load();
      latest = null;
      conflict = null;
      status = state.code ? "pending" : "off";
    },

    async signOut() {
      const token = state.code;
      forget("off");
      try { await send("/api/auth/signout", {method: "POST", headers: {Authorization: "Bearer " + token, "Content-Type": "application/json"}, body: "{}", credentials: "omit"}); } catch { /* The session expires on its own. */ }
    },

    async requestEmail(email) {
      try {
        const response = await send("/api/auth/email", {method: "POST", headers: {"Content-Type": "application/json"},
          body: JSON.stringify(game ? {email, game} : {email}), credentials: "omit", signal: AbortSignal.timeout(10000)});
        return {202: "sent", 400: "invalid", 429: "busy"}[response.status] ?? "unavailable";
      } catch {
        return "offline";
      }
    },

    // The signed-in player's public username ("" until they pick one).
    async profile() {
      if (!state.account) return {result: "off"};
      try {
        const response = await send("/api/auth/me", {headers: {Authorization: "Bearer " + state.code}, credentials: "omit", signal: AbortSignal.timeout(10000)});
        if (response.status === 401) { forget("signed-out"); return {result: "signed-out"}; }
        if (!response.ok) throw new Error("Unavailable");
        return {result: "ok", username: (await response.json()).username};
      } catch {
        return {result: "offline"};
      }
    },

    async setUsername(username) {
      try {
        const response = await send("/api/auth/username", {method: "POST", headers: {Authorization: "Bearer " + state.code, "Content-Type": "application/json"},
          body: JSON.stringify({username}), credentials: "omit", signal: AbortSignal.timeout(10000)});
        if (response.status === 401) { forget("signed-out"); return {result: "signed-out"}; }
        const data = await response.json().catch(() => ({}));
        if (response.ok) return {result: "ok", username: data.username};
        return {result: response.status === 409 ? "taken" : response.status === 400 ? data.error : "offline"};
      } catch {
        return {result: "offline"};
      }
    },

    // Top players, plus this player's own rank when signed in, as JSON text for the game to read.
    async leaderboard() {
      try {
        const headers = state.account ? {Authorization: "Bearer " + state.code} : {};
        const response = await send(root + "/leaderboard", {headers, credentials: "omit", signal: AbortSignal.timeout(10000)});
        if (!response.ok) throw new Error("Unavailable");
        return {result: "ok", text: await response.text()};
      } catch {
        return {result: "offline", text: ""};
      }
    },

    // The daily defense board for a UTC day, as JSON text. Signed-in players also get their own rank.
    async dailyBoard(day) {
      try {
        const headers = state.account ? {Authorization: "Bearer " + state.code} : {};
        const response = await send(root + "/daily?day=" + encodeURIComponent(day), {headers, credentials: "omit", signal: AbortSignal.timeout(10000)});
        if (!response.ok) throw new Error("Unavailable");
        return {result: "ok", text: await response.text()};
      } catch {
        return {result: "offline", text: ""};
      }
    },

    // Posts a finished daily run. The server keeps the player's best for the day and answers with the board.
    async submitDaily(run) {
      if (!state.account) return {result: "off", text: ""};
      try {
        const response = await send(root + "/daily", {method: "POST", headers: {Authorization: "Bearer " + state.code, "Content-Type": "application/json"},
          body: JSON.stringify(run), credentials: "omit", signal: AbortSignal.timeout(10000)});
        if (response.status === 401) { forget("signed-out"); return {result: "signed-out", text: ""}; }
        if (!response.ok) throw new Error("Unavailable");
        return {result: "ok", text: await response.text()};
      } catch {
        return {result: "offline", text: ""};
      }
    },

    push(save, delay = 3000) {
      if (!state.code) return;
      latest = save;
      state.dirty = true;
      if (!conflict) status = "pending";
      persist();
      schedule(delay);
    },

    // After a conflict: "cloud" adopts the cloud copy; "local" uploads this browser's save over it.
    resolve(choice, save) {
      if (!conflict) return;
      state.base = conflict.version;
      conflict = null;
      if (choice === "local") {
        latest = save;
        state.dirty = true;
        status = "pending";
        persist();
        void flush();
      } else {
        latest = null;
        state.dirty = false;
        state.synced = now();
        status = "synced";
        persist();
      }
    },

    flush,
    dispose() { if (timer !== null) clearTimer(timer); },
  };
}
