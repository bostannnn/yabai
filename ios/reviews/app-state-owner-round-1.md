# Slice 38 · Application state owner · Fix round 1

All four findings reproduced before the fixes. All eight new tests passed afterward. Each of three AppCore runs passed 517 tests, including 80 immediate mark/undo pairs per run.

## 1. Files created or changed

Paths below are relative to `YabaiKit/`. This list covers only the fix round in the existing uncommitted slice.

| Directory | Files |
|---|---|
| `Sources/AppCore/` | `AppOwnerBooks.swift`, `AppLibraryReadStatusController.swift`, `AppOwnerSync.swift`, `RemoteSourceConnectivityStartupCoordinator.swift`, `RemoteSourceHealthCheck.swift`, `RemoteCoverController.swift`, `AppLibraryActionsCoordinator.swift`, `AppStateServices.swift`, `AppViewModel.swift` |
| `Sources/DataRepository/` | `ApplyReadStatusChangeUseCase.swift` |
| `Sources/AppKavita/`, `Sources/AppGrimmory/` | `KavitaRemoteSourceHealthCheck.swift`, `GrimmoryRemoteSourceHealthCheck.swift` respectively |
| `Tests/AppCoreTests/` | New `AppStateOwnerRound1Test.swift`. Updated `AppOwnerHarness.swift`, `AppOwnerTestSupport.swift`, `AppStateOwnerAddedTest.swift`, `AppRemoteDownloadControllerAddedTest.swift`, `RemoteSourceConnectivityStartupCoordinatorTest.swift` |
| `Tests/AppKavitaTests/`, `Tests/AppGrimmoryTests/` | `KavitaRemoteSourceHealthCheckTest.swift`, `GrimmoryRemoteSourceHealthCheckTest.swift` respectively |

Created `ios/reviews/app-state-owner-round-1.md`. Both prior reports are unchanged.

## 2. Kotlin coverage and regressions by finding

### 1 · P1 · Local read status and immediate undo

`AppViewModel.kt:647–656`, `AppLibraryReadStatusController.kt:14–18`, `ApplyReadStatusChangeUseCase.kt:28–38,47–61` and `RoomReaderSessionStore.kt:104–141`.

The owner checks cancellation and starts the batch on the main actor. The controller skips unsupported entries. The use case writes the first supported item's dirty progress, clears the reader position for unread and captures the same timestamp for the journal. The store already owns its write job. The owner scope runs the journal, remaining items in sequence, refresh and toast. Both existing async entry points remain available.

- `finding1PersistedMarkSurvivesImmediateClear` starts the owner, marks Akira CBZ issue 1 finished and clears in the same turn. Before the fix the snapshot was missing and GRDB held zero rows. After both scopes drain, the real in-memory store has one row matching the finished, dirty snapshot taken on return. The cancelled owner made no journal attempt and showed no toast.
- `finding1MarkThenUndoAlwaysEndsExplicitlyUnread` drains the idle owner after each pair. The two pre-fix runs missed the synchronous writes in all 80 pairs and ended finished in 6 and 4 pairs respectively. All 240 pairs in the three final AppCore runs had both immediate writes and ended explicitly unread and dirty.

### 2 · P2 · No session during retry or startup

`AppViewModel.kt:94–96,785–791`, `RemoteSourceConnectivityStartupCoordinator.kt`, `RemoteSourceHealthCheck.kt`, `KavitaRemoteSourceHealthCheck.kt:14–15` and `GrimmoryRemoteSourceHealthCheck.kt:12–13`.

Every conformer must implement `beginCheck()`. Each adapter reads its session once and returns an immediate result or pending work that captures that session. The async `check()` forwards to this requirement. Both adapters explicitly preserve Kotlin's false startup budget. The coordinator applies immediate results during registration and schedules only pending probes. A granted startup budget is exercised by the owner fixture.

- `finding2NoSessionRetryClearsPolicyBeforeReturn` and `finding2NoSessionAndClearCannotLeaveRetryChecking` use the cached Akira catalog and an offline selected source with its stored session removed. Before the fix the policy was still Checking on return and after immediate teardown. It now reads Unknown at both points.
- `finding2NoSessionStartupClearsPolicyBeforeReturn` checks startup and the initial UI state. It passed even before the fix when the task won the race. `finding2NoSessionStartupNeedsNoBackgroundWorkToClearPolicy` checks registration before running any returned work. It failed before the fix and now reads Unknown.
- Both adapters' existing `addedNoSessionReturnsNotConfigured` tests now also require an immediate unconfigured result. The async result and zero API call assertions remain.

### 3 · P3 · Read-only cover generation

