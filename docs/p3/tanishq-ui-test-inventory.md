# Tanishq P3 test evidence and device checklist

Updated 1 December 2026. This worksheet supplies Tanishq's §4.3 rows and records the remaining M9 checks. The standalone UI suite passed 43 tests in the current task on 1 December. Its services use preview data and in-memory adapters. The integrated production app needs the separate device runs below.

## Verification recorded so far

| Check | Recorded result | Evidence and scope |
| --- | --- | --- |
| Standalone Flutter suite | 43 passed, zero failed, 1 December 2026 | Run from app/ with flutter test --no-pub --coverage --concurrency=1. Files below contain 8 catalog, 27 UI and 8 appearance cases. Retain the terminal result and final commit when copying this into the team report. |
| Standalone static analysis | No issues in the earlier recorded run | app/README.md and docs/p3/tanishq-ui-test-inventory.md. Re-run after integration and cite that result separately. |
| Browser smoke | Synthetic sign-in, search, selection, decimal entry, estimated 1RM, save confirmation and Today update worked in the recorded preview | QA screenshots rep-rank-sign-in.png, rep-rank-search.png, rep-rank-record.png and rep-rank-today.png. The files are dated 29 November. |
| Responsive browser layout | History and Account rendered at 390 × 844 and rail navigation was checked at 1280 × 720 | Earlier preview evidence in docs/p3/tanishq-ui-test-inventory.md. Native device checks remain pending. |
| Appearance | System/Light/Dark behavior, preference recovery, form preservation and selected dark-card contrast checks passed in the standalone suite | app/test/appearance_test.dart. These are additional UI regressions. A team-approved source is needed before claiming them as requirement coverage. |
| Bundled thumbnails | Asset-manifest test passed for every exercise in the bundled catalog | app/test/exercise_thumbnail_test.dart. QA rep-rank-exercise-contact-sheet.png is dated 1 December. Assets and credits are under app/assets/exercises/. |
| P-11 domain-model correction | Editable source and image exist | docs/p3/diagrams/domain-model.svg and domain-model.png include Exercise Catalog, Workout History and Account Context. |

The production auth worktree has separate evidence under docs/p3/veda-auth-evidence.md, android-auth-verification.md and android-release-auth-verification.md. Those runs cover the documented auth scope. They do not supply integrated workout, all-screen M9 or physical-device cold-start results.

## Section 4.3 input

All rows below passed in the standalone 43-test run. Preserve each ID when the files are moved to the integrated app. Add the actual release commit and repeat result for the final report.

