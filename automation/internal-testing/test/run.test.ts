// Worker run flow with a fake server API and a fake Play Console list: verification, preservation,
// concurrency (lock), retry handling, MFA/CAPTCHA stop, UI changes, dry run, log hygiene.
import { test } from "node:test";
import assert from "node:assert/strict";
import { AutomationError, type Api, type RemovalReport, type RunReport, runOnce, type TesterList, type Work } from "../src/run.ts";

const id = (n: number) => `00000000-0000-4000-8000-${String(n).padStart(12, "0")}`;

type Calls = { finish: RunReport[]; checkpoint: RemovalReport[]; abort: { code: string; message: string }[]; begin: number; preview: number; heartbeat: number; order: string[] };

function fakeApi(work: Work): { api: Api; calls: Calls } {
  const calls: Calls = { finish: [], checkpoint: [], abort: [], begin: 0, preview: 0, heartbeat: 0, order: [] };
  return {
    calls,
    api: {
      preview: async () => { calls.preview++; return work; },
      begin: async () => { calls.begin++; return work; },
      heartbeat: async () => { calls.heartbeat++; },
      checkpoint: async (_r, result) => { calls.order.push("checkpoint"); calls.checkpoint.push(result); },
      finish: async (_r, result) => { calls.order.push("finish"); calls.finish.push(result); return { invited: result.added?.length ?? 0, emails: { sent: result.added?.length ?? 0, failed: 0 } }; },
      abort: async (_r, code, message) => { calls.abort.push({ code, message }); },
    },
  };
}

/** In-memory Play list. `mode` simulates Play Console behaviour. */
function fakeList(initial: string[], mode: "ok" | "drops_adds" | "drops_existing_once" | "drops_existing" | "auth_wall" | "ui_changed" | "flaky_save" = "ok") {
  const state = { saved: new Set(initial), applies: 0, opened: 0, closed: 0, reads: 0 };
  const list: TesterList = {
    async read() { state.reads++; return [...state.saved].sort(); },
    async apply(add, remove) {
      state.applies++;
      if (mode === "ui_changed") throw new AutomationError("ui_changed", "save button not found");
      if (mode === "flaky_save" && state.applies === 1) throw new Error("Timeout 30000ms exceeded waiting for a@gmail.com");
      for (const r of remove) state.saved.delete(r);
      if (mode !== "drops_adds") for (const a of add) state.saved.add(a);
      if ((mode === "drops_existing_once" && state.applies === 1) || mode === "drops_existing") state.saved.delete(initial[0]);
    },
    async close() { state.closed++; },
  };
  return {
    state,
    open: async () => {
      state.opened++;
      if (mode === "auth_wall") throw new AutomationError("needs_reauth", "Google asked to verify the sign-in");
      return list;
    },
  };
}

const logs: string[] = [];
const log = (event: string, fields: Record<string, unknown> = {}) => logs.push(JSON.stringify({ event, ...fields }));

test("happy path: existing testers preserved, new tester verified, expired tester removed", async () => {
  const { api, calls } = fakeApi({
    locked: true, adds: [{ id: id(1), email: "new@gmail.com" }], removals: [{ id: id(2), email: "old@gmail.com" }],
    protected: ["vip@gmail.com"], managed: ["old@gmail.com", "new@gmail.com", "vip@gmail.com"], capacity: 100,
  });
  const pl = fakeList(["vip@gmail.com", "old@gmail.com", "manual@company.com"]);
  const out = await runOnce({ runId: "r", api, openList: pl.open, log });
  assert.equal(out.exitCode, 0);
  assert.deepEqual([...pl.state.saved].sort(), ["manual@company.com", "new@gmail.com", "vip@gmail.com"]);
  // removals are verified and recorded first (checkpoint), additions afterwards (finish)
  assert.deepEqual(calls.checkpoint[0], { removed: [id(2)], remove_failed: [], rotation_released: [] });
  assert.deepEqual(calls.finish[0], { added: [id(1)], add_failed: [], deferred: [], list_size: 3, unmanaged_count: 1 });
  assert.deepEqual(calls.order, ["checkpoint", "finish"]);
  assert.equal(pl.state.closed, 1, "browser always closed");
});

