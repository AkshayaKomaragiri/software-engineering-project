# Rep Rank

Rep Rank is a Flutter fitness application with account authentication,
exercise search, workout logging, history, weekly goals, progress, and
account-scoped local storage.

This guide is sufficient to clone, configure, and run the app. Commands below
use PowerShell on Windows. macOS or Linux users can use `npx` instead of
`npx.cmd` and `flutter` as shown.

## 1. Prerequisites

Install these tools before starting:

- Git
- Flutter 3.50.1 with the bundled Dart 3.14.0
- Android Studio
- Android SDK and platform-tools
- Android SDK/build-tools 36.1.0
- A bootable Android Virtual Device, API 36 or newer
- VS Code with the Flutter and Dart extensions, optionally

Open Android Studio and use Device Manager to create an emulator. Complete any
Android SDK license prompt after running Flutter's setup check:

```powershell
flutter doctor
```

For Windows desktop builds, also install Visual Studio 2022 with the
Desktop development with C++ workload and enable Windows Developer Mode.

## 2. Get the source

```powershell
git clone https://github.com/AkshayaKomaragiri/software-engineering-project.git
Set-Location software-engineering-project
```

If a tagged submission or exact commit was provided separately, check out that
revision before continuing.

Open the `rep_rank` directory in VS Code. It is the directory containing
`pubspec.yaml`.

## 3. Choose a Supabase backend

The app requires a Supabase URL and public client key. Never use a
service-role key, database password, or private token in this app.

### Option A: Hosted Supabase

This option requires the team project URL and a public publishable key. Ask the
team for an approved synthetic account if you do not already have one.

The public project URL is:

```text
https://igbxrtgvtncafwwintss.supabase.co
```

Use the publishable key supplied by the team, not a service-role key.

Hosted verification covered Android debug launch and read-only Auth and API
checks. Authenticated sign-in, privacy receipts, workouts, and sync were not
verified against hosted Supabase. Use the local option to reproduce the tested
workout flow. See the [hosted verification report](docs/p3/hosted-regression.md).

### Option B: Local Supabase

This is the recommended backend for isolated testing. It requires:

- Docker Desktop or a compatible Docker engine
- Node.js 20 or newer
- Supabase CLI 3.4.0

Start Docker, then run these commands from the repository root:

```powershell
npx.cmd --yes supabase@3.4.0 start
npx.cmd --yes supabase@3.4.0 status
npx.cmd --yes supabase@3.4.0 migration list
```

On macOS or Linux, replace `npx.cmd` with `npx`.

On a fresh stack, startup applies all six checked-in migrations. A migration
populates the exercise catalog. The configuration enables seeding and points to
`supabase/seed.sql`, which is absent from the repository. If startup warns about
the missing file, verify that status shows a running stack and all six
migrations appear in the local migration list. Register a synthetic account in
the app.

The local stack uses these endpoints:

```text
API for host tools: http://127.0.0.1:54321
API from an Android emulator: http://10.0.2.2:54321
Auth health: http://127.0.0.1:54321/auth/v1/health
Supabase Studio: http://127.0.0.1:54323
```

For an Android emulator, use the `10.0.2.2` URL in the app configuration.
Use the local publishable or legacy anon key printed by `supabase status`.
For Windows desktop, use `http://127.0.0.1:54321` as the local API URL.

To stop the local stack later:

```powershell
npx.cmd --yes supabase@3.4.0 stop
```

## 4. Configure the app

From the repository root:

```powershell
Set-Location rep_rank
if (-not (Test-Path .env)) { Copy-Item .env.example .env }
flutter pub get
```

Edit `rep_rank/.env` and enter unquoted values. Do not add quotes or spaces
around the values.

Example for hosted Supabase:

```dotenv
SUPABASE_URL=https://igbxrtgvtncafwwintss.supabase.co
SUPABASE_ANON_KEY=<team publishable key>
SUPABASE_AUTH_REDIRECT_URL=
```

Example for local Supabase with an Android emulator:

```dotenv
SUPABASE_URL=http://10.0.2.2:54321
SUPABASE_ANON_KEY=<local publishable or anon key>
SUPABASE_AUTH_REDIRECT_URL=
```

`SUPABASE_ANON_KEY` accepts either a publishable key beginning with
`sb_publishable_` or a legacy JWT anon key. Verify that the key belongs to the
same project as `SUPABASE_URL`.

The `.env` file is ignored by Git. Keep private credentials out of Git and out
of public build configuration.

## 5. Start the app

### Android

1. Start Docker and the local Supabase stack if using local mode.
2. Open Android Studio and start an API 36 or newer emulator.
3. Wait until Android has finished booting.
4. Run:

```powershell
flutter devices
flutter run -d <device-id>
```

Use the exact Android device ID printed by `flutter devices`. VS Code users can
open `rep_rank` as the workspace, select the emulator, and press F5.

When running from source for normal password sign-in, no auth redirect URL is
required. The app is ready after it reaches the sign-in screen.

### Run on Windows Desktop

Windows is available for development and testing. After configuring the app in
section 4, run these commands in PowerShell from the repository root:

