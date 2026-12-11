# Slice 29 review — reader persistence, progress pushes and journal hooks

Reviewed the working tree against `HEAD`, including the untracked files, the ten specified Kotlin sources and all four Kotlin test files. No production parity defect was demonstrated on the realistic inputs exercised. One low-priority test-coverage finding remains below.

Paths below are relative to `ios/`; Kotlin paths start with `../`.

## Findings

### P3 — The clear-during-session-merge test no longer guarantees the original interleaving

- **Swift:** `YabaiKit/Tests/AppCoreTests/RoomReaderSessionStoreTest.swift:171–187`.
- **Kotlin:** `../app/src/test/java/com/example/unifiedreader/RoomReaderSessionStoreTest.kt:351–386`, with `BlockingPreferenceMap` at the bottom of that file.
- **Input:** update a comic session to page count 12 and `pageFitMode = FitWidth`, with `clearItem` launched while the preferences merge is in progress.
- **Kotlin result/coverage:** the test waits for the map's entries getter to signal that the merge has started, launches clear, releases the merge, joins both calls and asserts no session in memory or storage. The merge-start assertion is part of the test.
- **Swift result/coverage:** the two final-state assertions survive, but the test launches two tasks 100 times without an equivalent merge-start rendezvous. Entirely sequential executions satisfy it as well; repetition does not guarantee the Kotlin overlap. This is a weakened concurrency test, not evidence that the production store is incorrect.
- **Verification:** read both tests; ran scratch test `mergeTestFinalAssertionsAlsoPassWithoutOverlap` with both serial orders, update → clear and clear → update. Both passed the same final-state assertions. The ordinary ported test also passed. Kotlin was not executed in this review.
- **Follow-up:** restore an observable merge-start/barrier assertion if a suitably narrow test seam is available. Until then, count this case as weakened rather than fully equivalent. The coder already discloses the limitation. Production `RoomReaderSessionStore.swift:179–187` holds the state monitor across the merge and publication, matching Kotlin on inspection; no production fix is proposed by this finding.

## Test parity audit

**26 Kotlin tests accounted for: 25 preserve their test contract with the platform adaptations below, 1 has weaker scheduling coverage, 0 missing or skipped. All 26 retain their outcome assertions.** Of the 25, three are direct codec cases and 22 adapt coroutine, database or constructor mechanisms.

| Suite | Kotlin | Preserved | Weakened | Missing | Audit |
|---|---:|---:|---:|---:|---|
| `RoomReaderSessionStoreTest` | 14 | 13 | 1 | 0 | DAO calls, row cardinality, state, preferences, timestamps and sync-state assertions retained. The merge race is the finding above. |
| `JournalRecordingAdaptersTest` | 6 | 6 | 0 | 0 | First/restored-page suppression, forward and backward changes, visit propagation and one-based page assertions retained. `persistenceSingle` preserves Kotlin `single()`/count checks. |
| `ReaderSessionEntityCodecTest` | 3 | 3 | 0 | 0 | JSON-over-legacy precedence, invalid-JSON fallback and legacy/JSON write assertions retained. Added deterministic clock assertion. |
| `RemoteAwareJournalReadingSessionRecorderTest` | 3 | 3 | 0 | 0 | DIRTY/CLEAN and single-call assertions retained. The two unused dependencies and their setup were explicitly authorized for removal. Both Kavita test names remain, although their setup now coincides. |

The 13 preserved store cases cover selected startup reads; merged preferences; deleting both states; direct and requested flush; no queued session resurrection; replacing a session while retaining unrelated preferences; startup-before-write; a newer save before a CAS writer; ignoring saves after clear; restoring a tombstone; keeping new restored state against an old delete; and deleting stale restored state without a new save. Real in-memory GRDB replaces Room fakes, and explicit gates/draining replace the Kotlin test scheduler. The last case installs its gate after both initial writes finish rather than at absolute startup call 2; its final assertions and intended stale-delete scenario survive. No test builds a real server coordinator, so none needs deferral to line 43.

