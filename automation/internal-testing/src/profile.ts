// LOCAL ONLY. Reads a Chrome profile that the person signed in to by hand (plain Chrome, no automation),
// checks it is the expected account on the Internal testing > Testers page, and returns that profile's
// session (Playwright storageState JSON) IN MEMORY. Used by `export-profile` (writes it to a file) and by
// the PC agent (pipes it straight into the GitHub secret, never to disk).
import { validateTestersUrl } from "./play_console.ts";

export type ProfileChecks = {
  signed_in: boolean;
  account_ok: boolean;
  permission_wall: boolean;
  internal_testing_page: boolean;
  list_name_seen: boolean | null;
  only_expected_account: boolean;
};

export type ProfileResult = { ok: boolean; checks: ProfileChecks; page: string; testersUrl: string | null; state: string | null };

export type ProfileOptions = { profileDir: string; testersUrl: string; expectedAccount: string; listName?: string };

export async function checkProfile(o: ProfileOptions): Promise<ProfileResult> {
  const expected = o.expectedAccount.trim().toLowerCase();
  if (!expected || !o.profileDir || !validateTestersUrl(o.testersUrl)) throw new Error("set EXPECTED_ACCOUNT, PROFILE_DIR and PLAY_CONSOLE_TESTERS_URL");
  const { chromium } = await import("playwright");
  const context = await chromium.launchPersistentContext(o.profileDir, { channel: "chrome", headless: true, locale: "en-US" });
  try {
    const page = context.pages()[0] ?? await context.newPage();
    await page.goto(o.testersUrl, { waitUntil: "domcontentloaded", timeout: 60_000 });
    await page.waitForLoadState("networkidle", { timeout: 30_000 }).catch(() => {});
    await page.waitForTimeout(3000);
    // the track page opens on "Releases"; the dedicated account only manages testers, so that tab may show
    // "You need permission to edit testing releases. Request access" - expected and harmless. Check the
    // Testers tab, which is what the worker uses.
    const testersTab = page.getByRole("tab", { name: /^\s*testers\s*$/i }).first();
    const hasTestersTab = (await testersTab.count().catch(() => 0)) > 0;
    if (hasTestersTab) {
      await testersTab.click({ timeout: 15_000 }).catch(() => {});
      await page.waitForLoadState("networkidle", { timeout: 20_000 }).catch(() => {});
      await page.waitForTimeout(2500);
    }
    const u = new URL(page.url());
    const html = (await page.content()).toLowerCase();
    const text = (await page.locator("body").innerText().catch(() => "")).toLowerCase();
    const list = (o.listName ?? "").trim().toLowerCase();
    const checks: ProfileChecks = {
      signed_in: u.hostname === "play.google.com",
      account_ok: html.includes(expected),
      // a real wall: Play Console refuses the page (not a per-feature "Request access" link)
      permission_wall: !hasTestersTab || /you don.t have (permission|access)|access denied/.test(text),
      internal_testing_page: text.includes("internal testing"),
      list_name_seen: list ? text.includes(list) : null,
      only_expected_account: false,
    };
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
    checks.only_expected_account = slot0Ok && !slot1Exists;
    if (!checks.only_expected_account) checks.account_ok = false;
    const ok = checks.signed_in && checks.account_ok && !checks.permission_wall;
    return {
      ok,
      checks,
      page: u.hostname + u.pathname.replace(/\d+/g, "N"),
      testersUrl: ok ? `${u.origin}${u.pathname}` : null,
      state: ok ? JSON.stringify(await context.storageState()) : null,
    };
  } finally {
    await context.close().catch(() => {});
  }
}
