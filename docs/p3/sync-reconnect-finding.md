# Automatic sync retry after reconnect

The December 10 reference run reproduced a gap in [P2 ADR-02](https://github.com/AkshayaKomaragiri/software-engineering-project/blob/6cd99b9/P2%20Team%203-Final.pdf) on Medium_Phone with disposable local Supabase. FR-09 requires same-account cross-device availability. ADR-02 also calls for automatic synchronization when the network is available, later-revision conflict resolution and preservation of independent additions. It gives no retry deadline.

## Reference build and observations

The formally tested application SHA is `1fa3336268ec856d50d225f7cee70255c52936c1`. The reference APK is an Android debug build from a detached worktree at that SHA with a single cosmetic change in `rep_rank/lib/rep_rank_app.dart`: `debugShowCheckedModeBanner: false` in `MaterialApp`. Reference APK SHA-256: `3a4db4023e3cdd458a74c33d820075d1e26a388d7c3cdd46bb36df5742c6e667`. The original APK, exact-SHA CI metrics and historical artifacts remain unchanged.

| Reference time | Observation |
| --- | --- |
| 0:26–1:04 | No active default network before save or at force-stop. The 135 lb, three-set, ten-rep entry saved locally and the weekly goal advanced to 3 of 3. |
| 1:10–1:45 | Offline relaunch succeeded. History retained the Dec 10 date and exact measurements. Progress showed a new 180 lb estimate. |
| 1:56–2:27 | The default network returned. The independent server query at 2:12 found no matching live row. Account showed Sync failed with one change pending. The manual retry followed about 32 seconds after network restoration. |
| 2:28–2:38 | Sync now changed Account to Up to date with zero pending changes. Independent verification found the same live exercise ID locally and on the server, each with three sets of 135 lb × 10. |

The [timeline](evidence/reconnect-audit/reference-timeline.json) and [sanitized server and SQLite comparison](evidence/reconnect-audit/server-verification-sanitized.csv) use a consistent alias for the verified matching exercise ID. Set numbers enumerate each extract. Local and server set IDs were not compared for equality. The raw video and extracts remain in local rehearsal evidence. The earlier manual recording also showed Sync failed followed by successful manual retry. The exception behind that earlier failure was not retained.

## Findings and limits

The [production wiring](https://github.com/AkshayaKomaragiri/software-engineering-project/blob/1fa3336/rep_rank/lib/workout/workout_services.dart#L32-L66) and [sync service](https://github.com/AkshayaKomaragiri/software-engineering-project/blob/1fa3336/rep_rank/lib/workout/components/sync/rep_rank_sync_service.dart#L68-L130) include explicit sync triggers and leave failed uploads pending. Review found no network-reconnect trigger in the production path. The reference run reproduced the missing automatic retry for the tested sequence. Manual retry recovered the entry without duplication. T06’s online cross-device transfer remains a separate PASS.

- **T07 PARTIAL.** Offline durability and manual recovery passed. Automatic retry after reconnect failed in the reproduced sequence.
- **T08 PASS at the RPC boundary.** Identical replay after an unread response preserved one session, one exercise entry and two unchanged sets. App-level acknowledgment handling and retry scheduling remain outside that test.
- **T14 PARTIAL.** The original real-device run verified B-then-A convergence. The [focused component rerun](evidence/reconnect-audit/focused-component-rerun.log) passed T-SYNC-03, T-SYNC-04 and T-SYNC-05 with temporary SQLite stores, a fake cloud and explicit sync calls. It ran at `03f849ec001270fe75d5ae9323c872fd69a8d7ca`, which differs from the tested SHA only in README files. The reverse order and independent additions remain unverified with two emulators against Supabase.

The [revised inventory](final-testing.md) records **14 PASS, 4 PARTIAL, 0 FAIL, 1 NOT RUN**. The original 113 Flutter passes, one opt-in skip, 73.55% exact-SHA CI coverage and complexity results retain their original scopes. Hosted authenticated workflows remain outside this finding.
