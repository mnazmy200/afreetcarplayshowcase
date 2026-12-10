// Tester-list merging, de-duplication, preservation, capacity and verification.
import { test } from "node:test";
import assert from "node:assert/strict";
import { extractEmails, planList, redact, unmanagedCount, verifyList } from "../src/plan.ts";

const it = (n: number, email: string) => ({ id: `00000000-0000-4000-8000-${String(n).padStart(12, "0")}`, email });

test("merge keeps every existing tester, adds new ones, deduplicates case/whitespace", () => {
  const p = planList({
    current: ["Owner@Gmail.com", "friend@gmail.com", "manual@company.com"],
    adds: [it(1, "new@gmail.com"), it(2, " NEW@gmail.com "), it(3, "friend@gmail.com")],
    removals: [], protected: [], capacity: 100,
  });
  assert.deepEqual(p.target, ["friend@gmail.com", "manual@company.com", "new@gmail.com", "owner@gmail.com"]);
  assert.deepEqual(p.toAdd, ["new@gmail.com"], "typed once, already-present addresses not re-added");
  assert.deepEqual(p.toRemove, []);
  assert.deepEqual(p.preserved, ["friend@gmail.com", "manual@company.com", "owner@gmail.com"]);
  assert.equal(p.addItems.length, 3, "all three requests are verified against the saved list");
});

test("removal only touches claimed expired testers; protected and unmanaged entries always stay", () => {
  const p = planList({
    current: ["vip@gmail.com", "old@gmail.com", "manual@company.com", "keep@gmail.com"],
    adds: [], removals: [it(1, "old@gmail.com"), it(2, "vip@gmail.com"), it(3, "not-on-list@gmail.com")],
    protected: ["VIP@gmail.com"], capacity: 100,
  });
  assert.deepEqual(p.toRemove, ["old@gmail.com"]);
  assert.deepEqual(p.keptProtected.map((x) => x.email), ["vip@gmail.com"]);
  assert.deepEqual(p.target, ["keep@gmail.com", "manual@company.com", "vip@gmail.com"]);
});

test("capacity: never more than 100 entries, extra adds are deferred (not failed)", () => {
  const current = Array.from({ length: 98 }, (_, i) => `t${i}@gmail.com`);
  const p = planList({ current, adds: [it(1, "a@gmail.com"), it(2, "b@gmail.com"), it(3, "c@gmail.com")], removals: [], protected: [], capacity: 500 });
  assert.equal(p.target.length, 100);
  assert.deepEqual(p.toAdd, ["a@gmail.com", "b@gmail.com"]);
  assert.deepEqual(p.deferred.map((d) => d.email), ["c@gmail.com"]);
});

test("capacity: a removal frees a slot in the same run; configured capacity below 100 is respected", () => {
  const p = planList({
    current: ["x@gmail.com", "y@gmail.com"], adds: [it(1, "z@gmail.com"), it(2, "w@gmail.com")],
    removals: [it(3, "x@gmail.com")], protected: [], capacity: 2,
  });
  assert.deepEqual(p.target, ["y@gmail.com", "z@gmail.com"]);
  assert.deepEqual(p.deferred.map((d) => d.email), ["w@gmail.com"]);
});

test("a list already over capacity accepts no adds and removes nothing extra", () => {
  const current = Array.from({ length: 100 }, (_, i) => `t${i}@gmail.com`);
  const p = planList({ current, adds: [it(1, "late@gmail.com")], removals: [], protected: [], capacity: 100 });
  assert.equal(p.toAdd.length, 0);
  assert.equal(p.target.length, 100);
});

test("an address being removed is never re-added in the same save", () => {
  const p = planList({ current: ["dual@gmail.com"], adds: [it(1, "dual@gmail.com")], removals: [it(2, "dual@gmail.com")], protected: [], capacity: 100 });
  assert.deepEqual(p.toRemove, ["dual@gmail.com"]);
  assert.deepEqual(p.deferred.map((d) => d.id), [it(1, "").id]);
});

test("verification: success only for what the SAVED list shows", () => {
  const p = planList({
    current: ["keep@gmail.com", "old@gmail.com"], adds: [it(1, "in@gmail.com"), it(2, "lost@gmail.com")],
    removals: [it(3, "old@gmail.com")], protected: [], capacity: 100,
  });
  const v = verifyList(["keep@gmail.com", "in@gmail.com", "old@gmail.com"], p);
  assert.deepEqual(v.added, [it(1, "").id]);
  assert.deepEqual(v.addFailed, [{ id: it(2, "").id, code: "not_verified" }]);
  assert.deepEqual(v.removed, []);
  assert.deepEqual(v.removeFailed, [{ id: it(3, "").id, code: "still_present" }]);
  assert.deepEqual(v.lostPreserved, []);
});

test("verification detects an existing tester that vanished, and unexpected extra entries", () => {
  const p = planList({ current: ["a@gmail.com", "b@gmail.com"], adds: [it(1, "c@gmail.com")], removals: [], protected: [], capacity: 100 });
  const v = verifyList(["a@gmail.com", "c@gmail.com", "someone@else.com"], p);
  assert.deepEqual(v.lostPreserved, ["b@gmail.com"]);
  assert.deepEqual(v.unexpected, ["someone@else.com"]);
});

test("extractEmails reads addresses out of editor text; redact hides them", () => {
  const text = "Edit email list\nAfreet internal\nA@Gmail.com  remove\nb.c+x@sub.example.co.uk\nSave changes\nA@gmail.com";
  assert.deepEqual(extractEmails(text), ["a@gmail.com", "b.c+x@sub.example.co.uk"]);
  assert.equal(redact("failed for a@gmail.com and b@x.io"), "failed for <email> and <email>");
});

test("unmanaged count = saved entries this system does not manage", () => {
  assert.equal(unmanagedCount(["a@gmail.com", "B@gmail.com", "c@gmail.com"], ["b@gmail.com"]), 2);
});

test("limit: a list may grow past 100 only when the server says so (Closed Testing email list)", () => {
  const current = Array.from({ length: 100 }, (_, i) => `t${i}@example.com`);
  const adds = [{ id: "n1", email: "new@example.com" }];
  const internal = planList({ current, adds, removals: [], protected: [], capacity: 2000 });
  assert.deepEqual(internal.toAdd, []);                         // default limit stays Google's Internal Testing 100
  assert.equal(internal.deferred.length, 1);
  const closed = planList({ current, adds, removals: [], protected: [], capacity: 2000, limit: 2000 });
  assert.deepEqual(closed.toAdd, ["new@example.com"]);
});
