# Rep Rank — P3 Testing and Quality Evidence

**Contributor:** Veda Manchana  
**Course:** CS 3354 — Software Engineering  
**Sections:** 4.1–4.3  
**Status:** T01–T14 inventory retained. Acceptance evidence is tracked by implementation scope.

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
