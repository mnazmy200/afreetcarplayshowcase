// Client for the internal-testing-worker Edge Function (bearer token; never logged).
import type { Api, RemovalReport, RunReport, Work } from "./run.ts";

export function httpApi(url: string, token: string, fetchImpl: typeof fetch = fetch): Api {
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
  return {
    preview: (runId) => call({ action: "preview", run_id: runId }) as Promise<Work>,
    begin: (runId) => call({ action: "begin", run_id: runId }) as Promise<Work>,
    heartbeat: async (runId) => { await call({ action: "heartbeat", run_id: runId }); },
    checkpoint: async (runId, result: RemovalReport) => { await call({ action: "checkpoint", run_id: runId, result }); },
    finish: (runId, result: RunReport) => call({ action: "finish", run_id: runId, result }),
    abort: async (runId, code, message) => { await call({ action: "abort", run_id: runId, code, message }); },
  };
}
