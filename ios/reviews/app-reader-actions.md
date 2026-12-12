# Slice 36 review — reader actions and comic sources

**Keep line 36 open for fixes.** The most visible difference is a completion state published after the reader has closed. The filtered suite passes.

## Findings

I ran Swift scratch tests for each finding. Kotlin results below follow the current source, including the main-immediate `viewModelScope` used by `AppViewModel.kt:421–450`. I did not run Android. Swift paths below are relative to `YabaiKit/Sources/AppCore` unless another target is named.

### P2 · Back can leave a closed book in completion state

**Ran `standaloneBack`.** Open a local CBZ import (`comic-5`) or standalone Grimmory EPUB (`grimmory:book:1`) outside a list. Request completion, then press Back on the same main-actor turn. I used the real `DatabaseRemoteCatalogRepository` with in-memory GRDB.

- **Kotlin** — `AppReaderCoordinator.kt:367–390,399–407,305–311`, `RemoteCatalogRepositories.kt:417–425,554`, `DomainModels.kt:144–151`. Neither item has a series key. The lookup returns an empty list before the I/O dispatch. Completion has the current ID and no next ID before return. Back clears it.
- **Swift** — `AppReaderCoordinator.swift:93–116,137–148`, `AppReaderCompletion.swift:19–33`, `DataRepository/RemoteCatalogRepositories.swift:286–291`. The lookup has the same early return, but the coordinator schedules even this path. Both items had nil completion at return. After Back and joining the job, each had its old ID in completion with `activeReader == nil`. A stale completion also trips the guard at line 139.

Preserve synchronous completion when there is no list and no series lookup to perform. Keep the existing asynchronous behavior for actual SQL lookups. Kotlin itself only rechecks whether another completion exists after those lookups.

### P2 · A progress pull that returns immediately delays the entire open

**Ran `immediatePull` with a no-op sync matching the no-session branch.** Select an uncached Grimmory EPUB at Unknown reachability with its sync service registered and no active session. Select Lists immediately afterwards.

- **Kotlin** — `GrimmoryProgressSyncService.kt:20–25`, `SourceSessionContracts.kt:32–36`, `SourceProgressSyncRegistry.kt:24–29`, `AppReaderCoordinator.kt:158–175,253–259,488–503,35–46`. The session read is synchronous. No session returns success without suspending. The coordinator marks the source online, reports an empty failure list, refreshes again and opens the EPUB before returning. Lists retains the open item.
- **Swift** — `AppReaderOpening.swift:90–109,189–196`, `AppReaderCoordinator.swift:36–45`. At return I saw only the initial refresh, Unknown reachability and no call to the pull yet. Lists invalidated the request. After joining, reachability was Online, with no report, second refresh or active reader. The delayed selection check changed the final route state.

Expose the immediate result through the source-neutral sync boundary so the coordinator can finish this path inline. The ordinary network case still needs the stale-selection guard.

### P2 · RAR invalidation can return without clearing the solid extraction

**Ran `rarReturn`, `solidReopen`, `concurrentReopens` and `endScopeAndReopen`.** Warm a solid RAR extraction, invalidate the downloaded item and reopen the same archive. To distinguish an extraction hit from a fresh decode, I tagged the cached entry in a temporary copy of the kit's `rar4-solid.rar` fixture, leaving the archive and its signature unchanged.

- **Kotlin** — `DownloadedRemoteComicPageSource.kt:280–289`, `ComicArchiveCodecs.kt:206–212,295–301`, `source/core/DownloadedRemoteComicCacheInvalidationDispatcher.kt:30–35`. The registered listener deletes the solid cache under its lock before returning to the invalidator. This applies independently of the Android URI copy cache.
- **Swift** — `DownloadedRemoteComicPageSource.swift:27–34`, `FeatureReaderComics/ComicArchiveCodecs.swift:82–112`, `DataRepository/AsyncMutex.swift:15–43`. Entry and bitmap invalidation are inline. The solid directory deletion is a separately cancellable application-scope task. I saw the completion marker at return and its later removal. Cancelling that scope immediately after invalidation and draining it left **8 of 8** fresh codec instances reading the tagged bytes. With a live scope, **0 of 40** sequential and **0 of 128** concurrent immediate reopens read the tag.

