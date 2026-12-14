# Slice 41 · AppGrimmory · Fix round 1

All four requested fixes are in place. The four filtered runs passed all 482 tests. The accepted progress callback isolation difference remains.

## 1. Files and changes

Paths below are relative to `ios/YabaiKit/`. This report is the only new file for this round, at `ios/reviews/app-grimmory-round-1-swift.md`.

| Item | Swift files and final lines | Change |
|---|---|---|
| 1. Immediate progress completion | `Sources/AppGrimmory/GrimmoryProgressSyncService.swift:26–28`, `Sources/AppKavita/KavitaProgressSyncService.swift:25–27` | Each service checks for an unsupported item, a missing active session, then a nil remote ID. The first matching condition returns true. All other inputs require I/O. Both `syncItem` guard sequences remain intact. |
| 2. Reading history | `Sources/DataGrimmory/GrimmoryJournalSyncSupport.swift:51` | Check parent cancellation immediately after the history group returns, before building or writing the cache replacement. Even an empty list runs through the group. Kotlin returns before entering its coroutine scope when the repository is absent or refresh finds no journal changes, so those returns stay unchanged. |
| 3. Address failover | `Sources/DataRepository/RemoteServerAddressFailover.swift:29` | The file's only catch throws `CancellationError()` for `isCancellation(error)` before retry classification can inspect the underlying error. The task cancellation check remains. |
| 4. Connect-only behavior | `Tests/AppGrimmoryTests/AppGrimmoryCoordinatorTest.swift:73–74` | The successful connect case now requires both `syncCount` and `refreshCount` to stay zero. |

The test files for items 1–3 are listed in section 3. No new dependencies, iOS-only APIs or changes to app wiring.

## 2. Kotlin coverage

| Item | Android references |
|---|---|
| 1 | `source/grimmory/…/GrimmoryProgressSyncService.kt:20–26` and `source/kavita/…/KavitaProgressSyncService.kt:20–26` |
| 2 | `data/grimmory/…/GrimmoryJournalSyncSupport.kt:38–45,75–83,112,143–193` and `source/grimmory/…/GrimmoryCatalogSyncUploads.kt:67–75,124–140` |
| 3 | `data/repository/…/RemoteServerAddressFailover.kt:25–39` and the 2026-12-12 iOS cancellation decision in `../IOS_PORT_PLAN.md:1879` |
| 4 | `source/grimmory/…/AppGrimmoryCoordinatorTest.kt:45–56,149–164` and the default refresh in `GrimmoryCatalogSyncService.kt:40–43` |

No requested Kotlin paths were omitted. This round adds no new module ports. The original slice report covers the remaining mappings and the Hilt bindings deferred to line 45.

## 3. Tests

All 50 Kotlin tests in `source:grimmory` and the deferred app startup probe remain ported. None were skipped. Item 4 restores the connect-only constraint in the existing test. AppGrimmory now has 51 ported cases and 29 Swift additions.

Eight new Swift tests cover items 1–3.

- **Item 1.** `Tests/AppGrimmoryTests/GrimmoryProgressSyncServiceTest.swift:165–180` and `Tests/AppKavitaTests/KavitaSourceAdditionsTest.swift:109–126` each exercise the protocol through `fixRound1SyncCompletesImmediatelyWithoutSession`, `fixRound1SyncCompletesImmediatelyWithoutRemoteId` and `fixRound1SyncNeedsIOWithSessionAndRemoteId`. Expected results are true, true and false.
- **Item 2.** `Tests/AppGrimmoryTests/GrimmoryCatalogSyncServiceTest.swift:434–458` adds `fixRound1ParentCancellationDuringHistorySkipsCacheReplacementAndJournalPush`. It holds the history request for book 42, cancels the parent, then resumes the request with an empty success. The child observes cancellation. The sync throws `CancellationError`, with zero cache replacements and zero reads of pending journal entries despite a dirty rating of 8. `Tests/AppGrimmoryTests/GrimmoryTestSupport.swift:167–168,195–196` counts those reads, the first repository call in the journal push.
- **Item 3.** `Tests/DataRepositoryTests/RemoteServerAddressFailoverTest.swift:92–104` adds `fixRound1CancelledRequestWrappingNetworkLossSkipsBackup`. A live task receives `URLError(.cancelled)` wrapping `URLError(.networkConnectionLost)` from the primary. It must throw `CancellationError` and attempt only the primary, even with a working backup.

## 4. Deviations and questions

The public remote source can still deliver progress off the caller's actor. This is the accepted deviation. The failover fix follows the iOS decision that a cancelled URL request takes precedence over a retryable cause. No new questions.

## 5. Verification

Before the production changes, the focused run reproduced six failures across the eight new tests. Both positive I/O cases passed. The history case detected both unwanted operations, and failover returned success from the backup.

```text
scripts/kit-test.sh --disable-automatic-resolution --filter 'AppGrimmoryTests.*fixRound1|AppKavitaTests.*fixRound1Sync|DataRepositoryTests.*fixRound1CancelledRequestWrappingNetworkLossSkipsBackup'
Note: Some test targets reported failures:
  - DataRepositoryTests (Swift Testing)
  - AppKavitaTests (Swift Testing)
  - AppGrimmoryTests (Swift Testing)
```

Final runs from `ios/` all exited 0.

```text
scripts/kit-test.sh --disable-automatic-resolution --filter AppGrimmoryTests
✔ Suite GrimmoryCatalogSyncServiceTest passed after 0.011 seconds.
✔ Test run with 80 tests in 9 suites passed after 0.011 seconds.

scripts/kit-test.sh --disable-automatic-resolution --filter AppKavitaTests
✔ Suite KavitaCatalogSyncServiceTest passed after 0.054 seconds.
✔ Test run with 145 tests in 13 suites passed after 0.054 seconds.

scripts/kit-test.sh --disable-automatic-resolution --filter DataGrimmoryTests
✔ Suite GrimmoryPlatformTests passed after 0.195 seconds.
✔ Test run with 99 tests in 10 suites passed after 0.195 seconds.

scripts/kit-test.sh --disable-automatic-resolution --filter DataRepositoryTests
✔ Suite RemoteCatalogRepositoriesTest passed after 0.160 seconds.
✔ Test run with 158 tests in 25 suites passed after 0.161 seconds.
```

`git diff --check HEAD -- .` produced no output. The build emitted the existing ZIPFoundation watchOS deployment warning. No full kit, Android, simulator, device or live-server run.

## 6. Suggested port-plan update

Close the slice 36 immediate-completion follow-up for lines 40 and 41. Record the two cancellation fixes, the strengthened connect test and the accepted public callback isolation difference for slice 41. Keep line 45 assembly and device verification open. The plan and parity files are unchanged.
