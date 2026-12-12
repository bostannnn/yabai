# Slice 34 · Pending progress and journal uploads

## 1. Files changed

Under `YabaiKit/Sources/AppCore/` I extended `AppPendingRemoteSync.swift` and added the following files.

- `AppPendingProgressFlushCoordinator.swift` and `PendingProgressObservation.swift`
- `AppPendingRemoteSyncKeys.swift` and `AppPendingRemoteSyncSummaryBuilder.swift`
- `AppProgressSyncNoticeController.swift` and `AppProgressSyncStartupRetryCoordinator.swift`
- `AppRemoteArtifactAutoFlushPolicy.swift` and `SourceProgressSyncFailureReporting.swift`

Under `YabaiKit/Sources/DataRepository/` I changed the pending-push paths in `SourceProgressSyncRegistry.swift` and `RemoteArtifactSync.swift`. The two catches previously turned a cancelled HTTP request into a failure value. Catching it there stops subsequent pushes before the app sees the result. Both paths use `CoreModel.isCancellation`, check task cancellation and also reject cancellation returned in a list of failures. The separate single-item sync API was outside this slice.

Under `YabaiKit/Tests/AppCoreTests/` I added the five test files in section 3, `AppPendingSyncAddedTest.swift`, `PendingSyncTestHarness.swift` and `PendingSyncTestSupport.swift`. This report is `reviews/app-pending-sync-swift.md`.

**Dependencies and visibility.** No new edges, manifest changes, third-party packages, changes to existing access levels or iOS-only APIs. All required APIs were reachable. The new Kotlin internal entry points are public in AppCore as on line 28. Test code uses `@testable import DataRepository` for the hydration flow's setter. Journal contracts are already in CoreModel. Local availability is already in FeatureDownloads.

## 2. Kotlin coverage

All seven files in `app/src/main/java/com/example/unifiedreader/` are covered. The current files total 1,009 lines against the survey's 1,019. The relevant refactor entry moves `progressPushWarningMessage` to `source:core` (already in AppCore on line 28). The notice and pending value types remain in their Kotlin files and were taken on line 30. Line 29 supplied the push/settle and reader persistence code and the book-end helpers. Nothing was reimplemented from those earlier slices.

The seven production files contain no named server branches to translate or remove. The notice builder's single-source and multiple-source names both use `SourceType.displayName()` through `profile.displayName`. Missing progress resolves through CoreModel's `remoteItemSourceType`. Group order follows `SourceType.allCases`. Raw names remain in the keys and logs. Only the test data names Kavita and Grimmory. No Stump case, fixture or code was added.

### Declaration map

The left column gives the Kotlin file stem and line. Swift uses the same file stem unless a different file or type is named. Data fields and constructor arguments follow their owning types.

