# Slice 24 review — FeatureDownloads

One confirmed parity finding. Reviewed the uncommitted target, tests and `Package.swift` against the supplied Kotlin sources and the brief's decided mappings. No implementation changes made.

## Findings

### P2 — The outer cancellation handler changes cancellation before the worker starts

**Swift:** `YabaiKit/Sources/FeatureDownloads/RemoteDownloadWorkerRunner.swift:29–41`, particularly the catch at lines 31–35; settlement at lines 117–123.

**Kotlin:** `../feature/downloads/src/main/java/com/example/unifiedreader/feature/downloads/RemoteDownloadWorkerRunner.kt:27–48`; `../feature/downloads/src/main/java/com/example/unifiedreader/feature/downloads/DownloadQueueStore.kt:68–71`.

**Input:** A persisted `Running` entry with action items `book-1`, `book-2`, completed IDs `{book-1}`, current ID `book-2`, current title `Book 2`, and updated time `1`. The task is canceled before its initial `getEntry` completes. The scratch test canceled the task immediately before calling `runEntry` against the real in-memory GRDB store, with the store's clock fixed at `100`.

**Kotlin result:** The initial `store.getEntry` is outside the `try` (which begins at line 48). Its `withContext(ioDispatcher)` propagates cancellation. `runEntry` throws `CancellationException`, returns no worker outcome and makes no settlement write. The entry stays `Running`, with its current-item fields and timestamp unchanged.

**Swift result:** The outer catch intercepts that initial-read cancellation and calls `finalizeStopped` in a fresh task. `runEntry` returns `.Stopped`; the entry becomes `Queued`, its current-item ID/title become nil and its updated time becomes `100`. The completed ID `book-1` is preserved.

**Verification:** Ran `review_initialReadCancellationChangesRunningEntry` in temporary `ReviewScratchTests.swift`. It first proved that the canceled GRDB read itself throws `CancellationError` without changing the row, then asserted the differing result and stored fields through the runner. Passed; scratch file deleted. Kotlin result verified by reading its exact catch boundary and store implementation, not by executing Android tests.

The coder's report discloses this extra boundary, but it is not equivalent in either stored state or return behavior. The brief authorizes an awaited noncancellable task for Kotlin's existing settlement; GRDB cancellation does not require extending settlement to operations that Kotlin leaves outside that handler. Preserve the Kotlin boundary, or explicitly accept this additional behavior change. This finding does **not** challenge the awaited unstructured task used for settlement after a download has started.

## Test parity

Compared all five Kotlin test files, including both classes in `RemoteDownloadQueueControllerTest.kt`, with the Swift test bodies and shared fixtures. The 48 original test display names match exactly. Substantive cases and assertions are preserved; the repository invalidation callback replaces the later cache dispatcher according to the agreed closure mapping. File-URL assertions use the agreed `URL` representation.

| Kotlin test class | Kotlin cases | Faithfully ported | Weakened | Missing |
|---|---:|---:|---:|---:|
| `RemoteDownloadQueueControllerTest` | 15 | 15 | 0 | 0 |
| `RemoteDownloadWorkerRunnerTest` | 12 | 12 | 0 | 0 |
| `DownloadsSheetModelTest` | 12 | 12 | 0 | 0 |
| `DownloadsButtonStateTest` | 5 | 5 | 0 | 0 |
| `DownloadEntryDisplayTest` | 2 | 2 | 0 | 0 |
| `RemoteDocumentDownloadRepositoryTest` | 2 | 2 | 0 | 0 |
| **Total** | **48** | **48** | **0** | **0** |

There are also 32 coder-added tests: repository 8, persistence 5, scheduler 8, adapters 4, logic 7. None of the 48 Kotlin cases is skipped. Robolectric and Android dispatcher setup are replaced by the agreed platform mappings.

Six temporary reviewer tests ran successfully, then were deleted:

- Initial-read cancellation divergence above, using the real database.
- Twenty concurrent overlapping inserts racing one retry: exactly one accepted, exactly one active entry.
- All seven statuses through `ensureScheduled`, with scheduling enabled and disabled; checked the three scheduled statuses, cancel finalization and preservation of paused current-item fields.
- Series expansion, deduplication and stored-file filtering before the mixed-source check; tracked-ID order and the subsequent overlap rejection.
- A database observation's initial emission and a subsequent status/timestamp update.
- Scope cancellation during the second item against the real database: entry requeued, first completed ID preserved, current item cleared and no failure recorded.

