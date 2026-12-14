# Slice 35 · Source lifecycle and startup · Fix round 1

All five requested regressions failed twice before the fixes. All 400 AppCore tests passed in three consecutive runs after the fixes.

## 1. Files changed

- Updated `YabaiKit/Sources/AppCore/AppStateHydrator.swift`, `StoredSessionObservation.swift` and `RemoteSourceConnectionController.swift`.
- Updated `YabaiKit/Tests/AppCoreTests/AppStartupAddedTest.swift` and `RemoteSourceTestFixture.swift`. Added `RemoteSourceConnectionRegressionTest.swift` in the same folder.
- Added this report, `reviews/app-source-lifecycle-round-1.md`. The two earlier reports are unchanged.

## 2. Kotlin coverage and regression results

### P2 · Reader cancellation during catalog hydration

`AppStateHydrator.kt:17–26` and `RemoteCatalogRepositories.kt:190–214`. The Swift task group records a child's independent cancellation as that step's result. The parent consumes those results in remote, local, reader order. Ordinary errors still escape through the throwing group immediately. Parent cancellation still reaches all three structured children.

`cancelledReaderHydrationWaitsForBothAkiraIssuesBeforePropagating` seeds two Kavita issues in in-memory GRDB without live DAO observers, holds the queue for 200 ms, lets local finish and throws reader cancellation after 30 ms. Before the fix the repository was ready with zero items even after retry. Now the caller receives cancellation with both Akira IDs already loaded, and retry keeps both.

### P2 · Independent cancellation of a library lookup

`RemoteSourceConnectionController.kt:80–100`. A cancelled cache read exits its lookup task without finishing the session stream. A genuine read error still finishes the stream with the error.

`cancelledLibraryLookupKeepsObservingLogoutAndClearsLibraries` waits for the first lookup of a saved Kavita account with a backup URL to throw cancellation and exit. It puts a library in the form before emitting nil. Previously the stored flag and library remained. Now logout clears both.

### P2 · Scope cancellation during lookup cleanup

`RemoteSourceConnectionController.kt:80–87`. After joining the old lookup, the observer checks its own cancellation and the supplied scope before applying the queued value. Cache publication also checks the scope on the main actor.

`scopeCancellationDuringLookupCleanupDiscardsQueuedLogout` runs the observer in a separate `Task.immediate`, clears the session during a read, pauses cancellation cleanup, cancels the scope and releases cleanup. Previously the observer published one more state. Now the publication count stays unchanged and the last visible account remains signed in.

### P3 · Main-actor progress at cancellation

`RemoteSourceConnectionController.kt:162–178` and `KavitaCatalogSyncService.kt:108–124`. The main-actor callback drains pending reports synchronously. Off-actor callbacks wake the structured consumer. Both paths use one ordered queue and release its lock before updating state. The terminal result still waits for delivery.

`mainActorProgressSurvivesScopeCancellationInSameTurn` uses the fixture's main-actor callback hook and cancels the scope immediately after the report. At callback return and after draining, the label and fraction changed from “Connecting” at 0.1 before the fix to “Reading progress” at 0.6. Sync remains busy without an error.

### P3 · Successful sign-in retry in both doubles

`AppKavitaCoordinator.kt:274–285` and `AppGrimmoryCoordinator.kt:243–251`. Both success paths in the fixture clear the password and error, mark the session stored, stop connecting and use the success message. Kavita also clears both progress fields. The production sign-in path is unchanged.

`successfulRetryAfterRenewalLogoutAndRestoreClearsSignInErrorWithoutEdits` fails sign-in, renews the session, signs out, restores the session and retries for each source. The error survives the session changes. Both doubles previously returned “Connected” with the error still set. Both now clear it on success.

## 3. Test accounting

The slice still has 26 Kotlin cases and 23 Swift counterparts. The review counted 22 equivalent shared cases and one weakened zero-budget case. Two direct Kavita health checks remain on line 40 and one Grimmory check on line 41 because they need the server implementations. No further Kotlin cases were skipped or ported. The five permanent Swift regressions above bring the slice's additions from 19 to 24.

Three temporary controls verified parent cancellation of all hydrations, local self-cancellation waiting for remote and then cancelling reader, and genuine lookup failure terminating observation. Removed the scratch file before the three AppCore runs. Existing tests also cover immediate sibling cancellation on ordinary failure and ordered progress before terminal state.

## 4. Deviations and questions

No new known deviation for the five sequences. Off-actor progress still crosses to the main actor asynchronously. No iOS-only API was added. The saved-series delivery question stays open for Android verification. The real zero-budget API counters remain on line 43. No changes to those tests or to the other Kotlin slice areas.

## 5. Commands and result lines

Inspected the uncommitted slice with `git status --short`, `git diff HEAD` and direct reads of untracked files. `git diff --check` produced no output. The only build warning was the existing ZIPFoundation watchOS v4 deprecation. Two intermediate focused builds rejected a local function's sendability annotations. Declaring the drain closure as `@MainActor @Sendable` resolved both diagnostics.

Before fixes, twice

```text
scripts/kit-test.sh --disable-automatic-resolution --filter 'AppCoreTests.(RemoteSourceConnectionRegressionTest|AppStartupAddedTest.cancelledReaderHydration)'
✘ Test run with 5 tests in 2 suites failed after 0.214 seconds with 12 issues.
✘ Test run with 5 tests in 2 suites failed after 0.213 seconds with 12 issues.
Note: Some test targets reported failures:
  - AppCoreTests (Swift Testing)
```

Focused verification

```text
scripts/kit-test.sh --disable-automatic-resolution --filter 'AppCoreTests.(RemoteSourceConnectionRegressionTest|AppStartupAddedTest.cancelledReaderHydration)'
✔ Suite AppStartupAddedTest passed after 0.214 seconds.
✔ Test run with 5 tests in 2 suites passed after 0.214 seconds.

scripts/kit-test.sh --disable-automatic-resolution --filter AppCoreTests.Slice35RoundOneControls
✔ Suite Slice35RoundOneControls passed after 0.055 seconds.
✔ Test run with 3 tests in 1 suite passed after 0.055 seconds.
```

Final verification

```text
scripts/kit-test.sh --disable-automatic-resolution --filter AppCoreTests
✔ Suite ObserveAppCatalogSnapshotsUseCaseTest passed after 0.299 seconds.
✔ Test run with 400 tests in 62 suites passed after 0.299 seconds.

scripts/kit-test.sh --disable-automatic-resolution --filter AppCoreTests
✔ Suite ObserveAppCatalogSnapshotsUseCaseTest passed after 0.331 seconds.
✔ Test run with 400 tests in 62 suites passed after 0.332 seconds.

scripts/kit-test.sh --disable-automatic-resolution --filter AppCoreTests
✔ Suite ObserveAppCatalogSnapshotsUseCaseTest passed after 0.302 seconds.
✔ Test run with 400 tests in 62 suites passed after 0.302 seconds.
```

CoreCommon and DataLocal were untouched this round, so their filters were omitted. No full suite, simulator, Android build or live servers.

## 6. Proposed IOS_PORT_PLAN.md update

Record line 35 as ready for re-review with all five requested fixes and five failing-before regressions. AppCore now has 400 tests in 62 suites. Keep the saved-series check on 38, direct server health checks on 40 and 41, and the real two-server fixture and zero-budget counters on 43. No design-system change.
