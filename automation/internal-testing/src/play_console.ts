// Playwright access to ONE Internal Testing email list in Google Play Console.
//
// There is no official API for Internal Testing individual email lists (the Play Developer API only
// accepts Google Groups), so this drives the Play Console web UI with a saved session of a dedicated
// Google account that has only the "Manage testing tracks" permission.
//
// Safety:
//   - sign-in page, "Verify it's you", 2-Step Verification or CAPTCHA  ->  stop with needs_reauth (never bypassed)
//   - any element not found where expected                              ->  stop with ui_changed
//   - entries are added/removed one by one; every other entry is left untouched (no CSV replace)
//   - nothing is logged except counts; no screenshots in CI (the repository is public)
//
// All Play Console selectors are in SEL below: if Google changes the UI, fix them there and run
// `node src/main.ts dry-run` locally (headed) to check.
import { mkdtempSync, rmSync, writeFileSync } from "node:fs";
import { tmpdir } from "node:os";
import { join } from "node:path";
import { AutomationError, type TesterList } from "./run.ts";
import { extractEmails, norm } from "./plan.ts";

export const SEL = {
  editListButton: /edit/i,                                  // pencil button on the email list's row
  dialog: '[role="dialog"], mat-dialog-container, material-dialog',
  addInput: /add email address|email addresses|add email/i, // textbox inside the list editor
  removeButton: /remove|delete/i,                           // "x" next to one address
  saveButton: /^\s*save( changes)?\s*$/i,
  cancelButton: /^\s*(cancel|close)\s*$/i,
  authWallText: /verify it.s you|2-step verification|confirm it.s you|unusual activity|sign in to continue|choose an account|couldn.t sign you in/i,
} as const;

const TIMEOUT = 30_000;

export type PlayConsoleConfig = {
  testersUrl: string;          // Play Console > Testing > Internal testing > Testers tab (URL)
  listName: string;            // exact name of the email list used for this channel
  storageStateB64: string;     // base64 of Playwright storageState JSON (dedicated account)
  headed?: boolean;
  debugDir?: string;           // local runs only: screenshots on failure
};

export function validateTestersUrl(u: string): boolean {
  try {
    const x = new URL(u);
    return x.protocol === "https:" && x.hostname === "play.google.com" && x.pathname.startsWith("/console/");
  } catch {
    return false;
  }
}

