// Pure helpers (no browser APIs), shared by app.js and the Node tests.
// - toStorageState: Firefox cookies -> Playwright storageState, the format the worker's
//   PLAY_CONSOLE_STORAGE_STATE secret holds (base64 of this JSON), same as the PC agent's export.
// - sealedBox: libsodium crypto_box_seal, which GitHub requires for Actions secrets.
(function (root) {
  "use strict";

  const SAME_SITE = { no_restriction: "None", lax: "Lax", strict: "Strict", unspecified: "Lax" };
  // Only Google's own cookies go into the session (the PC export holds the same ones).
  const GOOGLE_DOMAIN_RE = /(^|\.)google\.com$/;

  function toStorageState(cookies) {
    const out = [];
    for (const c of cookies) {
      const bare = c.domain.replace(/^\./, "");
      if (!GOOGLE_DOMAIN_RE.test(bare)) continue;
      if (c.partitionKey && Object.keys(c.partitionKey).length) continue; // third-party partitioned copies
      out.push({
        name: c.name,
        value: c.value,
        domain: c.hostOnly ? bare : "." + bare,
        path: c.path || "/",
        expires: c.session || typeof c.expirationDate !== "number" ? -1 : c.expirationDate,
        httpOnly: !!c.httpOnly,
        secure: !!c.secure,
        sameSite: SAME_SITE[c.sameSite] || "Lax",
      });
    }
    return { cookies: out, origins: [] };
  }

  /** True when the Google sign-in cookies the worker needs are present. */
  function hasSignInCookies(state) {
    const names = new Set(state.cookies.filter((c) => c.domain === ".google.com").map((c) => c.name));
    return names.has("SID") && (names.has("__Secure-1PSID") || names.has("__Secure-3PSID"));
  }

  /**
   * Account checks like src/profile.ts: slot /u/0/ is the expected account and slot /u/1/ does not exist
   * (Google redirects it to /u/0/), so no other Google account's session is exported.
   */
  function accountChecks(expected, slot0, slot1) {
    const want = expected.trim().toLowerCase();
    const u0 = new URL(slot0.url), u1 = new URL(slot1.url);
    const slot0Ok = u0.hostname === "myaccount.google.com" && slot0.html.toLowerCase().includes(want);
    const slot1Exists = u1.hostname === "myaccount.google.com" && !/^\/u\/0(\/|$)/.test(u1.pathname);
    return { signed_in: u0.hostname === "myaccount.google.com", account_ok: slot0Ok, only_expected_account: slot0Ok && !slot1Exists };
  }

  function utf8ToBase64(text) {
    return bytesToBase64(new TextEncoder().encode(text));
  }

  function bytesToBase64(bytes) {
    let s = "";
    for (let i = 0; i < bytes.length; i += 0x8000) s += String.fromCharCode.apply(null, bytes.subarray(i, i + 0x8000));
    return btoa(s);
  }

  function base64ToBytes(b64) {
    const s = atob(b64);
    const out = new Uint8Array(s.length);
    for (let i = 0; i < s.length; i++) out[i] = s.charCodeAt(i);
    return out;
  }

  /** crypto_box_seal(message, recipientPublicKey) -> ephemeralPk || box. */
  function sealedBox(nacl, blake2b, message, recipientPk) {
    const eph = nacl.box.keyPair();
    const nonceInput = new Uint8Array(64);
    nonceInput.set(eph.publicKey, 0);
    nonceInput.set(recipientPk, 32);
    const nonce = blake2b(nonceInput, null, 24);
    const boxed = nacl.box(message, nonce, recipientPk, eph.secretKey);
    eph.secretKey.fill(0);
    const out = new Uint8Array(32 + boxed.length);
    out.set(eph.publicKey, 0);
    out.set(boxed, 32);
    return out;
  }

  root.AfreetReauth = { toStorageState, hasSignInCookies, accountChecks, utf8ToBase64, bytesToBase64, base64ToBytes, sealedBox };
})(typeof globalThis !== "undefined" ? globalThis : this);
