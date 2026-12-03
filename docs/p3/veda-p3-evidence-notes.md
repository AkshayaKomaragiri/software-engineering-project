# Rep Rank P3 commands and reflection notes

These notes support Veda's [submission drafts](veda-p3-submission-drafts.md). They preserve historical commands and observed results. Run counts are scoped to the named run and should not be added together. This documentation task did not rerun them.

## Reproduction and evidence

Use the authentication worktree at the cited commit and a disposable provider. Keep public-client configuration in a temporary file outside the repository. Use synthetic accounts. The two local projects used Supabase CLI 3.4.0 and Docker Desktop Linux engine 29.6.1. The host was Windows 11 x64 with Flutter 3.50.1 and Dart 3.14.0. Android runtime verification here is scoped to Android 17 API 37 x86_64 on emulator-5554.

### Flutter suites and local provider

From the auth worktree's rep_rank directory:

~~~powershell
flutter pub get
flutter analyze --no-pub
flutter test --no-pub --reporter expanded
flutter test --no-pub --coverage --branch-coverage --reporter expanded
~~~

- Initial default run: 28 passed, 0 failed, with one opt-in provider suite skipped. Updated regression run at 0301a9a: 29 passed, 0 failed. Historical coverage for the scoped run: 412/458 lines and 189/225 branch records. The 29 default tests had behavior assertions. No mutation score recorded.
- Deletion round at eae8f6a: 40 passed, 0 failed, including 11 deletion regressions, with the opt-in provider suite skipped. No project-wide coverage claim follows from those results.
- Historical notes prototype cases are preserved in dev/spike/flutter_supabase_sync/test/t09_auth_widget_test.dart (15c3c8a) and dev/spike/flutter_supabase_sync/test/sqlite_persistence_test.dart (219a777). They exercise two sign-in cases and one SQLite notes case. They do not contribute to the 40-test count or close T03 for workouts.

Start the chosen copied configuration from its disposable project directory. Use the confirmation-off project on 55321 first, then the confirmation-on project on 55421, with Mailpit on 55424 and the exact SDK test callback at http://127.0.0.1:55425/auth/callback. Both local projects used a 60-second JWT expiration for the verification. Use the public client key supplied by the local project, not an admin key.

~~~powershell
npx.cmd --yes supabase@3.4.0 start -x studio,imgproxy,storage-api,realtime,edge-runtime,logflare,vector,supavisor
# In rep_rank/, point the runner at the first disposable project.
$env:REP_RANK_PROVIDER_PUBLIC_KEY = $localPublicKey
$env:REP_RANK_PROVIDER_URL = 'http://127.0.0.1:55321'
Remove-Item Env:REP_RANK_CONFIRMATION -ErrorAction SilentlyContinue
flutter test --no-pub --reporter expanded test/local_provider/local_auth_test.dart
# Switch to the second disposable project and its public key if different.
$env:REP_RANK_PROVIDER_PUBLIC_KEY = $confirmationPublicKey
$env:REP_RANK_PROVIDER_URL = 'http://127.0.0.1:55421'
$env:REP_RANK_CONFIRMATION = '1'
flutter test --no-pub --reporter expanded test/local_provider/local_auth_test.dart
~~~

Each provider variant passed one case. Confirmation-off reported HTTP 200 for one owned row with the valid token and 401 for malformed and expired tokens. B's SELECT returned zero matching rows; its cross-owner INSERT was rejected with SQLSTATE 42501. A retained one matching row. Confirmation-on delivered signup and reset email and exchanged codes through the real SDK, and the old password failed after rotation. OS dispatch was verified later on Android. [Expanded auth evidence](https://github.com/AkshayaKomaragiri/software-engineering-project/blob/6f8b0af/docs/p3/veda-auth-evidence.md)

### Database assertions and endpoint scenarios

From the auth repository root:

~~~powershell
Get-Content -Raw supabase/tests/database/workout_rls.test.sql |
    docker exec -i supabase_db_rep-rank-verify-dbda7af psql -X -qAt -v ON_ERROR_STOP=1 -U postgres -d postgres
