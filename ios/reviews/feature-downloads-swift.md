# Slice 24 — FeatureDownloads logic

Implemented the requested download logic, database store, queue bridge, document repository, local availability and progress-sync side effect. The focused offline suite passes **80 tests: all 48 requested Kotlin tests and 32 added tests**. The full offline suite reports only the documented `CoreCommonTests` sandbox failure; every other test target passes. No compiler warnings in the final focused or full run.

## 1. Files created or changed

Changed `YabaiKit/Package.swift`: added only the `FeatureDownloads` library product, target and `FeatureDownloadsTests` target. Production dependencies are exactly `CoreModel`, `CoreCommon`, `CoreDatabase`, `DataRepository`, `FeatureLibrary`; no direct `YabaiUI` dependency or new third-party dependency.

Created these files under `YabaiKit/Sources/FeatureDownloads/`:

- `DownloadEntry.swift`
- `DownloadEntryDisplay.swift`
- `DownloadEntryEntityMapper.swift`
- `DownloadQueueStore.swift`
- `DownloadsSheetModel.swift`
- `DownloadCompletionSideEffect.swift`
- `RemoteItemDownloadDataSource.swift`
- `RemoteItemDownloadDataSourceResolver.swift`
- `RemoteDownloadQueueController.swift`
- `RemoteDownloadWorkerRunner.swift`
- `RemoteDocumentDownloadRepository.swift`
- `RemoteDownloadQueueWorkSupport.swift`
- `RemoteItemLocalAvailability.swift`

Created the 11 test files listed below under `YabaiKit/Tests/FeatureDownloadsTests/`, and this report.

**Lower-target changes: none.** No helper was made public or changed. Reused the existing `ModelCopying`, UTF-16 string identity, root lowercase, trim/nonblank, integer parsing, distinct-by, ordered collections, date label and clock helpers from `CoreModel`; `AsyncMutex`, session store, safe filename and connectivity contracts from `DataRepository`; `TaskScope` from `CoreCommon`; and `CoreDatabase.DownloadQueueDao`.

No Android, design-system, parity, signing or external Markdown files changed. No branch, commit or push. No iOS-only API added; Foundation file/date APIs, `Synchronization.Mutex` and `os.Logger` build on macOS too. Simulator build was not attempted.

## 2. Kotlin files covered and exclusions

All ten requested whole files from `feature/downloads/src/main/java/com/example/unifiedreader/feature/downloads/` map to identically named Swift files:

| Kotlin | Coverage |
|---|---|
| `DownloadEntry.kt` | Queued item, entry, statuses, snapshots, completion signatures and button state |
| `DownloadEntryDisplay.kt` | Preferred display item and snapshot fallback |
| `DownloadEntryEntityMapper.kt` | Exact field order, base64url without padding, comma-separated sets, newline-separated items, legacy nine-field decoding |
| `DownloadQueueStore.kt` | Sendable protocol and `DatabaseDownloadQueueStore`, including atomic overlap guard, retry and conditional transitions |
| `DownloadsSheetModel.kt` | Sections, summary, ordered day groups, dates, progress and row labels |
| `DownloadCompletionSideEffect.kt` | Protocol and queued-item reconstruction, including comic metadata |
| `RemoteItemDownloadDataSource.kt` | Requirements and dynamically dispatched defaults; URL result |
| `RemoteItemDownloadDataSourceResolver.kt` | First supporting source |
| `RemoteDownloadQueueController.kt` | Enqueue/batch, overlap handling, cancel, retry, remove, clear, open resolution, waiting sources and startup scheduling |
| `RemoteDownloadWorkerRunner.kt` | Ordered downloads, progress, effects, failure messages, user cancellation and system-stop recovery |

From `app/src/main/java/com/example/unifiedreader/`:

- `RemoteDocumentDownloadRepository.kt`: closure-based generic final class, serialized prepare, stored-file checks/deletion, and filename helper. The filename helper remains `internal` (`@usableFromInline` allows its use in the public initializer's default closure).
- `RemoteDownloadQueueWorkSupport.kt`: `SourceProgressSyncDownloadCompletionSideEffect` and the explicitly requested `TaskDownloadWorkScheduler` platform mapping.
- `RemoteItemLocalAvailability.kt`: complete class, with the public minimal `RemoteDocumentReadCache` protocol beside it.

Excluded as instructed:

- All of `DownloadsSheet.kt`: Compose UI belongs to slice 57.
- `RemoteDownloadWorker`, Hilt entry point, WorkManager setup and expedited-work calls: Android mechanisms replaced by the in-process scheduler contract.
- Actual per-server download implementations and Grimmory read cache: later server targets supply the closures and conformance.
- Background `URLSession` / continued-processing execution: not this slice. Work does not gain background execution privileges from this scheduler.

## 3. Tests

The feature module has **46 Kotlin tests**; the selected app repository class has **2**. All **48** were ported with the original test display names and cases; none skipped or deliberately weakened. Swift snake-case function names accompany the original prose names. The two classes in `RemoteDownloadQueueControllerTest.kt` have separate Swift files, as requested.

| Swift test file | Kotlin tests ported | Added tests | Total |
|---|---:|---:|---:|
| `RemoteDownloadQueueControllerTest.swift` | 15 | 0 | 15 |
| `RemoteDownloadWorkerRunnerTest.swift` | 12 | 0 | 12 |
| `DownloadsSheetModelTest.swift` | 12 | 0 | 12 |
| `DownloadsButtonStateTest.swift` | 5 | 0 | 5 |
| `DownloadEntryDisplayTest.swift` | 2 | 0 | 2 |
| `RemoteDocumentDownloadRepositoryTest.swift` | 2 | 8 | 10 |
| `DownloadPersistenceAddedTest.swift` | 0 | 5 | 5 |
| `DownloadSchedulingAddedTest.swift` | 0 | 8 | 8 |
| `DownloadAdaptersAddedTest.swift` | 0 | 4 | 4 |
| `DownloadLogicAddedTest.swift` | 0 | 7 | 7 |
| `DownloadTestSupport.swift` | 0 | 0 | 0 |
| **Total** | **48** | **32** | **80** |

The original in-memory queue store, recording scheduler and data source are ported with synchronized state. `runTest` becomes an async Swift Testing test; Robolectric is dropped. Test URIs use actual file URLs (`file:///book-2`), not Android's host-only `file://book-2`. Repository invalidation tests record the supplied callback directly; they do not import the later comic-cache dispatcher. Their observable invalidation assertions are unchanged.

Added coverage:

- Real in-memory database: put/get/list, observation emission, rejected and accepted conditional status transitions, enqueue/retry overlaps, successful retry/enqueue, progress update, timestamps and deletion.
- Exact small-entry storage text, legacy nine-field records, delimiter/non-ASCII round trip and insertion order, invalid source/status/format names, malformed record and overflowing page count.
- Filename with/without file ID, protocol dispatch to the repository override, concurrent prepares downloading once, unsupported format, zero-byte file, session/remote-ID error messages, parent-directory ownership and repeated delete.
- Scheduler KEEP while pending/running, network wait, controller and direct scheduler cancellation, completion followed by reschedule, generation-checked stale cleanup, scope stop with no immediate retry, cancellation while waiting for the network. The stale-cleanup test deterministically calls cleanup with the old token after a new generation is registered.
- Local availability with/without read cache, first matching sync only, data-source default methods and resolver dispatch.
- Entry flags/signatures, zero-item button progress, batch deduplication/mixed sources/stored-file filtering/scheduling gate, waiting-source order, immediate queued cancel, worker LocalizedError/NSError/blank/absent-message cases, unsupported and nil-download errors, canceled URLSession error handling, clamped progress, DST calendar-day labels and queued metadata fallback.
- Cancellation settlement against the real GRDB store, not only the in-memory fake.

No Kotlin fixtures were generated or Android builds run: the brief explicitly provides the Android unit tests as the parity route for this slice.

## 4. Platform mappings, deviations and questions

Implemented the brief's decided mappings:

- File `URL` replaces `Uri`; the repository uses the caller's `filesDirectory`. It does **not** create its storage directory. **Per-server download closures must create the destination's parent directory**, just as the Android subclass in the repository test does. A regular file must have positive size to count as stored. Removal reports success only after an existing filesystem entry was removed; nonempty directories are not recursively deleted.
- Generic final repository plus Sendable closures replaces subclassing. The shared `AsyncMutex` remains held across download suspension; a waiter rechecks the file before downloading.
- The in-process scheduler reserves an entry before launching on the caller's `TaskScope`, preserves KEEP, waits for available connectivity, and removes only its own generation. It does not retry `Stopped` in-process. Startup `ensureScheduled` can pick the queued entry up later. Direct scheduler cancellation is treated as user cancellation and finishes through the runner's settlement methods; the normal controller path already writes Canceling/Canceled first.
- `NonCancellable` uses an unstructured `Task` that is always awaited. GRDB's async `DatabaseWriter.write` explicitly permits `CancellationError`; doing the final read/write on the canceled task is insufficient. The runner also catches cancellation during its initial DAO load, and the scheduler settles cancellation while waiting for connectivity. These are Swift-specific cancellation boundaries needed because those operations can fail before the Kotlin runner's inner try block.
- DAO failures surface as `async throws`. Unknown `SourceType`, `DownloadEntryStatus`, `FormatType`, bad base64, malformed item records and invalid nonblank page counts throw an internal `DownloadError: LocalizedError`; no silent enum fallback or trap. Explicit Kotlin `error(text)`/`check` messages are retained verbatim; platform parsing exception types/text differ.
- Worker failure text uses `LocalizedError.errorDescription`, otherwise the explicit `NSError.userInfo[NSLocalizedDescriptionKey]`, then `Unknown error` for a blank/missing message. A canceled Swift task or `CancellationError` never becomes Failed. Side-effect warnings use subsystem `com.example.unifiedreader`, category `RemoteDownloadWorker`.
- Observation is a cold `ModelFlow`; each iterator owns a forwarding task over the DAO observation, canceled on termination. There are no constructor-started collectors. Scheduler work belongs to the injected application scope.
- Kotlin ordered string sets use `ModelStringSet`; ordered source sets and groups use the existing ordered collections. Int64 timestamps, lowercase UUIDs, Float progress, explicit Gregorian calendar/time zone and POSIX clock formatting preserve the decided values.

No additional product behavior changes are intended. Background continuation, rendering and app/server wiring remain unimplemented by scope.

Questions / existing Kotlin behavior retained:

- An unsupported selection with no downloadable action items reports “already on this device”; it does not return a separate unsupported result.
- Retry itself does not restrict the entry to Failed/Canceled, and a Failed entry can be run directly. The controller/worker retain those Kotlin guards exactly.
- A download can return without producing a positive-size file; the repository then returns nil, and the worker records “Unable to download …”. It does not create or validate network bytes itself.

## 5. Commands and final output

Required focused command (exit 0):

```text
scripts/kit-test.sh --disable-automatic-resolution --filter FeatureDownloadsTests
✔ Suite RemoteDocumentDownloadRepositoryTest passed after 0.023 seconds.
✔ Test added_databaseCancellationSettlementIsNonCancellable() passed after 0.025 seconds.
✔ Test added_databaseStoreOperationsAndObservation() passed after 0.031 seconds.
✔ Suite DownloadPersistenceAddedTest passed after 0.032 seconds.
✔ Test run with 80 tests in 10 suites passed after 0.032 seconds.
```

No lower-target filter was needed: no lower target changed.

Required full command (exit 1 for the known sandbox failure):

```text
scripts/kit-test.sh --disable-automatic-resolution
✔ Suite SourceContractsAddedTest passed after 0.060 seconds.
✔ Test run with 44 tests in 3 suites passed after 0.060 seconds.
Note: Some test targets reported failures:
  - CoreCommonTests (Swift Testing)
```

The full run reported 1,694 tests across 18 target summaries. Seventeen targets passed; only `CoreCommonTests` reported a failed test: `LibraryPreferencesAdditionsTest.swift:66`, “Added: startup batch applies changes in order and preserves unrelated values”, on `startup.commit(...)`. This is the documented sandbox `UserDefaults.synchronize()` failure. Other existing disabled/platform/opt-in tests retain their existing skip traits. The downloads target passed all 80 tests again in the full run. **No warning lines in either final log.** The reviewer should run the full suite outside the sandbox to confirm the preferences commit there.

Other commands: targeted source/plan/test reads (`cat`, `sed`, `grep`, `find`; `rg` is unavailable), `xcrun swift-format format --in-place` on only the new source/test files, and `git diff --check` (exit 0, no output). Initial compilation exposed a test fixture's noncopyable Mutex storage and an incorrect database-factory name; both were fixed before the successful runs. The first feature-only run passed 46 tests; later runs added the required coverage. All builds used `--disable-automatic-resolution`; nothing was fetched. Final local logs: `/tmp/downloads-tests.log` and `/tmp/downloads-full-suite.log`.

## 6. Proposed IOS_PORT_PLAN.md and parity updates

Do not change the source plan from this session. Reviewer should record slice 24's logic as implemented and tested, pending independent review and the outside-sandbox full-suite check:

- New `FeatureDownloads` target, the 13 source files above, 48/48 Kotlin tests plus 32 added tests, no lower-target changes.
- Closure-based generic document repository; iterator-owned database observation; noncancellable awaited settlement for GRDB; caller-owned in-process KEEP/CONNECTED scheduler. No new constructor collectors.
- Keep slice 57's Downloads UI and later app/server integration/background execution outstanding.

Parity lines covered fully or in part (leave wider UI/integration checkboxes open):

| Checklist location | Coverage now |
|---|---|
| `parity/journal-lists-downloads-settings.md:202` download states / active tracked-item overlap | Logic/store complete |
| `:203–209` enqueue rules | Controller complete; reuses existing CoreModel series expansion |
| `:210–216` worker | Runner and progress-sync side effect complete; cover backfill and system background execution remain later work |
| `:217` server reachability pause/resume | `ensureScheduled`, waiting sources and can-run/can-schedule gates complete; app probes/reconnect orchestration remain |
| `:218` Downloads button | State/progress logic complete; visual ring/dot remain slice 57 |
| `:219–227` Downloads sheet | Model, display selection and action semantics complete; rendering, empty state and navigation wiring remain |
| `:228` auto-clear, Undo/deferred delete, download again | Not covered; app controller remains later work |
| `:229` offline availability | Repository/local availability complete; archive page source and reader diagnostics remain |
| `:372` WorkManager mapping | In-process KEEP/CONNECTED and cancellation mapped; background URLSession/continued processing still open |
| `parity/data-sync.md:178` downloaded filename | Implemented; Grimmory read cache itself remains later work |
| `:197` download queue persistence | Existing DAO now has the feature store/mapping and real-store tests |
| `:240` startup download recovery | `ensureScheduled` available; startup wiring remains |
| `:251` connectivity gating | Injected policy predicates and network wait available; app wiring remains |
| `:273`, `:296` background work | In-process scheduler implemented; background execution still not implemented |
| `:315` previously unchecked download queue/runner details | This slice reads, ports and tests those details; update the uncertainty note |
