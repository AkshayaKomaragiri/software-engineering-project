# Rep Rank P3 — Tanishq report drafts

Prepared on December 1, 2026. These sections describe the evidence currently available. Update the code paths, statuses and repository evidence against the final tagged release before assembly. This file is a draft for review.

The standalone `app/` preview passed 43 automated tests. The production UI candidate is in the local `dev/p3-auth-ui-tanishq` checkout based on Veda's PR #30 at `59dedb83dd813c8f3c1f4cc2f360badd7d2ac57b`. It contains native auth screens, the scoped workout shell and catalog, and integration points for the remaining owner services. The production checkout passed 51 automated tests with one opt-in provider suite skipped. The bridge tests use test adapters. Final team service, device and release acceptance are pending.

## 0.2 Individual contribution record — Tanishq's row

| Team member | Sections and artifacts produced | Repository evidence | Reviews given |
| --- | --- | --- | --- |
| Tanishq Seetala | Flutter UI theme, four-tab navigation, auth and Account screens, Today, exercise picker, record and edit flows, history and detail, and 80-exercise catalog. Matched thumbnails, appearance controls, P-11 model SVG/PNG, UI integration and regression tests, §3.2 and §7 drafts, §4.3 test rows and §9 AI-use log. | Local `dev/p3-auth-ui-tanishq` and `Rep_Rank_P3_Workout_UI_Integration.patch` based on auth PR #30 at `59dedb8`. Code in `rep_rank/lib/rep_rank_app.dart`, `rep_rank/lib/workout/`, `rep_rank/lib/ui/screens/` and `rep_rank/assets/exercises/`. No submitted Tanishq P3 PR was established. Insert actual commit and PR links after publishing. | Reviews of Shreya's §§3.3, 4.5 and 4.6 still need evidence. |

Shreya is the assigned reviewer for Tanishq's §§3.2 and 7. Veda owns the production Auth Gateway in PR #30. That PR supplies integration evidence and is credited to its author.

## 3.2 Component inventory

The table preserves the seven component names from P2 §6.3. Status describes the local candidate based on PR #30 at `59dedb8`. The team should recheck the rows against the tagged release. Synthetic adapters exercise the preview and the bridge tests.

