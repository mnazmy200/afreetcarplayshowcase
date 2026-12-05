# Afreet Internal Testing automation

This is a separate channel from **Closed Testing / Early Access**. Closed Testing uses the Google Groups API, the `request-early-access` function and the `early_access_*` tables. None of those are changed or used here.

```
website form ─► request-internal-testing ─► internal_testing_requests (pending)
                       │ repository_dispatch (optional)          ▲
                       ▼                                         │ verified results only
GitHub Actions "Internal Testing sync" ─► internal-testing-worker (lock, claim, report, opt-in email)
        │
        └─► Playwright ─► Play Console ▸ Internal testing ▸ Testers ▸ <your email list>
               read list → add/remove only the changed addresses → save → reload → re-read → verify
```

* Testers are marked **invited** only after the saved list has been read back from Play Console and the address is in it. The opt-in email is sent only after that check. The customer still has to tap **Accept invite** on Google Play before they can install.
* Existing entries are never rewritten. Addresses you added by hand in Play Console, and protected (VIP) testers, are never removed. If an existing entry disappears after a save, the worker puts it back once. If it's still missing, the run stops with `list_integrity`.
* The list never goes above `capacity` (max 100). Sign-ups that don't fit wait in the queue.
* Expired testers (30 days by default, configurable) are removed from **this list only**. Removing a tester doesn't uninstall the app or revoke a copy they already installed.
* If Google shows a sign-in page, 2-Step Verification, "Verify it's you" or a CAPTCHA, the run stops with `needs_reauth`. Claimed work goes back to the queue, the workflow is marked failed (GitHub emails you), and the dashboard shows it. Nothing is bypassed.
* Only one run edits the list at a time. The workflow `concurrency` group and a database lease lock both enforce this.
* The repository is public, so logs contain counts and status codes only. No addresses, cookies or screenshots are logged, and no artifacts are uploaded.

## One-time setup

1. **Dedicated Google account.** Create one, for example `afreet.testing.bot@gmail.com`, and turn on 2-Step Verification. In Play Console, go to **Users and permissions** and invite it with app access for Afreet and only **Release > Manage testing tracks** (or the closest testers-only permission). Don't give it financial, admin or release-to-production rights.
2. **Email list.** In **Testing > Internal testing > Testers**, create an email list (for example `Afreet internal (automated)`), tick it for the track, and save. Copy the opt-in link ("Copy link"). Copy the page URL from the browser too.
3. **Supabase.** Run `supabase/migrations/20261204_internal_testing.sql` in the SQL editor (only that file). Fill in `supabase/functions/internal_testing.env` from the `.example` file, then:
   ```
   supabase secrets set --env-file supabase/functions/internal_testing.env
   supabase functions deploy request-internal-testing --no-verify-jwt
   supabase functions deploy internal-testing-worker --no-verify-jwt
   supabase functions deploy internal-testing-admin --no-verify-jwt
   ```
4. **Save the Play Console session** (on your PC, signed in as the dedicated account):
   ```
   cd automation/internal-testing && npm ci
   $env:PLAY_CONSOLE_TESTERS_URL = "<Testers page URL>"     # PowerShell
   npm run login
   ```
   Complete the sign-in, including 2-Step Verification, in the browser window. The session is saved to `%USERPROFILE%\afreet-play-session.b64`. Store it as a GitHub secret and **delete the file**.
5. **GitHub secrets** (repository settings > Secrets and variables > Actions):
   `INTERNAL_TESTING_WORKER_URL` (`https://<ref>.supabase.co/functions/v1/internal-testing-worker`), `INTERNAL_TESTING_WORKER_TOKEN`, `PLAY_CONSOLE_TESTERS_URL`, `PLAY_INTERNAL_LIST_NAME`, `PLAY_CONSOLE_STORAGE_STATE`.
6. **Dry run first.** Actions > Internal Testing sync > Run workflow > `dry-run`. It reads the list and plans without changing anything. Check that the log shows `planned` with the right `list_size`. You can also run it locally with a visible browser: `$env:HEADED="1"; $env:DEBUG_SCREENSHOTS_DIR="."; npm run dry-run` (PowerShell, with the worker secrets set as env vars) (screenshots are only taken locally, never in CI).
7. **Website.** Add `INTERNAL_TESTING_ENDPOINT` to the site's `.env` and rebuild. The section stays hidden until it is set. Admin dashboard: `https://mnazmy200.github.io/afreetcarplayshowcase/internal-testing-admin.html` (connect with the function URL and `INTERNAL_TESTING_ADMIN_TOKEN`).

## When it stops

| Dashboard / workflow says | Do this |
|---|---|
| `needs_reauth` | You get one alert email. Admin Panel > Google Session Management > **Re-authenticate Google** (paired PC agent, see `session-management.md`). Manual fallback: `renew-session.md`. Requests wait in the queue and continue automatically. |
| `ui_changed` | Google changed Play Console. Run a headed dry run locally and fix the selectors in `src/play_console.ts` (`SEL`). |
| `list_integrity` | Check the list in Play Console by hand. Restore any missing address, then run the workflow again. |
| failed requests | They retry automatically with back-off (5, 10, 20 min… up to 6 h, 5 attempts). After that, use **Retry** in the dashboard. |

## Tests

`npm test` (worker: merge, preservation, capacity, verification, lock, MFA stop, retry). Backend tests run with `npm test` in `C:\dev\afreet_carplay\supabase\tests`.
