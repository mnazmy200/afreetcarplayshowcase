// AFREET PC agent: re-authenticates the Internal Testing worker's Google session on YOUR PC.
//
//   node src/agent.ts pair XXXXX-XXXXX   one time: the code comes from Admin Panel > Google session > Pair PC
//   node src/agent.ts run                keep running (polls every 15 s for "Re-authenticate Google")
//   node src/agent.ts unpair             forgets this PC's agent token
//
// When the Admin Panel asks for a re-authentication:
//   1. plain Google Chrome (no automation, so Google's normal sign-in/2FA/CAPTCHA apply) opens the dedicated
//      profile on the Internal testing > Testers page. YOU sign in. This program never sees a password.
//   2. you close that Chrome window -> the profile is checked (expected account only, Testers page, no
//      permission wall) exactly like `export-profile`.
//   3. the session is piped from memory straight into the GitHub Actions secret PLAY_CONSOLE_STORAGE_STATE
//      with your own `gh` login (GitHub encrypts it). It is never written to disk, logged or sent to Supabase.
//   4. the server is told "ok" plus the booleans of the check, marks the session ACTIVE and starts one run.
//
// Local files (%USERPROFILE%\.afreet-agent): config.json (no secrets) and agent-token.dpapi (the agent token,
// encrypted with Windows DPAPI for your Windows user). Environment, read at `pair`:
//   INTERNAL_TESTING_AGENT_URL   https://<ref>.supabase.co/functions/v1/internal-testing-agent
//   PROFILE_DIR                  the dedicated Chrome profile, e.g. C:\Users\you\afreet-play-profile
//   PLAY_CONSOLE_TESTERS_URL     Play Console > Testing > Internal testing > Testers
//   EXPECTED_ACCOUNT             the dedicated Google account
//   PLAY_INTERNAL_LIST_NAME      optional, the email list name (only reported as seen / not seen)
//   GITHUB_REPO                  optional, default mnazmy200/afreetcarplayshowcase
//   CHROME_PATH                  optional, chrome.exe
import { spawn } from "node:child_process";
import { closeSync, existsSync, mkdirSync, openSync, readFileSync, rmSync, writeFileSync } from "node:fs";
import { homedir, hostname } from "node:os";
import { join, resolve } from "node:path";
import { fileURLToPath } from "node:url";
import { validateTestersUrl } from "./play_console.ts";
import { redact } from "./plan.ts";
import type { ProfileResult } from "./profile.ts";

// ------------------------------------------------------------------ server API

export interface AgentApi {
  poll(): Promise<{ id: string } | null>;
  progress(jobId: string, status: "awaiting_login" | "verifying"): Promise<void>;
  finish(jobId: string, ok: boolean, code: string | null, checks: Record<string, boolean | null>): Promise<{ dispatch: string | null }>;
}

export const AGENT_URL_RE = /^https:\/\/[a-z0-9-]+\.supabase\.co\/functions\/v1\/internal-testing-agent$/;

async function post(url: string, token: string | null, body: Record<string, unknown>, fetchImpl: typeof fetch) {
  const headers: Record<string, string> = { "Content-Type": "application/json" };
  if (token) headers.Authorization = `Bearer ${token}`;
  const res = await fetchImpl(url, { method: "POST", headers, body: JSON.stringify(body), signal: AbortSignal.timeout(30_000) });
  // deno-lint-ignore no-explicit-any
  let data: any = null;
  try { data = await res.json(); } catch { /* not JSON */ }
  if (!res.ok || !data?.ok) throw Object.assign(new Error(`agent api ${String(body.action)} failed: HTTP ${res.status} ${data?.code ?? ""}`.trim()), { status: res.status });
  return data;
}

export function agentApi(url: string, token: string, fetchImpl: typeof fetch = fetch): AgentApi {
  return {
    poll: async () => (await post(url, token, { action: "poll" }, fetchImpl)).job ?? null,
    progress: async (jobId, status) => { await post(url, token, { action: "progress", job_id: jobId, status }, fetchImpl); },
    finish: async (jobId, ok, code, checks) => {
      const r = await post(url, token, { action: "finish", job_id: jobId, ok, ...(code ? { code } : {}), checks }, fetchImpl);
      return { dispatch: r.dispatch ?? null };
    },
  };
}

