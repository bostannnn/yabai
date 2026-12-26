# Independent review of Library views and Finished on iPhone

Compared the iOS working tree, including new files, with Kotlin `a1710b63..1fa7a460`. Swift source paths below start in `YabaiKit/Sources`. Kotlin filenames refer to the app, core model, library and lists modules. I ran Swift probes on the Mac and read the corresponding Kotlin. **Shared** marks a conflict between the requested behavior and both implementations.

## Findings

### P1 · A hidden library silently limits In progress and saved lists · Shared

Hide Library in Settings, keep Status visible, then pick Shelf 1 in the Kavita heading. Have one book in progress in each of two libraries. In Filters, pick In progress. Swift shows **In progress 1 of 2** with zero chips and a zero badge. The missing book belongs to Shelf 2. Status took over the heading, and the still-active library is absent from both the chip row and the sheet. Before picking Status, even Clear all is absent. Save as list carries the hidden library into the rules. Picking All in the menu clears both.

**Ran** the choice, status toggle, derived grid, sheet state and chip count. **Read** the save path. Swift `CoreModel/LibraryView.swift:49–56`, `FeatureLibrary/LibraryFilterSheetModel.swift:174–180`, `LibraryAppliedFilters.swift:24–28`, `LibraryFilterRow.swift:6–11`, `LibraryFilterSheet.swift:135`, `LibraryFilterSheetHost.swift:20–22` and `CoreModel/ListRules.swift:466–477`. Kotlin also preserves the library, promotes Status and counts only visible panels in `LibraryView.kt:44–54`, `LibraryFilterSheetModel.kt:121–127`, `LibraryFilterRow.kt:72–74`, `LibraryFilterSheet.kt:347–360` and `ListRules.kt:376–385`. Keep a displaced selection visible and removable, including in the rule summary.

### P2 · Opening a finished series can show an empty grid · Shared

Choose In progress on Kavita, go to Lists → Finished and tap Star Courier. Swift opens the series with **four source issues and zero visible issues**. The series inherits the home filter, so every read issue is rejected. The empty state offers “Show all titles”, which clears the home filter too. Clearing it restored “4 issues · 4 read”. Consider scoping the list jump to the full series and restoring the home view on Back.

**Ran** the two owner calls used by the tap in a temporary app graph. **Read** the empty-state copy. Swift `YabaiApp/ListsRoute.swift:48–51`, `AppCore/AppReaderOpening.swift:60–71`, `FeatureLibrary/LibraryDerivedStateComputer.swift:219–223`, `LibraryPagingRecovery.swift:70–77`. Kotlin also keeps the source filters in `UnifiedReaderScaffold.kt:611–614`, `AppReaderCoordinator.kt:51–67,85–96` and `LibraryDerivedStateComputer.kt:109–123`. `YabaiKit/Tests/AppCoreTests/AppListsCatalogDataTest.swift:66–96` stops at the callback. `YabaiUITests/LoopLibraryViewTests.swift:112–136` resets to All first. Both checks can pass with the fault.

### P2 · The menu reports partial totals and disables valid choices while loading · Shared

Open the menu before hydration completes. **Ran** the derived state and screen with a cold scope containing one just-opened book, then all four books. The heading withheld its count, but All books showed 1 and In progress was disabled at 0. After hydration those rows showed 4 and 2, and both library rows appeared. The cache refreshed. The premature values came from the partial pool.

Swift `AppCore/AppLibraryDerivedStateBinding.swift:5–19`, `YabaiApp/LibraryScreenBinding.swift:70–75`, `FeatureLibrary/LibraryScreenState.swift:215–229` and `LibraryGridHeading.swift:80–89`. Kotlin also gates only the heading totals in `LibraryRoute.kt:285–293` and `LibraryScreen.kt:768–774`. `LibraryGridHeading.kt:51–52,95–106` describes unknown counts but accepts the partial map. Gate choice counts and zero-based disabling on the same readiness signal. `YabaiKit/Tests/FeatureLibraryTests/LibraryGridHeadingTest.swift:51–52` supplies an empty map, bypassing the real counter.

### P2 · A library that empties during sync loses its selected row · Shared

Select Shelf 2 in a two-library Kavita catalog. Remove its last title while Shelf 1 remains populated. **Ran** successive derived and screen updates. Swift shows **Shelf 2 0**, no chip and no checked menu row. Both library choices disappear. Remove the library record too and the heading shows its internal ID, `2` in the probe. All books still recovers the grid.

