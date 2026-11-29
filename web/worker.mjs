import downloads from "../export/downloads.json";
import {serveDownload} from "./downloads.mjs";

export default {
  async fetch(request, env) {
    const url = new URL(request.url);
    const entry = downloads[url.pathname];
    if (entry) return serveDownload(request, env.ASSETS, entry);
    return env.ASSETS.fetch(request);
  },
};
