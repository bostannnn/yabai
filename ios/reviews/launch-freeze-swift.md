# Slice 66 — launch freeze

The quadratic append is gone. The first synchronous catalog publication fell from **25.14 s to 8.42 s** in the initial debug benchmark and **1.80 s** after round 1. It still exceeds 300 ms, with 1.78 s of thread CPU. Release phone verification remains open.

Serial debug runs on this arm64 Mac with Swift 6.4.2, three samples per median. Wall times use ContinuousClock. Each CPU median uses the same three runs as its wall median. Both limits are strict upper bounds.

| Work | Before (ms) | After (ms) | After CPU (ms) | After round 1 (wall / CPU, ms) | Wall limit (s) | CPU limit (s) |
|---|---:|---:|---:|---:|---:|---:|
| LibrarySourceIndex.build | 136,058.27 | 1,783.68 | 1,511.38 | 1,203.98 / 1,114.86 | 90 | 6 |
| computeQuick cold | 39,177.40 | 9,153.52 | 4,009.56 | 1,644.16 / 1,609.55 | 90 | 12 |
| computeQuick warm | 1,401.36 | 1,923.50 | 1,631.11 | 106.82 / 106.66 | 90 | 6 |
| Main actor through first publication | 25,138.85 | 8,420.05 | 3,934.51 | 1,801.44 / 1,784.97 | 90 | 12 |

Warm elapsed time initially increased by 522 ms. This case already shared its input buffer and skips construction. In [round 1](launch-freeze-round-1.md), changing only the title comparator cut the isolated visible-items median from 1,049.88 to 43.68 ms (1,006.20 ms, 95.8%). All 3,000 IDs retained their order.

Each test uses the same deterministic workload. Four Kavita libraries contain 1,000 series containers built by `buildSeriesContainer` and 16,000 CBZ issues keyed by library and series. A fifth library contains 3,000 Grimmory EPUB books. There are 442 progress summaries. Construction is outside the timers. The selected source is Grimmory to exercise the synchronous projection and shelves with the entire two-source index. The warm computer gets an untimed prime.

The AppCore measurement starts with an empty initialized library and a hydrated snapshot. It ends inside the first synchronous publisher after updating the state and item flows. Before the fix the test mirrored the observation closure's merge construction, cover pruning and update without the two private field assignments. Afterward it calls the same `applyCatalog` as the observation, including those assignments and pruning, with preparation outside the actor. It excludes upstream database work, the actor hop, route persistence, UI rendering, the subsequent download refresh and full enrichment. In round 1 the test cancels the initialized driver’s worker scope before timing and drains it after publication. This prevents a deferred full recompute from delaying cleanup. These are elapsed times on the Mac. The individual tests ran at different times with substantial variation in runtime, so the standalone index and quick medians cannot be added or subtracted to infer stage costs.

## 1. Files and behavior

Paths below are relative to `YabaiKit/Sources` unless noted.

- `CoreModel/ModelStringCollections.swift:32,45,119,132` forwards both default and optional mutations to the underlying dictionary slot. Each default insertion records its key once. Optional access has exclusive use of one slot, so a change in count identifies insertion or removal even on unwind. The outer map still uses `textKey` and removes with `textEquals`. Getters, setters, equality and hashing are unchanged.
- `FeatureLibrary/LibrarySourceIndex.swift:51,54` benefits directly for nested titles and the per-source arrays. `CoreModel/LibrarySeriesRoots.swift:63` benefits for issue groups and `FeatureLibrary/LibrarySeriesContinuationResolver.swift:51` for shelf continuation groups. No call-site rewrite or reordering of the `SourceType.allCases` loop was needed. The append cost is amortized constant per element. Other grouping, metadata and ordering work remains.
- The same accessors cover `FeatureLibrary/LibraryBookPageModel.swift:305`, `LibraryFilterSheetModel.swift:246`, `LibraryFilterOverviewPresentation.swift:42`, `tags/LibraryTagsPageModel.swift:26,61` and `tags/LibraryTagChoiceStore.swift:61`. These are outside the measured cold path. `AppCore/CoverPreloadFailures.swift:32` already appends through a Swift dictionary, as does the grouping in `RemoteItemLocalStateCache.swift:36`. No additional AppCore ordered-map append was found.
- `AppCore/AppCatalogSnapshotMerge.swift:5–26,50` prepares active IDs, resolves all three scope sets from one cache lookup and skips partitioning into known libraries when the known set is empty. The old filter would have discarded every partition. The verified entry's items are equal in every field and in order. `replaceCatalogItems` still renews scheduling identity even when the buffer is shared.
- `AppCore/AppCatalogStateCoordinator.swift:95–121` prepares each immutable merge sequentially on the caller's scope and checks cancellation before preparation and again on actor entry. `applyCatalog` sets libraries and catalog, prunes covers and calls the update. Only then does the refresh start. `AppCore/AppCatalogAvailabilityRefresh.swift:27–32` uses that same entry, including when a different observation has displaced it from the shared cache. Independent refreshes obtain one entry of their own.
- `AppCore/AppUiState.swift:202–208` checks common changes to refresh, badges, hydration and theme early. Matching catalog tokens prove equality. Distinct tokens still fall back to value comparison. The tokens remain excluded from hashing. `AppLibrarySignatures.swift:45–64` and `AppLibraryRetainedPresentations.swift:81` already use identity for scheduling and retention.
- `FeatureLibrary/LibraryDerivedStateComputer.swift:109–116` uses the just-validated source key's arrays for the full derived cache, as the facets cache already does. This saves repeated element comparisons in the dictionary and LRU order scan. The source index still validates content, including rebuilt equal inputs and same-size edits.
- Added `Tests/{FeatureLibraryTests,AppCoreTests}/LaunchCatalog.swift`, `LaunchBenchmarkTests.swift` and `CatalogReuseTests.swift` in each target, plus `Tests/CoreModelTests/ModelMapMutationTests.swift` and this report. No dependencies, manifest, app target, project, signing, Android or design changes. No iOS-only APIs.

