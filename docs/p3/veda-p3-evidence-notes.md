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

## Factual prompts for Veda's own §8 entry

| Evidence-backed example | What can be verified | Question to answer personally |
|---|---|---|
| Account-switch timing | The initial assertion sampled before a queued rebuild. The final widget assertion advances the frame while cleanup is suspended and checks that private content is absent. Auth evidence and T-AUTH-27 at 0301a9a. | What did the corrected test teach you about observing an asynchronous UI state? |
| Debug vs. release callback | No Android activity resolved the debug scheme before dac5035. A true cold-launch test then delivered recovery and proved unfinished recovery could survive restart. Release App Links at 6f8b0af separate exact native filter matching from final domain verification. | Which verification step changed how you evaluate evidence from a successful SDK-only test? |
| Conditional deletion and data boundaries | Cloud removal, receipt reconciliation and Android synthetic cleanup passed. The production toggle remained disabled and the real teammate cleanup callbacks were left as integration points. Commits fbcd61d, 69664bd, eae8f6a and badf965. | How did an approval or ownership boundary shape what you built and what you could claim? |
| Independent oracles | The workout fixtures calculate three independent daily estimated 1RM results and leave equal-timestamp conflict behavior unspecified. PR #25 at f4ebbd1 and ac04a0e. | How did you preserve a useful test oracle without assuming the implementation or deciding an unresolved rule? |


The [deletion follow-up](https://github.com/AkshayaKomaragiri/software-engineering-project/blob/90e3458/docs/p3/account-deletion-implementation.md) records commit 7003b38, the exact targeted Flutter command (13 passed, zero failed; analysis clean), real SQLite and simulated sync ordering, and Android restart with application data retained (signed-out PID 15410 to signed-out PID 15991; deleted credentials rejected). This evidence supplements the historical counts.
