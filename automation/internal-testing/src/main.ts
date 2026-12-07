// Entry point.
//   node src/main.ts run       normal run (GitHub Actions)
//   node src/main.ts dry-run   opens Play Console, reads the list, plans, changes NOTHING (claimed work is requeued)
//   node src/main.ts health    read-only Google session check only (no tester changes); also part of every `run`
//   node src/main.ts probe     tests PLAY_CONSOLE_STORAGE_STATE_PHONE_TEST (phone add-on "Test only"); reports nothing
//   node src/main.ts emails   sends the held-back opt-in emails once 10 minutes have passed (workflow "Internal Testing emails")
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
import { sendDueEmails } from "./emails.ts";
import { openPlayConsoleList, validateTestersUrl } from "./play_console.ts";
import { redact } from "./plan.ts";
import { checkPlayConsoleSession, runCycle, sessionFingerprint } from "./health.ts";
import { checkProfile } from "./profile.ts";
import { runOnce } from "./run.ts";

const mode = process.argv[2] ?? "run";
const env = (k: string) => (process.env[k] ?? "").trim();

// GitHub masks secrets in logs; also mask anything an error might echo
const log = (event: string, fields: Record<string, unknown> = {}) =>
  console.log(redact(JSON.stringify({ t: new Date().toISOString(), event, ...fields })));

async function login() {
  if (process.env.CI) throw new Error("login is interactive and only runs on your own computer");
  const expected = env("EXPECTED_ACCOUNT").toLowerCase();
  const pkg = env("EXPECTED_PACKAGE");
  if (!expected) throw new Error("set EXPECTED_ACCOUNT (the dedicated testing account) first");
  const { chromium } = await import("playwright");
  const browser = await chromium.launch({ channel: "chrome", headless: false });
  const context = await browser.newContext({ locale: "en-US" });
  const page = await context.newPage();
  const start = env("PLAY_CONSOLE_TESTERS_URL");
  await page.goto(validateTestersUrl(start) ? start : "https://play.google.com/console/?hl=en");
  console.log(`1) Sign in as ${expected} in the Chrome window (you complete 2-Step Verification yourself).`);
  console.log("2) Open the app -> Testing -> Internal testing -> Testers tab. The session is saved once that page is open.");
  console.log("   If Google shows a CAPTCHA, 'This browser may not be secure' or a permission screen: just close the window.");
  // any track page of one app whose heading says "Internal testing" with the Testers tab open
  const shape = (u: string) => { try { const x = new URL(u); return x.hostname + x.pathname.replace(/\d+/g, "N"); } catch { return "?"; } };
  let lastShape = "", found = false;
  const deadline = Date.now() + 15 * 60_000;
  while (Date.now() < deadline) {
    if (page.isClosed() || !browser.isConnected()) break;
    const u = page.url();
    lastShape = shape(u);
    if (/^play\.google\.com\/console\/u\/N\/developers\/N\/app\/N\/tracks\//.test(lastShape)) {
      const head = (await page.locator("h1, h2, [role=heading]").allInnerTexts().catch(() => [] as string[])).join(" ").toLowerCase();
      const testersTab = /tab=testers/.test(u) || (await page.getByRole("tab", { name: /testers/i, selected: true }).count().catch(() => 0)) > 0;
      if (head.includes("internal testing") && testersTab) { found = true; break; }
    }
    await new Promise((r) => setTimeout(r, 1500));
  }
  if (!found) {
    console.log(JSON.stringify({ session_saved: false, reason: page.isClosed() || !browser.isConnected() ? "window_closed" : "timeout", last_page: lastShape }));
    await browser.close().catch(() => {});
    process.exitCode = 3;
    return;
  }
  await page.waitForLoadState("networkidle").catch(() => {});
  await page.waitForTimeout(3000);
  const html = (await page.content()).toLowerCase();
  const text = (await page.locator("body").innerText().catch(() => "")).toLowerCase();
  const accountOk = html.includes(expected);
  const permissionWall = /you don.t have (permission|access)|request access|access denied/.test(text);
  const packageSeen = pkg ? html.includes(pkg.toLowerCase()) : null;
  const u = new URL(page.url());
  const testersUrl = `${u.origin}${u.pathname}`;
  const report = { account_ok: accountOk, permission_wall: permissionWall, package_seen: packageSeen, testers_url_saved: false, session_saved: false };
  if (!accountOk || permissionWall) {
    await browser.close();
    console.log(JSON.stringify(report));
    console.log(!accountOk ? `NOT SAVED: the signed-in account is not ${expected}.` : "NOT SAVED: Play Console shows a permission screen.");
    process.exitCode = 3;
    return;
  }
  const state = JSON.stringify(await context.storageState());
  await browser.close();
  writeFileSync(join(homedir(), "afreet-play-session.b64"), Buffer.from(state).toString("base64"), { mode: 0o600 });
  writeFileSync(join(homedir(), "afreet-play-testers-url.txt"), testersUrl, { mode: 0o600 });
  report.testers_url_saved = true;
  report.session_saved = true;
  console.log(JSON.stringify(report));
  console.log(`Saved ${join(homedir(), "afreet-play-session.b64")} (delete it after it is stored as a GitHub secret).`);
}

/**
 * LOCAL ONLY. Checks the hand-signed-in Chrome profile (src/profile.ts) and saves that one profile's
 * session for the GitHub secret. The profile must contain only the dedicated account.
 * (The PC agent, `npm run agent`, does the same without writing the session to disk.)
 */
