# Slice 36 · Reader actions and comic sources · Fix round 1

All six review items have regression coverage. The focused run failed before the production edits and passed afterwards. The three AppCore runs and both dependency filters passed.

## 1. Files changed

Paths below are relative to `YabaiKit/`. This list covers only this round's edits to the uncommitted slice.

- `Sources/AppCore/` — `AppReaderCompletion.swift`, `AppReaderOpening.swift`, `AppRemoteDownloadController.swift`, `ComicPageSourceCacheController.swift`, `DownloadedRemoteComicPageSource.swift`, `RemoteSourceLibraryLists.swift`.
- `Sources/DataRepository/` — `SourceProgressSync.swift` and `SyncItemProgressUseCase.swift` own the source-neutral pull contract.
- `Sources/FeatureReaderComics/ComicArchiveCodecs.swift` owns the shared solid extraction key. A change confined to the downloaded source could not invalidate a fresh codec reading the same cache root.
- `Tests/AppCoreTests/` — `AppReaderCoordinatorAddedTest.swift`, `AppRemoteDownloadControllerAddedTest.swift`, `CompositeComicPageSourceAddedTest.swift`, `DownloadedComicTestSupport.swift`, `DownloadedRemoteComicPageSourceTest.swift`.
- Created `ios/reviews/app-reader-actions-round-1.md`. Both prior reports, the plan, Android, package configuration, signing and the app shell are unchanged.

## 2. Kotlin coverage and fixes

1. **P2 · Standalone completion and Back.** `AppReaderCoordinator.kt` and the early return in `RemoteCatalogRepositories.kt` use the series rules from `DomainModels.kt`. With no list order, container or series key, a live scope now applies the current ID and nil next ID inline. Real list and series lookups still suspend and the coordinator still checks only for an existing completion after lookup. `standaloneBackClearsCompletionInTheSameTurn` uses the real in-memory GRDB catalog for local CBZ `comic-5` and EPUB `grimmory:book:1`. Before the fix both were missing completion at return and regained it after Back. Both now clear it permanently for that action.
2. **P2 · Immediate progress success.** `GrimmoryProgressSyncService.kt`, `SourceSessionContracts.kt`, `SourceProgressSyncRegistry.kt`, `SyncItemProgressUseCase.kt` and `AppReaderCoordinator.kt` establish the no-session success path. A source can signal that success synchronously through `completesSyncImmediately(item:)`. The default keeps the async pull. `immediatePullWithoutSessionOpensBeforeListsSelection` uses a registered no-session double and an uncached EPUB. Previously only the first refresh ran before Lists. Now the source becomes Online, the empty failure report and second refresh run, and Lists keeps the open EPUB. The downloaded branch retains its distinct refresh/report rules. `pendingPullStillChecksListsSelectionBeforeOpeningStream` also verifies the stale-selection guard for a suspended pull.
3. **P2 · Solid RAR invalidation.** `DownloadedRemoteComicPageSource.kt`, `DownloadedRemoteComicCacheInvalidationDispatcher.kt` and `ComicArchiveCodecs.kt` invalidate the solid cache before returning. The listener now rotates a per-root generation synchronously. Reads compute the extraction key under the shared codec lock. `endScopeAndReopenNeverReusesTaggedSolidEntry` warms a copy of `rar4-solid.rar`, verifies a tagged cache hit, invalidates, cancels and drains the application scope, and opens with a new codec. Before the fix it read the tag. Now it reads the archive bytes. `addedInvalidationClearsEntriesAndSolidExtractionButPreservesDownload` checks the entry cache and the active extraction path immediately, then checks physical deletion after draining the live scope. There is no polling for deletion.
4. **P3 · Restart joins the producer.** In `ComicPageSourceCacheController.kt` and `DownloadedRemoteComicPageSource.kt`, flatMapLatest waits for the old collection to finish. Both downloaded pages and diagnostics now run their producer directly in the composite's joined task. Standalone observation reuses those same producers. `slowRestartJoinsDownloadedLookupBeforeRemoteValue` blocks the archive lookup after page 0, removes the file and invalidates. The remote value used to precede the end of the lookup. The observed order is now 0, lookup ended, remote.
5. **P3 · Empty batch.** `AppRemoteDownloadController.kt` and `RemoteDownloadQueueController.kt` return NothingSelected without suspension. The empty branch uses an immediate main-actor task, preserving the returned handle and checking the caller's scope. `emptyBatchReportsNothingSelectedBeforeReturn` previously saw no result at return. It now sees the exact error message and outcome once, with no row or source probe.
6. **Rule · Cache default.** `ComicPageSourceCacheController.kt` supplies a Unit default. The Swift no-op is a synchronous nonthrowing overload. The async throwing protocol requirement remains the dispatch point used by the default trim on ClearAll. `defaultWitnessHasNoEmptySameSignatureExtension` failed on the original async throwing empty extension. `defaultWitnessClearsOnceThroughProtocolOnClearAll` checks a plain controller and an override through the protocol, including a lighter trim. The override already dispatched correctly before the fix.

