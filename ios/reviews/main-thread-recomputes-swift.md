# Slice 67 — main-thread recomputes

Debug on this arm64 Mac. Three-run median wall / synchronous thread CPU in milliseconds. Strict limits in ms.

| Measurement | Before | After | Repeat | After round 1 | Wall / CPU limit |
|---|---:|---:|---:|---:|---:|
| Search Kavita | 1200.722 / 1150.388 | 15.550 / 11.976 | 8.313 / 8.262 | 4.006 / 4.006 | 90000 / 90 |
| Search Grimmory | 844.745 / 769.449 | 13.761 / 12.173 | 11.242 / 10.544 | 4.049 / 4.049 | 90000 / 90 |
| First h, Kavita | — | — | — | 65.446 / 65.448 | 90000 / 900 |
| Warm h, Kavita | — | — | — | 18.662 / 18.663 | 90000 / 300 |
| First h, Grimmory | — | — | — | 48.485 / 48.487 | 90000 / 900 |
| Warm h, Grimmory | — | — | — | 11.286 / 11.287 | 90000 / 300 |
| Lists first open | 8.313 / 6.775 | 4.633 / 4.627 | 3.378 / 3.366 | 2.698 / 2.482 | 90000 / 300 |
| Lists unchanged | 0.797 / 0.714 | 0.920 / 0.878 | 0.461 / 0.462 | 0.202 / 0.202 | 90000 / 20 |
| Lists equal refresh | — | — | — | 4.540 / 4.542 | 90000 / 100 |
| Lists cover miss | — | — | — | 3.149 / 3.150 | 90000 / 30 |
| Lists query | — | — | — | 11.499 / 11.500 | 90000 / 200 |
| Pending page turn | 750.329 / 564.932 | 0.097 / 0.099 | 0.091 / 0.092 | 0.039 / 0.040 | 90000 / 30 |
| LibrarySourceIndex.build | 1291.355 / 1282.259 | 469.935 / 338.089 | 193.606 / 191.746 | 106.549 / 106.551 | 90000 / 6000 |
| computeQuick cold | 2452.186 / 2198.399 | 567.265 / 541.420 | 705.005 / 573.310 | 194.819 / 194.810 | 90000 / 12000 |
| computeQuick warm | 99.102 / 98.658 | 0.083 / 0.084 | 0.072 / 0.073 | 0.029 / 0.029 | 90000 / 6000 |
| First catalog publication | 2592.980 / 2346.891 | 632.165 / 580.755 | 583.118 / 527.144 | 196.273 / 196.267 | 90000 / 12000 |

The [round 1 report](main-thread-recomputes-round-1.md) details the new samples and final command output. Dashes mark cases absent from the original gated runs. The following two paragraphs describe those original runs.

Both warm keystrokes met the 30 ms goal. The pending collect fell below 0.1 ms. Lists met both goals before and after the changes. The unchanged update was 0.123 ms slower in the first run and 0.336 ms faster in the repeat. **Cold publication remains borderline.** The first final run missed 600 ms by 32 ms, so I repeated the entire serial benchmark command without further code changes. The repeat came in 17 ms under. Both CPU medians were below 600 ms. The two independent runs show substantial variation, especially in the standalone index build. The individual measurements cannot be added or subtracted to infer stage costs.

The original code exceeded the new CPU limits for both search cases and pending progress. All regression limits passed on both final runs. The 90 s wall limit follows slice 66 to tolerate descheduling. The smaller CPU limits guard the amount of synchronous work.

## 1. Files and changes

Paths start at `YabaiKit/Sources` unless marked as tests. Kotlin references give the module and file under its source package.

### Search

