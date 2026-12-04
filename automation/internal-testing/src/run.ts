// One worker run: lock -> read list -> merge -> save -> re-read -> verify -> report. Everything external is
// injected (server API, browser), so the whole flow is unit-tested without Google or Supabase.
import { type Item, planList, redact, unmanagedCount, verifyList } from "./plan.ts";

/** A stop that needs a person (sign-in, MFA, CAPTCHA) or a code fix (Play Console UI changed). */
export class AutomationError extends Error {
  code: "needs_reauth" | "ui_changed" | "list_integrity" | "error";
  constructor(code: AutomationError["code"], message: string) {
    super(redact(message));
    this.code = code;
    this.name = "AutomationError";
  }
}

export type Work = { locked: boolean; adds?: Item[]; removals?: Item[]; protected?: string[]; managed?: string[]; capacity?: number };
export type RunReport = {
  list_size?: number; unmanaged_count?: number;
  added?: string[]; deferred?: string[]; removed?: string[];
  add_failed?: { id: string; code: string }[]; remove_failed?: { id: string; code: string }[];
};

export interface Api {
  /** READ-ONLY view of the next run (dry runs): no lock, no writes, no email. */
  preview(runId: string): Promise<Work>;
  begin(runId: string): Promise<Work>;
  heartbeat(runId: string): Promise<void>;
  finish(runId: string, result: RunReport): Promise<{ invited: number; emails: { sent: number; failed: number } }>;
  abort(runId: string, code: string, message: string): Promise<void>;
}

export interface TesterList {
  /** The addresses in the SAVED list (reloads the page first when fresh = true). */
  read(opts?: { fresh?: boolean }): Promise<string[]>;
  /** Adds and removes the given addresses, leaving every other entry untouched, and saves. */
  apply(add: string[], remove: string[]): Promise<void>;
  close(): Promise<void>;
}

export type Log = (event: string, fields?: Record<string, unknown>) => void;

export type RunOptions = {
  runId: string;
  api: Api;
  openList: () => Promise<TesterList>;
  log: Log;
  dryRun?: boolean;
  heartbeatMs?: number;
};

export type RunOutcome = { exitCode: 0 | 1 | 2; status: string; counts?: Record<string, number> };

export async function runOnce(o: RunOptions): Promise<RunOutcome> {
  // dry run: read-only preview, and nothing is ever reported back (zero database writes, zero emails)
  const work = o.dryRun ? await o.api.preview(o.runId) : await o.api.begin(o.runId);
  if (!work.locked) {
    o.log("skipped_locked");
    return { exitCode: 0, status: "locked_by_other_run" };
  }
  const adds = work.adds ?? [], removals = work.removals ?? [];
  const beat = o.dryRun ? undefined : setInterval(() => { o.api.heartbeat(o.runId).catch(() => {}); }, o.heartbeatMs ?? 60_000);
  let list: TesterList | null = null;
  try {
    if (!adds.length && !removals.length && !o.dryRun) {
      // nothing to change in Play Console: just let the server send pending opt-in emails and release the lock
      const r = await o.api.finish(o.runId, {});
      o.log("no_changes", { emails_sent: r.emails.sent });
      return { exitCode: 0, status: "no_changes" };
    }

    list = await o.openList();
    const before = await list.read();
    const plan = planList({ current: before, adds, removals, protected: work.protected ?? [], capacity: work.capacity ?? 100 });
    o.log("planned", {
      list_size: before.length, to_add: plan.toAdd.length, to_remove: plan.toRemove.length,
      deferred: plan.deferred.length, kept_protected: plan.keptProtected.length,
    });

    if (o.dryRun) {
      // proves the session, the page, the list and the reading work. No apply(), no finish(): zero writes, zero emails.
      o.log("dry_run_result", { list_size: before.length, writes: 0, emails: 0 });
      return { exitCode: 0, status: "dry_run", counts: { list_size: before.length, to_add: plan.toAdd.length, to_remove: plan.toRemove.length } };
    }

    if (plan.toAdd.length || plan.toRemove.length) await list.apply(plan.toAdd, plan.toRemove);
    let saved = await list.read({ fresh: true });
    let v = verifyList(saved, plan);

    if (v.lostPreserved.length) {
      // an entry that was there before disappeared: put it back once, then stop for a person if it is still missing
      o.log("restoring_lost_entries", { count: v.lostPreserved.length });
      await list.apply(v.lostPreserved, []);
      saved = await list.read({ fresh: true });
      v = verifyList(saved, plan);
      if (v.lostPreserved.length) throw new AutomationError("list_integrity", `${v.lostPreserved.length} existing tester(s) missing after save`);
    }
    if (v.unexpected.length) o.log("unexpected_entries", { count: v.unexpected.length });

    const managedAfter = [...(work.managed ?? []), ...adds.map((a) => a.email)];
    const report: RunReport = {
      added: v.added, add_failed: v.addFailed, deferred: plan.deferred.map((d) => d.id),
      removed: v.removed, remove_failed: v.removeFailed,
      list_size: saved.length, unmanaged_count: unmanagedCount(saved, managedAfter),
    };
    const r = await o.api.finish(o.runId, report);
    const counts = {
      added: v.added.length, add_failed: v.addFailed.length, deferred: plan.deferred.length,
      removed: v.removed.length, remove_failed: v.removeFailed.length, list_size: saved.length, emails_sent: r.emails.sent,
    };
    o.log("finished", counts);
    return { exitCode: v.addFailed.length || v.removeFailed.length ? 1 : 0, status: "finished", counts };
  } catch (e) {
    const err = e instanceof AutomationError ? e : new AutomationError("error", e instanceof Error ? e.message : String(e));
    o.log("aborted", { code: err.code, message: err.message });
    if (o.dryRun) return { exitCode: err.code === "error" ? 1 : 2, status: err.code };   // dry run reports nothing
    try {
      await o.api.abort(o.runId, err.code, err.message);
    } catch (abortErr) {
      o.log("abort_report_failed", { message: redact(String(abortErr)) });
    }
    // 2 = a person must act (sign in again / fix selectors); fails the workflow so GitHub emails the owner
    return { exitCode: err.code === "error" ? 1 : 2, status: err.code };
  } finally {
    if (beat) clearInterval(beat);
    if (list) await list.close().catch(() => {});
  }
}