| ID | Expected result and oracle source | Test file under app/test/ |
| --- | --- | --- |
| T-CAT-01 | At least 60 unique slugs with required catalog metadata. FR-10 and the P3 catalog brief. | exercise_catalog_test.dart |
| T-CAT-02 | Blank query returns the bundled catalog alphabetically. FR-10 and shared search rules. | exercise_catalog_test.dart |
| T-CAT-03 | Every query word matches, regardless of order. FR-10. | exercise_catalog_test.dart |
| T-CAT-04 | Aliases and punctuation resolve to selectable matching exercises. FR-10. | exercise_catalog_test.dart |
| T-CAT-05 | No match returns an empty result. UC-01 A1. | exercise_catalog_test.dart |
| T-CAT-06 | Name prefixes rank first, with alphabetical ties. FR-10 and shared search rules. | exercise_catalog_test.dart |
| T-CAT-07 | Lookup preserves the slug and uses a readable missing-name fallback. FR-10. | exercise_catalog_test.dart |
| T-CAT-08 | Returned search results cannot mutate the catalog. FR-10. | exercise_catalog_test.dart |
| T-UI-01 | Sign-in → search → select → record → confirmation preserves entered values. UC-01 steps 1–8, FR-01/02/03/10. | ui_test.dart |
| T-UI-02 | Correcting an unmatched search yields a selectable exercise. UC-01 A1, FR-10. | ui_test.dart |
| T-UI-03 | Invalid weight names the field, preserves other values and prevents a save. UC-01 A3. | ui_test.dart |
| T-UI-04 | Save failure preserves input and a retry creates one entry. UC-01 A4. | ui_test.dart |
| T-UI-05 | Auth/reset failure retains email, shows feedback and keeps private UI closed. FR-08, UC-05 A2/A3. | ui_test.dart |
| T-UI-06 | Session loss removes the pushed private recording route. FR-08, CON-02. | ui_test.dart |
| T-UI-07 | Recording remains usable at 320 × 568 with keyboard insets. Checked controls meet the 48-pixel brief. QR-04/05. | ui_test.dart |
| T-UI-08 | Landscape/wide layouts use suitable navigation without reported overflow. QR-04, CON-01. | ui_test.dart |
| T-UI-09 | Saving an unchanged edit retains weight 100.25. FR-01. | ui_regression_test.dart |
| T-UI-10 | Service notification makes newly available records visible in Today. FR-02/09. | ui_regression_test.dart |
| T-UI-11 | Edit preserves identity, cancel keeps the entry, and confirmed delete removes it from the live view. FR-02, UC-02, proposed U-5. | ui_regression_test.dart |
| T-UI-12 | Account reflects changes from the goal service. FR-05. | ui_regression_test.dart |
| T-UI-13 | Preview identity normalizes email and seeds only the designated demo account. FR-08. | demo_services_test.dart |
| T-UI-14 | Invalid preview registration leaves no current account. FR-07. | demo_services_test.dart |
| T-UI-15 | Switching preview accounts hides the other account's entries, goal and pending state. CON-02. | demo_services_test.dart |
| T-UI-16 | Records on a calendar date share a session and returned snapshots are immutable. FR-02. | demo_services_test.dart |
| T-UI-17 | Invalid numeric fields are all reported without changing stored state. UC-01 A3. | demo_services_test.dart |
| T-UI-18 | Failed save leaves entries unchanged and allows a successful retry. UC-01 A4. | demo_services_test.dart |
| T-UI-19 | Previous performance includes the latest live entry and excludes soft deletions. FR-03. | demo_services_test.dart |
| T-UI-20 | Weekly progress counts dates containing live entries, Monday through Sunday. FR-05 and shared week rule. | demo_services_test.dart |
| T-UI-21 | Unavailable demo sync retains dirty entries and reports its unavailable state. UC-02 A2. | demo_services_test.dart |
| T-UI-22 | A new save confirms the saved values before optional first-lift feedback. UC-01 step 8, FR-01/02. | save_feedback_test.dart |
| T-UI-23 | Optional same-repetition comparison uses the latest matching record and preserves decimals. FR-03, CON-03. | save_feedback_test.dart |
| T-UI-24 | Different repetition counts produce no unsupported comparison or first-lift claim. CON-03. | save_feedback_test.dart |
| T-UI-25 | Pending history never blocks save confirmation or guesses first-lift status. UC-01 step 8, CON-03. | save_feedback_test.dart |
| T-UI-26 | Failed history leaves the successful save confirmation usable and factual. UC-01 step 8, CON-03. | save_feedback_test.dart |
| T-UI-27 | Each catalog slug has a bundled thumbnail in the asset manifest. Additional UI regression. Its asset requirement needs an approved source. | exercise_thumbnail_test.dart |
| T-AP-01 | Restoring appearance preserves the choice. Unsupported values fall back to System. Additional appearance regression. | appearance_test.dart |
| T-AP-02 | Failed preference write keeps the usable selection and permits retry. Additional appearance regression. | appearance_test.dart |
| T-AP-03 | Failed preference read leaves System mode usable. Additional appearance regression. | appearance_test.dart |
| T-AP-04 | Completing a save after disposal causes no late notification. Additional appearance regression. | appearance_test.dart |
| T-AP-05 | System follows device brightness and explicit Light overrides it. Additional appearance regression. | appearance_test.dart |
| T-AP-06 | Account changes the theme and persists the selection. Additional appearance regression. | appearance_test.dart |
| T-AP-07 | Theme change keeps the active recording route, values and successful save. FR-01 preservation regression. Appearance scope needs an approved source. | appearance_test.dart |
| T-AP-08 | Selected dark foreground colors on cards meet a 4.5 contrast ratio. Additional accessibility regression with a stronger threshold than QR-05's touch-target requirement. | appearance_test.dart |