### Equality on a later update

Temporary Swift Testing probes used the same catalog and rebuilt the items into distinct storage with `map { $0 }`. The first state primed the scope entry and the derived computer. The table shows three-run debug medians in milliseconds per operation. The probes were removed after measurement. The equal-content case is separate from the first empty-to-full publication, which can reject unequal counts immediately.

| Operation | Before (ms) | After (ms) | What changed |
|---|---:|---:|---|
| Prepare a rebuilt equal snapshot, no known scopes | 1,715.88 | 532.64 | Three content lookups become one in `AppCatalogSnapshotMerge`. The new timing includes active IDs and skips the empty partition pass. This work left the actor. |
| Two scope getters on the resulting items | 1,606.68 | <0.001 | Both hit the shared buffer. The observation's refresh now avoids even those two lookups by taking the prepared entry. |
| Equal item arrays | 525.51 | <0.001 | The array comparison in `CurrentValueFlow.update` (CoreModel line 19) and `YabaiApp/LibraryRoute.swift:85` can accept shared storage. |
| Equal merged states | 981.11 | 0.194 | Same content, new tokens. Array equality now sees shared storage. |
| Merged states differing only in refresh flag | 820.55 | 0.142 | Early scalar check in `AppUiState.==`. |
| Repeated quick projection | 4,645.44 | 1,627.95 | `Caches.sourceIndexFor` can reuse the buffer. This includes visible-item work. |
| Full derived cache hit on the merged input | 1,459.63 | 0.153 | Source, dictionary and LRU comparisons all see the same arrays. |
| Full cache hit bypassing the merge with another equal allocation | 1,723.97 | 418.44 | One deep source check remains. The validated arrays feed the derived key. |

`AppStatePublication.swift:48–51` assigns the observable UI state, sets the state flow, then sets the item flow when the scheduling token changes. The state and item rows isolate the comparisons used by those paths. Conflation and route saving are unchanged. The shelves cache also receives the shared items. Different buffers that have not yet been verified still require value comparison. There is no ID-only or count-only cache hit. The timings overlap and are sensitive to host load.

## 2. Kotlin and actor placement

Checked `app/.../AppCatalogStateCoordinator.kt:61–155`, `AppLibraryStateRecomputeCoordinator.kt:119–228`, the scope cache in `AppUiState.kt:269–285` and the cache keys in `feature/library/.../LibraryDerivedStateComputer.kt:40–60,213–252,498–544`. This is a Swift performance fix with no new Kotlin module or omitted port. Kotlin launches the collector in the caller's scope and calls quick computation inline at lines 209–213. Keep the synchronous projection, non-deferred shelves, state-dependent reducer, cover pruning, publication and refresh start on the main actor. Full computation and deferred shelves remain with `AppLibraryPendingRecompute`. Moving quick computation would change when callers see the coherent state.

## 3. Tests

No Kotlin tests in scope, none ported or skipped. The initial eight Swift tests cover the two map types, unique ownership during all four mutations, equal and changed catalogs in both target layers, and four timed cases across three benchmark tests. Round 1 adds a ninth Swift test comparing title order with the old implementation. The three timed tests now require `YABAI_BENCHMARKS=1`. Existing assertions are untouched. The baseline exceeded its initial wall limits of 5, 6 and 7 seconds for the three cold cases. Warm passed its 2 s limit. The earlier post-fix serial run had 2.96 s index, 23.12 s cold, 33.20 s warm and 19.24 s main actor. Both quick cases failed the interim 20 s cold and 10 s warm limits. Wall time alone proved unreliable, even for the cached case.

The final tests keep a 90 s wall ceiling plus a tighter CPU limit for each synchronous section. The CPU clock is Darwin's `CLOCK_THREAD_CPUTIME_ID`. No sample spans an await. The index wall bound rejects the original 136 s standalone baseline. CPU was not recorded before the fix, so there is no claimed before/after CPU ratio. The ownership test uses `isKnownUniquelyReferenced` inside the mutation to catch get/set copying independently of host speed. The target runs before benchmark isolation illustrate the difference.

