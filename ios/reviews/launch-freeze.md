# Slice 66 review — launch freeze

**Request changes to benchmark isolation.** I found no production behavior regression in the six Swift changes. The per-source append no longer copies each bucket. The Release phone blocker remains open.

Paths below use the target under `YabaiKit/Sources` or `YabaiKit/Tests`. Kotlin paths use the Android module, then the filename under its package. I ran the Swift probes and read the Kotlin counterparts. All timings are from this arm64 Mac, Swift 6.4.2, debug.

## Findings in the change

### P1 — The main-actor benchmark can fail the normal AppCore suite and time out during its own cleanup (ran)

`AppCoreTests/LaunchBenchmarkTests.swift:14–19,22–44`, `LibraryStateTestSupport.swift:47–52,169`, `CoverTestSupport.swift:82–88`, `ReaderPersistenceTestSupport.swift:26–31`. The production counterpart is `app/AppLibraryStateRecomputeCoordinator.kt:205–229` and `AppCore/AppLibraryStateRecomputeCoordinator.swift:108–119`. Both publish the quick projection synchronously, then schedule enrichment. The test deadlines are Swift-only.

With the 20,000-item fixture and Grimmory selected, the parallel AppCore target failed with **28 issues**. Five catalog tests timed out around 9.6 s, cover drains missed their deadlines and the benchmark itself threw `.timeout` after 95.889 s without reporting a median. With the benchmark and review probes excluded, **all 521 other tests passed in 3.839 s**. The benchmark passed alone in 44.838 s. A scratch test queued another main-actor task just before the same synchronous apply using the library driver. It waited **13.571 s and 11.196 s** in two runs. That blocks work needed by tests with 5 s deadlines. The probe demonstrates interference, though it cannot attribute every failure individually.

There is a second deadline before the median check. After publication the benchmark cancels the scope and calls `driver.drain()`, which throws after 10 s. A worker already past the cancellation check can still be inside synchronous `computer.compute` (`AppCore/AppLibraryPendingRecompute.swift:51–56`). This explains how the test can throw before evaluating the 90 s wall and 12 s CPU bounds. I observed the timeout and read this path. I did not sample the worker's stack.

**Recommendation** — Make all three timed tests opt-in with an environment switch and run the benchmark filter serially in a dedicated job. Keep the five mutation and reuse tests in the normal suite. For the publication benchmark, prevent the deferred job from entering full computation, for example by cancelling the freshly initialized driver's worker scope before the synchronous update, then verify the same first publication and drain. Merely serializing a suite leaves unrelated suites free to overlap it.

## Remaining work compared with Kotlin

These paths predate the diff. Measurements below are single-run thread CPU costs on the same 20,000 items, including 3,000 selected books. The probes timed stages and isolated operations separately. Their times overlap. No Kotlin runtime was timed.

### P2 — Title ties rebuild two full folded strings' worth of scalar arrays per comparison (ran)

`FeatureLibrary/LibraryBrowseItems.swift:22–27`, `CoreModel/LibraryFilters.swift:323–326,343–345`, `CoreModel/CoreModel.swift:76–90` vs `feature/library/LibraryBrowseItems.kt:50–59`, `core/model/LibraryFilters.kt:215–219`. Default LAST_READ falls back to title when timestamps tie. Kotlin passes the original strings to `String.CASE_INSENSITIVE_ORDER`. Swift maps every scalar of both titles before it can discover the first difference. For length L that means O(L) temporary storage and folding even for an early mismatch. Both sorts still have O(n log n) worst-case comparison counts.

The visible path took **1.614 s**. A scratch replay verified identical IDs in order and recorded **14,761 title comparisons, 664,556 scalar folds** against 67,893 scalars across the books once. Replaying only those pairs took **1.504 s**. Looking up precomputed keys for these ASCII titles took **0.147 s** excluding key construction and returned the same comparison signs. That control is specific to this fixture. A general fix must preserve Java simple case folding and the stable tie-break. Kotlin also computes alphabet keys inside the comparator for other sort modes (`LibraryFilters.kt:231–237,531–533`), so those calls alone are no Swift-specific finding.

### P2 — Active text filters scan the selected set for every value (ran)

`CoreModel/LibraryFilters.swift:201–203,238–253,391–413,429–435` vs `core/model/LibraryFilters.kt:128–144,265–294,421–428`. Swift calls the predicate overload of `contains`, scanning up to k selected strings per candidate. Kotlin uses set membership. Swift already has the literal hashed lookup at `ModelStringCollections.swift:157`. Both return the same matches. Visible items and the per-dimension facet passes share this code.

