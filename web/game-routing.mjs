// The unversioned endpoints still serve already-open copies of the combined game.
const legacy = {root: "/api/chemicality", id: "", column: "save_key", prefix: "chemicality"};
const shooter = {root: "/api/v2/chemicality", id: "chemicality", column: "expedition_save_key", prefix: "expedition-v2"};
const defense = {root: "/api/v2/chain-reaction", id: "chain-reaction", column: "chain_save_key", prefix: "chain-reaction-v2"};
const games = [legacy, shooter, defense];

// Only these fixed column names may appear in SQL.
export function gameScope(request) {
  const path = new URL(request.url).pathname;
  return games.find(game => path.startsWith(game.root + "/")) ?? legacy;
}

export function gameRedirect(request) {
  const url = new URL(request.url);
  if (!["/towers", "/towers/", "/chemicality", "/chain-reaction"].includes(url.pathname)) return null;
  url.pathname = url.pathname === "/chemicality" ? "/chemicality/" : "/chain-reaction/";
  return Response.redirect(url.href, 301);
}

export const isRunUpload = path => ["/api/chemicality/runs", "/api/towers/runs", "/api/chain-reaction/runs"].includes(path);
export const isCloudSave = path => games.some(game => path === game.root + "/save");
export const isLeaderboard = path => games.some(game => path === game.root + "/leaderboard");
export const isDaily = path => [legacy, defense].some(game => path === game.root + "/daily");
