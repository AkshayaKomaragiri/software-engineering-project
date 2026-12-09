# iOS simulator acceptance

**Result:** 8 passed, as verified and reported by the test operator.
**Target:** iPhone 18 Pro simulator, iOS 27.2.
**Tested SHA:** `1fa3336268ec856d50d225f7cee70255c52936c1`.

**Method:** App-level end-to-end scenarios on the iOS simulator. The sequence exercised launch, account entry and privacy, workout entry, restart while offline, History and Progress readback, and account isolation. The exact invocation, network isolation procedure, automation framework and raw screenshots were not supplied with the result summary.

| ID | Scenario and expected behavior | Reported result | Screenshot reference |
| --- | --- | --- | --- |
| IOS-01 | Launch opens Rep Rank | PASS. App launched successfully. | S01 - launch screen |
| IOS-02 | Registration and login grant authenticated access | PASS. Registration and login worked. | S02 - authenticated landing screen |
| IOS-03 | Accept the privacy policy and continue | PASS. Privacy acceptance completed. | S03 - privacy screen |
| IOS-04 | Find an exercise and log the lift | PASS. Exercise search and workout logging completed. | S04 - search and saved lift |
| IOS-05 | Reopen offline and recover the saved workout | PASS. The workout persisted across an offline restart. | S05 - post-restart History with offline state |
| IOS-06 | History displays the saved workout | PASS. The logged workout appeared in History. | S06 - saved workout detail |
| IOS-07 | Progress computes estimated 1RM from the lift | PASS. 135 lb × (1 + 8/30) = 171 lb. | S07 - Progress showing 171 lb |
| IOS-08 | Keep workout data separate across accounts | PASS. Account isolation verified. | S08 - account-switch History views |

The screenshot references identify the expected images by scenario. The source images and filenames for this run were unavailable in the release packet and the checked OneDrive transfer. Attach original captures when provided. Existing Android screenshots and earlier iOS component captures carry their original test scope.

## Remaining iOS limits

Physical-device iOS testing, signed Release testing and cross-device Supabase synchronization on iOS remain **NOT VERIFIED** for this candidate. The simulator run does not provide the formal cold-start timing, orientation or touch-target measurements.