**Zero scans on the default launch** because the filters are empty. With authors 0 through 19 selected on the same catalog, one pass produced 600 matches and 54,300 comparisons. The isolated scan took **37.1 ms** vs **4.5 ms** for direct membership. With 50 selected, 1,500 matches required 113,250 comparisons and **72.5 ms** vs **3.6 ms**. The complete filter passes took 134 and 174 ms. The direct lookup returned the same Boolean for every book. This is O(nk) vs expected O(n) for one author per book.

### P3 — Finding the first series title scans the entire group (ran)

`CoreModel/LibrarySeriesRoots.swift:65–69`, `CoreModel/SeriesGrouping.swift:36–44` vs `core/model/LibrarySeriesRoots.kt:71–79,85–97`, `core/model/SeriesGrouping.kt:25–28,40–42`. Kotlin stops at the first nonblank title or description. Swift's eager `compactMap(...).first` scans all m issues and can retain O(m) matches even when the first issue qualifies. The index as a whole remains linear in issue count.

All 1,000 first issues have a series title. Eager extraction made **16,000 calls in 113.9 ms** of **1.610 s** index CPU. A lazy Swift control returned the same titles in **15.5 ms** with 2,000 calls including reevaluation of the first match. Kotlin needs 1,000 successful checks by inspection. Descriptions are absent here, so both must search every issue for those.

### Cache validation and facets (ran and read)

- `FeatureLibrary/LibraryDerivedStateComputer.swift:69–75,103–119,130–133` vs `feature/library/LibraryDerivedStateComputer.kt:211–230,498–509,574–582`. Swift's source key can still take O(n) to validate a separately allocated equal array. The exact item-array equality took **367.8 ms**. Kotlin's identity comparison is O(1) but misses and rebuilds on a new list. Swift reuses the result. This comparison cost is absent on the initial empty-to-full miss and the shared-buffer warm case. It does not imply a slower overall cache hit.
- I found no further catalog-size multiplier on the empty-filter facet path. Building contextual facets for the 3,000 books took **0.804 s** and returned 100 authors. Both implementations project metadata per dimension and sort distinct authors with computed keys (`CoreModel/LibraryFilters.swift:351–367,385–435` vs `core/model/LibraryFilters.kt:255–328,562–576`). The `.values` there are stored tally arrays (`CoreModel/LibraryFilterFacetCounts.swift:73–89`). Neither those counts nor the index grouping removes keys or repeatedly materializes map values. The LRU order scan is capped at 24 entries. I found no remaining per-append array copy on this path.

## Behavior and concurrency checks

- **Maps, ran.** `CoreModel/ModelStringCollections.swift:21–49,108–136` vs grouping at `feature/library/LibrarySourceIndex.kt:67–89` and `core/model/LibrarySeriesRoots.kt:85–97`. Checked both map types with default and optional appends, direct nil, throwing inout insertion and removal, throwing default mutation, nested maps, a stored optional nil, retained copies, reinsertion order and order-independent equality and hashes. The committed tests also passed their literal UTF-16 and unique-ownership checks. The deferred count comparison runs after dictionary writeback, including unwind.
- **State identity, ran.** `AppCore/AppUiState.swift:22–35,202–208,260–269`, `AppLibrarySignatures.swift:10–15` vs `app/AppUiState.kt:66–76`. Copies initially share the token and storage. The observers compare live buffers with the previous array retained. A nested issue edit, mutable-buffer page change, swap, library rename and removal each changed the corresponding token and made the states unequal. Equal replacement renewed the item token while equality and hash stayed equal. Different replacement and a refresh-flag change compared unequal.
- **Cache reuse, ran.** The source key is updated after a successful build or retained only on full array equality under the same mutex as derived lookup. Alternating quick and full computations with reordered items, changed nested authors, a renamed library and a rebuilt original matched fresh results. Only the equal original hit. Kotlin reuses its validated key at `feature/library/LibraryDerivedStateComputer.kt:43–59`.
- **Merge, ran.** `AppCore/RemoteItemScopeIds.swift:45–87` compares the entire ordered array, including nested metadata (`CoreModel/DomainModels.swift:225–244`, `ItemMetadata.swift:160–205`). Kotlin uses list identity at `app/AppUiState.kt:269–285` and publishes the snapshot at `AppCatalogStateCoordinator.kt:133–151`. Equal rebuilt arrays shared an entry. Reordering or changing a writer missed. Displacing the cache before applying the prepared merge preserved the intended items. Partial known-library downloads merged correctly.
- **Observation, ran.** `AppCore/AppCatalogStateCoordinator.swift:93–121`, `AppCatalogSnapshotMerge.swift:5–26,46–51`, `AppCatalogAvailabilityRefresh.swift:26–48` vs `app/AppCatalogStateCoordinator.kt:61–159,164–190`. Preparation uses snapshot values and synchronized memoization, including mutable mutex-protected cache state. It reads no live coordinator or UI state. The merge satisfied a generic Sendable constraint. While holding the main actor, I observed all three scope computations complete on the worker. Cancelling there left the catalog empty, with zero publications and download calls. In another run I sent a second catalog before releasing the actor. The first update saw the stale cover pruned and new catalog in place. The recorded sequence was A, A pending, B, B pending. One loop awaits each actor commit. The actor-entry check protects a queued update, with no suspension inside the commit. The separate refresh entry point with an issue, a book, an import and stale displayed state matched the uncached document and availability sets, including the series container and excluding the import. Quick computation remains inline.

