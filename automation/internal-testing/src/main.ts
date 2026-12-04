// Entry point.
//   node src/main.ts run       normal run (GitHub Actions)
//   node src/main.ts dry-run   opens Play Console, reads the list, plans, changes NOTHING (claimed work is requeued)
//   node src/main.ts login     LOCAL ONLY: sign in as the dedicated account and save the session for the GitHub secret
//
// Environment (GitHub Secrets in CI):
//   INTERNAL_TESTING_WORKER_URL     https://<ref>.supabase.co/functions/v1/internal-testing-worker
//   INTERNAL_TESTING_WORKER_TOKEN   same value as the Supabase secret
//   PLAY_CONSOLE_TESTERS_URL        Play Console > Testing > Internal testing > Testers tab
//   PLAY_INTERNAL_LIST_NAME         exact name of the email list used for this channel
//   PLAY_CONSOLE_STORAGE_STATE      base64 of the saved session (from `login`)
import { writeFileSync } from "node:fs";
import { homedir } from "node:os";
import { join } from "node:path";
import { httpApi } from "./api.ts";
import { openPlayConsoleList, validateTestersUrl } from "./play_console.ts";
import { redact } from "./plan.ts";
import { runOnce } from "./run.ts";

const mode = process.argv[2] ?? "run";
const env = (k: string) => (process.env[k] ?? "").trim();

// GitHub masks secrets in logs; also mask anything an error might echo
const log = (event: string, fields: Record<string, unknown> = {}) =>
  console.log(redact(JSON.stringify({ t: new Date().toISOString(), event, ...fields })));

async function login() {
  if (process.env.CI) throw new Error("login is interactive and only runs on your own computer");
  const url = env("PLAY_CONSOLE_TESTERS_URL");
  if (!validateTestersUrl(url)) throw new Error("set PLAY_CONSOLE_TESTERS_URL first");
  const { chromium } = await import("playwright");
  const browser = await chromium.launch({ channel: "chrome", headless: false });
  const context = await browser.newContext({ locale: "en-US" });
  const page = await context.newPage();
  await page.goto(url);
  console.log("Sign in with the DEDICATED testing account in the browser window (complete any 2-Step Verification yourself).");
  console.log("Waiting until the Play Console testers page is open...");
  await page.waitForURL((u) => u.hostname === "play.google.com" && u.pathname.startsWith("/console/"), { timeout: 10 * 60_000 });
  await page.waitForLoadState("networkidle").catch(() => {});
  const state = JSON.stringify(await context.storageState());
  const out = join(homedir(), "afreet-play-session.b64");
  writeFileSync(out, Buffer.from(state).toString("base64"), { mode: 0o600 });
  await browser.close();
  console.log(`Saved to ${out}`);
  console.log("Store it as a GitHub secret, then DELETE the file:");
  console.log(`  gh secret set PLAY_CONSOLE_STORAGE_STATE --repo mnazmy200/afreetcarplayshowcase < "${out}"`);
}

async function main(): Promise<number> {
  if (mode === "login") { await login(); return 0; }
  if (mode !== "run" && mode !== "dry-run") { console.error("usage: node src/main.ts run|dry-run|login"); return 64; }

  const missing = ["INTERNAL_TESTING_WORKER_URL", "INTERNAL_TESTING_WORKER_TOKEN", "PLAY_CONSOLE_TESTERS_URL", "PLAY_INTERNAL_LIST_NAME", "PLAY_CONSOLE_STORAGE_STATE"]
    .filter((k) => !env(k));
  if (missing.length) { log("config_missing", { missing }); return 1; }

  const runId = `gh-${env("GITHUB_RUN_ID") || "local"}-${env("GITHUB_RUN_ATTEMPT") || Date.now()}`;
  const outcome = await runOnce({
    runId,
    dryRun: mode === "dry-run",
    api: httpApi(env("INTERNAL_TESTING_WORKER_URL"), env("INTERNAL_TESTING_WORKER_TOKEN")),
    openList: () => openPlayConsoleList({
      testersUrl: env("PLAY_CONSOLE_TESTERS_URL"),
      listName: env("PLAY_INTERNAL_LIST_NAME"),
      storageStateB64: env("PLAY_CONSOLE_STORAGE_STATE"),
      headed: env("HEADED") === "1",
      debugDir: env("DEBUG_SCREENSHOTS_DIR") || undefined,
    }),
    log,
  });
  log("outcome", outcome);
  if (outcome.exitCode === 2) {
    console.log(`::error title=Internal Testing needs attention::${outcome.status === "needs_reauth"
      ? "Google asked to sign in again. Run `node src/main.ts login` on your PC and update the PLAY_CONSOLE_STORAGE_STATE secret."
      : "Play Console did not look as expected. Run `node src/main.ts dry-run` locally with HEADED=1 and fix the selectors in src/play_console.ts."}`);
  }
  return outcome.exitCode;
}

main().then((code) => process.exit(code), (e) => { log("crashed", { message: redact(String(e?.message ?? e)) }); process.exit(1); });
