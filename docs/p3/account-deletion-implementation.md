# Account deletion implementation and verification

**Conditional on U-7/T-5 approval.** The production client has deletion disabled and no SQLite purge callback. The Edge Function independently requires an explicit server-side enable flag. Only the disposable local stack was enabled for verification.

## Implementation and integration

- `supabase/functions/delete-my-account/index.ts` verifies the caller with Supabase Auth, requires a current password via fresh password authentication, verifies that both identities match, and hard-deletes that UUID through Auth Admin. The caller cannot supply a target UUID. Administrative credentials stay in the function environment. Existing profile and workout foreign keys perform the cascade.
- The additive `20261130190000_account_deletion_receipts.sql` migration stores a hashed receipt in a service-role-only table with RLS. The function erases the account UUID from a confirmed receipt. The receipt-status request uses possession of a 256-bit random capability, returns only status, and cannot delete accounts. This is why this function has gateway JWT verification disabled. Every destructive request independently verifies an ordinary user token and fresh password inside the Edge Function. Keep receipt values and request bodies out of logs.
- The Dart `AccountDeletionController` journals the intent before scope shutdown. Before the request, it awaits the existing `AccountScope.onClose` callbacks in reverse order. The temporary control requires the exact word `DELETE` and current password. The gate blocks private and sign-in routes while an intent is unresolved.
- A first explicit rejection unlocks the account and preserves local data. A timeout or unknown result leaves the journal locked. Check the same receipt, or reauthenticate the original account to resubmit the same operation. A generic unauthorized response cannot prove deletion. The app can resolve an interrupted backend acknowledgment after Auth confirms the user is absent. Receipts are usable for seven days. An unresolved receipt past that window needs support intervention. Arrange periodic removal of expired rows before rollout.
- On confirmed deletion the gateway clears only the target account’s active and persisted session. Then the controller calls the storage purger and removes privacy receipts for every policy version in the target account and project. Local failures retain the confirmed journal for retry. A confirmed retry performs local work without resubmitting cloud deletion.
- Shreya supplies a retryable `PurgeAccountFiles` callback to remove the already-closed SQLite database and companion files for the given UUID. Register SQLite closure first on `AccountScope`. Anshika registers sync shutdown second so reverse-order closure drains sync before closing SQLite. Both must stop work from closed scopes and ignore stale results. Neither teammate component was implemented in this change.
- After approval and storage/sync integration, wire the temporary or final account action with `AccountDeletionButton(controller: ..., scope: ...)`. Enable the controller and function only after an owner reviews the production configuration, provider rate limits, receipt retention and effects on other devices. Existing app session persistence uses the SDK’s previous key. Other account data and policy receipts stay scoped to their UUID and project. The change cannot erase an offline copy on another device.

## Disposable verification

**Results.** Static analysis found no issues. The default Flutter suite passed 40 tests, including 11 new deletion regressions. The existing opt-in auth provider suite was skipped by the default runner. Node reported six passes, counting the parent suite and five deletion subtests, with zero failures. The local deletion-enabled Edge runtime was stopped after verification.

The Flutter suite runs in `rep_rank/` with `flutter analyze --no-pub` and `flutter test --no-pub --reporter expanded`. Deletion regressions cover disabled or invalid requests, journal and closure ordering, simultaneous close, retry after teardown or filesystem failure, switching accounts, original identity recovery, privacy keys, scoped session cleanup, and a restored pending gate.

The endpoint checks run in `supabase/tests/account_deletion_local.mjs` using the existing disposable loopback stack at port 55321. They create synthetic users and confirm that a valid request removes only the caller, its workout tree, and Auth sessions. They also verify anonymous and invalid-token denial, rejected password and injected target fields, cross-account isolation, receipt lookup and pending receipt reconciliation, and rejection of stale refresh or private operations. The shared catalog survives. Privileged container SQL is used to observe underlying cascade counts. Ordinary client API assertions use only the local public key and each fixture account’s own session.

To reproduce, apply the additive migration only to the disposable database and copy the function into that stack’s `supabase/functions/delete-my-account/`. Serve it locally with `supabase functions serve delete-my-account --no-verify-jwt --env-file <local-test-file>`, where the local test file sets `REP_RANK_ACCOUNT_DELETION_ENABLED=true`. Supply that stack’s public key through `REP_RANK_PROVIDER_PUBLIC_KEY` and run `node --test supabase/tests/account_deletion_local.mjs` from the auth worktree. Stop the local Edge runtime after verification. Hosted deployment and Android, Windows native and storage/sync integration tests are outside this deletion run.


## Integration contract and focused regression follow-up

