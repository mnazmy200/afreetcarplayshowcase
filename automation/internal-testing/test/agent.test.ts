// PC agent: one re-authentication job with fake Chrome / profile check / GitHub secret / server API.
import { test } from "node:test";
import assert from "node:assert/strict";
import { AGENT_URL_RE, type AgentApi, agentApi, agentLoop, checkFailureCode, handleJob, type JobDeps, pairAgent } from "../src/agent.ts";
import type { ProfileResult } from "../src/profile.ts";

const JOB = "11111111-2222-4333-8444-555555555555";
const STATE = JSON.stringify({ cookies: [{ name: "SID", value: "very-secret-cookie-value" }], origins: [] });
const goodChecks = { signed_in: true, account_ok: true, permission_wall: false, internal_testing_page: true, list_name_seen: true, only_expected_account: true };

function fakes(profile: Partial<ProfileResult> = {}, opts: { chromeFails?: boolean; secretFails?: boolean } = {}) {
  const calls = { progress: [] as string[], finish: [] as { ok: boolean; code: string | null; checks: Record<string, unknown> }[], secrets: [] as string[], logs: [] as string[] };
  const api: AgentApi = {
    poll: async () => null,
    progress: async (_j, s) => { calls.progress.push(s); },
    finish: async (_j, ok, code, checks) => { calls.finish.push({ ok, code, checks }); return { dispatch: ok ? "sent" : null }; },
  };
  const d: JobDeps = {
    api,
    openChrome: async () => { if (opts.chromeFails) throw new Error("chrome missing"); },
    checkProfile: async () => ({ ok: true, checks: { ...goodChecks }, page: "play.google.com/console", testersUrl: "https://play.google.com/console/x", state: STATE, ...profile }),
    storeSecret: async (b64) => { if (opts.secretFails) throw new Error("gh not signed in"); calls.secrets.push(b64); },
    log: (e, f) => calls.logs.push(JSON.stringify({ e, ...f })),
  };
  return { d, calls };
}

test("success: waits for sign-in, verifies, stores the session in the GitHub secret, reports only booleans", async () => {
  const { d, calls } = fakes();
  const r = await handleJob(JOB, d);
  assert.deepEqual(r, { ok: true, code: "ok" });
  assert.deepEqual(calls.progress, ["awaiting_login", "verifying"]);
  assert.equal(calls.secrets.length, 1);
  assert.equal(Buffer.from(calls.secrets[0], "base64").toString(), STATE);
  assert.equal(calls.finish.length, 1);
  assert.equal(calls.finish[0].ok, true);
  assert.equal(calls.finish[0].checks.secret_updated, true);
  for (const v of Object.values(calls.finish[0].checks)) assert.ok(v === null || typeof v === "boolean");
  const out = JSON.stringify(calls.finish) + calls.logs.join("\n");
  assert.ok(!out.includes("very-secret-cookie-value") && !out.includes(calls.secrets[0]), "session never reported or logged");
});

test("wrong account / other accounts in profile / not signed in / permission wall: failed, secret untouched", async () => {
  for (const [checks, code] of [
    [{ ...goodChecks, signed_in: false }, "not_signed_in"],
    [{ ...goodChecks, only_expected_account: false, account_ok: false }, "other_accounts_or_wrong_account"],
    [{ ...goodChecks, account_ok: false }, "wrong_account"],
    [{ ...goodChecks, permission_wall: true }, "permission_wall"],
  ] as const) {
    const { d, calls } = fakes({ ok: false, state: null, checks });
    const r = await handleJob(JOB, d);
    assert.deepEqual(r, { ok: false, code });
    assert.equal(calls.secrets.length, 0);
    assert.equal(calls.finish[0].ok, false);
    assert.equal(calls.finish[0].code, code);
    assert.equal(checkFailureCode(checks), code);
  }
});

test("Chrome cannot open, or the GitHub secret cannot be written: failed with a code", async () => {
  let f = fakes({}, { chromeFails: true });
  assert.deepEqual(await handleJob(JOB, f.d), { ok: false, code: "chrome_failed" });
  assert.equal(f.calls.secrets.length, 0);
  f = fakes({}, { secretFails: true });
  assert.deepEqual(await handleJob(JOB, f.d), { ok: false, code: "secret_update_failed" });
  assert.equal(f.calls.finish[0].checks.secret_updated, false);
});

test("loop: one job per poll; 401 stops the agent (revoked)", async () => {
  const { d, calls } = fakes();
  let n = 0;
  d.api.poll = async () => (++n === 2 ? { id: JOB } : null);
  await agentLoop({ ...d, sleep: async () => {}, rounds: 4 });
  assert.equal(calls.finish.length, 1);
  d.api.poll = async () => { throw Object.assign(new Error("HTTP 401"), { status: 401 }); };
  await assert.rejects(agentLoop({ ...d, sleep: async () => {}, rounds: 3 }), /no longer paired/);
});

test("http client: bearer token sent, never echoed in errors; pairing validates the URL", async () => {
  const token = "T".repeat(43);
  const seen: { auth: string | null; body: string }[] = [];
  const f = (async (_u: string, init: RequestInit) => {
    seen.push({ auth: new Headers(init.headers).get("authorization"), body: String(init.body) });
    return Response.json({ ok: false, code: "unauthorized" }, { status: 401 });
  }) as unknown as typeof fetch;
  const api = agentApi("https://abc.supabase.co/functions/v1/internal-testing-agent", token, f);
  const err = await api.poll().catch((e) => e);
  assert.equal(err.status, 401);
  assert.ok(!String(err.message).includes(token));
  assert.equal(seen[0].auth, `Bearer ${token}`);
  assert.ok(AGENT_URL_RE.test("https://abc.supabase.co/functions/v1/internal-testing-agent"));
  await assert.rejects(pairAgent("https://evil.example/functions/v1/internal-testing-agent", "ABCDE-FGHJK", "PC", f), /must be https/);
  const ok = (async () => Response.json({ ok: true, token: "a".repeat(43) })) as unknown as typeof fetch;
  assert.equal(await pairAgent("https://abc.supabase.co/functions/v1/internal-testing-agent", "ABCDE-FGHJK", "PC", ok), "a".repeat(43));
});