```powershell
cd rep_rank
flutter pub get
flutter config --enable-windows-desktop
flutter run -d windows
```

Run `flutter config --enable-windows-desktop` once per machine.

Windows builds require the Desktop development with C++ workload and a native
auth redirect only if testing confirmation-email or password-recovery callbacks.
For CMake or Visual Studio errors, run `flutter doctor -v` to check the C++
toolchain.

### Run on iOS (macOS only)

iOS requires macOS, Xcode, CocoaPods, and a configured simulator or device.
After configuring the app in section 4, run these commands from the repository
root:

```bash
cd rep_rank
flutter pub get
flutter run -d ios
```

Native authentication callbacks and signed release acceptance are separate
platform checks. iOS local API setup may require `REP_RANK_IOS_DEV_API_HOST`
to be supplied for a private-network development endpoint.

## 6. Create or sign in to an account

### Hosted Supabase

Sign in with the team's approved existing account. Coordinate test writes with
the project owner.

### Local Supabase

1. Register an account in the app using a unique test email and a password of at
   least eight characters.
2. Local email confirmation is disabled, so registration can be followed by
   sign-in.
3. Use a private test password.

After sign-in, accept the labeled debug draft privacy notice to enter the
workout features. Exercise search, workout logging, history, weekly goals,
progress, and account-scoped local data should then be available.

Stop and relaunch the app after changing `.env`. In the Flutter terminal:

- Press `r` for hot reload.
- Press `R` for hot restart.
- Press `q` to quit.

In VS Code, use Flutter hot reload or Shift+F5 to stop debugging.

## 7. Optional auth callbacks

Password sign-in normally needs no callback. Password recovery or confirmation
email flows need the exact approved callback URL for native platforms.

Set `SUPABASE_AUTH_REDIRECT_URL` in `rep_rank/.env`, then use the wrapper
launcher instead of plain `flutter run`:

```dotenv
SUPABASE_AUTH_REDIRECT_URL=<exact approved callback URL>
```

```powershell
dart run tool/flutter_with_auth_config.dart run
dart run tool/flutter_with_auth_config.dart run -d windows
dart run tool/flutter_with_auth_config.dart run -d <android-device-id>
```

Plain Flutter builds can receive explicit Dart defines instead:

```powershell
flutter run `
  --dart-define=SUPABASE_URL=http://10.0.2.2:54321 `
  --dart-define=SUPABASE_ANON_KEY=<key> `
  --dart-define=SUPABASE_AUTH_REDIRECT_URL=
```

Explicit `--dart-define` values override values from `.env`. Android release
callbacks must use HTTPS with a dotted host, no explicit port, and a literal
non-root path. The callback host must also serve an approved
`/.well-known/assetlinks.json` association for the application package and
signing certificate.

## 8. Development checks

Run these from `rep_rank`:

```powershell
flutter analyze --no-pub
flutter test --no-pub --reporter expanded
flutter test --no-pub --coverage --branch-coverage --reporter expanded
dart run tool/complexity.dart --max 10 lib
```

Run only the test suites needed for a change. Coverage output is written by
Flutter as configured by the local tooling.

For the database suite, run these commands from the repository root with Docker
running and a disposable local stack. These commands target the local stack by
default. The reset erases that stack's data and reapplies the checked-in
migrations. The SQL tests provide their own fixtures.

```powershell
npx.cmd --yes supabase@3.4.0 start
npx.cmd --yes supabase@3.4.0 db reset --no-seed
npx.cmd --yes supabase@3.4.0 test db
```

## 9. Troubleshooting

### Flutter or ADB is not found

Add Flutter's `bin` directory and the Android SDK's `platform-tools` directory
to `PATH`. Reopen the terminal and run:

```powershell
flutter doctor
flutter devices
adb devices
```

Accept any Android SDK license prompts shown by `flutter doctor`.

### The app shows a setup or authentication error

- Confirm `.env` is inside `rep_rank`.
- Confirm `SUPABASE_URL` and `SUPABASE_ANON_KEY` have no quotes.
- Confirm the key is public and belongs to the configured URL.
- Restart Flutter after changing `.env`.
- Test a local backend at `http://127.0.0.1:54321/auth/v1/health`.
- On Android, make sure local mode uses `http://10.0.2.2:54321`, not
  `127.0.0.1`.

### The emulator is missing or offline

Start it in Android Studio Device Manager. Wait for Android to boot, then run
`flutter devices` and use its exact ID.

### Docker or Supabase cannot start

- Start Docker before Supabase.
- Stop any process that is occupying the local Supabase ports.
- Run `npx.cmd --yes supabase@3.4.0 status` to inspect the stack.
- Run `npx.cmd --yes supabase@3.4.0 start` again after resolving the port or
  container issue.

### Sign-in succeeds but workout or privacy tables are missing

Confirm the app is pointed at the intended backend and that all migrations
are applied:

```powershell
npx.cmd --yes supabase@3.4.0 migration list
```

For hosted Supabase, coordinate with the project owner if the team database is
missing migrations or the approved account is not working.

### Windows plugin or build setup fails

Enable Windows Developer Mode, install the Visual Studio C++ workload, reopen
the terminal, and run `flutter doctor -v`.
