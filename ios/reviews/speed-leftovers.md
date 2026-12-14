# Slice 76 review — speed leftovers

**Request changes for the last scroll save.** Closing All books during the last layout of a reverse scroll lost the first visible row and its offset in three paired Mac runs. I found no missed reader update from the split observation, stale selection, or change in the cover delivery order or marquee pass in the cases below.

I compared the working diff against `eaa967d3`, the untracked tracker and tests, [the implementation report](speed-leftovers-swift.md) and [walkthrough findings 6–8](phone-walkthrough-2.md). I excluded the W12 measurement file. Swift paths start in `YabaiKit/Sources/`, tests in `YabaiKit/Tests/`. Android paths use the module and filename. I ran Swift and read Kotlin.

## P2 — Leaving before the main queue drains can save the wrong row (ran three times)

**Input.** I mounted the actual screen and a scratch copy of the HEAD screen in separate 393 × 700 Mac hosts. Each had 120 Kavita issues, Small, three columns, a heading and no shelf. I recorded every `onScrollPositionChanged`. I moved the native clip view down through 250, 480, 740, 1000, 1300 and 1600 points, allowing layout between steps. I then reversed to 1320, forced layout, and either kept the window mounted or removed its content immediately, before yielding. The table shows only the final step. Positions are index/offset at 1×.

| Version | On return from layout | After 350 ms, still mounted | After 350 ms, closed immediately |
|---|---|---|---|
| HEAD | 19/0 → 16/126 | 16/126, visible 16–27 | 16/126, visible 16–27 |
| Slice 76 | 19/0 | 16/126, visible 16–27 | **19/0, visible 19–27** |

**Android.** `feature/library/LibraryScreen.kt:509–533` observes the grid's first visible index and offset together after any pending restore. `app/AppReaderCoordinator.kt:274–284` stores the last distinct position for that context. A grid reporting 16/126 supplies 16/126. I did not simulate the Mac offset on Android.

**Swift.** HEAD `FeatureLibrary/LibraryScreen.swift:196–212` applied the new frame preference in the layout pass. Now `LibraryScreen.swift:164–178` reports the new offset and phase against the previous frame array. `LibraryViewportTracker.swift:60–73,76–91` updates the row map immediately but sorts and reports on the next main-queue turn. Disappearance clears the weak screen first. The queued correction then has no recipient. The intermediate 19/0 existed at HEAD too. The regression is that it becomes the **last** save. `LibraryScreenState.swift:444–461` delivers that position and updates the paging anchor. `YabaiApp/LibraryScreenBinding.swift:106–111` forwards the position to `AppCore/AppReaderCoordinator.swift:74–84`, which returns the last write on reopen.

A second probe mounted real `LibraryMeasure` rows, changed the first mounted row on reversal and sent the idle phase at 2×. With the screen attached, the final two callbacks were 19/0 → 16/300. Detaching before the batch left 19/0. This isolates the callback ordering. The paired screen result above needed no manual tracker calls.

**Suggested fix and test.** Process a pending row change and the latest geometry as one viewport. Preserve the final valid measurement for the departing screen before unregistering its rows, and prevent a queued batch from writing into another context. Add a mounted reversal test that removes the screen in the same turn and compares the saved position with the still-mounted control. Waiting for the desired position before removing the screen hides this failure.

## Observation and selection

`AppCore/AppStatePublication.swift:10–20,55–76` has one live value. For unequal states the full key fires. The route key stays quiet only for a valid reader without a completion sheet when all fields except raw progress, journal and pending summary match (`AppUiState.swift:210–284`). Both flows keep their original publication paths and route saving still runs. I tracked each key afresh for each edit and checked the full flow and route value. Each of the three updates alone reached the full observer. Notice insertion/removal, list context, completion, journal changes during completion, book switch, metadata replacement, stored session loss, fallback change, losing the selected book, display progress and exit reached both. The separate frame test tracked grid, tile, shelf actions and selection, including catch-up at exit.

