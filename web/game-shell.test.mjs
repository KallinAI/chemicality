import {test} from "node:test";
import assert from "node:assert/strict";
import {readFileSync, writeFileSync, mkdtempSync} from "node:fs";
import {execFileSync} from "node:child_process";
import {tmpdir} from "node:os";

test("the game page's startup script parses", () => {
  const html = readFileSync(new URL("./game-shell.html", import.meta.url), "utf8");
  const script = html.match(/<script type="module">([\s\S]*?)<\/script>/)[1];
  const file = mkdtempSync(tmpdir() + "/shell-") + "/startup.mjs";
  writeFileSync(file, script);
  assert.doesNotThrow(() => execFileSync(process.execPath, ["--check", file], {stdio: "pipe"}));
});

test("the sign-in pages' scripts parse", () => {
  for (const page of ["auth/google.html", "auth/email.html"]) {
    const html = readFileSync(new URL("./" + page, import.meta.url), "utf8");
    const file = mkdtempSync(tmpdir() + "/auth-") + "/page.mjs";
    writeFileSync(file, html.match(/<script type="module">([\s\S]*?)<\/script>/)[1]);
    assert.doesNotThrow(() => execFileSync(process.execPath, ["--check", file], {stdio: "pipe"}), page);
  }
});
