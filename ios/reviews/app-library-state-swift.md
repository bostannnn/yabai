# Slice 33 · Library state, paging and item actions

All 24 current Android files are covered. All 58 named Kotlin tests and 20 added tests passed in the offline AppCore filter. No tests were deferred to line 43.

## 1. Files changed

- `YabaiKit/Sources/AppCore/` has 28 new Swift files. The declaration table below identifies the 24 matching files and the four extra files for the two splits.
- In the same directory, `AppUiState.swift` now carries internal catalog list identities excluded from equality and hashing. `AssociateNotNull.swift` accepts a throwing transform and rethrows, so Kotlin's invalid percentage failure propagates through the existing literal-keyed helper.
- `YabaiKit/Tests/AppCoreTests/` has the 11 matching test files below, `LibraryStateTestSupport.swift`, `LibraryItemActionsAddedTest.swift`, `AppLibraryControllersAddedTest.swift`, `AppLibraryCoordinationAddedTest.swift` and `AppLibraryEdgeCasesAddedTest.swift`.
- `reviews/app-library-state-swift.md` is this report.

No new dependency edges, no change to `Package.swift`, no existing member made public, no iOS-only APIs. The tests use `@testable import DataRepository` for the internal readiness-flow constructor. No change to a feature, data target, app shell, Android, Gradle, design files, signing or the plan.

## 2. Kotlin coverage

The first column is a file in `app/src/main/java/com/example/unifiedreader/`, without the `.kt` extension. Each maps to the same basename under `YabaiKit/Sources/AppCore/` with the `.swift` extension. Same-named methods below remain on their matching Swift type unless another destination is specified. Constructor injection becomes explicit initialization. State fields and result properties follow their owning types.

