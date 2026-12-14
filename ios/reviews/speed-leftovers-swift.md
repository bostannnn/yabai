# Slice 76 — Speed leftovers

Baseline recorded before production edits, arm64 Mac, debug. Medians of three, wall / thread CPU in milliseconds.

| 20,000 items | Before | After |
|---|---:|---:|
| selectedItem | 161.798625 / 14.527209 | 0.002625 / 0.003209 |
| isReading | 167.369625 / 14.227500 | 0.004917 / 0.005125 |

`Tests/YabaiAppTests/SelectionBenchmarkTests.swift` uses that target’s copy of slice 66’s LaunchCatalog and LaunchTimer. The last of 20,000 items is the selected EPUB. A matching reader fallback is present. Setup includes the initial lookup. Each sample changes raw progress first, times one getter of each kind separately and verifies both results outside the timers. Bounds per getter are 90 s wall and 5 ms thread CPU. The pre-change run failed both CPU checks. Both passed after the change. The CPU timer encloses the wall timer, so its overhead matters for these microsecond samples. Descheduling was substantial on this machine. These are warm getter timings. Selecting a different ID or installing different catalog storage still costs one first-match search.

## 1. Files and invalidations

Paths below start in `YabaiKit/Sources` except the tests and this report, `ios/reviews/speed-leftovers-swift.md`.

### All books

- In slice 68, the root grid and equatable tiles already had **no direct read** of pixel offsets. Each tile and leading block contributed a GeometryReader and array preference through the lazy hierarchy. LibraryScrollTracking received that array and scroll geometry. LibraryViewportTracker filtered, sorted and mapped on each report. New `FeatureLibrary/LibraryViewportTracker.swift:15–104` uses onGeometryChange in the same content coordinate space. It registers mounted measurements, retains the last measurement for reappearance, batches layout callbacks and sorts once per changed batch. Each offset now makes one ordered intersection pass. Measuring individual cells preserves different heights, placeholder indices and exact restore targets. A single representative cell could lose a partially visible neighbour.
- `FeatureLibrary/LibraryScreen.swift:51,155–226,256–268,342–373` keeps native ScrollPosition in the modifier. The edge command still cancels a pending offset. Other commands still target the row ID then apply the saved pixel offset when the frame is available. The grid reads screen input, selection, effective badge context, page data and revision, and cover generation. A different page or a resolved cover can still change a tile.
- `FeatureLibrary/LibraryScreenState.swift:103–120,255–281,300,432–465,498` replaces precise position → back-to-top body with a threshold Bool, recomputed on column, leading count and position changes. The tap still uses the precise index for the 80-item animation cutoff. First index → rail is now active letter → rail, including alphabet and input replacement. Scrolled → phone bar and headerTitleVisible → series bar remain threshold changes. `FeatureLibrary/LibraryGridPagingWindow.swift:97` avoids redundant anchor writes. Refresh and eviction use that anchor. Grid slots read pages and counts, never the anchor.
- `LibraryScreenBinding.swift:106–111` → `AppViewModel.swift:137–151` → `AppReaderCoordinator.swift:74–85` still saves each distinct allowed position in the non-observable 64-context access-ordered map. Pending restore suppresses saves until release or user scrolling. Motion transitions and disposal still reach RemoteCoverController → VisibleLibraryCoverRegistry. Its scrolling bit and pending URIs are ObservationIgnored. Promotion at idle changes only affected entries’ resolvedUri. Frame generation is a separate reset signal. Neither callback writes AppUiState.
- Visible indices and direction previously rebuilt the prefetch view, restarted its task and resolved keys before the delay. `FeatureLibrary/LibraryVisibleCoverPrefetcher+Views.swift:28–87` observes a timestamp inside the task. Movement of the viewport deadline discards superseded requests before resolving keys. Phase, generation, input and page revision still replace the task. It retains the 96/48 ms moving/idle delays, 32/16 ms stagger, directional limits, versioned key deduplication and cancellation checks between emissions.

### Page turns