| P2 component | Responsibility and owner | Code path and evidence | Status | Remaining work |
| --- | --- | --- | --- | --- |
| UI | User workflows, input feedback and navigation. Tanishq owns the UI and Shreya supplies Progress. | `rep_rank/lib/rep_rank_app.dart`, `rep_rank/lib/ui/screens/auth_screen.dart`, `rep_rank/lib/workout/workout_home.dart` and `rep_rank/lib/workout/ui/`. Test `T-INT-UI-01` covers privacy through recording, History, the injected Progress slot and modal closure on sign-out. | Partial | The code is wired to Veda's gate and passes with test adapters. Connect the real owner services and run integrated mobile acceptance. |
| Workout Logging | Record, edit and soft-delete entries, retrieve previous performance and history, and manage weekly goals. David owns these production services. | UI contract in `app/lib/components/service_contracts.dart` and synthetic preview behavior in `app/lib/demo/demo_services.dart`. The reviewed production auth baseline does not establish an integrated Workout Logging implementation. | Not built | Connect David's actual service to the UI and verify persistence, validation, previous performance, history, deletion and weekly goal acceptance. Preview adapter tests establish preview behavior only. |
| Exercise | Bundled catalog and search. Tanishq owns the component. | `rep_rank/lib/workout/components/exercise/exercise_catalog.dart`, `rep_rank/assets/exercises/` and `NOTICE.md`. The 80-entry catalog exposes `search`, `byId` and `nameOf`. `T-INT-UI-01` searches and selects Bench Press in the canonical app. The preview catalog tests cover ranking, aliases and no-match. | Complete | Include the component in the merged release candidate and retain the FR-10 evidence. |
| Progress | Build the per-date highest estimated-1RM series and its graph, summaries and by-date list. Shreya owns the service and screen. | `rep_rank/lib/rep_rank_app.dart` exposes a `progressBuilder` integration point. Its default tab displays a connection notice. No production Progress code is established by the reviewed auth baseline. | Not built | Supply Shreya's actual screen/service, verify three-date formula values and highest-per-date behavior, and retain the required estimate disclaimer. |
| Local Store | Persist account-scoped workout records and pending-sync metadata in SQLite. Shreya owns production storage and file lifecycle. | P2 examples remain under `dev/spike/`. PR #30 supplies lifecycle hooks in `rep_rank/lib/components/auth/account_scope.dart` and test-only SQLite fixtures. The local UI preview stores data in memory. | Not built | Register account-specific database closure before starting work. Connect real CRUD and sync operations, verify reopen persistence and A-to-B isolation, and supply an idempotent purge callback if account deletion is approved. |
| Sync | Pull, merge using the agreed last-write-wins rule, push pending changes and report status. Anshika owns the service and cloud client. | UI contract in `app/lib/components/service_contracts.dart`; unavailable demo sync feedback in `app/lib/demo/demo_services.dart`. PR #30 documents integration through `AccountScope.onClose`. The reviewed auth baseline has no established production sync integration. | Not built | Supply the real service, trigger it from the agreed UI actions and register stop-and-drain after database closure registration so it runs first during reverse-order teardown. Verify offline retry, concurrent edits and actual two-device transfer. |
| Auth Gateway | Register, sign in/out, restore sessions, confirm email and recover passwords. Veda owns the production component. | `rep_rank/lib/components/auth/auth_gateway.dart`, `supabase_auth_gateway.dart`, `auth_gate.dart`, `privacy_acceptance.dart`, `account_scope.dart` and conditional deletion files. PR #30 documentation in `docs/p3/veda-auth-evidence.md` and `account-deletion-implementation.md`. | Partial | Auth and local-provider evidence exists in Veda's PR. The final UI uses the gateway and passes synthetic integration tests. The approved versioned policy, actual SQLite and sync teardown, final platform callbacks and integrated mobile acceptance remain to verify. Production account deletion remains gated by U-7/T-5 and owner review. |

The P-11 correction is in `docs/p3/diagrams/domain-model.svg` and its PNG export. It adds Exercise Catalog, Workout History and Account Context, with conceptual attributes and multiplicities. These correspond to catalog lookup, the saved-session collection and the active account context.

The canonical checkout uses `rep_rank/lib/workout/components/service_contracts.dart` for `WorkoutUiServices` and Veda's native `AccountScope` and `AuthGateway`. The service factory opens only after policy acceptance and the scope closes on account changes. The production startup awaits owner adapters and the final versioned policy.

The current handoff and canonical baseline also differ in app location and service/model interfaces. Record the final choices under T-1, T-2 and T-3 and reconcile them in §3.3. Every Partial or Replaced row must agree with §3.3, and the delivered-scope and traceability tables must use the same evidence. Dark appearance, branding and thumbnail additions must be included in the team's scope/change record where applicable.

## 7 Demonstration plan

The planned end-to-end scenario uses synthetic test accounts. Sign in, search for Bench Press, display previous performance, record weight/sets/repetitions, confirm the saved entry, review it in History, open its estimated-1RM graph, then retrieve the same workout on a second device signed in to the same account. The proposed sequence follows U-9.

| Presenter | Part of the scenario |
| --- | --- |
| Veda | Demonstrate production sign-in and explain private-route protection, privacy acceptance and account transitions. |
| Tanishq | Navigate the app, search/select Bench Press, enter values, show validation and save confirmation, and explain responsive UI and catalog search. |
| David | Explain how recording/editing changes the workout and how weekly goal progress is counted. |
| Shreya | Show durable local records and the estimated-1RM Progress view, including its calculation and disclaimer. |
| Anshika | Trigger sync and show the same saved workout on the second device, explaining the conflict rule. |
| Laxmi | Explain the cloud schema and show the team's recorded cross-account access-control evidence. |