node --test supabase/tests/account_deletion_local.mjs
~~~

The first command returned TAP 1..65, 65 ok, 0 not ok, exit 0. Transaction-scoped synthetic fixtures rolled back. Owner controls, anonymous access, cross-account reads/writes, child ownership, the registration trigger and catalog behavior were exercised on the actual six-table schema.

For the second command use a separate terminal in the disposable 55321 project after applying the additive receipt migration and copying the recorded Edge Function. Serve it with the command below. Set REP_RANK_ACCOUNT_DELETION_ENABLED=true only in the disposable server environment file, then give the Node runner the project's public key as REP_RANK_PROVIDER_PUBLIC_KEY. Stop the local runtime afterward.

~~~powershell
npx.cmd --yes supabase@3.4.0 functions serve delete-my-account --no-verify-jwt --env-file $localDeletionEnv
~~~

Five endpoint subtests passed, zero failed. Node reported six because it also counted the parent. The scenarios covered caller-only cascade, unauthorized/wrong proof rejection, isolation, receipt reconciliation and stale-token denial. The Android fixture separately checked cleanup of the target receipt, session and synthetic file and preservation of a second account. [Deletion commands and scope](https://github.com/AkshayaKomaragiri/software-engineering-project/blob/eae8f6a/docs/p3/account-deletion-implementation.md)

### Supplementary Windows

Use the 55321 loopback provider in a temporary public-client config. Run from rep_rank:

~~~powershell
flutter build windows --no-pub
flutter test -d windows "--dart-define-from-file=$localPublicConfig" integration_test/windows_auth_test.dart --reporter expanded
foreach ($phase in @('persist','resume','signed-out')) {
    flutter test -d windows "--dart-define-from-file=$localPublicConfig" "--dart-define=REP_RANK_RESTART_FIXTURE=$fixtureId" "--dart-define=REP_RANK_RESTART_PHASE=$phase" integration_test/windows_auth_test.dart --reporter expanded
}
~~~

The native harness uses Flutter test input, a real provider and native preferences. Reuse one unique fixture ID across the three sequential processes. The full harness and all three phases passed. The separate production build opened the sign-in screen. Windows OS recovery routing and Windows deletion were outside this evidence. [Windows runtime evidence](https://github.com/AkshayaKomaragiri/software-engineering-project/blob/0301a9a/rep_rank/integration_test/windows_auth_test.dart) · [Run summary](https://github.com/AkshayaKomaragiri/software-engineering-project/blob/6f8b0af/docs/p3/native-auth-verification.md)

### Android debug, release mode and isolated privacy/deletion

For debug registration and sign-in use http://10.0.2.2:55321. Use http://10.0.2.2:55421 for debug mail and allowlist reprank-dev://auth/callback on that confirmation project. Use a temporary public-client define file per config. Build the app from rep_rank, launch it and submit a synthetic mail address in the relevant flow before invoking the mail helper.

~~~powershell
$adb = Join-Path $env:LOCALAPPDATA 'Android/Sdk/platform-tools/adb.exe'
$pkg = 'com.example.rep_rank'
flutter devices
flutter build apk --debug --no-pub --target-platform android-x64 --target=lib/main.dart "--dart-define-from-file=$defines"
& $adb -s emulator-5554 install -r build/app/outputs/flutter-apk/app-debug.apk
& $adb -s emulator-5554 shell am start -W -n "$pkg/.MainActivity"
& $adb -s emulator-5554 shell cmd package resolve-activity --brief -a android.intent.action.VIEW -c android.intent.category.BROWSABLE -d 'reprank-dev://auth/callback'
.\tool\android_deliver_local_callback.ps1 -Email $fixtureEmail -Type signup
.\tool\android_deliver_local_callback.ps1 -Email $fixtureEmail -Type recovery -ColdStart
& $adb -s emulator-5554 shell pidof $pkg
& $adb -s emulator-5554 shell am force-stop $pkg
& $adb -s emulator-5554 shell am start -W -n "$pkg/.MainActivity"
& $adb -s emulator-5554 shell pidof $pkg
~~~

The release-mode build used the production entry point, development signing, and the disposable HTTPS callback https://rep-rank-callback.invalid/auth/callback. Use that exact redirect in the local provider's allowlist and the release define JSON. The API URL in that JSON is http://127.0.0.1:55421 via Android 17 ADB loopback reverse.

~~~powershell
flutter build apk --release --target-platform android-x64 "--dart-define-from-file=$releaseDefines"
& $adb -s emulator-5554 reverse tcp:55421 tcp:55421
& $adb -s emulator-5554 install -r build/app/outputs/flutter-apk/app-release.apk
& $adb -s emulator-5554 shell pm get-app-links $pkg
& $adb -s emulator-5554 shell cmd package resolve-activity --brief -a android.intent.action.VIEW -c android.intent.category.BROWSABLE -p $pkg -d 'https://rep-rank-callback.invalid/auth/callback'
& $adb -s emulator-5554 shell am start -W -n "$pkg/.MainActivity"
.\tool\android_deliver_local_callback.ps1 -Email $fixtureEmail -Type signup -ReleaseFixture
.\tool\android_deliver_local_callback.ps1 -Email $fixtureEmail -Type recovery -ColdStart -ReleaseFixture
& $adb -s emulator-5554 shell pidof $pkg
& $adb -s emulator-5554 shell am force-stop $pkg
& $adb -s emulator-5554 shell am start -W -n "$pkg/.MainActivity"
& $adb -s emulator-5554 shell pidof $pkg
& $adb -s emulator-5554 reverse --remove tcp:55421
~~~

The exact URL reached MainActivity through a package-scoped implicit intent. Different host, longer path and debug scheme returned no match in that package. Production Digital Asset Links remained unverified. The real mail recovery flow reported a cold launch and remained in recovery after PIDs changed from 13432 to 13513. Old password rejected; replacement accepted. [Android debug commands/screenshots](https://github.com/AkshayaKomaragiri/software-engineering-project/blob/badf965/docs/p3/android-auth-verification.md) · [Release-mode commands/screenshots](https://github.com/AkshayaKomaragiri/software-engineering-project/blob/6f8b0af/docs/p3/android-release-auth-verification.md)

Use an isolated fixture config with a unique REP_RANK_ANDROID_FIXTURE_ID and REP_RANK_ANDROID_DELETION_FIXTURE=true, and activate deletion only on the disposable environment as above. Production deletion stays disabled.

~~~powershell
flutter build apk --debug --no-pub --target-platform android-x64 --target=integration_test/android_auth_fixture.dart "--dart-define-from-file=$fixtureDefines"
& $adb -s emulator-5554 install -r build/app/outputs/flutter-apk/app-debug.apk
& $adb -s emulator-5554 shell am start -W -n "$pkg/.MainActivity"
& $adb -s emulator-5554 logcat -d -s flutter:I | Select-String 'ANDROID_AUTH_FIXTURE:'
~~~

In fixture A accept the synthetic policy and restart, then sign out. In fixture B accept its own policy and confirm deletion with valid password and DELETE. B is signed out and cannot sign back in. The log records closure and target receipt/file cleanup. A can still sign in with its receipt. The test did not use actual workout SQLite or sync. The local Edge runtime was stopped.

### iOS setup, simulator debug and unsigned release (Nov 30, 2026)

Authentication baseline `90e3458`, with the uncommitted iOS Debug callback registration applied for the follow-up. The Mac was an Apple Silicon MacBook (`Mac18,1`, macOS 27.2.1 build 26B7131), running Xcode 27.2 build 27B52, Flutter 3.50.1 and Dart 3.14.0. The simulator was iPhone 18 Pro on iOS 27.2. Xcode and Flutter detected the paired physical iPhone 15 on iOS 27.0.1 build 24A446.

| Scope | Observed result |
|---|---|
| Host static analysis and existing test suite | Analysis clean. The baseline had 42 passing tests. The final default suite had 43 passing tests and skipped the opt-in host provider suite. Live provider behavior was tested separately on the simulator. |
| iOS simulator, production entry point, Debug | Build and install succeeded. The app displayed [Rep Rank sign-in](evidence/ios/simulator-debug-launch.png) using a placeholder loopback configuration for the smoke check. |
| iOS simulator, Debug development URL recognition | Before the patch, iOS rejected `reprank-dev://auth/callback` with Launch Services error 115. After the patch, the built plist advertises the scheme, Flutter's built-in link handler is disabled in Debug, and iOS [offered to open the link in Rep Rank](evidence/ios/simulator-debug-callback.png). This used a URL without an email token. |
| iOS simulator, production entry point, Debug with real local Auth | A disposable registration reached the signed-in shell. Logout returned to sign-in, an incorrect password failed, and the corrected retry signed in. Workout access stayed gated by the pending team privacy policy. |
| iOS simulator, existing native fixture, Debug | The Windows-named integration fixture also ran on iOS. The full case passed registration, logout, credential retry and separate account privacy receipts using real Supabase and iOS preferences. |
| iOS simulator, Debug fixture restarts with app data retained | Three fresh app processes passed `persist`, `resume` and `signed-out`. An active session and accepted privacy receipt survived termination. A later process stayed signed out after logout. |
| iOS simulator, Debug SDK and real mail | The confirmation project delivered signup and recovery mail to Mailpit. The iOS-hosted SDK exchanged both real PKCE codes, entered recovery, rejected the old password after rotation and accepted the replacement. The probe handed the URL to the SDK directly. |
| iOS simulator, Debug production recovery restart | A production-entry wrapper used real confirmation and recovery mail and handed both URLs to the SDK. A fresh process with retained app data restored the unfinished reset screen. After reset, the old password failed and the replacement signed in. |
| iOS simulator, separate deletion fixture, Debug | The approved local function deleted one synthetic account. The fixture opened the sign-in screen, closed the account scope and cleared the target receipt and synthetic file. With app data retained through a fresh process, the deleted login failed. The second account signed in with its receipt and retained access to its synthetic workout. The test-only Edge runtime was stopped after the check. |
| Physical iPhone 15, production entry point, Debug launch | Personal Team signing installed Rep Rank. After trusting the development certificate on iOS, Flutter launched the app with the disposable primary API configuration and CoreDevice observed the Runner process. A Debug integration wrapper around `lib/main.dart` then registered a disposable account, restored the active session after app termination, signed out, rejected incorrect credentials and accepted the corrected retry. A third process stayed signed out after logout. |
| Physical iPhone 15, native Debug email callbacks (Dec 1, 2026) | Real disposable signup and recovery mail arrived in local Mailpit. The host followed each verification URL locally and passed the resulting custom-scheme PKCE URL to the running app via CoreDevice. The production UI reached the signed-in shell for confirmation and the new-password screen for recovery. CoreDevice targeted the running bundle explicitly. After terminating the app with data retained, a fresh process restored the new-password screen, completed the reset, rejected the old password and accepted the replacement. |
| Physical iPhone 15, signed Release startup (Dec 1, 2026) | Reused Personal Team signing through an external Xcode configuration. Flutter installed and launched the Release build, and CoreDevice observed its running process. This was a startup smoke test with a placeholder loopback configuration. This startup check preceded the local Release authentication probe below. |
| Physical iPhone 15, signed Release authentication (Dec 1, 2026) | A temporary signed Release entry point used the production authentication gateway and an exact-host HTTP exception over the existing phone-only relay. Registration and logout passed, incorrect credentials were rejected, corrected credentials succeeded, and final logout cleared the session. The disposable backend showed one synthetic proof workout and zero remaining sessions for the synthetic account. The Release console omitted the completion marker. The proof workout and zero remaining sessions verified the assertions. The temporary entry point was removed, regular Release was rebuilt, and the rebuilt binary was checked for the private host and probe markers. Production HTTPS was outside this check. |
| Physical iPhone 15, Debug privacy and deletion fixture (Dec 1, 2026) | Two disposable accounts each saw the test privacy gate before acceptance. The target was deleted with the test-only Edge Function. The fixture cleared its receipt and local file. After restart, the app was signed out, the deleted login was rejected, and the surviving account signed in without a new privacy prompt and retained its synthetic workout, and its local fixture file was present. Backend counts confirmed one survivor, zero target accounts and one surviving workout. The test-only function was stopped afterward. |
| iOS device Debug and Release builds | Both compiled from `lib/main.dart` without signing. The Debug build includes the development scheme and iOS local-network permission description. The Release plist omits both. The signed Debug install and launch passed separately. |

Run from `rep_rank/`. The placeholder below is used for compilation and launch smoke only.

```sh
flutter doctor -v
flutter pub get
flutter analyze --no-pub
flutter test --no-pub --reporter expanded
flutter build ios --simulator --debug --no-pub --target=lib/main.dart \
  --dart-define=SUPABASE_URL=http://127.0.0.1:55321 \
  --dart-define=SUPABASE_ANON_KEY=sb_publishable_local_smoke_only
xcrun simctl install booted build/ios/iphonesimulator/Runner.app
xcrun simctl launch booted com.example.repRank
xcrun simctl openurl booted 'reprank-dev://auth/callback'
flutter run -d "$IPHONE_ID" --debug --no-resident --no-pub --target=lib/main.dart \
  --dart-define-from-file="$PHONE_PRIMARY_PUBLIC_DEFINES"
flutter build ios --debug --no-codesign --no-pub --target=lib/main.dart \
  --dart-define-from-file="$PHONE_PRIMARY_PUBLIC_DEFINES"
flutter build ios --release --no-codesign --no-pub --target=lib/main.dart \
  --dart-define=SUPABASE_URL=http://127.0.0.1:55321 \
  --dart-define=SUPABASE_ANON_KEY=sb_publishable_local_smoke_only
```

For the Debug callback build, use port 55421 and add `--dart-define=SUPABASE_AUTH_REDIRECT_URL=reprank-dev://auth/callback`. The private simulator stacks used the checked-in migrations and Supabase CLI 3.4.0 with Docker Desktop engine 29.10.1. The initial Docker startup reported wildcard port publication despite the bridge setting. The stacks were stopped before synthetic accounts were created. The replacement containers ran on separate bridges with explicit loopback bindings for both APIs, Postgres and Mailpit. Only the approved, temporary physical-device API relay listened on the Mac's private address. A request from a source other than the phone was rejected.

Run the native privacy fixture with the primary public-client define file. `--no-uninstall` is required when comparing distinct simulator processes while retaining app data. Flutter's default uninstall behavior removed the fixture's app data during the initial restart attempt.

```sh
flutter test -d "$SIMULATOR_ID" --no-pub --no-uninstall \
  --dart-define-from-file="$PRIMARY_PUBLIC_DEFINES" \
  integration_test/windows_auth_test.dart --reporter expanded

# Repeat once for each phase, keeping FIXTURE_ID the same.
xcrun simctl terminate "$SIMULATOR_ID" com.example.repRank
flutter test -d "$SIMULATOR_ID" --no-pub --no-uninstall \
  --dart-define-from-file="$PRIMARY_PUBLIC_DEFINES" \
  --dart-define=REP_RANK_RESTART_PHASE="$PHASE" \
  --dart-define=REP_RANK_RESTART_FIXTURE="$FIXTURE_ID" \
  integration_test/windows_auth_test.dart --reporter expanded
```

The production, mail and deletion probes used temporary integration wrappers around the existing production entry point, mail helper and disposable deletion fixture. The simulator target was selected with `flutter test -d "$SIMULATOR_ID" --no-pub --no-uninstall --reporter expanded`. Use separate public define files for the two local projects. The deletion probe enabled the server flag only in the primary local Edge runtime and imported the existing deletion fixture with its iOS simulator loopback guard. SDK code exchange and the OS scheme prompt were tested independently. Production Universal Links and Release authentication over production HTTPS remain unverified. The physical privacy and deletion checks used synthetic fixture data. Integrated workout, privacy policy, SQLite purge and sync teardown remain outside this smoke check.

## Factual prompts for Veda's own §8 entry

| Evidence-backed example | What can be verified | Question to answer personally |
|---|---|---|
| Account-switch timing | The initial assertion sampled before a queued rebuild. The final widget assertion advances the frame while cleanup is suspended and checks that private content is absent. Auth evidence and T-AUTH-27 at 0301a9a. | What did the corrected test teach you about observing an asynchronous UI state? |
| Debug vs. release callback | No Android activity resolved the debug scheme before dac5035. A true cold-launch test then delivered recovery and proved unfinished recovery could survive restart. Release App Links at 6f8b0af separate exact native filter matching from final domain verification. | Which verification step changed how you evaluate evidence from a successful SDK-only test? |
| Conditional deletion and data boundaries | Cloud removal, receipt reconciliation and Android synthetic cleanup passed. The production toggle remained disabled and the real teammate cleanup callbacks were left as integration points. Commits fbcd61d, 69664bd, eae8f6a and badf965. | How did an approval or ownership boundary shape what you built and what you could claim? |
| Independent oracles | The workout fixtures calculate three independent daily estimated 1RM results and leave equal-timestamp conflict behavior unspecified. PR #25 at f4ebbd1 and ac04a0e. | How did you preserve a useful test oracle without assuming the implementation or deciding an unresolved rule? |


The [deletion follow-up](https://github.com/AkshayaKomaragiri/software-engineering-project/blob/90e3458/docs/p3/account-deletion-implementation.md) records commit 7003b38, the exact targeted Flutter command (13 passed, zero failed; analysis clean), real SQLite and simulated sync ordering, and Android restart with application data retained (signed-out PID 15410 to signed-out PID 15991; deleted credentials rejected). This evidence supplements the historical counts.


## December 3 integration regression and QR-03 evidence

Local detached test of 3770211 (including UI 8efe186 and sync bf549c5) with the exact f4ea367 patch applied. Export the binary Git diff from f4ea367's parent to f4ea367, then use git apply --check and git apply in a detached checkout at 3770211. From rep_rank:

~~~text
flutter pub get --offline
flutter analyze --no-pub
flutter test --no-pub --reporter expanded
dart run tool/complexity.dart --max 10 lib
flutter test --no-pub --reporter expanded --concurrency=1 test/sync/sync_service_test.dart test/tool/complexity_test.dart
~~~

Analysis clean. 68 passed, 0 failed, one opt-in provider suite skipped. T-SYNC-01–10 and T-CI-01–07 passed, included in the 68. The unchanged checker inspected 556 functions, maximum 10, zero violations. Separate auth regression at f4ea367: 43 passed, 0 failed, one opt-in provider suite skipped, analysis clean.

| Defect corrected at f4ea367 | Before → after | Helper score |
|---|---|---|
| supabase_auth_gateway.dart authProblemFor | 13 → 6 | _providerAuthProblem 8 |
| account_deletion_view.dart pending deletion build | 13 → 2 | _pendingActions 8 |
| supabase_config.dart _isEndpoint | 11 → 7 | _hasSupportedEndpointScheme 5 |

No new regression observed. Widget tests exercised privacy before service creation, private-route teardown, late-account results, catalogue selection and synthetic save/history. Sync used memory storage and fake cloud. Separate auth fixtures use real SQLite with simulated sync. Real workout SQLite and production sync were not tested together. Platform Back remains open and account teardown does not exercise it. The separate set DELETE and INSERT leave a real-provider failure-window case; no such failure was observed. Final integration requires Shreya's SQLite/Progress, David's logging/history and approved policy, production composition, approved migration/configuration and real cloud/store testing. Official CI and final acceptance remain open. Production deletion stays disabled.

The [spike restoration](https://github.com/AkshayaKomaragiri/software-engineering-project/commit/fd6b9e2ab01dbb1264baf3e8d3c656161cded8dc) restored all 130 files and matched main's exact subtree. For your own §8 reflection, consider how Git ancestry distinguished inherited absence from a PR deletion, or why passing fixture sync did not establish two-device acceptance.

## December 3 Supabase configuration review follow-up

[PR #30](https://github.com/AkshayaKomaragiri/software-engineering-project/pull/30) review fix [69f32ad](https://github.com/AkshayaKomaragiri/software-engineering-project/commit/69f32ada6ec0d721f6d923c9a3a4c8169b826006) makes plain `flutter run` read the public Supabase URL and key from the ignored `rep_rank/.env` at build time. The asset transformer allowlists and validates the two settings. The checked-in asset is an empty template. Explicit Dart defines take precedence, and native callbacks still use their existing build define. The P2 spike subtree matches `fd6b9e2`.

Run these commands from `rep_rank/`. Use a disposable checkout and synthetic values for the bundle and override cases.

~~~text
flutter analyze --no-pub
flutter test --no-pub --reporter expanded
flutter pub get --offline
flutter build bundle --no-pub --target-platform android-x64
flutter test --no-pub --reporter expanded --dart-define=SUPABASE_URL=https://override.example.test --dart-define=SUPABASE_ANON_KEY=sb_publishable_override test/supabase_dotenv_test.dart
dart run tool/complexity.dart --max 10 lib
~~~

- Auth regression: analysis clean, 48 passed, 0 failed, 1 opt-in provider suite skipped. Five focused configuration cases ran with defaults. With explicit overrides, 3 passed and 2 defaults-only cases were skipped.
- Android-target asset bundle: starting without `.env` produced an empty asset. Adding a synthetic URL and public key produced exactly those two settings. Updating the URL and using a synthetic secret in place of the public key refreshed the output and excluded the secret. This was build and fixture evidence.
- Detached compatibility: UI `8efe186` had 56 passed and sync `3770211` had 73 passed. Both had clean analysis, zero failures and one opt-in provider suite skipped. Both overlays included `f4ea367` and retained the downstream startup wiring and assets. Anshika's unchanged checker on the sync overlay reported 559 functions, maximum complexity 10, zero violations.
- Integration: reconcile `rep_rank/lib/main.dart` and `rep_rank/pubspec.yaml`. Final integrated CI and device verification of this setup change remain pending. No hosted provider, callback or account-deletion acceptance was exercised by these checks.

## December 3 Android UI findings

- **System Back exits Workout detail.** On emulator-5554 (Android 17, API 37), accept the test-only policy, open History, and open the seeded workout. Expected Android system Back to return to History. Actual: it returned to the Android launcher. The toolbar Back action returned to History. Reproduced on Tanishq's `8efe186` and Anshika's `3770211` with isolated fixture data. The nested account navigator and History detail routing are unchanged between those commits. No fatal exception was observed. Production startup still lacks the approved policy and real workout services, so this finding is scoped to the emulator fixture and remains open for the integrated build. [Account navigator](https://github.com/AkshayaKomaragiri/software-engineering-project/blob/8efe186/rep_rank/lib/components/auth/auth_gate.dart#L185-L196) · [History detail route](https://github.com/AkshayaKomaragiri/software-engineering-project/blob/8efe186/rep_rank/lib/workout/ui/screens/history_screen.dart#L51-L66)
- **QR-04 component evidence.** On `8efe186`, the portrait bottom bar and landscape navigation rail opened Today, History, Progress, and Account. The Progress placeholder rendered in both orientations. The landscape search keyboard obscured results while open. Dismissing it revealed matches for the retained query. This run exercised Android UI with synthetic services and did not establish integrated or iOS orientation acceptance.
- **Existing local artifacts.** The UI investigation saved `18-landscape-today.png` through `21-landscape-account.png`, `23-before-device-back.png`, `24-after-device-back.png` and `android-fixture.log` under `%TEMP%/rep-rank-android-ui-8efe186/evidence/`. The sync smoke run saved `09-fixture-detail-before-back.png`, `10-fixture-system-back.png` and `fixture-app.log` under `%TEMP%/rep-rank-sync-3770211-android-evidence/`. These are local evidence references.