- `FeatureLibrary/LibraryDerivedStateComputer.swift:60,73,158,214,246` retains one current projection under the existing cache lock. The source index still validates the full ordered catalog. The projection uses that validated input with the query cleared and paging factored out. Paging only selects whether to return the source rows directly. The key retains the source, series, ordered scope, filters, sort mode, progress, ratings and all download inputs. Status and page maps, facets, displayed progress and ratings, filtered rows, blank-query order and full-only availability can all be reused. Quick calls always return the quick badge contract. The facets LRU hashes large maps by count and still compares their contents. Kotlin counterparts are `feature/library/LibraryDerivedStateComputer.kt:39–255,461–544` and `LibraryBrowseItems.kt:26–59`.
- `CoreModel/LibraryFilters.swift:257`, new `CoreModel/LibrarySearchIndex.swift:5–99` and `FeatureLibrary/LibraryBrowseItems.swift:34` share normalization, matching and the existing series comparator. The first nonblank query prepares normalized fields, primary words and display labels in filtered row order. An ID can occur twice. The search keeps both rows. A primary word-prefix match necessarily contains all tokens in that field, so a failed substring test can skip its prefix windows. Exact, prefix, primary substring, secondary and metadata ranks, tie-breaks and ordered scopes follow `core/model/LibraryFilters.kt:148–190,442–506`. Every query still builds its own context key and publishes synchronously. See `app/AppViewModel.kt:220`, `AppLibraryBrowseController.kt:53–67` and `AppLibraryStateRecomputeCoordinator.kt:119–230`.
- `CoreModel/ComicVolumeNames.swift:4–20` and `CoreModel/CoreModel.swift:43–54,61–69` reuse the two compiled patterns like `core/model/ComicVolumeNames.kt:8–30`. Both retain whole-string checks. Already trimmed ASCII is unchanged by NFKC and has the same lowercase result without the locale machinery. All other text uses the original normalization. A single token needs one word prefix in the same primary field, equivalent to Kotlin's one-element window in `LibraryFilters.kt:485–495`.

### Lists

- `FeatureLists/ListsScreenState.swift:100–201` checks the same effective place, page, cell and presentation inputs before rebuilding. All and Yours always exist. A missing server falls back to All. Cover-only changes leave cells alone. The model and screen share the prepared lookup by identity. `ListPreviews.swift:5–98` keeps the first four sorted entries and finished count, includes hidden lists when their fold needs them and builds first positions only for searched reading orders. A changed order or entry array invalidates these. Current cover items and finished counts still determine tile reuse. `ListsCellPresentation.swift:18,35` resolves book lines from those positions. A duplicate list ID with different contents falls back to that list's own order. See `app/ListsRoute.kt:105–145,296–313`, `feature/lists/ListsScreen.kt:103–135,248–262` and `ListsBrowse.kt:278–325`.
- `FeatureLists/ListsCells.swift:66–103` takes the owner's search result and tile captions once. The existing public entry point remains available. `ListsBrowse.swift:314–336,348–395` uses `ListsSupport.swift:24–49` to fold the query once and match each field literally, keeps ordered literal membership per found book, and `UserListBooks.swift:82–108` shares a finished count for fractions and captions. This keeps first matching entries, first list occurrences, stable title ordering and the original caption rules in `feature/lists/ListsCells.kt:102–167`, `ListsBrowse.kt:258–325` and `UserListBooks.kt:140–158`.

### Pending progress and order

- New `AppCore/PendingCatalog.swift:4–58` and `PendingProgressObservation.swift:8,110–136` build an immutable first-position index and source set on the input actor for a changed catalog. An observation retains its own index through the existing debounce. A page change probes pending IDs. Both resolvable IDs and resolved books follow first catalog offsets. Metadata-only emissions still do not restart the window. `AppPendingProgressFlushCoordinator.swift:78–103,133–143,201–206` sorts the matching offsets, then adds a missing selection and retained books. The two state-provider reads stay on either side of connectivity filtering. The catalog wins any duplicate, so there is no UI item scan for an already indexed selection. Explicit flushes construct an index from their caller's own snapshot. `AppPendingRemoteSyncSummaryBuilder.swift:6–26` accepts pending books plus the sources of the complete merged catalog. A non-pending book still counts toward gone detection. Its public array overload retains last-wins association. Summary publication, held items, policy records and push order follow `app/AppPendingProgressFlushCoordinator.kt:47–150,239–267` and `AppPendingRemoteSync.kt:93–155`.
- **Order is observable and already correct in the baseline.** The old `ModelStringMap.values` delegated to `ModelOrderedMap.values` (line 20), which walks ordered keys. The pre-change pusher test received `z, a, m, y, b` despite sorted pending keys and duplicate catalog, selected and retained IDs. The new private dictionary is read in key order at `CoreModel/ModelStringCollections.swift:128`. Summary rows have their own explicit sort.

