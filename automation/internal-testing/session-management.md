# Google session management (Internal Testing)

The GitHub worker signs in to Play Console with a saved Google session (`PLAY_CONSOLE_STORAGE_STATE`).
Google expires it from time to time. This is what happens then, and how to fix it in two clicks.

## What happens automatically

1. A run hits Google's sign-in / "Verify it's you" page → the run stops with `needs_reauth`.
   Claimed requests go back to **pending** (no attempt is used, nothing is lost).
2. The server marks the session **EXPIRED** and opens one *incident*.
3. **One** email goes to `INTERNAL_TESTING_ALERT_EMAIL`. It includes the time, the number of waiting
   requests, the Admin Panel link and the steps below. Later failed runs (every 30 min) send nothing,
   except reminders 6 h, 24 h and 72 h after the previous email (4 emails per incident at most).
4. Once a run reads the Play list again, the session is **ACTIVE**, the incident is closed, the waiting
   requests are added (each address once) and a single "recovered" email is sent.

## Re-authenticate (two clicks plus your own Google sign-in)

Admin Panel → **Google Session Management** → **Re-authenticate Google**.
On your PC, Chrome opens with the Afreet profile on the Internal testing → Testers page.

1. Sign in to Google **yourself**, including 2-Step Verification. Use only Google's own page.
2. When the Testers page is open, **close that Chrome window**.
3. The agent then:
   - checks the profile (expected account only, Testers page, no permission wall);
   - writes the session straight into the GitHub secret with your `gh` login;
   - tells the server, which sets the session to ACTIVE and starts one worker run.

The Admin Panel shows each step live and keeps the history.

## One-time setup on the PC

```powershell
cd automation\internal-testing
gh auth login                       # once; needs access to the repo's Actions secrets
$env:INTERNAL_TESTING_AGENT_URL = "https://<ref>.supabase.co/functions/v1/internal-testing-agent"
$env:PROFILE_DIR = "$env:USERPROFILE\afreet-play-profile"
$env:PLAY_CONSOLE_TESTERS_URL = "<Internal testing > Testers URL>"
$env:EXPECTED_ACCOUNT = "<dedicated Google account>"
$env:PLAY_INTERNAL_LIST_NAME = "Afreet-Internal-Testers"
# Admin Panel > Pair PC shows a one-time code (10 minutes):
npm run agent:pair -- XXXXX-XXXXX
powershell -ExecutionPolicy Bypass -File .\agent-control.ps1 install   # background task + Admin Panel buttons
```

### Keeping the agent running (`agent-control.ps1`)

`install` registers the scheduled task **Afreet PC agent** for your Windows user (no administrator rights). It runs
in your desktop session (Chrome must be able to open), starts at log-on, and has a 5-minute watchdog trigger. The
task runs a supervisor that keeps exactly one `node src/agent.ts run` alive. After an unexpected exit it restarts the agent in
5 s, then waits twice as long after each further crash (up to 5 min). An agent started some other way (e.g. `npm run agent` in a terminal) is
left alone and taken over when it exits. `install` also registers the `afreet-agent:` link behind the Admin
Panel's **Start / Stop / Restart PC agent** buttons (it accepts only those three words).

```powershell
.\agent-control.ps1 status | start | stop | restart
.\agent-control.ps1 uninstall     # stops it, removes task + link; keeps pairing, config, profile, logs
```

Logs: `%USERPROFILE%\.afreet-agent\logs\agent-YYYYMMDD.log` (agent output, already redacted) and
`control-YYYYMMDD.log` (start/stop/exit events), kept 14 days. The Admin Panel's Running/Stopped comes from the
agent's own poll (every 15 s updates `last_seen_at`; online = seen in the last 2 minutes).

## Security

| What | Where it lives |
|---|---|
| Google password and 2FA | Only you, on Google's own sign-in page. Never typed into Afreet. |
| Session cookies | Chrome profile on the PC (Chrome/DPAPI) and the GitHub secret (encrypted by GitHub). Piped from memory, never written to disk by the agent. Never logged. Never sent to Supabase or the Admin Panel. |
| Agent token | `%USERPROFILE%\.afreet-agent\agent-token.dpapi` (Windows DPAPI). Supabase keeps only an HMAC. Revoke it with **Revoke PC**. |
| Pairing code | Shown once in the Admin Panel. Expires after 10 minutes and works once. Stored only as an HMAC. Attempts are rate limited. |

- Every session operation needs the admin token; the agent endpoint refuses any browser request.
- Each event (expiry, alert, pairing, re-auth step, retry) is recorded in `internal_testing_session_audit`.
- The audit stores codes and booleans only.
- Closed Testing (Google Groups, `early_access_*`) is not touched.

## Deploy checklist (needs approval: nothing below has been run)

1. Apply migration `supabase/migrations/20261207_internal_testing_session.sql`.
2. `supabase functions deploy internal-testing-agent --no-verify-jwt`.
3. Redeploy `internal-testing-worker` and `internal-testing-admin`; they share the updated `_shared/internal_testing` code.
4. New Supabase secrets:
   - `INTERNAL_TESTING_ALERT_EMAIL`: who receives the alerts.
   - Optional: `INTERNAL_TESTING_ADMIN_PAGE_URL` (default `https://afreet.pages.dev/internal-testing-admin.html`).
   - The agent function uses the existing `INTERNAL_TESTING_SIGNING_SECRET` and the optional `GITHUB_DISPATCH_TOKEN`.
5. Publish the updated `web/internal-testing-admin.html`.

## Re-authenticate from your phone only (no PC)

`mobile-reauth/` is a small Firefox for Android add-on. Firefox is a real browser, so Google's normal sign-in,
2FA and CAPTCHA work, and you type your password only on Google's own page. The add-on then reads Firefox's
google.com cookies and encrypts them **on the phone** with the repo's public key (libsodium sealed box, the same
as `gh secret set`). It writes `PLAY_CONSOLE_STORAGE_STATE` through the GitHub API and starts one
`internal-testing.yml` run. When that run reads the Play list, the server marks the session ACTIVE as usual.
The session goes only from the phone to GitHub. It never goes to Supabase, and the add-on never stores or shows it.

### One-time setup

1. Build the add-on: `cd mobile-reauth; C:\Windows\System32\tar.exe --format zip -c -f ..\dist\afreet-reauth.xpi manifest.json background.js app.html app.js lib.js vendor`
   and copy `dist\afreet-reauth.xpi` to the phone.
2. Install **Firefox Nightly** from the Play Store. Use it only for the dedicated account, so your personal
   Google account is never in it.
3. In Nightly, open `about:config` and set `xpinstall.signatures.required` to `false`. Then go to
   Settings → About Firefox Nightly, tap the logo 5 times, and choose Settings → **Install extension from file** → the `.xpi`.
4. Create a GitHub **fine-grained token**: only this repository; *Secrets: Read and write* and *Actions: Read and write*.
5. Open the add-on (Firefox menu → Extensions → AFREET Google re-auth) → Settings: the dedicated account,
   the Internal testing → Testers URL and the token → Save.

### When the session expires (alert email)

1. **Open Play Console sign-in** → sign in with the dedicated account until the Testers page shows.
2. Return to the add-on tab → **Check & send session**. It refuses to send if any other Google account is
   signed in, if the dedicated account is not the one signed in, or if Play Console still asks you to sign in.

The token is stored in the add-on's local storage on the phone. To revoke it, tap "Remove token from this
phone" or delete it on GitHub.