The lock serializes access once acquired. It gives the queued deletion no precedence over a reopen. I reproduced lost cleanup on shutdown, not a wrong page during normal live-scope use. A changed file size or modification time also changes the cache key. Make the old extraction ineligible synchronously or provide an ordered cleanup barrier before reuse. The added test at `DownloadedRemoteComicPageSourceTest.swift:137–147` waits for eventual deletion, so it misses this difference.

### P3 · Restart joins the iterator while its archive producer is still running

**Ran `slowRestart`.** For a downloaded Kavita CBZ, hold the file lookup after the initial numeric page, remove availability and invalidate. Release the lookup after observing the replacement source.

- **Kotlin** — `ComicPageSourceCacheController.kt:48–54,83–91` and `DownloadedRemoteComicPageSource.kt:126–144`. `flatMapLatest` cancels and joins the previous collection, including its structured `flowOn` producer, before starting the replacement.
- **Swift** — `ComicPageSourceCacheController.swift:78–100` and `DownloadedRemoteComicPageSource.swift:43–63,125–141`. The task awaited at line 85 iterates a stream. Its termination callback cancels a separate producer without joining it. I received `["0", "remote"]` while the old file lookup was still blocked. It saw cancellation on release. No stale page or cache overwrite was observed.

The difference is overlapping work. Join the producer as part of replacing a downloaded observation. The same helper drives diagnostics, which I checked by inspection for this timing issue.

### P3 · An empty download batch reports one turn late

**Ran `emptyBatch`.** Pass an empty selection to the batch action with a live scope.

- **Kotlin** — `AppRemoteDownloadController.kt:59–74` and `feature/downloads/RemoteDownloadQueueController.kt:54–66`. No member lookup runs and the queue returns `NothingSelected` without suspension. The callback has run when the method returns.
- **Swift** — `AppRemoteDownloadController.swift:47–66` and `FeatureDownloads/RemoteDownloadQueueController.swift:57–65`. The result array was empty at return and contained one `NothingSelected` after joining. Neither path probes a source. Preserve the immediate result for an empty selection.

### Rule check · Empty protocol default

**Read the rule and ran `defaultWitness`.** `RemoteSourceLibraryLists.swift:6–16` implements `clearReaderMemoryCaches()` with the same-signature empty extension body prohibited by `AGENTS.md:132–133`. The requested Kotlin default is itself a no-op (`ComicPageSourceCacheController.kt:27–35`). Runtime behavior matched for a plain conformer and an overriding conformer through the protocol. ClearAll invoked the override once. Resolve the rule conflict explicitly when keeping the Kotlin default. I found no dispatch failure.

## Test audit

**30 Kotlin cases accounted for.** 26 faithful runnable ports, 0 weakened runnable ports, 3 justified disabled cases, 1 justified deferral and 0 unexplained omissions. Adaptations below are included in the faithful count.

| Kotlin suite | Faithful / total | Assertion check |
|---|---:|---|
| AppReaderCompletionOrderTest | 4 / 4 | Exact order, outside-list and absent-list results, and imported candidate IDs once |
| AppReaderNextItemResolverTest | 3 / 3 | Live finished snapshot skips issue 2, ordered scope picks issue 3, end of scope returns nil |
| ReadableAccessResolverTest | 8 / 9 | Profile, storage, checking, offline and unsupported decisions keep the expected case and source payload. File URLs and test stores replace Android URIs |
| RemoteReaderContentPreparerTest | 3 / 3 | Ready, failure type, call counts and reachability survive the async and URL adaptation |
| DownloadedRemoteComicPageSourceTest | 8 / 11 | Temporary ZIP and real stored RAR, image success via non-nil image, numeric fallback and entry order, cache recovery, missing and empty diagnostics, preview success and nonempty persistent file |