### Cold publication

- `CoreModel/ModelStringCollections.swift:89–188` stores a String wrapper in one dictionary and keeps the original insertion-order array. It hashes the count and every UTF-16 unit like the old array, and compares literal UTF-16. Construction reserves the sequence estimate and combines duplicates in encounter order. In-place mutation retains the slice 66 ownership and unwind behavior. The set still uses this map. Cached projections separately verify the order of progress, ratings and active download IDs, which map and set equality intentionally ignore. See Kotlin's `associateBy`, `groupBy` and linked map usage in `feature/library/LibrarySourceIndex.kt:67–95`, `core/model/LibrarySeriesRoots.kt:71–97` and the pending coordinator above.
- `FeatureLibrary/LibrarySourceIndex.swift:69` streams pairs into the ID map. `CoreModel/LibrarySeriesRoots.swift:48–68` computes each group key once. `core/model/DomainModels.kt:138–161` excludes containers in the key function and defines membership by that exact key. Direct items still precede first-seen groups. `CoreModel/SeriesGrouping.swift:29–77` accumulates only the five output facet fields in issue order and computes the two date extrema without intermediate arrays. Trimming and keeping the first lowercase spelling once across the flattened fields gives the same result as first deduplicating within each issue. See `core/model/SeriesGrouping.kt:19–53` and `ItemMetadata.kt:57–102`.
- `CoreModel/CoreModel.swift:31–41,73` returns already trimmed text, tests blankness directly and checks literal prefixes via UTF-8. For valid Swift strings a whole-string literal prefix is the same in UTF-8 and UTF-16. `ItemMetadata.swift:118` skips empty and single-value deduplication and consecutive duplicates. `LibraryFilters.swift:307–325,341–383` keys authors once and shares one metadata projection across unfiltered facet dimensions. `LibraryFilterFacetCounts.swift:77–94` folds each candidate once and counts it once per item. These match `core/model/LibraryFilters.kt:255–328,559–585` and `LibraryFilterFacetCounts.kt`'s text tally.

## 2. Scope and measurement

This changes existing Swift paths only. No new Kotlin files to port or omitted files. Kotlin was read, not executed. No changes to the package manifest, Xcode project, app target, Android, design system or plan. No iOS-only APIs.

- Slice 66's catalog contains 20,000 items in five libraries, including 1,000 Kavita containers, 16,000 issues, 3,000 Grimmory books and 442 progress summaries. All construction happens before timing. The four launch measurements use the unchanged slice 66 tests and bounds. First publication excludes snapshot preparation, actor wait, later enrichment, UI rendering and downloads.
- New `Tests/AppCoreTests/RecomputeBenchmarkTests.swift` uses `AppOwnerHarness.swift` with an optional initial catalog. It seeds reader snapshots for the progress IDs and uses the real owner with the requested source restored. Each sample has a fresh owner. Round 1 first measures `h`, clears the query and measures `h` again, settling the worker between calls. After `hous` and its worker settle, the timer spans the synchronous `onLibrarySearchQueryChanged("house")` call including publication and scheduling. The next worker settles outside the timer. Both `hous` and `house` yield zero matches on the supplied catalog. Ranking with matches has separate correctness coverage.
- The pending case uses the real observer, an offline source, one dirty book and a simulated clock. The initial observation primes the catalog. For each of three changed pages the timer starts at the first state-provider read in collect and stops at the automatic flush decision. This includes both book resolutions, summary publication and policy eligibility. It excludes the initial cancellation check, pending-ID and retained-key setup, observer combine, debounce and network work. The snapshot time and single book are checked for each page.
- New `Tests/YabaiAppTests/LaunchCatalog.swift` copies the builder. `ListsBenchmarkTests.swift` creates 20 user lists of 20–300 entries via the real store, including three opened reading orders, plus Want to read and Stalled. The graph receives precomputed list catalog data from the synthetic items and progress. The sandbox owner's separate live progress remains empty. A fresh `ListHosts.update` includes route and reading-card preparation and screen initialization. The second update follows route disappearance on the same host. Both exclude database writes, catalog preparation and drawing. The phone's 1.8 s Lists sample did not reproduce on this workload. Round 1 adds a separate 92-list fixture for equal refresh, cover-only updates and `List 1`.