| Kotlin file | Kotlin declarations and Swift destinations |
|---|---|
| AppCatalogStateCoordinator | `AppCatalogStateCoordinator`, `catalogItems`, `updateLibraryState`, `observeCatalog`, `refreshDownloadedRemoteItemIdsAsync` stay on the coordinator. Nullable route overrides use overloads so explicit nil clears either selection. Observation's reducer moves to **AppCatalogSnapshotMerge.swift** (`init`, `apply`). Request counter, job, scan, `settleFailedRemoteItemLocalStateRefresh`, `RemoteItemLocalStateRefreshAnchor` and `remoteItemLocalStateRefreshAnchor` move to **AppCatalogAvailabilityRefresh.swift** (`start` and the anchor initializer). Private `buildProgressSummaries` uses the assembler's `summaries`. |
| AppColdStartLibraryViewCoordinator | `AppColdStartLibraryViewCoordinator.restore`, `startCapture`, `AppUiState.captureRequest`, `CaptureRequest.FromVisibleItems` and `FromPagedRoots` become the coordinator, property and enum cases `visible` and `paged`. `OrderCapture` handles distinct requests, the 750 ms `CAPTURE_DEBOUNCE_MILLIS` and replacement of a prior lookup. |
| AppLibraryActionsCoordinator | `AppLibraryActionsCoordinator` forwards `importDocument`, `deleteImportedItem`, `deleteRemoteLocalFile`, `coverImageUrlFor`, `prepareCoverSource`, `coverPrefetchKeyFor`, `coverResetGeneration`, `ensureCoverCached`, `onLibraryViewportScrollingChanged`. The existing cover controller owns cover behavior. None of these 24 files calls the preload-target builder directly. |
| AppLibraryAutoRefreshCoordinator | `AppLibraryAutoRefreshCoordinator`, clock and sync-time constructors, `refreshIfDue`, per-source attempts and `LIBRARY_AUTO_REFRESH_AFTER_MILLIS` (15 minutes). |
| AppLibraryBrowseController | `AppLibraryBrowseController`, `restoreState`, `onLibraryFiltersChanged`, `onLibrarySearchQueryChanged`, `clearLibraryFilters`, `onLibrarySortModeChanged`, `onLibraryFilterPanelsChanged`, `onLibraryGridCellSizeChanged`, `onLibraryFadeReadItemsChanged`, `onLibraryCoverAsPrintedChanged`, `updateLibraryBrowseState`. One `SerialWriter` preserves order, including filters before panels. |
| AppLibraryBrowseStateBridge | `AppUiState.toLibraryBrowseState`, `withLibraryBrowseState`. |
| AppLibraryDerivedStateBinding | `AppUiState.toLibraryDerivedStateInput`, `journalRatingByItemId`, `withLibraryDerivedState`, `withQuickLibraryDerivedState`. Uses the existing feature input, ordered scope and derived output. |
| AppLibraryPendingRecompute | `AppLibraryPendingRecompute.covers`, `cancel`, `schedule`, `AppLibraryComputedState`. Typed optional keys identify required portions. `finish` checks cancellation and generation, logs timing, clears pending state, then calls the commit. |
| AppLibraryProgressRefreshCoordinator | `AppLibraryProgressRefreshCoordinator.refresh` and `finish`, `hasSameIdsAs` becomes `sameIDs`. The second list check runs after the off-actor ID comparison. |
| AppLibraryReadStatusController | `AppLibraryReadStatusController.setReadStatus` calls the repository use case in item order and reports a positive count once. |
| AppLibraryRefreshState | `AppUiState.remoteConnection`, `libraryRefreshTopBarState` use the keyed connection bridge. |
| AppLibraryRetainedPresentations | `AppLibraryRetainedPresentations.retain`, `presentationFor`, `loadingRootShelvesFor`, both `removeEldestEntry` policies and `RETAINED_VIEWS_LIMIT` become two four-entry `RetainedViews` caches. `LibraryPresentation` contains the existing derived value and shelves. `RetainedLibraryPresentation` holds a weak identity. `libraryPresentation`, `withLibraryPresentation`, `isLibraryPresentationActive`, `opensLibraryViewFrom`, `hasOnlyCurrentItems` stay here. `allItemIds` uses the feature's `allItems()` including both next-in-series books. `LibraryPresentationViewKey` and `libraryPresentationViewKey` are in AppLibrarySignatures. |
| AppLibraryShelvesInputResolver | `LibraryShelvesInputResolver.resolve`, `AppLibraryShelvesInputResolver.resolve` use bounded repository items and reader snapshots. Nil means the ordinary in-memory input. |
| AppLibraryShelvesStateBinding | `AppUiState.toLibraryShelvesInput`, `withLibraryShelvesState`. |
| AppLibraryStateAssembler | `RemoteItemLocalState`, `AppLibraryStateAssembler.buildProgressSummaries`, `loadRemoteItemLocalState`, `computeRemoteItemLocalState`, `loadCachedRemoteItemLocalState`, `buildInitialSnapshot`, `buildSnapshot`, `assembleSnapshot`. `downloadedSeriesContainerIds` is the supported-item loop in the non-persisting compute. |
| AppLibraryStateRecomputeCoordinator | `AppLibraryStateRecomputeCoordinator.initialize`, `seedColdStartShelves`, `updateState` drive scheduling. `scheduleLibraryRecompute` becomes local `schedule` plus pending work and commit. `mergeAppliedLibraryState`, `presentShelvesState`, `retainedShelvesStateFor`, `retainedAppliedShelvesStateFor` and result application move to **AppLibraryPresentationCommit.swift** (`merge`, `present`, combined fallback, `apply`, `publish`). `preserveCurrentLibraryPresentation` uses the presentation bridge directly. **AppLibrarySignatures.swift** owns `AppLibraryDerivedStateSignature`, `AppLibraryShelvesStateSignature`, their two AppUiState projections, `shouldShowLibraryShelvesLoading`, the view key and the `IdentityBox` equivalent (`CatalogListIdentity`, reference equality and hashing, `sharesCatalogStorage`). |
| AppPagedWindowBadgeResolver | `AppPagedWindowBadgeResolver.resolve` includes `resolveWindowBadges`, `perfStartNanos`, `logPagedWindowBadgePerf`, `ms` and the enabled `PAGED_WINDOW_BADGE_PERF_ENABLED` path. Uses ContinuousClock and LibraryPerf debug logging. Reuses `deriveSeriesGrouping` and `computeLibraryWindowBadges`. The bounded scan never stores its result. |
| AppProgressSummaries | `buildProgressSummaries`, `buildItemProgressSummary`, `buildPercentProgressSummary`, `buildSavedLocationProgressSummary`. `withChapter` is the final chapter projection. Kotlin's test-only `AppViewModelTestAccess.buildItemProgressSummary` is accessible directly with `@testable import AppCore`, so the wrapper has no separate Swift type. |
| ColdStartLibraryOrderStore | `ColdStartLibraryOrderStore`, `SharedPreferencesColdStartLibraryOrderStore.save` and `restore`. `COLD_START_LIBRARY_ORDER_PREFERENCES_NAME` is `cold_start_library_order`, keys are source raw names, `ID_SEPARATOR` is LF, `COLD_START_LIBRARY_ORDER_LIMIT` is 240. |
| LibraryGridPagingCache | `LibraryGridPagingCache.pagingData`, `ViewKey`, `CachedView` retain one window. `PagingLifetime` binds a view scope to its parent and `GridSource` adapts pages and invalidations. |
| LibraryPagingFeature | `LibraryPagingFeature.isPageable` includes `isPageableFilter` in the last-read/date-added branch. Title, author and series require empty filters. Issue count and pages always use memory. Search and an active series exclude paging. |
| ObserveAppCatalogSnapshotsUseCase | `ObserveAppCatalogSnapshotsUseCase.observe(scope:)`, `initialSnapshot`. `RemoteCatalogObservation` and `LocalCatalogObservation` become typed `CatalogEvent` cases and the latest values on a per-iterator `CatalogInputs` actor. The six input streams exclude progress and sessions, sampled only when assembling. |
| RemoteItemLocalStateCache | `RemoteItemLocalStateCache`, `EmptyRemoteItemLocalStateCache`, `InMemoryRemoteItemLocalStateCache`, `SharedPreferencesRemoteItemLocalStateCache` implement `load` and `store`. `RemoteItemLocalStateCacheEntry`, `RemoteItemLocalStateCacheScope`, `remoteItemLocalStateCacheScopes`, `scopedTo`, `mergeOrNull`, `preferenceKey`, `key` stay here. `matchesSourceLibraryScope` becomes `matching`. `toJson`, `toRemoteItemLocalStateCacheEntry`, `singleSourceLibraryScopeId`, `toJsonArray`, `toStringSet` map to `encoded` and `decode` with literal sorting and sets. The three cache constants map to suite `remote_item_local_state_cache`, prefix `scope:` plus SHA-256, version 2 with single-scope v1 reads. |
| LibraryItemActions | `ImportDocumentUseCase` and `ImportDocumentResult`, `DeleteImportedItemUseCase` and `DeleteImportedItemResult.removed`, `DeleteRemoteLocalFileUseCase` and `DeleteRemoteLocalFileResult`. Each `invoke` becomes `callAsFunction`. File URLs go to DataLocal. Series deletion uses `resolveRemoteDownloadActionItems`, then one whole-catalog refresh. |

