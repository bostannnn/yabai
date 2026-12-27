# Library slice 5, part 2 — series page

Implemented in Swift. **Verification incomplete.** The single allowed run stopped compiling an app test. I corrected that caller afterwards. No test cases ran and no renders or frame measurements were verified.

## Changes by file

- `FeatureLibrary/LibrarySeriesPage.swift` owns one screen and fold from a restored key through hydration. A cached actor sorts all source issues. Cancellable work prepares the pile, page counts, journal estimates and visible grid off the main actor. At most twelve books get words. Only the grid uses the new order. The first projection shows loading.
- `LibraryScreen.swift`, `LibraryScreenState.swift`, `LibraryFilterRow.swift` and `LibrarySortControls.swift` handle counts, the order chip, scrolling to the first row and cover movement. Selection and opening a book retain the original inputs. `LibrarySearchPanelHost.swift`, `LibrarySearchPanelState.swift` and `LibrarySearchPanel+Views.swift` use the series field, issue labels, heading and short Show all action.
- `LibraryBrowsePreferencesCodec.swift`, `LibraryBrowsePreferencesStore.swift`, `LibraryBrowseStateCoordinator.swift`, AppCore’s `AppLibraryBrowseController.swift`, `AppLibraryBrowseStateBridge.swift`, `AppUiState.swift` and `AppUiStateSelection.swift` carry the series context and device-wide choice. Both stores omit the default and write only false. Source sort and direction stay independent.
- `LibraryFoldPage.swift`, `LibraryFoldMetrics.swift`, `LibraryFoldBar.swift` and `LibraryTopBarControls+Views.swift` accept leading space, a leading button, a pile command and the first menu action. `LoopPileGallery.swift` uses the new command too.
- YabaiApp’s `LibraryRoute.swift`, `LibraryScreenBinding.swift` and `LibraryTopBar.swift` keep the system push and screen identity, return the pile to the front on reader close, and supply Back, offline status, Downloads and Series details. `UnifiedReaderScaffold.swift` shares shelf visibility via scene storage. Together with `YabaiUI/AppTabBar.swift` and `LibraryStatusBar.swift` it keeps one light-clock marker behind the Library stack across the push and removes it when reading.
- Removed the separate pending screen, old series bar, inline search, header, summary, reading card, unused text helpers and their tests. Deleted `LibraryHeader+Views.swift` and the three `LibraryReadingCard*.swift` files. `LibraryHeader.swift` retains kind and order, and `LibraryPileModel.swift` keeps the shared place and time labels. Removed the header row from screen state, `LibraryFoldMoves.swift` and `LibraryViewportTracker.swift`. The plain page remains available.

## Android and iOS

Read all twelve specified Kotlin files. The app sources were LibrarySeriesRoute, LibraryPileRoute, LibraryFoldTopBar, LibraryTopBar and AppLibraryBrowseController. The feature sources were LibraryHeader, LibrarySeriesPile, LibrarySortControls, LibraryFoldBar, LibraryFoldMetrics, LibraryBrowsePreferencesStore and LibrarySearchPanelParts. Reused the part 1 pile and order functions.

The brief takes precedence for the page heading. Both layouts use Issues, Volumes or Books with the shown count, and Results during search. Kotlin uses the title beside the pile and for books. The existing Downloads action stays until part 3.

Checked the back path in source. The iOS destination hides the native bar and Back button with `toolbar(.hidden, for: .navigationBar)` and `navigationBarBackButtonHidden`. The existing `appInternalBackAction` cancels selection, clears search, then leaves the current series in that priority order. Its gesture repair is still needed from the other branch. The marker reuses the UIKit window implementation. No simulator, device walks or iOS build. Edge swipes, clock continuity and phone layout still need device verification.

## Tests

The six related Kotlin suites have 35 cases. Swift covers 34 in source, including prior ports. Header has 4, SeriesPile 7, FoldMetrics 9, BrowsePreferencesStore 10, SeriesOrderCodec 1 and LibraryRouteHeader 3 of 4. The remaining download file-availability case belongs to part 3. New coverage includes the codec, startup store, independent source sort and Back inset.

`LibrarySeriesPageTest.swift` adds 1, 2, 24, 25 and 1,300 issues, progress, search, filters, order, reader and selection inputs, words and counts. Mounted checks request phone and pane renders, RTL, largest type, High Contrast, Reduce Motion and tile and word body counts during scrolling. Updated browse fakes, screen and viewport tests, and removed obsolete card assertions.

App tests changed in `AppFrameTests` (pending identity and shared shelves), `AppFrameParityTest`, `AppFrameRoundOneTests` and `NavigationReliabilityTests`. Updated the walks `LoopLibraryPileTests.testSeriesHasItsOwnPileAndBackInPlaceOfTheSource`, `LoopLibraryViewTests.testLibraryViewsAndFinished`, `LoopOfflineServerTests.testSeriesCompletion` and `WalkSupport.backOrClose`.

## Verification

```sh
lockf -k /tmp/yabai-heavy.lock scripts/kit-test.sh --filter 'YabaiUITests|FeatureLibraryTests|FeatureLibraryShelvesTests|AppCoreTests|YabaiAppTests|FeatureListsTests'
```

Exit 1. Diagnostic and final lines with local paths omitted.

```text
NavigationReliabilityTests.swift:204:28: error: value of optional type 'ReadableItem?' must be unwrapped to a value of type 'ReadableItem'
error: Build failed
error: fatalError
```

The details test now waits for the asynchronous container and unwraps it with `#require` before opening it and checking both return paths. No second run. `git diff --check` exited 0 with no output.

No open product questions. Suggested `IOS_PORT_PLAN.md` entry — Series page and device-wide grid order implemented. Mac verification pending after the test fix. Verify the edge gesture after merge and the clock on device. Series downloads remain in part 3.

## After the check (Claude)

The tests ran afterwards: YabaiUI 260, YabaiApp 138, FeatureLists 145, AppCore 590, Shelves 23, FeatureLibrary 547, all passed (9 known issues). The rendered pictures showed three faults, fixed on top of this report: the order chip said "Sort" instead of
"Unread first", a divider stood in front of it without a filter, and a page that went from one column to two with its list scrolled up kept its pile closed. The largest text can't be rendered on a Mac and is looked at on the simulator.