export async function pairAgent(url: string, code: string, label: string, fetchImpl: typeof fetch = fetch): Promise<string> {
  if (!AGENT_URL_RE.test(url)) throw new Error("INTERNAL_TESTING_AGENT_URL must be https://<ref>.supabase.co/functions/v1/internal-testing-agent");
  const r = await post(url, null, { action: "pair", code, label }, fetchImpl);
  if (typeof r.token !== "string" || !/^[A-Za-z0-9_-]{43}$/.test(r.token)) throw new Error("pairing failed");
  return r.token;
}

// ------------------------------------------------------------------ one re-authentication job

export type JobDeps = {
  api: AgentApi;
  /** Opens plain Chrome on the profile and resolves when the person has closed it. */
  openChrome: () => Promise<void>;
  checkProfile: () => Promise<ProfileResult>;
  /** Writes the base64 session into the GitHub secret. Must not log or persist it. */
  storeSecret: (b64: string) => Promise<void>;
  log: (event: string, fields?: Record<string, unknown>) => void;
  keepAliveMs?: number;
};

export type JobOutcome = { ok: boolean; code: string };

/** Failure code for a profile check that did not pass (most specific first). */
export function checkFailureCode(c: ProfileResult["checks"]): string {
  if (!c.signed_in) return "not_signed_in";
  if (!c.only_expected_account) return "other_accounts_or_wrong_account";
  if (!c.account_ok) return "wrong_account";
  if (c.permission_wall) return "permission_wall";
  return "check_failed";
}

export async function handleJob(jobId: string, d: JobDeps): Promise<JobOutcome> {
  let checks: Record<string, boolean | null> = {};
  const finish = async (ok: boolean, code: string): Promise<JobOutcome> => {
    try {
      const r = await d.api.finish(jobId, ok, ok ? null : code, checks);
      d.log(ok ? "reauth_succeeded" : "reauth_failed", { code, retry_run: r.dispatch });
    } catch (e) {
      d.log("finish_report_failed", { code, message: redact(String((e as Error)?.message ?? e)) });
    }
    return { ok, code };
  };

  await d.api.progress(jobId, "awaiting_login");
  d.log("waiting_for_sign_in", { hint: "Sign in to Google in the Chrome window, open Internal testing > Testers, then close Chrome." });
  // keep the job alive on the server while the person signs in (jobs idle for 30 minutes expire)
  const keep = setInterval(() => { d.api.progress(jobId, "awaiting_login").catch(() => {}); }, d.keepAliveMs ?? 5 * 60_000);
  try {
    await d.openChrome();
  } catch (e) {
    clearInterval(keep);
    d.log("chrome_failed", { message: redact(String((e as Error)?.message ?? e)) });
    return finish(false, "chrome_failed");
  }
  clearInterval(keep);

  await d.api.progress(jobId, "verifying").catch(() => {});
  let r: ProfileResult;
  try {
    r = await d.checkProfile();
  } catch (e) {
    d.log("profile_check_crashed", { message: redact(String((e as Error)?.message ?? e)) });
    return finish(false, "profile_check_failed");
  }
  checks = { ...r.checks };
  if (!r.ok || !r.state) return finish(false, checkFailureCode(r.checks));

  try {
    await d.storeSecret(Buffer.from(r.state).toString("base64"));
  } catch (e) {
    checks.secret_updated = false;
    d.log("secret_update_failed", { message: redact(String((e as Error)?.message ?? e)) });
    return finish(false, "secret_update_failed");
  }
  checks.secret_updated = true;
  return finish(true, "ok");
}

/** Polls forever (or `rounds` times in tests). One job at a time; transient errors back off. */
export async function agentLoop(d: JobDeps & { sleep: (ms: number) => Promise<void>; pollMs?: number; rounds?: number }) {
  let fails = 0;
  for (let i = 0; d.rounds === undefined || i < d.rounds; i++) {
    try {
      const job = await d.api.poll();
      fails = 0;
      if (job) {
        d.log("reauth_job", { job: job.id });
        await handleJob(job.id, d);
      }
    } catch (e) {
      fails++;
      const status = (e as { status?: number })?.status;
      d.log("poll_failed", { status: status ?? null, message: redact(String((e as Error)?.message ?? e)) });
      if (status === 401) throw new Error("this PC is no longer paired (revoked or re-paired elsewhere): run `npm run agent:pair -- CODE`");
    }
    await d.sleep(fails ? Math.min(15_000 * 2 ** fails, 5 * 60_000) : d.pollMs ?? 15_000);
  }
}