### Effect order and paging

The catalog coordinator updates the repository lists, prepares scopes, removes missing covers, applies the snapshot, then starts the availability refresh. The refresh captures its anchor inside the pending-state reducer, cancels the previous scan and commits only for the current request and matching anchor. Failure settles the pending flag while preserving known IDs.

The recompute coordinator reduces against the latest input. An inactive library keeps the on-screen presentation. A reopened view publishes a retained presentation synchronously before scheduling. A first off-main root recompute that needs shelves waits for both halves. Quick computations can keep the previous download actions. Scheduled work computes derived state before shelves, checks the request generation on the main actor and merges each still-matching result before publishing. Both coordinators are under 250 lines. The caller supplies task lifetimes. No observer starts at construction.

The cache maps Paging 3's `cachedIn` to an existing line 54 window keyed by source, sort and filters. The line 23 repository supplies all six configuration values and a fresh source factory. The screen still drives `observe()`, demand, refresh, eviction and jumps. A changed key cancels the old scope. An unfiltered pageable grid skips the memory sort. A filtered pageable grid retains the in-memory filtered items for other consumers. The saved order comes from SQL for pageable roots and visible items otherwise.

### Android changes since the survey

Step 2 routes refresh state through connections keyed by source. Steps 4a and 4b supply the fast-sync capability, paging, off-main and shelf policies and the keyed series selection. The two signatures and retained view key use literal series maps. Route updates inherit theme, top level and series keys. Series selection, availability and badges use the existing grouping and retention helpers. The ordered browse-key guard stays inside FeatureLibrary. Step 4c supplies keyed cover access and derives remote hydration from all non-local cases. Step 4e leaves unknown stored source rows to their existing lower-layer guards. Removing Stump leaves Kavita and Grimmory plus Local. There is no third-server branch, partial catalog or new source-specific code in AppCore. The queue's item-action note covers all three use cases from line 27.

