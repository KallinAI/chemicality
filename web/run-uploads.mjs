// Write-only public endpoint. Reading logs requires the account's D1 API access.
export const MAX_LOG_BYTES = 512 * 1024;
const MAX_REQUEST_BYTES = 2 * MAX_LOG_BYTES + 1024;
const encoder = new TextEncoder();
const uuid = /^[0-9a-f]{8}-[0-9a-f]{4}-4[0-9a-f]{3}-[89ab][0-9a-f]{3}-[0-9a-f]{12}$/i;

function reply(status, error, extra = {}) {
  return Response.json(error ? {error} : {ok: true}, {
    status, headers: {"Cache-Control": "no-store", ...extra},
  });
}

async function readPayload(request) {
  if (Number(request.headers.get("Content-Length")) > MAX_REQUEST_BYTES) throw 413;
  if (!request.body) throw 400;
  const reader = request.body.getReader();
  const chunks = [];
  let size = 0;
  try {
    while (true) {
      const {value, done} = await reader.read();
      if (done) break;
      size += value.byteLength;
      if (size > MAX_REQUEST_BYTES) {
        await reader.cancel();
        throw 413;
      }
      chunks.push(value);
    }
  } finally {
    reader.releaseLock();
  }
  const bytes = new Uint8Array(size);
  let offset = 0;
  for (const chunk of chunks) { bytes.set(chunk, offset); offset += chunk.byteLength; }
  return JSON.parse(new TextDecoder("utf-8", {fatal: true}).decode(bytes));
}

function validate(payload) {
  if (!payload || payload.schema !== 1 || typeof payload.id !== "string" || !uuid.test(payload.id)
      || typeof payload.build !== "string" || !/^[0-9a-f]{16}$/.test(payload.build) || typeof payload.truncated !== "boolean"
      || typeof payload.log !== "string" || encoder.encode(payload.log).byteLength > MAX_LOG_BYTES) throw 400;
  const lines = payload.log.trimEnd().split("\n");
  if (!lines.length || lines.length > 10000) throw 400;
  const events = lines.map(line => JSON.parse(line));
  let tick = 0;
  let waves = 0;
  for (let i = 0; i < events.length; i++) {
    const event = events[i];
    if (!event || Array.isArray(event) || typeof event.ev !== "string" || !/^[a-z_]{1,40}$/.test(event.ev)
        || !Number.isInteger(event.tick) || event.tick < tick
        || !Number.isFinite(event.t) || event.t < 0
        || !Number.isInteger(event.w) || event.w < 0 || event.w > 1000
        || (event.ev === "start" && i !== 0) || (event.ev === "end" && i !== events.length - 1)) throw 400;
    tick = event.tick;
    if (event.ev === "wave_end") {
      if (!Number.isInteger(event.number) || event.number < 0 || event.number > 1000) throw 400;
      waves = Math.max(waves, event.number);
    }
  }
  const start = events[0];
  const end = events.at(-1).ev === "end" ? events.at(-1) : null;
  if (start.ev !== "start" || start.tick !== 0 || typeof start.run !== "string" || !/^R-\d{4,12}$/.test(start.run)
      || typeof start.stage !== "string" || !/^[a-zA-Z0-9_-]{1,64}$/.test(start.stage)
      || typeof start.version !== "string" || start.version.length > 32
      || typeof start.data_hash !== "string" || start.data_hash.length > 64
      || !Number.isInteger(start.seed) || !Array.isArray(start.bench)
      || !start.bench.length || start.bench.length > 32) throw 400;
  if (end && (typeof end.victory !== "boolean" || !Number.isInteger(end.waves_cleared)
      || end.waves_cleared < 0 || end.waves_cleared > 1000)) throw 400;
  return {start, end, count: events.length, tick, waves: end?.waves_cleared ?? waves};
}

const UPSERT = `INSERT INTO runs
  (id, created_at, updated_at, build, stage, local_run, game_version, data_hash,
   event_count, ticks, waves, victory, complete, truncated, log)
  VALUES (?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?)
  ON CONFLICT(id) DO UPDATE SET
    updated_at=excluded.updated_at, event_count=excluded.event_count,
    ticks=excluded.ticks, waves=excluded.waves, victory=excluded.victory,
    complete=excluded.complete, truncated=excluded.truncated, log=excluded.log
  WHERE runs.complete=0 AND (runs.event_count < excluded.event_count
    OR (runs.event_count=excluded.event_count AND runs.truncated < excluded.truncated))
    AND runs.build=excluded.build AND runs.stage=excluded.stage AND runs.local_run=excluded.local_run`;

export async function receiveRun(request, env, now = Date.now()) {
  if (request.method !== "POST") return reply(405, "Upload only", {Allow: "POST"});
  if (request.headers.get("Origin") !== new URL(request.url).origin) return reply(403, "Origin rejected");
  if (request.headers.get("Content-Type")?.split(";")[0].trim() !== "application/json") return reply(415, "Expected JSON");
  if (!env.RUN_LOGS) return reply(503, "Logging unavailable", {"Retry-After": "60"});
  try {
    if (env.LOG_UPLOADS && !(await env.LOG_UPLOADS.limit({
      key: "runs:" + (request.headers.get("CF-Connecting-IP") || "local"),
    })).success) return reply(429, "Please retry later", {"Retry-After": "60"});
  } catch {
    return reply(503, "Logging unavailable", {"Retry-After": "60"});
  }
  let payload, summary;
  try {
    payload = await readPayload(request);
    summary = validate(payload);
  } catch (error) {
    return reply(error === 413 ? 413 : 400, "Invalid run log");
  }
  const {start, end, count, tick, waves} = summary;
  try {
    await env.RUN_LOGS.prepare(UPSERT).bind(
      payload.id, now, now, payload.build, start.stage, start.run, start.version, start.data_hash,
      count, tick, waves, end ? Number(end.victory) : null,
      Number(Boolean(end) && !payload.truncated), Number(payload.truncated), payload.log,
    ).run();
    return reply(202);
  } catch {
    return reply(503, "Logging unavailable", {"Retry-After": "60"});
  }
}

export async function purgeOldRuns(env, now = Date.now()) {
  if (env.RUN_LOGS) await env.RUN_LOGS.prepare("DELETE FROM runs WHERE created_at < ?")
    .bind(now - 30 * 24 * 60 * 60 * 1000).run();
}
