# Rep Rank workout acceptance fixtures

These synthetic fixtures supplement the original T01–T14 inventory. They are reusable inputs and independently calculated oracles. Production workout acceptance has yet to run. The approved P2 report is `P2 Team 3-Final.pdf` on the `docs/p2` branch. Coding brief defaults below retain their provisional status.

## Shared workout data

Use account A, a second account B, and two catalog records identified by the team's agreed UUIDs. Use Bench Press and Barbell Row as display names for the fixtures. Use one stable session UUID per date, one exercise log UUID per exercise and session, and one set UUID per stored set. Generate each UUID once and retain it across reloads and sync retries. The labels in this table stand for those UUIDs and do not introduce new schema field names.

| Session date (local) | Exercise | Set IDs and values | Expected estimated 1RM by set |
|---|---|---|---|
| 2026-11-28 | Bench Press | A1: 60 × 10, A2: 75 × 10 | 80, 100 |
| 2026-11-29 | Bench Press | B1: 100 × 5, B2: 100 × 4 | 116.666…, 113.333… |
| 2026-11-30 | Bench Press | C1: 90 × 10 | 120 |
| 2026-11-30 | Barbell Row | D1: 135 × 10 | 180 |
| 2026-12-01 | Bench Press | E1: 180 × 10, explicitly deleted | Exclude from normal history and analytics once owner confirms tombstone filtering |

Write timestamp fixtures in UTC with a specified local date conversion. Use a midday timestamp on each date for the basic case. Add separate near-midnight tests only after the team selects a date-bucketing rule. Weight values are numeric magnitudes. Treat lb as the proposed display unit until U-1 is confirmed. The FR-04 calculation is weight times (1 + repetitions divided by 30).

## Acceptance cases

| ID | Steps and independently expected results | Oracle |
|---|---|---|
| T01 | Save the Nov 29 workout with both sets. Read back exactly one session and one matching exercise log with two set records. The tuples are (100, 5) and (100, 4), and both stable set IDs survive. Verify ordering only after exercise and set order are approved. | FR-01, UC-01 steps 7–8, actual six-table SQL |
| T02 | Hold valid companions constant and replace one field at a time with blank, text, negative weight, zero sets, zero reps, fractional sets/reps, non-finite input where the parser accepts it, or an out-of-range number. A clear field-specific error appears, valid inputs remain, and the repository sees zero writes. | UC-01 A3. Explicit bounds below are coding-brief proposals. |
| T03 | Save Nov 29, record IDs and values, terminate the app, and launch again with the same account. Verify the complete graph survived exactly. Repeat with no workout and with another signed-in account. Warn if cloud history is unavailable as applicable. | FR-02, UC-02, ADR-02, CON-02 |
| T04 | Select Bench Press. The most recent live performance is its Nov 30 set at 90 × 10. Exclude the other exercise on Nov 30 and the later deleted fixture from the expected live result. On a fresh account, continue logging with no previous result. | FR-03, UC-01 step 6 and A2. Tombstone behavior depends on the app layer. |
| T05 | Expect exactly three points for Bench Press, 100 on Nov 28, 116.666… on Nov 29, and 120 on Nov 30. Use approximate numerical comparison before separately checking display rounding. Barbell Row’s 180 and the deleted 240 never determine a Bench Press point. | FR-04, UC-03, P2 Progress component |
| T06 | Save the Nov 29 graph on A, then authenticate as the same account on a second clean device. Verify identical keys and values and exactly one graph. A different account on the second device cannot see it. | FR-09, UC-05, ADR-02, CON-02 |
| T07 | Disconnect after authentication, save the Nov 29 graph, close and reopen offline, and verify it remains locally readable. Reconnect and verify the full graph arrives remotely once. Record local durability separately from cloud recovery. | FR-02, FR-09, ADR-02 |
| T08 | Arrange for an upload to persist remotely while its acknowledgment is lost. Resend the same graph with the same IDs. Compare exact graph counts, IDs and values after the retry. Expected one session, one log, two sets. Retry idempotency remains a proposed implementation contract linked to ADR-02. | ADR-02 and P3 T08 |
| T12 | Search part of a known name and select its agreed catalog ID. A no-match query produces a retryable empty state. Once the catalog is delivered, use its defined alias, such as `rdl` only if present in the accepted list, and verify it resolves the same ID as the canonical name. | FR-10, UC-01 steps 3–5 and A1. Alias details from the coding brief. |
| T14 | Seed a record at 12:00 UTC. Change the same set to (105, 5) at 12:01 on A and (110, 5) at 12:02 on B. Reconnect in both upload orders in separate runs. Expect the same stable set ID with (110, 5) on both devices. Give A and B unique new session and set IDs while offline and expect the union to survive. Equal timestamps are NONE until a tie rule is approved. | ADR-02 and Q-02 |

