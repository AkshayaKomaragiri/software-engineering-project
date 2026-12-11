# Android authentication runtime evidence

Tested the production Flutter entry point `rep_rank/lib/main.dart` from the auth branch starting at `8984ce3` on `emulator-5554`, Android 17/API 37, x86_64. Both existing Docker Supabase stacks were healthy. The emulator reached the primary stack through `http://10.0.2.2:55321` without a transport-policy change. Confirmation and recovery used the existing local confirmation stack through port 55421 and Mailpit on host port 55424. Only synthetic accounts were used.

| Case and scope | Expected | Actual |
|---|---|---|
| T13 registration, production | A valid disposable account reaches authenticated state. The absent production policy still gates workout access. | PASS. Registration opened the signed-in shell with the policy-pending message. |
| T09 credentials, production | Wrong password gives generic feedback. Correct retry signs in. | PASS. The invalid attempt stayed signed out, then the corrected retry opened the authenticated shell. |
| T09 lifecycle, production | A new process restores an active session. After logout, another new process stays signed out. | PASS. ADB confirmed a different PID on each restart and the expected screen in both states. |
| FR-07 / FR-08 debug-link confirmation, production | A real local confirmation message reaches the app through the Android intent and opens the signed-in shell. | PASS. The Mailpit-delivered PKCE callback resolved to Rep Rank and completed confirmation. |
| Password recovery, production with debug callback | Real reset mail opens recovery when the application is stopped. Restarting that session keeps the reset screen active. Completion invalidates the old password. | PASS. Android reported a cold delivery to Rep Rank and showed the reset screen again after another process restart. The old password failed and the replacement succeeded. |
| CON-02 privacy receipt, separate test entry point | The fixture policy blocks entry at first use. Acceptance survives restart and another account sees its own prompt. | PASS. The actual PrivacyStore and Android preferences restored the receipt for the original account. A second account had to accept separately. |
| U-7/T-5 deletion, separate test entry point with local endpoint enabled | Password and explicit deletion confirmation remove only the target account, close its scope, purge its fixture file and receipt, and sign it out. | PASS. The signed-out screen returned. Fixture logs confirmed closure, file purge and receipt removal. Deleted login failed. The surviving account logged in and retained its receipt. Local Auth row counts were one survivor and zero deleted target. |

## Android defect corrected

The installed debug app initially returned `No activity found` for the intended recovery scheme. The debug manifest now registers only `reprank-dev://auth/callback` and disables Flutter's default deep-link handler in that build variant so Supabase's `app_links` integration receives the URI. Android then resolved the route to `com.example.rep_rank/.MainActivity`. The host helper obtains the real link from Mailpit and dispatches an ordinary Android ACTION_VIEW intent without selecting a package or printing the code. A release callback requires its own approved native registration and provider allowlist.

## Reproduce

Create a temporary public define JSON for the selected disposable project. Use its public client key through `SUPABASE_ANON_KEY` and `SUPABASE_URL=http://10.0.2.2:55321` for the primary stack. For confirmation and recovery, use `http://10.0.2.2:55421` and set `SUPABASE_AUTH_REDIRECT_URL=reprank-dev://auth/callback`. Allowlist that exact debug URI only in the disposable confirmation stack. Keep the define files outside the repository. No service-role key is needed in either client build.

```powershell
# Run from rep_rank. $defines is the temporary public-client JSON path.
$adb = Join-Path $env:LOCALAPPDATA 'Android/Sdk/platform-tools/adb.exe'
flutter devices
flutter analyze --no-pub
flutter build apk --debug --no-pub --target-platform android-x64 --target=lib/main.dart "--dart-define-from-file=$defines"
& $adb -s emulator-5554 install -r build/app/outputs/flutter-apk/app-debug.apk
& $adb -s emulator-5554 shell am start -W -n com.example.rep_rank/.MainActivity
& $adb -s emulator-5554 shell pidof com.example.rep_rank
& $adb -s emulator-5554 shell am force-stop com.example.rep_rank
& $adb -s emulator-5554 shell am start -W -n com.example.rep_rank/.MainActivity
& $adb -s emulator-5554 shell pidof com.example.rep_rank
```

