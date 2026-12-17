// Client for the internal-testing-worker Edge Function (bearer token; never logged).
import type { EmailsApi } from "./emails.ts";
import type { HealthResult, SessionApi } from "./health.ts";
import type { Api, RemovalReport, RunReport, Work } from "./run.ts";

/**
 * `fingerprint` (optional) is the one-way SHA-256 prefix of the stored Google session. It is sent with
 * abort so the server knows WHICH stored session Google refused, and later runs with the same one wait for
 * a re-authentication instead of failing every 30 minutes.
 */
export function httpApi(url: string, token: string, fetchImpl: typeof fetch = fetch, fingerprint?: string): Api & SessionApi & EmailsApi {
  async function call(body: Record<string, unknown>) {
    const res = await fetchImpl(url, {
      method: "POST",
      headers: { Authorization: `Bearer ${token}`, "Content-Type": "application/json" },
      body: JSON.stringify(body),
      signal: AbortSignal.timeout(60_000),
    });
    // deno-lint-ignore no-explicit-any
    let data: any = null;
    try { data = await res.json(); } catch { /* not JSON */ }
    if (!res.ok || !data?.ok) throw new Error(`worker api ${String(body.action)} failed: HTTP ${res.status} ${data?.code ?? ""}`.trim());
    return data;
  }
  // session calls are not part of a lock-holding run; they still carry a run id for the server's validation
  const sessionRun = `session-${process.env.GITHUB_RUN_ID || "local"}-${process.env.GITHUB_RUN_ATTEMPT || "1"}`;
  return {
    preview: (runId) => call({ action: "preview", run_id: runId }) as Promise<Work>,
    begin: (runId) => call({ action: "begin", run_id: runId }) as Promise<Work>,
    heartbeat: async (runId) => { await call({ action: "heartbeat", run_id: runId }); },
    reconcile: (runId, missing, listSize) => call({ action: "reconcile", run_id: runId, missing, list_size: listSize }) as Promise<Work & { skipped?: boolean; reconciled?: number }>,
    checkpoint: async (runId, result: RemovalReport) => { await call({ action: "checkpoint", run_id: runId, result }); },
    finish: (runId, result: RunReport) => call({ action: "finish", run_id: runId, result }),
    abort: async (runId, code, message) => {
      await call({ action: "abort", run_id: runId, code, message, ...(fingerprint ? { fingerprint } : {}) });
    },
    sessionGate: async (fp) => ({ skip: !!(await call({ action: "session_gate", run_id: sessionRun, fingerprint: fp })).skip }),
    health: async (result: HealthResult, code, fp) => { await call({ action: "health", run_id: sessionRun, result, code, fingerprint: fp }); },
    sendEmails: async () => {
      const r = await call({ action: "send_emails", run_id: `emails-${process.env.GITHUB_RUN_ID || "local"}-${process.env.GITHUB_RUN_ATTEMPT || "1"}` });
      return { emails: { sent: Number(r.emails?.sent) || 0, failed: Number(r.emails?.failed) || 0 }, next_due_seconds: typeof r.next_due_seconds === "number" ? r.next_due_seconds : null };
    },
  };
}
