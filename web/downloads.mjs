// The browser sees ordinary .wasm/.pck files. Only their storage is split, keeping
// every uploaded asset below Cloudflare's 25 MiB limit without a storage account.
export async function serveDownload(request, assets, entry) {
  const headers = new Headers({
    "Content-Type": entry.contentType,
    "Content-Encoding": "gzip",
    "Content-Length": String(entry.encodedSize),
    "Cache-Control": "public, max-age=31536000, immutable",
    "ETag": `"${entry.digest}"`,
    "X-Content-Type-Options": "nosniff",
  });
  if (request.headers.get("If-None-Match")?.split(/,\s*/).some(tag => tag === "*" || tag.replace(/^W\//, "") === headers.get("ETag"))) {
    headers.delete("Content-Length");
    return new Response(null, {status: 304, headers});
  }
  if (request.method === "HEAD") return new Response(null, {headers});
  if (request.method !== "GET") return new Response(null, {status: 405, headers: {Allow: "GET, HEAD"}});

  const parts = await Promise.all(entry.chunks.map(path => assets.fetch(new Request(
    new URL(path, request.url), {headers: {"Accept-Encoding": "identity"}},
  ))));
  if (parts.some(part => part.status !== 200 || !part.body)) {
    await Promise.all(parts.map(part => part.body?.cancel()));
    return new Response("This game update is unavailable. Please reload and try again.", {
      status: 503, headers: {"Cache-Control": "no-store", "Content-Type": "text/plain; charset=utf-8"},
    });
  }
  // A native stream pipes outside JavaScript, so a large download uses no Worker CPU
  // time. Its fixed length keeps Content-Length and errors on a short body; a plain
  // TransformStream hit the Free plan CPU limit and ended truncated downloads cleanly.
  const {readable, writable} = new FixedLengthStream(entry.encodedSize);
  // pipeTo propagates backpressure. No complete game file is buffered in Worker memory.
  (async () => {
    try {
      for (let i = 0; i < parts.length; i++) {
        await parts[i].body.pipeTo(writable, {preventClose: i < parts.length - 1});
      }
    } catch (error) {
      await Promise.allSettled(parts.map(part => part.body?.cancel()));
      await writable.abort(error).catch(() => {});
    }
  })();
  // Workers otherwise gzip this already compressed stream a second time.
  return new Response(readable, {headers, encodeBody: "manual"});
}