For §4.3, report actual test outcomes separately from product acceptance. Preview account isolation cannot establish Supabase RLS or durable SQLite isolation. Catalog/appearance tests beyond the written requirements need an approved decision or deviation before they count as traceability evidence.

## Integrated acceptance runs

| Manual ID | Source and expected outcome | Current result | Evidence to record |
| --- | --- | --- | --- |
| T-UI-M01 | UC-01 steps 1–8, FR-01/02/03/10. Real sign-in, search, enter, save, reopen, and read the same values. | Pending | Date, tester, device/OS, release commit, values and result. |
| T-UI-M02 | UC-02 A2, FR-09. History refresh and Account sync show real sync status. A second signed-in device receives the workout. | Pending with Anshika | Two devices, account fixture, timestamps, status, result and log. |
| T-UI-M03 | FR-08, CON-02. Sign out A, sign in B, inspect Today/History/Back navigation and local files. B sees none of A's private records. | Pending with Veda/Shreya | Account fixture identifiers, route/file observations and teardown result. |
| T-UI-M04 | FR-05. Save goal 4, restart, test 1 and 7, reject 0 and 8, and check Sunday-to-Monday rollover. | Pending with David | Controlled dates, stored goal and completed-session counts. |
| T-UI-M05 | FR-04, CON-03. Integrated graph uses the agreed formula and highest estimated 1RM per exercise/date with the disclaimer. | Pending with Shreya | Entered lifts, calculated oracle values, plotted values and screenshot. |
| T-UI-M06 | CON-02, U-7/T-5 if approved. Account action preserves exact DELETE/current-password proof, closes scope and shows the signed-out result. | Pending team activation and integration | Approval record, cleanup paths and real account-scoped result. |


## Canonical checkout verification

Base `59dedb83dd813c8f3c1f4cc2f360badd7d2ac57b` with the integration patch. The Windows host ran `flutter analyze --no-pub` and `flutter test --no-pub --coverage --concurrency=1 --reporter expanded`. Analysis reported no issues. The suite passed 51 tests with one opt-in local provider test skipped. The web compile succeeded. The added bridge tests use synthetic adapters and keep separate evidence from production Supabase/device acceptance.

| ID | Case and oracle | Observed result |
| --- | --- | --- |
| T-INT-AUTH-01 | Pending sign-in disables duplicate submissions and allows retry, UC-05 | Passed |
| T-INT-AUTH-02 | Registration confirmation keeps private content closed, FR-07 | Passed |
| T-INT-AUTH-03 | Reset permits retry without exposing account existence, U-6 | Passed |
| T-INT-AUTH-04 | Recovery validates confirmation and returns to sign-in, U-6 | Passed |
| T-INT-AUTH-05 | Restricted Account keeps workouts and deletion closed while sign-out retries, U-7 and CON-02 | Passed |
| T-INT-AUTH-06 | Account changes replace the restricted scope, CON-02 | Passed |
| T-INT-UI-01 | Accept policy before opening the private service factory. Search and save a synthetic Bench Press, open History and the injected Progress slot, then verify the private delete modal closes on sign-out. UC-01, FR-01/02/10 and CON-02. | Passed |
| T-INT-UI-02 | Switching accounts drains sync before store cleanup and discards late old-account services, FR-08 and CON-02 | Passed |

