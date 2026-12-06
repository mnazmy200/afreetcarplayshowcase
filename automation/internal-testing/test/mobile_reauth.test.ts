// The phone add-on (mobile-reauth/) is plain browser JS; load its files the way app.html does and test the
// pure parts. The sealed box is checked against real libsodium when SODIUM_PATH points to libsodium-wrappers.
import assert from "node:assert/strict";
import { readFileSync } from "node:fs";
import { createRequire } from "node:module";
import { join } from "node:path";
import { test } from "node:test";
import vm from "node:vm";

const dir = join(import.meta.dirname, "..", "mobile-reauth");
const ctx: Record<string, unknown> = { TextEncoder, Uint8Array, Uint32Array, btoa, atob, URL, crypto: globalThis.crypto };
ctx.globalThis = ctx;
ctx.self = ctx;
vm.createContext(ctx);
for (const f of ["vendor/nacl-fast.min.js", "vendor/blake2b.js", "lib.js"]) vm.runInContext(readFileSync(join(dir, f), "utf8"), ctx, { filename: f });
const plain = (x: unknown) => JSON.parse(JSON.stringify(x)); // objects from the vm realm have other prototypes
// deno-lint-ignore no-explicit-any
const R = ctx.AfreetReauth as any, nacl = ctx.nacl as any, blake2b = ctx.blake2b as any;

const ck = (o: Record<string, unknown>) => ({ name: "n", value: "v", domain: ".google.com", hostOnly: false, path: "/", secure: true, httpOnly: true, sameSite: "no_restriction", session: false, expirationDate: 1900000000.5, ...o });

test("cookies become a Playwright storageState with Google cookies only", () => {
  const s = plain(R.toStorageState([
    ck({ name: "SID" }),
    ck({ name: "__Secure-1PSID", sameSite: "unspecified" }),
    ck({ name: "OSID", domain: "play.google.com", hostOnly: true, sameSite: "lax", session: true }),
    ck({ name: "x", domain: ".evilgoogle.com" }),
    ck({ name: "y", domain: ".google.com.eg" }),
    ck({ name: "p", partitionKey: { topLevelSite: "https://example.com" } }),
  ]));
  assert.deepEqual(s.cookies.map((c: { name: string }) => c.name), ["SID", "__Secure-1PSID", "OSID"]);
  assert.deepEqual(s.cookies[2], { name: "OSID", value: "v", domain: "play.google.com", path: "/", expires: -1, httpOnly: true, secure: true, sameSite: "Lax" });
  assert.equal(s.cookies[0].sameSite, "None");
  assert.equal(s.cookies[1].sameSite, "Lax");
  assert.deepEqual(s.origins, []);
  assert.equal(R.hasSignInCookies(s), true);
  assert.equal(R.hasSignInCookies(R.toStorageState([ck({ name: "NID" })])), false);
});

test("account checks: expected account alone, other account, signed out", () => {
  const me = "afreet.play@gmail.com";
  const slot0 = { url: "https://myaccount.google.com/u/0/?hl=en", html: "<div>AFREET.play@gmail.com</div>" };
  const none = { url: "https://myaccount.google.com/u/0/?hl=en", html: "" };
  assert.deepEqual(plain(R.accountChecks(me, slot0, none)), { signed_in: true, account_ok: true, only_expected_account: true });
  const second = { url: "https://myaccount.google.com/u/1/?hl=en", html: "other@gmail.com" };
  assert.equal(R.accountChecks(me, slot0, second).only_expected_account, false);
  assert.equal(R.accountChecks("other@gmail.com", slot0, none).account_ok, false);
  const out = { url: "https://accounts.google.com/v3/signin/identifier", html: "" };
  assert.equal(R.accountChecks(me, out, out).signed_in, false);
});

test("base64 round trip, including non-ASCII", () => {
  const b64 = R.utf8ToBase64('{"v":"é✓"}');
  assert.equal(Buffer.from(b64, "base64").toString("utf8"), '{"v":"é✓"}');
  assert.deepEqual([...R.base64ToBytes(Buffer.from([0, 255, 7]).toString("base64"))], [0, 255, 7]);
});

test("sealed box opens with libsodium crypto_box_seal_open (what GitHub uses)", async (t) => {
  const path = process.env.SODIUM_PATH;
  if (!path) return t.skip("set SODIUM_PATH to a libsodium-wrappers install to run");
  const sodium = createRequire(join(path, "x.js"))("libsodium-wrappers");
  await sodium.ready;
  const kp = sodium.crypto_box_keypair();
  const msg = new TextEncoder().encode(R.utf8ToBase64(JSON.stringify({ cookies: [], origins: [] })));
  const sealed = R.sealedBox(nacl, blake2b, msg, kp.publicKey);
  const opened = sodium.crypto_box_seal_open(sealed, kp.publicKey, kp.privateKey);
  assert.deepEqual(Buffer.from(opened), Buffer.from(msg));
});