export async function openPlayConsoleList(cfg: PlayConsoleConfig): Promise<TesterList> {
  if (!validateTestersUrl(cfg.testersUrl)) throw new AutomationError("error", "PLAY_CONSOLE_TESTERS_URL must be a https://play.google.com/console/... URL");
  if (!cfg.listName.trim()) throw new AutomationError("error", "PLAY_INTERNAL_LIST_NAME is empty");

  // storage state goes to a private temp file that is deleted on close (never printed)
  const dir = mkdtempSync(join(tmpdir(), "it-"));
  const statePath = join(dir, "state.json");
  try {
    const json = Buffer.from(cfg.storageStateB64, "base64").toString("utf8");
    JSON.parse(json);
    writeFileSync(statePath, json, { mode: 0o600 });
  } catch {
    rmSync(dir, { recursive: true, force: true });
    throw new AutomationError("needs_reauth", "PLAY_CONSOLE_STORAGE_STATE is missing or not valid base64 JSON");
  }

  const { chromium } = await import("playwright");
  // Google Chrome (preinstalled on GitHub's ubuntu runners) rather than bundled Chromium
  let browser: Awaited<ReturnType<typeof chromium.launch>>;
  let context: Awaited<ReturnType<typeof browser.newContext>>;
  try {
    browser = await chromium.launch({ channel: "chrome", headless: !cfg.headed });
    context = await browser.newContext({ storageState: statePath, locale: "en-US", viewport: { width: 1440, height: 1000 } });
  } finally {
    // the session file is only needed to create the context: delete it straight away, success or not
    rmSync(dir, { recursive: true, force: true });
  }
  context.setDefaultTimeout(TIMEOUT);
  const page = await context.newPage();

  const isCI = !!process.env.CI;
  const fail = async (code: "needs_reauth" | "ui_changed", msg: string): Promise<never> => {
    if (cfg.debugDir && !isCI) await page.screenshot({ path: join(cfg.debugDir, `it-${code}-${Date.now()}.png`), fullPage: true }).catch(() => {});
    throw new AutomationError(code, msg);
  };

  async function checkAuth() {
    const host = new URL(page.url()).hostname;
    if (host === "accounts.google.com" || host.endsWith(".accounts.google.com")) await fail("needs_reauth", "Google sign-in page shown: the saved session expired or needs verification");
    if (await page.locator('iframe[src*="recaptcha"], iframe[title*="captcha" i]').count()) await fail("needs_reauth", "CAPTCHA shown");
    const body = await page.locator("body").innerText().catch(() => "");
    if (SEL.authWallText.test(body.slice(0, 5000))) await fail("needs_reauth", "Google asked to verify the sign-in (MFA / re-authentication)");
  }

  async function gotoTesters() {
    const url = new URL(cfg.testersUrl);
    url.searchParams.set("hl", "en");
    try {
      await page.goto(url.toString(), { waitUntil: "domcontentloaded", timeout: 60_000 });
      await page.waitForLoadState("networkidle", { timeout: 30_000 }).catch(() => {});
    } catch {
      await checkAuth();
      await fail("ui_changed", "Play Console testers page did not load");
    }
    await checkAuth();
  }

  async function openEditor() {
    const name = cfg.listName.trim();
    const row = page.locator('tr, [role="row"], li, material-list-item, .list-row').filter({ hasText: name }).first();
    try {
      await row.waitFor({ state: "visible" });
    } catch {
      await checkAuth();
      await fail("ui_changed", "email list row not found on the Testers tab (check PLAY_INTERNAL_LIST_NAME)");
    }
    const edit = row.getByRole("button", { name: SEL.editListButton }).first();
    try {
      await edit.click();
      await page.locator(SEL.dialog).last().waitFor({ state: "visible" });
    } catch {
      await fail("ui_changed", "could not open the email list editor");
    }
    return page.locator(SEL.dialog).last();
  }

  async function readEditor(dialog: ReturnType<typeof page.locator>): Promise<string[]> {
    // the list may be virtualized: scroll every scrollable element to the bottom until no new address appears
    let seen = new Set<string>();
    for (let i = 0; i < 30; i++) {
      for (const e of extractEmails(await dialog.innerText())) seen.add(e);
      const moved = await dialog.evaluate((root) => {
        let any = false;
        for (const el of [root, ...root.querySelectorAll("*")] as HTMLElement[]) {
          if (el.scrollHeight > el.clientHeight + 4 && el.scrollTop + el.clientHeight < el.scrollHeight - 2) {
            el.scrollTop = el.scrollHeight;
            any = true;
          }
        }
        return any;
      });
      if (!moved) break;
      await page.waitForTimeout(300);
    }
    for (const e of extractEmails(await dialog.innerText())) seen.add(e);
    seen = new Set([...seen].map(norm));
    return [...seen].sort();
  }

  async function closeEditor(dialog: ReturnType<typeof page.locator>) {
    const cancel = dialog.getByRole("button", { name: SEL.cancelButton }).first();
    if (await cancel.count()) await cancel.click().catch(() => {});
    else await page.keyboard.press("Escape");
    await dialog.waitFor({ state: "hidden", timeout: 10_000 }).catch(() => {});
  }

  await gotoTesters();

  return {
    async read(opts = {}) {
      if (opts.fresh) await gotoTesters();
      const dialog = await openEditor();
      const list = await readEditor(dialog);
      await closeEditor(dialog);
      return list;
    },

    async apply(add, remove) {
      const dialog = await openEditor();
      for (const email of remove) {
        const item = dialog.locator("li, tr, [role='row'], [role='listitem'], [role='option'], mat-chip, mat-chip-row, div")
          .filter({ hasText: new RegExp(`^\\s*${email.replace(/[.*+?^${}()|[\]\\]/g, "\\$&")}\\s*$`, "i") })
          .last();
        const button = item.getByRole("button", { name: SEL.removeButton }).first();
        const fallback = item.locator("xpath=..").getByRole("button", { name: SEL.removeButton }).first();
        try {
          if (await button.count()) await button.click(); else await fallback.click();
        } catch {
          await fail("ui_changed", "remove button for an address not found in the list editor");
        }
      }
      if (add.length) {
        const input = dialog.getByRole("textbox", { name: SEL.addInput }).first();
        const anyInput = dialog.locator("input[type='email'], input[type='text'], textarea").first();
        const box = (await input.count()) ? input : anyInput;
        try {
          await box.fill(add.join(", "));
          await box.press("Enter");
        } catch {
          await fail("ui_changed", "address input not found in the list editor");
        }
      }
      const save = dialog.getByRole("button", { name: SEL.saveButton }).first();
      try {
        await save.waitFor({ state: "visible" });
        await save.click();
        await dialog.waitFor({ state: "hidden", timeout: 30_000 });
      } catch {
        await checkAuth();
        await fail("ui_changed", "saving the email list did not complete");
      }
      await page.waitForLoadState("networkidle", { timeout: 20_000 }).catch(() => {});
    },

    async close() {
      await context.close().catch(() => {});
      await browser.close().catch(() => {});
      rmSync(dir, { recursive: true, force: true });
    },
  };
}
