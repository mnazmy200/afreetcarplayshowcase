// AFREET mobile re-auth (Firefox for Android add-on).
// 1. You sign in to Google yourself, on Google's own page, in this Firefox (a real browser: Google's normal
//    sign-in, 2FA and CAPTCHA apply). The add-on never sees the password.
// 2. "Check & send" verifies only the dedicated account is signed in, builds the session from Firefox's
//    google.com cookies, encrypts it on the phone with the repo's public key, writes the GitHub secret
//    PLAY_CONSOLE_STORAGE_STATE and starts one Internal Testing run. The session goes only phone -> GitHub;
//    it is never sent to Supabase, never stored by the add-on and never shown.
// 3. When that run reads the Play list, the server marks the session ACTIVE and adds the waiting requests.
"use strict";
const R = globalThis.AfreetReauth;
const SECRET = "PLAY_CONSOLE_STORAGE_STATE";
// "Test only" writes here and starts a probe run: the live session, its status and alerts are untouched
const TEST_SECRET = "PLAY_CONSOLE_STORAGE_STATE_PHONE_TEST";
const WORKFLOW = "internal-testing.yml";
const MAX_SECRET_BYTES = 48 * 1024;
const DEFAULTS = { repo: "mnazmy200/afreetcarplayshowcase", ref: "main", githubToken: "", expectedAccount: "", testersUrl: "" };

const $ = (id) => document.getElementById(id);
const statusEl = $("status");

function say(text, kind = "") {
  const li = document.createElement("li");
  li.textContent = text;
  if (kind) li.className = kind;
  statusEl.appendChild(li);
  li.scrollIntoView({ block: "nearest" });
}

async function loadSettings() {
  const s = Object.assign({}, DEFAULTS, await browser.storage.local.get(Object.keys(DEFAULTS)));
  for (const k of Object.keys(DEFAULTS)) if ($(k)) $(k).value = s[k];
  $("tokenState").textContent = s.githubToken ? "saved" : "not set";
  return s;
}