The **28 added test declarations** assert behavior: push selection/order and all outcomes/callbacks, error handling and cancellation, late saves, explicit unread reset deletion, newer-server-copy policy and hold threshold; all progress codec fields and enum fallbacks; adapter forwards/observations and comic/book clearing; hydration, seed chunking/failure/cancellation and flush ownership; decorator forwards, clocks, locator mapping and explicit sync state. They are not merely construction or smoke tests. With the existing 48 tests, AppCore has **102** test declarations. Parameterized cases are not counted as additional declarations.

## Persistence and concurrency checks

- The progress and session write mutexes are each **store-wide**, as in Kotlin, not newly allocated per item. Thus each item's writes are serialized, and the same category also serializes across items. Each queued operation reads current state after acquiring its write lock. `clearProgress` checks for a newer value before deleting; clear/restore writes also re-read current state.
- CAS compares the entire expected snapshot while holding the state monitor. A mismatch performs no persistence. Once CAS matches, its database operation uses the latest state under the progress lock. A later queued save runs after an already-started database write and persists the new value.
- Hydration is serialized and idempotent, initializes startup first and merges memory over persisted rows, filtering tombstones. Startup seeding deduplicates/chunks IDs at 900, does not mark hydration complete or initialize startup, and has independent progress/session read fallbacks. Cancellation is checked before moving past those fallbacks.
- Flush joins tracked writes and repeats until none remain; it does not depend on task results, matching Kotlin `Job.join`. Cancellation of a flushing caller does not cancel application-owned writers. A requested flush is owned by the injected scope and is not included in its own pending-write set.
- Every new launched production operation uses the caller-supplied `TaskScope`; no detached task or constructor-started collector was added. Queued writes remove their pending entry and signal completion in `defer`, including cancellation. Direct hydration, seeding, CAS and pushing remain caller-owned async work. Scope cancellation remains the caller's lifecycle responsibility.
- New reference state uses `Mutex`, the existing `AsyncMutex`, or the existing flow owner. The mapped progress flow uses a subscriber-owned iterator actor rather than a forwarding task. No new `@unchecked Sendable`, trap, force unwrap or unowned task was found in the ten source files.

Eight temporary test declarations (13 parameterized invocations) ran in `AppCoreTests`:

| Scratch test | Exercised result |
|---|---|
| `suspendedPushThenNewSave` × 4 | Save page 3, suspend push/planning, save page 7, release Pushed/ServerNewer/failure/local-settle. Page 7 stays DIRTY at the new timestamp in memory and GRDB. |
| `suspendedDAOAndCloseFlushKeepLatestSave` | Hold the page-3 DAO insert, save page 7, start flush. Flush stays pending; releasing the DAO yields writes `[3, 7]` and a persisted page 7. |
| `acceptedSettleWithSuspendedDAOThenSave` | CAS has already accepted CLEAN; suspend its DAO insert, save page 7, release and flush. Final row is page 7/DIRTY. |
| `staleCapturedReadDoesNotReplaceNewSave` × 2 | Capture old database rows before suspending hydration/seed, save page 7, then release the old read. New memory wins; hydration status differs correctly between hydrate and seed. |
| `settlementDatabaseErrorIsNotReportedAsUploadFailure` | A successful upload followed by a failing persistence call invokes `onSent` once, never `onFailed`, and throws the persistence error, matching Kotlin's `onSuccess` boundary. |
| `alreadyCancelledOwnerStillCompletesWriteTracking` | Saving on an already cancelled scope leaves no persistent row and does not strand flush/pending tracking. |
| `journalFinishAndBackwardTurnCarryCapturedVisit` | Finish at page 10 then move to page 3; both inputs carry visit 500, even when the visit provider changes after the second save. Finished flags are true then false. |
| `mergeTestFinalAssertionsAlsoPassWithoutOverlap` × 2 | Both sequential orders pass the merge test's final assertions; supports the coverage finding, not a production failure claim. |