test("never reports success when the saved list does not contain the address", async () => {
  const { api, calls } = fakeApi({ locked: true, adds: [{ id: id(1), email: "ghost@gmail.com" }], removals: [], protected: [], managed: [], capacity: 100 });
  const pl = fakeList(["a@gmail.com"], "drops_adds");
  const out = await runOnce({ runId: "r", api, openList: pl.open, log });
  assert.deepEqual(calls.finish[0].added, []);
  assert.deepEqual(calls.finish[0].add_failed, [{ id: id(1), code: "not_verified" }]);
  assert.equal(out.exitCode, 1, "the workflow run is marked failed so it is visible");
});

test("an existing tester lost during save is restored before anything is reported", async () => {
  const { api, calls } = fakeApi({ locked: true, adds: [{ id: id(1), email: "n@gmail.com" }], removals: [], protected: [], managed: [], capacity: 100 });
  const pl = fakeList(["precious@gmail.com", "b@gmail.com"], "drops_existing_once");
  const out = await runOnce({ runId: "r", api, openList: pl.open, log });
  assert.equal(out.exitCode, 0);
  assert.ok(pl.state.saved.has("precious@gmail.com"));
  assert.deepEqual(calls.finish[0].added, [id(1)]);
});

test("if an existing tester cannot be restored the run stops for a person (list_integrity)", async () => {
  const { api, calls } = fakeApi({ locked: true, adds: [{ id: id(1), email: "n@gmail.com" }], removals: [], protected: [], managed: [], capacity: 100 });
  const pl = fakeList(["precious@gmail.com"], "drops_existing");
  const out = await runOnce({ runId: "r", api, openList: pl.open, log });
  assert.equal(out.exitCode, 2);
  assert.equal(calls.finish.length, 0, "nothing reported as invited");
  assert.equal(calls.abort[0].code, "list_integrity");
});

test("MFA / CAPTCHA / sign-in wall: stops immediately, reports needs_reauth, changes nothing", async () => {
  const { api, calls } = fakeApi({ locked: true, adds: [{ id: id(1), email: "x@gmail.com" }], removals: [], protected: [], managed: [], capacity: 100 });
  const pl = fakeList([], "auth_wall");
  const out = await runOnce({ runId: "r", api, openList: pl.open, log });
  assert.equal(out.exitCode, 2);
  assert.equal(out.status, "needs_reauth");
  assert.deepEqual(calls.abort.map((a) => a.code), ["needs_reauth"]);
  assert.equal(calls.finish.length, 0);
  assert.equal(pl.state.applies, 0);
});

test("Play Console UI change: stops with ui_changed; the server requeues the work", async () => {
  const { api, calls } = fakeApi({ locked: true, adds: [{ id: id(1), email: "x@gmail.com" }], removals: [], protected: [], managed: [], capacity: 100 });
  const out = await runOnce({ runId: "r", api, openList: fakeList([], "ui_changed").open, log });
  assert.equal(out.exitCode, 2);
  assert.equal(calls.abort[0].code, "ui_changed");
  assert.equal(calls.finish.length, 0);
});

test("unexpected error mid-save: aborted as 'error' (retried next run), error text never contains emails", async () => {
  logs.length = 0;
  const { api, calls } = fakeApi({ locked: true, adds: [{ id: id(1), email: "a@gmail.com" }], removals: [], protected: [], managed: [], capacity: 100 });
  const out = await runOnce({ runId: "r", api, openList: fakeList([], "flaky_save").open, log });
  assert.equal(out.exitCode, 1);
  assert.equal(calls.abort[0].code, "error");
  assert.ok(!calls.abort[0].message.includes("@"), "abort message redacted");
  assert.ok(!logs.join().includes("a@gmail.com"), "logs redacted");
});

test("concurrency: when another run holds the lock, the browser is never opened", async () => {
  const { api, calls } = fakeApi({ locked: false });
  const pl = fakeList(["a@gmail.com"]);
  const out = await runOnce({ runId: "r2", api, openList: pl.open, log });
  assert.equal(out.status, "locked_by_other_run");
  assert.equal(out.exitCode, 0);
  assert.equal(pl.state.opened, 0);
  assert.equal(calls.finish.length + calls.abort.length, 0);
});

test("no work: browser not opened, server still gets a finish (sends pending emails, releases lock)", async () => {
  const { api, calls } = fakeApi({ locked: true, adds: [], removals: [], protected: [], managed: [], capacity: 100 });
  const pl = fakeList([]);
  const out = await runOnce({ runId: "r", api, openList: pl.open, log });
  assert.equal(out.status, "no_changes");
  assert.equal(pl.state.opened, 0);
  assert.deepEqual(calls.finish, [{}]);
});

