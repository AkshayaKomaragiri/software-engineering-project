# Rep Rank

The production Flutter app is in this directory. Its authentication and Account
screens use the Auth Gateway. The workout UI and 80-exercise catalog live in
`lib/workout/` and use account-scoped service adapters. The production entry
point keeps workout access closed until the reviewed privacy policy and owner
adapters are supplied.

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
| Tanishq | `lib/rep_rank_app.dart` composes the final auth screens with Veda's gate. `lib/workout/workout_home.dart` exposes the signed-in shell, catalog, appearance settings, workout flows, and Account UI. |
| David | Supply a versioned `PrivacyPolicy` and implement or adapt `WorkoutLoggingService` and `WeeklyGoalService` in the workout owner factory. Agree the aggregate entry mapping with Laxmi before persisting data. |
| Shreya | Supply the Progress screen through `progressBuilder`. Use `scope.account.id` for SQLite files, repositories and caches. Register storage cleanup on `scope.onClose` before starting account work. |
| Anshika | Supply a scoped `SyncService`. Register sync cancellation and drain after database cleanup so shutdown runs first. Avoid starting new calls or applying results after the scope closes. |
| Akshaya | Share the approved endpoint and public key privately. Confirm signup and confirmation settings, redirect allowlist, intended app callback, and Android/iOS link registration with Tanishq. Verify the signup trigger with the workout migrations. |

`RepRankApp.workoutServicesBuilder(scope, auth)` accepts a synchronous or
asynchronous `WorkoutUiServices` factory. It starts only after the gate accepts
the policy. Return services bound to the same scope and gateway. The factory
owns cleanup of its adapters and underlying handles. Register close callbacks
before I/O and check account activity after asynchronous operations. Pass
Shreya's screen through `RepRankApp.progressBuilder(context, services)`. Routes
inside the workout shell use AuthGate's private navigator.

The UI contracts are in `lib/workout/components/service_contracts.dart`.
The current UI captures one weight, set count and rep count per entry. If the
team selects per-set storage, resolve round-trip and editing behavior for
uneven sets before connecting an adapter. The shared UI does not touch SQLite
or Supabase. Exercise artwork is bundled with [credits](assets/exercises/NOTICE.md).

The public contract is in `lib/components/auth/auth_gateway.dart`. `Account` contains a required Supabase UUID in `id` and optional `email`. The gateway publishes phase changes through `states`. `currentAccount` returns null for signed-out, expired/restoring, confirmation-pending and recovery states. The app enforces eight characters for registration and password change. The checked-in local server setting is six. Sign-in preserves compatibility with existing passwords. No local or hosted server auth settings changed.

Privacy acceptance uses shared preferences keyed by project, account and policy version. A new device or policy revision asks again. The final text and any requirement for server-side or cross-device receipts remain open. Account deletion is conditional under U-7/T-5. The migrations cascade from `auth.users` through profiles, goals, sessions, exercise logs and sets. A future reviewed backend endpoint must authenticate and remove only the caller, then coordinate stopping sync, closing SQLite and removing that account's local file and privacy receipt. The app currently provides logout and cleanup hooks.

See [verification and P3 evidence](../docs/p3/veda-auth-evidence.md) for the remaining acceptance runs and the local SQL suite.
