# Rep Rank P3 authentication evidence

See [Android authentication runtime verification](android-auth-verification.md) for emulator results and the remaining integration limitations.

November 30, 2026. Local feature branch `dev/rep-rank-auth-veda`, provisional baseline `dbda7af`. Auth implementation commit `5dce601`; real-provider and SQL suite commit `f7bd34c`. PR #25 preserves the original test inventory and the notes-prototype test sources in `15c3c8a` and `219a777`.

## Latest verification

The 28-test run below is the initial draft-PR evidence. Commit `0301a9a` added T-AUTH-27 and the Windows native harness. The updated default suite passed **29 tests**, zero failed, with the opt-in provider suite skipped by design there. LCOV remained 412/458 lines and 189/225 branch records. T-AUTH-27 asserts a rapid A→B→A sequence drops stale private routes, rejects the intermediate account scope, and cleans the original scope exactly once. All 29 default tests assert behavior. A repeat of the local pgTAP suite passed all 65 assertions.

The [native verification summary](native-auth-verification.md) records the full passing Windows auth case and three passing separate-process phases. T09 and T13 now have Windows authentication UI evidence as well as local provider evidence. The privacy home in that harness uses fixture text and real account-scoped persistence. Final policy, integrated workout routes, native recovery dispatch and restart during recovery, and iOS acceptance and full integrated mobile verification remain pending. Android emulator callback and recovery restart are covered in the Android follow-up. See the [conditional deletion proposal](account-deletion-proposal.md) for U-7/T-5 and the security and retry contract.

## 4.4 Initial results

Environment: Windows 11 x64, Flutter stable 3.50.1, Dart 3.14.0, Visual Studio Build Tools 2026 18.9.2. The default Flutter suite uses deterministic fakes. A separate opt-in suite uses disposable local Supabase Auth and PostgREST.

| Command from rep_rank | Observed outcome |
|---|---|
| `flutter pub get` | Succeeded on the rerun. Developer Mode was already enabled. No operating-system settings were changed. |
| `dart format lib test tool` | Formatted the Dart changes. |
| `flutter analyze --no-pub` | No issues found. |
| `flutter test --no-pub --reporter expanded` | 28 passed, 0 failed, 1 local-provider suite skipped by design. |
| `flutter test --no-pub --coverage --branch-coverage --reporter expanded` | 28 passed, 0 failed, 1 local-provider suite skipped by design. Report at `rep_rank/coverage/lcov.info`. |
| `flutter build windows --no-pub` | Built the Windows x64 release binary. The earlier plugin symlink failure did not recur. |

The account-switch test initially sampled the widget tree before the queued auth event had triggered a rebuild. The corrected test advances the frame while cleanup is still held, then asserts that both private screens are absent and that shutdown order is correct. No flakiness was observed in the final runs. Analyzer findings from initial implementation were corrected using the baseline Material import and the current Supabase event surface. No GitHub issue was filed from this worktree.

### 4.3 Test inventory inputs

The expanded Flutter reporter lists each full name. Sources below are the oracle references for the component cases.

| IDs | Source | Assertion |
|---|---|---|
| T-AUTH-01, 02 | FR-08, UC-05, T09 | Correct login opens the protected subtree. Wrong credentials retain email and keep it closed. Retry succeeds. Logout drops nested private routes. |
| T-AUTH-03 / offline and unavailable, 04 | UC-05 A3/A4 | Specific feedback, retained email, no request for blank input, and exactly one request while a submission is pending. |
| T-AUTH-05, 06, 07 / duplicate and rejected | FR-07, UC-04, T13, coding brief | Missing fields, invalid email, 7 vs. 8 characters, exact signup call, confirmation pending, duplicate/rejected response. |
| T-AUTH-08 | FR-08 | Restored account opens its own subtree. A stream failure with no current account removes stale access. |
| T-AUTH-09, 10 | CON-02, ADR-02 | Account scope invalidated before cleanup, sync before DB, failed cleanup blocks the next private subtree until retry. |
| T-AUTH-11, 12, 18, 19, 21 | P2 §10.1, FR-08, proposed U-6 | Reset request validation, safe retry and feedback, recovery session restricted to the reset screen, new password submission followed by logout. |
| T-AUTH-13, 14 | P2 milestone 10, CON-02 | Acceptance must save before entry, is specific to account and policy version, is rechecked on switching, and is required for the workout home. |
| T-AUTH-15, 16, 17 | FR-07, UC-05, ADR-03 | The adapter validates and forwards inputs, uses SDK account events and local sign-out, and maps credential, network and provider errors. |
| T-AUTH-20, 22, 23 | ADR-03, CON-02 | Public-key configuration, rejection of privileged formats, callback matching, and missing configuration blocks startup. |