| Narrow read | What consumes it and when it catches up |
|---|---|
| `YabaiApp/YabaiRoot.swift:15` | Ready theme only. Theme changes pass the comparison. Startup still uses the bootstrap theme. Android `app/UnifiedReaderRoute.kt:151–159`. |
| `UnifiedReaderRoute.swift:64–99,141–142` | Source start, reader/shell, sessions, refresh eligibility, Finished and the frame update. Completion opens with the current journal and list order. While it is open even journal-only changes publish. `ReaderFinishedHost.swift:12–37,79–96` retains the same book's draft. Android `UnifiedReaderRoute.kt:159–217,234–270` and `ReaderFinishedHost.kt:30–46,96–116`. |
| `UnifiedReaderScaffold.swift:55–83,115–151,169–223` | Tab, reader dismissal, coverage, sort inputs, search and cover styling use fields that still notify. Only the covered library copy can lag on the three excluded fields. The reading card and In progress use committed display progress and shelves. The journal estimate refreshes on exit. The recompute test showed 35% immediately on return, then 80% after the worker finished. This is the retained presentation in both `AppCore/AppLibraryStateRecomputeCoordinator.swift:68–97` and `app/AppLibraryStateRecomputeCoordinator.kt:120–167`. |
| `LibraryTopBar.swift:10–23,55–80` | Source menu, search and connectivity use current connection and selection fields. The download indicator reads its own snapshot. Pending sync is shown by `SettingsRoute.swift:97–116` on the full key. Sync failure toasts use the separately compared notice in `UnifiedReaderScaffold.swift:138–144`. Android `UnifiedReaderScaffold.kt:364–369,828` and `UnifiedReaderRoute.kt:259–268`. |
| `ReaderDestination.swift:12–55` | Presentation, item, open mode and download status still notify. A changed book ID changes the visit key in `FeatureReaderCore/ReaderHost+Views.swift:52–70`. Page and progress displays use reader state, including `ComicsReaderScreenState.swift:62,154`, `PdfReaderScreenState.swift:120–135,162–186` and `EpubReaderScreenState.swift:186–190`. Android `UnifiedReaderRoute.kt:172–214` also passes the selected item and actions. Series/list next still use the coordinator and current context. |
| `AppJournalWarmup.swift:11–47` | Only the shell, hydration and collection gates narrowed. The full journal subscription stops during reading. Session writes continue through `AppCore/AppOwnerStartup.swift:74–94`. `JournalHost` at lines 59–84 reads the live lightweight snapshot until the full stream is ready. Android `UnifiedReaderScaffold.kt:369,543–562`. |

**Lists and restore.** `AppListEffects.swift:60–122` still observes the full value, updates the reader context and saved order, and refreshes the home card when the shell returns. Compare `app/AppReaderListContextSaver.kt:18–39`. `LibrarySceneStorage.swift:35–81` restores on hydration and matching context. `AppCore/AppActiveRouteStateBridge.swift:5–36` and `app/AppActiveRouteStateBridge.kt:8–56` retain the reader fallback until a matching catalog item is available. The restore tests covered missing catalog, replacement metadata, mismatched format and the first reader after restoration.

**Selection.** I compared against a fresh first-match lookup and a rebuilt state after swaps, insertion of a duplicate, ID edits, reversal, removal, replacement, fallback edits and clearing selection. Copies remained independent, equal values had equal hashes, and the supplied literal UTF-16 case passed. `AppCore/AppUiState.swift:17–44,207,287–342` derives a value index and omits it from hashing and equality. `AppUiStateSelection.swift:49–59` reads the fallback live only on a catalog miss, as in `app/AppUiState.kt:159–162`. For `FeatureLibrary/LibraryScreenState.swift:236–246,362–369` I compared 16 combinations against HEAD's filtered union, including downloading, a view-only book, absent IDs, select-any and a loaded page. Eligibility uses IDs throughout. See `feature/library/LibraryScreen.kt:348–360` and `app/UnifiedReaderScaffold.kt:207–224`.

## Grid, covers and marquee

**Grid and chrome (ran).** The comparison used the HEAD view and tracker with the current screen state, alongside the production view. I compared the old computed visibility separately. Across 520 combinations of one to four columns, one or two leading blocks, indices 0–12 and offsets 0, 1, 239, 240 and 290, the stored Bool agreed with `shouldShowLibraryBackToTop` (`FeatureLibrary/LibraryNavigationControls.swift:22–31`, Android `feature/library/LibraryNavigationControls.kt:213–225`). The 80-item animation cutoff is unchanged. The grid and tiles take no direct dependency on position, direction or visible indices. The non-observable tracker handles intersections and sorts on batch changes. The remaining observed chrome inputs are threshold flags and the rail letter. The paging tests exercised invalidation at the anchor, placeholders, jumping and eviction.