The remaining slice files (`AppReaderCompletionOrder.kt`, `AppReaderNextItemResolver.kt`, `ReadableAccessResolver.kt`, `RemoteReaderContentPreparer.kt` and `SourceComicPages.kt`) needed no changes. No slice file was omitted for a missing dependency.

## 3. Tests

The five original Kotlin suites still account for 30 cases. There are 26 runnable ports, three disabled Android content-URI copy-cache cases (RAR invalidation, ZIP clear and ZIP retention), and one real offline read-cache integration case deferred to line 43. This round adds six Swift tests including the suspended-pull control and strengthens two existing tests for immediate invalidation and protocol dispatch. The test fixture adds a hook to hold a synchronous file lookup.

## 4. Deviations and questions

- Invalidation changes eligibility immediately for all codec instances sharing the root in this process. Physical removal still runs under the archive lock on the application scope and can be cancelled. The test covers a new codec after scope shutdown within the same process. It does not launch a new process.
- Concrete progress services are outside this slice. Their no-session paths must supply the synchronous success signal when ported. No real server or credentials were used.
- No new iOS-only API. No Android execution, simulator, full suite or device verification. No new Kotlin behavior questions.

## 5. Commands and result lines

Ran from `ios/`. The initial test build exposed a missing file property in the edited fixture. I restored it before measuring the pre-fix behavior.

`scripts/kit-test.sh --disable-automatic-resolution --filter 'standaloneBack|immediatePull|endScopeAndReopen|addedInvalidationClearsEntries|slowRestart|emptyBatch|defaultWitness'`

Seven checks failed before the fixes. Only override dispatch passed. The immediate file assertion was then expressed against the codec's active path to cover generation-based invalidation, with the original physical cleanup assertion retained after scope drain.

```text
✘ Test run with 8 tests in 4 suites failed after 0.238 seconds with 14 issues.
✔ Test run with 8 tests in 4 suites passed after 0.124 seconds.
```

`scripts/kit-test.sh --disable-automatic-resolution --filter AppCoreTests` ran three times. All exited 0 with three existing skips each.

```text
✔ Test noPushCheckpointDetectsDuplicateWithSeparateStartupPolicy() passed after 2.173 seconds.
✔ Suite AppProgressSyncStartupRetryCoordinatorTest passed after 2.181 seconds.
✔ Test run with 463 tests in 70 suites passed after 2.183 seconds.

✔ Test noPushCheckpointDetectsDuplicateWithSeparateStartupPolicy() passed after 1.901 seconds.
✔ Suite AppProgressSyncStartupRetryCoordinatorTest passed after 1.905 seconds.
✔ Test run with 463 tests in 70 suites passed after 1.908 seconds.

✔ Test "progress changes do not rebuild catalog snapshots" passed after 0.596 seconds.
✔ Suite ObserveAppCatalogSnapshotsUseCaseTest passed after 0.617 seconds.
✔ Test run with 463 tests in 70 suites passed after 0.619 seconds.
```

`scripts/kit-test.sh --disable-automatic-resolution --filter DataRepositoryTests` exited 0.

```text
✔ Test "room remote catalog repository chunks large source catalog delta deletes" passed after 0.362 seconds.
✔ Suite RemoteCatalogRepositoriesTest passed after 0.373 seconds.
✔ Test run with 157 tests in 25 suites passed after 0.374 seconds.
```

`scripts/kit-test.sh --disable-automatic-resolution --filter FeatureReaderComicsTests` exited 0 with nine existing skips.

```text
✔ Test "fix round 1: a genuinely empty ZIP name is valid UTF-8" passed after 0.002 seconds.
✔ Suite FixRound1ArchiveTests passed after 0.381 seconds.
✔ Test run with 289 tests in 41 suites passed after 0.381 seconds.
```

`git status --short` and `git diff HEAD` established the uncommitted baseline. `git diff --check` exited 0 without output. The pinned ZIPFoundation manifest emitted its existing watchOS v4 warning.

## 6. Suggested IOS_PORT_PLAN.md update

Record the line 36 fix round as implemented and ready for review. Name `ComicPageSourceCacheController.kt` as the composition owner. Record synchronous standalone completion, no-session success and empty selection, the joined downloaded producers and immediate solid-key invalidation. Carry the no-session success signal into the concrete source services. Retain the three Android copy-cache exclusions and the real offline EPUB integration test on line 43.