T-AUTH-24 verifies restoration of saved recovery intent using an injected store, T-AUTH-25 checks expiry and refresh failure, and T-AUTH-26 rejects stale sign-in and sign-out events. The privacy fixture is under test/support and exercises the existing gate without a production bypass. A source review split the callback validation decisions and reviewed the auth decision paths against QR-03. An automated project-wide complexity gate remains pending.
### 4.5 Coverage and assertions

LCOV contains 412 of 458 lines (90.0%) and 189 of 225 branch records (84.0%) hit across the Dart files included in this run. All 28 default tests assert outcomes using widget, state, call or error oracles. Zero contain no assertion and zero check only that execution did not throw. Mutation testing was not run. The coverage and assertions describe the auth slice exercised by this suite. They do not measure provider behavior or unbuilt workout features.

### 4.6 Testing limitations

Fakes cannot verify Supabase password enforcement, email delivery or platform callback routing, secure JWT acceptance and expiry, device persistence failures, the actual SQL policies, or cross-account safety of future SQLite/sync implementations. The mocked confirmation and T09 behavior should be checked with a disposable real provider. Restart during an unfinished password recovery session also needs device verification. The original verification in this section preceded Android emulator execution. iOS remains pending. The Windows binary built successfully. A second release build with disposable local public client configuration launched and remained running for four seconds. This was a process smoke test.

### 4.7 Known gaps and §5 traceability

| Requirement or decision | Design/code | Evidence and status | User effect / next evidence |
|---|---|---|---|
| FR-07 / UC-04 | Gateway registration and auth trigger | T-AUTH-05–07, 15 mocked; local SDK signup, profile and email confirmation passed. **PARTIAL** | Windows temporary UI and Android production registration passed. Final integrated UI remains pending. |
| FR-08 / UC-05 | Auth gateway and gate | T-AUTH-01–04, 08, 16–17 mocked; local provider case passed. **PARTIAL** | Windows and Android emulator authentication and process restart passed. Integrated workout navigation and iOS remain pending. |
| QR-01 / ADR-03 | Supabase SDK and protected API | Local PostgREST case passed. **OK locally** | Valid token returned 200 with one owned row. Invalid and expired tokens each returned 401. |
| CON-02 / ADR-02 | Account scope, privacy gate, RLS migrations | T-AUTH-09, 10, 13, 14 mocked. T10/T11 passed locally at both SQL and API layers. **PARTIAL** | Confirm real A→logout→B isolation after SQLite and sync are connected, and insert approved policy text. |
| CON-01 / ADR-04 | Flutter Android and iOS targets | **PARTIAL**. Android emulator authentication passed. | The [release-mode fixture](android-release-auth-verification.md) verified Android OS confirmation and recovery. Production domain association, integrated Android, and iOS remain pending. Windows evidence is supplementary. |
| M10/U-7/T-5 | Account deletion | **PARTIAL**. Conditional implementation passed local endpoint and Flutter tests. | U-7/T-5 approval and owner-provided SQLite purge and sync cleanup remain pending. See [account deletion verification](account-deletion-implementation.md). |
| U-6 / P2 §10.1 | Password recovery | Local email and PKCE password recovery passed. **PARTIAL** | Agree on final callback registration and verify native routing and restart on device. |

## Local security and real-provider acceptance

The SQL suite is `supabase/tests/database/workout_rls.test.sql`. It has 65 assertions and uses the actual six-table schema with transaction-scoped fixture data, two user claims and an anonymous role. It checks signup-trigger metadata/fallback, owner controls, private table SELECT/UPDATE/DELETE isolation, cross-owner INSERT and reassignment, child ownership, and shared catalog permissions. The SQL fixture runs the database trigger directly. T13 also requires registration through actual Supabase Auth from the app.

Use a disposable local stack with Docker Desktop running. Docker Desktop Linux Engine 29.6.1 and Supabase CLI 3.4.0 were used. A first startup attempt failed to bind the default PostgreSQL port. A copy of the config and both migrations under a unique project ID and alternate ports started successfully. The repository migrations and config were unchanged.

```powershell
docker version
docker info --format '{{.OSType}} {{.ServerVersion}}'
npx.cmd --yes supabase@3.4.0 --version
# From the auth worktree, with the disposable stack already running.
Get-Content -Raw supabase/tests/database/workout_rls.test.sql |
    docker exec -i supabase_db_rep-rank-verify-dbda7af psql -X -qAt -v ON_ERROR_STOP=1 -U postgres -d postgres
```

