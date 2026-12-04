// Rolling 100 testers, worker side: room is made (removal saved AND verified) before anyone is added,
// only the rotation picks the REAL list needs are removed, and the list never exceeds the capacity.
import { test } from "node:test";
import assert from "node:assert/strict";
import { chooseRotations, GOOGLE_LIMIT } from "../src/plan.ts";
import { AutomationError, type Api, type RemovalReport, type RunReport, runOnce, type TesterList, type Work } from "../src/run.ts";

const id = (n: number) => `00000000-0000-4000-8000-${String(n).padStart(12, "0")}`;
const log = () => {};

function fakeApi(work: Work) {
  const calls = { checkpoint: [] as RemovalReport[], finish: [] as RunReport[], abort: [] as string[], order: [] as string[] };
  const api: Api = {
    preview: async () => work,
    begin: async () => work,
    heartbeat: async () => {},
    checkpoint: async (_r, result) => { calls.order.push("checkpoint"); calls.checkpoint.push(result); },
    finish: async (_r, result) => { calls.order.push("finish"); calls.finish.push(result); return { invited: 0, emails: { sent: 0, failed: 0 } }; },
    abort: async (_r, code) => { calls.order.push("abort"); calls.abort.push(code); },
  };
  return { api, calls };
}

/**
 * Play list that enforces Google's rule: a save that would leave more than `cap` entries fails the test.
 *   ignore_removals   removals are silently not saved (Play Console glitch)
 *   drop_adds         additions are silently not saved
 *   fail_on_add       the save that contains additions throws (UI changed mid-run)
 */
function fakeList(initial: string[], cap: number, mode: "ok" | "ignore_removals" | "drop_adds" | "fail_on_add" = "ok") {
  const state = { saved: new Set(initial), applies: [] as { add: string[]; remove: string[] }[], maxSize: initial.length };
  const list: TesterList = {
    async read() { return [...state.saved].sort(); },
    async apply(add, remove) {
      state.applies.push({ add: [...add], remove: [...remove] });
      if (mode === "fail_on_add" && add.length) throw new AutomationError("ui_changed", "save button not found");
      if (mode !== "ignore_removals") for (const r of remove) state.saved.delete(r);
      if (mode !== "drop_adds") for (const a of add) state.saved.add(a);
      state.maxSize = Math.max(state.maxSize, state.saved.size);
      assert.ok(state.saved.size <= cap, `list grew to ${state.saved.size}, above ${cap}`);
    },
    async close() {},
  };
  return { state, open: async () => list };
}

test("full list: the oldest tester is removed and verified BEFORE the new tester is added", async () => {
  const { api, calls } = fakeApi({
    locked: true, capacity: 3, protected: [], managed: ["old@gmail.com", "mid@gmail.com", "young@gmail.com"],
    adds: [{ id: id(9), email: "new@gmail.com" }],
    removals: [{ id: id(1), email: "old@gmail.com", reason: "rotation" }],
  });
  const pl = fakeList(["old@gmail.com", "mid@gmail.com", "young@gmail.com"], 3);
  const out = await runOnce({ runId: "r", api, openList: pl.open, log });
  assert.equal(out.exitCode, 0);
  assert.deepEqual(pl.state.applies, [{ add: [], remove: ["old@gmail.com"] }, { add: ["new@gmail.com"], remove: [] }], "two separate saves, removal first");
  assert.deepEqual(calls.order, ["checkpoint", "finish"]);
  assert.deepEqual(calls.checkpoint[0], { removed: [id(1)], remove_failed: [], rotation_released: [] });
  assert.deepEqual(calls.finish[0].added, [id(9)]);
  assert.deepEqual([...pl.state.saved].sort(), ["mid@gmail.com", "new@gmail.com", "young@gmail.com"]);
});

