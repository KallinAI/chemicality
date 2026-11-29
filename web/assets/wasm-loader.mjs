// Buffer and verify the engine before compiling it. In particular, Safari must
// never compile a partial streaming response or leave an init rejection hidden.
async function readComplete(response, size, timeoutMs) {
  if (!response.ok || !response.body) throw new Error("The game engine download failed.");
  const reader = response.body.getReader();
  const chunks = [];
  let received = 0;
  try {
    while (true) {
      let timer;
      const timeout = new Promise((_, reject) => {
        timer = setTimeout(() => reject(new Error("The game engine download stopped responding.")), timeoutMs);
      });
      let result;
      try { result = await Promise.race([reader.read(), timeout]); }
      finally { clearTimeout(timer); }
      if (result.done) break;
      received += result.value.byteLength;
      if (received > size) throw new Error("The game engine download has an unexpected size.");
      chunks.push(result.value);
    }
    if (received !== size) throw new Error("The game engine download was incomplete.");
  } catch (error) {
    void reader.cancel().catch(() => {});
    throw error;
  } finally { reader.releaseLock(); }
  const bytes = new Uint8Array(received);
  let offset = 0;
  for (const chunk of chunks) { bytes.set(chunk, offset); offset += chunk.byteLength; }
  return bytes;
}

export async function instantiateVerifiedWasm({response, url, size, digest, imports,
  fetch: retryFetch = globalThis.fetch, instantiate = WebAssembly.instantiate,
  timeoutMs = 30000, onRetry = () => {}}) {
  if (!Number.isInteger(size) || size <= 0 || !/^[0-9a-f]{64}$/.test(digest)) {
    throw new Error("The game update is missing its engine verification data. Please reload.");
  }
  let lastError;
  for (let attempt = 0; attempt < 2; attempt++) {
    try {
      if (attempt) {
        onRetry();
        const retryUrl = new URL(url, globalThis.location?.href || "https://vanillak.games/chemicality/");
        retryUrl.searchParams.set("retry", crypto.randomUUID());
        response = await retryFetch(retryUrl.href, {cache: "reload", signal: AbortSignal.timeout(timeoutMs)});
      }
      const bytes = await readComplete(response, size, timeoutMs);
      const actual = [...new Uint8Array(await crypto.subtle.digest("SHA-256", bytes))]
        .map(byte => byte.toString(16).padStart(2, "0")).join("");
      if (actual !== digest) throw new Error("The game engine download failed its integrity check.");
      return await instantiate(bytes, imports);
    } catch (error) { lastError = error; }
  }
  throw lastError;
}

export async function startVerifiedGame(engine, config, {onProgress, onRetry, fetch: retryFetch} = {}) {
  let rejectInit;
  const initFailure = new Promise((_, reject) => { rejectInit = reject; });
  // Godot 4.7.2 exposes this module factory on its engine config. Keep the rest
  // of its module configuration intact; replace only its uncaught streaming init.
  const original = engine.config.getModuleConfig;
  engine.config.getModuleConfig = function (loadPath, response) {
    const options = original.call(this, loadPath, response);
    const path = `${loadPath}.wasm`;
    options.instantiateWasm = (imports, onSuccess) => {
      instantiateVerifiedWasm({response, url: path, size: config.fileSizes[path],
        digest: config.fileHashes?.[path], imports, fetch: retryFetch, onRetry})
        .then(result => onSuccess(result.instance, result.module)).catch(rejectInit);
      return {};
    };
    return options;
  };
  return Promise.race([Promise.resolve().then(() => engine.startGame({onProgress})), initFailure]);
}
