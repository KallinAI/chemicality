import {test} from "node:test";
import assert from "node:assert/strict";
import {gzipSync, gunzipSync} from "node:zlib";
import {createHash} from "node:crypto";
import {serveDownload} from "./downloads.mjs";
import redirect from "./redirect.mjs";

// Node stand-in for the Workers runtime stream, which rejects a body of the wrong length.
globalThis.FixedLengthStream ??= class extends TransformStream {
  constructor(length) {
    let seen = 0;
    super({
      transform(chunk, controller) {
        seen += chunk.byteLength;
        if (seen > length) throw new Error("Too many bytes");
        controller.enqueue(chunk);
      },
      flush() { if (seen !== length) throw new Error("Too few bytes"); },
    });
  }
};

const original = Buffer.from("Towers creatures and world data.\n".repeat(10000));
const compressed = gzipSync(original);
const split = Math.floor(compressed.length / 3);
const chunks = [compressed.subarray(0, split), compressed.subarray(split, 2 * split), compressed.subarray(2 * split)];
const entry = {
  chunks: chunks.map((_, i) => `/towers/chunks/${i}.bin`),
  encodedSize: compressed.length,
  contentType: "application/octet-stream",
  digest: createHash("sha256").update(compressed).digest("hex"),
};
const request = (method = "GET", headers = {}) => new Request("https://vanillak.games/towers/builds/test/index.pck", {method, headers});
const assets = {fetch: async request => {
  assert.equal(request.headers.get("Accept-Encoding"), "identity");
  const i = Number(new URL(request.url).pathname.match(/(\d+)\.bin$/)[1]);
  return new Response(chunks[i]);
}};

test("stored parts reassemble to the exact original game download", async () => {
  const response = await serveDownload(request(), assets, entry);
  assert.equal(response.status, 200);
  assert.equal(response.headers.get("Content-Encoding"), "gzip");
  assert.equal(Number(response.headers.get("Content-Length")), compressed.length);
  assert.deepEqual(gunzipSync(Buffer.from(await response.arrayBuffer())), original);
});

test("HEAD and conditional requests return metadata without fetching parts", async () => {
  const never = {fetch() {throw new Error("Should not fetch a body");}};
  const head = await serveDownload(request("HEAD"), never, entry);
  assert.equal(head.status, 200);
  assert.equal(head.body, null);
  const cached = await serveDownload(request("GET", {"If-None-Match": `"other", "${entry.digest}"`}), never, entry);
  assert.equal(cached.status, 304);
  assert.equal(cached.body, null);
  assert.equal(cached.headers.get("Content-Length"), null);
  const weak = await serveDownload(request("GET", {"If-None-Match": `W/"${entry.digest}"`}), never, entry);
  assert.equal(weak.status, 304);
});

test("an incomplete upload produces a retryable response", async () => {
  const response = await serveDownload(request(), {fetch: async () => new Response("Missing", {status: 404})}, entry);
  assert.equal(response.status, 503);
  assert.equal(response.headers.get("Cache-Control"), "no-store");
});

test("a part that ends early fails the download instead of truncating it", async () => {
  const short = {fetch: async request => {
    const i = Number(new URL(request.url).pathname.match(/(\d+)\.bin$/)[1]);
    return new Response(i === 2 ? chunks[i].subarray(0, 10) : chunks[i]);
  }};
  const response = await serveDownload(request(), short, entry);
  await assert.rejects(response.arrayBuffer());
});

test("downloads reject writes", async () => {
  const response = await serveDownload(request("POST"), assets, entry);
  assert.equal(response.status, 405);
  assert.equal(response.headers.get("Allow"), "GET, HEAD");
});

test("domain redirects retain paths and query strings and enforce canonical HTTPS", () => {
  for (const host of ["vanillak.com", "www.vanillak.com", "www.vanillak.games"]) {
    const response = redirect.fetch(new Request(`http://${host}/towers/?from=friend&mode=play`));
    assert.equal(response.status, 301);
    assert.equal(response.headers.get("Location"), "https://vanillak.games/towers/?from=friend&mode=play");
  }
});