test("removal not saved: the new tester is NOT added and stays queued (deferred)", async () => {
  const { api, calls } = fakeApi({
    locked: true, capacity: 2, protected: [], managed: ["a@gmail.com", "b@gmail.com"],
    adds: [{ id: id(9), email: "new@gmail.com" }], removals: [{ id: id(1), email: "a@gmail.com", reason: "rotation" }],
  });
  const pl = fakeList(["a@gmail.com", "b@gmail.com"], 2, "ignore_removals");
  const out = await runOnce({ runId: "r", api, openList: pl.open, log });
  assert.ok(pl.state.applies.every((a) => a.add.length === 0), "no save ever contained an addition");
  assert.deepEqual(calls.checkpoint[0].remove_failed, [{ id: id(1), code: "still_present" }]);
  assert.deepEqual(calls.finish[0].added, []);
  assert.deepEqual(calls.finish[0].deferred, [id(9)]);
  assert.equal(out.exitCode, 1, "visible as a failed run");
});

test("add fails after a verified removal: exactly one removal, the new tester is reported add_failed", async () => {
  const { api, calls } = fakeApi({
    locked: true, capacity: 2, protected: [], managed: ["a@gmail.com", "b@gmail.com"],
    adds: [{ id: id(9), email: "new@gmail.com" }], removals: [{ id: id(1), email: "a@gmail.com", reason: "rotation" }],
  });
  const pl = fakeList(["a@gmail.com", "b@gmail.com"], 2, "drop_adds");
  await runOnce({ runId: "r", api, openList: pl.open, log });
  assert.equal(pl.state.applies.flatMap((a) => a.remove).length, 1, "only the one tester was removed");
  assert.deepEqual(calls.checkpoint[0].removed, [id(1)]);
  assert.deepEqual(calls.finish[0].add_failed, [{ id: id(9), code: "not_verified" }]);
});

test("the add phase crashes: the removal is already recorded (checkpoint) before the run aborts", async () => {
  const { api, calls } = fakeApi({
    locked: true, capacity: 2, protected: [], managed: ["a@gmail.com", "b@gmail.com"],
    adds: [{ id: id(9), email: "new@gmail.com" }], removals: [{ id: id(1), email: "a@gmail.com", reason: "rotation" }],
  });
  const pl = fakeList(["a@gmail.com", "b@gmail.com"], 2, "fail_on_add");
  const out = await runOnce({ runId: "r", api, openList: pl.open, log });
  assert.deepEqual(calls.order, ["checkpoint", "abort"]);
  assert.deepEqual(calls.checkpoint[0].removed, [id(1)]);
  assert.equal(out.status, "ui_changed");
});

test("never above 100: 99 managed + the system account, 25 new testers -> 25 oldest out, 25 in, size stays 100", async () => {
  const current = Array.from({ length: 99 }, (_, i) => `t${String(i).padStart(2, "0")}@gmail.com`);
  const system = "system.account@gmail.com";
  const adds = Array.from({ length: 25 }, (_, i) => ({ id: id(1000 + i), email: `n${i}@gmail.com` }));
  const removals = current.slice(0, 25).map((e, i) => ({ id: id(i + 1), email: e, reason: "rotation" as const }));
  const { api, calls } = fakeApi({ locked: true, capacity: 100, protected: [system], managed: current, adds, removals });
  const pl = fakeList([...current, system], GOOGLE_LIMIT);
  await runOnce({ runId: "r", api, openList: pl.open, log });
  assert.equal(pl.state.maxSize, 100);
  assert.equal(pl.state.saved.size, 100);
  assert.ok(pl.state.saved.has(system), "the system account is never removed");
  assert.equal(calls.finish[0].added?.length, 25);
});

test("more new testers than picks: only what fits is added, the rest is deferred (never above capacity)", async () => {
  const { api, calls } = fakeApi({
    locked: true, capacity: 3, protected: [], managed: ["a@gmail.com", "b@gmail.com", "c@gmail.com"],
    adds: [{ id: id(7), email: "n1@gmail.com" }, { id: id(8), email: "n2@gmail.com" }],
    removals: [{ id: id(1), email: "a@gmail.com", reason: "rotation" }],
  });
  const pl = fakeList(["a@gmail.com", "b@gmail.com", "c@gmail.com"], 3);
  await runOnce({ runId: "r", api, openList: pl.open, log });
  assert.deepEqual(calls.finish[0].added, [id(7)]);
  assert.deepEqual(calls.finish[0].deferred, [id(8)]);
  assert.equal(pl.state.maxSize, 3);
});