## Benchmark coverage and test accounting

The identical `LaunchCatalog.swift` files supplied five libraries, 1,000 containers with 16 issues each plus 3,000 EPUBs and 442 progress entries. I checked the counts. `FeatureLibraryTests/LaunchBenchmarkTests.swift:11–41` measures standalone build, fresh quick computation and a separately primed warm computer. `AppCoreTests/LaunchBenchmarkTests.swift:6–48` measures apply through synchronous publication to the driver and two flows, with empty cover state. It excludes preparation, actor wait, actual UI and route persistence, download refresh and later enrichment. The test duration includes setup and cleanup.

| Case | Review median wall / CPU | Whole test in target |
|---|---:|---:|
| Index | 3.413 / 1.647 s | 12.733 s |
| Quick cold | 8.291 / 4.315 s | 39.470 s combined with warm |
| Quick warm | 1.939 / 1.612 s | included above |
| Main actor | 7.953 / 3.975 s isolated | 95.889 s failed in target, 44.838 s passed alone |

Both `LaunchCatalog.swift:54–74` implementations take separate three-sample medians of wall and synchronous thread CPU. The 90 s ceiling catches the recorded 136.058 s old index but would accept the old 39.177 s quick and 25.139 s publication. I checked the existing before and final logs. A scratch get/set wrapper reproducing the old append exceeded **12.296 CPU seconds after just 10,500 items**, when I stopped it. Current grouping took **0.040 CPU seconds for all 20,000**. That is strong evidence for the 6 s index and 12 s cold CPU guards on this Mac. Warm skips grouping. Timing thresholds are machine-dependent and cannot guarantee reliability under load.

This is a Swift performance change. **0 Kotlin tests to port, 0 faithfully ported, 0 weakened, 0 missing or skipped.** Eight Swift tests added by the coder, with no existing test edits. I ran eight temporary tests across three targets and removed them. Only `ios/reviews/launch-freeze.md` remains from this review.

## Commands and final lines

Each row used `scripts/kit-test.sh --disable-automatic-resolution --filter` followed by the arguments shown.

```text
FeatureLibraryTests
✔ Test run with 369 tests in 70 suites passed after 52.232 seconds.
AppCoreTests
✘ Test run with 522 tests in 84 suites failed after 95.912 seconds with 28 issues.
'Review66Probe|ModelMapMutationTests' --no-parallel
✔ Test run with 2 tests in 1 suite passed after 78.528 seconds.
✔ Test run with 4 tests in 2 suites passed after 0.006 seconds.
✔ Test run with 5 tests in 1 suite passed after 16.079 seconds.
'Review66AppProbe' --no-parallel
✔ Test run with 5 tests in 1 suite passed after 22.364 seconds.
AppCoreTests --skip 'LaunchBenchmarkTests|Review66'
✔ Test run with 521 tests in 83 suites passed after 3.839 seconds.
'AppCoreTests.LaunchBenchmarkTests' --no-parallel --skip-build
✔ Test run with 1 test in 1 suite passed after 44.838 seconds.
FeatureLibraryTests --skip 'LaunchBenchmarkTests|Review66' --skip-build
✔ Test run with 367 tests in 69 suites passed after 9.336 seconds.
git diff --check
(no output)
```

## Limits and plan

No Android execution, full package suite, simulator, device, or Release profiling. No claim about every possible interleaving or phone launch time. I used the coder's baseline logs and a bounded reproduction of the old append. I did not rebuild the complete old revision.

For `../IOS_PORT_PLAN.md` line 66, record the quadratic fix and verified buffer reuse, correct the actor placement to off-actor snapshot preparation with synchronous quick publication, and leave benchmark isolation open. Keep the 300 ms goal and Release phone recheck on line 73. Profile title comparisons there before closing the freeze. No design change or iOS-only API.