Use disposable email addresses at `example.com`. Register, compare the authenticated shell, restart, then log out and restart. Submit an incorrect password, retain the email, and retry with the correct password. For confirmation and recovery, register on the confirmation stack and use the following after submission and after requesting reset. The helper checks the exact Mailpit link and prints only the Android activity status. After the cold recovery delivery, force-stop and relaunch the app without replaying the link. Verify that recovery still shows before changing the password.

```powershell
& $adb -s emulator-5554 shell cmd package resolve-activity --brief -a android.intent.action.VIEW -c android.intent.category.BROWSABLE -d 'reprank-dev://auth/callback'
.\tool\android_deliver_local_callback.ps1 -Email $fixtureEmail -Type signup
.\tool\android_deliver_local_callback.ps1 -Email $fixtureEmail -Type recovery -ColdStart
```

Use the **separate** fixture entry point for privacy and deletion. Start the Edge Function only on the primary disposable stack using the setup in [account deletion verification](account-deletion-implementation.md). Add a fresh `REP_RANK_ANDROID_FIXTURE_ID` and Boolean `REP_RANK_ANDROID_DELETION_FIXTURE=true` to a separate temporary public JSON. Install the fixture APK, sign in as fixture A, accept, and restart. Sign out, register fixture B, accept its own policy and invoke deletion with B’s password and `DELETE`. Compare sign-in attempts for B and A. The fixture stores a synthetic file for its cleanup check. Stop the deletion-enabled local Edge runtime afterward.

```powershell
flutter build apk --debug --no-pub --target-platform android-x64 --target=integration_test/android_auth_fixture.dart "--dart-define-from-file=$fixtureDefines"
& $adb -s emulator-5554 install -r build/app/outputs/flutter-apk/app-debug.apk
& $adb -s emulator-5554 shell am start -W -n com.example.rep_rank/.MainActivity
& $adb -s emulator-5554 logcat -d -s flutter:I | Select-String 'ANDROID_AUTH_FIXTURE:'
```

The cases used ADB input and UI Automator to check visible labels, with short input batches to let the emulator receive each fixture value. Capture screenshots using `adb shell screencap -p /sdcard/rep-rank-shot.png` and `adb pull /sdcard/rep-rank-shot.png <evidence-path>`. Selected screenshots show [restored production sign-in](evidence/android/03-production-restored.png), [fixture privacy prompt](evidence/android/05-fixture-privacy-required.png), [receipt restored](evidence/android/06-fixture-privacy-restored.png), [deletion confirmation](evidence/android/07-fixture-delete-confirmation.png), [signed out after deletion](evidence/android/08-fixture-deleted-signed-out.png), and [recovery retained after restart](evidence/android/10-production-recovery-restarted.png). The screenshots and document exclude passwords, callback codes and tokens.

## P3 scope and limitation L01

**L01. The Android setup and authentication runtime blocker is closed for this emulator and scope.** Integrated mobile acceptance remains partial. The workout home, David's final policy, Shreya's SQLite purge and Anshika's sync teardown are outside the fixture. Production deletion stays disabled pending U-7/T-5. The [Android release-mode follow-up](android-release-auth-verification.md) verified the runtime callback with a disposable provider. Production domain association, the distributed signing identity, and iOS remain pending.

T09 and T13 now have Android production-entry UI evidence. FR-07/08 and CON-01 retain release-level gaps. CON-02 has Android emulator privacy and deletion fixture evidence in addition to existing local SQL/API evidence. T10/T11 and QR-01 keep their prior scoped results. Device login outcomes provide no new isolated token-oracle, official cold-start, orientation or touch-target measurements under QR-01/02/04/05. Appendix B still awaits the integrated release.