Use only the local stack. The disposable copy used ports 5532x, with API 55321, PostgreSQL 55322 and mail 55324, and disabled the missing seed in its copied config. The suite inserts its own exercise fixture and rolls back. The run returned TAP plan 1..65, 65 ok, 0 not ok, psql exit 0. All policy assertions used the actual authenticated or anonymous roles. The privileged session only installed pgTAP, inserted signup and catalog fixtures, and observed physical FK cascades. Owner hard deletion is currently permitted. Tombstoning a session does not tombstone or hide its owned children. No cross-account policy defect was observed.

Two opt-in cases in `rep_rank/test/local_provider/local_auth_test.dart` ran against real Supabase SDK and PostgREST with disposable synthetic users and the public client key.

- **Confirmation off, 1 passed in 95 seconds.** Signup and own profile, short-password validation, explicit duplicate rejection, successful and failed credentials, SDK restoration from a serialized real session, logout and account switch. A read its own new session row. B read zero matching rows and cross-owner insert failed with SQLSTATE 42501. A still read one matching row afterward. Valid, malformed and expired token results were HTTP 200, 401 and 401. This verifies the approved P2 §3.2 QR-01 provider-token requirement on the local data API. It makes no claim about password hashing internals.
- **Confirmation on, 1 passed.** Signup remained pending, unconfirmed sign-in was denied, Mailpit delivered a signup link, the SDK exchanged its PKCE code, and recovery repeated the mail and callback flow. Updating the password signed the account out. The old password failed and the new password opened the same account. The harness delivered the callback URI to the real SDK. OS link dispatch was outside this run.

To reproduce, use two disposable directories with the same migrations, project IDs that distinguish the stacks, and different ports. Keep the checked-in migration and config files untouched. Set `[db.seed] enabled = false` in each copy and set `[auth] jwt_expiry = 60`. For the first stack use ports 5532x and retain `[auth.email] enable_confirmations = false`. For the second use ports 5542x, set confirmation true and allowlist `http://127.0.0.1:55425/auth/callback`. Preserve the relative offsets from the checked-in ports. Start the stack in the chosen disposable directory with `npx.cmd --yes supabase@3.4.0 start -x studio,imgproxy,storage-api,realtime,edge-runtime,logflare,vector,supavisor`. Capture startup output privately in memory or suppress it. Resolve only a public client key into the process environment.

```powershell
# From the selected disposable stack directory.
$status = npx.cmd --yes supabase@3.4.0 status -o env
$public = $status | Where-Object { $_ -match '^(PUBLISHABLE_KEY|ANON_KEY)=' } | Select-Object -First 1
$env:REP_RANK_PROVIDER_PUBLIC_KEY = (($public -split '=', 2)[1]).Trim('"')
$env:REP_RANK_PROVIDER_URL = 'http://127.0.0.1:55321'
# For the confirmation stack use port 55421 and set REP_RANK_CONFIRMATION=1.
# From the auth worktree's rep_rank directory.
flutter test --no-pub --reporter expanded test/local_provider/local_auth_test.dart
```

SDK restoration is exercised with a serialized real session. The separate Windows harness completed native process restart checks for login and logout. OS callback delivery, restart during recovery, final privacy text and actual SQLite/sync isolation remain pending. T10/T11 have local database and API evidence. T09/T13 have local real-provider and Windows fixture-harness evidence. Integrated workout and mobile acceptance are pending. QR-03 received a focused source review and clean analysis. No numeric CI gate was run.

## Contribution and AI use

Veda's local feature adds the Auth Gateway, temporary integration UI, privacy and cleanup boundaries, auth tests and the local SQL verification. Cite the auth implementation, verification and Windows harness commits and retain the existing prototype evidence under PR #25. For §8 write a personal account of the change and one verified correction in your own words. Draft §9 entry: Codex (API coding agent, November 2026) helped reconcile specifications, implement the auth slice and tests, and prepare the RLS checks and evidence. Verification used the actual branch and migrations, expanded suite output and LCOV, and clean static analysis. The SQL and provider cases were run against disposable local stacks. Integrated native and mobile acceptance remain pending. Appendix B still requires the later clean-clone transcript following Anshika's §3.1 on the release candidate.

Next, verify the integrated workout home, release callback delivery, and iOS behavior. Connect policy text and account resources after David, Shreya and Anshika provide them. Update §§4.4, 4.7, 5.1 and 5.2 to match the release candidate.


## Deletion follow-up

The [deletion integration and verification record](account-deletion-implementation.md) adds 13 targeted Flutter passes, including real SQLite and simulated sync cleanup, and a passing Android process-restart check after deletion. Production deletion remains disabled pending U-7/T-5 and actual integration. The earlier 40-test full default run remains historical evidence.
