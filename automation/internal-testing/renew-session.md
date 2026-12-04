# Renewing the Play Console session (when the dashboard says NEEDS SIGN-IN)

Google refuses sign-in inside an automation-controlled browser, so the session is created in plain Chrome
with a separate profile that holds ONLY the dedicated testing account (nazmynazmy2006@gmail.com).

PowerShell:

```
# 1. Sign in by hand (plain Chrome, separate profile; your everyday Chrome is not touched)
& "C:\Program Files\Google\Chrome\Application\chrome.exe" --user-data-dir="$env:USERPROFILE\afreet-play-profile" --no-first-run "https://play.google.com/console/u/0/developers/6772065767713344178/app/4975951858878774601/tracks/internal-testing?tab=testers"
#    sign in as the dedicated account only, open the Testers tab, then CLOSE that window

# 2. Export + check (refuses if another account is signed in to the profile, or on a permission screen)
cd automation\internal-testing
$env:PROFILE_DIR = "$env:USERPROFILE\afreet-play-profile"
$env:PLAY_CONSOLE_TESTERS_URL = "https://play.google.com/console/u/0/developers/6772065767713344178/app/4975951858878774601/tracks/internal-testing?tab=testers"
$env:EXPECTED_ACCOUNT = "nazmynazmy2006@gmail.com"
$env:PLAY_INTERNAL_LIST_NAME = "Afreet-Internal-Testers"
node src/main.ts export-profile

# 3. Store it, then delete the file
gh secret set PLAY_CONSOLE_STORAGE_STATE -R mnazmy200/afreetcarplayshowcase < "$env:USERPROFILE\afreet-play-session.b64"
Remove-Item "$env:USERPROFILE\afreet-play-session.b64", "$env:USERPROFILE\afreet-play-testers-url.txt"

# 4. Check: Actions > Internal Testing sync > Run workflow > dry-run
```
