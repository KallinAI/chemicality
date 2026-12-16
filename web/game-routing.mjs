// Keep old bookmarks working while presenting the game's new name and URL.
export function gameRedirect(request) {
  const url = new URL(request.url);
  if (!["/towers", "/towers/", "/chemicality"].includes(url.pathname)) return null;
  url.pathname = "/chemicality/";
  return Response.redirect(url.href, 301);
}

export function isRunUpload(pathname) {
  return pathname === "/api/chemicality/runs" || pathname === "/api/towers/runs";
}

export function isCloudSave(pathname) {
  return pathname === "/api/chemicality/save";
}

export function isLeaderboard(pathname) {
  return pathname === "/api/chemicality/leaderboard";
}

export function isDaily(pathname) {
  return pathname === "/api/chemicality/daily";
}