| Kotlin | Swift |
|---|---|
| AppPendingProgressFlushCoordinator 24–38, class, injected dependencies, retained items, attempts, last summary and reporter | `AppPendingProgressFlushCoordinator`, explicit initializer, `retained`, `attempts`, `lastSummary`, `reporter` |
| 40 `retainProgressItem` | Same method |
| 47 `observeDirtyProgress` | Same entry point, `PendingProgressObserver.run`, `PendingProgressInputs.receive/takeGeneration/fire`, `PendingProgressObservation.matches` and coordinator `collect` |
| 124 `flushPendingProgress` | Same method plus `flushExplicit` and `ModelFlow.firstJournalSnapshot` |
| 152 `recordRemoteSyncAttempt`, 166 `rememberAttemptedPendingArtifacts` | `recordRemoteSyncAttempt` including the nonempty attempted-items branch |
| 180 `flushPendingRemoteProgress` | Same method and `reportPendingFailures` in SourceProgressSyncFailureReporting |
| 214 `recordSyncAttempts`, 231 `publishPendingRemoteSyncSummary` | Same methods |
| 239 `withPendingSyncItems`, 252 `withPendingSyncKeys`, 260 `withoutUnavailableProgressSources` | First two keep their names, last filter is in `remoteItems` |
| 269 `PendingProgressObservation`, 280 `PENDING_PROGRESS_DEBOUNCE_MILLIS`, 281 `LOG_TAG` | PendingProgressObservation.swift, `pendingProgressDebounceMillis`, category `ProgressFlush` in the reporter |
| AppPendingRemoteSync 16 `AppPendingRemoteSyncItemState`, 21 `AppRemoteSyncAttempt`, 27 `AppPendingRemoteSyncItem` and `sortKey` | Same types and stored key, line 30 |
| 48 `AppPendingRemoteSyncSourceGroup` and counts, 64 `AppPendingRemoteSyncSummary` with groups, gone items, counts, `hasPending` and `goneItemIds` | Same types and members, line 30 |
| 93 `buildPendingRemoteSyncSummary`, 165 `JournalSnapshot.titleOf`, 171 `UnknownBookTitle` | AppPendingRemoteSyncSummaryBuilder.swift, same functions with inline “Unknown book” fallback |
| 173 `withAttempts`, 184 `toPendingRemoteSyncItemState` | Extensions in AppPendingRemoteSync.swift |
| 181 `ReaderProgressSnapshot.isPendingRemoteSync` | AppPendingRemoteSyncKeys.swift |
| 192 and 210 `toPendingRemoteSyncItem` on entry and session | Separate extensions in AppPendingRemoteSyncSummaryBuilder.swift |
| AppPendingRemoteSyncKeys 14 `pendingProgressKeys`, 28 `pendingJournalKeys`, 34 and 44 `pendingRemoteSyncKey` | Same functions and extensions, progress construction in `ReaderProgressSnapshot.pendingKey` |
| 54 `pendingSyncKeys`, 61 `isPendingSync`, 64 `PendingRemoteSyncKey` and `sortKey`, 73 `toAutoFlushKeys`, 82 `resolvableIn` | Same functions, type, stored key and array extensions |
| AppProgressSyncNoticeController 7 `AppProgressSyncNotice` | AppProgressSyncNotice.swift, line 30 |
| 17 controller and `nextNoticeId`, 20 `reportFailures`, 32 `dismissNotice` | Same class, counter and methods |
| 44 `isQueuedOfflineFailure`, 47 `toProgressSyncNotice`, 68 `syncNoticeLabel` | Failure, array and optional artifact extensions |
| AppProgressSyncStartupRetryCoordinator 17 `RemoteSyncAttemptRecorder`, 20 class, 30 `retryAfterHydration` | Same alias, class and method, with `retry` for the ready snapshot |
| 100 `filterStartupProgressItems`, 110 `filterStartupJournalItems` | Separate filters in `retry`, concatenated in that order before distinct by ID |
| 117 `StartupRetrySnapshot`, 122 `LOG_TAG` | `StartupRetryInputs` holds the ready flags and items, returns the first ready catalog. Category `ProgressSyncStartup` in the reporter |
| AppRemoteArtifactAutoFlushPolicy 14 class, time constructor, no-arg constructor and `attemptsBySource` | Same class, defaulted clock and mutex-protected ordered map |
| 22 `eligibleItemsForAutomaticFlush`, 47 `recordAutomaticFlushAttempt`, 60 `recordExternalFlushAttempt` | Same methods |
| 72 `canAttemptSource`, 83 `recordAttempt`, 108 `fingerprintsBySource` | `SourceAutoFlushAttempt.canAttemptSource` and the two policy methods |
| 127 `AppRemoteArtifactAutoFlushKey` and `fingerprintPart`, 135 `pendingRemoteArtifactAutoFlushKeys` | Same type, stored part and function |
| 142 `pendingProgressAutoFlushKeys`, 154 `pendingJournalAutoFlushKeys`, 160 and 169 `pendingAutoFlushKey` | Startup maps unsorted pending progress and `pendingJournalKeys` through `PendingRemoteSyncKey.autoFlushKey`. Same artifact, item ID and timestamp for each kind. Distinct precedes the stable fingerprint sort |
| 178 `SourceAutoFlushAttempt`, 184 `SourceAutoFlushFingerprint`, 188–189 throttle and failure backoff constants | Same structs and constants. Sorted parts use literal UTF-16 keys |
| SourceProgressSyncFailureReporting 6 `withoutDownloadedReachabilityFailures`, 21 `allItemsForSourceAreDownloaded` | Same array extension with a nonempty per-source group check and `allSatisfy` |