async function exportProfile() {
  if (process.env.CI) throw new Error("export-profile only runs on your own computer");
  const r = await checkProfile({
    profileDir: env("PROFILE_DIR"), testersUrl: env("PLAY_CONSOLE_TESTERS_URL"),
    expectedAccount: env("EXPECTED_ACCOUNT"), listName: env("PLAY_INTERNAL_LIST_NAME"),
  });
  const report = { ...r.checks, page: r.page, session_saved: false };
  if (!r.ok || !r.state) {
    console.log(JSON.stringify(report));
    process.exitCode = 3;
    return;
  }
  writeFileSync(join(homedir(), "afreet-play-session.b64"), Buffer.from(r.state).toString("base64"), { mode: 0o600 });
  writeFileSync(join(homedir(), "afreet-play-testers-url.txt"), r.testersUrl ?? "", { mode: 0o600 });
  report.session_saved = true;
  console.log(JSON.stringify(report));
}

async function main(): Promise<number> {
  if (mode === "login") { await login(); return Number(process.exitCode ?? 0); }
  if (mode === "export-profile") { await exportProfile(); return Number(process.exitCode ?? 0); }
  if (mode === "emails") {
    // held-back opt-in emails (10 minutes after verification); needs no Play Console session
    const missingE = ["INTERNAL_TESTING_WORKER_URL", "INTERNAL_TESTING_WORKER_TOKEN"].filter((k) => !env(k));
    if (missingE.length) { log("config_missing", { missing: missingE }); return 1; }
    const r = await sendDueEmails({ api: httpApi(env("INTERNAL_TESTING_WORKER_URL"), env("INTERNAL_TESTING_WORKER_TOKEN")), log });
    log("emails_done", r);
    return 0;
  }
  if (mode === "probe") {
    // Tests a session saved by the phone add-on's "Test only" button (PLAY_CONSOLE_STORAGE_STATE_PHONE_TEST)
    // without touching the live session: opens the Testers page once and prints the verdict.
    // Reports NOTHING to the server, so the live session status, incidents and alert emails are unaffected.
    const missingP = ["PLAY_CONSOLE_TESTERS_URL", "PLAY_CONSOLE_STORAGE_STATE_PHONE_TEST"].filter((k) => !env(k));
    if (missingP.length) { log("config_missing", { missing: missingP }); return 1; }
    const v = await checkPlayConsoleSession({ testersUrl: env("PLAY_CONSOLE_TESTERS_URL"), storageStateB64: env("PLAY_CONSOLE_STORAGE_STATE_PHONE_TEST") });
    log("probe_result", v);
    if (v.result !== "VALID_SESSION") console.log(`::error title=Phone session test failed::${v.result} (${v.code})`);
    return v.result === "VALID_SESSION" ? 0 : 2;
  }
  if (mode !== "run" && mode !== "dry-run" && mode !== "health") { console.error("usage: node src/main.ts run|dry-run|health|probe|emails|login|export-profile"); return 64; }

  const needed = mode === "health"
    ? ["INTERNAL_TESTING_WORKER_URL", "INTERNAL_TESTING_WORKER_TOKEN", "PLAY_CONSOLE_TESTERS_URL", "PLAY_CONSOLE_STORAGE_STATE"]
    : ["INTERNAL_TESTING_WORKER_URL", "INTERNAL_TESTING_WORKER_TOKEN", "PLAY_CONSOLE_TESTERS_URL", "PLAY_INTERNAL_LIST_NAME", "PLAY_CONSOLE_STORAGE_STATE"];
  const missing = needed.filter((k) => !env(k));
  if (missing.length) { log("config_missing", { missing }); return 1; }

  const runId = `gh-${env("GITHUB_RUN_ID") || "local"}-${env("GITHUB_RUN_ATTEMPT") || Date.now()}`;
  const fingerprint = sessionFingerprint(env("PLAY_CONSOLE_STORAGE_STATE"));
  const api = httpApi(env("INTERNAL_TESTING_WORKER_URL"), env("INTERNAL_TESTING_WORKER_TOKEN"), fetch, fingerprint);
  const runWork = () => runOnce({
    runId,
    dryRun: mode === "dry-run",
    api,
    openList: () => openPlayConsoleList({
      testersUrl: env("PLAY_CONSOLE_TESTERS_URL"),
      listName: env("PLAY_INTERNAL_LIST_NAME"),
      storageStateB64: env("PLAY_CONSOLE_STORAGE_STATE"),
      headed: env("HEADED") === "1",
      debugDir: env("DEBUG_SCREENSHOTS_DIR") || undefined,
    }),
    log,
  });
  // dry-run stays exactly as before (reads and plans, reports nothing); run and health also monitor the session
  const outcome = mode === "dry-run" ? await runWork() : await runCycle({
    api, fingerprint, runWork, log, healthOnly: mode === "health",
    check: () => checkPlayConsoleSession({ testersUrl: env("PLAY_CONSOLE_TESTERS_URL"), storageStateB64: env("PLAY_CONSOLE_STORAGE_STATE") }),
  });
  log("outcome", outcome);
  if (outcome.exitCode === 2) {
    console.log(`::error title=Internal Testing needs attention::${outcome.status === "needs_reauth"
      ? "Google asked to sign in again. Waiting requests are kept, and later runs wait quietly until you re-authenticate: Admin Panel > Google Session Management > Re-authenticate Google (the paired PC agent must be running: npm run agent)."
      : outcome.status === "permission_wall"
      ? "Play Console refused the Testers page for this account (permission). Check the account's Play Console permissions."
      : "Play Console did not look as expected. Run `node src/main.ts dry-run` locally with HEADED=1 and fix the selectors in src/play_console.ts."}`);
  }
  return outcome.exitCode;
}

main().then((code) => process.exit(code), (e) => { log("crashed", { message: redact(String(e?.message ?? e)) }); process.exit(1); });
