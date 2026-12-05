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
npm run agent                        # leave it running (or start it with Task Scheduler at log-on)
```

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