test("already on the list (e.g. a crashed run saved it): verified without typing it again", async () => {
  const { api, calls } = fakeApi({ locked: true, adds: [{ id: id(1), email: "done@gmail.com" }], removals: [], protected: [], managed: [], capacity: 100 });
  const pl = fakeList(["done@gmail.com"]);
  await runOnce({ runId: "r", api, openList: pl.open, log });
  assert.equal(pl.state.applies, 0);
  assert.deepEqual(calls.finish[0].added, [id(1)]);
});

test("capacity overflow: extra sign-ups are deferred back to the queue, list stays at 100", async () => {
  const current = Array.from({ length: 99 }, (_, i) => `t${i}@gmail.com`);
  const { api, calls } = fakeApi({ locked: true, adds: [{ id: id(1), email: "a@gmail.com" }, { id: id(2), email: "b@gmail.com" }], removals: [], protected: [], managed: [], capacity: 100 });
  const pl = fakeList(current);
  await runOnce({ runId: "r", api, openList: pl.open, log });
  assert.equal(pl.state.saved.size, 100);
  assert.deepEqual(calls.finish[0].added, [id(1)]);
  assert.deepEqual(calls.finish[0].deferred, [id(2)]);
});

test("dry run: read-only preview, reads the list, ZERO Play Console writes and ZERO server reports", async () => {
  const { api, calls } = fakeApi({ locked: true, adds: [{ id: id(1), email: "x@gmail.com" }], removals: [{ id: id(2), email: "a@gmail.com" }], protected: [], managed: [], capacity: 100 });
  const pl = fakeList(["a@gmail.com", "b@gmail.com"]);
  const out = await runOnce({ runId: "r", api, openList: pl.open, log, dryRun: true, heartbeatMs: 1 });
  await new Promise((r) => setTimeout(r, 20));
  assert.equal(out.status, "dry_run");
  assert.deepEqual(out.counts, { list_size: 2, to_add: 1, to_remove: 1 });
  assert.equal(pl.state.applies, 0, "no Play Console write");
  assert.deepEqual([...pl.state.saved].sort(), ["a@gmail.com", "b@gmail.com"]);
  assert.equal(calls.preview, 1);
  assert.equal(calls.begin, 0, "no lock, no claim");
  assert.equal(calls.finish.length + calls.abort.length + calls.heartbeat, 0, "nothing reported, so no email can be sent");
});

test("dry run with no queued work still opens and reads the list", async () => {
  const { api, calls } = fakeApi({ locked: true, adds: [], removals: [], protected: [], managed: [], capacity: 100 });
  const pl = fakeList(["a@gmail.com"]);
  const out = await runOnce({ runId: "r", api, openList: pl.open, log, dryRun: true });
  assert.equal(pl.state.opened, 1);
  assert.equal(out.counts!.list_size, 1);
  assert.equal(calls.finish.length, 0);
});

test("dry run that hits a sign-in wall reports nothing to the server", async () => {
  const { api, calls } = fakeApi({ locked: true, adds: [], removals: [], protected: [], managed: [], capacity: 100 });
  const out = await runOnce({ runId: "r", api, openList: fakeList([], "auth_wall").open, log, dryRun: true });
  assert.equal(out.status, "needs_reauth");
  assert.equal(out.exitCode, 2);
  assert.equal(calls.abort.length + calls.finish.length, 0);
});

test("retry across runs: a failed run followed by a good run invites exactly once", async () => {
  const pl = fakeList(["keep@gmail.com"], "ok");
  const work: Work = { locked: true, adds: [{ id: id(1), email: "retry@gmail.com" }], removals: [], protected: [], managed: [], capacity: 100 };
  const a = fakeApi(work);
  await runOnce({ runId: "r1", api: a.api, openList: fakeList(["keep@gmail.com"], "ui_changed").open, log });
  assert.equal(a.calls.abort.length, 1);
  const b = fakeApi(work);
  await runOnce({ runId: "r2", api: b.api, openList: pl.open, log });
  assert.deepEqual(b.calls.finish[0].added, [id(1)]);
  assert.deepEqual([...pl.state.saved].sort(), ["keep@gmail.com", "retry@gmail.com"]);
});
