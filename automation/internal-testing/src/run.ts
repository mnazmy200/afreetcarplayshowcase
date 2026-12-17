// One worker run, in two phases so a new tester is never added before room was verifiably made:
//   lock -> read the real list -> decide which rotation picks are really needed
//   (testers the server counts but who are not on the list are reported first; the server then picks again)
//   phase 1: remove (expired, manual, rotation) -> re-read -> verify -> checkpoint (removals recorded)
//   phase 2: add only into slots free on the RE-READ list -> re-read -> verify -> finish (emails)
// Everything external is injected (server API, browser), so the whole flow is unit-tested without Google
// or Supabase.
import { chooseRotations, type Item, missingManaged, norm, type Plan, planList, redact, type RemovalItem, unmanagedCount, verifyList } from "./plan.ts";

/** A stop that needs a person (sign-in, MFA, CAPTCHA) or a code fix (Play Console UI changed). */
export class AutomationError extends Error {
  code: "needs_reauth" | "ui_changed" | "list_integrity" | "error";
  constructor(code: AutomationError["code"], message: string) {
    super(redact(message));
    this.code = code;
    this.name = "AutomationError";
  }
}

export type Work = { locked: boolean; adds?: Item[]; removals?: RemovalItem[]; protected?: string[]; managed?: string[]; capacity?: number; limit?: number };
export type RunReport = {
  list_size?: number; unmanaged_count?: number;
  added?: string[]; deferred?: string[]; removed?: string[]; rotation_released?: string[];
  add_failed?: { id: string; code: string }[]; remove_failed?: { id: string; code: string }[];
};
export type RemovalReport = Pick<RunReport, "removed" | "remove_failed" | "rotation_released">;

export interface Api {
  /** READ-ONLY view of the next run (dry runs): no lock, no writes, no email. */
  preview(runId: string): Promise<Work>;
  begin(runId: string): Promise<Work>;
  heartbeat(runId: string): Promise<void>;
  /** Reports testers the server counts but who are not on the real list; returns the work picked again (keeps the lock). */
  reconcile?(runId: string, missing: string[], listSize: number): Promise<Work & { skipped?: boolean; reconciled?: number }>;
  /** Records verified removals (keeps the lock, sends no email). Called before any tester is added. */
  checkpoint(runId: string, result: RemovalReport): Promise<void>;
  finish(runId: string, result: RunReport): Promise<{ invited: number; emails: { sent: number; failed: number } }>;
  abort(runId: string, code: string, message: string): Promise<void>;
}

export interface TesterList {
  /** The addresses in the SAVED list (reloads the page first when fresh = true). */
  read(opts?: { fresh?: boolean }): Promise<string[]>;
  /** Adds and removes the given addresses, leaving every other entry untouched, and saves. */
  apply(add: string[], remove: string[]): Promise<void>;
  close(): Promise<void>;
  /** Existing entries Play Console marked invalid and dropped itself (not "lost": never restored). */
  droppedInvalid?: Set<string>;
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
  let work = o.dryRun ? await o.api.preview(o.runId) : await o.api.begin(o.runId);
  if (!work.locked) {
    o.log("skipped_locked");
    return { exitCode: 0, status: "locked_by_other_run" };
  }
  let adds = work.adds ?? [], removals = work.removals ?? [];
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
    const lst = list;
    let before = await lst.read();
    const missing = missingManaged(before, work.managed ?? [], adds, removals);
    if (missing.length) o.log("missing_on_play", { count: missing.length });
    if (missing.length && !o.dryRun && o.api.reconcile) {
      // read twice: a half-loaded page must never make testers look missing
      const again = await lst.read({ fresh: true });
      const same = again.length === before.length && again.every((e) => before.includes(e));
      before = again;
      if (!same) o.log("reconcile_skipped", { reason: "list_changed_between_reads" });
      else {
        const w = await o.api.reconcile(o.runId, missing, before.length);
        if (w.skipped) o.log("reconcile_skipped", { reason: "server" });
        else {
          work = w; adds = w.adds ?? []; removals = w.removals ?? [];
          o.log("reconciled", { count: w.reconciled ?? 0 });
        }
      }
    }
    const prot = work.protected ?? [], capacity = work.capacity ?? 100, limit = work.limit;
    const rot = chooseRotations({ current: before, adds, removals, protected: prot, capacity, limit });
    const planA = planList({ current: before, adds: [], removals: rot.remove, protected: prot, capacity, limit });
    // never add an address that is leaving in this run
    const leaving = new Set(removals.map((r) => norm(r.email)));
    const addsB = adds.filter((a) => !leaving.has(norm(a.email)));
    const blocked = adds.filter((a) => leaving.has(norm(a.email)));
    const estimate = planList({ current: planA.target, adds: addsB, removals: [], protected: prot, capacity, limit });
    o.log("planned", {
      list_size: before.length, to_remove: planA.toRemove.length, to_add: estimate.toAdd.length,
      rotations: rot.remove.filter((r) => r.reason === "rotation").length, rotations_released: rot.released.length,
      deferred: estimate.deferred.length + blocked.length, kept_protected: planA.keptProtected.length,
    });