All scratch files were deleted before the final two requested target runs. Sources and existing tests were not changed.

## Push plans, codecs and journal checks

`pushDirtyProgress` snapshots only DIRTY/FAILED entries and sorts oldest first, retaining insertion order for equal timestamps. Leave, local replacement/removal, Pushed, ServerNewer and Skipped follow Kotlin. `onSent` deliberately runs for every successful push result, including Skipped and ServerNewer. Ordinary push failures invoke `onFailed`, are returned, and CAS to FAILED; unreachable-address errors invoke the callback and then propagate before marking or continuing. Cancellation and a cancelled transport failure propagate without the failure callback. Exceptions from planning or settlement are outside the upload-failure catch.

Explicit unread resets are removed after a successful push. `newerServerCopy` delegates to the existing shared policy, preserves locator/finish/time fields and produces CLEAN. Hold selection uses only open IDs and the same finished-or-99.5%-complete predicate. Codecs retain every persisted progress field, unknown-enum defaults, JSON-over-legacy preference precedence, the ignored legacy page and the nil page on write.

The comic journal hook suppresses first, restored, unchanged and invalid-page-count saves, and records actual clamped changes in both directions. The session hook deliberately records each save as Kotlin does; only PAGE locators are incremented. Visits are captured before launch. The finish retraction itself belongs to the unchanged FeatureJournal implementation; its same-visit/earlier-visit/server-finish tests are included in the requested FeatureJournal run. The remote-aware recorder preserves an explicit sync state and otherwise reads `SourceProfile.remoteReadingSessionSyncState`. The dropped local-availability and connectivity parameters are unused in Kotlin and have no lost branch.

## Boundaries and source coverage

All declarations in these ten Kotlin files were compared with their matching Swift files:

- `../source/core/src/main/java/com/example/unifiedreader/`: `PendingProgressPush.kt`, `ProgressPushPlan.kt`, `ReaderSessionProgressStoreAdapter.kt`, `ReaderProgressEntityCodec.kt`.
- `../app/src/main/java/com/example/unifiedreader/`: `ReaderBookEndHold.kt`, `ReaderSessionEntityCodec.kt`, `ReaderSessionHydrator.kt`, `RoomReaderSessionStore.kt`, `JournalRecordingAdapters.kt`, `RemoteAwareJournalReadingSessionRecorder.kt`.

Nothing from that set was left unread. Authorized omissions are the test-access object (`@testable` replaces it), Android logging/injection/dispatcher machinery and the two unused constructor parameters. No Stump branch exists in the specified Kotlin set; none was added in Swift. The new AppCore source files contain no concrete server names or implementations.

The package diff adds only AppCore → CoreCommon (scope/startup), CoreDatabase (entities/DAOs), FeatureReaderCore (reader contracts/codecs), FeatureReaderComics (comic contract/preferences/clear helper), plus AppCoreTests → CoreDatabase/GRDB for its real database harness. All are used. FeatureJournal is correctly absent: journal recorder protocols and values live in CoreModel. Existing CoreModel/DataRepository/FeatureSettings edges remain unchanged. No existing member was made public. The new public persistence seams are required by the public store initializer; source-facing plans, outcomes, codecs and hold helpers have the requested cross-target access. No existing target implementation was edited.

## Commands and results

Tests ran through the required script with `--disable-automatic-resolution`, using the populated `.build`. No dependency fetch or full-suite run was requested. Logs are `/tmp/slice29-review-{appcore,readercore,comics,journal,scratch}.log`.

```text
$ scripts/kit-test.sh --disable-automatic-resolution --filter AppCoreTests
✔ Test "Added: startup seeding deduplicates IDs and uses 900-bind chunks" passed after 0.122 seconds.
✔ Suite ReaderPersistenceAddedTest passed after 0.123 seconds.
✔ Test run with 102 tests in 13 suites passed after 0.124 seconds.
Exit status: 0
```