| Target run | Wall median (s) | Thread CPU median (s) |
|---|---:|---:|
| FeatureLibrary index | 7.07 | 1.60 |
| FeatureLibrary cold | 22.66 | 4.10 |
| FeatureLibrary warm | 8.75 | 1.68 |
| AppCore main actor | 9.96 | 4.01 |

## 4. Remaining costs and questions

The 300 ms target was exceeded. In a separate instrumented run before round 1, the three main-actor totals were 10,631, 3,824 and 5,820 ms. For the middle result by duration, temporary ContinuousClock timers gave the following breakdown.

| Stage | ms |
|---|---:|
| Snapshot preparation before the actor hop, excluded from total | 553.1 |
| Transform, signatures and scheduling decisions | 0.1 |
| LibraryShelvesStateComputer.compute | 24.2 |
| Caches.sourceIndexFor including LibrarySourceIndex.build | 1,872.0 |
| makeState up to visible items, including statuses and page counts | 39.3 |
| buildVisibleLibraryItems including filtering, search and sort | 2,725.2 |
| cachedFacets miss including buildContextualLibraryFilterFacets | 1,158.7 |
| Remaining actor work, including publication and timer overhead | ~0.6 |

No intentional user-visible behavior changes. The port plan and walkthrough suggestion to move quick computation conflicts with the Kotlin caller. The explicit slice brief takes precedence. The debug numbers warrant a phone recheck. They cannot establish a Release iPhone time. Walkthrough 1 also measured 1.8 s for five Search keystrokes, 1.8 s for Lists synchronization and about 150 ms per page turn in pending progress. All three are untouched line 67 work. The separate black launch screen also remains outside this slice.

## 5. Commands and final lines before round 1

For the current filters and output see [round 1](launch-freeze-round-1.md). Run timed tests with `YABAI_BENCHMARKS=1 scripts/kit-test.sh --disable-automatic-resolution --filter LaunchBenchmarkTests --no-parallel`.

All five requested offline filters passed, 1,256 tests in total. The build emitted only pre-existing diagnostics from ZIPFoundation's watchOS declaration and, during the initial build, three unnecessary try/await warnings in DataGrimmoryTests. No new warnings. No unfiltered package run, simulator or phone test.

```text
scripts/kit-test.sh --disable-automatic-resolution --filter CoreModelTests
✔ Suite JournalModelsFixtureTest passed after 34.918 seconds.
✔ Test run with 177 tests in 58 suites passed after 34.920 seconds.

scripts/kit-test.sh --disable-automatic-resolution --filter FeatureLibraryTests
✔ Suite LaunchBenchmarkTests passed after 132.857 seconds.
✔ Test run with 369 tests in 70 suites passed after 132.860 seconds.

scripts/kit-test.sh --disable-automatic-resolution --filter AppCoreTests
✔ Suite LaunchBenchmarkTests passed after 44.277 seconds.
✔ Test run with 522 tests in 84 suites passed after 44.278 seconds.

scripts/kit-test.sh --disable-automatic-resolution --filter AppIntegrationTests
✔ Suite AppViewModelLibraryTest passed after 4.212 seconds.
✔ Test run with 107 tests in 6 suites passed after 4.213 seconds.

scripts/kit-test.sh --disable-automatic-resolution --filter YabaiAppTests
✔ Suite AppListsHostsTests passed after 15.767 seconds.
✔ Test run with 81 tests in 13 suites passed after 15.767 seconds.

scripts/kit-test.sh --disable-automatic-resolution --filter LaunchBenchmarkTests --no-parallel
LibrarySourceIndex.build benchmark median (3 runs): 1.78367575 seconds, thread CPU 1.511383709 seconds
computeQuick cold benchmark median (3 runs): 9.153522541 seconds, thread CPU 4.00956375 seconds
computeQuick warm benchmark median (3 runs): 1.923496334 seconds, thread CPU 1.631107833 seconds
✔ Test run with 2 tests in 1 suite passed after 66.673 seconds.
Cold catalog main actor benchmark median (3 runs): 8.420048042 seconds, thread CPU 3.934509334 seconds
✔ Test run with 1 test in 1 suite passed after 34.679 seconds.
git diff --check
(no output)
```

The same benchmark command ran before production edits and failed the three cold limits as expected. The intermediate `ModelMapMutationTests|indexBenchmark` filter measured 1,329 ms for the index. The temporary diagnostic filters were `launchCostProbe` and `launchCostProbe|catalogBenchmark|CatalogReuseTests`, also with automatic resolution disabled. All temporary instrumentation has been removed.

## 6. Suggested IOS_PORT_PLAN.md update

Line 66 implemented in Swift and verified by the five Mac filters. Record the ordered-map mutation fix and content-verified buffer reuse, and correct the actor description. Kotlin runs the quick projection inline. Swift moves pure snapshot preparation off the actor and preserves the synchronous commit. Round 1 isolates benchmarks, short-circuits title comparisons and series metadata selection, and reuses hashed text filters. Debug main-actor median 1.80 s for 20,000 items, still above 300 ms. Re-profile cold launch, visible-item sorting, indexing and facets on the user's iPhone in line 73 before closing the phone blocker. Keep line 67 separate. No parity or design changes.
