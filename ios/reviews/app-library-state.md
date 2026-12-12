# Slice 33 review · AppCore library state and paging

**Changes requested.** The offline AppCore filter passes. A cached grid can show a deleted book, equal UI states can hash differently, and cold-start restore can publish into a cancelled scope. I also reproduced a lost series selection during hydration. Its Android timing remains an open question.

Kotlin references below are relative to `../app/src/{main,test}/java/com/example/unifiedreader/`. Swift references are relative to `YabaiKit/{Sources/AppCore,Tests/AppCoreTests}/` unless another target is named. I ran the Swift reproductions and read the Kotlin implementation and tests. I did not run Android.

## Findings

### P1 · Returning from the reader can leave a stale grid indefinitely

**Ran** `cachedGridDuringReader` twice with in-memory GRDB. Load the Kavita title grid with *Dune*, cancel and join the screen's observation, replace the catalog with *Foundation*, then request the same key and observe again.

- **Kotlin** — `LibraryGridPagingCache.kt:15–18,31–37`, `RemoteCatalogRepositories.kt:301–335`. The Room pager is cached in the view scope until the key changes or the parent ends. A database invalidation replaces the generation even across a gap in screen collection. The returning collector should get *Foundation*.
- **Swift** — `LibraryGridPagingCache.swift:29–44,58–64,90–102`, `FeatureLibrary/LibraryGridPagingWindow.swift:165–178,195–202`, `CoreDatabase/LibraryGridPagingSource.swift:39–43`. The cached window keeps its source and pages. The observer stops watching writes, then skips the first event of a new subscription. A fresh query returned *Foundation*. After re-entry, 300 ms and access to tile zero, the window still had revision 1 and *Dune*. A subsequent live write produced revision 2 and *Solaris*.

Keep invalidation tracking alive for the cached generation or validate it on re-entry. Cover both an unchanged return and a write during the gap. A cache hit must still preserve the loaded pages when nothing changed.

### P2 · Catalog identity breaks the Hashable contract of AppUiState

**Ran** `hashAfterEquivalentCatalog`. Copy a state containing two Akira issues, a Grimmory book and a local import. Replace its items with the same contents, or separately rebuild just the libraries.

- **Kotlin** — `AppUiState.kt:66–76`, `AppLibraryStateRecomputeCoordinator.kt:346–405`. Equal lists yield equal state values and hashes. Reference identity belongs to the scheduling signatures.
- **Swift** — `AppUiState.swift:12,20–35,188–197`, `AppLibrarySignatures.swift:4–7`. Both copies compared equal to the original. Each had a different hash. A set containing the original missed 30 of 30 equal lookups in this run. The miss count depends on hashing. The custom equality omits the tokens while synthesized hashing includes their object identities.

Exclude both tokens from state hashing. Keep the signature change on a fresh snapshot and assert equal state hashes independently.

### P3 · Cold-start restore changes state after scope cancellation

**Ran** `cancelledRestore` twice. Cancel the supplied scope, then restore Grimmory with one saved book ID.

- **Kotlin** — `AppColdStartLibraryViewCoordinator.kt:38–50`. The default launch in an already cancelled scope skips the read, update and seed.
- **Swift** — `AppColdStartLibraryViewCoordinator.swift:18–30`. One read, one publication of the saved order, zero seeds. Only seeding checks cancellation. Guard the synchronous portion against a cancelled owner while keeping the order visible before return for a live owner. I did not see this late call in the normal startup sequence.

## Open question · Hydration can drop a valid series selection

**Ran** `hydrationOrder` and `fullStartup`. Start in the saved Akira series with an empty remote catalog in memory. Hydrate from GRDB with two matching issues. Use `CompositeCatalogRepository` for libraries and items and the underlying database repository for readiness, as in `AppModule.kt:282–285,334–350`.

