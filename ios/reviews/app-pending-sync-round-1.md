# Slice 34 · Pending progress and journal uploads · Fix round 1

## 1. Files changed

- `YabaiKit/Sources/AppCore/AppPendingProgressFlushCoordinator.swift` owns the explicit first pass and the internal observer decision callback.
- `YabaiKit/Sources/CoreModel/ModelFlow.swift` and `CurrentValueFlow.swift` preserve access to a synchronous first value when a current-value source is exposed as a model flow.
- Under `YabaiKit/Tests/AppCoreTests/`, changed `AppPendingSyncAddedTest.swift`, `AppPendingProgressFlushCoordinatorTest.swift`, `AppProgressSyncStartupRetryCoordinatorTest.swift`, `PendingSyncTestHarness.swift` and `PendingSyncTestSupport.swift`.
- Created `reviews/app-pending-sync-round-1.md`. The two prior reports, DataRepository, Android, dependencies, design system and port plan are unchanged by this round.

## 2. Kotlin coverage and fixes

### P2 · Explicit flush crossing a reader exit

`AppPendingProgressFlushCoordinator.kt:124–149` samples progress before the first journal value and checks the reader lease after that value. Swift now uses the same `prepareExplicit` for both paths. It builds keys, checks the hold, resolves eligible remote items and records the external attempt. For a current value all four steps run on the main actor before return. The caller's scope runs the push and final policy record. A cancelled scope skips the synchronous reservation. When the journal needs to emit, the scoped task awaits that first value before preparing the attempt.

The original `ModelFlow` erased the synchronous read. Starting a task immediately with an isolated stream iterator still failed both regressions. The package-only accessor reads the live `CurrentValueFlow.value` without creating a subscription. Ordinary stream factories retain their async path, including the combined journal DAO flows.

### P2 · No-push assertions racing the observer

`AppProgressSyncStartupRetryCoordinatorTest.kt:62–87` drains runnable jobs before checking the blocked push count. The Swift harness now counts one decision per settled observation, including empty selections. It waits for the next decision after advancing virtual time. If the observer chose to push, the harness also waits for a new invocation at the fake, before the gate. Positive checks still wait for the failure callback. Summary publication order and production policy behavior are unchanged.

The same wait covers the startup test and all eight checkpoints in `AppPendingProgressFlushCoordinatorTest.kt` — unavailable catalog, open end, unknown source, offline source, three offline artifacts, marked-failed progress, changed page during throttle and reconnect during backoff. The catalog test now passes `{ [] }` even after repository items arrive, matching Kotlin line 69.

The remaining slice files — `AppPendingRemoteSync.kt`, `AppPendingRemoteSyncKeys.kt`, `AppProgressSyncNoticeController.kt`, `AppProgressSyncStartupRetryCoordinator.kt`, `AppRemoteArtifactAutoFlushPolicy.kt` and `SourceProgressSyncFailureReporting.kt` — needed no production changes. No slice file was omitted.

## 3. Tests

All 34 Kotlin tests remain ported, with none skipped or deferred. There are 20 coordinator, 4 summary, 4 notice, 2 startup and 4 policy cases. The original 13 Swift additions remain. This round adds four Swift checks.

- `explicitBackgroundFlushDoesNotDuplicateSameTurnReaderExit` joins both jobs after a background flush, lease close and exit flush without an intervening await. The Grimmory EPUB has CFI `epubcfi(/6/18!/4/2:42)`, progress 0.995 and a pending session. Before the fix both pushers recorded two calls. Each must record one.
- `explicitFlushReservesPageFourBeforeReturningWithGatedPush` checks that the online Kavita page-4 key starts eligible and immediately becomes ineligible. It was still eligible before the fix.
- `explicitFlushChecksReaderHoldAfterDelayedJournalEmission` protects the existing delayed path. Closing the lease before the journal emits must allow the background upload. This path already passed before the fix.
- `noPushCheckpointDetectsDuplicateWithSeparateStartupPolicy` deliberately separates the two policies while sharing the clock and blocked pusher. Before the fix the two-call assertion failed in 50 of 50 trials, although waiting for the second call confirmed it every time. After the fix the deliberately wrong one-call assertion failed in all 50 trials. The permanent test checks for two calls immediately at the checkpoint in each trial, with no follow-up wait. The original shared-policy test still requires one.

