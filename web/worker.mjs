import downloads from "../export/downloads.json";
import {serveDownload} from "./downloads.mjs";
import {receiveRun, purgeOldRuns} from "./run-uploads.mjs";
import {handleSave} from "./cloud-saves.mjs";
import {handleAuth, purgeAuth} from "./accounts.mjs";
import {handleLeaderboard} from "./leaderboard.mjs";
import {handleDaily, purgeDaily} from "./daily.mjs";
import {gameRedirect, isRunUpload, isCloudSave, isLeaderboard, isDaily} from "./game-routing.mjs";

export default {
  async fetch(request, env) {
    const url = new URL(request.url);
    const redirect = gameRedirect(request);
    if (redirect) return redirect;
    if (isRunUpload(url.pathname)) return receiveRun(request, env);
    if (isCloudSave(url.pathname)) return handleSave(request, env);
    if (isLeaderboard(url.pathname)) return handleLeaderboard(request, env);
    if (isDaily(url.pathname)) return handleDaily(request, env);
    if (url.pathname.startsWith("/api/auth/")) return handleAuth(request, env);
    if (url.pathname.startsWith("/api/")) return new Response("Not found", {status: 404});
    const entry = downloads[url.pathname];
    if (entry) return serveDownload(request, env.ASSETS, entry);
    return env.ASSETS.fetch(request);
  },
  scheduled(_event, env, ctx) {
    ctx.waitUntil(Promise.all([purgeOldRuns(env), purgeAuth(env), purgeDaily(env)]));
  },
};
