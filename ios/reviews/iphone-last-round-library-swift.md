# iPhone Library and series · 27 December 2026

All eight issues had a path through the Swift code. The four package targets passed across the combined run and a retry of the two targets affected by sandboxed file imports. The intermittent In progress symptom has two reproducible causes in the scroll logic. Which one occurred on the simulator remains unknown.

## 1. Show all and panel changes

`AppCore/AppLibraryBrowseController.swift` previously saved the live, cleared filters. It now applies the existing panel rules to the source’s suspended picks when present, persists the result and updates the same saved copy. `AppCore/LibraryFiltersAside.swift` allows that copy to change during a series visit. The current query and visible picks stay in place. The ordinary path still uses the root filters.

`AppSeriesFiltersTest.panelChangesSaveOnlyVisiblePicksOutsideShowAll` checks both the root and a series visit, including a different query inside the series. It checks the preferences store after reordering and hiding Format, then checks that clearing search restores Genre alone. No Settings walk or process restart was run.

## 2. Known lengths

`FeatureLibrary/LibraryPageRangePreferences.swift` dropped every unbounded range on both write and read. It now omits a range that keeps everything and accepts exactly `::0` for known lengths. Both copies already share these functions in `LibraryBrowsePreferencesCodec.swift`, so that file needed no change.

`LibraryBrowsePreferencesCodecAddedTest.knownLengthsSurviveBothSavedCopies` checks the stored string and decoded filters in DataStore and startup preferences, removal of the unrestricted range and rejection of malformed unbounded values. This is the requested difference from `LibraryPageRangePreferences.kt`. There is no Kotlin fixture for it.

## 3. Series issue selection

The old count check could pair the previous grid with the next set of selectable IDs. `FeatureLibrary/LibrarySeriesPage.swift` and `LibraryScreenState.swift` now publish the sorted grid and its original selection order together. While the next projection is computed, a refresh in the same context keeps the previous pair. Selection is reconciled when the pair changes. The reader retains its own order.

`LibrarySeriesPageTest.selectionTracksTheDisplayedIssuesDuringASameSizeRefresh` swaps one issue, checks Select all before and after the asynchronous update, checks removal of an obsolete pick and verifies that a progress change leaves the grid populated. The existing order tests also passed. No live catalog refresh was run.

## 4. Landscape pile and series title

`FeatureLibrary/LibraryFoldList.swift` previously passed the phone’s hold condition to both layouts. It now uses the actual row layout and the selection distinction in `LibraryScreenState.swift`. The side pane stays available during search, filter mode and Add books, including when Add books seeds selection. Ordinary book selection still locks it. The existing fold scroll, art, words and hit targets already follow the same held state. An open docked filter sheet still occupies the pane.

`LibraryFoldViewportTests.aSearchCanRotateToABesidePileAndOnlyOrdinarySelectionLocksIt` exercises both resize directions and the three modes in a mounted Mac window. `LibrarySeriesPageTest.mountedPhoneAndPaneKeepTheirFoldAndScrollingLeavesWordsAndTilesAsleep` covers the series layout. Touch, focus and VoiceOver on iPad remain unchecked.

## 5. Covers after the first connection check

`RemoteCoverController.swift` already upgrades a pending cache lookup when a visible online request arrives. The stack and pile lacked the second signal. `YabaiApp/LibraryScreenBinding.swift` passes the set of online remote sources through `FeatureLibrary/LibraryScreenState.swift` and `LibraryScreen.swift`. `LibraryCoverActionCard.swift` and `VisibleResolvedLibraryCover.swift` ask again on a source’s transition to online, only for missing covers. This leaves the image identity and reset generation alone.

`LibrarySeriesRenderTest.reconnectRetriesOnlyMissingStackAndPileCoversOfThatSource` checks two connections, a different source, the front and preview sizes, and one image load each for the already visible preview and pile cover. `LibraryObservationTests.checkingHoldsOnlyTheCurrentSourcesLastAnswer` checks the app binding. `VisibleCoverRetryTests.offlinePassDoesNotConsumeOnlineSignal` covers the existing controller path. The mounted test uses a test loader. No physical server or device was used.

## 6. Offline Downloads

`FeatureLibrary/LibrarySeriesDownloads.swift` blocked the button and its handler when offline. An active batch now opens the queue in either connection state. A new download still requires a connection. `LibrarySeriesDownloadsTest.unfilteredBatchAndQueueActions` covers the online and offline actions and the on-device state. The offline sheet was not opened on a phone.

## 7. Both directions of the pile button