### Split, scheduling and effects

The 281-line coordinator is split between the main-actor coordinator (218 lines including helpers), the six input collectors and timer in `PendingProgressObserver`, and the actor `PendingProgressInputs` that combines and compares snapshots. The existing per-source policy owns the throttle. The observer retains the original unused catalog-provider parameter. The repository supplies the catalog. Only the resolvable IDs participate in catalog distinctness. The summary still includes held and offline items.

No initializer starts work. The caller supplies `TaskScope` to the three launch methods and can also cancel or await their task handles. The observer stores its reporter synchronously. An explicit flush captures progress before returning, then awaits the journal and checks held IDs. The observer waits for all six inputs, cancels superseded delays, checks a generation before publication, and serializes collection. During a push it keeps one pending change. The startup task joins the three hydration/catalog inputs and cancels their collectors after the first ready combination.

The main actor keeps eligibility and pre-record together before the first upload suspension. Regular flushes mark connectivity, update attempts and publish the summary, filter and log failures, call the reporter, then record the final policy result. Startup marks connectivity, records the policy result, calls the attempt recorder with all failures, then filters, logs and reports. The shared policy uses `Synchronization.Mutex` only for synchronous operations.

Clocks follow AppCore's injected `@Sendable () -> Int64` with CoreModel's `currentEpochMillis()` default. The debounce uses the ReaderWorkCoordinator pattern of an injected throwing millisecond sleeper, defaulting to `Task.sleep(for:)`. Tests control the epoch and scheduler separately. Logging uses AppCore's `OSLog.Logger`, subsystem `com.example.unifiedreader`, warning level, Kotlin tag as category, Kotlin text with the raw source name, and the error as the trailing diagnostic.

## 3. Tests

All 34 Kotlin tests were ported with their original display names, inputs and assertions. A name-by-name check against the Swift Testing output confirmed that all 34 ran and passed. No tests were skipped or deferred to line 43. The five Android test files use doubles, so there is no fixture writer or real server construction.

| Kotlin and Swift test file stem | Ported | Cases |
|---|---:|---|
| AppPendingProgressFlushCoordinatorTest | 20 | Catalog resolution, holding/releasing the end, reading mid-book, explicit flush, unknown/offline sources, queue summaries, probe results, push failures, backoff, dependent artifacts and downloaded items |
| AppPendingRemoteSyncTest | 4 | Gone uploads and saved titles, incomplete catalog, absent source, clean and local-only records |
| AppProgressSyncNoticeControllerTest | 4 | Queued offline, online rejection, multiple sources, non-retryable probe |
| AppProgressSyncStartupRetryCoordinatorTest | 2 | Shared policy during a blocked startup push and after an earlier automatic attempt |
| AppRemoteArtifactAutoFlushPolicyTest | 4 | Unchanged success, changed fingerprint, failed and external attempts at the window boundaries |

Swift Testing replaces JUnit and Robolectric. The harness shares `LibraryTestCatalog`, `LibraryTestDownloads`, `ReaderTestGate` and the single-element assertion from existing tests. The store, journal and pushers expose the same used operations as the Kotlin fakes. A gate replaces `CompletableDeferred`. `URLError(.timedOut)` exercises the retryable connection timeout, and `LocalizedError` carries rejection text. Captured main-actor callbacks and task joins replace `runCurrent`. The sleeper registers against virtual elapsed milliseconds, wakes at +1,500 and the scheduler advances to +1,600. The policy clock starts at 1,000 ms and advances independently, including 14,999/15,000 and 59,999/60,000. No wall-clock waits are needed.

**13 additional tests** in `AppPendingSyncAddedTest.swift`, each prefixed `added`, cover the following.

- Source-qualified keys and sorted fingerprints for the same remote ID, page/CFI and journal artifacts, including two sessions at one timestamp. Literal UTF-16 IDs remain distinct.
- Source throttle at the boundary, both hydration gates followed by reconnect, and a retained EPUB held with its journal session at exactly 0.995 until reader exit.
- Latest page and journal within a reset debounce window, progress sampled before explicit flush returns, and a page change during an in-flight push.
- HTTP cancellation in both push paths, scope cancellation during a blocked push, online versus queued notices and dismissal by ID.
- Startup recording before suppression of a downloaded timeout and a journal-only upload with the journal notice label.

