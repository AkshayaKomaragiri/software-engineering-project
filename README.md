# Rep Rank

Rep Rank is a mobile fitness tracking application developed by Team 3 for CS 3354 Software Engineering, Fall 2026.

## Project Features
- Exercise searching
- Workout logging
- Workout history
- Exercise progress graphs
- User authentication
- Cross-device workout records

## Quick start for the P3 Android build

### 1. Install the tools and check out the submission

- Git and Flutter **3.50.1** (bundled Dart **3.14.0**).
- Android Studio with its bundled **Java 21**, Android SDK and platform-tools, and a bootable Android Virtual Device (AVD). The tested Windows setup used Android SDK/build-tools **36.1.0** and an **x86_64 Android 17 (API 37)** emulator. Complete any Android license prompts shown by `flutter doctor`.
- VS Code with the Flutter extension (which installs the Dart extension), if using the editor.

These PowerShell commands select the tested P3 release-candidate revision. If the final submission provides a different tagged revision or commit, use the exact reference specified there.

```powershell
git clone https://github.com/AkshayaKomaragiri/software-engineering-project.git
Set-Location software-engineering-project
git switch --detach 1fa3336268ec856d50d225f7cee70255c52936c1
git rev-parse HEAD
flutter doctor
```

In VS Code, open **`rep_rank/`**, the folder containing `pubspec.yaml`.

### 2. Choose a backend

**Hosted Supabase (everyday use).** The team project URL is `https://igbxrtgvtncafwwintss.supabase.co`. Get its public `sb_publishable_…` key from the Supabase Dashboard **Connect** dialog or from the team, and ask for an approved existing synthetic account. This path needs no Docker or Supabase CLI.

Read-only checks verified hosted Auth health and the availability of the exercise and privacy-receipt API resources. Hosted authenticated workflows and privacy-receipt policies remain **unverified**. The migration history lists five of the six candidate migrations through `20261203180000_atomic_sync_upload`. The API recognizes the privacy-receipt table and its expected columns, but the history has no entry for `20261205000000_add_privacy_receipts`. Use the local fallback for a reproducible clean-clone or full workout check while the team reconciles the hosted history. [Supabase API key guide](https://supabase.com/docs/guides/api/api-keys)

**Local fallback (isolated testing).** This path uses Docker Desktop or a compatible engine, Node.js **20+** for `npx`, and Supabase CLI **3.4.0**. The P3 Windows setup used Docker Engine **29.6.1** and the checked-in configuration uses PostgreSQL **17**. Start Docker and run the following at the repository root:

```powershell
npx.cmd --yes supabase@3.4.0 start
npx.cmd --yes supabase@3.4.0 status
npx.cmd --yes supabase@3.4.0 migration list
```

On a new stack, `start` uses the checked-in `supabase/config.toml` and applies the six SQL migrations in `supabase/migrations/`. With CLI 3.4.0, `migration list` targets the local stack by default. The exercise catalog rows are included in a migration. The repository supplies no seed file or pre-created demo account. If the CLI warns that `supabase/seed.sql` is missing, check whether startup otherwise completed and all six migrations are recorded. On macOS or Linux, use `npx` in place of `npx.cmd`. [Supabase local workflow](https://supabase.com/docs/guides/local-development/cli-workflows)

The standard API runs at **`http://127.0.0.1:54321`** on the computer and **`http://10.0.2.2:54321`** from a standard Android Studio emulator. Studio is available on host port **54323**. The P3 rehearsal APK used a separate disposable backend on **55321**. Use **54321** here and run from source.

### 3. Configure and run the app

From the repository root:

```powershell
Set-Location rep_rank
if (-not (Test-Path .env)) { Copy-Item .env.example .env }
git check-ignore -- .env
flutter pub get
```

In `rep_rank/.env`, set these unquoted values for hosted use. The app's existing `SUPABASE_ANON_KEY` setting accepts the publishable key. For local use, set the URL to `http://10.0.2.2:54321` and use the local publishable or legacy anon key from `supabase status`. Hosted email signup requires confirmation. Leave the optional redirect blank for password sign-in with an existing confirmed account. Keep privileged keys and account passwords out of the app config.

```dotenv
SUPABASE_URL=https://igbxrtgvtncafwwintss.supabase.co
SUPABASE_ANON_KEY=<project publishable key>
```

Start an AVD in Android Studio **Device Manager**. From `rep_rank/`, run `flutter devices` and then `flutter run -d <device-id>` using the listed Android ID, or select the device in VS Code and press **F5**. On hosted Supabase, sign in with the team's approved existing synthetic account and coordinate any test writes with the project owner. On a fresh local stack, register a synthetic account in the app with a unique test email (for example, `rep-rank-review@example.com`) and a privately chosen password of at least eight characters. Local email confirmation is disabled. Sign in and accept the draft privacy notice to enter the debug workout screens.

For later hosted sessions, boot the emulator and run Flutter again. With the local fallback, start Docker and the existing stack first. Press **r** for hot reload and **q** to quit in the Flutter terminal. In VS Code, use **Flutter: Hot Reload** or **Shift+F5** to stop debugging. Stop and relaunch after changing `.env`.

### Common setup errors

| Symptom | Check |
| --- | --- |
| Flutter or ADB missing | Add Flutter's `bin` and the Android SDK's `platform-tools` to PATH, reopen the terminal, and run `flutter doctor`. |
| Windows plugin symlink error | Enable Windows Developer Mode and reopen the terminal. |
| No emulator or device offline | Start the AVD in Device Manager, wait for Android to boot, then run `flutter devices`. Select its exact device ID. |
| Supabase setup message, login timeout, or connection refused | Check the ignored `.env`, use the matching public key for the URL, restart Flutter, and verify local Auth at `http://127.0.0.1:54321/auth/v1/health`. Android emulator traffic uses `10.0.2.2`. |
| Local stack reports a port conflict | Check for another service already using the configured ports. Resolve the conflict before starting the stack. Keep existing project data and volumes intact. |
| Login succeeds but workout or privacy tables are missing | Confirm all six migrations on the backend the app is actually using. On a team-hosted project, contact its owner. |

### Appendix B independent clean-clone check

Ask a teammate who did not prepare this setup to use a fresh clone and a fresh local Supabase instance on their own machine, with no existing `.env`, demo APK, database snapshot, or rehearsal credentials. Give them the proposed README and the submission SHA. Have them follow the quick start as written and record:

1. Date/time, reviewer, OS, exact Git SHA, Flutter/Dart, Android emulator/API, Docker and Supabase CLI versions.
2. Backend health, six applied migrations, `flutter pub get`, and successful source launch. Keep only credential-free excerpts and screenshots.
3. Synthetic registration/login, draft privacy acceptance, exercise search, one workout save, and the matching entry in History after closing and relaunching the app. Record expected and observed outcomes with a screenshot reference.
4. Any manual intervention, exact failing command and error, or skipped step. Mark the result **PASS**, **PARTIAL**, or **FAIL** and attach the reviewer’s dated evidence to Appendix B. Record hosted setup separately if it was exercised.

## Team Documentation
Project requirements and planning are documented in the team's P1 Proposal and Requirements document.