`AppViewModel.kt:399–401` and `RemoteCoverController.kt:41–48,316`.

The controller keeps the writable counter private. The coordinator and owner return a `CoverResetGeneration` view with a current value and an async iterator. `finding3CoverResetGenerationIsReadOnlyAndTracksRealResets` could recover the mutable flow before the fix. It now verifies that the cast fails, initial replay is zero, a real cache reset advances the counter to one and then two, and the same subscription receives the latest value.

### 4 · P3 · Independent lists model

`AppViewModel.kt:48–92` and `UnifiedReaderScaffold.kt:105–113`.

Removed the lists argument and storage from `AppStateServices` and the public property from `AppViewModel`. The test host passes its model directly to `AppListLibraryModes`. The owner still supplies `ListLibraryActions`, selection, context restoration and keep-downloaded callbacks.

`finding4HostCanReleaseListsWhileLibraryOwnerRemainsLive` previously retained the lists model through the owner. The weak reference now clears and the library owner can still switch sources. `addedListModeUsesTemporaryFiltersAndListSelectionOpensBook` still checks temporary filters, navigation and selection with the separately supplied model.

## 3. Test accounting

The slice's 106 Kotlin cases remain allocated as follows. No new Kotlin ports or skips in this round.

| Kotlin suite | Cases | Ported in 38 | Deferred to 43 |
|---|---:|---:|---:|
| AppInitialUiStateFactoryTest | 4 | 4 | 0 |
| AppViewModelTest | 87 | 1 | 86 |
| AppViewModelRemoteDownloadsTest | 15 | 0 | 15 |
| Total | 106 | 5 | 101 |

The 101 cases construct real server coordinators through shared test support. The eight new Swift cases bring the slice's Swift additions from 15 to 23. No other Kotlin production work was in this round. The scaffold remains host work for line 46.

## 4. Deviations and questions

No known remaining discrepancy in the four findings. No iOS-only APIs or new dependencies. The earlier saved-series timing question remains open for Android verification. I did not run Android, the simulator, live servers or the full Swift suite.

## 5. Commands and result lines

Inspected the checkout with `git status --short`, `git diff HEAD`, `rg`, `cat` and `sed`. `git diff --check HEAD` returned no output. The existing ZIPFoundation watchOS v4 manifest warning appeared.

`scripts/kit-test.sh --disable-automatic-resolution --filter AppStateOwnerRound1Test` ran before the fixes with six cases, then eight, then after the fixes with eight.

```text
✘ Test run with 6 tests in 1 suite failed after 0.219 seconds with 9 issues.
✘ Test run with 8 tests in 1 suite failed after 0.250 seconds with 11 issues.
✔ Suite AppStateOwnerRound1Test passed after 0.225 seconds.
✔ Test run with 8 tests in 1 suite passed after 0.225 seconds.
```

`scripts/kit-test.sh --disable-automatic-resolution --filter AppCoreTests` ran three times. All exited 0.

```text
✔ Suite ListsRouteAddedTest passed after 0.935 seconds.
✔ Test run with 517 tests in 81 suites passed after 0.936 seconds.

✔ Suite ListsRouteAddedTest passed after 0.920 seconds.
✔ Test run with 517 tests in 81 suites passed after 0.921 seconds.

✔ Suite ListsRouteAddedTest passed after 0.936 seconds.
✔ Test run with 517 tests in 81 suites passed after 0.936 seconds.
```

`scripts/kit-test.sh --disable-automatic-resolution --filter DataRepositoryTests` exited 0.

```text
✔ Suite RemoteCatalogRepositoriesTest passed after 0.144 seconds.
✔ Test run with 158 tests in 25 suites passed after 0.144 seconds.
```

`scripts/kit-test.sh --disable-automatic-resolution --filter AppKavitaTests` exited 0.

```text
✔ Suite KavitaCatalogSyncServiceTest passed after 0.054 seconds.
✔ Test run with 146 tests in 14 suites passed after 0.055 seconds.
```

`scripts/kit-test.sh --disable-automatic-resolution --filter AppGrimmoryTests` exited 0.

```text
✔ Suite GrimmoryCatalogSyncServiceTest passed after 0.011 seconds.
✔ Test run with 80 tests in 9 suites passed after 0.011 seconds.
```

## 6. Suggested update to IOS_PORT_PLAN.md

Record line 38 as ready for review after fixing all four findings in round 1. Record 5 Kotlin ports, 23 Swift additions and 101 integration cases for line 43. Line 45 constructs the lists model independently. Line 46 passes it separately to the host and observes the read-only cover generation. Retain the Android saved-series question. No design-system changes are needed.