## Boundaries to wire when the owners hand off

| Input | Assert now in acceptance design | Confirm before enforcing proposed bounds |
|---|---|---|
| Weight | Blank, invalid text, negative, and valid decimal fixture values. An invalid field causes no write and preserves its companions. | Coding brief proposes greater than 0 up to 2000 inclusive. Exercise 0, the smallest supported positive value, 2000 and just above it after precision and units are agreed. |
| Set count | Zero, blank, text, and fractional counts are invalid. A two-set fixture must produce two set rows. | Coding brief proposes 1 through 50. Exercise 1, 50, 51. |
| Repetitions | Zero, blank, text and fractional repetitions are invalid. Exercise the one-repetition boundary. | Coding brief proposes 1 through 100. Exercise 100 and 101. |
| Weekly goal (separate FR-05 row) | 0 rejected, 1 and 7 accepted, 8 rejected. Persist goal 4 and verify it is returned. | The coding brief proposes Monday-to-Sunday. Compare Sunday 23:59 local and Monday 00:00 with a fixed clock. Progress resets while goal 4 persists. Confirm completed-session and empty/deleted-session semantics. |
| Sync revisions | Test older, newer, independent additions and replay. Retain stable IDs. | SQL has no revision column. Confirm timestamp authority, equal timestamps, deletion-versus-edit and acknowledgment behavior. |

## Implementation briefs

| Work | Owner and current pushed state | Next reviewable implementation |
|---|---|---|
| FR-04 calculator | Shreya. No production Dart calculator in fetched refs. | On handoff, place a pure weight/repetitions function in the agreed Progress component. Test exact easy cases, approximate division cases and approved invalid inputs. No schema change. |
| Validation | David logging, Tanishq UI. No pushed validator. | Owner agrees input draft and bounds. Add a pure validation function with field-specific results and a no-write test at the service boundary. |
| Catalog search | Tanishq. Browser interaction only in pushed prototype. | Confirm exercise UUIDs and aliases. Test matching, selection identity, and no-match retry through the agreed catalog interface. |
| Weekly goal | David. Cloud table exists, app service absent. | After week and counting decisions, test the goal and progress service with a controlled clock and repository. |
| Progress aggregation | Shreya. Browser prototype and P2 oracle only. | Use the approved pure calculator, group one exercise by agreed day, skip deleted/missing inputs per contract, and return the sorted maxima. |
| Domain models | Shared across David, Shreya, Anshika, Akshaya and Tanishq. No pushed workout models beyond schema. | Get one shared wire/local mapping agreed. Use actual table and column names with UUID and timestamp contracts. Avoid parallel models. |
| Isolated testing infrastructure | Veda. Independent fixtures now prepared. | Integrate these oracles against the real repository and UI once owners expose entry points. Avoid test doubles that calculate the expected answers. |

Any delegated production implementation belongs on a narrow feature branch. No teammate handoff was confirmed in this run. The local testing branch carries fixture and readiness work.
