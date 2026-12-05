// Google session monitoring for the scheduled worker (GitHub Actions, every 30 minutes).
//
//   1. gate   : if Google already refused EXACTLY this stored session (same fingerprint) and nobody has
//               re-authenticated, skip Play Console entirely: pending requests stay pending, the run is green,
//               no new alert (the server already sent one). A re-auth stores a new session -> new fingerprint.
//   2. work   : the normal run (runOnce). If it opened Play Console, the server already learned the session
//               state from finish (list read = valid) or abort (needs_reauth).
//   3. health : if the run had nothing to change (it never opened Play Console), ONE read-only page load of
//               the Testers page classifies the session. Nothing is clicked or edited.
//
// Honest limits: GitHub runners are fresh machines with changing datacenter IPs and the stored session is a
// static copy; this check DETECTS expiry within ~30 minutes. It cannot renew the stored copy (Google may
// rotate cookies during the check, but the rotated cookies are discarded with the runner).
import { createHash } from "node:crypto";
import { mkdtempSync, rmSync, writeFileSync } from "node:fs";
import { tmpdir } from "node:os";
import { join } from "node:path";
import { redact } from "./plan.ts";
import { SEL, validateTestersUrl } from "./play_console.ts";
import type { Log, RunOutcome } from "./run.ts";

export type HealthResult = "VALID_SESSION" | "NEEDS_REAUTH" | "PERMISSION_WALL" | "TEMPORARY_ERROR" | "UNKNOWN_STATUS";
export type HealthVerdict = { result: HealthResult; code: string };

/** One-way identifier of the stored session (never the session itself). */
export function sessionFingerprint(storageStateB64: string): string {
  return createHash("sha256").update(storageStateB64.trim()).digest("hex").slice(0, 32);
}

export type PageFacts = { url: string; bodyText: string; captcha: boolean; testersTab: boolean };

/** Pure classification of what the Testers page showed. */
export function classifyPage(f: PageFacts): HealthVerdict {
  let host = "";
  try { host = new URL(f.url).hostname; } catch { return { result: "UNKNOWN_STATUS", code: "bad_url" }; }
  if (host === "accounts.google.com" || host.endsWith(".accounts.google.com")) return { result: "NEEDS_REAUTH", code: "login_redirect" };
  if (f.captcha) return { result: "NEEDS_REAUTH", code: "captcha" };
  const text = f.bodyText.slice(0, 20_000);
  if (SEL.authWallText.test(text.slice(0, 5000))) return { result: "NEEDS_REAUTH", code: "verification_required" };
  if (host !== "play.google.com") return { result: "UNKNOWN_STATUS", code: "unexpected_host" };
  // a refusal of the whole page; a per-feature "Request access" (e.g. editing releases) is normal for this account
  if (/you don.t have (permission|access)|access denied/i.test(text)) return { result: "PERMISSION_WALL", code: "permission_wall" };
  if (!f.testersTab) return { result: "UNKNOWN_STATUS", code: "testers_tab_missing" };
  return { result: "VALID_SESSION", code: "ok" };
}

/** Network-level failures that say nothing about the session. */
export function isTemporaryError(e: unknown): boolean {
  const m = String((e as Error)?.message ?? e);
  return /timeout|net::ERR_|ECONNRESET|ENOTFOUND|EAI_AGAIN|ETIMEDOUT|socket hang up|Navigation failed|Target page, context or browser has been closed/i.test(m);
}

