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
 * LOCAL ONLY. Reads a Chrome profile that the person signed in to by hand (plain Chrome, no automation),
 * checks it is the expected account on the Internal testing > Testers page, and saves that one profile's
 * session for the GitHub secret. The profile must contain only the dedicated account.
 */
async function exportProfile() {
  if (process.env.CI) throw new Error("export-profile only runs on your own computer");
  const expected = env("EXPECTED_ACCOUNT").toLowerCase();
  const profile = env("PROFILE_DIR");
  const url = env("PLAY_CONSOLE_TESTERS_URL");
  if (!expected || !profile || !validateTestersUrl(url)) throw new Error("set EXPECTED_ACCOUNT, PROFILE_DIR and PLAY_CONSOLE_TESTERS_URL");
  const { chromium } = await import("playwright");
  const context = await chromium.launchPersistentContext(profile, { channel: "chrome", headless: true, locale: "en-US" });
  const report: Record<string, unknown> = { session_saved: false };
  try {
    const page = context.pages()[0] ?? await context.newPage();
    await page.goto(url, { waitUntil: "domcontentloaded", timeout: 60_000 });
    await page.waitForLoadState("networkidle", { timeout: 30_000 }).catch(() => {});
    await page.waitForTimeout(3000);
    const u = new URL(page.url());
    const html = (await page.content()).toLowerCase();
    const text = (await page.locator("body").innerText().catch(() => "")).toLowerCase();
    report.signed_in = u.hostname === "play.google.com";
    report.page = u.hostname + u.pathname.replace(/\d+/g, "N");
    report.account_ok = html.includes(expected);
    report.permission_wall = /you don.t have (permission|access)|request access|access denied/.test(text);
    report.internal_testing_page = text.includes("internal testing");
    report.list_name_seen = env("PLAY_INTERNAL_LIST_NAME") ? text.includes(env("PLAY_INTERNAL_LIST_NAME").toLowerCase()) : null;
    // other Google accounts signed in to this profile would be exported too: refuse.
    // Slot /u/0/ must be the expected account and slot /u/1/ must not exist (Google redirects it to /u/0/).
    const acct = await context.newPage();
    const visit = async (to: string) => {
      await acct.goto(to, { waitUntil: "domcontentloaded", timeout: 45_000 }).catch(() => null);
      await acct.waitForTimeout(2500);
      return { url: new URL(acct.url()), html: (await acct.content()).toLowerCase() };
    };
    const s0 = await visit("https://myaccount.google.com/u/0/?hl=en");
    const s1 = await visit("https://myaccount.google.com/u/1/?hl=en");
    await acct.close();
    const slot0Ok = s0.url.hostname === "myaccount.google.com" && s0.html.includes(expected);
    const slot1Exists = s1.url.hostname === "myaccount.google.com" && !/^\/u\/0(\/|$)/.test(s1.url.pathname);
    report.only_expected_account = slot0Ok && !slot1Exists;
    report.other_accounts_in_profile = slot1Exists ? "yes" : 0;
    if (!report.only_expected_account) report.account_ok = false;
    if (!report.signed_in || !report.account_ok || report.permission_wall) {
      console.log(JSON.stringify(report));
      process.exitCode = 3;
      return;
    }
    const state = JSON.stringify(await context.storageState());
    writeFileSync(join(homedir(), "afreet-play-session.b64"), Buffer.from(state).toString("base64"), { mode: 0o600 });
    writeFileSync(join(homedir(), "afreet-play-testers-url.txt"), `${u.origin}${u.pathname}`, { mode: 0o600 });
    report.session_saved = true;
    console.log(JSON.stringify(report));
  } finally {
    await context.close().catch(() => {});
  }
}

async function main(): Promise<number> {
  if (mode === "login") { await login(); return Number(process.exitCode ?? 0); }
  if (mode === "export-profile") { await exportProfile(); return Number(process.exitCode ?? 0); }
  if (mode !== "run" && mode !== "dry-run") { console.error("usage: node src/main.ts run|dry-run|login|export-profile"); return 64; }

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