- `AppCore/AppUiState.swift:17–44,207–225` and `AppCore/AppUiStateSelection.swift:49–59` cache the first literal UTF-16 catalog match as an index, including misses. Array storage changes and selected ID changes refresh it. The fallback stays live and cannot shadow the catalog. The cache is omitted from equality and hashing. `YabaiApp/UnifiedReaderRoute.swift:14` checks existence without copying a catalog book. This also removes repeat scans from route saving in AppActiveRouteStateBridge.
- Reader session progress feeds PendingProgressObservation and the pending flush coordinator. AppOwnerStartup:74–94 publishes the pending summary and journal write snapshot. Catalog and refresh paths can replace raw progress. AppReaderCoordinator owns selection, completion and exit, plus the dirty-progress subscription. A normal turn does not need a new selection. AppLibraryStateRecomputeCoordinator:69–86 retains the committed grid and shelf presentation while reading.
- Previously every AppStatePublication.uiState change could wake the root theme, route, tab and reader bindings, journal subscription, scaffold sorting and marquee gates, and library bar. The route’s onChange called PhoneFrame.update → LibraryRoute.update → home.update and updateShelves. That replaced screen input, advanced revision and replaced shelf action context even for identical library content. Shelf menus then called canSelect, filtering all rendered items per card.
- `AppCore/AppStatePublication.swift:10–20,54–74` and `AppCore/AppViewModel.swift:24` give one current value two Observation keys. During a valid reader session with no completion sheet, changes confined to progressByItemId, journalSnapshot and pendingRemoteSyncSummary publish on the full key only. Every other field participates in the route comparison, including display progress, actual visible items, reader ID and fallback. The full flow, item flow and route saving are unchanged. Completion, exit and real input changes deliver current data. AppListEffects, JournalHost and Settings still observe full state for their own live data.
- The narrower reads are in `YabaiApp/YabaiRoot.swift:15`, `UnifiedReaderRoute.swift:64`, `UnifiedReaderScaffold.swift:55–82,116,135,149,215,223`, `LibraryTopBar.swift:57`, `ReaderDestination.swift:15–55` and `AppJournalWarmup.swift:23–25`. The frame also guards direct library updates. `FeatureLibrary/LibraryScreenState.swift:362` tests ID-based eligibility and membership directly, including the paged view’s separate selectable list.

### Kavita titles

`FeatureLibrary/LibraryCoverActionCard.swift:5–13,97–144` replaces TimelineView tick → strip layout and text drawing with a static two-copy drawing group and a single linear offset animation outside it. The existing measurement and visibility gates remain. At 32 UTF-16 units or more, only overflow moves, after 1.2 seconds, at 30 points/s for text width plus one third of the slot. The task settles to the truncated label and cancellation removes the pass. The horizontal and vertical intersections, scene phase and coverage gates give a fresh delay on return. `LibraryShelfItemsSheet+Views.swift:56,141` uses this card and its existing options/deletion gate. UnifiedReaderScaffold supplies tab, presentation and front-page visibility. Neither contains a second title timeline.

## 2. Kotlin scope

Existing Swift performance fixes only. Compared the contracts in LibraryScreen.kt, LibraryVisibleCoverPrefetcher.kt, LibraryCoverActionCard.kt and AppUiState.kt and the slice 68 findings for LibraryNavigationControls.kt, LibraryShelfItemsSheet.kt and UnifiedReaderScaffold.kt. No new Kotlin files assigned or left out. No Android execution, new dependencies or iOS-only APIs.

## 3. Tests

No new Kotlin tests in scope, zero ported and zero skipped for porting. Existing assertions unchanged. Added seven ordinary Swift tests and one gated benchmark.

- `Tests/AppCoreTests/ReaderRouteObservationTests.swift` tracks both keys on a real AppStatePublication. Progress, journal and pending changes still reach current state and the full flow. Changing selection and leaving the reader notify the route.
- `Tests/YabaiAppTests/LibraryObservationTests.swift` tracks grid inputs, LibraryGridCellModel, the shelf strip and its context actions, and selection through PhoneFrame. It drives actual scroll and cover callbacks. It verifies an item replacement and selection change still invalidate, exit catches up, and the lookup handles duplicate IDs, canonically equivalent spellings, in-place mutation, replacement, fallback changes and copied states.
- `Tests/FeatureLibraryTests/LibraryViewportTests.swift` checks threshold and same-letter observation, a reversing fling, mounted restoration to 31 and a jump to 43 (both offset 24), and a mounted strip body counter over twelve display updates. The previous timing, mounted delay, coverage, settle, cover generation and reselect checks remain intact.
- `Tests/YabaiAppTests/SelectionBenchmarkTests.swift` supplies the two measurements above.

## 4. Deviations, questions and simulator checks

No intentional user-visible change. The new prefetch path looks up keys after the delay so a superseded request performs no work. Scroll geometry is still processed per offset. Mounted row additions and removals are coalesced on the main queue. A series header change now updates a dedicated modifier in `FeatureLibrary/LibrarySeriesPage.swift:79–107`.

The call graph is a code audit. The Mac tests show observation boundaries, native restoration, fewer key resolutions and a stable strip body. They cannot establish AttributeGraph self time, Core Animation compositing or the cause of the phone’s CPU samples. Claude should compare these on the same seeded 20,000-book Release simulator.