/** Opens the Testers page once with the stored session and classifies it. READ-ONLY. */
export async function checkPlayConsoleSession(cfg: { testersUrl: string; storageStateB64: string }): Promise<HealthVerdict> {
  if (!validateTestersUrl(cfg.testersUrl)) return { result: "UNKNOWN_STATUS", code: "bad_testers_url" };
  let json = "";
  try {
    json = Buffer.from(cfg.storageStateB64, "base64").toString("utf8");
    const s = JSON.parse(json);
    if (!s || !Array.isArray(s.cookies) || !s.cookies.length) throw new Error("empty");
  } catch {
    return { result: "NEEDS_REAUTH", code: "invalid_storage_state" };
  }
  const dir = mkdtempSync(join(tmpdir(), "it-h-"));
  const statePath = join(dir, "state.json");
  const { chromium } = await import("playwright");
  let browser: Awaited<ReturnType<typeof chromium.launch>> | null = null;
  try {
    writeFileSync(statePath, json, { mode: 0o600 });
    browser = await chromium.launch({ channel: "chrome", headless: true });
    const context = await browser.newContext({ storageState: statePath, locale: "en-US" });
    rmSync(dir, { recursive: true, force: true });
    const page = await context.newPage();
    const url = new URL(cfg.testersUrl);
    url.searchParams.set("hl", "en");
    await page.goto(url.toString(), { waitUntil: "domcontentloaded", timeout: 60_000 });
    await page.waitForLoadState("networkidle", { timeout: 30_000 }).catch(() => {});
    await page.waitForTimeout(2000);
    return classifyPage({
      url: page.url(),
      bodyText: await page.locator("body").innerText().catch(() => ""),
      captcha: (await page.locator('iframe[src*="recaptcha"], iframe[title*="captcha" i]').count().catch(() => 0)) > 0,
      testersTab: (await page.getByRole("tab", { name: /^\s*testers\s*$/i }).count().catch(() => 0)) > 0,
    });
  } catch (e) {
    return isTemporaryError(e) ? { result: "TEMPORARY_ERROR", code: "network" } : { result: "UNKNOWN_STATUS", code: "check_failed" };
  } finally {
    rmSync(dir, { recursive: true, force: true });
    await browser?.close().catch(() => {});
  }
}

// ------------------------------------------------------------------ one scheduled cycle

export interface SessionApi {
  sessionGate(fingerprint: string): Promise<{ skip: boolean }>;
  health(result: HealthResult, code: string, fingerprint: string): Promise<void>;
}

export type CycleOptions = {
  api: SessionApi;
  fingerprint: string;
  /** the normal worker run (runOnce) */
  runWork: () => Promise<RunOutcome>;
  check: () => Promise<HealthVerdict>;
  log: Log;
  /** health mode: only the check, no tester changes */
  healthOnly?: boolean;
};

export async function runCycle(o: CycleOptions): Promise<RunOutcome> {
  // The gate is an optimisation, never a requirement: if it fails (server not updated yet, network), the
  // run behaves exactly as before this feature (begin -> work), so a deploy-order slip cannot stop syncing.
  let gate: { skip: boolean } = { skip: false };
  let monitoring = true;
  try {
    gate = await o.api.sessionGate(o.fingerprint);
  } catch (e) {
    monitoring = false;
    o.log("session_gate_unavailable", { message: redact(String((e as Error)?.message ?? e)) });
  }
  if (gate.skip) {
    o.log("waiting_for_reauth", { hint: "Google refused this stored session; requests stay queued until Admin Panel > Re-authenticate Google" });
    return { exitCode: 0, status: "waiting_for_reauth" };
  }

  if (!o.healthOnly) {
    const out = await o.runWork();
    // Play Console was opened by the run: its finish/abort already told the server the session state
    if (out.status !== "no_changes" || !monitoring) return out;
  }

  const v = await o.check();
  o.log("session_health", { result: v.result, code: v.code });
  try {
    await o.api.health(v.result, v.code, o.fingerprint);
  } catch (e) {
    // the verdict is still in this run's log and exit code; the next run reports again
    o.log("health_report_failed", { message: redact(String((e as Error)?.message ?? e)) });
  }
  if (v.result === "NEEDS_REAUTH" || v.result === "PERMISSION_WALL") return { exitCode: 2, status: v.result === "NEEDS_REAUTH" ? "needs_reauth" : "permission_wall" };
  // a network blip is not a broken workflow: keep the run green, the server counts consecutive failures
  return { exitCode: 0, status: v.result === "VALID_SESSION" ? "session_valid" : v.result.toLowerCase() };
}
