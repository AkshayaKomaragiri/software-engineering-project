# Rep Rank — P3 Testing and Quality Evidence

**Contributor:** Veda Manchana  
**Course:** CS 3354 — Software Engineering  
**Sections:** 4.1–4.3  
**Status:** T01–T14 retained. T15–T19 cover quality requirements. Results identify the verification scope.

---
## 4.1 Risk-Based Testing
<img width="541" height="254" alt="image" src="https://github.com/user-attachments/assets/f455e9dc-33f7-4423-bced-4c398c95bcef" />

## 4.2 Input Partitions and Boundaries
<img width="527" height="282" alt="image" src="https://github.com/user-attachments/assets/5ef5b506-76ab-44cd-8216-360164ee0c08" />
<img width="522" height="381" alt="image" src="https://github.com/user-attachments/assets/e5f0ea20-5505-4d25-83e0-b6793b8287f6" />
<img width="519" height="114" alt="image" src="https://github.com/user-attachments/assets/d4eabf0a-18fe-4296-9719-a6e60298b03f" />

## 4.3 Test Inventory
<img width="527" height="182" alt="image" src="https://github.com/user-attachments/assets/bc90beee-b194-40ce-9e04-ac594a19c5a1" />
<img width="524" height="387" alt="image" src="https://github.com/user-attachments/assets/1aa0c2e3-7bb7-465e-9974-06b455cad8a9" />
<img width="510" height="286" alt="image" src="https://github.com/user-attachments/assets/23453409-848e-4285-ba3c-e3defd2a7e4b" />

### Quality requirement execution cases

T15–T19 extend the inventory using the existing quality procedures. T15 and T17 reference the original provider and CI cases.

