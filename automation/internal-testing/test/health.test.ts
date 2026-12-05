// Google session monitoring: page classification, the scheduled cycle (gate -> work -> read-only check),
// storage-state validation, and log/report hygiene. No browser, no network.
import { test } from "node:test";
import assert from "node:assert/strict";
import { checkPlayConsoleSession, classifyPage, type HealthResult, type HealthVerdict, isTemporaryError, runCycle, type SessionApi, sessionFingerprint } from "../src/health.ts";
import { httpApi } from "../src/api.ts";
import type { RunOutcome } from "../src/run.ts";

const TESTERS = "https://play.google.com/console/u/0/developers/123/app/456/tracks/internal-testing";
const page = (over: Partial<Parameters<typeof classifyPage>[0]> = {}) =>
  classifyPage({ url: TESTERS, bodyText: "Internal testing\nReleases\nTesters\nAfreet-Internal-Testers", captcha: false, testersTab: true, ...over });

test("classify: valid session on the Testers page", () => {
  assert.deepEqual(page(), { result: "VALID_SESSION", code: "ok" });
});

test("classify: the per-feature 'Request access' for releases is NOT a permission wall", () => {
  assert.equal(page({ bodyText: "Releases\nYou need permission to edit testing releases.\nRequest access\nTesters" }).result, "VALID_SESSION");
});

test("classify: Google login redirect, CAPTCHA and 'Verify it's you' are NEEDS_REAUTH", () => {
  assert.deepEqual(page({ url: "https://accounts.google.com/v3/signin/identifier?continue=x" }), { result: "NEEDS_REAUTH", code: "login_redirect" });
  assert.deepEqual(page({ captcha: true }), { result: "NEEDS_REAUTH", code: "captcha" });
  assert.deepEqual(page({ bodyText: "Verify it's you\nTo continue, Google needs to verify" }), { result: "NEEDS_REAUTH", code: "verification_required" });
});

test("classify: permission wall and unknown pages", () => {
  assert.deepEqual(page({ bodyText: "You don't have permission to view this page" }), { result: "PERMISSION_WALL", code: "permission_wall" });
  assert.deepEqual(page({ testersTab: false, bodyText: "Something new" }), { result: "UNKNOWN_STATUS", code: "testers_tab_missing" });
  assert.deepEqual(page({ url: "https://example.com/" }), { result: "UNKNOWN_STATUS", code: "unexpected_host" });
});

test("temporary network errors are recognised", () => {
  for (const m of ["page.goto: net::ERR_NAME_NOT_RESOLVED", "Timeout 60000ms exceeded", "read ECONNRESET"]) assert.ok(isTemporaryError(new Error(m)), m);
  assert.equal(isTemporaryError(new Error("locator not found")), false);
});

test("missing or invalid storage state is NEEDS_REAUTH without opening a browser", async () => {
  for (const s of ["", "not-base64-json", Buffer.from("{}").toString("base64"), Buffer.from('{"cookies":[]}').toString("base64")]) {
    assert.deepEqual(await checkPlayConsoleSession({ testersUrl: TESTERS, storageStateB64: s }), { result: "NEEDS_REAUTH", code: "invalid_storage_state" });
  }
});

test("fingerprint: stable, 32 hex, different per session, reveals nothing", () => {
  const a = Buffer.from('{"cookies":[{"name":"SID","value":"secret-a"}]}').toString("base64");
  const b = Buffer.from('{"cookies":[{"name":"SID","value":"secret-b"}]}').toString("base64");
  assert.match(sessionFingerprint(a), /^[0-9a-f]{32}$/);
  assert.equal(sessionFingerprint(a), sessionFingerprint(a + "\n"));
  assert.notEqual(sessionFingerprint(a), sessionFingerprint(b));
  assert.ok(!sessionFingerprint(a).includes("secret"));
});

// ------------------------------------------------------------------ the scheduled cycle

function fakes(opts: { skip?: boolean; gateFails?: boolean; work?: RunOutcome; verdict?: HealthVerdict } = {}) {
  const calls = { gate: 0, work: 0, check: 0, health: [] as { result: HealthResult; code: string; fp: string }[], logs: [] as string[] };
  const api: SessionApi = {
    sessionGate: async () => { calls.gate++; if (opts.gateFails) throw new Error("worker api session_gate failed: HTTP 503"); return { skip: !!opts.skip }; },
    health: async (result, code, fp) => { calls.health.push({ result, code, fp }); },
  };
  return {
    calls,
    o: {
      api, fingerprint: "a".repeat(32),
      runWork: async () => { calls.work++; return opts.work ?? { exitCode: 0 as const, status: "no_changes" }; },
      check: async () => { calls.check++; return opts.verdict ?? { result: "VALID_SESSION" as const, code: "ok" }; },
      log: (e: string, f?: Record<string, unknown>) => calls.logs.push(JSON.stringify({ e, ...f })),
    },
  };
}