## 3. Tests

Zero Kotlin tests in scope, zero ported, zero skipped. Existing assertions are unchanged. Including round 1, four new gated tests measure twelve cases. Fourteen new ordinary Swift tests cover the following.

- `Tests/CoreModelTests/LiteralStorageTests.swift` checks hash equivalence with array-backed storage, literal identity, duplicate combination, ordered values and mixed issue metadata, including a direct container.
- `Tests/FeatureLibraryTests/QueryProjectionTests.swift` compares quick and full projections with fresh computations and visible-item results after paging, queries, metadata, progress, ratings, filters and ordered scope changes.
- `Tests/FeatureListsTests/ListPreviewTests.swift` checks cover-only updates, duplicate first positions, reordering, unaffected tile reuse, progress, hidden rows, found-book updates and stable search results. `Tests/AppCoreTests/ListsLookupTests.swift` checks observed lookup replacement.
- `Tests/AppCoreTests/PendingCatalogTests.swift` checks resolvable-ID and pusher order, duplicate ownership, non-pending sources and changed metadata after a catalog replacement.

The report itself is `ios/reviews/main-thread-recomputes-swift.md`. Round 1 file locations are in the linked report.

## 4. Remaining costs and questions

Three-run stage probes used the same catalog. The temporary FeatureLibrary test timed public grouping, a separate container rebuild from the resulting groups, a single pass of key extraction, ID association and contextual facets. These are isolated operations that overlap. They do not add up to launch time. Values below are wall / CPU in ms, with no separate production gate. The second probe preceded the last search normalization and map-order changes.

| Stage | Before | After |
|---|---:|---:|
| deriveSeriesGrouping | 1445.76 / 1235.08 | 211.09 / 193.69 |
| Rebuild 1,000 containers | 991.88 / 840.61 | 103.87 / 91.59 |
| One group-key pass | 79.28 / 72.44 | 53.86 / 46.44 |
| ID map from materialized pairs | 163.32 / 151.67 | 65.73 / 59.64 |
| Contextual facets, Grimmory | 963.07 / 787.68 | 115.21 / 105.43 |

**First search and broad matches can still hitch.** A separate debug probe linked against the built CoreModel object. It used the fixture's items, grouped as in the source index. The supplied 1,000 direct containers remain alongside the 1,000 derived roots. Each run built a fresh search index then matched `h`, `hou` and `house`. This isolates search work from the app and scheduling. The columns compare the first cached implementation with the final regex, ASCII and single-token changes. These are three-sample medians in ms with no test limits.

| Work | Intermediate wall / CPU | Final wall / CPU |
|---|---:|---:|
| Kavita field preparation | 656.97 / 496.21 | 394.42 / 153.68 |
| Kavita `h`, 2,000 matches | 166.35 / 118.40 | 90.96 / 52.64 |
| Grimmory field preparation | 204.61 / 159.20 | 119.42 / 115.03 |
| Grimmory `h`, 3,000 matches | 65.53 / 50.97 | 31.98 / 30.47 |

A first nonblank query still projects and normalizes every filtered row. A broad match ranks and sorts thousands of rows. The warm no-match goal cannot be generalized to these cases. Eager index preparation would add work on launch for users who never search. The cache holds one projection and the existing full and facet LRUs still have their original limits. The benchmark excludes contention with an in-flight full computation on the same lock. No debounce, asynchronous quick state, intentional behavior deviation or new parity question. No Android execution, unfiltered suite, simulator, Release or phone run.

## 5. Commands and final output before round 1

All kit runs used the existing offline build. The six ordinary filters ran separately with the benchmark variable unset. The serial benchmark command ran before production edits and twice on the final code. The filter also matches the existing streaming download test.

