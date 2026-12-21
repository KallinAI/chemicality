// Best-effort playtest uploads. Failures must never interrupt the game.
const PREFERENCE_KEY = "vanillak.towers.share-runs.v1";
const MAX_LOG_BYTES = 512 * 1024;
const MAX_QUEUE_BYTES = 1024 * 1024;
const encoder = new TextEncoder();

export function createRunLogClient({game = "", build, storage = null, enabled = true,
  fetch: send = globalThis.fetch, uuid = () => crypto.randomUUID(),
  setTimer = setTimeout, clearTimer = clearTimeout} = {}) {
  const QUEUE_KEY = game === "chain-reaction" ? "vanillak.chain-reaction.pending-runs.v1" : "vanillak.towers.pending-runs.v1";
  const endpoint = game === "chain-reaction" ? "/api/chain-reaction/runs" : "/api/chemicality/runs";
  let queue = [];
  let current = null;
  let pending = null;
  let timer = null;
  let storageTimer = null;
  let retryDelay = 15000;
  let flushAgain = false;
  let disposed = false;
  try {
    enabled = enabled && storage?.getItem(PREFERENCE_KEY) !== "off";
    const restored = JSON.parse(storage?.getItem(QUEUE_KEY) || "[]");
    if (Array.isArray(restored)) queue = restored.filter(entry =>
      typeof entry.id === "string" && /^[0-9a-f]{16}$/.test(entry.build)
      && typeof entry.log === "string" && entry.log.startsWith("{")
      && encoder.encode(entry.log).byteLength <= MAX_LOG_BYTES,
    ).slice(-8).map(entry => ({...entry, bytes: encoder.encode(entry.log).byteLength, dirty: true, revision: 0}));
  } catch { queue = []; }
  if (!enabled) queue = [];

  function trimQueue() {
    // Bound queued offline data separately from the game's save files.
    while (queue.length > 8 || queue.reduce((n, entry) => n + entry.bytes, 0) > MAX_QUEUE_BYTES) {
      const index = queue.findIndex(entry => entry !== current);
      if (index < 0) break;
      queue.splice(index, 1);
    }
  }

  function persist() {
    if (storageTimer !== null) { clearTimer(storageTimer); storageTimer = null; }
    trimQueue();
    try {
      if (queue.length) storage?.setItem(QUEUE_KEY, JSON.stringify(queue));
      else storage?.removeItem(QUEUE_KEY);
    } catch { /* Private browsing or a full quota still permits uploads from RAM. */ }
  }

  function schedulePersistence() {
    trimQueue();
    // Keep growing-queue serialization and synchronous storage off gameplay callbacks.
    if (storageTimer === null) storageTimer = setTimer(() => {
      storageTimer = null;
      persist();
    }, 1000);
  }

  function schedule(delay = 15000) {
    if (!enabled || disposed || !queue.some(entry => entry.dirty)) return;
    if (timer !== null) {
      if (delay !== 0) return;
      clearTimer(timer);
    }
    timer = setTimer(() => { timer = null; void flush(); }, delay);
  }

  function record(serialized) {
    if (!enabled || disposed || !/^[0-9a-f]{16}$/.test(build)) return;
    try {
      const event = JSON.parse(serialized);
      if (event.ev === "start") {
        queue = queue.filter(entry => entry.dirty || entry === current);
        if (current && !current.dirty) queue = queue.filter(entry => entry !== current);
        current = {id: uuid(), build, log: "", bytes: 0, revision: 0, dirty: true, complete: false, truncated: false};
        queue.push(current);
      }
      if (!current || current.complete || current.truncated) return;
      const line = serialized + "\n";
      const bytes = encoder.encode(line).byteLength;
      if (current.bytes + bytes > MAX_LOG_BYTES) current.truncated = true;
      else {
        current.log += line;
        current.bytes += bytes;
        current.complete = event.ev === "end";
      }
      current.revision++;
      current.dirty = true;
      schedulePersistence();
      schedule(["start", "wave_end", "end"].includes(event.ev) || current.truncated ? 0 : 15000);
    } catch { /* A logging or storage error cannot escape into Godot. */ }
  }

  async function upload(keepalive) {
    for (const entry of [...queue]) {
      if (!enabled || disposed) break;
      if (!entry.dirty || !queue.includes(entry)) continue;
      const revision = entry.revision;
      const body = JSON.stringify({schema: 1, id: entry.id, build: entry.build, log: entry.log, truncated: entry.truncated});
      try {
        const response = await send(endpoint, {
          method: "POST", mode: "same-origin", credentials: "omit",
          headers: {"Content-Type": "application/json"}, body,
          keepalive: Boolean(keepalive && encoder.encode(body).byteLength < 60000),
          signal: AbortSignal.timeout(10000),
        });
        if (!response.ok) {
          if ([400, 413, 415].includes(response.status)) {
            queue = queue.filter(item => item !== entry);
            if (current === entry) current = null;
            persist();
            continue;
          }
          throw new Error("Upload unavailable");
        }
        retryDelay = 15000;
        if (entry.revision === revision) {
          entry.dirty = false;
          if (entry.complete || entry !== current) {
            queue = queue.filter(item => item !== entry);
            if (current === entry) current = null;
          }
        }
        persist();
      } catch {
        retryDelay = Math.min(retryDelay * 2, 300000);
        break;
      }
    }
  }

  function flush({keepalive = false} = {}) {
    if (!enabled || disposed) return Promise.resolve();
    persist();
    if (pending) { flushAgain = true; return pending; }
    if (timer !== null) { clearTimer(timer); timer = null; }
    pending = upload(keepalive).finally(() => {
      pending = null;
      const immediate = flushAgain;
      flushAgain = false;
      schedule(immediate ? 0 : retryDelay);
    });
    return pending;
  }

  function setEnabled(value) {
    enabled = Boolean(value);
    try { storage?.setItem(PREFERENCE_KEY, enabled ? "on" : "off"); } catch { /* Optional storage. */ }
    if (!enabled) {
      queue = [];
      current = null;
      if (timer !== null) { clearTimer(timer); timer = null; }
      persist();
    }
    // Re-enabling starts collection with the next stage's start event.
  }

  persist();
  schedule(0);
  return {
    record, flush, setEnabled,
    get enabled() { return enabled; },
    dispose() {
      if (disposed) return;
      persist();
      disposed = true;
      if (timer !== null) clearTimer(timer);
    },
  };
}
