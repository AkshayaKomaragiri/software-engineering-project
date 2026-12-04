# Rep Rank P3 integration handoff

Tanishq's Flutter UI and catalog are prepared for the team's existing
`rep_rank/` app, based on Veda's auth PR #30 at
`59dedb83dd813c8f3c1f4cc2f360badd7d2ac57b`. The original `app/` workout demo
is still available separately for UI rehearsal. For team integration, use the
patch in this folder and the team-approved integration branch.

The final local checkout passed analysis, a web compile and 51 automated
tests with one opt-in provider test skipped. The standalone preview passed
43 tests. A local complexity scan of the new UI and its integration code
reported a maximum of 10. These results are separate from real-device and
real-service acceptance.

## Contents

| File | Purpose |
| --- | --- |
| `Rep_Rank_P3_Workout_UI_Integration.patch` | Adds the scoped workout UI, catalog, assets, appearance support and integration tests to `rep_rank/`. Also includes the component documentation and corrected domain diagram. |
| `Tanishq_P3_Report_Sections.md` | Copy-ready drafts for §§0.2, 3.2, 7 and 9 plus evidence prompts for Tanishq's personal §8. |
| `Tanishq_P3_Test_and_Device_Checklist.md` | §4.3 test rows and a worksheet for real-device and team acceptance evidence. |
| `domain-model.svg`, `domain-model.png` | P-11 corrected conceptual model and export. |

## Apply on a team checkout

Apply from a clean repository root. If PR #30 advances, use the team's
integration base and reconcile any overlap before committing.

```sh
git fetch origin dev/rep-rank-auth-veda
git switch -c dev/p3-ui-integration 59dedb83dd813c8f3c1f4cc2f360badd7d2ac57b
git apply --check /path/to/Rep_Rank_P3_Workout_UI_Integration.patch
git apply /path/to/Rep_Rank_P3_Workout_UI_Integration.patch
cd rep_rank
flutter pub get
flutter analyze --no-pub
flutter test --no-pub --coverage --concurrency=1
```

Follow `rep_rank/README.md` for approved device and Supabase configuration.
Use the team's public client key and approved endpoint with disposable test
accounts. Review the diff with the assigned owners before merging.

## Connect the owner services

`rep_rank/lib/rep_rank_app.dart` supplies the finished auth screens to
Veda's `AuthGate`. Pass the reviewed versioned policy, the account-scoped
`workoutServicesBuilder(scope, auth)`, and Shreya's
`progressBuilder(context, services)` into `RepRankApp` from the production
startup. The factory starts after privacy acceptance. The private navigator
closes when the account changes.

| Owner | Connection still needed |
| --- | --- |
| David | Versioned privacy text and real logging and weekly-goal adapters for the interfaces in `lib/workout/components/service_contracts.dart`. |
| Shreya | Account-scoped SQLite and Progress screen. Register storage closure before starting I/O. Supply an idempotent account purge only if deletion is approved. |
| Anshika | Real sync adapter tied to the same account. Register stop-and-drain after storage cleanup registration, so sync cleanup runs first. |
| Backend owners | Agree how the UI's aggregate weight, sets and reps map to the database and verify crossed-account rules, provider configuration and callback links. |

Use the supplied scope and gateway when creating `WorkoutUiServices`. Keep
owner-owned cleanup on `scope.onClose` and discard asynchronous results for
an inactive scope. Production starts with workouts unavailable until the
policy and service factory are configured. Account deletion stays disabled
under U-7/T-5.

## Before the submission is complete

- Run the integrated workout, restart, privacy, Progress and two-device sync
  flows with the actual owner adapters. File genuine discrepancies once observed.
- Record ten real-device cold launches and finish rotation, tap-target and
  accessibility checks on the final candidate. Browser and widget results
  are separate evidence.
- Add actual commit, PR and review links to §0.2. Tanishq reviews Shreya's
  §§3.3, 4.5 and 4.6, and Shreya reviews Tanishq's §§3.2 and 7.
- Tanishq writes §8 personally, reviews the AI disclosure and confirms
  the demo slot. Record a fallback after an integrated rehearsal.

The team's December 4 integration target is separate from the proposed
December 7 code freeze at 11:59 PM Central and the December 9 course
submission deadline at 11:59 PM Central.
