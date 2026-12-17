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
  limit?: number;           // hard size limit of the list (Internal Testing: 100; a Closed Testing email list: 2000)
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
  const cap = Math.min(Math.max(Math.floor(input.capacity), 0), input.limit ?? GOOGLE_LIMIT);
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

/** A removal the server claimed: expiry, manual ("Remove now") or rotation (making room for a new tester). */
export type RemovalItem = Item & { reason?: "expired" | "admin" | "rotation" };

/**
 * Rolling testers. The server picked the oldest eligible testers to make room, from ITS view of the list.
 * This re-checks against the REAL saved list: only as many rotation picks are removed as the new testers
 * actually need; the rest are released untouched. Expiry and manual removals always go ahead.
 *   needed = (list after expiry/manual removals) + (new addresses not on it) - capacity
 * Protected addresses are never removed (released), whatever the server asked.
 */
export function chooseRotations(input: { current: string[]; adds: Item[]; removals: RemovalItem[]; protected: string[]; capacity: number; limit?: number }):
  { remove: RemovalItem[]; released: RemovalItem[]; needed: number } {
  const cap = Math.min(Math.max(Math.floor(input.capacity), 0), input.limit ?? GOOGLE_LIMIT);
  const prot = new Set(input.protected.map(norm));
  const fixed = input.removals.filter((r) => r.reason !== "rotation");
  const rotation = input.removals.filter((r) => r.reason === "rotation");
  const released: RemovalItem[] = rotation.filter((r) => prot.has(norm(r.email)));
  const eligible = rotation.filter((r) => !prot.has(norm(r.email)));

  const after = new Set(input.current.map(norm));
  for (const r of fixed) if (!prot.has(norm(r.email))) after.delete(norm(r.email));
  const leaving = new Set(input.removals.map((r) => norm(r.email)));
  const incoming = new Set(input.adds.map((a) => norm(a.email)).filter((e) => !after.has(e) && !leaving.has(e)));

  const present = eligible.filter((r) => after.has(norm(r.email)));     // oldest first, as the server ordered them
  const absent = eligible.filter((r) => !after.has(norm(r.email)));     // already gone: nothing to remove, nothing freed
  const needed = Math.max(0, after.size + incoming.size - cap);
  released.push(...present.slice(needed));
  return { remove: [...fixed, ...absent, ...present.slice(0, needed)], released, needed };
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

/**
 * Testers the server believes are on the list but who are not (e.g. removed by hand in Play Console).
 * Rotating one of them out frees no place. Addresses being added, and expiry / manual removals, are handled
 * by the run itself and are not reported here.
 */
export function missingManaged(current: string[], managed: string[], adds: Item[], removals: RemovalItem[]): string[] {
  const skip = new Set([...current, ...adds.map((a) => a.email), ...removals.filter((r) => r.reason !== "rotation").map((r) => r.email)].map(norm));
  return [...new Set(managed.map(norm))].filter((e) => !skip.has(e)).sort();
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