- W9 scroll both directions, including after an idle period. Inspect SwiftUI body updates and scroll hitches, frame churn, URL and cache work on new cells, paging and placeholder jumps. Verify back-to-top, native tab reselect, restore offsets, column changes, header threshold, rail and final cover delivery after a fling.
- W12 turns with the reader near the catalog end. Check main-thread time, reader dismissal, updated progress and journal, selection changes, and whether list effects or offscreen Journal and Settings views still contribute. Compare accessibility work separately.
- Kavita switch and comic exit. Check glyph drawing and CPU while moving and at rest, readable raster quality, very long titles, one pass, the gap, fresh delay after horizontal and vertical exits, sheet or dialog dismissal, tab return and foregrounding. Include See all and shelf search.

No simulator, phone, Release, unfiltered suite or signing changes here. The pre-existing untracked W12 file was left alone.

## 5. Commands and final output

All runs used the supplied offline .build. No new Swift warnings. ZIPFoundation’s watchOS v4 manifest deprecation remains. The initial clean build also reported existing unnecessary try markers in DataGrimmoryTests. Ordinary filters skipped the gated benchmarks, two existing phone-only grid checks, three existing shelf checks with stale Kotlin text and three Android archive-cache checks.

```sh
YABAI_BENCHMARKS=1 scripts/kit-test.sh --disable-automatic-resolution --filter SelectionBenchmark --no-parallel
unset YABAI_BENCHMARKS
scripts/kit-test.sh --disable-automatic-resolution --filter 'LibraryViewportTests|ReaderRouteObservationTests|LibraryObservationTests|LibraryMountedReselectionTests|LibraryCoverPrefetchSmokeTest'
for name in FeatureLibraryTests FeatureLibraryShelvesTests AppCoreTests AppIntegrationTests YabaiAppTests
do
  scripts/kit-test.sh --disable-automatic-resolution --filter "$name"
done
YABAI_BENCHMARKS=1 scripts/kit-test.sh --disable-automatic-resolution --filter Benchmark --no-parallel
git diff --check
```

```text
Baseline with original production code
✘ Test run with 1 test in 1 suite failed after 2.640 seconds with 2 issues.
Focused tests
✔ Test run with 2 tests in 1 suite passed after 0.611 seconds.
✔ Test run with 9 tests in 3 suites passed after 21.472 seconds.
✔ Test run with 1 test in 1 suite passed after 0.149 seconds.
FeatureLibraryTests
✔ Suite LibraryMountedReselectionTests passed after 29.633 seconds.
✔ Test run with 387 tests in 74 suites passed after 29.635 seconds.
FeatureLibraryShelvesTests
✔ Suite LibraryShelfItemsBrowserAddedTests passed after 2.114 seconds.
✔ Test run with 72 tests in 15 suites passed after 2.114 seconds.
AppCoreTests
✔ Suite AppStateOwnerRound1Test passed after 3.189 seconds.
✔ Test run with 531 tests in 88 suites passed after 3.190 seconds.
AppIntegrationTests
✔ Suite AppViewModelLibraryTest passed after 4.452 seconds.
✔ Test run with 107 tests in 6 suites passed after 4.454 seconds.
YabaiAppTests
✔ Suite SyntheticLibrarySeederTests passed after 40.769 seconds.
✔ Test run with 98 tests in 18 suites passed after 40.769 seconds.
Benchmark
Page turn selectedItem benchmark median (3 runs): 2.625e-06 seconds, thread CPU 3.209e-06 seconds
Page turn isReading benchmark median (3 runs): 4.917e-06 seconds, thread CPU 5.125e-06 seconds
✔ Test run with 3 tests in 2 suites passed after 11.653 seconds.
✔ Test run with 2 tests in 1 suite passed after 5.568 seconds.
✔ Test run with 1 test in 1 suite passed after 0.007 seconds.
✔ Test run with 3 tests in 2 suites passed after 25.279 seconds.
git diff --check
(no diagnostics)
```

## 6. Proposed IOS_PORT_PLAN.md update

Line 76, lane A. Swift changes and all five requested debug filters plus serial benchmarks pass. On this Mac the 20,000-item warm selection and reading checks fell from 14.53 and 14.23 ms thread CPU to about 3 and 5 microseconds. The route skips progress-only changes behind a reader, viewport work is isolated and coalesced, and the one-pass title moves a rasterized strip. Keep the line open for review and same-simulator W9, W12 and Kavita-switch measurements. No design-system change.

## Round 1

Fixed the P2 last-save regression in All books. The new mounted test failed on the original slice with **19/0 on immediate close and 16/126 on the mounted control**. Both paths now use the same calculation and deliver one distinct position on reversal.