Auth form cases are in `rep_rank/test/production_ui_test.dart`. Workout bridge cases are in `rep_rank/test/workout_integration_test.dart`.

## Ten physical-device cold launches

Use the approved QR-02 condition and a release or profile build. Measure process launch to the first interactive screen for ten consecutive cold launches on each supported physical device. The baseline threshold is less than 2.0 seconds per launch. Record the actual network condition and the final requirement source. An emulator or browser result cannot fill this table.

| Run | Android seconds | Android result/evidence | iOS seconds | iOS result/evidence |
| --- | --- | --- | --- | --- |
| 1 | Pending | Pending | Pending | Pending |
| 2 | Pending | Pending | Pending | Pending |
| 3 | Pending | Pending | Pending | Pending |
| 4 | Pending | Pending | Pending | Pending |
| 5 | Pending | Pending | Pending | Pending |
| 6 | Pending | Pending | Pending | Pending |
| 7 | Pending | Pending | Pending | Pending |
| 8 | Pending | Pending | Pending | Pending |
| 9 | Pending | Pending | Pending | Pending |
| 10 | Pending | Pending | Pending | Pending |

| Run metadata | Android | iOS |
| --- | --- | --- |
| Tester and date | Pending | Pending |
| Physical device and OS | Pending | Pending |
| Release tag/commit and build mode | Pending | Pending |
| Network/profile and measured condition | Pending | Pending |
| Timing tool and cold-launch method | Pending | Pending |
| Successful launches under 2.0 seconds | Pending / 10 | Pending / 10 |
| Raw transcript/profiler export location | Pending | Pending |

## Rotation and accessibility on the integrated build

For each cell, record Pass or Fail with date, device/OS, build commit and evidence. Cover portrait and landscape with the keyboard shown where relevant. Check all interactive states, including validation, loading, errors, empty lists, dialogs and save confirmation. QR-05's team UI brief requires at least 48-pixel targets. Run Android Accessibility Scanner and the corresponding iOS accessibility checks.

| Screen or flow | Android portrait/landscape | Android accessibility | iOS portrait/landscape | iOS accessibility |
| --- | --- | --- | --- | --- |
| Sign in, create account, confirmation | Pending | Pending | Pending | Pending |
| Reset request and recovery password | Pending | Pending | Pending | Pending |
| Privacy acceptance | Pending | Pending | Pending | Pending |
| Today and goal card | Pending | Pending | Pending | Pending |
| Exercise search, empty result, selection | Pending | Pending | Pending | Pending |
| Record/edit, keyboard, validation | Pending | Pending | Pending | Pending |
| Save confirmation and record another | Pending | Pending | Pending | Pending |
| History list and workout details | Pending | Pending | Pending | Pending |
| Delete/cancel entry dialog | Pending | Pending | Pending | Pending |
| Integrated Progress graph | Pending | Pending | Pending | Pending |
| Account, sync, goal picker, sign out | Pending | Pending | Pending | Pending |
| Approved account deletion flow | Pending | Pending | Pending | Pending |

## Personal and demo evidence still to record

- Tanishq reviews the final UI, catalog, error states, privacy transitions and generated diagram, then records what he checked or corrected in §9. Codex's verification is separately described in the AI log.
- Add actual commit/PR evidence to §0.2 and a personal §8 account of the work and one correction. Record Shreya's review of §§3.2/7 and Tanishq's review of her §§3.3/4.5/4.6.
- Record the booked demo slot and confirmation. The proposed P-7 owner is Tanishq.
- Finalize §7 with one end-to-end scenario, all six speaking roles, live/recorded portions, test-only accounts and a fallback. Record the backup video on the team's planned 8 December date.
- Reconcile every Partial/Replaced inventory item with §3.3, and every pending acceptance item with §§4.7/5.2/6. Update the report against the final release tag before submission on 9 December at 11:59 p.m. Central.