```sh
unset YABAI_BENCHMARKS
for target in CoreModelTests FeatureLibraryTests FeatureListsTests AppCoreTests AppIntegrationTests YabaiAppTests
do
  scripts/kit-test.sh --disable-automatic-resolution --filter "$target"
done
YABAI_BENCHMARKS=1 scripts/kit-test.sh --disable-automatic-resolution --filter Benchmark --no-parallel
git diff --check
```

The temporary probes used these additional commands. The stage results are in section 4. I removed the temporary test after profiling.

```sh
YABAI_BENCHMARKS=1 scripts/kit-test.sh --disable-automatic-resolution --filter 'slice67Probe|PendingCatalogTests' --no-parallel
YABAI_BENCHMARKS=1 scripts/kit-test.sh --disable-automatic-resolution --filter 'Benchmark|slice67Probe|LiteralStorageTests|QueryProjectionTests|PendingCatalogTests|ListPreviewTests' --no-parallel
cd YabaiKit
swiftc -swift-version 6 -package-name yabaikit -module-cache-path .build/module-cache -I .build/debug .build/debug/CoreModel.o .build/67-check/search.swift -o .build/67-check/search
.build/67-check/search
```

No new warnings. ZIPFoundation still declares watchOS v4. DataGrimmoryTests still reports unnecessary effect markers in GrimmoryJournalSyncSupportTest.swift:518 and GrimmoryMagicShelfRulesTest.swift:102,129. The six ordinary runs skipped six gated benchmarks, two Kotlin scanner tests, two device tests and three Android archive-cache cases. No timing output appeared in those runs. All final commands passed. `git diff --check` printed nothing.

```text
CoreModelTests
✔ Suite JournalModelsFixtureTest passed after 11.266 seconds.
✔ Test run with 180 tests in 60 suites passed after 11.266 seconds.
FeatureLibraryTests
✔ Suite LibraryScreenTopContentTest passed after 5.854 seconds.
✔ Test run with 373 tests in 71 suites passed after 5.856 seconds.
FeatureListsTests
✔ Suite FeatureListsAddedTests passed after 0.959 seconds.
✔ Test run with 107 tests in 22 suites passed after 0.960 seconds.
AppCoreTests
✔ Suite ListsRouteAddedTest passed after 2.939 seconds.
✔ Test run with 528 tests in 86 suites passed after 2.942 seconds.
AppIntegrationTests
✔ Suite AppViewModelLibraryTest passed after 2.590 seconds.
✔ Test run with 107 tests in 6 suites passed after 2.591 seconds.
YabaiAppTests
✔ Suite AppListsHostsTests passed after 7.314 seconds.
✔ Test run with 83 tests in 14 suites passed after 7.314 seconds.
Benchmark baseline, expected failures
✔ Test run with 1 test in 1 suite passed after 2.686 seconds.
✔ Test run with 2 tests in 1 suite passed after 14.909 seconds.
✔ Test run with 1 test in 1 suite passed after 0.001 seconds.
✘ Test run with 3 tests in 2 suites failed after 68.371 seconds with 3 issues.
Benchmark after
✔ Test run with 1 test in 1 suite passed after 2.350 seconds.
✔ Test run with 2 tests in 1 suite passed after 4.420 seconds.
✔ Test run with 1 test in 1 suite passed after 0.001 seconds.
✔ Test run with 3 tests in 2 suites passed after 17.986 seconds.
Benchmark repeat
✔ Test run with 1 test in 1 suite passed after 1.709 seconds.
✔ Test run with 2 tests in 1 suite passed after 3.833 seconds.
✔ Test run with 1 test in 1 suite passed after 0.001 seconds.
✔ Test run with 3 tests in 2 suites passed after 12.665 seconds.
```

## 6. Suggested IOS_PORT_PLAN.md update

Line 67, lane A — Swift changes and targeted debug checks complete, pending review and Release verification. Correct the debounce assumption. Kotlin publishes the quick result synchronously per keystroke. Swift now reuses the query-independent state and normalized rows, updates Lists incrementally, indexes pending books per catalog and reduces key and grouping allocations. First main-actor publication over 20,000 items measured 632 and 583 ms wall in two debug runs. Verify the 300 ms Release goal separately. Keep the phone checks on line 73, including the first nonblank query, broad results, real Lists opening, page turns and cold publication. No design-system change.