- With both screens left mounted, the 11 sampled positions from y=20 through 3100 and back to 0 agreed on first row, offset, visible indices, direction of travel by position, header visibility and rail letter, with and without a series header. At y=3100 the ordinary grid reported 40/110, visible 40–51. At y=740 on the way back both settled at 10/0. Native clip moves kept the phase idle. I exercised moving and idle explicitly in the tracker and cover probes.
- Both restored 31/24 and reselected to 0/0. HEAD also emitted a transient 0/0 before 22/198 → 31/24. The new view began at 22/198. The supplied second jump reached 43/24. For a 96 → 176 column-size change at the top, the new screen reported [0,1,2]. The HEAD preference retained [0,1,2,4,6,8] even after shrinking to three books in the ordinary grid. The first removal assertion failed on that HEAD control. I retained the no-removed-index assertion on the working screen, where it passed. This is a visible-index difference from HEAD in the direction of the current layout. Android uses the current layout's visible slots (`LibraryVisibleCoverPrefetcher.kt:49–56`).
- **Existing Mac rail behavior.** With 60 Akira and 60 Batman issues, tapping through the B jump handler requested 61. Both mounted screens landed at 52/182 with B visible and A still active. Android `LibraryScreen.kt:867–874` requests the leading count plus the section start. Swift `LibraryScreenState.swift:482–496` requests the same index and `LibraryScreen.swift:181–204` targets its native ID. The Mac result establishes agreement with HEAD only. Check actual phone alignment.
- **Existing Mac series behavior.** I mounted both series pages with 80 issues and scrolled to y=500. Both showed “Akira” in the bar at 3/172. The first scratch assertion expecting the animated button to return to the header timed out. In the paired run both versions stayed at 3/172 after calling `backToTop()` as soon as the bar title appeared. The new page initially reported visible indices 3–8, then 3–14 after the batch. HEAD already had 3–14. The separate edge command used for tab reselect returned both to 0/0 with the header visible and the bar title hidden. See `FeatureLibrary/LibrarySeriesPage.swift:24,79–107`, `LibraryScreen.swift:188–204` and Android `feature/library/LibraryScreen.kt:897–905`, which requests item zero.

**Cover delivery (ran).** In both mounted versions, I sent moving windows starting at 14 and 18, then 26 → 24 and stopped at 24. The six-slot window delivered 22,23 at size 96 and 20–23 at size 176, then 24–29 in order at idle for both sizes. A separate reversal during the stagger delivered 10, cancelled 11 and delivered 3–7 at rest. First deliveries were about 98 ms moving and 53 ms idle. The configured delays remain 96/48 ms and the staggers 32/16 ms. The supplied backward, version and generation tests passed. `FeatureLibrary/LibraryVisibleCoverPrefetcher+Views.swift:34–58,65–84` now resolves keys after waiting. HEAD and Android `feature/library/LibraryVisibleCoverPrefetcher.kt:37–96,105–150` resolve them before waiting. Superseded windows can therefore skip provider calls. The same ordered, versioned, deduplicated targets reached the callback in these tests. The task still changes with phase, input, page revision and generation.

**Marquee (ran).** Android `feature/library/LibraryCoverActionCard.kt:161–166,190–194` uses one pass for titles of at least 32 UTF-16 units. `FeatureLibrary/LibraryCoverActionCard.swift:21–35,62–93,97–143` retains HEAD's overflow check, 1.2 s wait, 30 pt/s travel over text width plus one third of the slot, then the one-line resting label. The animation offsets the grouped pair. The existing mounted test observed one finish with no restart. The supplied strip probe observed no body reevaluation during twelve display updates.

- For “Akira Volume 12 • The Last Battle of Neo Tokyo” at 110 pt, mounted HEAD and working cards had identical initial bytes on the 1× Mac in Graphite and Paper. Moving samples differed. Interrupting with the coverage gate, background, horizontal exit or vertical exit restored the initial bytes on return, stayed still through the next 400 ms and started another pass. I also ran the frame's sheet/tab gate test.
- I rendered the same two-copy strip with and without grouping at 2× and 3×, in both themes, at x=0, −15, −15.25 and −90. All 16 nonempty bitmap pairs matched byte for byte. This checks static clipping, edges and colour in ImageRenderer. Actual phone compositing and moving sharpness remain unverified.

## Tests and measurements

This was a Swift performance change. No new Kotlin cases were assigned. **0 newly ported, 0 weakened, 0 dropped or skipped for porting.** No tracked test changed. The diff adds seven ordinary Swift tests and one gated benchmark. The four temporary review files are excluded from those counts.

