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
import { createHash } from "node:crypto";
import { mkdtempSync, rmSync, writeFileSync } from "node:fs";
import { tmpdir } from "node:os";
import { join } from "node:path";
import { AutomationError, type TesterList } from "./run.ts";
import { norm, redact } from "./plan.ts";

export const SEL = {
  editListButton: /edit/i,                                  // pencil button on the email list's row
  dialog: '[role="dialog"], mat-dialog-container, material-dialog',
  addInput: /add email address|email addresses|add email/i, // textbox inside the list editor
  saveButton: /^\s*save changes\s*$/i,                      // in the list editor
  cancelButton: /^\s*(cancel|close)\s*$/i,
  editorHeading: /^\s*edit email list\s*$/i,
  confirmHeading: /^\s*save changes to email list\?\s*$/i,   // second dialog that appears after "Save changes"
  confirmSave: /^\s*save\s*$/i,                             // its confirm button (the other is "Cancel")
  errorText: '[role="alert"], mat-error, .mat-mdc-form-field-error, material-snackbar-panel, [role="status"]', // only read for diagnostics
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
    // pinned to its heading: "the last dialog" would switch to the save confirmation once that opens
    return page.locator(SEL.dialog).filter({ has: page.getByRole("heading", { name: SEL.editorHeading }) }).last();
  }

  // Testers are the entries that have their own "Remove email address <address>" button (one per grid row).
  // Help text in the dialog also contains example addresses, so the dialog text as a whole is NOT the list.
  const REMOVE_PREFIX = "remove email address ";
  async function snapshotEditor(dialog: ReturnType<typeof page.locator>) {
    return dialog.evaluate((root, prefix) => {
      const re = /[A-Za-z0-9._%+-]+@[A-Za-z0-9.-]+\.[A-Za-z]{2,}/g;
      const fromButtons = [...root.querySelectorAll("button")]
        .map((b) => (b.getAttribute("aria-label") || "").trim().toLowerCase())
        .filter((l) => l.startsWith(prefix)).map((l) => l.slice(prefix.length).trim());
      const fromRows = [...root.querySelectorAll('[role="grid"] [role="row"]')]
        .flatMap((r) => ((r as HTMLElement).innerText.match(re) || []).map((e) => e.toLowerCase()));
      return { fromButtons, fromRows };
    }, REMOVE_PREFIX);
  }

  async function readEditor(dialog: ReturnType<typeof page.locator>): Promise<string[]> {
    // the grid may be virtualized: scroll every scrollable element to the bottom until no new entry appears
    const buttons = new Set<string>(), rows = new Set<string>();
    for (let i = 0; i < 30; i++) {
      const s = await snapshotEditor(dialog);
      s.fromButtons.forEach((e) => buttons.add(norm(e)));
      s.fromRows.forEach((e) => rows.add(norm(e)));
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
    const a = [...buttons].sort(), b = [...rows].sort();
    // both views of the list must agree exactly; otherwise the page is not what this code expects
    if (a.length !== b.length || a.some((e, i) => e !== b[i])) {
      await fail("ui_changed", `list editor: ${a.length} remove buttons vs ${b.length} grid rows`);
    }
    return a;
  }

  async function closeEditor(dialog: ReturnType<typeof page.locator>) {
    const cancel = dialog.getByRole("button", { name: SEL.cancelButton }).first();
    if (await cancel.count()) await cancel.click().catch(() => {});
    else await page.keyboard.press("Escape");
    await dialog.waitFor({ state: "hidden", timeout: 10_000 }).catch(() => {});
  }

  await gotoTesters();
  const droppedInvalid = new Set<string>();

  return {
    async read(opts = {}) {
      if (opts.fresh) await gotoTesters();
      const dialog = await openEditor();
      const list = await readEditor(dialog);
      await closeEditor(dialog);
      return list;
    },

    async apply(add, remove) {
      // removals in one save; then every new address in its OWN save. Play Console refuses to save the
      // whole list while one address is "invalid", so a bad address now only fails itself: it is skipped,
      // the run re-reads the list, sees it missing and reports it as add_failed.
      if (remove.length) {
        const dialog = await openEditor();
        for (const email of remove) {
          // exact accessible name only: can never match "Delete email list" or any other button
          const button = dialog.getByRole("button", { name: `Remove email address ${email}`, exact: true });
          if ((await button.count()) !== 1) await fail("ui_changed", "remove button for an address not found exactly once in the list editor");
          try {
            await button.click();
          } catch {
            await fail("ui_changed", "remove button for an address could not be clicked");
          }
        }
        if (!(await saveEditor(dialog))) await fail("ui_changed", "list editor refused to save the removals (an entry is marked invalid)");
      }
      for (const email of add) {
        const dialog = await openEditor();
        const input = dialog.getByRole("textbox", { name: SEL.addInput }).first();
        const anyInput = dialog.locator("input[type='email'], input[type='text'], textarea").first();
        const box = (await input.count()) ? input : anyInput;
        try {
          await box.click();
          await box.fill("");
          await box.pressSequentially(email, { delay: 15 });
          await box.press("Enter");
        } catch {
          await fail("ui_changed", "address input not found in the list editor");
        }
        await page.waitForTimeout(1000);
        const accepted = await dialog.getByRole("button", { name: `Remove email address ${norm(email)}` }).count().catch(() => 0);
        if (!accepted) { await gotoTesters(); continue; }
        if (await saveEditor(dialog)) continue;
        // Play Console refused: some entry is "invalid". Let it drop the invalid entries itself and see which went.
        const before = new Set((await snapshotEditor(dialog)).fromButtons.map(norm));
        const dropInvalid = dialog.getByRole("button", { name: /remove invalid emails?/i }).or(dialog.getByText(/^\s*remove invalid emails?\s*$/i));
        if (!(await dropInvalid.count())) await fail("ui_changed", "list editor refused to save and offers no 'Remove invalid emails'");
        await dropInvalid.first().click();
        await page.waitForTimeout(1000);
        const after = new Set((await snapshotEditor(dialog)).fromButtons.map(norm));
        const gone = [...before].filter((e) => !after.has(e));
        const hash = (e: string) => createHash("sha256").update(e).digest("hex").slice(0, 8);
        console.log(JSON.stringify({ t: new Date().toISOString(), event: "invalid_dropped", count: gone.length,
          new_address: gone.includes(norm(email)), ids: gone.map(hash) }));
        const existing = gone.filter((e) => e !== norm(email));
        if (!existing.length) { await gotoTesters(); continue; }        // only the new address was bad: skip it
        existing.forEach((e) => droppedInvalid.add(e));                  // an old entry was bad: save without it
        if (!(await saveEditor(dialog))) await fail("ui_changed", "list editor still refused to save after removing invalid emails");
      }

      // true = saved; false = Play Console kept the editor open because an entry is invalid
      async function saveEditor(dialog: ReturnType<typeof page.locator>): Promise<boolean> {
      const save = dialog.getByRole("button", { name: SEL.saveButton });
      if ((await save.count()) !== 1) await fail("ui_changed", "Save changes button not found exactly once in the list editor");
      try {
        await save.click();
      } catch {
        await checkAuth();
        await fail("ui_changed", "Save changes could not be clicked");
      }
      // Play Console then asks "Save changes to email list?" (Cancel / Save)
      const confirmHeading = page.getByRole("heading", { name: SEL.confirmHeading });
      const confirm = page.locator(SEL.dialog).filter({ has: confirmHeading }).last();
      try {
        await confirm.waitFor({ state: "visible", timeout: 15_000 });
      } catch {
        await checkAuth();
        await fail("ui_changed", "the save confirmation dialog did not appear");
      }
      const ok = confirm.getByRole("button", { name: SEL.confirmSave });
      if ((await ok.count()) !== 1) await fail("ui_changed", "Save button not found exactly once in the save confirmation");
      try {
        await ok.click();
        await confirmHeading.first().waitFor({ state: "hidden", timeout: 30_000 });
        await page.getByRole("heading", { name: SEL.editorHeading }).first().waitFor({ state: "hidden", timeout: 30_000 });
      } catch {
        await checkAuth();
        // say which step hung and what Play Console itself said (addresses masked; no screenshots in CI)
        const confirmOpen = await confirmHeading.first().isVisible().catch(() => false);
        const editorOpen = await page.getByRole("heading", { name: SEL.editorHeading }).first().isVisible().catch(() => false);
        const said = await page.locator(SEL.errorText).allInnerTexts().catch(() => [] as string[]);
        if (editorOpen) {
          // the editor's own text (addresses masked) usually says why it refused to save
          const dlg = await page.locator(SEL.dialog).filter({ has: page.getByRole("heading", { name: SEL.editorHeading }) }).last()
            .innerText().catch(() => "");
          if (!confirmOpen && /invalid email address/i.test(dlg)) return false;
          said.push(dlg.split("\n").filter((l) => !/@/.test(l)).join(" ").slice(0, 400));
        }
        const text = redact(said.map((s) => s.replace(/\s+/g, " ").trim()).filter(Boolean).join(" | ")).slice(0, 300);
        await fail("ui_changed", `saving the email list did not complete (${confirmOpen ? "confirmation still open" : editorOpen ? "editor still open" : "dialogs closed late"}` +
          `${text ? `; Play Console says: ${text}` : "; no error text shown"})`);
      }
      await page.waitForLoadState("networkidle", { timeout: 20_000 }).catch(() => {});
      return true;
      }
    },

    droppedInvalid,

    async close() {
      await context.close().catch(() => {});
      await browser.close().catch(() => {});
      rmSync(dir, { recursive: true, force: true });
    },
  };
}