## 3. Tests

All 58 original display names match the 11 Kotlin suites in order. All 58 are ported, zero skipped and zero deferred. These are Android tests with no Kotlin fixtures. Swift Testing uses main-actor assertions before suspension, caller-scope drains and controlled gates in place of virtual dispatcher advances. The reader harness uses the existing in-memory persistence setup.

| Matching test file | Ported | Mechanism |
|---|---:|---|
| AppCatalogStateCoordinatorTest | 12 | Per-test substitution below. |
| AppLibraryStateRecomputeCoordinatorTest | 19 | Compare live array buffers for list identity and values for Swift shelf and availability structs. The eager dispatcher case uses an immediately runnable worker and waits for its first main-actor delivery, then checks the single coherent publication. Swift's scope cannot execute an off-actor worker inline. |
| ObserveAppCatalogSnapshotsUseCaseTest | 5 | Isolated UserDefaults suite, in-memory cache, flow iterators. A theme emission after progress acts as a barrier and must be the next snapshot. |
| AppLibraryAutoRefreshCoordinatorTest | 6 | Injected clock and per-source sync times. |
| AppPagedWindowBadgeResolverTest | 3 | Bounded lookup and download doubles, real grouping and rollups, recording cache and failing empty-window lookup. |
| ColdStartLibraryOrderStoreTest | 3 | Fresh UserDefaults suite per case. |
| LibraryPagingFeatureTest | 3 | Same sort, content and runtime filters. |
| AppLibraryRefreshStateTest | 2 | Swift connection action cases and keyed state. |
| AppProgressSummariesTest | 2 | Reader chapter preference codec and literal maps. |
| LibraryGridPagingCacheTest | 2 | Recording pager backed by in-memory GRDB. Window identity replaces flow identity. Count live observations, including termination after replacement and parent cancellation. |
| AppLibraryProgressRefreshCoordinatorTest | 1 | Change items before yielding the main actor and drain the scope. |

In the following table, both cover doubles means line 31's `TestCoverSource` for each of Kavita and Grimmory and `TestCoverAccess` for each, passed through `coverController` to the real controller. The inputs have no cover URL or cached file. Cache reads, fetches and URL resolution therefore yield nil. The observation only removes missing items. No credential lookup or real server implementation is needed.

| Catalog test | Cover substitution and execution |
|---|---|
| local filter is pending only while remote local availability is unknown | State only. No covers constructed. |
| catalog snapshot preserves known series container local availability | Both cover doubles. Plain reducer, paused scan. |
| catalog scope change without local state marks local filter availability pending | Both cover doubles. Recompute, paused replacement catalog. |
| catalog snapshot preserves known local filter results until availability refresh completes | Both cover doubles. Recompute, paused scan, then rescan. |
| known empty local filter renders while availability refresh discovers downloads | Both cover doubles. Recompute, paused discovery. |
| catalog snapshot starts same scope availability refresh atomically | Both cover doubles. Recompute, paused same-scope scan. |
| series container scope change marks local availability pending | Both cover doubles. Recompute, changed series key. |
| availability refresh derives series container local availability | Both cover doubles. Recompute and scan. |
| availability refresh lands while a library recompute holds the screen back | Both cover doubles. Separate displayed and pending values. |
| availability refresh failure settles pending state with preserved known ids | Both cover doubles. Recompute and failed scan. |
| availability refresh failure keeps unknown availability pending | Both cover doubles. Plain reducer and failed scan. |
| stale availability refresh does not overwrite newer local state | Both cover doubles. Recompute, release stale scan after a local change. |

### 20 additional tests