- **Swift** — `ObserveAppCatalogSnapshotsUseCase.swift:53–77,121–140`, `AppCatalogSnapshotMerge.swift:59–63`, `AppActiveRouteStateBridge.swift:40–48`, `DataRepository/RemoteCatalogRepositories.swift:95–107,363–370`. Readiness can reach the snapshot actor ahead of the composite item emission. Applying the snapshots lost the key in 39/40 runs with the composite repository and 0/40 with the direct repository. With both coordinators, a Grimmory book and a local import, 5/12 runs lost it. One trace went from one local item with the series selected, to one local item marked remotely hydrated with the key cleared, to four items with the key still absent. The final catalog contained a matching issue.
- **Kotlin** — `RemoteCatalogRepositories.kt:190–213,520–542`, `ObserveAppCatalogSnapshotsUseCase.kt:23–57`, `AppCatalogStateCoordinator.kt:144–151`, `AppActiveRouteStateBridge.kt:64–81`. The repository sets items before readiness. The nested flows also deliver items and readiness separately. For the same intermediate hydrated snapshot, Kotlin clears the key too. I could not establish whether Android emits that intermediate snapshot. Check this sequence on Android before deciding whether the fix belongs on both platforms. Include the composite path in startup integration coverage.

## Test audit

**58/58 names matched in order. 56 preserve the behavioral checks including Swift adaptations, 2 are weaker, 0 missing and 0 deferred to line 43.** Two of the 56 compare Swift struct values where Kotlin tests object identity. The values survive, literal reference assertions do not.

| Kotlin and Swift suite | Faithful or equivalent | Weaker | Coverage and adaptations |
|---|---:|---:|---|
| AppCatalogStateCoordinatorTest | 12 | 0 | One pure state case. The other eleven use both cover doubles via `LibraryStateTestSupport.swift` and `CoverTestSupport.swift`. Missing-item cleanup needs no real credentials or server coordinator. Paused scans, pending versus displayed values, failure and stale-result assertions survive. |
| AppLibraryStateRecomputeCoordinatorTest | 18 | 1 | Counts, before/after publications, progress, visibility and live array storage checks survive. Kotlin lines 47 and 877 become value checks for shelves and availability at Swift lines 58 and 338. Eager timing is weaker. |
| ObserveAppCatalogSnapshotsUseCaseTest | 4 | 1 | Independent scopes, persisted reload, scan counts and cache replacement survive. Progress-only emission count is weaker. |
| AppLibraryAutoRefreshCoordinatorTest | 6 | 0 | Clock, per-source attempts and exclusions. |
| AppPagedWindowBadgeResolverTest | 3 | 0 | Actual series rollups, empty lookup guard and no subset cache write. |
| ColdStartLibraryOrderStoreTest | 3 | 0 | Separate preference suites, cap, order and replacement. |
| LibraryPagingFeatureTest | 3 | 0 | Content and runtime filters, page sort. |
| AppLibraryRefreshStateTest | 2 | 0 | Connected sources, Local, connect and sync actions. |
| AppProgressSummariesTest | 2 | 0 | Chapter fields and starts for unfinished and finished EPUBs. |
| LibraryGridPagingCacheTest | 2 | 0 | Window identity and running observation count replace flow identity and running pager count. Neither original case changes data while away. |
| AppLibraryProgressRefreshCoordinatorTest | 1 | 0 | Replaced IDs suppress both callbacks and the progress update. |

### Two weakened assertions

1. **Ran** `eager`. `AppLibraryStateRecomputeCoordinatorTest.kt:306–333` uses an unconfined dispatcher and asserts one publication immediately after updating a one-book root. Swift `AppLibraryStateRecomputeCoordinatorTest.swift:131–139` waits for a publication. I observed zero at return and one after draining. The grid and ready shelves assertions survive. The Swift worker returns to the main actor after registration (`AppLibraryPendingRecompute.swift:50–80`). The gap concerns the eager test dispatcher. Production should keep its off-main scheduling.
2. **Ran** `progressBarrierCounterexample` with a deliberately faulty extra producer. `ObserveAppCatalogSnapshotsUseCaseTest.kt:225–244` expects zero additional emissions after a page-4 progress update. Swift `ObserveAppCatalogSnapshotsUseCaseTest.swift:83–93` immediately changes theme and checks just the next snapshot. A gated progress producer delivered an extra snapshot after the paper theme and the Swift checks still passed. The zero-scan assertion survives. The production implementation samples progress. My separate `hydrationAndSampling` check saw the new progress on the next import and no download scan.

