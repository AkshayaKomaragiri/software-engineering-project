# Rep Rank P3 final testing evidence

Application commit `1fa3336268ec856d50d225f7cee70255c52936c1`. [Candidate PR #41](https://github.com/AkshayaKomaragiri/software-engineering-project/pull/41). **Revised inventory: 14 PASS, 4 PARTIAL, 0 FAIL, 1 NOT RUN.** The [December 10 reconnect audit](sync-reconnect-finding.md) reclassified T07 and T14. The original execution recorded 16 PASS, 2 PARTIAL, 0 FAIL, 1 NOT RUN. Historical results and artifacts are preserved. T18 and T19 remain partial across platforms. T16 has zero qualifying cold starts.

## Evidence key

- **E01 · Android acceptance:** 11 integrated emulator scenarios passed. The evidence originated from AI-assisted operation of real emulators and a disposable Supabase backend. Offline force-stop History was independently corroborated by the measured no-default-network state. Selected screenshots are included below; the Android device checks do not establish physical-device behavior. iPhone 18 Pro / iOS 27.2 simulator results at the same SHA were reported by the operator (8 passed). Original iOS logs and screenshots were unavailable for independent inspection. See [iOS simulator scenario and screenshot index](evidence/1fa3336/ios-simulator-execution.md).
- **E02 · Final follow-up:** T02, T05, T06, T09 and T15 passed on the unchanged candidate. T08 passed at the RPC boundary after the first response was discarded. T14 demonstrated convergence in one Android reconnect order. The revised assessment and component evidence appear below. The [historical provider and RLS evidence](https://github.com/AkshayaKomaragiri/software-engineering-project/blob/d8cb68f838fa52b274eb08b7164c3459413017a7/docs/p3/veda-p3-evidence-notes.md#database-assertions-and-endpoint-scenarios) records 65/65 pgTAP assertions on an earlier auth schema baseline. The equivalent-tree Mac opt-in provider case passed separately. Neither result is part of the default 113 tests. Exact-candidate T08 and T15 evidence is included separately. The T15 token and ownership results do not verify bcrypt or its work factor; direct verification of factor 12 remains open.
- **E03 · Quality:** Android 17, 420 dpi, 1080×2400. T18 exercised all four portrait/landscape/portrait round trips with draft retention. T19 recorded Android accessibility bounds and 16/16 sampled edge taps; 24 dp maps to 63 physical px at 420 dpi under the documented native CSS-layout comparison. It does not establish all hit perimeters or iOS behavior. T16 guest throughput was 21.27–32.07 Mbps and did not establish the required 307–314 Mbps. The debug APK also does not satisfy the release build condition.
- **E04 · Automation:** [exact-SHA Actions run](https://github.com/AkshayaKomaragiri/software-engineering-project/actions/runs/48218951162) and [draft PR Actions run](https://github.com/AkshayaKomaragiri/software-engineering-project/actions/runs/48218831805) passed. Default Flutter: 113 passed, one opt-in skip and zero failures; the 24 SQLite/sync cases are included. Exact run coverage: 2,227/3,028 lines (73.55%). Windows: 2,225/3,028 (73.48%). No branch or mutation result. [Oracle audit](evidence/1fa3336/oracle-audit.md): 0/113 with no assertion, 0/113 no-throw-only. Complexity: 733 scanned, maximum 10, zero violations. [Exact run metadata](evidence/1fa3336/run-48218951162.json), [PR run metadata](evidence/1fa3336/run-48218831805.json).

## December 10 reconnect reassessment

The [reconnect finding](sync-reconnect-finding.md) preserves the offline durability and manual recovery results and records the failed automatic retry subcriterion. It also separates the one tested T14 device order from the reverse-order and independent-addition cases covered at the component boundary. The [reference timeline](evidence/reconnect-audit/reference-timeline.json) came from a banner-only debug variant. It is supplemental to the exact-SHA CI and original acceptance artifacts.

## Supplemental hosted and Android UI evidence

The [hosted regression report](hosted-regression.md) records launch and API readiness separately from the functionally verified local results above. All hosted authenticated scenarios are marked NOT RUN.

On the verified local Android build at the tested application SHA, Today, History, Progress, and Account stretched during a held drag at the scroll boundary. All four returned pixel-for-pixel to their starting content after release in the sampled content region. This matches Android Material 3 overscroll. The four screens remained navigable through portrait → landscape → portrait. In landscape, dragging dismissed the search keyboard and exposed results while preserving the query. Workout entry retained 135 lb, 3 sets, and 8 reps through rotation and keyboard dismissal, displayed 171 lb estimated 1RM, and exposed Save after scrolling. The draft was discarded. No persistent UI defect was reproduced, and no application source correction was necessary. This investigation does not change the formal inventory or tested SHA. [Flutter scroll behavior](https://api.flutter.dev/flutter/material/MaterialScrollBehavior-class.html)

## Final-schema local database verification

A disposable local project on port 56322 used the six SQL migrations and two database test files from PR #42 head `1b725f66abb91ee6eec3a4b7f583d23b36ef08aa`. These files match PR #41 and the tested application commit. Supabase CLI 3.6.0 completed `supabase db reset --no-seed` and `supabase test db`. The isolated config used separate ports and project ID, and skipped the untracked seed path. The receipt migration `20261205000000` was present in migration history.

| Suite | Assertions | Passed | Failed |
| --- | ---: | ---: | ---: |
| `sync_entry.test.sql` (T-SYNC-11 through T-SYNC-19) | 20 | 20 | 0 |
| `workout_rls.test.sql` | 65 | 65 | 0 |
| Total | 85 | 85 | 0 |

The sync SQL output independently confirmed an assertion for every ID from T-SYNC-11 to T-SYNC-19. See the [sanitized reset log](evidence/final-schema-pgtap/reset.log), [sanitized pgTAP harness log](evidence/final-schema-pgtap/pgtap.log), [per-assertion sync output](evidence/final-schema-pgtap/sync-entry-assertions.tap), and [schema provenance and SHA-256 manifest](evidence/final-schema-pgtap/schema-provenance.json). The configured seed file was absent from the tracked tree. The disposable run skipped seeding and the tests supplied their own fixtures. This local final-schema run supplements the earlier 65/65 result and does not change the Flutter CI metrics or the revised acceptance inventory. It checks the database boundary. Client reconnect scheduling, the outstanding T14 two-emulator cases, hosted migration state and authenticated hosted workflows remain governed by their separate evidence.

## PR #37 logging and prior-performance limitations

[Anshika acknowledged both edge cases](https://github.com/AkshayaKomaragiri/software-engineering-project/pull/37#issuecomment-7604380153). They remain follow-up work on the tested candidate. This audit confirmed the code paths by inspection. It did not run a new app-level regression for either case.

- **UC-02 / ADR-02, editing an entry deleted on another device.** An edit form can retain a live snapshot after a remote tombstone is applied. When the session still resolves, such as when another live entry remains, `updateEntry` checks the session date and saves the snapshot with a newer timestamp without re-reading the specific entry. The deleted entry can reappear. A follow-up should re-read the entry, reject a tombstoned or missing record, and test this on two devices signed in to the same synthetic account.
- **FR-03 / UC-01, previous performance across same-day sessions.** `latestPerformance` selects the newest matching entry within the first matching session in History order, then stops. With multiple sessions on one day, that may return an older lift for the selected exercise. A follow-up should compare the matching live entries across sessions by workout day and entry time. The existing T04 pass covers its observed fixture and leaves this same-day variant open.

See [update and session lookup](https://github.com/AkshayaKomaragiri/software-engineering-project/blob/1fa3336/rep_rank/lib/workout/components/logging/rep_rank_workout_logging_service.dart#L101-L155) and [prior-performance selection](https://github.com/AkshayaKomaragiri/software-engineering-project/blob/1fa3336/rep_rank/lib/workout/components/logging/rep_rank_workout_logging_service.dart#L170-L188).

## Historical PR #25 draft

The [original contribution draft at the PR #25 merge](https://github.com/AkshayaKomaragiri/software-engineering-project/blob/7e0ab4a765f53813fffba4e1ad3486d8aaf3bdbb/docs/p3/veda-p3-submission-drafts.md) is preserved. Its earlier execution statuses are historical. Use this index for final candidate results. The draft is absent from the evidence branch base, so this notice links to it without duplicating the historical document.

## Original inventory

| ID | Original requirement and expected result | Actual steps and observed result | Status | Evidence or remaining work |
| --- | --- | --- | --- | --- |
| T01 | FR-01 / UC-01. Save known weight, sets and reps. Read back the exact entered values. | Saved 135 lb, 3 × 10 on integrated Android. History matched all three inputs. | PASS | [Entry](evidence/1fa3336/Android__04-record-form.png), [History](evidence/1fa3336/Android__07-offline-workout-detail.png) |
| T02 | FR-01 / UC-01 A3. Missing or invalid weight, sets or reps must identify the invalid field, retain valid inputs and save nothing. | On a fresh Android account, held valid companions at 135 lb, 3 sets or 8 reps as appropriate. Submitted each blank field, negative weight, zero sets and reps, text and non-finite weight, fractional counts, and values above each cap. All 13 showed the correct field error, retained valid companions and showed no save confirmation. History and the server remained empty. | PASS | [Case assertions and UI text](evidence/1fa3336/Follow-up__T02-invalid-fields.json), [empty History](evidence/1fa3336/Follow-up__T02-history-after.png), [no-save result](evidence/1fa3336/Follow-up__T02-no-save.json). Individual captures are named T02-<case>.png. |
| T03 | FR-02 / UC-02. Close and reopen the app and see the saved workout unchanged. | Forced the Android process to stop and reopened without an active network. History retained the original date and 135 lb, 3 × 10. The iOS simulator run also reported persistence. | PASS | [Network](evidence/1fa3336/Android__offline-network.txt), relaunch (see scoped summary above), [History](evidence/1fa3336/Android__07-offline-workout-detail.png) |
| T04 | FR-03 / UC-01. Select an exercise with multiple logs and show its most recent performance. | Selected Bench Press with two dated logs and saw the newer Dec 7, 126 lb entry. | PASS | [Previous performance](evidence/1fa3336/Android__27-most-recent-among-two-workouts.png), Flutter results (see scoped summary above) |
| T05 | FR-04 / UC-03. Show correct estimated 1RM on three dates, including 100 lb at 5 reps ≈116.67 lb. | Seeded the original dated values on Bench Press, including competing same-day values, another exercise and a deleted outlier. Android showed Nov 28, 29, and 30 at 100, 116.7, and 120 lb, respectively. The unchanged production calculator returned 100, 116.66666666666667, and 120 lb. The chart uses one decimal for the non-integral label and excluded the other exercise and deleted point. | PASS | [Seeded inputs](evidence/1fa3336/Follow-up__T05-fixture.json), [chart](evidence/1fa3336/Follow-up__T05-three-date-progress.png), [calculator](evidence/1fa3336/Follow-up__T05-exact-calculator.log) |
| T06 | FR-09 / UC-05 / ADR-02. Save on A while online, sign into B with the same account, and retrieve the same workout from the cloud. | Verified A had an active network, entered a new workout at 100 lb, 3 × 5 and confirmed the single owner cloud record with the same values. The peer was signed out until after the save. Signed in on B and retrieved the identical workout. A different account saw zero rows. | PASS | Active network (see scoped summary above), [A save](evidence/1fa3336/Follow-up__T06-A-online-save.png), [cloud result](evidence/1fa3336/Follow-up__T06-cloud.json), [B History](evidence/1fa3336/Follow-up__T06-B-retrieved.png) |
| T07 | FR-02 / FR-09 / ADR-02. Save and reopen offline, then verify automatic retry on reconnect and exact server recovery. | **PASS** offline save and exact History after relaunch. **FAIL** automatic reconnect retry in the reference sequence. The workout remained pending after connectivity returned. **PASS** manual recovery. Sync now cleared the queue and the server held the same entry with three 135 lb x 10 sets. | PARTIAL | [Original offline History](evidence/1fa3336/Android__07-offline-workout-detail.png), [reference timeline](evidence/reconnect-audit/reference-timeline.json), [local/server comparison](evidence/reconnect-audit/server-verification-sanitized.csv), [finding](sync-reconnect-finding.md) |
| T08 | ADR-02. Verify RPC replay idempotency after the first upload response goes unread. | The original upload committed. The identical replay returned false and left one session, one entry and two sets with the same IDs and values. | PASS | [Before and after replay](evidence/1fa3336/Follow-up__T08-lost-ack-replay.json). This case covers the RPC boundary. App-level acknowledgment handling and retry scheduling were outside this test. |
| T09 | FR-08 / UC-05. Wrong credentials deny private access and correct credentials grant it. | On Android, entered a wrong password for the new test account. The app displayed “The email or password is incorrect” and stayed signed out. Entered the correct password for the same account, accepted the privacy gate, and reached private Today navigation. | PASS | Wrong password (see scoped summary above), private Today (see scoped summary above) |
| T10 | QAS-02 / ADR-03 / UC-05 E3. B cannot retrieve A's private workout. | Queried A's exact row while authenticated as B. B returned zero rows, A returned one, and integrated Android B had empty History. | PASS | [Final same-row probe](evidence/1fa3336/Follow-up__T15-token-matrix.json), [Android B](evidence/1fa3336/Android__17-account-b-empty.png) |
| T11 | QAS-02 / ADR-03. Deny B's attempt to insert under A, creating no row for A. | B's real provider insert returned HTTP 403 / SQLSTATE 42501. A still saw one original workout and zero rows with the attempted inserted ID. | PASS | [Authorization matrix](evidence/1fa3336/Follow-up__T15-token-matrix.json), equivalent-tree provider case (see scoped summary above) |
| T12 | FR-10 / UC-01. Search by name and select a matching exercise for logging. | Searched for Bench Press, selected it, and saved the workout from its entry form. | PASS | [Search](evidence/1fa3336/Android__03-exercise-search.png), [form](evidence/1fa3336/Android__04-record-form.png) |
| T13 | FR-07 / UC-04. Create a new email account through the configured third-party provider. | Two integrated Android registrations created accounts through local Supabase. Email confirmation was disabled in this environment. | PASS | Android acceptance (see scoped summary above), provider result (see scoped summary above) |
| T14 | ADR-02 / P2 Q-02. Verify later-revision convergence in both reconnect orders and preservation of independent offline additions. | In the original two-emulator run B synced before A. Both emulators and the server converged on the same 110 lb revision. The reverse order and independent additions passed in focused component tests with separate SQLite stores, a fake cloud, and explicit sync calls. Those cases remain unverified with two emulators against Supabase. | PARTIAL | [Original chronology](evidence/1fa3336/Follow-up__T14-timeline.json), [A History](evidence/1fa3336/Follow-up__T14-final-5554.png), [B History](evidence/1fa3336/Follow-up__T14-final-5556.png), [focused rerun](evidence/reconnect-audit/focused-component-rerun.log). The original chronology does not establish the retry trigger. |
| T15 | QR-01 / QAS-02. On the same protected workout row, valid owner gets HTTP 200/one row, malformed and expired tokens get 401, no user token and B get zero rows, B cannot insert for A, and A retains one. | Used an owner workout session on the final disposable schema and the same REST filter for every read. A real 60-second signed token returned 200/one row while valid, then 401 after expiry. Malformed returned 401, anonymous and B returned 200/zero rows, B's insert returned 403/42501, and A's controls found one original row and no unauthorized row. The short-expiry auth instance shared only the disposable test backend and was stopped and removed afterward. | PASS | [Token, read and write statuses](evidence/1fa3336/Follow-up__T15-token-matrix.json) |
| T16 | QR-02 / QAS-01. At 307–314 Mbps, ten process-cold launches per supported Android and iOS release profile must each reach first interactivity in under 2.0 s. | Six Android emulator-host measurements ranged from 21.27 to 32.07 Mbps. None qualified. The installed debug APK and lack of first-interactive instrumentation also prevent a qualifying release-profile series. No qualifying launches were timed. | NOT RUN | Throughput trials and method (see scoped summary above). Ten release-profile measurements per platform remain open. |
| T17 | QR-03 / QAS-03. Exact candidate CI must pass, with maximum complexity ≤10 and zero violations. | Verified checkout of the submitted SHA and the successful CI step. **733 functions, max 10, zero violations.** | PASS | [Exact SHA CI](https://github.com/AkshayaKomaragiri/software-engineering-project/actions/runs/48218951162), CI log (see scoped summary above) |
| T18 | QR-04. All four primary screens on both platforms remain usable through portrait → landscape → portrait, including keyboard and workout entry, without crash, lost values or trapped controls. | Android passed the four screen round trips, landscape navigation and exercised primary actions. The Bench Press query and 137.5 lb, 4 sets and 9 reps survived the keyboard-visible rotations. Dismissing the landscape keyboard restored access to results and Save entry. Integrated iOS round trips remain unverified. | PARTIAL | Android screenshots and execution log (see scoped summary above). |
| T19 | QR-05. Actual hit regions ≥24 × 24 CSS px with documented unit mapping and correct edge-tap activation. | Measured Android accessibility bounds at 420 dpi (2.625 px/dp) and checked 16 edge taps. All sampled taps invoked the intended action. No sampled full target was confirmed below 24 dp per side under the documented native mapping. iOS and unsampled perimeters remain unverified. | PARTIAL | Native measurements, mapping and edge results (see scoped summary above). |

## Reproduction

From `rep_rank/` on Flutter 3.50.1/Dart 3.14.0:

```sh
flutter pub get
flutter analyze --no-pub
flutter test --no-pub --coverage --reporter expanded
flutter test --no-pub --reporter expanded test/local_store test/sync
dart run tool/complexity.dart --max 10 lib
```

See [the integrated setup notes](https://github.com/AkshayaKomaragiri/software-engineering-project/blob/1fa3336268ec856d50d225f7cee70255c52936c1/docs/p3/integration-verification.md) for a disposable Supabase project and Android debug build. A separate authentic provider run uses only disposable accounts and configuration. No production credentials or configuration are required for this evidence.

## Selected evidence files

Every item in this directory applies to the application SHA above, except that the oracle audit script is an audit utility and did not modify the application. Original raw logs and sensitive-screen candidates were kept out of this proposed publication set. Action logs and artifacts remain accessible from their run IDs.

- [Android Quality/T16-local-network-probe.json](evidence/1fa3336/Android-Quality__T16-local-network-probe.json)
- [Android Quality/T18-entry-return-values.png](evidence/1fa3336/Android-Quality__T18-entry-return-values.png)
- [Android Quality/T18-progress-landscape-estimates-visible.png](evidence/1fa3336/Android-Quality__T18-progress-landscape-estimates-visible.png)
- [Android Quality/T18-search-landscape-after-dismiss.png](evidence/1fa3336/Android-Quality__T18-search-landscape-after-dismiss.png)
- [Android Quality/T19-android-measurements.csv](evidence/1fa3336/Android-Quality__T19-android-measurements.csv)
- [Android Quality/T19-edge-results.json](evidence/1fa3336/Android-Quality__T19-edge-results.json)
- [Android/03-exercise-search.png](evidence/1fa3336/Android__03-exercise-search.png)
- [Android/04-record-form.png](evidence/1fa3336/Android__04-record-form.png)
- [Android/07-offline-workout-detail.png](evidence/1fa3336/Android__07-offline-workout-detail.png)
- [Android/17-account-b-empty.png](evidence/1fa3336/Android__17-account-b-empty.png)
- [Android/27-most-recent-among-two-workouts.png](evidence/1fa3336/Android__27-most-recent-among-two-workouts.png)
- [Android/offline-network.txt](evidence/1fa3336/Android__offline-network.txt)
- [Follow-up/T02-history-after.png](evidence/1fa3336/Follow-up__T02-history-after.png)
- [Follow-up/T02-invalid-fields.json](evidence/1fa3336/Follow-up__T02-invalid-fields.json)
- [Follow-up/T02-no-save.json](evidence/1fa3336/Follow-up__T02-no-save.json)
- [Follow-up/T05-exact-calculator.log](evidence/1fa3336/Follow-up__T05-exact-calculator.log)
- [Follow-up/T05-fixture.json](evidence/1fa3336/Follow-up__T05-fixture.json)
- [Follow-up/T05-three-date-progress.png](evidence/1fa3336/Follow-up__T05-three-date-progress.png)
- [Follow-up/T06-A-online-save.png](evidence/1fa3336/Follow-up__T06-A-online-save.png)
- [Follow-up/T06-B-retrieved.png](evidence/1fa3336/Follow-up__T06-B-retrieved.png)
- [Follow-up/T06-cloud.json](evidence/1fa3336/Follow-up__T06-cloud.json)
- [Follow-up/T08-lost-ack-replay.json](evidence/1fa3336/Follow-up__T08-lost-ack-replay.json)
- [Follow-up/T14-final-5554.png](evidence/1fa3336/Follow-up__T14-final-5554.png)
- [Follow-up/T14-final-5556.png](evidence/1fa3336/Follow-up__T14-final-5556.png)
- [Follow-up/T14-timeline.json](evidence/1fa3336/Follow-up__T14-timeline.json)
- [Follow-up/T15-token-matrix.json](evidence/1fa3336/Follow-up__T15-token-matrix.json)
- [GitHub/coverage-48218951162/lcov.info](evidence/1fa3336/GitHub__coverage-48218951162__lcov.info)
- [Windows/complexity.log](evidence/1fa3336/Windows__complexity.log)
- [Windows/coverage-summary.txt](evidence/1fa3336/Windows__coverage-summary.txt)