- `LibraryItemActionsAddedTest` (5) covers the picked file URL, Removed with reader cleanup, NotFound, NotImportedItem and ordered series deletion with a whole-catalog cache refresh.
- `ColdStartLibraryOrderStoreTest` (1) round-trips literal IDs, separators, whitespace, duplicates and the source key through separate store instances.
- `AppLibraryControllersAddedTest` (2) checks immediate browse changes, transient filters, ordered writes and read/unread callbacks including the unsupported container case.
- `AppLibraryCoordinationAddedTest` (5) releases a stale non-cooperative worker after its replacement, reopens retained views across two servers and an import, merges partial cache state before a full scan, resolves bounded shelf progress and captures SQL and visible orders before restoring and seeding.
- `AppLibraryEdgeCasesAddedTest` (7) checks same IDs with new metadata, fresh snapshot identity, observation failure and first-value cleanup, percentage rounding and page fallback, v1 and malformed cache data, and access-order eviction with literal search keys.

## 4. Deviations and questions

- Swift values have no Java list identity. State copies retain internal identity tokens, buffer replacement changes them, and a catalog concatenation explicitly refreshes item identity even when Swift shares storage. Independent AppUiState construction gives new identities. Feature-level caches still compare contents. The retained cache holds a weak token to avoid retaining an entire old catalog for comparison.
- A single actor combines latest values from the six streams. Concurrent emissions may be grouped differently from nested Kotlin `combine`. Cancellation and first-failure termination are tested. Android dispatcher timing, log formatting and device presentation were not measured. The cold-start test flushes a finite stream and does not measure the 750 ms wall-clock delay.
- Kotlin's percentage rounding throws on NaN. Swift throws `LibraryProgressError.invalidPercentage`. Line 38 will need to handle throwing computations at its nonthrowing state-updater boundary.
- The current Kotlin paging implementation permits unfiltered rail sorts despite the earlier comment. The code follows the executable branch. The signatures also omit cold-start order and hydration, as in Kotlin. No design-system change is needed.

## 5. Verification

Read-only inspection used `git status --short`, `rg`, `sed`, `cat` and `wc` on the requested sources, tests, plans and kit contracts. `xcrun swift-format format --in-place --parallel` formatted the new Swift files. A read-only Python comparison of Kotlin function names with Swift Testing display names matched all 58. `git diff --check` produced no output. The new production files had no matches for concrete server names, force-try, preconditions, fatal errors, unchecked sendability or detached tasks.

Only AppCore and its test target changed. The final run of `scripts/kit-test.sh --disable-automatic-resolution --filter AppCoreTests` passed. No warnings in either changed target. The cached ZIPFoundation manifest emitted its existing watchOS 4 deprecation warning. The full suite and simulator were excluded as requested.

```text
✔ Suite AppCoverPreloadControllerTest passed after 0.146 seconds.
✔ Test finding4RotatedCropIntersectsMediaAndTruncatesShortEdge() passed after 0.169 seconds.
✔ Suite DownloadedPdfCoverRendererTest passed after 0.170 seconds.
✔ Test run with 298 tests in 48 suites passed after 0.170 seconds.
```

## 6. Suggested IOS_PORT_PLAN.md update

Mark line 33 implemented and ready for review, covering §24 plus all of LibraryItemActions. Record 58 ported, 20 added, no deferred tests, 298 AppCore tests passing offline. Record the two splits, identity tokens, scoped single-window cache and existing dependencies. The reviewer owns full-suite verification and the plan edit.

| Line | Remaining integration |
|---|---|
| 34 | Pending progress and journal upload coordination, including refresh triggers. |
| 35 | Startup and source lifecycle sequencing, hydration, seeding and download recovery. |
| 36 | Reader open, close and completion, page sources, access choice and download action orchestration. |
| 37 | Lists, mirroring, CBL import and keep-downloaded integration, including temporary browse state. |
| 38 | State owner and wiring of reducers, publication, catalog observation, refresh, cold-start capture, paging and item actions. |
| 43 | Cross-server state-owner integration tests. No slice 33 test is waiting for that line. |
| 45–46 | Construct real collaborators, provide scopes, connect the existing window to the library screen and wire the hosts. |
