// Shared by the sign-in landing pages. Exchanges proof of the player's email for a session,
// stores it where the game's cloud save client looks (assets/cloud-save.mjs), and returns to
// the game. An open game tab notices the change through the storage event.
import {stateKeyFor} from "/assets/cloud-save.mjs?v=2";
const params = new URLSearchParams(location.hash.slice(1) || location.search);
const requested = params.get("state") || params.get("game");
const game = ["chemicality", "chain-reaction"].includes(requested) ? requested : "";
const home = "/" + (game || "chemicality") + "/";
document.getElementById("back").href = home;
export const POPUP_KEY = game ? `vanillak.${game}.signin-popup.v2` : "vanillak.chemicality.signin-popup";
export const NONCE_KEY = game ? `vanillak.${game}.google-nonce.v2` : "vanillak.chemicality.google-nonce";

const message = document.getElementById("message");
const title = document.getElementById("title");

export function fail(text) {
  title.textContent = "Sign-in didn't work";
  message.textContent = text;
  document.getElementById("back").hidden = false;
}

export async function finish(path, body) {
  let reply;
  try {
    const response = await fetch(path, {method: "POST", headers: {"Content-Type": "application/json"}, body: JSON.stringify(body), credentials: "omit"});
    reply = await response.json();
    if (!response.ok) return fail(reply.error || "Please try again from the game's Settings.");
  } catch {
    return fail("Couldn't reach the server. Check your connection and try again.");
  }
  localStorage.setItem(stateKeyFor(game), JSON.stringify({code: reply.token, account: reply.email, base: 0, dirty: false, synced: 0, fresh: true}));
  title.textContent = "Signed in";
  message.textContent = `Signed in as ${reply.email}. Returning to the game…`;
  // A popup opened by the game closes itself; the game tab picks up the sign-in.
  const popup = Number(localStorage.getItem(POPUP_KEY) || 0);
  localStorage.removeItem(POPUP_KEY);
  if (Date.now() - popup < 10 * 60 * 1000) {
    window.close();
    message.textContent = `Signed in as ${reply.email}. You can close this window and return to the game.`;
    return;
  }
  location.replace(home);
}