## Scope and limitations

Read all ten requested feature logic files and the three requested app files, their Swift counterparts, all original tests and all added tests. Also checked the package diff, the relevant plan decisions, architecture rules, the DAO, `AsyncMutex`, `TaskScope` and the reused series-expansion path.

No other concrete mismatch found in controller outcomes and filtering, overlap/retry guards, conditional status sets, progress and side effects, normal running cancellation, mapper text/legacy records, derived/button state, sheet labels/day grouping, repository locking/file rules, local availability or first-matching progress sync. The store's mutual exclusion is per instance, just as in Kotlin; this is not claimed to be a database-wide transaction across independently constructed stores. The package diff contains only the requested product and two targets, with the specified dependencies.

Scheduler KEEP, initial connectivity wait, cancellation, generation-checked cleanup and ending each outcome were checked against the **supplied in-process mapping**, not the broader Android WorkManager feature set. Background execution remains outside this slice. The existing stale-generation test directly invokes cleanup with an old token; it does not simulate every concurrent task interleaving.

Not checked: Android execution/Gradle, simulator or device builds, real servers and server-specific closures, actual background suspension/relaunch, UI (`DownloadsSheet.kt` is explicitly excluded), disk-failure injection, or exhaustive concurrency interleavings. No exotic Unicode/date fuzzing. The full kit suite was not rerun in this review; the coder's full-suite claim and known preferences sandbox failure were not independently revalidated here.

## Files and validation

Only retained addition from this review: `reviews/feature-downloads.md`. Temporary `YabaiKit/Tests/FeatureDownloadsTests/ReviewScratchTests.swift` was removed. Production sources, existing tests, `Package.swift`, Android files and the plan were not edited.

All test commands used the offline flag:

```text
scripts/kit-test.sh --disable-automatic-resolution --filter FeatureDownloadsTests
```

Baseline: exit 0, `✔ Test run with 80 tests in 10 suites passed after 0.011 seconds.`

With six scratch tests: exit 0, final lines:

```text
✔ Test review_scopeStopPreservesCompletedProgressInDatabase() passed after 0.016 seconds.
✔ Test review_concurrentDatabaseOverlapAndRetry() passed after 0.017 seconds.
✔ Suite ReviewScratchTests passed after 0.017 seconds.
✔ Test added_databaseStoreOperationsAndObservation() passed after 0.017 seconds.
✔ Suite DownloadPersistenceAddedTest passed after 0.018 seconds.
✔ Test run with 86 tests in 11 suites passed after 0.018 seconds.
```

Final run after deleting scratch tests: exit 0, final lines:

```text
✔ Test added_concurrentPreparesDownloadOnce() passed after 0.081 seconds.
✔ Suite RemoteDocumentDownloadRepositoryTest passed after 0.083 seconds.
✔ Test added_databaseCancellationSettlementIsNonCancellable() passed after 0.080 seconds.
✔ Test added_databaseStoreOperationsAndObservation() passed after 0.097 seconds.
✔ Suite DownloadPersistenceAddedTest passed after 0.100 seconds.
✔ Test run with 80 tests in 10 suites passed after 0.100 seconds.
```

Other checks: `git status --short`, `git diff -- YabaiKit/Package.swift`, `git diff --check`, targeted source reads, and a Python comparison of original test display names (`Kotlin tests: 48`, `Swift original display names: 48`, `Missing: []`, `Unexpected original names: []`). `rg` is unavailable; targeted `grep`/`find` were used. All three test logs contain no compiler warnings or errors. Logs are `/tmp/feature-downloads-review-{baseline,scratch,final}.log`.

## Proposed plan update

Record slice 24 as implemented and independently reviewed, with 48/48 Kotlin tests plus 32 added tests, and **one open cancellation-boundary parity finding**. Do not mark the slice fully accepted until that finding is resolved or the deviation is explicitly accepted. Keep downloads UI, server/app wiring and background execution outstanding. `../IOS_PORT_PLAN.md` was not edited.