## 4. Deviations and questions

No known behavioral differences for the specified inputs. The cancellation checks include the Swift URLSession error and task cancellation. The reader hold uses the existing `heldAtBookEnd` and `withoutHeld` helpers. A background flush keeps an open end local, an explicit exit bypasses the hold, and closing the reader also triggers observation.

**Questions for Android parity review**

- A successful identical fingerprint remains suppressed after 15 seconds. Only a changed fingerprint becomes eligible then. A failure permits the same fingerprint after 60 seconds. Neither deadline triggers a retry without a new observation. This is the tested Kotlin behavior.
- Startup checks both hydration signals and does not consult the open-reader set. The normal observer uses catalog hydration to decide which books are gone and does not wait for hydration to push resolvable items. These paths remain separate.
- A session's pending key uses item ID and end time. Two sessions ending at the same time can share an automatic key while their IDs keep both in the summary. A cancelled push leaves its pre-record in the policy, as Kotlin has no cleanup on that path.

## 5. Verification

The exact filtered commands and their final output follow. No full-suite or simulator run. No warnings in the changed targets. The cached ZIPFoundation manifest emitted its watchOS v4 deprecation warning. The cold build also showed unrelated warnings in DataGrimmoryTests.

```text
scripts/kit-test.sh --disable-automatic-resolution --filter AppCoreTests
✔ Test "progress changes do not rebuild catalog snapshots" passed after 0.350 seconds.
✔ Suite ObserveAppCatalogSnapshotsUseCaseTest passed after 0.353 seconds.
✔ Test run with 349 tests in 54 suites passed after 0.354 seconds.

scripts/kit-test.sh --disable-automatic-resolution --filter DataRepositoryTests
✔ Test "room remote catalog repository chunks large source catalog delta deletes" passed after 0.246 seconds.
✔ Suite RemoteCatalogRepositoriesTest passed after 0.247 seconds.
✔ Test run with 157 tests in 25 suites passed after 0.248 seconds.
```

I repeated the six slice suites three times against the final build.

```text
scripts/kit-test.sh --disable-automatic-resolution --filter 'AppCoreTests\.(AppPendingProgressFlushCoordinatorTest|AppPendingRemoteSyncTest|AppProgressSyncNoticeControllerTest|AppProgressSyncStartupRetryCoordinatorTest|AppRemoteArtifactAutoFlushPolicyTest|AppPendingSyncAddedTest)' --skip-build
✔ Test run with 47 tests in 6 suites passed after 0.031 seconds.
✔ Test run with 47 tests in 6 suites passed after 0.017 seconds.
✔ Test run with 47 tests in 6 suites passed after 0.016 seconds.
```

One earlier parallel AppCore run passed all 47 slice tests but failed the existing `RemoteItemScopeIdsTest.addedConcurrentReadersBuildEachLazySetOnce` computation counts at lines 46 and 49. That test holds a reference to a single process-wide cache entry while concurrent lookups can displace it. The exact command passed on rerun without edits to the cache or its tests. The cause was not isolated. `git diff --check` exited successfully with no output.

## 6. Suggested port plan update

Line 34 is implemented and ready for review. AppCore covers the pending summary, key selection, shared per-source throttling, debounced observation, explicit flush, startup retry and notices. The two DataRepository pending push paths propagate HTTP cancellation. All 34 Kotlin tests plus 13 additional tests passed. No dependency or design-system change. The reviewer owns the plan update and full-suite verification.

- **35** owns connectivity startup and lifecycle sequencing, including probes and network changes.
- **36** connects reader retention, active leases, background flush and the exit flag to reader actions.
- **37** keeps list integration in its own slice. No pending-upload logic is deferred there.
- **38** starts observation and startup retry on the owner scope, forwards attempts and failures, updates the summary and notice, handles dismissal and retries after probes. Supply the same policy, reader work coordinator and connectivity policy to the collaborating paths. Use owner-safe callback captures.
- **43** covers integration with the two concrete server targets. No named test from this slice remains outstanding.