test("the real list has room (someone removed a tester by hand): the rotation pick is released untouched", async () => {
  const { api, calls } = fakeApi({
    locked: true, capacity: 3, protected: [], managed: ["a@gmail.com", "b@gmail.com"],
    adds: [{ id: id(9), email: "new@gmail.com" }], removals: [{ id: id(1), email: "a@gmail.com", reason: "rotation" }],
  });
  const pl = fakeList(["a@gmail.com", "b@gmail.com"], 3);
  await runOnce({ runId: "r", api, openList: pl.open, log });
  assert.ok(pl.state.saved.has("a@gmail.com"), "the oldest tester keeps their place");
  assert.deepEqual(calls.checkpoint[0], { removed: [], remove_failed: [], rotation_released: [id(1)] });
  assert.deepEqual(calls.finish[0].added, [id(9)]);
});

test("protected / system addresses are never removed, even if the server asked", async () => {
  const r = chooseRotations({
    current: ["vip@gmail.com", "system@gmail.com", "b@gmail.com"], capacity: 3, protected: ["vip@gmail.com", "system@gmail.com"],
    adds: [{ id: id(9), email: "new@gmail.com" }],
    removals: [{ id: id(1), email: "vip@gmail.com", reason: "rotation" }, { id: id(2), email: "system@gmail.com", reason: "rotation" }],
  });
  assert.deepEqual(r.remove, []);
  assert.deepEqual(r.released.map((x) => x.id).sort(), [id(1), id(2)]);
});

test("expiry frees the slot: no rotation pick is removed when an expiring tester makes room", () => {
  const r = chooseRotations({
    current: ["exp@gmail.com", "b@gmail.com", "c@gmail.com"], capacity: 3, protected: [],
    adds: [{ id: id(9), email: "new@gmail.com" }],
    removals: [{ id: id(1), email: "exp@gmail.com", reason: "expired" }, { id: id(2), email: "b@gmail.com", reason: "rotation" }],
  });
  assert.deepEqual(r.remove.map((x) => x.id), [id(1)]);
  assert.deepEqual(r.released.map((x) => x.id), [id(2)]);
});

test("all occupants protected: nothing is removed and the new tester is deferred (stays queued)", async () => {
  const { api, calls } = fakeApi({
    locked: true, capacity: 2, protected: ["v1@gmail.com", "v2@gmail.com"], managed: ["v1@gmail.com", "v2@gmail.com"],
    adds: [{ id: id(9), email: "new@gmail.com" }], removals: [],
  });
  const pl = fakeList(["v1@gmail.com", "v2@gmail.com"], 2);
  await runOnce({ runId: "r", api, openList: pl.open, log });
  assert.equal(pl.state.applies.length, 0);
  assert.deepEqual(calls.finish[0].deferred, [id(9)]);
  assert.deepEqual(calls.checkpoint, [], "nothing to record");
});

test("dry run with a rotation: reads and plans only; no save, no checkpoint, no report", async () => {
  const { api, calls } = fakeApi({
    locked: true, capacity: 2, protected: [], managed: ["a@gmail.com", "b@gmail.com"],
    adds: [{ id: id(9), email: "new@gmail.com" }], removals: [{ id: id(1), email: "a@gmail.com", reason: "rotation" }],
  });
  const pl = fakeList(["a@gmail.com", "b@gmail.com"], 2);
  const out = await runOnce({ runId: "r", api, openList: pl.open, log, dryRun: true });
  assert.equal(out.status, "dry_run");
  assert.deepEqual(out.counts, { list_size: 2, to_add: 1, to_remove: 1 });
  assert.equal(pl.state.applies.length, 0);
  assert.deepEqual(calls.order, []);
});
