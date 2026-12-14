# Slice 67 review — main-thread recomputes

**Request changes for Lists before closing walkthrough finding 20.** An unchanged reopen was cheap. Replacing the prepared catalog with equal content cost **710 ms** in `ListHosts.update` on the main actor. I found no user-visible behavior regression in Search, Lists or sync. The first Search key still exceeded 30 ms. The ordinary indexed page-turn path no longer rebuilt the catalog.

I reviewed `git diff HEAD -- .` at `c24c8e8b` and the untracked files, including [the coder's report](main-thread-recomputes-swift.md). Swift paths below start at `YabaiKit/Sources/` unless marked as tests. Kotlin paths use module and filename. I ran Swift probes and read Kotlin. All times are debug on an arm64 Mac, Swift 6.4.2. Timings are three-sample medians in milliseconds. Separate probes overlap and should not be added.

## Findings, highest impact first

### P1 — Lists still compares the entire item map on the main actor (ran)

**Input.** I used the 20,000-item launch fixture with 442 progress summaries, Want to read, Stalled, 80 ordered Kavita reading lists of 200 chapters each and 10 title-sorted Kavita collections of 100 series each. These are synthetic memberships. I used the real shelf conversion and a connected Kavita input for catalog preparation. As in the supplied test, the sandbox frame's live owner had separate, empty progress. I replaced the prepared data with a fresh build of the same content and timed the retained host. All 92 presentations remained, with the same books. The screen revision advanced.

**Kotlin.** `app/AppListsCatalogData.kt:63–100` keeps the prepared data, checks input identities and computes replacements on Default. `app/ListsRoute.kt:108–139` hands the map to the model and remembers the catalog. `feature/lists/ListsScreen.kt:129–135` keys cells separately from the cover lookup. No Android timings were taken.

**Swift.** `AppCore/ListsRoute.swift:70–89` writes `model.catalog` on every update. Both that property (`AppListsModule.swift:12–15`) and `FeatureLists/ListsScreenState.swift:8–19,95–103` expose the entire value map through Observation. A separate but equal map makes equality walk the values, including metadata (`CoreModel/ModelStringCollections.swift:176`, `DomainModels.swift:224–245`). The screen assignment precedes the early return in `synchronize`.

| Main-actor probe | Wall | Thread CPU |
|---|---:|---:|
| Fresh host, model map initially empty, data prepared | 32.74 | 32.74 |
| Same host after disappearance, unchanged data | 0.32 | 0.32 |
| Retained host, independently rebuilt equal data | 710.28 | 708.28 |
| Route update with equal replacement, separately timed | 288.93 | 288.92 |
| Just assign the equal map to the model | 288.64 | 288.57 |
| Just assign the shared map to the model | <0.001 | <0.001 |
| Screen update with equal replacement, separately timed | 437.69 | 434.42 |
| Screen update reusing the same inputs | 0.012 | 0.012 |

There is a second reproducible case inside `synchronize` itself. Keep the **same** `ListsCatalog`, replace only `itemsById` with an equal map, then call `synchronize()` again. At `ListsScreenState.swift:63–66,114–120`, equality skips the assignment to `presentationKey`, leaving the old buffer in the key. The initial update took **465 ms**, the next plain synchronization **221 ms**, and another identical update **210 ms**, with zero tile captions and no revision change. This direct screen input isolates the key comparison. The normal route creates a new catalog for new data, so the first table is the stronger evidence for the phone path.

These costs existed at HEAD. In one paired screen-only probe, the copied HEAD owner took 239 ms on equal refresh and the new one took 261 ms. Both used the current map implementation. This does not establish a timing regression. It shows why the new early return cannot close the issue.

**Recommendation.** Carry the prepared lookup in an immutable reference with a stable identity for unchanged inputs. Avoid deep observable assignments in both owners and avoid retaining an obsolete equal map in the presentation key. Keep actual item changes observable, including found-book rows and the selected cover slots. Add a gated equal-refresh case through the real host with independent buffers. An ID/count shortcut would miss metadata changes.

### P2 — Every preview miss still visits every list and counts reading progress again (ran)

`FeatureLists/ListsScreenState.swift:171–200` builds two dictionaries over `.All`, including hidden lists. It calls `UserListBooks.swift:85–88` before deciding whether to reuse the preview. It can compare entries twice, directly at line 180 and through list equality at line 191. It also builds every reading order's complete position map on first open, even with no search. Kotlin takes the first four sorted entries for a composed cover (`feature/lists/ListsParts.kt:71–80`), limits the server strip (`ListsBrowse.kt:129–148`) and uses positions for found books (`ListsBrowse.kt:278–285`).

On the same fixture, hiding **all 90 server lists** still produced 92 presentations in **26.5 ms**. Adding one unrelated Grimmory book to the lookup took **15.4 ms** with no new captions or cells. A fresh screen took **25.0 ms** with the HEAD owner and **25.9 ms** with this one. Standalone passes took 4.7 ms to sort, 8.9 ms to count finished entries, 11.3 ms to construct first positions and 36.1 ms to compare all independently rebuilt entry arrays. The change saves repeat sorting and caption work, but leaves work proportional to total memberships on a cover-only miss.

Keep the read count when entries, order/kind and progress are unchanged. Consider computing first positions only for searched reading orders and retaining them while their entries and order match. Preserve first occurrence for duplicate book IDs.

### P2 — The warm benchmark misses the first Search keystroke (ran)

`Tests/AppCoreTests/RecomputeBenchmarkTests.swift:10–39` settles `hous` before timing `house`. Both have zero matches. `FeatureLibrary/LibraryDerivedStateComputer.swift:214–233` builds the index on the first nonblank query. `CoreModel/LibrarySearchIndex.swift:9–41,49–74` normalizes every filtered row and sorts matches. Kotlin `app/AppViewModel.kt:220–226`, `AppLibraryBrowseController.kt:53–67` and `AppLibraryStateRecomputeCoordinator.kt:209–232` publish the quick result synchronously. Swift retains that behavior at `AppCore/AppViewModel.swift:91–93` and `AppLibraryStateRecomputeCoordinator.swift:110–119`.

I timed the same real owner from its first `h`, settling the worker between calls. I checked the query and visible count immediately on return.

| Source | First h, wall / CPU | Matches | Repeated h, wall / CPU | house, wall / CPU |
|---|---:|---:|---:|---:|
| Kavita | 72.47 / 69.32 | 2,000 | 20.37 / 20.36 | 4.29 / 4.29 |
| Grimmory | 64.92 / 64.83 | 3,000 | 16.26 / 16.26 | 5.42 / 5.42 |

The warm goal is supported. Add a first-key and a warm broad-match sample before generalizing it to typing. Keep the quick publication synchronous. The fixture has 1,000 supplied containers alongside 1,000 derived roots.

### P3 — The internal resolvable-ID set iterates in a different order (ran)

For catalog IDs `z, a` and pending keys `a, z`, Kotlin `app/AppPendingRemoteSyncKeys.kt:82–90` and the Swift HEAD helper yield `z, a`. `AppCore/PendingCatalog.swift:28–30` yields `a, z`. Both sets compared equal. The only consumer at `PendingProgressObservation.swift:18–25,133–135` tests membership equality. Actual book resolution at `PendingCatalog.swift:34–52` returned `z, a`. No summary, debounce or flush-order change resulted. To keep literal iteration parity, emit the IDs by sorted first catalog offsets, as book resolution already does.

## Lists path and remaining costs

`YabaiApp/UnifiedReaderScaffold.swift:102–107` calls the host. `ListsTab.swift:9–25` consumes its screen. `ListsScene.swift:19–49` restores filter, query, grid and drafts. `AppListEffects.swift:78–118` can call the host again on appearance, store or route changes, shell changes and publication of refreshed data. `YabaiApp/ListsRoute.swift:116–147` creates or updates the screen after the route prepares its presentation. These are possible calls from source inspection. I did not count invocations on the phone.

* **Catalog preparation.** `AppCore/AppListsCatalogData.swift:42–86` uses stored-list and shelf buffers, item/progress/device identity and connected sources. The first missing result is synchronous. Later refreshes compute off actor. `FeatureLists/ListCatalogBooks.swift:11–20` took 162 ms separately. ID association took 42.5 ms, Stalled 38.4 ms and converting the connected shelves 83.2 ms. With 1,000 direct containers replaced by extra books to keep 20,000 items, `CollectionSeries.swift:7–27` needed another catalog pass and derived missing roots. The ID stage rose to 248 ms. Smart lists would also evaluate rules against a shared pool. None were configured.
* **Route and overview.** The route keys its catalog by prepared data identity, preferences, showing, progress identity and source order. It updates selectable IDs and computes the All reading card from opened editable orders until it finds a next book (`AppCore/ListsPresentation.swift:40–42`, `FeatureLists/UserListBooks.swift:140–155`). One 200-entry order took 0.96 ms. It does not build every server list's books here. `ListsBrowse.swift:223–244` took 0.38 ms for overview with no opened server list and 18.1 ms with one opened. Membership in `Set<UserList>` hashes entries too (`UserListModels.swift:95–125`). Hashing all lists took 17.3 ms.
* **Search within Lists.** A restored nonblank query runs `ListsBrowse.swift:314–336` once per cell rebuild. It scans visible entries and sorts matches before limiting books to 60. On these long titles, `List 1` took 870 ms and `zzzzz` 804 ms. Blank queries return immediately. I have no evidence the phone opened with a query.

The coder's 20 local lists exercise neither the server membership workload nor a replacement with equal contents in new storage. I did not reproduce the exact 1.8 s phone sample or establish its cause. Both the shared-buffer reopen and the ordinary prepared first screen are fast relative to that sample. The refresh cases remain expensive.

## Parity and cache checks (ran and read)

**Search.** I copied and renamed the HEAD computer, source index, page calculation, visible-item pipeline, filters, facet tallies, search ranking, labels, normalization and grouping into scratch tests with `git show HEAD:ios/YabaiKit/Sources/…`. Both sides used the package's current value types. I compared the old storage separately. **710 quick/full comparisons matched**, including entire derived states, ordered IDs, counts, context, badge mode and iteration order of displayed progress, ratings and active downloads.

The matrix covered Kavita roots including a duplicate container, issues, a custom scope with duplicate and foreign IDs, and Grimmory. It crossed empty and Adventure filters with Last Read, Title and Pages. Queries were `h`, `hou`, `house`, `lake ho`, `house volume 2`, `Kate Snow`, `café`, `еж`, `Ёж`, padded uppercase HOUSE, whitespace, `horror`, `zzz`, then empty. For example, the volume query found one issue and one Grimmory book in their respective views. Clearing restored 8 Kavita roots and 7 Grimmory books, or 5 and 4 filtered.

Kotlin `core/model/LibraryFilters.kt:121–190,442–506`, `feature/library/LibraryBrowseItems.kt:26–59` and `LibraryDerivedStateComputer.kt:101–142,153–207` agree with the tested sequence. No search field or rank was dropped. Exact or consecutive word-prefix matches imply all tokens occur in that field. Ordered scopes bypass ranking order. Blank queries restore the applicable sort. ASCII skips NFKC and locale machinery **but still lowercases**. I checked trim, blank, prefix, normalization and generated volume titles against HEAD (`CoreModel.swift:31–74`, `ComicVolumeNames.swift:4–23`, Kotlin `ComicVolumeNames.kt:8–30`).

| Cache | Key and exclusions verified |
|---|---|
| Source index and full result | `FeatureLibrary/LibraryDerivedStateComputer.swift:24–50,91–98,125–150` compares ordered libraries and items by value. Equal copies may reuse storage. Full LRU uses the entire input, including query and paging, with ordinary order-insensitive map/set equality as at HEAD. Count hashes still require equality. |
| Projection | Lines 158–210, 214–288 use the validated catalog, source, literal series keys, ordered scope, filters, sort, progress, ratings and all three download sets. Extra order checks cover progress, ratings and active IDs. Query and paging are excluded. Filtered rows, positional search entries and blank ordering live inside that projection. Context is rebuilt, paging returns source rows, and full availability is applied only to full results. I changed titles, authors, page counts, library title, progress, rating, download inputs, scope order and paging across calls. |
| Facets | Lines 51–69, 99–119 use catalog, source, series, scope, filters, local availability, statuses and pages. Query, sort, paging, ratings and raw timestamps are irrelevant once those inputs agree. Counts matched the HEAD tallies including duplicate spellings. See `core/model/LibraryFilterFacetCounts.kt:64–82` and `LibraryFilters.kt:255–328`. |
| Lists page and cells | `ListsScreenState.swift:51–66,105–168` uses immutable catalog identity, effective place and choices for the page. Cells add the reading card, trimmed literal query, effective fold and columns. Row width is fixed at one. Selection, scroll and cover lookup do not key cells. I compared the HEAD owner across card changes, queries, place choices, folds, server removal and selection. |
| Lists presentation | Catalog identity and the full lookup key the pass. Per literal list ID, order and ordered entries key sorted covers and first positions. Custom order defines reading order. Tile reuse also checks the entire list, finished count and four resolved cover items. Changing book six redid zero captions, changing book one redid one, neither rebuilt cells. Entry reorder, duplicate book/list IDs, progress, fallback to All and caption/fraction checks across list kinds matched HEAD. See `ListsCells.swift:66–110`, `ListsCellPresentation.swift:18–38`, `ListsBrowse.swift:314–395`, Kotlin `ListsCells.kt:102–167`, `ListsBrowse.kt:258–325`, `UserListBooks.kt:26–50,140–162`. |

**Storage and grouping.** `CoreModel/ModelStringCollections.swift:89–198` holds a string and hashes length and UTF-16 units directly. I saw no key array construction in the new storage path. The copied HEAD map/set matched for the literal café spellings in the storage fixture, repeated insert/remove, ordered values and iteration, noncommutative concatenation of duplicates, reversed equality/hash, copy isolation and throwing optional/default mutations. The existing uniqueness test also passed. I did not instrument heap allocations.

`LibrarySeriesRoots.swift:48–66`, `SeriesGrouping.swift:29–81`, `ItemMetadata.swift:118–131` and `FeatureLibrary/LibrarySourceIndex.swift:48–70` preserved direct roots before first-seen groups, issue order and complete containers in ten comparisons. Cases included mixed sources, supplied containers, reversed issues, blank first fields, date extrema, cover derivation and overlapping book/comic facets. Kotlin `DomainModels.kt:138–161` excludes containers in the key and checks membership by that key. `LibrarySeriesRoots.kt:71–97`, `SeriesGrouping.kt:19–53`, `ItemMetadata.kt:56–100` and `LibrarySourceIndex.kt:67–95` support those results.

**Pending and effect order.** The input actor compares the ordered item array by value and retains first offsets and sources (`PendingProgressObservation.swift:118–136`, `PendingCatalog.swift:9–52`). The distinct key includes pending keys, resolvable membership, reachability, progress, journal, hydration and held IDs. It omits catalog metadata, selection and retained overlays. Equal and renamed snapshots during a window left one timer and the already scheduled title intact. The next progress change used the rename. After removal, selection won over retention. Switching selection restored the retained book. Clearing progress then making it dirty again produced a gone item, demonstrating pruning. Thirty indexed summaries matched the complete merged-array path across duplicates, selection, journals, sessions and completeness.

A page at +1,499 ms restarted the window. No callback ran after another 1,499 ms. At +1,500 the trace was two main-actor state reads, summary with the second selection, eligibility decision, then a gated push in catalog, selected, retained order. This matches `app/AppPendingProgressFlushCoordinator.kt:75–120,239–267` and `AppPendingRemoteSync.kt:93–155`. Swift `AppPendingProgressFlushCoordinator.swift:78–103,133–143` still isolates mutations and callbacks on MainActor. Explicit flush builds its own index. If the selected reader book has left a 19,999-item catalog, both reads can still scan UI items (`AppUiStateSelection.swift:49–54`). The same collect interval then measured **37.08 wall / 27.97 CPU**. The retained title was correct.

No new shared mutable work crossed actors in the diff. The input actor constructs an immutable index. Quick and full computation still share the existing mutex. Scheduling and the generation check in `AppLibraryPendingRecompute.swift:40–78` are unchanged.

## Benchmarks and test accounting

The three launch fixtures had identical checksums. All six timed tests skipped without the flag and ran with `YABAI_BENCHMARKS=1`. I checked the timers and separate wall/thread CPU medians against the report. The following are my opt-in results.

| Timed operation | Wall / CPU, ms |
|---|---:|
| Warm Search, Kavita / Grimmory | 7.32 / 7.27 and 10.15 / 9.95 |
| Lists fresh / unchanged | 3.67 / 3.44 and 0.47 / 0.47 |
| Indexed pending page | 0.060 / 0.061 |
| Source index | 218.76 / 213.34 |
| Quick cold / warm | 500.57 / 446.45 and 0.056 / 0.057 |
| First synchronous publication | 367.70 / 361.73 |

Search includes synchronous publication and scheduling. Pending starts at the first state read after key setup and trimming, ends at the decision, and excludes debounce and I/O. Lists times a fresh host and a retained host after disappearance, with data already prepared. Launch excludes snapshot preparation, actor wait, deferred enrichment and rendering. The CPU guards and 90-second wall limits passed. They do not enforce phone or Release goals.

**0 new Kotlin tests in scope, 0 to port, 0 faithfully ported, 0 weakened, 0 missing or skipped.** The coder added seven ordinary Swift tests and three gated tests. The only tracked test edit seeds the owner harness. I ran and deleted 15 scratch tests across five targets. My sole remaining file is `ios/reviews/main-thread-recomputes.md`.

## Commands and final lines

Each filter below used `scripts/kit-test.sh --disable-automatic-resolution --filter`. All except the combined ordinary run and the last YabaiApp retry used `--no-parallel`. I enabled the flag only for the opt-in row. The scratch rows list successful runs after correcting compilation errors in the temporary copies.

```text
'LaunchBenchmarkTests|RecomputeBenchmarkTests|ListsBenchmarkTests' (unset, all six skipped)
✔ Test run with 1 test in 1 suite passed after 0.001 seconds.
✔ Test run with 2 tests in 1 suite passed after 0.001 seconds.
✔ Test run with 3 tests in 2 suites passed after 0.001 seconds.
'LaunchBenchmarkTests|RecomputeBenchmarkTests|ListsBenchmarkTests' (YABAI_BENCHMARKS=1)
✔ Test run with 1 test in 1 suite passed after 1.051 seconds.
✔ Test run with 2 tests in 1 suite passed after 2.872 seconds.
✔ Test run with 3 tests in 2 suites passed after 10.803 seconds.
'Review67Core|Review67Library'
✔ Test run with 1 test in 1 suite passed after 1.014 seconds.
✔ Test run with 2 tests in 1 suite passed after 0.004 seconds.
Review67Host
✔ Test run with 1 test in 1 suite passed after 6.194 seconds.
Review67Lists
✔ Test run with 2 tests in 1 suite passed after 4.898 seconds.
'Review67Pending|Review67Search'
✔ Test run with 4 tests in 2 suites passed after 5.619 seconds.
'Review67Breakdown|Review67Cover'
✔ Test run with 1 test in 1 suite passed after 5.450 seconds.
✔ Test run with 1 test in 1 suite passed after 8.332 seconds.
'Review67Extra|Review67Tiles'
✔ Test run with 1 test in 1 suite passed after 0.013 seconds.
✔ Test run with 2 tests in 1 suite passed after 0.552 seconds.
'CoreModelTests|FeatureLibraryTests|FeatureListsTests|AppCoreTests|YabaiAppTests|AppIntegrationTests'
✘ Test run with 83 tests in 14 suites failed after 12.820 seconds with 1 issue.
✔ Test run with 107 tests in 22 suites passed after 0.658 seconds.
✔ Test run with 373 tests in 71 suites passed after 4.572 seconds.
✔ Test run with 180 tests in 60 suites passed after 10.065 seconds.
✔ Test run with 107 tests in 6 suites passed after 1.912 seconds.
✘ Test run with 528 tests in 86 suites failed after 1.366 seconds with 1 issue.
'YabaiAppTests|AppCoreTests'
✔ Test run with 83 tests in 14 suites passed after 10.639 seconds.
✔ Test run with 528 tests in 86 suites passed after 3.643 seconds.
YabaiAppTests
✔ Test run with 83 tests in 14 suites passed after 4.737 seconds.
git diff --check HEAD -- .
(no output)
```

The first combined run timed out waiting for the new list at `AppListsHostsTests.swift:632` and failed `current != old` at `DownloadedRemoteComicPageSourceTest.swift:170`. Both passed unchanged serially. The Lists test also passed in the parallel target retry. The archive failure is documented at `../IOS_PORT_PLAN.md:2782`. I could not establish the cause of the Lists failure. The ordinary filters included the six benchmark skips, two device checks, two Kotlin scanner checks and three Android archive-cache cases.

## Limits and plan

I did not run Android, the unfiltered suite, simulator, Release, or the user's device. I did not measure rapid typing against a contending worker, actual shelf sizes, rendering or memory high-water marks. No new iOS-only API or design change.

For `../IOS_PORT_PLAN.md` line 67, correct the debounce assumption, record Search parity, warm reuse, indexed ordinary page turns and reduced launch work. Keep Lists open for equal-data publication and all-list preview costs. Verify the 300 ms Release launch goal separately. On line 73 profile the first broad key, first Lists open and subsequent data publications separately, and check page turns on the phone.