```text
$ scripts/kit-test.sh --disable-automatic-resolution --filter FeatureReaderCoreTests
✔ Test "Added: shared pager flings at most one page even after a huge drag" passed after 0.956 seconds.
✔ Suite ReaderPagerStateTest passed after 0.957 seconds.
✔ Test run with 114 tests in 21 suites passed after 0.958 seconds.
Exit status: 0
```

```text
$ scripts/kit-test.sh --disable-automatic-resolution --filter FeatureReaderComicsTests
✔ Test "fix round 1: a genuinely empty ZIP name is valid UTF-8" passed after 0.002 seconds.
✔ Suite FixRound1ArchiveTests passed after 0.410 seconds.
✔ Test run with 289 tests in 41 suites passed after 0.410 seconds.
Exit status: 0
```

```text
$ scripts/kit-test.sh --disable-automatic-resolution --filter FeatureJournalTests
✔ Test addedReadingAndShelfRenders() passed after 4.050 seconds.
✔ Suite JournalScreenRendersAddedTest passed after 4.052 seconds.
✔ Test run with 137 tests in 15 suites passed after 4.053 seconds.
Exit status: 0
```

```text
$ scripts/kit-test.sh --disable-automatic-resolution --filter Slice29ReviewScratchTest
✔ Test suspendedDAOAndCloseFlushKeepLatestSave() passed after 0.034 seconds.
✔ Suite Slice29ReviewScratchTest passed after 0.035 seconds.
✔ Test run with 8 tests in 1 suite passed after 0.035 seconds.
Exit status: 0
```

All four requested commands passed. The runner reports 642 tests across them; there were **11 pre-existing skips**: two FeatureReaderCore Metal tests because no Metal device is visible in the sandbox, and nine FeatureReaderComics cases (six excluded Android content-URI cache cases, one AppProgressSummaries ownership deferral, and two device/Metal gesture or lifecycle cases). AppCore and FeatureJournal had no skips. No slice-29 test was skipped.

The only warning observed in successful runs was the unchanged ZIPFoundation manifest's deprecated watchOS v4 deployment target; no AppCore/AppCoreTests warning was emitted. The first scratch version attempted to import FeatureJournal to test the full decorator → journal repository path and failed to link because that edge is intentionally absent. I removed that import and tested emitted inputs instead, without changing Package.swift. That scratch-only linker failure is not a slice finding.

`git diff --check`: exit 0, no output. `git status --short` and `git diff HEAD` were inspected at the beginning and again for the final review scope. `rg` is unavailable; scoped `grep`, `find`, `sed` and Python were used.

## Not checked and handoff

- Kotlin tests were read, not executed; Kotlin results above follow the owning source and assertions. No JVM fixtures were required by this brief.
- No full suite, simulator build, device lifecycle/background suspension, real server upload, or end-to-end AppCore/FeatureJournal wiring was run. Flush primitives were exercised; actual reader-close integration is later work.
- No exhaustive scheduling proof or Thread Sanitizer run. In particular, the exact mid-map-iteration race remains the disclosed test gap.
- Shared implementations were inspected as needed, and the four requested suites cover regressions in their scope; this does not prove every unchanged target's behavior.

**Files changed by this review:** only `reviews/app-reader-persistence.md`. Temporary `YabaiKit/Tests/AppCoreTests/Slice29ReviewScratchTest.swift` was created, run and deleted. No permanent tests added; no source, package, Android, design-system or port-plan edit.

**Suggested `../IOS_PORT_PLAN.md` update:** record slice 29 as implemented and independently reviewed on macOS, with no demonstrated production mismatch, one P3 test-scheduling follow-up, 26 Kotlin tests present (25 contract-preserving, one scheduling-weakened), and 28 added declarations. Link both reports and record the targeted test results. Full-suite validation remains for Claude outside the sandbox. Line 36 still owns lifecycle/scope/visit/flush composition, lines 40/41 own server push implementations, and line 43 owns cross-source integration; none of the 26 tests was deferred there. Do not claim device delivery or full-suite completion from this review.
