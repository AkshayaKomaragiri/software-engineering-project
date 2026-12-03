# Rep Rank

The production Flutter app is in this directory. The application is currently wired to the Auth Gateway and temporary integration screens. The workout home awaits the team UI and David's versioned privacy-policy text.

## Local Windows setup

Use Flutter 3.50.1 with Dart 3.14.0, Windows desktop C++ build tools, and a session that permits Flutter to create plugin symlinks. If Flutter reports a symlink error, check Settings → System → Advanced → For developers → Developer Mode, then reopen a normal terminal and retry.

```powershell
Set-Location rep_rank
flutter pub get
flutter analyze --no-pub
flutter test --no-pub --reporter expanded
flutter test --no-pub --coverage --branch-coverage --reporter expanded
if (-not (Test-Path -LiteralPath .env)) {
    Copy-Item -LiteralPath .env.example -Destination .env
}
git check-ignore -- .env
```

Fill in `SUPABASE_URL` and `SUPABASE_ANON_KEY` in the ignored `rep_rank/.env`, using the approved endpoint and its **publishable or legacy anon key**. Then run from `rep_rank/`:

```powershell
flutter run
```

The build copies only validated public settings into an extractable app asset. Keep service-role keys, database passwords and other privileged secrets out of app configuration. A checkout without `.env` can still build and run tests, and the app shows a setup message when the effective URL or key is missing or invalid. Explicit `--dart-define` and `--dart-define-from-file` values override the corresponding defaults. Stop and rerun Flutter after editing `.env`.

For a native authentication callback, supply `SUPABASE_AUTH_REDIRECT_URL` as a build define, or set it in `.env` and use the existing launcher to pass it to Flutter:

```powershell
dart run tool/flutter_with_auth_config.dart run
```

Rep Rank targets Android and iOS. Windows builds are for development and supplementary testing. Set `SUPABASE_AUTH_REDIRECT_URL` to the exact callback allowlisted in the approved Supabase environment. Android release builds use an HTTPS callback with a dotted host, no explicit port and a literal non-root path. The release manifest takes its host and path from the same build define the Dart client uses. The domain must serve `/.well-known/assetlinks.json` with the final package ID and SHA-256 signing certificate fingerprint. Supply the Play App Signing fingerprint when that certificate signs the distributed APK. See [Android App Links configuration](https://developer.android.com/training/app-links/configure-assetlinks).

Android debug builds use the disposable development scheme for local tests. A confirmation email may use a browser flow and require the user to return and sign in. In-app password recovery requires a working platform return path. iOS link registration and signed release acceptance remain separate checks.

## Team integration

| Owner | Connection |
|---|---|
| Tanishq | Replace `AuthGate.authScreensBuilder` with a builder receiving `BuildContext`, `AuthGateway`, `AuthPhase`, and optional notice. Use gateway methods, `emailProblem`, `passwordProblem`, and `AuthFailure.problem.message`. Keep typed email on failure, disable submission while pending, and let the gate respond to auth events. The temporary screens live in `lib/ui/screens/temporary_auth_screens.dart`. |
| David | Pass a versioned `PrivacyPolicy` and the workout entry via `AuthGate.homeBuilder`. The home builder receives context, `AccountScope` and gateway. Keep private routes in the supplied nested navigator. The gate mounts the home only after acceptance. Without policy text it enables sign-out from the temporary account screen and blocks workout access. |
| Shreya | Use `scope.account.id` for the database filename, repository and caches. Call `scope.onClose` to close the handle and clear private state before starting work. Await outstanding operations and check `scope.isActive` before applying their results. |
| Anshika | Scope sync jobs to the same UUID. Register the sync shutdown callback after database cleanup so shutdown runs first. Cancel retries, wait for in-flight work to settle and avoid starting calls or applying results once `scope.isActive` is false. Cleanup must be retryable. |
| Akshaya | Share the approved endpoint and public key privately. Confirm signup and confirmation settings, redirect allowlist, intended app callback, and Android/iOS link registration with Tanishq. Verify the signup trigger with the workout migrations. |

The public contract is in `lib/components/auth/auth_gateway.dart`. `Account` contains a required Supabase UUID in `id` and optional `email`. The gateway publishes phase changes through `states`. `currentAccount` returns null for signed-out, expired/restoring, confirmation-pending and recovery states. The app enforces eight characters for registration and password change. The checked-in local server setting is six. Sign-in preserves compatibility with existing passwords. No local or hosted server auth settings changed.

Privacy acceptance uses shared preferences keyed by project, account and policy version. A new device or policy revision asks again. The final text and any requirement for server-side or cross-device receipts remain open. Account deletion is conditional under U-7/T-5. The migrations cascade from `auth.users` through profiles, goals, sessions, exercise logs and sets. A future reviewed backend endpoint must authenticate and remove only the caller, then coordinate stopping sync, closing SQLite and removing that account's local file and privacy receipt. The app currently provides logout and cleanup hooks.

See [verification and P3 evidence](../docs/p3/veda-auth-evidence.md) for the remaining acceptance runs and the local SQL suite.
