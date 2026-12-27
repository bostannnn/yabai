# Library fold, part 4 · iOS

Removed 35 Swift files (24 source, 11 test). Across 116 code and test files, 5,096 lines removed and 1,042 added including the new `FeatureLibrary/LibraryFoldScroll.swift`. Net reduction of 4,054 lines. Counts exclude this report.

## What stays

- In `FeatureLibraryShelves`, the state, computer, pile entries and performance log feed the pile and cached presentations. `allItems()` retains the pile books, active reads, next issues and their predecessors for badges, preloading and book lookup. No shelf-only text has a caller. The old browser, slot, tabs, cards and preview loader are gone. Old preference values stay untouched. The compatibility test decodes a previous scene with both shelf fields and restores its filters and pending book only in the matching context.
- The series page still uses `LibrarySeriesReadingCard`, `LibraryReadingCard`, their model and text until slice 5. Journal uses `LoopLight.Panel`, `loopAmbientActive` and the title style. Navigation uses the source title. Grid typography, pane sizing, the iPad pane toggle and `LoopPileGallery` remain in use.
- The trial and both alternative swipes are gone. Throw retains its thresholds, Float arithmetic, springs, speed limits, spread and stopping tolerances. `PileTap.begin` records motion at touch-down for the front cover, its words, neighbouring covers and Details. Keyboard and VoiceOver still act directly.
- `LibraryFoldState` owns the shared scroll position. `LibraryFoldScroll` handles settling, holds and travel. `FoldList` takes heading and row builders. Library keeps the pane, row restoration, reports, letters, dock and book actions. A hosted FeatureLists test folds and opens twelve ordinary books with progress and no series.

## Coverage

Compared the gesture with `AppCoverPileState.kt` and `AppCoverPileSwipe.kt`. This cleanup adds no Kotlin cases to port or skip. Removed tests of retired UI and Deck. As documented in the state test, Android keeps `recentlyFinished` for tablets until slice 4. iOS uses Finished in Lists. Kept Throw cases and added coverage for a touch across a landing, including the last 0.05 of a book. The connectivity fixture passes the offline state to both the screen and its action context, as the app does. All three source rules already require zero violations. No removed file had an exemption.

App walks changed in `YabaiUITests` (Swift file stems)

- LoopAcceptanceTests, LoopAccessibilityTests, LoopCatalogWalkthroughTests, LoopFormatTests, LoopJournalListsWalkthrough, LoopLibraryViewTests, LoopTabletWalkthrough
- W1LibraryTests, W3ReaderTests, W6MeasureTests, W9SimulatorMeasureTests, W10SimulatorReaderTests, W11PhoneWalk2Tests, W12ReaderFixesTests, W12ReaderSheetsTests, W12SimulatorSpeedTests, W13ContinuousReaderTests and WalkSupport. Deleted LoopFoldTrialTests.

The simulator-only facet fixture makes issue 3 the most recently finished book so the Up next walk can find issue 4. No simulator or device run in this round. The iOS-only touch observer uses `UIGestureRecognizerRepresentable`, `UIGestureRecognizer`, `UITouch` and `UIEvent`. The app walks use XCUITest. Visual and gesture verification remains with the release walks.

## Verification

Ran `git diff --check` (clean) and searched both sources and tests for removed symbols. All kit commands ran under `lockf -k "$lock"` with the shared heavy-build lock.

`scripts/kit-test.sh --filter 'YabaiUITests|FeatureLibraryTests|FeatureLibraryShelvesTests|YabaiAppTests|FeatureListsTests' --no-parallel` ran twice. The sandbox run failed importing temporary files and stalled in system services. Stopped the blocked helpers. Its last line was truncated at `✔ Test placePagesUseTilesForEverySavedChoice() pass`. Imports passed on the retry outside the sandbox. The retry exposed identical compact connectivity screenshots and a repeating scroll write in the hosted sort test. Stopped the looping helper. The retry ended with

```text
✔ Test run with 22 tests in 4 suites passed after 0.012 seconds.
Note: Some test targets reported failures:
  - YabaiAppTests (Swift Testing)
  - FeatureLibraryTests (Swift Testing)
```

Corrected the fixture and kept native layout writes out of observation. Explicit scroll commands still notify the scroll view. No timeout or assertion was relaxed.

The single full run of `scripts/kit-test.sh` outside the sandbox exited 0. All 4,149 tests across 690 suites in 28 targets passed, with nine known issues in `AppThemeAddedTests`. The connectivity comparison, hosted viewport and twelve-book list, previous scene, observation and three source rules passed. The last summary covers the final target.

```text
✔ Test addedPendingPageOffersPreferencesThenClosesOnlyIfStillMissing() passed after 1.007 seconds.
✔ Suite ListsRouteAddedTest passed after 1.011 seconds.
✔ Test endScopeAndReopenNeverReusesTaggedSolidEntry() passed after 10.957 seconds.
✔ Suite DownloadedRemoteComicPageSourceTest passed after 10.962 seconds.
✔ Test run with 587 tests in 95 suites passed after 10.963 seconds.
```

## Questions and plan

No open implementation questions. Suggested `IOS_PORT_PLAN.md` entry — Library fold slice 3, part 4 complete. The fold is ready for FeatureLists. Keep the series card through slice 5. Release walks pending.