## 4. Deviations and questions

No known deviation for the reviewed cases. The synchronous path applies to flows exposing a current value. An arbitrary async stream has no synchronous read contract and uses the first-emission path. The delayed test waits for subscription before closing the lease and supplying the snapshot. No new iOS-only API or open question.

## 5. Commands and results

The first run used the original coordinator and wait logic. Its 53 issues were two duplicate counts, one eligibility check and 50 missed duplicates. The second run was the unsuccessful immediate-task experiment. The third used the corrected harness with the deliberately wrong expectation. Only that negative control failed.

```text
scripts/kit-test.sh --disable-automatic-resolution --filter 'explicitBackgroundFlushDoesNotDuplicate|explicitFlushReservesPageFour|explicitFlushChecksReaderHold|noPushCheckpointDetectsDuplicate'
✘ Test run with 4 tests in 2 suites failed after 0.040 seconds with 53 issues.

scripts/kit-test.sh --disable-automatic-resolution --filter 'explicitBackgroundFlushDoesNotDuplicate|explicitFlushReservesPageFour|explicitFlushChecksReaderHold'
✘ Test run with 3 tests in 1 suite failed after 0.018 seconds with 3 issues.

scripts/kit-test.sh --disable-automatic-resolution --filter 'explicitBackgroundFlushDoesNotDuplicate|explicitFlushReservesPageFour|explicitFlushChecksReaderHold|noPushCheckpointDetectsDuplicate'
✘ Test run with 4 tests in 2 suites failed after 0.037 seconds with 50 issues.

scripts/kit-test.sh --disable-automatic-resolution --filter AppCoreTests
✔ Test "progress changes do not rebuild catalog snapshots" passed after 0.355 seconds.
✔ Suite ObserveAppCatalogSnapshotsUseCaseTest passed after 0.356 seconds.
✔ Test run with 353 tests in 54 suites passed after 0.357 seconds.

scripts/kit-test.sh --disable-automatic-resolution --filter AppCoreTests
✔ Test "progress changes do not rebuild catalog snapshots" passed after 0.331 seconds.
✔ Suite ObserveAppCatalogSnapshotsUseCaseTest passed after 0.333 seconds.
✔ Test run with 353 tests in 54 suites passed after 0.334 seconds.

scripts/kit-test.sh --disable-automatic-resolution --filter AppCoreTests
✔ Test "progress changes do not rebuild catalog snapshots" passed after 0.350 seconds.
✔ Suite ObserveAppCatalogSnapshotsUseCaseTest passed after 0.353 seconds.
✔ Test run with 353 tests in 54 suites passed after 0.354 seconds.

scripts/kit-test.sh --disable-automatic-resolution --filter DataRepositoryTests
✔ Test "room remote catalog repository chunks large source catalog delta deletes" passed after 0.249 seconds.
✔ Suite RemoteCatalogRepositoriesTest passed after 0.250 seconds.
✔ Test run with 157 tests in 25 suites passed after 0.250 seconds.
```

All four new checks passed in each of the three AppCore runs. The cached ZIPFoundation manifest emitted its watchOS v4 deprecation warning. No changed-target warnings. `git diff --check` exited 0 with no output. The two original review files still match their pre-round SHA-1 hashes. I did not run the full suite, Android, a simulator or live persistence and network checks.

## 6. Suggested port plan update

Line 34 is ready for reviewer verification. Both P2 findings are fixed. The explicit current-value path reserves the attempt before return, and all nine previously weakened checks wait for the observer decision. Record 34 Kotlin tests ported, 17 Swift additions, no deferrals and no dependency changes. Full-suite and simulator verification remain with the reviewer.
