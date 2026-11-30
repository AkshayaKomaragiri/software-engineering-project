# Native authentication verification

See [Android authentication runtime verification](android-auth-verification.md) for emulator results and the remaining integration limitations.

The Windows production release was built with the disposable loopback Supabase configuration and opened to the Rep Rank sign-in screen. The production app still uses its normal privacy gate and requires approved policy text to open the workout home.

## Windows results

Passes were observed at commit `0301a9a` with Windows native hosts pointed at the local confirmation-off stack:

| Run | Result |
|---|---|
| Production release startup | Sign-in screen visible in the built production window. |
| Native harness full case | Registration and fresh privacy prompt, account-specific acceptance, denied protected access before acceptance, SDK reinitialization, logout, invalid login with generic feedback and retained email, valid retry, and account B requiring its own receipt. |
| Native process persists fixture | Fresh account registered, receipt accepted, private fixture appeared, and the native test host exited with the session still persisted. |
| Separate native process resumes fixture | Same account and its receipt restored. Logout removed private content and the host exited. |
| Separate native process after logout | Sign-in appeared and the saved account/private home were absent. |

The first harness attempts revealed an input timing issue. Refocusing the password field and waiting for the new text fixed the retry. The harness explicitly uses Flutter test text input with the real native host, preferences, provider and production form. Native keyboard behavior, OS recovery callback dispatch, and restart in unfinished recovery remain device checks. Provider confirmation and PKCE recovery retain their separate passing evidence.

## Windows native harness

`rep_rank/integration_test/windows_auth_test.dart` uses the actual AuthGate, temporary forms, production Supabase adapter, real local SDK and desktop shared-preferences plugin. It injects an explicitly labeled test policy and a unique test namespace from the integration-test entry point. The production entry point never loads these fixtures. Use only the existing disposable confirmation-off stack at `http://127.0.0.1:55321`. Configure the public key as described in the [auth evidence](veda-auth-evidence.md), then run on Windows with `flutter test -d windows --dart-define-from-file=<local-public-config.json> integration_test/windows_auth_test.dart --reporter expanded`. Do not run this command in parallel with another Flutter test in the same worktree.

## Manual Windows checks

1. With the disposable stack running, put its loopback URL and public key in an ignored local `.env`. Run `dart run tool/flutter_with_auth_config.dart run -d windows` from `rep_rank`. Use a fresh synthetic email, register, and verify the signed-in state. Use the test harness for policy receipt acceptance until David supplies the approved policy.
2. With an active session, close the window fully and start the same build again. Verify the signed-in state restores. Sign out, close and reopen the process, and verify it returns to the sign-in form. Try an incorrect password, confirm the generic credential feedback and retained email, then retry with the correct one.
3. In the fixture-policy harness, accept for account A, reload the same session, and verify the home reopens without a second prompt. Sign out and enter as B. B must see the acceptance prompt and no private A route. Attempt Back from the signed-out screen to confirm prior routes are gone.
4. For recovery OS delivery, first register a callback for Windows and allowlist it in a disposable confirmation-on stack. Request recovery, open the Mailpit message, and confirm the link returns to the same app installation and opens only the reset form. Close before completing and restart. Confirm the restored recovery session remains outside the private home, then complete recovery and verify new credentials. Provider-only PKCE execution already passed. These steps verify Windows protocol dispatch and a process restart.

## Android tooling

Flutter detected Android SDK 36.1.0, Android Studio’s Java runtime, platform-tools, and the emulator binary. It found no attached device or configured AVD. The native APK attempts reached Gradle. Gradle installed NDK 28.2.13676358, Build-Tools 36.0.0 CMake 3.22.1, and platform revisions for API 36, 35 and 28 using licenses already recorded by the SDK. The latest Command-line Tools package did not match an existing recorded acceptance, so installation and legal review remain manual. No agreement was accepted on the user's behalf.

The initial compile failed in `sign_in_with_apple` 5.0.0 because it references Flutter's removed Android `Registrar` API. Rep Rank imports neither that plugin nor its parent package, `supabase_auth_ui`. Removing the unused parent keeps the email/password gateway and clears the obsolete Google/Apple entries from the lockfile and tracked macOS plugin registrant.

After the dependency fix in `b3ca3e7`, `flutter build apk --debug --no-pub` succeeded and produced `rep_rank/build/app/outputs/flutter-apk/app-debug.apk`. Signature verification passed with the installed build tools. The same dependency graph passed static analysis, all 29 default Flutter tests, and the repeat full native Windows case. No Android device or AVD was available, so on-device acceptance remains pending.

## Android prerequisites

In Android Studio open **Tools → SDK Manager → SDK Tools**. Select **Android SDK Command-line Tools (latest)** and install the components Flutter reports missing. Review and accept applicable agreements yourself. Run `flutter doctor --android-licenses` and `flutter doctor -v`, then create and start an AVD in **Tools → Device Manager** or attach a USB-debugging device. Run `flutter devices` to confirm the target.

Use `10.0.2.2:55321` for the Android emulator to reach a Supabase process on the Windows host. Android debug builds may require a debug-only cleartext network configuration for that HTTP address. Keep release transport settings intact. On a connected device, an alternative is `adb reverse tcp:55321 tcp:55321` and then a device-side loopback URL. Supply only the stack’s public key, validate the target and callback on the device, and record the visible results. APK compilation alone is build evidence. iOS remains pending a supported Mac and iOS device or simulator.

To reproduce the process sequence, reuse a unique synthetic `REP_RANK_RESTART_FIXTURE` value and issue the native test command three times in separate processes with `REP_RANK_RESTART_PHASE` set to `persist`, then `resume`, then `signed-out`. Pass both values as Dart defines or in the private define JSON. Omit them for the full case. Never run those phases concurrently.