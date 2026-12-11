# Rep Rank P3 integration and verification

**December 8, 2026 · CS 3354, Section 003, Team 3**

The local integration branch is `p3/integration`. App revision `1503a4f0e1cfee0845293b2d238ca4c37c28d062` passed the checks below using Flutter 3.50.1 and Dart 3.14.0 on macOS ARM64. Use the app revision and environment when citing this run in §4, §5.2 and Appendix B. GitHub's integration branch and main were untouched.

## §3.2 and §3.3 — Delivered components and integration choices

| Input | Live state checked on December 8 | Integration outcome |
| --- | --- | --- |
| [#34](https://github.com/AkshayaKomaragiri/software-engineering-project/pull/34) | Merged into `dev/supabase-backend` at `86f43ef` | Kept authenticated navigation and Android Back handling from that base. |
| [#36](https://github.com/AkshayaKomaragiri/software-engineering-project/pull/36) | Open and mergeable at `e3c6e2d` | Kept the exact uploaded-`SyncRecord` acknowledgment with account ownership and revision/payload comparison. Read each pending record and its set data in the same SQLite transaction. |
| [#37](https://github.com/AkshayaKomaragiri/software-engineering-project/pull/37) | Open and mergeable at `03e6fa8` | Wired logging, History, previous performance and weekly goals to the shared persistent adapter. |
| [#39](https://github.com/AkshayaKomaragiri/software-engineering-project/pull/39) | Open with conflicts at `09ff389` | Kept the integrated Progress screen and its History-based formula, the debug draft policy and privacy receipt migration. |
| [#40](https://github.com/AkshayaKomaragiri/software-engineering-project/pull/40) | Open and mergeable at `e7f241e`, targeting `dev/p3-sync-anshika` | Kept per-account SQLite CRUD, settings and lifecycle. The shared adapter gives logging and sync access to one database. The parallel Progress implementation was removed. |

The private Flutter shell opens resources only for the active account. `buildWorkoutServices` attaches one sync service. Scope cleanup drains sync before closing the SQLite database. Account deletion has a file purge callback and remains disabled pending U-7/T-5. The canonical entry point is `rep_rank/lib/main.dart`.

## §4 — Observed test and quality results

| Check | Result | Evidence |
| --- | --- | --- |
| Static analysis | Pass, zero issues | `analyze.log` |
| Default Flutter unit and widget suite | 113 passed, zero failed, one opt-in provider case skipped | `flutter-test.log` |
| SQLite and sync subset | 24 passed, included in the 113 above | `sqlite-sync.log` |
| Opt-in real Supabase suite | One case passed separately. The case covers authentication, token expiry, cross-account visibility, workout reopen, same-account sync through two real SQLite stores, edit propagation and deletion propagation. The backend was disposable. | `provider-test.log` |
| Line coverage | 2,228 of 3,028 lines recorded by LCOV, 73.58%. Default suite only. | `lcov.info` |
| QR-03 complexity | 733 functions checked, maximum 10 against limit 10 | `complexity.log` |
| Test oracle strength | Unmeasured | No mutation run |
| Android debug APK and emulator | Blocked on this Mac. The Android SDK license prompt prevented platform installation. Flutter then reported that it could not locate an Android SDK. No APK, emulator screenshots or end-to-end result were produced. | `android-build.log` |
| Combined GitHub Actions | Pending a shared candidate | Earlier per-PR runs have their own commit scope. |

The first combined run exposed obsolete acknowledgment calls and a macOS test factory initialization failure. Both were corrected and rerun. Existing regression cases now use production SQLite CRUD to set up the uploaded snapshot. A previously installed legacy `reprank.db` created by a component-only build requires a separate migration check. The candidate uses account-specific filenames. Web, iOS, release signing, production privacy approval, QR-02 cold-start, QR-04 orientation and QR-05 touch targets remain outside the recorded result.

## §5.2 — Requirements traceability

Requirement IDs and expected behavior match [P2 Team 3 Final, §3.1](https://github.com/AkshayaKomaragiri/software-engineering-project/blob/6cd99b96b5dca02332951a792137c197e63657ae/P2%20Team%203-Final.pdf).

| Req. | Design and implementation | Evidence | Status |
| --- | --- | --- | --- |
| FR-01, FR-03, FR-10 | Logging and exercise catalog. `RepRankWorkoutLoggingService`, `ExerciseCatalog` | Logging and catalog suites. `T-INT-UI-01` exercises the widget flow with test adapters. | Automated pass. Android workflow pending. |
| FR-02 | Account-scoped History. `SqliteWorkoutStore`, `SqliteWorkoutRecords` | `T-STORE-01` SQLite reopen. The local-provider case also verifies an offline save reopened from SQLite. | Partial. Android process restart pending. |
| FR-04 | Daily best estimates from History. `exercise_progress.dart`, `ui/screens/progress_screen.dart` | Formula and invalid-input tests. Widget test checks the daily best and refresh after deletion. | Partial. Three-date Android acceptance pending. |
| FR-05 | Weekly goal and per-account settings. `RepRankWeeklyGoalService` | Goal suite and `T-STORE-07` settings persistence. | Automated pass. Android setting/reopen pending. |
| FR-07, FR-08, CON-02 | Supabase Auth, private routes and scoped resources. `auth_gate.dart`, `account_scope_storage.dart` | Real provider checks, scope switch widget test and account database isolation. | Partial. Integrated Android sign-in, privacy and account switching pending. |
| FR-09 | Local-first sync, ADR-02/03. `SupabaseCloudWorkoutRecords`, `SqliteSyncLocalStore.markSynced()` | `T-SYNC-02`, `T-STORE-08`, the in-flight edit regression, and a real local Supabase round trip through two separate SQLite stores. | Partial. Transfer between Android emulators pending. |
| FR-06 | Leaderboard | P2 priority WON’T | Outside scope. |

### December 10 traceability update

The table above preserves the scope of the original macOS integration run. The [final testing inventory](final-testing.md) includes later Android and provider evidence. For FR-02, T03 verifies offline reopen. For FR-09, T06 verifies same-account online transfer. T07 is partial for FR-02, FR-09 and ADR-02. Offline persistence and manual upload recovery passed, while automatic retry after reconnect failed in the reproduced sequence. T08 passes at the RPC replay boundary. T14 is partial because real two-emulator convergence covered one reconnect order. See the [reconnect finding](sync-reconnect-finding.md) for remaining verification.

## Appendix B — Run the candidate

The portable Git bundle contains the same candidate and its history. Clone it into a new folder, or use the existing isolated workspace copy. In the app directory:

```sh
flutter pub get
flutter analyze --no-pub
flutter test --no-pub --coverage --reporter expanded
dart run tool/complexity.dart --max 10 lib
```

For the opt-in provider suite, use a disposable Supabase CLI project with these checked-in migrations. Configure its API at `http://127.0.0.1:55321`, JWT expiry at 60 seconds and email confirmations off. Supply the local public key as the `REP_RANK_PROVIDER_PUBLIC_KEY` environment variable and the loopback API URL as `REP_RANK_PROVIDER_URL`. Run `flutter test --no-pub --reporter expanded test/local_provider/local_auth_test.dart`. Allow about two minutes for token expiry. For Android rehearsal, keep the usual longer JWT expiry so the offline test exercises cached storage with a valid session.

On an Android SDK host with Java 17, API 36 and a configured emulator, start an approved disposable Supabase backend and apply the checked-in migrations. Create a private local JSON config using the following public values:

```json
{
  "SUPABASE_URL": "http://10.0.2.2:55321",
  "SUPABASE_ANON_KEY": "<local publishable or anon key>",
  "SUPABASE_AUTH_REDIRECT_URL": "reprank-dev://auth/callback"
}
```

Allowlist the callback if exercising confirmation or recovery. Keep credentials out of the recorded screen and use synthetic accounts. From `rep_rank/`:

```sh
flutter build apk --debug --target=lib/main.dart --dart-define-from-file=/absolute/path/to/local-public.json
flutter devices
adb -s emulator-5554 install -r build/app/outputs/flutter-apk/app-debug.apk
adb -s emulator-5554 shell am start -W -n com.example.rep_rank/.MainActivity
```

## §7 — Android recording and acceptance checklist

| Step | Expected observation | Evidence to capture |
| --- | --- | --- |
| Sign in as A, accept draft privacy | Private navigation opens after acceptance. Back does not expose a signed-out screen while signed in. | Login or privacy screenshot with credentials hidden. |
| Search Bench Press | Matching exercise and prior performance if seeded. | Record screen with prior result. |
| Go offline and save 135 lb, 3 sets, 10 reps | Save succeeds while the backend is unreachable. | Record confirmation and offline state. |
| Force-stop and relaunch while offline | History contains the same date, weight, sets and reps. Keep a valid cached session. | History screenshot after restart. |
| Open Progress | The estimate for the demo entry is 180 lb. For full FR-04, check three distinct dates and calculate all three expected points. | Chart screenshot with dates and units. |
| Restore connectivity and sync | Another emulator signed in as A receives the same workout. Edit then delete the entry and verify both changes after syncing each emulator. | Before/after history and sync status from both emulators. |
| Sign out, sign in as B, then return to A | B cannot see A’s entries or weekly goal. Returning to A restores A’s own settings and current history. | Redacted account-switch evidence. |

The revised presentation keeps the ten-slide structure and a 3:40 app walkthrough. Add the final Android screenshots and commit-matched CI evidence when available. Fill the six individual contribution rows with each member’s own account, evidence link and a technical challenge they can explain. Use the rubric summary captured in the existing deck to check the end-to-end demonstration, traceability, limitations, individual understanding and timing. Use the official guide and report template to confirm submission details.

## §9 — AI assistance entry for team review

Codex assisted with PR integration, conflict resolution, automated verification, the evidence summary and presentation edits on December 8. Team members should record which changes and results they reviewed and describe their own technical contributions in §8.
