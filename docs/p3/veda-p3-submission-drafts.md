# Rep Rank P3 submission drafts for Veda Manchana

Evidence snapshot: approved [P2](https://github.com/AkshayaKomaragiri/software-engineering-project/blob/6cd99b9/P2%20Team%203-Final.pdf), [requirements compliance checklist](requirements-compliance-checklist.md) at `ac04a0e), [testing evidence](veda-traceability.md) at `f1bc48e`, and [authentication PR #30](https://github.com/AkshayaKomaragiri/software-engineering-project/pull/30) at `6f8b0af`. Tables follow the supplied, partially completed P3 template. Copy the numbered sections into the team report. The companion [command and reflection notes](veda-p3-evidence-notes.md) are supporting evidence, outside the report's page budgets. Release states apply to this snapshot and should be reconciled with the final submission ref.

## 0.2 Individual contribution record for P3

| Team member | What this person produced for P3 (name the sections and files) | Evidence | Verifiable at |
|---|---|---|---|
| Veda Manchana | Drafted §4.1 risk selection, §4.2 partitions, and §4.3 T01–T14 in `docs/p3/veda-testing-plan.md`. Wrote T09 prototype widget cases, a notes-only SQLite persistence case, and workout acceptance fixture oracles. Produced the Auth Gateway, temporary auth screens, privacy gate and account-scope cleanup, conditional deletion, and local provider, SQL, and native verification. Prepared §§4.4, 4.7, 5.1–5.2 and §9 evidence. | Testing `29edc42`, `15c3c8a`, `219a777`, `f4ebbd1`, `770f046`, `f1bc48e`, `ac04a0e`. Auth `5dce601`, `f7bd34c`, `0301a9a`, `fbcd61d`, `69664bd`, `badf965`, `6f8b0af`. | [PR #25](https://github.com/AkshayaKomaragiri/software-engineering-project/pull/25) · [PR #30](https://github.com/AkshayaKomaragiri/software-engineering-project/pull/30) |

December 3 contribution additions under veda-manchana: f4ea367 QR-03 fixes, fd6b9e2 P2 spike restoration and PR #30 review follow-up, and the isolated 68-test integration regression. Independent UI review of 8efe186 used source inspection, Flutter tests and fixture renders, with Back and confirmation-copy findings. Physical iPhone Debug and signed Release auth evidence is at 59dedb8/9b02dc6. See [December 3 evidence](veda-p3-evidence-notes.md#december-3-integration-regression-and-qr-03-evidence).

## 4.3 Test inventory and oracle sources

“Not run” refers to integrated workout acceptance. The local provider and SQL results use synthetic accounts and the actual local schema. The Android verification uses the production Flutter auth entry point and an isolated provider configuration. The separate Android privacy/deletion fixture uses synthetic policy and file resources.

| ID | What it exercises | Oracle — the expected result | Source of that oracle | Result |
|---|---|---|---|---|
| T01 | Save known weight, sets and reps | Saved values exactly match input. | FR-01; UC-01 (7)–(8) | Not run. |
| T02 | Submit missing or invalid workout values | Identify invalid fields, preserve other input, and make no save. | UC-01 A3 (8); FR-01 | Not run. |
| T03 | Reopen workout history after app restart | The same workout and values are present. | FR-02; UC-02 (2)–(4) | Not run on workouts. A separate notes-only SQLite test was written at `219a777`. |
| T04 | Select an exercise with several prior logs | Show the latest recorded values for that exercise. | FR-03; UC-01 (6) | Not run. |
| T05 | Plot estimated 1RM across three dates | Use weight × (1 + reps/30) and the selected exercise's highest estimate per date. 100 lb at 5 reps gives approximately 116.67 lb. | FR-04; UC-03; P2 §6.3 Progress | Not run. |
| T06 | Retrieve an online save on a second device | Same account sees the same saved workout values. | FR-09; UC-05 (4); ADR-02 | Not run on relational workouts. |
| T07 | Save offline, reopen and reconnect | Retain the local workout and sync it without loss. | FR-02; FR-09; ADR-02 | Not run on relational workouts. |
| T08 | Retry the same upload | One logical workout remains. | ADR-02; proposed retry-idempotency contract | Not run. Confirm retry contract. |
| T09 | Valid and invalid sign-in | Valid credentials open authenticated access. Invalid credentials keep private access closed and allow retry. | FR-08; UC-05 (4), A2 | **Pass, auth component.** Local SDK and Android native. Windows fixture supplementary. Integrated workout route pending. |
| T10 | B reads A's private workout | B cannot retrieve A's row. A can still retrieve it. | QR-01; CON-02; QAS-02; ADR-03 | **Pass, local SQL/API.** B saw 0 of 1 matching rows; A saw 1. Integrated device isolation pending. |
| T11 | B inserts a workout owned by A | Reject the write and preserve A's existing records. | CON-02; QAS-02; ADR-03 | **Pass, local SQL/API.** Cross-owner insert returned SQLSTATE `42501`. A still saw its one matching row. |
| T12 | Search and select an exercise by name | Find and select the matching catalog exercise. | FR-10; UC-01 (3)–(5) | Not run. |
| T13 | Register with a valid email | Provider creates the account. With confirmation enabled, local email confirms it and opens authenticated state. | FR-07; UC-04; ADR-03 | **Pass, auth component.** Real provider and Android debug/release-mode fixture confirmation. Physical iPhone local registration and confirmation passed. Final distributed routes remain pending. |
| T14 | Change a record offline on two devices | Both devices converge on the later edit. Independently created records survive. | ADR-02; P2 Q-02 | Not run. Equal timestamps remain unspecified. |

T01 and T12 have injected widget evidence. T-SYNC-01–10 support T06–T08/T14 at component scope. Real workout acceptance remains open. Earlier T09/T10/T11/T13 provider, SQL and native evidence retains its original scope.

## 4.4 Results

| Template field | Recorded result |
|---|---|
| Tests written / passing / failing | Latest full default auth suite: **43 passed, 0 failed**, with one opt-in provider suite skipped by design. The earlier deletion round had **40 passes**, including **11 deletion regressions**. Historical baseline **28 passed**, then **29** after T-AUTH-27. Separately: **2 real-provider cases passed** across two configurations. **65/65 pgTAP assertions passed** on the actual local schema. **5/5 deletion endpoint scenarios passed** (Node counted 6 including the parent suite). Windows: **1 full native harness case and 3 separate-process phases passed**, supplementary. Android: debug and isolated release-mode auth runtime completed on emulator-5554, including real mail delivery and restart during recovery. Isolated Android policy/deletion fixture passed, including a cold restart that stayed signed out and denial of the deleted credentials. Follow-up: **13 targeted deletion tests passed, 0 failed** at 7003b38. Physical iPhone authentication, local callbacks and privacy/deletion fixtures passed. Signed Release authenticated against the disposable backend. These results are separate from integrated acceptance. |
| How the suite is run | In `rep_rank/`, `flutter test --no-pub --reporter expanded` and `flutter analyze --no-pub`. Then run local-provider tests with `flutter test --no-pub --reporter expanded test/local_provider/local_auth_test.dart` against each disposable config. Run the pgTAP script through `docker exec … psql` and the deletion scenarios through `node --test supabase/tests/account_deletion_local.mjs` from the project root. Exact setup, full commands and Android/Windows reproduction are in the [evidence notes](veda-p3-evidence-notes.md). |
| Any test that is flaky, and why | No recurring flakiness recorded in final runs. The first account-switch widget assertion sampled before the queued rebuild, and the Windows fixture initially submitted before replacement password text settled. The harness changes advanced the frame with cleanup held and refocused/waited before retry, respectively. |
| Defects these tests actually found | Android debug had no matching auth callback activity; `dac5035` added its exact route. Release lacked an HTTPS auth App Link; `6f8b0af` supplied host/path from the callback build define. Android debug build initially failed on an obsolete Apple plugin; `b3ca3e7` removed its unused parent dependency. The first release build reused a stale debug plugin registrant; rebuilding with normal dependency refresh succeeded. SQL probing found owner hard deletes permitted and session tombstones leaving child rows unchanged; the local suite records behavior, and the sync/storage contract remains open. Deletion submission now rechecks identity after the asynchronous journal write (7003b38). No issue number is asserted where the evidence only names a commit or run. |

December 3 local regression: 68 passed, 0 failed, one opt-in provider suite skipped; clean analysis; QR-03 556 checked, max 10, zero violations. All 17 focused sync/checker cases are included in 68. f4ea367 corrected three QR-03 defects: authProblemFor 13 → 6 (helper 8), pending deletion build 13 → 2 (helper 8), and _isEndpoint 11 → 7 (helper 5). Separate auth regression: 43 passed, 0 failed, one skipped, clean analysis. See [December 3 evidence](veda-p3-evidence-notes.md#december-3-integration-regression-and-qr-03-evidence).

## 4.7 Known defects and limitations

L01 is the existing identifier. L02–L05 label the remaining gaps in this draft.

| ID | What is wrong | Effect on the user | Why it is still here |
|---|---|---|---|
| L01 | Android auth runtime setup blocker **closed** on emulator-5554. Distributed HTTPS App Link association is still unverified. | Emulator sign-in, confirmation and recovery work in the recorded configs. A production mail link might stay in the browser until association is configured. | Need approved HTTPS domain/path, final package ID, signing certificate fingerprint in `assetlinks.json` and provider allowlist. Windows is supplementary. |
| L02 | Integrated mobile acceptance and production callbacks are pending. | Physical iPhone authentication and local callbacks passed. Full workout navigation on both platforms and production iOS Universal Links remain unverified. | Need the integrated candidate and approved production callback configuration. |
| L03 | Final privacy policy, account-scoped SQLite and sync teardown are unverified. Production account deletion is disabled. | Workout access remains policy-gated. Android fixture proves sign-out and restart. A separate real SQLite fixture proves target-only cleanup and preserved settings/receipts. Actual workout data isolation and device file purge still need evidence. | Requires David's policy, Shreya's SQLite lifecycle and Anshika's sync hooks. Production deletion also requires U-7/T-5 approval. |
| L04 | Workout, history, progress, catalog and cross-device flows lack integrated evidence. SQL revisions and tombstone treatment drift from the local-first design. | Reliable offline saves, history, estimates and two-device convergence are unverified. A parent tombstone alone leaves child rows present. | Component handoffs and a reviewed data and conflict contract are pending. |
| L05 | Local complexity threshold passed on the patched candidate. Official CI and native timing/layout verification remain open. | Release-level quality remains unverified. | Test the final SHA with approved CI and native profiles. |


Platform Back remains open. Passing account-route teardown did not exercise platform Back. A failure between separate set delete and insert requests remains a real-provider verification case; no such failure was observed.

## 5.1 Requirements-to-code-to-evidence matrix

Code links carry the full repository path and exact line at `6f8b0af` unless the link points to the historical notes test at `219a777`. Schema references are persistence evidence. “WON’T” records the approved scope decision; component passes retain PARTIAL where release acceptance is open.

| ID | Requirement or decision | Design element | Code | Evidence | Status |
|---|---|---|---|---|---|
| FR-01 | Record weight, sets and reps | UC-01 (7)–(8), Workout Logging | [20261122172556_add_schema.sql:24](https://github.com/AkshayaKomaragiri/software-engineering-project/blob/6f8b0af/supabase/migrations/20261122172556_add_schema.sql#L24), [20261122172556_add_schema.sql:39](https://github.com/AkshayaKomaragiri/software-engineering-project/blob/6f8b0af/supabase/migrations/20261122172556_add_schema.sql#L39) (cloud only) | T01/T02 unrun, `ac04a0e` | NOT IMPLEMENTED |
| FR-02 | Retain workout history after restart | UC-02, Workout Records, ADR-02 | [20261122172556_add_schema.sql:24](https://github.com/AkshayaKomaragiri/software-engineering-project/blob/6f8b0af/supabase/migrations/20261122172556_add_schema.sql#L24); [sqlite_persistence_test.dart:9](https://github.com/AkshayaKomaragiri/software-engineering-project/blob/219a777/dev/spike/flutter_supabase_sync/test/sqlite_persistence_test.dart#L9) (notes) | T03 workout unrun, `219a777` notes test | NOT IMPLEMENTED |
| FR-03 | Show latest prior performance | UC-01 (6), A2 | [20261122172556_add_schema.sql:32](https://github.com/AkshayaKomaragiri/software-engineering-project/blob/6f8b0af/supabase/migrations/20261122172556_add_schema.sql#L32) (schema input) | T04 unrun, `ac04a0e` | NOT IMPLEMENTED |
| FR-04 | Estimated 1RM graph | UC-03, Progress §6.3 | No production calculator or graph located. | T05 formula fixtures, `f4ebbd1` | NOT IMPLEMENTED |
| FR-05 | Goal of 1–7 sessions | UC-06 | [20261122172556_add_schema.sql:16](https://github.com/AkshayaKomaragiri/software-engineering-project/blob/6f8b0af/supabase/migrations/20261122172556_add_schema.sql#L16) | SQL range, app case unrun, `dbda7af` / `ac04a0e` | PARTIAL |
| FR-06 | Competitive leaderboard | P2 §1.2 scope | No feature identified. | Excluded in approved P2 `6cd99b9` | WON’T |
| FR-07 | Third-party email registration | UC-04, Account Access | [supabase_auth_gateway.dart:101](https://github.com/AkshayaKomaragiri/software-engineering-project/blob/6f8b0af/rep_rank/lib/components/auth/supabase_auth_gateway.dart#L101), [20261122172556_add_schema.sql:54](https://github.com/AkshayaKomaragiri/software-engineering-project/blob/6f8b0af/supabase/migrations/20261122172556_add_schema.sql#L54) | T13, T-AUTH-05–07/15; `f7bd34c`, `badf965`, `6f8b0af` | PARTIAL |
| FR-08 | Authenticate before private access | UC-05 (0)–(4), A2–A4/A6 | [auth_gate.dart:25](https://github.com/AkshayaKomaragiri/software-engineering-project/blob/6f8b0af/rep_rank/lib/components/auth/auth_gate.dart#L25), [supabase_auth_gateway.dart:118](https://github.com/AkshayaKomaragiri/software-engineering-project/blob/6f8b0af/rep_rank/lib/components/auth/supabase_auth_gateway.dart#L118) | T09, T-AUTH-01–04/08/24–27; `0301a9a`, `badf965`, `6f8b0af` | PARTIAL |
| FR-09 | Same-account cross-device records | UC-05 (4), Workout Sync | [Sync source](https://github.com/AkshayaKomaragiri/software-engineering-project/blob/3770211/rep_rank/lib/workout/components/sync/rep_rank_sync_service.dart) | T-SYNC-01–10 pass with fake cloud and memory storage | PARTIAL |
| FR-10 | Exercise search and selection | UC-01 (3)–(5)/A1, Exercise Lookup | [20261122172556_add_schema.sql:2](https://github.com/AkshayaKomaragiri/software-engineering-project/blob/6f8b0af/supabase/migrations/20261122172556_add_schema.sql#L2) (catalog schema) | T12 unrun, `770f046` | NOT IMPLEMENTED |
| QR-01 | Verify provider tokens | QAS-02, Auth Gateway | [main.dart:36](https://github.com/AkshayaKomaragiri/software-engineering-project/blob/6f8b0af/rep_rank/lib/main.dart#L36), [20261125213027_add_rls.sql:30](https://github.com/AkshayaKomaragiri/software-engineering-project/blob/6f8b0af/supabase/migrations/20261125213027_add_rls.sql#L30) | T10/T11; HTTP 200/401/401, `f7bd34c` | PARTIAL |
| QR-02 | Cold start <2 seconds | QAS-01, supported mobile targets | [main.dart:64](https://github.com/AkshayaKomaragiri/software-engineering-project/blob/6f8b0af/rep_rank/lib/main.dart#L64) (entry point) | No qualifying timing, `6f8b0af` | NO EVIDENCE |
| QR-03 | Complexity ≤10 per method/function | QAS-03 | [CI workflow](https://github.com/AkshayaKomaragiri/software-engineering-project/blob/3770211/.github/workflows/rep-rank-ci.yml), auth fix f4ea367 | 556 checked, max 10, zero violations on patched 3770211 | PARTIAL |
| QR-04 | Support portrait and landscape | UI, ADR-04 | [temporary_auth_screens.dart:15](https://github.com/AkshayaKomaragiri/software-engineering-project/blob/6f8b0af/rep_rank/lib/ui/screens/temporary_auth_screens.dart#L15) (auth only) | No primary-screen sweep, `ac04a0e` | NO EVIDENCE |
| QR-05 | 24 × 24 CSS px touch target | UI accessibility | [temporary_auth_screens.dart:15](https://github.com/AkshayaKomaragiri/software-engineering-project/blob/6f8b0af/rep_rank/lib/ui/screens/temporary_auth_screens.dart#L15) (auth only) | No target measurements, `ac04a0e` | NO EVIDENCE |
| CON-01 | Android/iOS compatibility | ADR-04, Deployment §6.4 | [AndroidManifest.xml:5](https://github.com/AkshayaKomaragiri/software-engineering-project/blob/6f8b0af/rep_rank/android/app/src/authAppLink/AndroidManifest.xml#L5), [Info.plist:1](https://github.com/AkshayaKomaragiri/software-engineering-project/blob/6f8b0af/rep_rank/ios/Runner/Info.plist#L1) | Android debug/release-mode auth, `badf965`, `6f8b0af` | PARTIAL |
| CON-02 | Protect personal and workout data | Account Context, SQLite, QAS-02 | [account_scope.dart:7](https://github.com/AkshayaKomaragiri/software-engineering-project/blob/6f8b0af/rep_rank/lib/components/auth/account_scope.dart#L7), [privacy_acceptance.dart:16](https://github.com/AkshayaKomaragiri/software-engineering-project/blob/6f8b0af/rep_rank/lib/components/auth/privacy_acceptance.dart#L16), [20261125213027_add_rls.sql:30](https://github.com/AkshayaKomaragiri/software-engineering-project/blob/6f8b0af/supabase/migrations/20261125213027_add_rls.sql#L30) | T10/T11; T-AUTH-09/10/13/14; fixture, `f7bd34c`, `badf965` | PARTIAL |
| CON-03 | Avoid unsupported health claims | UC-03, Progress | No production graph/copy located. | No qualifying review, `ac04a0e` | NO EVIDENCE |
| ADR-01 | Layered Flutter/SQLite/Supabase | Component view §6.3 | [supabase_auth_gateway.dart:11](https://github.com/AkshayaKomaragiri/software-engineering-project/blob/6f8b0af/rep_rank/lib/components/auth/supabase_auth_gateway.dart#L11), [auth_gate.dart:25](https://github.com/AkshayaKomaragiri/software-engineering-project/blob/6f8b0af/rep_rank/lib/components/auth/auth_gate.dart#L25) | Auth component, `5dce601`; S-01 prototype, P2 §8 | PARTIAL |
| ADR-02 | Local-first storage and later edit wins | Workout Records, Workout Sync | [Sync source](https://github.com/AkshayaKomaragiri/software-engineering-project/blob/3770211/rep_rank/lib/workout/components/sync/rep_rank_sync_service.dart) and proposed migration | Synthetic revisions and retries pass; actual storage/sync unverified | PARTIAL |
| ADR-03 | Supabase Auth and Postgres | Managed Authentication, Cloud Workout Records | [supabase_auth_gateway.dart:11](https://github.com/AkshayaKomaragiri/software-engineering-project/blob/6f8b0af/rep_rank/lib/components/auth/supabase_auth_gateway.dart#L11), [20261125213027_add_rls.sql:37](https://github.com/AkshayaKomaragiri/software-engineering-project/blob/6f8b0af/supabase/migrations/20261125213027_add_rls.sql#L37) | Real provider and pgTAP, `f7bd34c` | PARTIAL |
| ADR-04 | Shared Flutter Android/iOS | Mobile deployment §6.4 | [main.dart:64](https://github.com/AkshayaKomaragiri/software-engineering-project/blob/6f8b0af/rep_rank/lib/main.dart#L64), [AndroidManifest.xml:5](https://github.com/AkshayaKomaragiri/software-engineering-project/blob/6f8b0af/rep_rank/android/app/src/authAppLink/AndroidManifest.xml#L5) | Android runtime, `badf965`, `6f8b0af` | PARTIAL |
| QAS-01 | 10 measured starts, <2 seconds | QR-02, §6.1 | [main.dart:64](https://github.com/AkshayaKomaragiri/software-engineering-project/blob/6f8b0af/rep_rank/lib/main.dart#L64) (startup) | Launch observations only, `6f8b0af` | NO EVIDENCE |
| QAS-02 | Deny missing/invalid/expired token and cross-owner access | QR-01, §6.1 | [20261125213027_add_rls.sql:30](https://github.com/AkshayaKomaragiri/software-engineering-project/blob/6f8b0af/supabase/migrations/20261125213027_add_rls.sql#L30), [20261125213027_add_rls.sql:56](https://github.com/AkshayaKomaragiri/software-engineering-project/blob/6f8b0af/supabase/migrations/20261125213027_add_rls.sql#L56) | T10/T11 and local token checks, `f7bd34c` | PARTIAL |
| QAS-03 | Fail PR above complexity 10 | QR-03, §6.1 | [CI workflow](https://github.com/AkshayaKomaragiri/software-engineering-project/blob/3770211/.github/workflows/rep-rank-ci.yml) | T-CI-01–07 pass locally; integrated PR enforcement pending | PARTIAL |
| U-6 | Password recovery, proposed scope | P2 §10.1, FR-08 | [supabase_auth_gateway.dart:269](https://github.com/AkshayaKomaragiri/software-engineering-project/blob/6f8b0af/rep_rank/lib/components/auth/supabase_auth_gateway.dart#L269), [AndroidManifest.xml:5](https://github.com/AkshayaKomaragiri/software-engineering-project/blob/6f8b0af/rep_rank/android/app/src/authAppLink/AndroidManifest.xml#L5) | T-AUTH-24, confirmed recovery and restart, `6f8b0af` | PARTIAL |
| U-7/T-5 | Conditional account deletion | M10, CON-02, scope cleanup | [account_deletion.dart:62](https://github.com/AkshayaKomaragiri/software-engineering-project/blob/6f8b0af/rep_rank/lib/components/auth/account_deletion.dart#L62), [index.ts:69](https://github.com/AkshayaKomaragiri/software-engineering-project/blob/6f8b0af/supabase/functions/delete-my-account/index.ts#L69) | 13 targeted cases, 5 prior endpoint scenarios, Android restart, `7003b38`, `90e3458` | PARTIAL |

## 5.2 Traceability gaps and remaining actions

| ID | What the gap is | What it means for the user, and what we would do next |
|---|---|---|
| FR-01 | Production logging absent | Wire validation and durable save, then confirm stored values. |
| FR-02 | Workout history/restart unverified | Persist and reopen an actual account workout with unchanged values. |
| FR-03 | No previous-performance lookup | Verify selected exercise lookup and first-entry behavior. |
| FR-04 | No estimates or progress graph | Check formula, daily maxima, dates and selected exercise on real graph. |
| FR-05 | Goal UI and persistence unverified | Decide optional scope; check 0/1/7/8 and persisted goal 4. |
| FR-06 | Approved scope exclusion | Record in §2.2. |
| FR-07 | Component passes on Android and iPhone; final integrated app open | Verify delivered sign-up UI and distributed callback. |
| FR-08 | Actual private workout routes unverified | Verify integrated gating, session restore and logout on both targets. |
| FR-09 | Sync engine and provider adapter not composed with production workout SQLite | Wire actual services and verify cross-device retrieval and retry. |
| FR-10 | No production catalog selection | Resolve catalog identity; verify match, no match and retry. |
| QR-01 | Local API passes; release config unverified | Verify production-equivalent access and record the real API test method. |
| QR-02 | Startup target open | Measure 10 cold launches per profile at 307–314 Mbps. |
| QR-03 | Local threshold verified on a patched candidate | Include f4ea367 and collect final CI evidence. |
| QR-04 | Landscape behavior unverified | Rotate and exercise final screens. |
| QR-05 | Touch accessibility unverified | Record measurement method and verify primary touch targets. |
| CON-01 | Integrated iOS acceptance and signed Android production route open | Use final signing/domain config and verify an integrated mobile build. |
| CON-02 | Final policy and persistent isolation open | Wire policy and actual SQLite/sync hooks, then exercise account switch. |
| CON-03 | Final estimate wording open | Review chart and promotional text; describe estimate, not fitness assessment. |
| ADR-01 | Production layers unassembled | Wire approved service boundaries and declare deviations. |
| ADR-02 | Real revision, tombstone and persistence contract remains unverified | Approve migration and check actual offline saves, conflicts and interrupted replacement. |
| ADR-03 | Workout sync and deployed config open | Verify release provider, protected data and runtime sync. |
| ADR-04 | Physical iPhone component verified; integrated mobile support open | Run the shared integrated build on both mobile platforms. |
| QAS-01 | Conditioned latency evidence missing | Capture supported device and network profile with all launch times. |
| QAS-02 | Local security passes; final environment not tested | Repeat counts and positive control on production-equivalent stack. |
| QAS-03 | Checker unit tests passed locally | Verify the integrated PR gate at the submitted SHA. |
| U-6 | Open decision; production callback routes unverified | Record approval and verify final callback configuration. |
| U-7/T-5 | Production disabled; actual local purge unverified | Keep disabled until approval and test owner-provided SQLite/sync hooks. |

## 9 AI-use log

| Member | Tool and version | What it was used for | How the output was verified |
|---|---|---|---|
| Veda Manchana | OpenAI Codex API coding agent, November 2026. Exact historical build/version was not captured in the evidence. | Helped reconcile P1/P2/P3 sources; implement the auth, privacy and conditional deletion components; prepare Flutter, provider and SQL checks; construct fixture oracles; investigate callback routing; and draft traceability, compliance and this submission handoff. | Compared requirements and oracles with the approved P2 and supplied P3 template. Checked pinned code and migrations, expanded test logs, scoped LCOV, pgTAP and endpoint counts, and Android UI/callback/process evidence including screenshots. Documented component/fixture limits and corrected harness issues without counting them as product defects. This drafting pass checked the sources and commit anchors without re-executing tests. |
| Veda Manchana | OpenAI Codex API coding agent, Dec 3, 2026. Exact model/build not captured. | Investigated Git ancestry and PR #30 diff, verified regression and QR-03 results, restored spike, and updated contribution/traceability evidence. | Compared fetched refs and staged tree with main, reviewed PR diff and saved logs, checked author/commit and status, separated test scopes. |
| Veda Manchana | OpenAI Codex API coding agent, Dec 3, 2026. Exact model/build not captured. | Investigated build-time configuration, implemented the public-only .env loader and tests, and prepared the approved PR #30 follow-up at 69f32ad. | Reviewed the staged diff and empty asset template, checked Git ignore and spike integrity, and verified automated tests, synthetic bundle output and detached downstream QR-03 results. See [configuration verification](veda-p3-evidence-notes.md#december-3-supabase-configuration-review-follow-up). |