`FeatureLibrary/LibraryFoldMoves.swift` now consumes a matching return before consulting the saved position. `YabaiApp/LibraryTopBar.swift` clears the return marker on the opening press and avoids arming it for unchanged filters.

Two sequences could leave the list down on opening In progress.

- A saved row beyond a shorter list reached `GiveUp` without any command to move the fold. A changed pick from the pile now requests the heading while retaining the deeper restore if that row exists. `LibraryFoldViewportTests.pileReturnBeatsASavedGenreAndAShorterReadingListStillComesUp` covers a stale row, a genre with a deep saved row on return, a repeated update and a valid deep restore.
- A moving viewport report could clear the pending heading before the restore task ran. `LibraryScreenState.swift` now sends the heading command immediately, since the heading exists before the books load. `LibraryFoldViewportTests.aMovingViewportCannotCancelTheHeadingWhenPicksChange` delivers filters before the key, a moving report and another pass with the same key. `AppFrameRoundOneTests.filterWindowChangeRetainsFacetAndScroll` now expects the immediate command.

`LibraryScrollRestore.swift` already preserves the original picks on a repeated context and valid saved rows. Its general rules remain unchanged. The tests establish these failure paths without identifying the cause of the one reported simulator press.

## 8. Reduce Motion

`YabaiUI/AppCoverPileState.swift` used to publish rest at fade completion even with another gesture in progress. It now clears motion only after the finger is released and the landing finishes. `AppCoverPileStateTest.aSecondFingerKeepsThePileMovingWhenTheFirstFadeEnds` drives both swipes with a manual clock. `LibraryFoldPageTest.lastUpdateWaitsForRestAndKeepsTheChosenBook` covers deferred book changes. Physical swipe timing remains unchecked.

## Verification and handoff

The source and test files named above are under `YabaiKit/Sources` and `YabaiKit/Tests`. The two scroll tests and the rotation test share `LibraryFoldViewportTests.swift`. Eight Swift test functions were added, one with two cases. Three existing package tests gained or changed expectations. This was a repair of an existing port. The Android Library tree has 362 unit and 21 instrumented test annotations. No Kotlin tests were newly ported or skipped in this round. I compared the relevant paths in `AppLibraryBrowseController.kt`, `LibraryPageRangePreferences.kt`, `LibraryPaneContent.kt`, `LibraryScreen.kt`, `LibrarySeriesDownloads.kt`, `LibraryFoldList.kt` and `LibraryScrollRestore.kt`. I did not run Android tests or audit unrelated modules.

The focused checks passed. The combined run passed YabaiUI with nine existing known issues in `AppThemeAddedTests` and passed FeatureLibrary. Sandboxed imports reported `kLSDataUnavailableErr` in YabaiApp and AppCore. A sample showed an app test waiting for an imported book to open. I stopped only that stalled test helper and retried the two affected targets outside the sandbox with no code changes. The four passing target summaries total 1,606 tests.

```text
lockf -k /tmp/yabai-heavy.lock scripts/kit-test.sh --filter 'FeatureLibraryTests|AppCoreTests|YabaiUITests|YabaiAppTests'
━ Test run with 261 tests in 46 suites passed after 2.705 seconds with 9 known issues.
✔ Test run with 576 tests in 103 suites passed after 18.127 seconds.
✘ Test run with 619 tests in 99 suites failed after 1.235 seconds with 3 issues.
Note: Some test targets reported failures:
  - YabaiAppTests (Swift Testing)
  - AppCoreTests (Swift Testing)

lockf -k /tmp/yabai-heavy.lock scripts/kit-test.sh --filter 'AppCoreTests|YabaiAppTests'
✔ Test run with 150 tests in 26 suites passed after 10.049 seconds.
✔ Test run with 619 tests in 99 suites passed after 1.248 seconds.

git diff --check
(no output)
```

No existing app UI test in `ios/YabaiUITests` needs a changed expectation. In particular, `testResultsAndPickingBringTheListUp` exercises the phone, `testTabletFiltersReplaceThePaneAndReturnItsBook` and `test9WideLibrary` exercise an open docked sheet, and `testTheNumberShowsTheBooksInProgress` and `testCatalogFoldStaysPut` still expect the same headings. Their identifiers and calls are unchanged. These were checked by reading only. The separate iOS UI test bundle was not compiled or run under the brief’s simulator and build restrictions.

Suggested `IOS_PORT_PLAN.md` entry — record the eight fixes and package results, the intentional `::0` extension, and the remaining device checks for rotation, reconnect, the pile button and overlapping swipes. No new iOS-only APIs, design exceptions, dependencies or baseline changes.