The intended live runtime is the integrated `rep_rank/` Flutter app using the team's actual services and approved test environment. At this draft stage the full integrated sequence has not been established. Tanishq's `app/` runtime currently demonstrates UI with in-memory synthetic adapters. It can show search, entry and navigation behavior, while actual persistence, production authentication, Progress and second-device retrieval need the owner implementations.

The proposed backup is a recording made on December 8 after a successful integrated rehearsal. No completed backup recording or booked demo slot was established in the evidence reviewed. Tanishq is assigned to book the slot. If the live run fails, use the verified rehearsal recording once available and identify the failure. If integration remains incomplete, demonstrate the verified UI preview and report which steps lack real-service evidence. Use only disposable synthetic accounts and workout records. Keep credentials and private configuration out of the recording.

## 8 Individual evidence — material for Tanishq to rewrite

This section must be written by Tanishq in his own words. The assignment asks for what he produced, where it can be verified and one thing he got wrong and fixed. The following facts and prompts support that paragraph.

| Topic | Factual material and evidence | Tanishq's contribution to add |
| --- | --- | --- |
| Produced work | UI screens/navigation and theme in `app/lib/`, 80-exercise catalog/search, test files under `app/test/`, corrected P-11 domain model and the report drafts in this file. | Describe the parts personally reviewed, changed or accepted and how they connect to the assigned role. |
| Branding and presentation | `app/lib/ui/widgets/rep_rank_mark.dart`, `app/lib/theme/rep_rank_theme.dart`, `app/lib/theme/appearance.dart` and bundled exercise assets with `NOTICE.md`. | Explain the design decisions personally made and how the prototype and later requests shaped them. |
| Precision regression candidate | `app/test/ui_regression_test.dart` contains T-UI-09, which asserts that an unchanged edit retains weight 100.25. T-UI-11 also checks precision during history editing. | If personally understood and verified, explain the formatting/preservation issue and the fix. Do not claim to have discovered it unless that is true. |
| Visual regression candidate | Tanishq noticed that some exercise pictures were drawn in a different style. The ten custom images were changed to the common charcoal outline style and checked in the browser. | Explain what you noticed and how you checked the corrected picker. |
| Lifecycle regression candidate | T-UI-06 covers removing a private recording route after session loss. T-UI-10 checks Today updates when service data arrives. T-AP-07 checks that changing appearance preserves an open recording form and values. | Choose a case personally reproduced or reviewed and explain the actual cause, change and verification. |
| Verification | The dated November 29 inventory records 29 passing tests, clean analysis and a web build/browser smoke check for the earlier preview. The December 1 preview suite passed 43 tests. The production checkout passed 51 automated tests with one opt-in provider suite skipped. | Record the exact final command and result, keeping the original preview and the canonical module runs distinct. Add personal review and real-device results separately. |
| Repository and review proof | The reviewed local P3 files remain uncommitted. Shreya is the assigned reviewer for §§3.2 and 7. Tanishq is assigned to review Shreya's §§3.3, 4.5 and 4.6. | Add only genuine author commit hashes, submitted PRs and completed review permalinks. |

Do not turn AI-generated code, a fake-backed preview or another member's production component into a claim of personal authorship or completed acceptance. Describe the actual AI assistance in §9 and the parts Tanishq personally checked.

## 9 AI-use log — Tanishq's draft rows