- `YabaiKit/Sources/FeatureLibrary/LibraryScreen.swift:94–97,110–113,165–185` sends the latest geometry, phase and header changes to the same batch as the measured rows. Both the scroll view and the outer screen can detach. The first detach flushes before disposal and the second has no effect.
- `LibraryViewportTracker.swift:46–99,109–147` stages row removals. A normal batch applies them, orders the rows only if they changed and intersects them with the latest viewport in one pass. On departure it flushes synchronously while the last measured rows are still available, even if a child's disappearance ran first. It then drops the rows and pending restore. Offset-only updates reuse the ordered array. No per-row preference reduction or synchronous per-row reporting.
- `LibraryScreenState.swift:112–113,309–311` gives each screen a fresh viewport ID at initialization and each browse or grid reset. `LibraryViewportTracker.swift:4–8,64–73,109–133,149–152` checks the attachment generation, screen's current ID and geometry ID. A queued block cannot drain a later attachment, and a reused view waits for geometry from its own context. The existing save callback, paging anchor and restore suppression remain in `reportViewport`.
- `YabaiKit/Tests/FeatureLibraryTests/LibraryViewportTests.swift:72–122` mounts two real screens with 120 issues, scrolls each through 250, 480, 740, 1000, 1300 and 1600 points, then reverses to 1320. It closes the departing host immediately after layout, before any await. It checks the saves after 350 ms against the still-mounted control, including the absence of an intermediate save. Lines 124–164 cover a context switch with work queued, stale geometry after reattachment, a child disappearing first at 2× and a replacement screen before the queue drains.

Swift fix only. The relevant Android contracts are `LibraryScreen.kt:509–533` and `AppReaderCoordinator.kt:274–284`. No Kotlin files or tests assigned for porting, zero ported or skipped. Two new Mac tests, existing assertions unchanged. No new iOS-only API, dependencies, design changes or known parity deviations. Simulator and phone measurements remain with the reviewer.

### Commands and results

All runs used the local `.build` with automatic resolution disabled. No benchmarks or full suite. The first YabaiAppTests run had six timeouts waiting for task counts to reach zero in `YabaiAppTests.swift:82` during graph shutdown. An unchanged retry passed all 98 tests in 16.551 seconds. No test timeout or assertion was changed.

```sh
unset YABAI_BENCHMARKS
scripts/kit-test.sh --disable-automatic-resolution --filter LibraryViewportTests.closingDuringReversal
scripts/kit-test.sh --disable-automatic-resolution --filter 'LibraryViewportTests.closingDuringReversal|LibraryViewportTests.nativeRestore'
scripts/kit-test.sh --disable-automatic-resolution --filter 'LibraryViewportTests|LibraryObservationTests|LibraryMountedReselectionTests|LibraryScreens3Round2Tests'
scripts/kit-test.sh --disable-automatic-resolution --filter FeatureLibraryTests
scripts/kit-test.sh --disable-automatic-resolution --filter YabaiAppTests
git diff --check HEAD -- .
```

```text
Before fix, mounted reversal
✘ Test run with 1 test in 1 suite failed after 8.013 seconds with 1 issue.
Initial fix, reversal and native restore
✔ Test run with 2 tests in 1 suite passed after 4.410 seconds.
Final combined filter
✔ Test run with 2 tests in 1 suite passed after 0.325 seconds.
✔ Test queuedViewportCannotFollowAContextOrScreenChange() passed after 1.546 seconds.
✔ Test closingDuringReversalSavesTheSamePositionAsStayingMounted() passed after 3.446 seconds.
✔ Test run with 12 tests in 3 suites passed after 8.747 seconds.
✔ Test run with 4 tests in 1 suite passed after 0.059 seconds.
Final FeatureLibraryTests
✔ Suite LibraryMountedReselectionTests passed after 11.792 seconds.
✔ Test run with 389 tests in 74 suites passed after 11.793 seconds.
Final YabaiAppTests
✔ Suite AppListsHostsTests passed after 14.464 seconds.
✔ Test run with 98 tests in 18 suites passed after 14.465 seconds.
git diff --check HEAD -- .
(no diagnostics)
```

No new warnings. ZIPFoundation's existing watchOS v4 manifest deprecation appeared on the focused build. Gated benchmarks and the two existing iPhone-only grid checks skipped as expected.

**Proposed plan update.** Slice 76, lane A, Round 1 fixed the last viewport save on immediate departure. The three requested offline filters passed. Keep the line open for the full suite and the seeded simulator checks, including quick departure during reverse scrolling.