Commit 7003b38 rechecks the original authenticated account after the durable submission journal write. If the SDK changes accounts during that write, the controller sends no request, preserves the journal, and requires the original account to retry. The existing gateway identity check and server-side password proof remain in place.

No production SQLite or sync implementation was located under the Flutter app roots of the fetched remote refs. The backend branch contains the cloud schema, and the spike storage/sync examples are separate. The existing interfaces are sufficient. Register cleanup before starting account-specific work and keep teardown retryable:

~~~dart
// Shreya opens the verified account's store and registers it first.
scope.onClose(() => store.close());

// Anshika registers sync second. AccountScope invokes this first.
scope.onClose(() => sync.stopAndDrain());

// In each sync completion, check before applying UI or storage effects.
if (!scope.isActive) return;

// Authentication wiring injects this owner-provided implementation.
final PurgeAccountFiles purge = storageOwner.purgeClosedAccountFiles;
~~~

- **Shreya** supplies per-UUID closure and an idempotent purge of that account's closed database, its WAL/SHM files and any account-scoped local settings. A missing target file must be safe on retry. Never enumerate and clear every account's files.
- **Anshika** stops scheduling, cancels retry timers and drains in-flight work before SQLite closes. Check the owning scope immediately before each local write or UI effect, including after awaited calls. A request sent before closure cannot be unsent; the remote provider still enforces the signed account.
- **David** supplies the final versioned privacy policy based on the actual collected data and deletion/retention behavior. The gate and receipt store are ready to accept it.
- **Tanishq** connects the account action to the existing controller and scope, retaining current-password proof, exact DELETE confirmation, the pending screen and the signed-out result.
- **Akshaya** reviews the existing caller-only Edge Function, service-side configuration, the additive receipt migration and retention, and the final provider settings after U-7/T-5 approval. The Edge Function differs from the proposed Postgres-function default. Approval and integration verification are still prerequisites to enable production.

### Real SQLite and simulated sync

From rep_rank:

~~~powershell
flutter test --no-pub --reporter expanded test/account_deletion_test.dart
flutter analyze --no-pub
~~~

**13 passed, zero failed; analysis clean.** These are the targeted deletion tests and include the 11 existing regressions. Two added cases at 7003b38 cover the journal-write account change and a real two-database SQLite fixture with simulated in-flight sync. In the second case, the scope invalidated before the simulated upload completed, the stale result was discarded, and SQLite closure preceded the only cloud gateway invocation. An injected purge failure retained the confirmed marker; retry removed only the target file and receipt without a receipt lookup or repeated delete. The second database, its setting, and its privacy receipt survived. SQLite is a dev dependency and both test implementations are confined to test code. This test simulates the gateway and sync; earlier disposable endpoint runs provide the cloud and authorization evidence.
### Android restart after confirmed deletion

Android 17 API 37 emulator-5554 used the existing isolated debug fixture and the disposable project on port 55321. After deletion, the sign-in screen returned. The process was force-stopped and relaunched without clearing app data. Activity Manager reported COLD, PIDs changed from 15410 to 15991, and the new process showed sign-in without restoring the deleted session, policy or pending screen. The deleted account's original credentials were rejected. The fixture reported scope closure, synthetic file removal and privacy receipt removal. This is separate from the on-disk SQLite regression above. The local Edge runtime was stopped afterward.

From rep_rank, using the disposable Edge runtime setup above and a private define JSON with the public client key, endpoint http://10.0.2.2:55321, a unique REP_RANK_ANDROID_FIXTURE_ID and REP_RANK_ANDROID_DELETION_FIXTURE=true:

~~~powershell
flutter build apk --debug --target-platform android-x64 --target=integration_test/android_auth_fixture.dart "--dart-define-from-file=$fixtureDefines"
$adb = Join-Path $env:LOCALAPPDATA 'Android/Sdk/platform-tools/adb.exe'
& $adb -s emulator-5554 install -r build/app/outputs/flutter-apk/app-debug.apk
& $adb -s emulator-5554 shell am start -W -n com.example.rep_rank/.MainActivity
# Register a unique example.com account, accept the fixture policy, then delete.
& $adb -s emulator-5554 shell pidof com.example.rep_rank
& $adb -s emulator-5554 shell am force-stop com.example.rep_rank
& $adb -s emulator-5554 shell am start -W -n com.example.rep_rank/.MainActivity
& $adb -s emulator-5554 shell pidof com.example.rep_rank
# Check signed-out UI and retry the deleted credential in the form.
& $adb -s emulator-5554 logcat -d -s flutter:I | Select-String 'ANDROID_AUTH_FIXTURE:'
~~~