// ------------------------------------------------------------------ local machinery (Windows PC)

const DIR = join(homedir(), ".afreet-agent");
const CONFIG = join(DIR, "config.json");
const TOKEN = join(DIR, "agent-token.dpapi");

type AgentConfig = { agentUrl: string; profileDir: string; testersUrl: string; expectedAccount: string; listName: string; repo: string; chromePath: string };

function runPs(script: string, input: string): Promise<string> {
  return new Promise((resolve, reject) => {
    const p = spawn("powershell.exe", ["-NoProfile", "-NonInteractive", "-Command", script], { stdio: ["pipe", "pipe", "pipe"], windowsHide: true });
    let out = "";
    p.stdout.on("data", (b) => { out += b; });
    p.on("error", reject);
    p.on("close", (c) => c === 0 ? resolve(out.trim()) : reject(new Error(`DPAPI step failed (${c})`)));
    p.stdin.end(input);
  });
}
const PROTECT = "Add-Type -AssemblyName System.Security; $b=[Text.Encoding]::UTF8.GetBytes([Console]::In.ReadToEnd()); " +
  "[Convert]::ToBase64String([Security.Cryptography.ProtectedData]::Protect($b,$null,'CurrentUser'))";
const UNPROTECT = "Add-Type -AssemblyName System.Security; $b=[Convert]::FromBase64String([Console]::In.ReadToEnd().Trim()); " +
  "[Text.Encoding]::UTF8.GetString([Security.Cryptography.ProtectedData]::Unprotect($b,$null,'CurrentUser'))";

async function saveToken(token: string) {
  if (process.platform !== "win32") throw new Error("the agent stores its token with Windows DPAPI: run it on the Windows PC");
  mkdirSync(DIR, { recursive: true });
  writeFileSync(TOKEN, await runPs(PROTECT, token), { mode: 0o600 });
}
async function loadToken(): Promise<string> {
  if (!existsSync(TOKEN)) throw new Error("not paired: run `npm run agent:pair -- CODE` (code from Admin Panel > Google session > Pair PC)");
  return runPs(UNPROTECT, readFileSync(TOKEN, "utf8"));
}

function findChrome(): string {
  const env = (process.env.CHROME_PATH ?? "").trim();
  const c = [env, join(process.env.PROGRAMFILES ?? "C:\\Program Files", "Google\\Chrome\\Application\\chrome.exe"),
    join(process.env["PROGRAMFILES(X86)"] ?? "C:\\Program Files (x86)", "Google\\Chrome\\Application\\chrome.exe"),
    join(process.env.LOCALAPPDATA ?? "", "Google\\Chrome\\Application\\chrome.exe")].filter(Boolean);
  const hit = c.find((p) => existsSync(p));
  if (!hit) throw new Error("Google Chrome not found: set CHROME_PATH");
  return hit;
}

/** True while some Chrome process holds the profile (Windows keeps <profile>\lockfile open exclusively). */
function profileInUse(profileDir: string): boolean {
  const lock = join(profileDir, "lockfile");
  if (!existsSync(lock)) return false;
  try { closeSync(openSync(lock, "r+")); return false; } catch { return true; }
}

function openChromeFn(cfg: AgentConfig) {
  return async () => {
    if (profileInUse(cfg.profileDir)) throw new Error("the Afreet Chrome profile is already open: close that Chrome window and click Re-authenticate again");
    // plain Chrome, no remote debugging / automation flags: Google's own sign-in, 2FA and CAPTCHA apply
    const p = spawn(cfg.chromePath, [`--user-data-dir=${cfg.profileDir}`, "--no-first-run", "--new-window", cfg.testersUrl], { stdio: "ignore" });
    await new Promise<void>((resolve, reject) => { p.on("error", reject); p.on("exit", () => resolve()); });
    const deadline = Date.now() + 25 * 60_000;
    while (profileInUse(cfg.profileDir)) {
      if (Date.now() > deadline) throw new Error("Chrome was not closed within 25 minutes");
      await new Promise((r) => setTimeout(r, 2000));
    }
  };
}