test("cycle: nothing to change -> one read-only check, VALID reported, green", async () => {
  const { o, calls } = fakes();
  assert.deepEqual(await runCycle(o), { exitCode: 0, status: "session_valid" });
  assert.equal(calls.work, 1);
  assert.equal(calls.check, 1);
  assert.deepEqual(calls.health, [{ result: "VALID_SESSION", code: "ok", fp: "a".repeat(32) }]);
});

test("cycle: a run that used Play Console is not checked twice (the run already reported the session)", async () => {
  const { o, calls } = fakes({ work: { exitCode: 0, status: "finished" } });
  assert.equal((await runCycle(o)).status, "finished");
  assert.equal(calls.check, 0);
  assert.equal(calls.health.length, 0);
});

test("cycle: expired session -> NEEDS_REAUTH reported, red once (exit 2)", async () => {
  const { o, calls } = fakes({ verdict: { result: "NEEDS_REAUTH", code: "login_redirect" } });
  assert.deepEqual(await runCycle(o), { exitCode: 2, status: "needs_reauth" });
  assert.equal(calls.health[0].result, "NEEDS_REAUTH");
});

test("cycle: same refused session -> later scheduled runs skip Play Console entirely, green, queue untouched", async () => {
  const { o, calls } = fakes({ skip: true });
  assert.deepEqual(await runCycle(o), { exitCode: 0, status: "waiting_for_reauth" });
  assert.equal(calls.work, 0, "no begin/claim: pending requests stay pending");
  assert.equal(calls.check, 0);
  assert.equal(calls.health.length, 0);
});

test("cycle: temporary network error -> reported, run stays green (no alert)", async () => {
  const { o, calls } = fakes({ verdict: { result: "TEMPORARY_ERROR", code: "network" } });
  assert.deepEqual(await runCycle(o), { exitCode: 0, status: "temporary_error" });
  assert.equal(calls.health[0].result, "TEMPORARY_ERROR");
});

test("cycle: permission wall -> reported, red", async () => {
  const { o } = fakes({ verdict: { result: "PERMISSION_WALL", code: "permission_wall" } });
  assert.deepEqual(await runCycle(o), { exitCode: 2, status: "permission_wall" });
});

test("cycle: gate unavailable (server not updated yet) -> the normal run still happens, exactly as before", async () => {
  const { o, calls } = fakes({ gateFails: true });
  assert.deepEqual(await runCycle(o), { exitCode: 0, status: "no_changes" });
  assert.equal(calls.work, 1, "syncing never depends on the monitoring feature");
  assert.equal(calls.check, 0);
  const finished = fakes({ gateFails: true, work: { exitCode: 0, status: "finished" } });
  assert.equal((await runCycle(finished.o)).status, "finished");
});

test("cycle: health report failure does not hide the verdict (exit code still says needs_reauth)", async () => {
  const { o } = fakes({ verdict: { result: "NEEDS_REAUTH", code: "login_redirect" } });
  o.api.health = async () => { throw new Error("worker api health failed: HTTP 400 unknown_action"); };
  assert.deepEqual(await runCycle(o), { exitCode: 2, status: "needs_reauth" });
});

test("cycle: health mode checks only (no tester work)", async () => {
  const { o, calls } = fakes();
  await runCycle({ ...o, healthOnly: true });
  assert.equal(calls.work, 0);
  assert.equal(calls.check, 1);
});

test("http client: gate/health/abort carry only the fingerprint, never the session; token not in errors", async () => {
  const state = Buffer.from('{"cookies":[{"name":"SID","value":"very-secret"}]}').toString("base64");
  const fp = sessionFingerprint(state);
  const bodies: string[] = [];
  const ok = (async (_u: string, init: RequestInit) => { bodies.push(String(init.body)); return Response.json({ ok: true, skip: false }); }) as unknown as typeof fetch;
  const api = httpApi("https://x.supabase.co/functions/v1/internal-testing-worker", "w".repeat(48), ok, fp);
  await api.sessionGate(fp);
  await api.health("VALID_SESSION", "ok", fp);
  await api.abort("gh-1-1", "needs_reauth", "Google sign-in page shown");
  assert.ok(bodies.every((b) => !b.includes(state) && !b.includes("very-secret")));
  assert.equal(JSON.parse(bodies[2]).fingerprint, fp);
  const bad = (async () => Response.json({ ok: false, code: "unauthorized" }, { status: 401 })) as unknown as typeof fetch;
  const err = await httpApi("https://x.supabase.co/functions/v1/internal-testing-worker", "w".repeat(48), bad, fp).sessionGate(fp).catch((e) => e);
  assert.ok(!String(err.message).includes("w".repeat(48)));
});