    if (o.dryRun) {
      // proves the session, the page, the list and the reading work. No apply(), no report: zero writes, zero emails.
      o.log("dry_run_result", { list_size: before.length, writes: 0, emails: 0 });
      return { exitCode: 0, status: "dry_run", counts: { list_size: before.length, to_add: estimate.toAdd.length, to_remove: planA.toRemove.length } };
    }

    /** Saves add/remove, re-reads, verifies; puts back (once) any existing entry that vanished. */
    const save = async (plan: Plan, current: string[]) => {
      let saved = current;
      if (plan.toAdd.length || plan.toRemove.length) {
        await lst.apply(plan.toAdd, plan.toRemove);
        saved = await lst.read({ fresh: true });
      }
      const dropped = () => lst.droppedInvalid ?? new Set<string>();
      let v = verifyList(saved, plan);
      v.lostPreserved = v.lostPreserved.filter((e) => !dropped().has(e));
      if (dropped().size) o.log("invalid_entries_dropped", { count: dropped().size });
      if (v.lostPreserved.length) {
        o.log("restoring_lost_entries", { count: v.lostPreserved.length });
        await lst.apply(v.lostPreserved, []);
        saved = await lst.read({ fresh: true });
        v = verifyList(saved, plan);
        v.lostPreserved = v.lostPreserved.filter((e) => !dropped().has(e));
        if (v.lostPreserved.length) throw new AutomationError("list_integrity", `${v.lostPreserved.length} existing tester(s) missing after save`);
      }
      if (v.unexpected.length) o.log("unexpected_entries", { count: v.unexpected.length });
      return { saved, v };
    };

    // phase 1: make room (and expire). Recorded before anyone is added.
    const a1 = await save(planA, before);
    if (rot.remove.length || rot.released.length) {
      await o.api.checkpoint(o.runId, { removed: a1.v.removed, remove_failed: a1.v.removeFailed, rotation_released: rot.released.map((r) => r.id) });
      o.log("removals_verified", { removed: a1.v.removed.length, remove_failed: a1.v.removeFailed.length, released: rot.released.length });
    }

    // phase 2: add only into slots that are free on the list as it was actually saved
    const planB = planList({ current: a1.saved, adds: addsB, removals: [], protected: prot, capacity, limit });
    const a2 = await save(planB, a1.saved);
    const saved = a2.saved, v = a2.v;

    const managedAfter = [...(work.managed ?? []), ...adds.map((a) => a.email)];
    const report: RunReport = {
      added: v.added, add_failed: v.addFailed, deferred: [...planB.deferred, ...blocked].map((d) => d.id),
      list_size: saved.length, unmanaged_count: unmanagedCount(saved, managedAfter),
    };
    const r = await o.api.finish(o.runId, report);
    const counts = {
      added: v.added.length, add_failed: v.addFailed.length, deferred: planB.deferred.length + blocked.length,
      removed: a1.v.removed.length, remove_failed: a1.v.removeFailed.length, list_size: saved.length, emails_sent: r.emails.sent,
    };
    o.log("finished", counts);
    return { exitCode: v.addFailed.length || a1.v.removeFailed.length ? 1 : 0, status: "finished", counts };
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
