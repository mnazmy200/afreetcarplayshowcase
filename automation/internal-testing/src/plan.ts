// Pure tester-list logic: merge, deduplicate, preserve, cap, verify. No I/O.
//
// Rules (the Play Console list is the source of truth):
//   - every address already on the list stays, unless it is a claimed expired tester that is not protected
//   - protected addresses are never removed, whatever the server asked
//   - addresses someone added by hand in Play Console (unmanaged) are never removed
//   - the list never grows past the capacity (Google's limit is 100); adds that do not fit are deferred
//   - success is decided ONLY by re-reading the saved list

export const GOOGLE_LIMIT = 100;

export type Item = { id: string; email: string };

export const norm = (e: string) => e.normalize("NFKC").trim().toLowerCase();

const EMAIL_RE = /[a-z0-9.!#$%&'*+/=?^_`{|}~-]+@[a-z0-9](?:[a-z0-9-]{0,61}[a-z0-9])?(?:\.[a-z0-9](?:[a-z0-9-]{0,61}[a-z0-9])?)+/gi;

/** All distinct addresses in a block of text (e.g. the contents of the list editor), normalized. */
export function extractEmails(text: string): string[] {
  return [...new Set((text.match(EMAIL_RE) ?? []).map(norm))].sort();
}

export type PlanInput = {
  current: string[];        // what the saved list contains right now
  adds: Item[];             // claimed sign-ups
  removals: Item[];         // claimed expired testers
  protected: string[];      // must never leave the list
  capacity: number;
};

export type Plan = {
  target: string[];         // the complete list we want saved (sorted, unique)
  toAdd: string[];          // addresses to type in
  toRemove: string[];       // addresses to delete
  addItems: Item[];         // adds that are (or will be) on the list
  deferred: Item[];         // adds that did not fit under the capacity
  removeItems: Item[];      // removals that will be attempted
  keptProtected: Item[];    // removals refused because the address is protected
  preserved: string[];      // entries of `current` that must still be there afterwards
};

export function planList(input: PlanInput): Plan {
  const cap = Math.min(Math.max(Math.floor(input.capacity), 0), GOOGLE_LIMIT);
  const current = new Set(input.current.map(norm));
  const prot = new Set(input.protected.map(norm));

  const removeItems: Item[] = [], keptProtected: Item[] = [];
  const seenRemove = new Set<string>();
  for (const r of input.removals) {
    const e = norm(r.email);
    if (seenRemove.has(e)) continue;
    seenRemove.add(e);
    if (prot.has(e)) keptProtected.push(r); else removeItems.push(r);
  }
  const removing = new Set(removeItems.map((r) => norm(r.email)));

  const target = new Set([...current].filter((e) => !removing.has(e)));
  const preserved = [...target].sort();
  const addItems: Item[] = [], deferred: Item[] = [], toAdd: string[] = [];
  const seenAdd = new Set<string>();
  for (const a of input.adds) {
    const e = norm(a.email);
    if (seenAdd.has(e)) { addItems.push(a); continue; }   // duplicate claim of the same address
    seenAdd.add(e);
    if (removing.has(e)) { deferred.push(a); continue; }  // never add and remove in the same save
    if (target.has(e)) { addItems.push(a); continue; }    // already on the list: just verify it
    if (target.size >= cap) { deferred.push(a); continue; }
    target.add(e);
    toAdd.push(e);
    addItems.push(a);
  }
  const toRemove = removeItems.map((r) => norm(r.email)).filter((e) => current.has(e));
  return { target: [...target].sort(), toAdd, toRemove, addItems, deferred, removeItems, keptProtected, preserved };
}

export type Verification = {
  added: string[];                                  // ids verified present
  addFailed: { id: string; code: string }[];        // ids NOT present after saving
  removed: string[];                                // ids verified absent
  removeFailed: { id: string; code: string }[];     // ids still present
  lostPreserved: string[];                          // entries that were there before and vanished (must never happen)
  unexpected: string[];                             // entries present that we did not expect (someone edited at the same time?)
};

export function verifyList(saved: string[], plan: Plan): Verification {
  const s = new Set(saved.map(norm));
  const target = new Set(plan.target);
  return {
    added: plan.addItems.filter((a) => s.has(norm(a.email))).map((a) => a.id),
    addFailed: plan.addItems.filter((a) => !s.has(norm(a.email))).map((a) => ({ id: a.id, code: "not_verified" })),
    removed: plan.removeItems.filter((r) => !s.has(norm(r.email))).map((r) => r.id),
    removeFailed: plan.removeItems.filter((r) => s.has(norm(r.email))).map((r) => ({ id: r.id, code: "still_present" })),
    lostPreserved: plan.preserved.filter((e) => !s.has(e)),
    unexpected: [...s].filter((e) => !target.has(e)).sort(),
  };
}

/** Saved entries this system does not manage (added by hand in Play Console). */
export function unmanagedCount(saved: string[], managed: string[]): number {
  const m = new Set(managed.map(norm));
  return new Set(saved.map(norm)).size - [...new Set(saved.map(norm))].filter((e) => m.has(e)).length;
}

/** Replaces every email address in a string (for logs and error messages). */
export function redact(s: string): string {
  return s.replace(EMAIL_RE, "<email>");
}
