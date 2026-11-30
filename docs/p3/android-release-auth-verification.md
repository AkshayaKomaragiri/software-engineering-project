# Android release authentication callback verification

Rep Rank ships on Android and iOS. Windows remains a development and supplementary verification environment. This run began at **badf965** and used the production Flutter entry point in a release-mode x86_64 APK signed with the existing development key, on Android 17 API 37 emulator-5554. It used the existing disposable local Supabase confirmation project and Mailpit.

| Check | Expected | Observed |
|---|---|---|
| Unconfigured release | The local debug scheme stays out of release. | APK built and installed. Android reported **No activity found** for the debug scheme. |
| Configured release filter | The exact HTTPS callback can resolve to Rep Rank. A different host, an extra path segment, and the debug scheme cannot. | Android resolved the exact URI to MainActivity when scoped to the package. The three negative cases returned **No activity found** in that package. |
| FR-07 / T13 native confirmation | A real confirmation email yields a single-use PKCE redirect that signs in the registered account. | **Pass.** Mailpit message was present. Android dispatched the redirect to MainActivity and the production app showed the signed-in, policy-locked shell. |
| FR-08 / T09 recovery and restart | A real recovery email opens the password reset screen from a stopped process. Restarting without replaying the link retains the unfinished reset. | **Pass.** Both launches reported COLD. The reset screen persisted across process IDs 13432 and 13513. After submitting the new password, the old password was rejected and the replacement signed in. |
| Production Digital Asset Links | The distributed APK opens the intended link through verified domain ownership. | **Pending.** The fixture hostname is reserved. Android showed domain state **none**, and unscoped resolution returned the resolver instead of defaulting to Rep Rank. Release runtime used a package-scoped ACTION_VIEW without overriding the component or intent filter. |

The original release manifest had no callback filter. The release build now generates its exact host and path from the same HTTPS SUPABASE_AUTH_REDIRECT_URL used by Dart, enables automatic domain verification, and leaves callback consumption to the existing app_links integration. The debug-only scheme and the application's network policy are preserved. No hosted provider or production deletion flag was changed. Existing Android debug privacy and deletion fixture evidence remains the account cleanup evidence for this scope.

## Reproduce

Use the disposable confirmation project with confirmation enabled, Mailpit on host port 55424, and the existing provider port 55421. Add https://rep-rank-callback.invalid/auth/callback to that stack's exact redirect allowlist and restart only that stack. Write a temporary define JSON outside the repository with SUPABASE_URL set to http://127.0.0.1:55421, SUPABASE_ANON_KEY set to the local public client key, and SUPABASE_AUTH_REDIRECT_URL set to the fixture URL above. The local API is reached via ADB reverse on Android 17. Certificate trust and cleartext policy are unchanged by the application.

Run from rep_rank in PowerShell. Use a unique example.com address and disposable password. The helper validates the provider origin and callback URI, then delivers the real one-time mail redirect. It omits the code from its printed output.

~~~powershell
flutter build apk --release --target-platform android-x64
flutter build apk --release --target-platform android-x64 "--dart-define-from-file=$releaseDefines"
$adb = "$env:LOCALAPPDATA/Android/Sdk/platform-tools/adb.exe"
$pkg = 'com.example.rep_rank'
& $adb -s emulator-5554 reverse tcp:55421 tcp:55421
& $adb -s emulator-5554 install -r build/app/outputs/flutter-apk/app-release.apk
& $adb -s emulator-5554 shell pm get-app-links $pkg
& $adb -s emulator-5554 shell cmd package resolve-activity --brief -a android.intent.action.VIEW -c android.intent.category.BROWSABLE -p $pkg -d 'https://rep-rank-callback.invalid/auth/callback'
& $adb -s emulator-5554 shell am start -W -n "$pkg/.MainActivity"
# Register in the app and wait for the confirmation prompt.
.\tool\android_deliver_local_callback.ps1 -Email $fixtureEmail -Type signup -ReleaseFixture
# Sign out and request a reset in the app.
.\tool\android_deliver_local_callback.ps1 -Email $fixtureEmail -Type recovery -ReleaseFixture -ColdStart
& $adb -s emulator-5554 shell pidof $pkg
& $adb -s emulator-5554 shell am force-stop $pkg
& $adb -s emulator-5554 shell am start -W -n "$pkg/.MainActivity"
& $adb -s emulator-5554 shell pidof $pkg
# Inspect the retained reset form, submit a new password, verify both credentials, and sign out.
& $adb -s emulator-5554 reverse --remove tcp:55421
flutter analyze --no-pub
~~~

The first build used --no-pub and failed because the cached debug plugin registrant still referenced integration_test. The normal build refreshed plugin metadata and succeeded. No generated plugin files were committed.

[Synthetic account after confirmation](evidence/android/release-confirmed.png), [cold recovery](evidence/android/release-recovery.png), and [unfinished recovery after process restart](evidence/android/release-recovery-restarted.png).

## Remaining acceptance gates

The release build needs the approved public HTTPS callback host and exact path, the final Android application ID, the distributed signing certificate SHA-256 fingerprint, a matching HTTPS /.well-known/assetlinks.json, and the exact allowlist entry in the approved Supabase environment. Verify real browser or mail delivery to the signed app without a package filter once those are available. See [Android website association requirements](https://developer.android.com/training/app-links/configure-assetlinks).

L01 remains closed for Android authentication runtime on this emulator. Production association, iOS, final privacy policy, and integrated workout and account-scoped SQLite/sync cleanup remain pending. U-7/T-5 still gates deletion activation. This run did not re-execute prior Android debug checks or count Windows as mobile acceptance.
