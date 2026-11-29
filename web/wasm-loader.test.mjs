import {test} from "node:test";
import assert from "node:assert/strict";
import {createHash} from "node:crypto";
import {instantiateVerifiedWasm, startVerifiedGame} from "./assets/wasm-loader.mjs";

const bytes = new Uint8Array([0, 97, 115, 109, 1, 0, 0, 0]);
const digest = createHash("sha256").update(bytes).digest("hex");
const settings = {url: "https://vanillak.games/towers/builds/test/index.wasm", size: bytes.length, digest, imports: {}};

test("waits for the entire verified file before compiling, without streaming compilation", async () => {
  let finished = false;
  const response = new Response(new ReadableStream({async start(controller) {
    controller.enqueue(bytes.subarray(0, 4));
    await new Promise(resolve => setTimeout(resolve, 10));
    controller.enqueue(bytes.subarray(4));
    finished = true;
    controller.close();
  }}));
  const result = await instantiateVerifiedWasm({...settings, response, instantiate: async (binary, imports) => {
    assert.equal(finished, true);
    assert.deepEqual(binary, bytes);
    return WebAssembly.instantiate(binary, imports);
  }});
  assert.ok(result.instance instanceof WebAssembly.Instance);
});

test("a truncated response is rejected before compilation and retried with a fresh URL", async () => {
  let retries = 0;
  const result = await instantiateVerifiedWasm({...settings, response: new Response(bytes.subarray(0, 7)),
    fetch: async (url, options) => {
      retries++;
      assert.equal(new URL(url).pathname, new URL(settings.url).pathname);
      assert.ok(new URL(url).searchParams.get("retry"));
      assert.equal(options.cache, "reload");
      return new Response(bytes);
    }});
  assert.equal(retries, 1);
  assert.ok(result.module instanceof WebAssembly.Module);
});

test("a complete but corrupt cached response also receives a clean retry", async () => {
  const corrupt = new Uint8Array(bytes);
  corrupt[0] = 1;
  let compilations = 0;
  await instantiateVerifiedWasm({...settings, response: new Response(corrupt), fetch: async () => new Response(bytes),
    instantiate: (binary, imports) => {compilations++;return WebAssembly.instantiate(binary, imports);}});
  assert.equal(compilations, 1);
});

test("a stalled response times out and can recover from a fresh download", async () => {
  let cancelled = false;
  const response = new Response(new ReadableStream({cancel() {cancelled = true;}}));
  await instantiateVerifiedWasm({...settings, response, timeoutMs: 15, fetch: async () => new Response(bytes)});
  assert.equal(cancelled, true);
});

function fakeEngine(response) {
  return {
    config: {getModuleConfig() {return {preserved: true, instantiateWasm() {throw Error("Old streaming path used");}};}},
    startGame() {
      return new Promise(resolve => {
        const module = this.config.getModuleConfig("builds/test/index", response);
        assert.equal(module.preserved, true);
        module.instantiateWasm({}, (instance, compiled) => resolve({instance, compiled}));
      });
    },
  };
}
const config = {fileSizes: {"builds/test/index.wasm": bytes.length}, fileHashes: {"builds/test/index.wasm": digest}};

test("the Godot adapter replaces streaming initialization and still starts the game", async () => {
  const result = await startVerifiedGame(fakeEngine(new Response(bytes)), config);
  assert.ok(result.compiled instanceof WebAssembly.Module);
});

test("failed downloads reject game startup instead of leaving Godot's promise pending", {timeout: 1000}, async () => {
  await assert.rejects(startVerifiedGame(fakeEngine(new Response(bytes.subarray(0, 7))), config, {
    fetch: async () => new Response(bytes.subarray(0, 7)),
  }), /incomplete/);
});

test("compilation errors are caught even when all downloaded bytes are present", async () => {
  await assert.rejects(instantiateVerifiedWasm({...settings, response: new Response(bytes), fetch: async () => new Response(bytes),
    instantiate: async () => {throw new WebAssembly.CompileError("Unsupported module");}}), /Unsupported module/);
});
