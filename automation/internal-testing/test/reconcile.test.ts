// Testers the server counts but who are not on the real list: reported once, then the work is picked again.
import { test } from "node:test";
import assert from "node:assert/strict";
import { missingManaged } from "../src/plan.ts";
import { type Api, type RunReport, runOnce, type TesterList, type Work } from "../src/run.ts";

const id = (n: number) => `00000000-0000-4000-8000-${String(n).padStart(12, "0")}`;
const add = { id: id(9), email: "new@gmail.com" };
const first: Work = {
  locked: true, capacity: 2, protected: [], managed: ["a@gmail.com", "b@gmail.com", "ghost@gmail.com", "new@gmail.com"],
  adds: [add], removals: [{ id: id(1), email: "ghost@gmail.com", reason: "rotation" }],
};
const second: Work = { ...first, managed: ["a@gmail.com", "b@gmail.com", "new@gmail.com"], removals: [{ id: id(2), email: "a@gmail.com", reason: "rotation" }] };

function setup(opts: { reads?: string[][]; skipped?: boolean; work?: Work } = {}) {
  const calls = { reconcile: [] as unknown[], finish: [] as RunReport[], removed: [] as string[], abort: 0 };
  const saved = new Set(["a@gmail.com", "b@gmail.com"]);
  const reads = [...(opts.reads ?? [])];
  const api: Api = {
    preview: async () => first, begin: async () => opts.work ?? first, heartbeat: async () => {},
    reconcile: async (_r, missing, size) => { calls.reconcile.push([missing, size]); return opts.skipped ? { locked: true, skipped: true } : { ...second, reconciled: 1 }; },
    checkpoint: async (_r, x) => { calls.removed.push(...(x.removed ?? [])); },
    finish: async (_r, x) => { calls.finish.push(x); return { invited: 0, emails: { sent: 0, failed: 0 } }; },
    abort: async () => { calls.abort++; },
  };
  const list: TesterList = {
    read: async () => reads.shift() ?? [...saved].sort(),
    apply: async (a, r) => { for (const x of r) saved.delete(x); for (const x of a) saved.add(x); assert.ok(saved.size <= 2); },
    close: async () => {},
  };
  return { api, calls, saved, open: async () => list };
}

test("a missing tester is reported and the newcomer gets in on the same run", async () => {
  const s = setup();
  const out = await runOnce({ runId: "r", api: s.api, openList: s.open, log: () => {} });
  assert.equal(out.exitCode, 0);
  assert.deepEqual(s.calls.reconcile, [[["ghost@gmail.com"], 2]]);
  assert.deepEqual([s.calls.removed, s.calls.finish[0].added, s.calls.finish[0].unmanaged_count], [[id(2)], [id(9)], 0]);
  assert.deepEqual([...s.saved].sort(), ["b@gmail.com", "new@gmail.com"]);
});

test("the two reads differ (half-loaded page): nothing is reported missing", async () => {
  const s = setup({ reads: [["a@gmail.com"]] });
  await runOnce({ runId: "r", api: s.api, openList: s.open, log: () => {} });
  assert.deepEqual([s.calls.reconcile, s.calls.abort], [[], 0]);
});

test("server refuses: the run goes on with its first picks and removes no real tester", async () => {
  const s = setup({ skipped: true });
  await runOnce({ runId: "r", api: s.api, openList: s.open, log: () => {} });
  assert.deepEqual(s.calls.finish[0].deferred, [id(9)]);
  assert.deepEqual([...s.saved].sort(), ["a@gmail.com", "b@gmail.com"]);
});

test("nobody missing, or a dry run: the server is not asked; logs carry no address", async () => {
  const s = setup({ work: second });
  await runOnce({ runId: "r", api: s.api, openList: s.open, log: () => {} });
  const d = setup(), logs: string[] = [];
  await runOnce({ runId: "r", api: d.api, openList: d.open, dryRun: true, log: (e, f) => logs.push(JSON.stringify([e, f])) });
  assert.deepEqual([s.calls.reconcile, d.calls.reconcile], [[], []]);
  assert.ok(!logs.join().includes("@"));
});

test("missingManaged ignores adds and expiry/manual removals, and normalizes", () => {
  assert.deepEqual(missingManaged(["A@gmail.com"], ["a@gmail.com", "x@gmail.com", "y@gmail.com", "new@gmail.com", "rot@gmail.com"], [add],
    [{ id: id(1), email: "x@gmail.com", reason: "expired" }, { id: id(2), email: "rot@gmail.com", reason: "rotation" }]), ["rot@gmail.com", "y@gmail.com"]);
});