Swift `CoreModel/LibraryView.swift:39–55,93–103` counts only populated libraries, and `FeatureLibrary/LibraryGridHeading.swift:63,80–89` resolves the retained filter independently. Kotlin has the same split in `LibraryView.kt:36–53,82–100` and `LibraryGridHeading.kt:95–106,125`. Keep a selected, empty library in the choices while its record exists. Define a fallback when the library disappears.

### P2 · An unchanged Finished page rebuilds every book on the main actor · Swift

Open Finished with 10,000 finished books out of 20,000, then send an unrelated route update. Swift sorts, maps and copies progress for all 10,000 entries before comparing the new array to the old one. **Ran** those two operations three times per run on the main actor in a Mac debug build. Across three runs, sorting and mapping took 24–37 ms, comparison took 57–81 ms and the page revision stayed at 1. The probe timed only these operations. With Filters open, each update also rebuilds both facet sets. The page path predates this change. Finished now sends a catalog-sized list through it.

Swift `YabaiApp/UnifiedReaderScaffold.swift:142–146`, `YabaiApp/ListsRoute.swift:115–161,216–223`, `FeatureLists/UserListBooks.swift:56–85`, `UserListPageState.swift:103–110`, `ListPageFilters.swift:13–22`. Kotlin reuses books and facets when their inputs match in `ListsRoute.kt:286,306–309` and `UserListPage.kt:181–198`. Reuse the page projection by list, lookup and progress identity before sorting, and cache open facets by their own inputs.

### P3 · Search sorts Finished ahead of other matches · Shared

Create Winter fiction and finish a book. Search for `i` in All and in Your lists. **Ran** both searches. Both return **Finished, Winter fiction**. Swift `FeatureLists/ListsBrowse.swift:290–292,323–340` and `ListsCells.swift:105–109` use a separate alphabetical search sort. Kotlin does the same in `ListsBrowse.kt:231–234,265–276`. The review brief asks for Finished last in search too. Apply the same final partition to matching lists if that rule governs search.

### P3 · In Covers, Finished lands inside the last letter group · Swift

In Your lists choose Name and Covers with three columns, Want to read, Winter fiction and Finished. **Ran** the cell builder and row packer. Swift emits W followed by a single row containing all three tiles. The model correctly gives Finished a separate unlettered group, but flattening and reinserting only named headings loses that boundary. Preserve it when packing the phone grid.

Swift `FeatureLists/ListsBrowse.swift:265–273`, `ListsCells.swift:136–144`, `ListsCellPresentation.swift:43–63`, `ListsScreenState.swift:177–178,293–307`. Kotlin keeps the unlettered group in `ListsBrowse.kt:203–211` and adds no letter headings in Covers in `ListsCells.kt:173–185`. The model-only tests at `ListsBrowseTest.kt:130–136` and `YabaiKit/Tests/FeatureListsTests/ListsBrowseTest.swift:240–245` cannot catch this.

### P3 · An older walk opens the wrong Finished · Swift test

With Winter reading folded after all its books have been read, run `openWinterComic`. **Read only.** `YabaiUITests/LoopJournalListsWalkthrough.swift:365–373` looks for “Finished” to expand the fold. That button now opens the automatic list, leaving “Winter reading” out of reach. Swift `FeatureLists/ListsParts+Views.swift:159–163` and Kotlin `ListsParts.kt:314–319` both label the fold “Read through”. Update only this fold lookup. The identically named shelf at line 324 is a separate control.

### P3 · The large-text relaunch can stop the walk before Grimmory · Swift test

**Read only.** The simulator observation recorded separately in `reviews/loop-library-menu-fix-brief.md:40–42` says the large-text tab exposes “Library” without its identifier. `YabaiUITests/LoopLibraryViewTests.swift:35–46,147–157` always waits for `loop-dock-library` and stops on failure. That loses both remaining captures. The native tab declares both the label and identifier in `YabaiUI/AppTabBar.swift:98–110,128–132`. Use the label as a fallback. Kotlin `LoopCatalogTest.kt:231–266` mounts the grid directly and has no tab lookup. I did not independently run the simulator.

## What checked out