function storeSecretFn(repo: string) {
  return (b64: string) => new Promise<void>((resolve, reject) => {
    // gh reads the value from stdin; nothing is echoed. Output is discarded so it can never reach a log.
    const p = spawn("gh", ["secret", "set", "PLAY_CONSOLE_STORAGE_STATE", "-R", repo], { stdio: ["pipe", "ignore", "ignore"], windowsHide: true });
    p.on("error", () => reject(new Error("GitHub CLI (gh) not found or not signed in: run `gh auth login`")));
    p.on("close", (c) => c === 0 ? resolve() : reject(new Error(`gh secret set exited with ${c} (is gh signed in with access to ${repo}?)`)));
    p.stdin.end(b64);
  });
}

const log = (event: string, fields: Record<string, unknown> = {}) =>
  console.log(redact(JSON.stringify({ t: new Date().toISOString(), event, ...fields })));

async function cli(argv: string[]): Promise<number> {
  if (process.env.CI) throw new Error("the agent only runs on your own PC");
  const [cmd, arg] = argv;
  const env = (k: string) => (process.env[k] ?? "").trim();
  if (cmd === "pair") {
    const cfg: AgentConfig = {
      agentUrl: env("INTERNAL_TESTING_AGENT_URL"), profileDir: env("PROFILE_DIR"), testersUrl: env("PLAY_CONSOLE_TESTERS_URL"),
      expectedAccount: env("EXPECTED_ACCOUNT").toLowerCase(), listName: env("PLAY_INTERNAL_LIST_NAME"),
      repo: env("GITHUB_REPO") || "mnazmy200/afreetcarplayshowcase", chromePath: findChrome(),
    };
    if (!AGENT_URL_RE.test(cfg.agentUrl)) throw new Error("set INTERNAL_TESTING_AGENT_URL (https://<ref>.supabase.co/functions/v1/internal-testing-agent)");
    if (!cfg.profileDir || !existsSync(cfg.profileDir)) throw new Error("set PROFILE_DIR to the dedicated Chrome profile folder");
    if (!validateTestersUrl(cfg.testersUrl)) throw new Error("set PLAY_CONSOLE_TESTERS_URL (Internal testing > Testers page)");
    if (!/^[^@\s]+@[^@\s]+$/.test(cfg.expectedAccount)) throw new Error("set EXPECTED_ACCOUNT");
    if (!/^[A-Za-z0-9_.-]+\/[A-Za-z0-9_.-]+$/.test(cfg.repo)) throw new Error("GITHUB_REPO must be owner/name");
    if (!arg) throw new Error("usage: npm run agent:pair -- XXXXX-XXXXX");
    const token = await pairAgent(cfg.agentUrl, arg, hostname().replace(/[^\w .-]/g, "").slice(0, 64) || "PC");
    await saveToken(token);
    mkdirSync(DIR, { recursive: true });
    writeFileSync(CONFIG, JSON.stringify(cfg, null, 2), { mode: 0o600 });
    log("paired", { config: CONFIG });
    return 0;
  }
  if (cmd === "unpair") {
    rmSync(TOKEN, { force: true });
    log("unpaired", { hint: "also click 'Revoke PC' in the Admin Panel" });
    return 0;
  }
  if (cmd === "run") {
    if (!existsSync(CONFIG)) throw new Error("not paired: run `npm run agent:pair -- CODE` first");
    const cfg = JSON.parse(readFileSync(CONFIG, "utf8")) as AgentConfig;
    const token = await loadToken();
    const { checkProfile } = await import("./profile.ts");
    log("agent_started", { repo: cfg.repo, hint: "leave this window open; use Admin Panel > Re-authenticate Google" });
    await agentLoop({
      api: agentApi(cfg.agentUrl, token),
      openChrome: openChromeFn(cfg),
      checkProfile: () => checkProfile({ profileDir: cfg.profileDir, testersUrl: cfg.testersUrl, expectedAccount: cfg.expectedAccount, listName: cfg.listName }),
      storeSecret: storeSecretFn(cfg.repo),
      log,
      sleep: (ms) => new Promise((r) => setTimeout(r, ms)),
    });
    return 0;
  }
  console.error("usage: node src/agent.ts pair CODE | run | unpair");
  return 64;
}

if (process.argv[1] && fileURLToPath(import.meta.url) === resolve(process.argv[1])) {
  cli(process.argv.slice(2)).then((c) => process.exit(c), (e) => { log("agent_stopped", { message: redact(String(e?.message ?? e)) }); process.exit(1); });
}
