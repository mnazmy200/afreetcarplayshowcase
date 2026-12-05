import { test } from "node:test";
import assert from "node:assert/strict";
import { sendDueEmails } from "../src/emails.ts";

function fake(replies: { sent: number; next: number | null }[]) {
  let t = 0;
  const waits: number[] = [];
  let calls = 0;
  return {
    waits,
    get calls() { return calls; },
    api: { sendEmails: async () => { const r = replies[Math.min(calls++, replies.length - 1)]; return { emails: { sent: r.sent, failed: 0 }, next_due_seconds: r.next }; } },
    sleep: async (ms: number) => { waits.push(ms); t += ms; },
    now: () => t,
    log: () => {},
  };
}

test("nothing waiting: one pass, no wait", async () => {
  const f = fake([{ sent: 0, next: null }]);
  assert.deepEqual(await sendDueEmails(f), { sent: 0, failed: 0, passes: 1, leftover: false });
  assert.deepEqual(f.waits, []);
});

test("an email due in 10 minutes: waits ~10 minutes, then sends it", async () => {
  const f = fake([{ sent: 0, next: 600 }, { sent: 1, next: null }]);
  assert.deepEqual(await sendDueEmails(f), { sent: 1, failed: 0, passes: 2, leftover: false });
  assert.deepEqual(f.waits, [605_000]);
});

test("staggered sign-ups: keeps waiting for each one while time remains", async () => {
  const f = fake([{ sent: 0, next: 300 }, { sent: 1, next: 120 }, { sent: 1, next: null }]);
  assert.deepEqual(await sendDueEmails(f), { sent: 2, failed: 0, passes: 3, leftover: false });
  assert.deepEqual(f.waits, [305_000, 125_000]);
});

test("due later than the time budget: stops and leaves it to the next run", async () => {
  const f = fake([{ sent: 0, next: 20 * 60 }]);
  assert.deepEqual(await sendDueEmails({ ...f, maxWaitMs: 15 * 60_000 }), { sent: 0, failed: 0, passes: 1, leftover: true });
  assert.deepEqual(f.waits, []);
});
