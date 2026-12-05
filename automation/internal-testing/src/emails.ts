// Held-back opt-in emails. Google Play needs a few minutes before a newly added tester can see the app, so
// the server sends the opt-in email only 10 minutes after the address was verified on the Play list.
// This loop (workflow "Internal Testing emails", started after each sync run) asks the server to send
// the emails that are due, waits until the next one is due, and repeats. Whatever is not due before
// `maxWaitMs` runs out is sent by the next run instead, so nothing is lost.

export interface EmailsApi {
  sendEmails(): Promise<{ emails: { sent: number; failed: number }; next_due_seconds: number | null }>;
}

export async function sendDueEmails(o: {
  api: EmailsApi;
  log: (event: string, fields?: Record<string, unknown>) => void;
  sleep?: (ms: number) => Promise<void>;
  now?: () => number;
  maxWaitMs?: number;
}): Promise<{ sent: number; failed: number; passes: number; leftover: boolean }> {
  const sleep = o.sleep ?? ((ms: number) => new Promise<void>((r) => setTimeout(r, ms)));
  const now = o.now ?? Date.now;
  const deadline = now() + (o.maxWaitMs ?? 15 * 60_000);
  let sent = 0, failed = 0, passes = 0;
  for (;;) {
    const r = await o.api.sendEmails();
    passes++;
    sent += r.emails.sent;
    failed += r.emails.failed;
    o.log("emails_pass", { sent: r.emails.sent, failed: r.emails.failed, next_due_seconds: r.next_due_seconds });
    if (r.next_due_seconds === null) return { sent, failed, passes, leftover: false };
    // a few seconds of margin so the server's clock agrees the email is due
    const waitMs = (Math.max(0, r.next_due_seconds) + 5) * 1000;
    if (now() + waitMs > deadline || passes >= 20) return { sent, failed, passes, leftover: true };
    await sleep(waitMs);
  }
}