| Date | Member | Tool and version | What it was used for | Verification and changes recorded |
| --- | --- | --- | --- | --- |
| November 28–29, 2026 | Tanishq Seetala | Codex, GPT-6 as recorded in `docs/ai-log-tanishq.md` | Drafted the Flutter UI and responsive navigation, 80-exercise catalog/search, service contracts, synthetic preview adapters and regression tests. Drafted README/handoff notes, test inventory and the corrected P-11 UML source/export. | The existing dated inventory records clean Flutter analysis, 29 passing tests, a web release build and browser smoke checks. Regression cases cover decimal preservation, private-route invalidation, service notifications, edit/delete and goal updates. Tanishq's own review and device acceptance remain to record. |
| December 1, 2026 | Tanishq Seetala | Codex, GPT-6.2-Sol | Assisted with Rep Rank branding, UI design refinements, System/Light/Dark appearance controls, persistent preference handling and saving feedback. Produced code and tests in `rep_rank_mark.dart`, the theme files, `appearance_test.dart` and `save_feedback_test.dart`. | Test sources include appearance restoration/error handling, brightness behavior, preservation of an open form, contrast and factual feedback after saving. A full 43-test preview run was reported in this chat on December 1. The final canonical-module suite passed 51 automated tests with test adapters. Add Tanishq's own visual review and decisions. |
| December 1, 2026 | Tanishq Seetala | Codex, GPT-6.2-Sol | Assisted with bundled exercise thumbnails, original diagram assets, adaptations of licensed third-party illustrations and attribution text in `app/assets/exercises/NOTICE.md`. | `exercise_thumbnail_test.dart` checks that every catalog exercise has a bundled thumbnail. The source notice identifies artwork sources, adaptations and licenses. Visual checking and attribution review should be recorded by Tanishq. |
| December 1, 2026 | Tanishq Seetala | Codex, GPT-6.2-Sol | Audited the P3 assignments, local implementation and Veda's production-auth PR. Prepared these contribution, component inventory, demo-plan and disclosure drafts and identified integration/device/evidence gaps. | Compared all three supplied P3 briefs, their embedded build-stage graphic, actual local files and PR #30 at `59dedb8`. Local status was checked before making contribution claims. Tanishq must review the final text and write his own §8 paragraph. |

**December 1 integration assistance.** Codex, GPT-6.2-Sol, ported the workout UI into the canonical checkout, wired the existing AuthGate interfaces, and drafted bridge tests and handoff notes. Flutter analysis and the web build succeeded. The native widget suite passed 51 tests with the opt-in provider test skipped. The local complexity check for the Tanishq UI source measured a maximum of 10. Keep it consistent with the final commits and test evidence. Production Supabase auth in PR #30 belongs to Veda. SQLite, sync, goals and the Progress screen belong to their assigned owners. The fake-backed preview does not establish cloud security, durable storage, two-device sync or integrated device acceptance.

## Source locations and handoff checks

- Coding brief — `Rep Rank P3 — Coding Assignments (1).docx`.
- Section ownership and review checklist — `Rep Rank P3 — Documentation Assignments.docx`.
- Proposed choices and dates — `Rep Rank P3 — Team Decisions to Agree On.docx`. Only P-3 is marked Agreed in this copy.
- Current local source/evidence — the separate local preview checkout, especially `app/README.md`, `docs/p3/tanishq-ui-test-inventory.md`, `docs/ai-log-tanishq.md` and `docs/p3/diagrams/`.
- Production auth baseline — [PR #30](https://github.com/AkshayaKomaragiri/software-engineering-project/pull/30), [pinned integration README](https://github.com/AkshayaKomaragiri/software-engineering-project/blob/59dedb83dd813c8f3c1f4cc2f360badd7d2ac57b/rep_rank/README.md), [pinned auth evidence](https://github.com/AkshayaKomaragiri/software-engineering-project/blob/59dedb83dd813c8f3c1f4cc2f360badd7d2ac57b/docs/p3/veda-auth-evidence.md), and [pinned deletion integration contract](https://github.com/AkshayaKomaragiri/software-engineering-project/blob/59dedb83dd813c8f3c1f4cc2f360badd7d2ac57b/docs/p3/account-deletion-implementation.md).

Before final assembly, refresh component status and file paths against the tagged code, run and record the final tests, insert actual commits/PRs/reviews, have Tanishq write §8, obtain Shreya's review and confirm the demo slot/runtime/backup. The proposed code-dependent draft date is December 6, code freeze is December 7 at 11:59 PM Central, and the course submission deadline is December 9 at 11:59 PM Central.