async function saveSettings() {
  const next = {};
  for (const k of ["repo", "ref", "expectedAccount", "testersUrl"]) next[k] = $(k).value.trim();
  const tok = $("githubTokenInput").value.trim();
  if (tok) next.githubToken = tok;
  if (!/^[A-Za-z0-9_.-]+\/[A-Za-z0-9_.-]+$/.test(next.repo)) throw new Error("Repository must be owner/name");
  if (!/^[^@\s]+@[^@\s]+$/.test(next.expectedAccount)) throw new Error("Enter the dedicated Google account");
  if (!/^https:\/\/play\.google\.com\/console\//.test(next.testersUrl)) throw new Error("Testers URL must start with https://play.google.com/console/");
  await browser.storage.local.set(next);
  $("githubTokenInput").value = "";
  return loadSettings();
}

async function gh(s, method, path, body) {
  const res = await fetch(`https://api.github.com/repos/${s.repo}${path}`, {
    method,
    headers: {
      Authorization: `Bearer ${s.githubToken}`,
      Accept: "application/vnd.github+json",
      "X-GitHub-Api-Version": "2022-11-28",
      ...(body ? { "Content-Type": "application/json" } : {}),
    },
    body: body ? JSON.stringify(body) : undefined,
  });
  if (!res.ok) {
    const hint = res.status === 401 ? " (token wrong or expired)" : res.status === 403 || res.status === 404 ? " (token lacks access to this repo: needs Secrets and Actions read/write)" : "";
    throw new Error(`GitHub ${method} ${path.split("?")[0]} failed: HTTP ${res.status}${hint}`);
  }
  return res.status === 204 ? null : res.json();
}

async function visit(url) {
  const res = await fetch(url, { credentials: "include", redirect: "follow", cache: "no-store" });
  return { url: res.url, html: await res.text() };
}

async function googleCookies() {
  try {
    return await browser.cookies.getAll({ domain: "google.com" });
  } catch {
    // first-party isolation turned on: take only the google.com first party's cookies
    const all = await browser.cookies.getAll({ domain: "google.com", firstPartyDomain: null });
    return all.filter((c) => !c.firstPartyDomain || c.firstPartyDomain === "google.com");
  }
}

async function checkAndSend(testOnly) {
  const secret = testOnly ? TEST_SECRET : SECRET;
  statusEl.textContent = "";
  $("send").disabled = $("test").disabled = true;
  try {
    const s = await loadSettings();
    if (!s.githubToken || !s.expectedAccount || !s.testersUrl) throw new Error("Fill in and save Settings first");

    say("Checking which Google accounts are signed in…");
    const slot0 = await visit("https://myaccount.google.com/u/0/?hl=en");
    const slot1 = await visit("https://myaccount.google.com/u/1/?hl=en");
    const checks = R.accountChecks(s.expectedAccount, slot0, slot1);
    if (!checks.signed_in) throw new Error("Not signed in to Google in this Firefox. Tap step 1 and sign in.");
    if (!checks.account_ok) throw new Error(`Signed in, but not as ${s.expectedAccount}. Sign out and sign in with the dedicated account.`);
    if (!checks.only_expected_account) throw new Error("Another Google account is also signed in here. Sign it out (Google menu > Sign out of all accounts), then sign in with the dedicated account only.");
    say(`Only ${s.expectedAccount} is signed in ✓`, "ok");

    say("Checking Play Console access…");
    const play = await visit(s.testersUrl);
    const pu = new URL(play.url);
    if (pu.hostname !== "play.google.com") throw new Error("Play Console sent you back to Google sign-in. Open step 1, finish signing in (including 'Verify it's you'), then try again.");
    say("Play Console opens without asking to sign in ✓", "ok");

    const state = R.toStorageState(await googleCookies());
    if (!R.hasSignInCookies(state)) throw new Error("Google sign-in cookies not found. Sign in again in step 1.");
    const b64 = R.utf8ToBase64(JSON.stringify(state));
    if (b64.length > MAX_SECRET_BYTES) throw new Error(`Session is too big for a GitHub secret (${b64.length} bytes)`);
    say(`Session built (${state.cookies.length} Google cookies) ✓`, "ok");

    say("Encrypting on this phone and saving the GitHub secret…");
    const key = await gh(s, "GET", "/actions/secrets/public-key");
    const sealed = R.sealedBox(nacl, blake2b, new TextEncoder().encode(b64), R.base64ToBytes(key.key));
    await gh(s, "PUT", `/actions/secrets/${secret}`, { encrypted_value: R.bytesToBase64(sealed), key_id: key.key_id });
    say(`${secret} updated ✓`, "ok");

    say(testOnly ? "Starting a test run (checks the session only, changes nothing)…" : "Starting one Internal Testing run…");
    await gh(s, "POST", `/actions/workflows/${WORKFLOW}/dispatches`, { ref: s.ref || "main", inputs: { mode: testOnly ? "probe" : "run" } });
    say(testOnly ? "Test run started ✓. In about 2 minutes: green run on GitHub = this phone session works; red = it does not. The live session was not changed." : "Run started ✓. In a few minutes the Admin Panel shows the session as ACTIVE and the waiting testers are added.", "ok");
    $("runs").href = `https://github.com/${s.repo}/actions/workflows/${WORKFLOW}`;
    $("runs").hidden = false;
  } catch (e) {
    say(String(e && e.message ? e.message : e), "err");
  } finally {
    $("send").disabled = $("test").disabled = false;
  }
}

$("open").addEventListener("click", async () => {
  const s = await loadSettings();
  if (!s.testersUrl) return say("Save the Testers URL in Settings first", "err");
  await browser.tabs.create({ url: s.testersUrl });
});
$("send").addEventListener("click", () => checkAndSend(false));
$("test").addEventListener("click", () => checkAndSend(true));
$("save").addEventListener("click", () => saveSettings().then(() => say("Settings saved ✓", "ok"), (e) => say(e.message, "err")));
$("forget").addEventListener("click", async () => {
  await browser.storage.local.remove("githubToken");
  await loadSettings();
  say("GitHub token removed from this phone", "ok");
});
loadSettings();