| ID and requirement | Setup and execution | Measurable expected result | Evidence and verification status |
|---|---|---|---|
| **T15** · QR-01 — P2 §3.2, QAS-02 token verification | Use a disposable Supabase project, an owned workout row, and the public client key. Follow the existing [provider probe](veda-p3-evidence-notes.md#flutter-suites-and-local-provider) and [database procedures](veda-p3-evidence-notes.md#database-assertions-and-endpoint-scenarios). Query the same protected row with A's valid, malformed and expired tokens, and without a user token. Reuse T10/T11 for cross-account checks. | The valid owner token returns HTTP **200** and **one** matching row. Malformed and expired tokens return HTTP **401**. No-user-token requests return **zero** protected rows. B sees **zero** of A's rows and cannot insert under A. A retains **one** matching row. | **Local security passed.** The linked provider and SQL runs cover token checks and row isolation. Final release-equivalent verification remains pending. |
| **T16** · QR-02 — P2 §3.2, QAS-01 cold start | Use the integrated release build on each supported Android and iOS device profile. Record build SHA, device and OS, session state, and measured network throughput. Verify the test network is within 307–314 Mbps. Fully terminate the process before each of ten consecutive launches per profile. Time each run from the launch action to the first screen accepting input, using the same timing method and session state. Retain all ten measurements per profile. | **10 of 10** qualifying starts on each tested profile take **less than 2.0 seconds**. Record conditions outside the specified range without counting them toward this result. | Android and iOS launches were observed during authentication verification. **Not measured** under the required conditions. |
| **T17** · QR-03 — P2 §3.2, QAS-03 complexity | On the final integrated PR SHA, run the existing [CI procedure](https://github.com/AkshayaKomaragiri/software-engineering-project/blob/3770211/docs/p3/anshika-ci.md). From `rep_rank`, run `dart run tool/complexity.dart --max 10 lib` and retain the function count, maximum score, violation list and CI result. Reuse T-CI-01–07 for checker behavior. | **Maximum complexity ≤10** across all scanned functions, **zero** violations, and a successful QR-03 CI step on the submitted SHA. | **Local threshold passed.** T-CI-01–07 passed locally. The earlier detached overlay checked **556** functions and the [later reconciled overlay](veda-p3-evidence-notes.md#december-3-supabase-configuration-review-follow-up) checked **559**. Both had max 10 and zero violations. Final integrated CI remains pending. |
| **T18** · QR-04 — P2 §3.2 orientation | On the integrated Android and iOS builds, open Today, History, Progress, and Account. On each screen, test portrait → landscape → portrait. Use tab navigation and a primary action in each orientation. Repeat while entering a workout and searching with the keyboard open. Record screenshots and note any required keyboard dismissal. | **4 of 4** primary screens render and remain operable in both orientations on each platform. Navigation and primary actions remain reachable by scrolling or dismissing the keyboard, with no crash, trapped control, or loss of entered values due to rotation. | **Partial Android fixture evidence.** All four tabs opened in both orientations at `8efe186`. Landscape search retained the query and showed matches after the keyboard was dismissed. Progress displayed its placeholder. Integrated Android and iOS execution remains pending. [Emulator findings](veda-p3-evidence-notes.md#december-3-android-ui-findings) |
| **T19** · QR-05 — P2 §3.2 target size | On the integrated Android and iOS builds, list the tappable controls for sign-in, tab navigation, exercise search and selection, workout entry, and account actions. Inspect actual hit regions, including icon-only buttons, at a recorded screen density. Record width and height per control, the native logical unit and its documented mapping to the P2 CSS-pixel threshold. Verify the intended action with a tap near each target edge and record any adjacent activation. | **Every measured hit region is at least 24 × 24 CSS px** after the documented mapping, and edge taps activate the intended control. Record each undersized or ambiguous control separately. | **Not measured.** Emulator screenshots and successful taps are interaction evidence. No complete target-size audit or confirmed native-unit mapping is recorded. |

### Android emulator execution results

December 3, emulator-5554, Android 17 / API 37. These runs used detached checkouts and disposable data.

| Build and scope | Observed execution and result |
|---|---|
| **Tanishq UI, 8efe186 · Android debug fixture** | Missing policy showed restricted Account. Accepting a fixture policy without services showed “Workout services are unavailable.” With synthetic services, all four tabs opened in portrait and landscape. Catalogue search recovered from a no-match query. Bench Press entry and History detail agreed at 3 sets of 8 at 135 lb. Account goal, appearance, fixture sync and sign-out actions ran. Progress displayed its placeholder. The landscape search query survived rotation and results appeared after dismissing the keyboard. |
| **Anshika sync, 3770211 · actual Android debug startup** | A disposable account signed in against real local Supabase, restored its session after force-stop and relaunch, and signed out. Sign-in and restoration reached restricted Account because startup supplied no privacy policy. The production entry point did not reach the four-tab shell. |
| **Anshika sync, 3770211 · separate Android debug fixture** | After explicit fixture policy acceptance, Today, History, Progress and Account opened. Today and History displayed seeded entries, and Progress stayed a placeholder. Account showed “Local only” and Sync now completed using Anshika's sync service with an in-memory store and no cloud adapter. |
| **L06 · confirmed Android system Back failure** | On both fixture builds, system Back from Workout detail went to the Android launcher. Toolbar Back returned to History. No fatal exception was observed in the captured app logs. [Reproduction and evidence](veda-p3-evidence-notes.md#december-3-android-ui-findings) |

Production workout services, persistent SQLite, the real Progress chart, provider-backed workout sync and integrated mobile acceptance remain unverified by these runs.

## Acceptance evidence and test fixtures

The T01–T14 inventory above is the acceptance baseline. Keep the three notes-prototype tests linked to commits 15c3c8a and 219a777. Record production component, local database, real-provider, native process, and mobile evidence with their own scopes in the inventory. Auth evidence and commands live in `docs/p3/veda-auth-evidence.md` on `dev/rep-rank-auth-veda`. Use that source for the detailed results, coverage and auth gaps.

### 4.1 Risk follow-up

- **Private data across accounts:** Require an own-account positive control for both the app and API. Exercise logout and account switching with an open draft, SQLite handle, and sync job on the integrated build. Run database controls under ordinary client roles.
- **Lost or inconsistent workouts:** Check the whole session, exercises and sets after local restart. For sync, reconnect after an offline save, replay after a lost acknowledgement, and verify convergence on both devices after conflicting edits.
- **Incorrect progress values:** Derive expected values from FR-04 and the P2 Progress component. Compare the input units, per-date maximum, plotted dates and labels.

### 4.2 Additional partitions and independent expected results

| Linked case | Fixture and oracle | Status |
|---|---|---|
| T02 | Keep known-valid fields when another required field is missing or invalid (UC-01 A3). Use independent blank, negative weight, zero sets and zero reps inputs. Numerical maximum boundaries from the coding brief remain dependent on team confirmation. | Integrated workout form pending |
| T04 | Give the same exercise two saved performances on different dates and another exercise a newer entry. Selecting the original exercise shows its most recent performance (FR-03). | Workout repository pending |
| T05 | For one exercise, use 60 × 10 and 75 × 10 on the first date, 100 × 5 on the second, and 90 × 10 on the third. FR-04 with P2 daily aggregation gives graph points 100, approximately 116.67, and 120. Keep the 80 result as a lower same-day candidate. Add a higher value for another exercise and exclude it. | Calculator and Progress wiring pending |
| T12 | Partial exercise name match, selection by agreed catalog ID, and no-match retry (FR-10, UC-01 steps 3–5 and A1). | Catalog integration pending |
| T14 | Newer vs. older changes to the same record should converge on the newer change, and independent additions should survive (ADR-02). Equal timestamps remain NONE pending an approved tie rule. | Revision contract and two-device run pending |

Final acceptance rows require results from the integrated release where the scenario includes application interaction. Appendix B remains pending an integrated candidate and Anshika's clean-clone instructions.

See [expanded workout fixtures](workout-acceptance-fixtures.md) for explicit values, deleted records, goal boundaries and distributed sync scenarios. The [P3 traceability and evidence handoff](veda-traceability.md) links approved requirements to implementation status and evidence.

December 3: [Local integration regression](veda-p3-evidence-notes.md#december-3-integration-regression-and-qr-03-evidence), 3770211 + f4ea367 patch. T01/T12 have injected widget evidence; T06–T08/T14 have synthetic sync evidence. T09/T10/T11/T13 retain prior scoped verification. FR-09, ADR-02, QR-03 and QAS-03 are PARTIAL. L05 is partly resolved by the local gate. Official CI and integrated acceptance remain pending.