- I found no remaining Swift status predicate where the changed Kotlin uses `readingStatus`. Just opened and page 1 of 8 are Not started, an unmarked 99.95% is Finished, and an otherwise untouched series with one just-opened issue is Not started. The separately computed tag count matched the two in-progress books. Kavita counts root series in the menu and individual issues on shelves and in smart lists.
- The heading words, populated counts, view replacement, same-row no-op, scroll restoration, search, smart-list mode, manual add mode, empty catalog and ordinary Clear all follow Kotlin. The presenter wraps both heading layouts. The code sets the heading label, count, hint and header/button traits, plus row selection and disabled state.
- **HeadingKey counterexample, ran.** Reversing the insertion order of two library counts with equal lowercase names (`Comics`, `COMICS`) left the cached order unchanged. A fresh heading reversed them. Map equality ignores order and the title sort preserves ties (`LibraryScreenState.swift:202–225`, `LibraryGridHeading.swift:81–84`, `LibraryGridHeading.kt:96–98`). Both production counters sort IDs first. I found no production path to that permutation or missing key input for normal progress, download, source, title or mode changes.
- Finished groups fully read comics by source and series, uses the latest issue time, preserves ties, handles undated reads and single issues, and keeps ordinary books separate. Stars use rated issues and refresh on an open page. The three fold settings, ordinary sorts, visibility, pinning and page narrowing follow Kotlin. Updating the open page to zero entries produced its empty copy.
- For the same 20,000 books, one cold `finishedBooks` call cost 69–101 ms and `countLibraryViews` cost 41–58 ms in Mac debug runs. Swift updates ordered map entries inside the loop (`CoreModel/LibraryView.swift:90–103`), Kotlin uses integer counters (`LibraryView.kt:82–100`). The first uncached Lists result can run synchronously. Refresh uses a concurrent task. Facets are cached, and stars are calculated only for open Finished when catalog identity or journal entries change. I found no per-frame catalog scan in the heading.
- **Walk.** A temporary app graph with the 48 remote records shaped like the seed gave Kavita 21 / 8 / 11 / 0, Harbour Press 20, Night Comics 1, Grimmory 24 / 8 / 15 / 0, the expected series ID, two books, one series and both star marks. Local was the only offline picker option. The current seeder and walk launch Grimmory in a fresh store (`YabaiApp/SyntheticLibrarySeeder.swift:85–91`, `LoopLibraryViewTests.swift:153–157`). This checks both sources but skips a live switch. The remaining normal-size selectors match by inspection.

## Tests and limits

All **34 changed Kotlin unit cases across 12 suites** have faithful Swift counterparts. I counted **0 weakened and 0 missing** among those cases. The two fixture writers remain Kotlin-only. Both new fixture files match Kotlin byte for byte. The two updated sets differ from HEAD only in `views`. The readers compare the full outputs for 123 view, 110 status, 383 filter and 49 facet-count cases. The separate Compose menu interaction has partial coverage in the iPhone walk. It checks UI effects in place of inspecting the filter object directly. The Compose search wait is platform-specific.

I ran the two requested diffs, fixture comparisons, `git diff --check HEAD -- .` (clean) and locked Mac tests. An initial scratch assertion used the display spelling of a tag. After correcting the probe to use the lowercase facet key, **166 tests passed across seven runs**, including four temporary probes. I removed all three probe files. The only file I added is this report.

```text
lockf -k /tmp/yabai-heavy.lock scripts/kit-test.sh --filter 'MenuReview|LibraryViewTest|LibraryViewFixtureTest|LibraryFiltersFixtureTest|LibraryFilterFacetCountsFixtureTest|LibraryGridHeadingTest|LibraryProgressTest|LibraryTileProgressTest|LibraryBrowseStateCoordinatorTest|LibraryDerivedStateComputerTest|FinishedBooksTest|LibraryCountsAgreeTest|ListsBrowseTest|SmartListsTest|UserListBooksTest|AppListsCatalogDataTest|LibraryReadingStatusFixtureTest|LibraryHeadingRenderAddedTests|LoopMenuRenderTest|LibraryShelfTabCountsTest|LibraryScrollRestoreTest|LibraryScreenPerformanceTests|LibraryParityAddedTest|LibraryScreens2SearchTagsAddedTests|AppListsRound1Test|ListsRouteAddedTest|ListsPageAndSheetsAddedTest|ListsScreenOwnersAddedTest' --no-parallel
✔ Suite ListsRouteAddedTest passed after 0.517 seconds.
✔ Test run with 13 tests in 3 suites passed after 0.607 seconds.
```

I did not run Kotlin, the full Mac package, the simulator seeder or XCTest. Mac renders covered a 375-point page at default and accessibility 3. Rotation, the largest text size, actual VoiceOver output, outside taps, popover lifetime across overlays, sync and navigation, theme transitions and device timings remain unverified. I did not assess the visual match to Loop.

**Suggested port-plan entry** — Independent slice 1 review complete. Keep the fix round and eight-capture iPhone walk open. Resolve the shared filter, loading, series and search cases before declaring parity with the brief.