`YabaiAppTests/SelectionBenchmarkTests.swift:7–32` skips unless `YABAI_BENCHMARKS=1`. I saw it skip and ran it enabled. `YabaiAppTests/LaunchCatalog.swift:7–74` builds 20,000 items ending in a Grimmory EPUB. The initial lookup and matching fallback are set before timing. Each of three iterations writes raw progress, times the two getters independently and checks the values outside both intervals. The separate wall and thread CPU medians use 90 s and 5 ms limits. The existing before/after logs match the report. My warm medians in microseconds were 3.25 wall / 3.666 CPU for `selectedItem` and 6.458 / 6.75 for `isReading`. They exclude catalog installation, ID changes, publication, rendering and the rest of a page turn.

## Verification and limits

I ran `git diff HEAD -- .`, `git show HEAD:ios/YabaiKit/Sources/FeatureLibrary/<file>`, `git status --short -- .` and `git diff --check HEAD -- .` (clean whitespace check). Only `ios/reviews/speed-leftovers.md` remains from my review. I removed the temporary AppCore and FeatureLibrary probes and both HEAD view copies. No production changes.

All test commands used `scripts/kit-test.sh --disable-automatic-resolution --filter '<pattern>' --no-parallel`. Selected final lines follow. The paired probes logged both outcomes, so a passing run can include the reproduced lost save. One combined run timed out at `YabaiAppTests/AppListsHostsTests.swift:632` waiting for a newly created list. The unchanged AppFrame and Lists filters passed together on retry with `--skip-build`. I could not tie that timeout to this diff.

```text
YABAI_BENCHMARKS=1
Review76.(eligibility|pixels|flingAndStop)|LibraryViewportTests|LibraryMountedReselectionTests|LibraryCoverPrefetchSmokeTest|LibraryCoverActionCardMarqueeTest|SelectionBenchmarkTests
✔ Test run with 1 test in 1 suite passed after 0.234 seconds.
✔ Test run with 15 tests in 5 suites passed after 25.226 seconds.

Default environment
Review76Publication|SelectionBenchmarkTests|LibraryObservationTests|ReaderRouteObservationTests
➜ Suite SelectionBenchmarkTests skipped.
✔ Test run with 3 tests in 2 suites passed after 0.380 seconds.
✔ Test run with 3 tests in 2 suites passed after 0.101 seconds.

Review76.lastReport|AppFrameTests|AppReaderCoordinatorAddedTest|AppLibraryStateRecomputeCoordinatorTest|AppListsHostsTests|AppActiveRouteStateBridgeTest|LibraryGridPagingWindowAddedTests|LibraryVisibleCoverPrefetcherTest|LibraryScreenPerformanceTests|LibraryNavigationControlsTest|AppPendingProgressFlushCoordinatorTest
✘ Test run with 43 tests in 4 suites failed after 19.332 seconds with 1 issue.
✔ Test run with 17 tests in 5 suites passed after 6.850 seconds.
✔ Test run with 55 tests in 3 suites passed after 0.219 seconds.

AppListsHostsTests|AppFrameTests  --skip-build
✔ Test run with 43 tests in 4 suites passed after 12.879 seconds.

Review76.(scaleRaster|adjacentCallbacks|mountedPrefetch|lastReport|thresholds)|AppActiveRouteStoreAddedTest
✔ Test run with 5 tests in 1 suite passed after 14.563 seconds.
✔ Test run with 8 tests in 1 suite passed after 0.169 seconds.

Review76Publication|Review76.seriesPage|LibraryScreens3Round2Tests|ReaderRouteObservationTests|LibraryObservationTests|Review76.paired
✔ Test run with 2 tests in 1 suite passed after 0.696 seconds.
✘ Test run with 5 tests in 2 suites failed after 30.831 seconds with 1 issue.
✔ Test run with 4 tests in 1 suite passed after 0.070 seconds.
✔ Test run with 3 tests in 2 suites passed after 0.161 seconds.

Review76.seriesPage|Review76.lastReport|LibraryScreens3Round2Tests  (paired button and edge controls)
✔ Test run with 5 tests in 2 suites passed after 11.529 seconds.
✔ Test run with 4 tests in 1 suite passed after 0.030 seconds.
```

**What remains unverified.** No Android execution, full suite, simulator, device, Release profiling or iOS-only API testing. I used state changes to model sign-out and catalog loss, without a live server. Reader page rendering, interactive navigation timing and scene restoration on the phone were traced through source and owner tests. The Mac tests cannot establish actual fling phase timing, AttributeGraph cost, GPU compositing, hitches or page-turn CPU. Check the rail and series button on the simulator as well as a quick departure during reverse scrolling.

**Suggested plan entry.** Keep slice 76 open. Fix and regression-test the last viewport save, then record the seeded before/after scroll, reader and marquee measurements for walkthrough findings 6–8. No design-system change requested.
