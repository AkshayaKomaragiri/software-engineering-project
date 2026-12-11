# Rep Rank hosted regression — December 9, 2026

**Source revision:** `dfcce848af6a88b7f01c89a1172a22aa92b0029e`. Its application code matches the original tested application at `1fa3336268ec856d50d225f7cee70255c52936c1`. This report supplements PR #42. The inventory at the time of this hosted run recorded 16 PASS, 2 PARTIAL, 0 FAIL, 1 NOT RUN. The [revised inventory](final-testing.md) reflects a later local reconnect audit. Hosted H00-H13 statuses remain as recorded below.

**Environment:** Windows clean checkout and Android debug source build using the team’s hosted Supabase configuration. APK bundle inspection confirmed the hosted endpoint and a publishable key type. The previous readiness rehearsal launched this revision and relaunched the installed app without rebuilding while zero local Rep Rank Supabase containers were running. No local backend was started for these hosted checks.

## Results

| ID | Expected result | Status | Observation and evidence |
| --- | --- | --- | --- |
| H00 | Hosted debug app launches | PASS | Prior readiness rehearsal at the same SHA: `flutter run -d emulator-5554 --no-resident` launched; Android reported a running process and installed relaunch returned `Status: ok`. The bundle still contains the hosted endpoint. |
| H01 | Hosted Auth and API resources respond | PASS | Fresh `GET /auth/v1/health` returned HTTP 200. Zero-row `HEAD` requests for the exercise ID and all five privacy-receipt columns each returned HTTP 200. These probes used the public project key and no user records. |
| H02 | Confirmed synthetic account authenticates | NOT RUN | Approved confirmed account access pending. Auth health does not establish sign-in. |
| H03 | Required privacy acceptance persists one owner-scoped receipt and allows entry after re-login | NOT RUN | No approved account sign-in or receipt write. Table reachability does not establish receipt persistence. |
| H04 | Synthetic workout creates, reads, edits and deletes accurately | NOT RUN | No approved hosted workout write. |
| H05 | History shows the exact saved and edited values and reflects deletion | NOT RUN | Requires the H04 fixture. |
| H06 | Previous performance shows the latest saved Bench Press attempt | NOT RUN | Requires a dated synthetic Bench Press fixture. |
| H07 | Progress shows the expected estimated 1RM | NOT RUN | Proposed fixture 135 lb × 8 expects 171 lb. No hosted workout was saved. |
| H08 | Weekly goal change persists and the app displays the corresponding goal | NOT RUN | No approved hosted goal write. |
| H09 | An offline workout survives process restart with networking still off | NOT RUN | Requires a configured, signed-in synthetic account before disconnecting. |
| H10 | Reconnect uploads the offline workout and clears the queue without duplication | NOT RUN | No authorized hosted write or offline fixture. |
| H11 | A second Android device signed into A receives the same hosted entry and edits | NOT RUN | Account access pending. The peer emulator was offline at the initial check. |
| H12 | B cannot see A’s workouts, goals or privacy receipts | NOT RUN | Second approved confirmed synthetic account needed. No attempt was made to access another account. |
| H13 | Separately approved disposable account deletion removes its own account data | NOT RUN | No account with explicit deletion approval. Source inspection found deletion disabled pending U-7/T-5. Do not substitute a direct call to the deletion function for the integrated app test. |

## Sixth migration and failure attribution

Hosted migration history lacks `20261205000000_add_privacy_receipts`, although the receipt API resource responded to the read-only probe. No runtime failure could be attributed to this discrepancy because the authenticated cases did not run.

If an approved run fails, record the first failing user action, sanitized HTTP status and application/PostgREST error code, and the exact policy, constraint, or column implicated. A failed privacy write must remain a failure or partial result even if local acceptance allows navigation. Do not bypass the prompt or change backend settings to continue.

## Authorized run and evidence boundaries

Use approved confirmed account A for the receipt, weekly goal and a small synthetic workout fixture. Verify authenticated receipt persistence with a scoped read or fresh sign-in. Record one Bench Press entry, verify History, previous performance and Progress, edit it and confirm the changed values. Use the same fixture for the offline restart, reconnect and second-device checks, then delete only the test entry and verify the deletion. Use separately approved account B for isolation. For deletion, stop if the integrated app continues to show deletion disabled, even if a disposable account has been approved.

Capture only sanitized screen labels, synthetic fixture values, status codes and the scoped result. Omit passwords, tokens, real user records, account identifiers, and private logs. Keep the original PR #42 artifacts unchanged.
