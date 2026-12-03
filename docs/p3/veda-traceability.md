# P3 traceability and evidence handoff

Baseline is the approved [P2 Team 3 final report](https://github.com/AkshayaKomaragiri/software-engineering-project/blob/6cd99b9/P2%20Team%203-Final.pdf), especially requirement tables in §3, use cases in §4, components in §6 and ADRs in §7. Status is scoped to verified pushed refs and the linked authentication feature branch. The team release itself has yet to be assembled.

See the [requirements compliance checklist](requirements-compliance-checklist.md) for exact baseline wording, all use cases and alternate flows, assigned owners, and P3 submission gaps.

| Requirement or ADR | Design, implementation and test evidence | Status and gap |
|---|---|---|
| FR-01 workout entry | UC-01, Workout Logging. T01/T02 fixture oracles are in the [workout cases](workout-acceptance-fixtures.md). The backend contains workout tables. | NOT IMPLEMENTED in the inspected application. Integrated save and validation evidence pending. |
| FR-02 history retained | UC-02 and ADR-02, WorkoutRecords. T03 fixture and the notes-only test at `219a777`. | NOT IMPLEMENTED in production. The component needs a restart test with the actual workout graph. |
| FR-03 previous performance | UC-01 step 6 and A2. T04 workout fixture. | NOT IMPLEMENTED. Requires history query and filtering. |
| FR-04 estimated 1RM | UC-03 and P2 Progress component. FR-04 formula and independently calculated T05 oracles. | NOT IMPLEMENTED in the inspected production app. |
| FR-05 weekly workout goal | UC-06. `supabase/migrations/20261122172556_add_schema.sql` has the one-to-seven check. | PARTIAL. UI, goal service and boundary execution pending. |
| FR-06 leaderboard | P2 explicitly excludes leaderboard. | NOT IMPLEMENTED, by approved scope. |
| FR-07 account creation | UC-04, auth adapter, registration form and signup trigger. T13, T-AUTH-05–07/15, real-provider confirmation tests. Auth commits `5dce601`, `f7bd34c`, `0301a9a`. | PARTIAL at release level. Real provider, Windows temporary UI, and Android production registration and email confirmation passed. Native confirmation also passed in the isolated release configuration. Physical iPhone registration and local confirmation passed. Final integrated UI and production Universal Links remain pending. |
| FR-08 authenticated private access | UC-05, `rep_rank/lib/components/auth/auth_gate.dart` and provider adapter. T09 and T-AUTH-01–04/08/16–17/24–26. | PARTIAL at release level. Android production invalid and valid login, logout, process restart, and debug and release-mode fixture recovery passed. Release evidence includes cold callback, unfinished recovery restart, and password replacement. Windows and provider results are supplementary. Physical iPhone login, restart, recovery and password replacement passed. Integrated workout navigation remains pending. |
| FR-09 cross-device | Real sync engine and provider adapter at 3770211; T-SYNC-01–10 passed with synthetic services. | PARTIAL. Production composition and two-device verification pending. |
| FR-10 exercise search | UC-01 steps 3–5 and A1. T12 fixture. | NOT IMPLEMENTED. Browser prototype is interaction evidence only. |
| QR-01 token verification | ADR-03, local PostgREST and real SDK. `rep_rank/test/local_provider/local_auth_test.dart` at `f7bd34c`. | OK on the verified local API. Valid accessed an owned row, invalid and expired returned 401. Repeat for the release environment if required. |
| QR-02 cold start | P2 §3.2. | NO EVIDENCE. Android cold launch and restart were observed. QR-02 timing under prescribed conditions remains pending. |
| QR-03 and QAS-03 | Patched 3770211 passed local checker (556, max 10) and T-CI-01–07. | PARTIAL. Final integrated CI pending. |
| QR-04 orientation and QR-05 touch targets | P2 §3.2. | NO EVIDENCE. Final mobile UI orientation and touch-target checks remain pending. |
| CON-01 and ADR-04 Flutter/mobile | Flutter targets, verified desktop build, and Android 17 x86_64 emulator runtime. | PARTIAL. Android component passed. Release-mode callback routing passed with an isolated package-scoped HTTPS intent. Physical iPhone component verification passed, including signed Release authentication against a disposable backend. Production domain association and integrated Android/iOS acceptance remain pending. Windows is supplementary. |
| CON-02 confidentiality and ADR-03 | AuthGate, scoped privacy receipts, actual workout RLS migration and `supabase/tests/database/workout_rls.test.sql` at `f7bd34c`. T10/T11 real local SQL and API. | PARTIAL for the integrated application. Database ownership checks pass. Android fixture verified account-scoped receipt persistence and deletion isolation. Integrated SQLite/sync isolation and final privacy policy remain. Conditional account deletion has local evidence below. |
| CON-03 claims about estimated performance | P2 wording and FR-04. | NOT IMPLEMENTED. Verify final graph and explanatory wording together. |
| ADR-01 layered mobile design | Auth Gateway and isolated UI, `rep_rank/lib/components/auth/`. | PARTIAL. Remaining layers and feature wiring are pending. |
| ADR-02 local-first | Synthetic conflicts, retries and scope closure passed; proposed revision migration at 3770211. | PARTIAL. Actual SQLite/cloud integration pending. |

## Conditional account deletion evidence

| Decision or requirement | Verified evidence | Status |
|---|---|---|
| U-7/T-5 and CON-02 account deletion | Auth branch fbcd61d adds the Edge Function and additive receipt migration. 69664bd adds the Flutter gate, deletion coordinator, and 11 regression cases. Five disposable endpoint scenarios passed, including the caller-only cascade, other-account preservation, recovery of a lost acknowledgment, and stale-token denial. | PARTIAL. Implemented and verified locally. Android and physical iPhone fixtures verified session and receipt removal, synthetic file purge, and preservation of a second account. Production activation remains gated by U-7/T-5 approval. The real SQLite fixture now verifies target-only purge, preserved settings and receipts, and sync drain before closure. Android cold restart stayed signed out and deleted credentials failed. Actual production SQLite purge and sync hooks remain pending. |

Static analysis was clean and the default Flutter suite passed 40 tests in the deletion round. The new deletion checks do not change the T01–T14 inventory or the previously reported 65 database assertions. See [account deletion implementation and verification](https://github.com/AkshayaKomaragiri/software-engineering-project/blob/eae8f6a/docs/p3/account-deletion-implementation.md) for commands, retry behavior and integration details.

## Contribution and report inputs

- §0.2. Cite the original testing plan and prototype commits `15c3c8a` and `219a777`, then the production auth and verification commits above, draft PR #30, and fixture work on PR #25. List artifacts actually authored or verified.
- §§4.1–4.3. Use the [plan](veda-testing-plan.md) and [fixtures](workout-acceptance-fixtures.md). Keep T01–T14, oracle sources, and honest NONE rows. The auth branch's `docs/p3/veda-auth-evidence.md` lists the scoped 4.4–4.7 results and auth test IDs.
- §§5.1–5.2. Use the table above and update status when release evidence changes. No new orphan production feature was identified on the authentication branch.
- §8. Veda should write the personal reflection in her own words. One candidate verified correction is the account-switch test observation timing, corrected before reporting the passing results.
- §9. Record Codex use for the focused review, test harness, fixture oracles, and documentation. Verify the final text against commands, commit contents, and actual local outcomes. Keep prototype, initial 28-test run, current 29-test run, real-provider runs, policy assertions, and native tests as distinct evidence.
- Appendix B. Pending a clean clone of an integrated release, with the documented instructions followed independently.

## Android runtime follow-up

L01 is closed for Android authentication runtime on emulator-5554. Integrated mobile acceptance remains pending. T09 passed through the production Android entry point for login, invalid credentials, logout, and process restart. T13 passed through the same entry point for registration and native email confirmation. T10/T11 and QR-01 retain their earlier local provider/database evidence. The [Android runtime record](https://github.com/AkshayaKomaragiri/software-engineering-project/blob/badf9656a6eda68878697a016e39ea688dd4d27f/docs/p3/android-auth-verification.md) includes commands, actual results, and screenshots.

### Android release-mode callback follow-up

L01 remains closed for Android authentication runtime on emulator-5554. FR-07/T13 native confirmation and FR-08/T09 cold recovery and restart passed on the production entry point of the release-mode APK with a disposable configuration. CON-01 still needs verified ownership of the final HTTPS domain, final package ID and distributed signing fingerprint, the approved provider allowlist, and integrated iOS acceptance. Physical iPhone component results are in the [evidence notes](veda-p3-evidence-notes.md). CON-02 retains the earlier privacy and deletion fixture evidence. Production deletion stays disabled pending U-7/T-5. See [commands, results, and screenshots](https://github.com/AkshayaKomaragiri/software-engineering-project/blob/6f8b0afda7cce7981c0b0d46888ca7e0169492f4/docs/p3/android-release-auth-verification.md) in auth commit 6f8b0af.

Deletion follow-up at 7003b38 passed 13 targeted tests and static analysis. The existing 40-test total and five endpoint scenarios describe earlier runs. See the [integration and restart evidence](https://github.com/AkshayaKomaragiri/software-engineering-project/blob/90e3458/docs/p3/account-deletion-implementation.md).

L05 partly resolved by local complexity verification. [December 3 evidence](veda-p3-evidence-notes.md#december-3-integration-regression-and-qr-03).

December 3: [Local integration regression](veda-p3-evidence-notes.md#december-3-integration-regression-and-qr-03-evidence), 3770211 + f4ea367 patch. T01/T12 have injected widget evidence; T06–T08/T14 have synthetic sync evidence. T09/T10/T11/T13 retain prior scoped verification. FR-09, ADR-02, QR-03 and QAS-03 are PARTIAL. L05 is partly resolved by the local gate. Official CI and integrated acceptance remain pending.