The three disabled cases at `DownloadedRemoteComicPageSourceTest.kt:276–348` and `.swift:103–135` check copied RAR deletion and copied ZIP deletion or retention. The 2026-12-10 archive engine decision excludes the content-URI copy cache for app-owned files. The existence assertions remain in the disabled bodies. The decision does not exempt solid extraction cleanup.

Line 43 is appropriate for `ReadableAccessResolverTest.offline cached readable file opens locally where supported` (`.kt:77–94,159–175`). It creates the actual Grimmory read cache, file, credentials and a factory that fails on a remote read. The new keyed fake checks routing only. Keep the real offline EPUB and no-remote-read check on line 43.

**All 27 added tests assert behavior.** I counted 13 coordinator tests, 6 composite tests, 5 download tests and one each for literal IDs, keyed read caches and archive invalidation. The coordinator tests exercise the injected 2,000 ms timeout, blocked access, preparation, cancellation, stale selection, hold override on close and list fallback. The composite tests check routing, restart, source identity, actual bitmap retention and diagnostics. The queue tests check rows, scheduling, probes, cancel/retry, Undo, dismissal and full-library availability. The cancelled-scope test starts cancelled. My additional in-flight checks cancelled during a member lookup and a progress pull, with no queue entry, probe, failure report or reader open.

## Scope and verification

Reviewed all nine specified Kotlin files, including `SourceComicPages.kt`, and the five test files. The findings above cover the coordinator, controller and both comic sources. I also compared `AppReaderCompletionOrder.kt`, `AppReaderNextItemResolver.kt`, `ReadableAccessResolver.kt` and `RemoteReaderContentPreparer.kt` against their Swift counterparts. The scratch series test verified that opening is signalled before state publication, a finished second issue is skipped, the third starts from the beginning and Back clears the state before the catalog callback and refresh. Offline downloaded EPUB and explicit skip-sync opens were immediate.

No new package edges, other target edits, concrete server names in AppCore or Stump-specific Swift. The keyed class-bound contribution preserves identity. No synchronous Mutex spans an await in the changed files. The source split follows the current Kotlin ownership after the refactor.

Only `reviews/app-reader-actions.md` remains from this review. I removed `YabaiKit/Tests/AppCoreTests/Slice36Review.swift` before the requested run. The scratch checks asserted the observed Swift outcomes, including the divergences.

`git status --short`, `git diff HEAD` and inspection of untracked files established scope. `git diff --check` was clean. The only build warning was the pinned ZIPFoundation manifest's watchOS v4 deprecation.

`scripts/kit-test.sh --disable-automatic-resolution --filter Slice36Review`

```text
✔ Suite Slice36Review passed after 1.459 seconds.
✔ Test run with 12 tests in 1 suite passed after 1.459 seconds.
```

`scripts/kit-test.sh --disable-automatic-resolution --filter AppCoreTests` exited 0 with 453 passes and three skips.

```text
✔ Suite AppProgressSyncStartupRetryCoordinatorTest passed after 0.304 seconds.
✔ Test "progress changes do not rebuild catalog snapshots" passed after 0.352 seconds.
✔ Suite ObserveAppCatalogSnapshotsUseCaseTest passed after 0.353 seconds.
✔ Test run with 456 tests in 70 suites passed after 0.354 seconds.
```

**Plan recommendation.** Keep line 36 in review pending the ordering and invalidation fixes. Locate composition in `ComicPageSourceCacheController.kt` and retain the three copy-cache exclusions and line 43 integration case. I left the plan unchanged.

## What I did not check

No full suite, simulator, Android execution, real server, app-shell routing or persisted route integration. No iOS-only API was needed. I compared coordinator state and callbacks. The no-session probe used a source-neutral double. The solid RAR test measured codec bytes, not a displayed image. I did not exhaustively explore scheduling interleavings. `RemoteItemLocalAvailability.kt` and `AppViewModelTest.kt` are outside the slice.