The **20 added tests** check observable results. Five cover the import, all three imported deletion outcomes and ordered series deletion with a whole-catalog rescan. Two cover immediate browse changes, ordered writes and read-status counts. Five cover replacement, retention, partial cache merge, bounded shelves and order capture. Seven cover progress, identity, stream lifetime, cache decoding and eviction. One checks the saved order across store instances. Snapshot identity coverage does not check hashing.

## Remaining checks and boundaries

- **Ran** `mixedCatalog`, `staleWorkerAfterOpeningReader` and `lateSeedAfterHydration`. Holding the resolver back produced no partial publication. Releasing it delivered the series grid, shelf progress and download badges together. Returning via Grimmory and Local restored the prior view immediately, then updated progress. A cancelled worker that returned normally after opening the reader could not publish. A late database seed could not overwrite hydrated shelves.
- **Read and ran the ported cases.** The recompute split preserves the active-reader guard, matching pending keys, quick badge reuse, derived-before-shelves computation, generation check, per-part signature checks and single merged delivery. Retention uses four access-ordered views and separate root shelves. It validates shelf membership including both next-in-series items. Catalog observation updates repository lists, prepares scopes, removes missing covers, merges, then marks refresh pending and captures its anchor inside the reducer before replacing the scan. Both splits are below 250 lines per file.
- The other reviewed paths cover the assembler's remote and local hydration sets, scoped v1/v2 cache, badge lookup, summaries, paging eligibility and all six window settings. Browse changes reduce synchronously and use one serial writer including filters before panels. Read status counts applied items in order. Auto refresh records the attempt before calling back. Progress refresh checks the latest request and list again after comparing IDs. The action coordinator forwards to the three item use cases and cover controller.
- Reviewed all 24 Kotlin files in the brief, including `LibraryItemActions.kt`. None omitted. Only AppCore and AppCoreTests changed. No package edits, new edges, existing visibility promotions, concrete server names in AppCore or new Stump logic. The pre-existing public `associateNotNull` now rethrows. No screen or design-system change.
- **Unverified** — Android execution and scheduling, live servers, device rendering, the exact 750 ms debounce under load and the full package suite. The user excluded the full suite. No other changed target needed a filter.

## Verification and handoff

Only `reviews/app-library-state.md` remains from this review. Removed `YabaiKit/Tests/AppCoreTests/Slice33ReviewScratch.swift`. No source, existing test, coder report or plan edits.

Inspected `git status --short`, `git diff HEAD`, untracked files, the plans and source/test pairs with `rg`, `sed`, `nl`, `wc` and a Python name comparison. `git diff --check` was clean. Ran `scripts/kit-test.sh --disable-automatic-resolution --filter Slice33ReviewScratch` and the narrower hydration and startup filters. The scratch failures above were intentional parity checks.

After cleanup, `scripts/kit-test.sh --disable-automatic-resolution --filter AppCoreTests` exited 0. Only the cached ZIPFoundation manifest warned about watchOS 4.

```text
✔ Suite AppCoverPreloadControllerTest passed after 0.157 seconds.
✔ Test finding4RotatedCropIntersectsMediaAndTruncatesShortEdge() passed after 0.162 seconds.
✔ Suite DownloadedPdfCoverRendererTest passed after 0.181 seconds.
✔ Test run with 298 tests in 48 suites passed after 0.181 seconds.
```

**Suggested IOS_PORT_PLAN.md entry** — Keep line 33 open for cached-grid invalidation, state hashing, cancelled restore and two test gaps. Record the composite hydration race for Android comparison and lines 35/38. No server-specific test needs deferral to line 43.
