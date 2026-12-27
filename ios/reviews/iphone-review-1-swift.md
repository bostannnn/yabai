# iPhone Library review · Part 1

All seven sections are complete. **2,164 tests passed across the eight requested targets**, with nine known theme issues. Two targets needed a retry. The rendered pile test passed without changes to the drawing code.

## 1. Series visits — was wrong, fixed

Only Lists saved the Library’s filters. Every series now opens with all its issues. Back restores the Library’s filters, query and scroll key. Another tab keeps the visit alive. Changing source, replacing the series or losing it during catalog hydration ends the visit. Restart opens the whole series with the Library’s saved filters waiting behind it.

I kept Show all’s suspended filters with each page’s query. The state update uses the latest pending state, and a quick Back can reuse the matching Library grid. Opening from Lists takes one navigation update. Smart-list editing stays out of series Filters. Adding books still works. Search from Journal or Settings uses the Library’s own choices and leaves the series before applying a result.

- **Files** — new `LibraryFiltersAside.swift`, plus `AppUiState`, `AppStatePublication`, `AppActiveRouteStateBridge`, `AppCatalogSnapshotMerge`, `AppLibraryDerivedStateBinding`, `AppLibraryStateRecomputeCoordinator`, `AppLibraryBrowseController`, `AppOwnerLibrary`, `AppViewModel`, both `AppListLibraryModes` files and `LibrarySearchPanelHost`.
- **Tests** — all eight cases from `AppSeriesFiltersTest.kt` in the new Swift suite, plus Show all across visits and catalog removal. Updated `AppOwnerHarness`, `AppOwnerTestSupport`, `LibraryListSeriesTests`, `AppFrameRoundOneTests` and the scroll case in `AppViewModelLibraryTest`. Covered the search rules from `LibrarySearchPanelControllerTest.kt` through the owner and panel.

## 2. See all — was wrong, fixed

Local and Grimmory now replace the previous filters with just the series and end the search. Kavita still opens the series page. Changed both `LibraryBookPageHost.swift` files to match `LibraryBookPageHost.kt` and `LibraryRoute.kt`. `LibraryPartTwoAddedTest` checks both sources and `AppFrameRoundOneTests` checks that clearing the search leaves the series filter in place.

## 3. Pile button — was wrong, fixed

The button used to return to All every time. It now restores reading status, file location and library per source, keeping other picks made since. Choosing In progress from the menu still returns to All. Series picks and temporary Show all searches leave the return point alone. VoiceOver names the destination. The visible button is unchanged.

I kept the return point on `LibraryRoute` and made it optional in `LibrarySceneStorage` so older scenes decode and a changed grid context still restores it. Added `LibraryPileReturn.swift` and changed `LibraryFoldList`, `LibraryGridHeading`, `LibraryTopBar`, `LibraryScreenBinding` and the app’s `AppListLibraryModes`. The new `LibraryPileReturnTest` covers the first three Kotlin cases and literal library IDs. `AppFrameRoundOneTests` covers scene compatibility. The two Android spread-animation cases were outside the brief.

## 4. Sync navigation — was wrong, fixed

`RemoteSourceConnectionForm.swift` now opens the synced Library only if the user is still in Settings with no reader open and the sync allows navigation. Both new `RemoteSourceConnectionControllerTest.kt` cases passed in Swift. I updated the Grimmory Sync now case in `AppViewModelLibraryTest` to start in Settings, as in `AppViewModelTest.kt`.

## 5. First-sync progress — gap confirmed and fixed

`ObserveAppCatalogSnapshotsUseCase.swift` samples progress with the catalog and on reader-store hydration. Neither guarantees a read after the last progress write. I ported `refreshAfterSyncs` in `AppLibraryProgressRefreshCoordinator.swift` and started it in `AppOwnerStartup.swift`. It compares connection flags and catalog identity off the main actor, holds weak references and ends with the owner’s scope. The Kotlin coordinator test passed in Swift for sync completion, a late catalog and unrelated changes.

## 6. Filters and search — partly the same, remaining issues fixed

Book matching already used `holdsName`. Named picks now show and toggle consistently across capitalization, including find results, countries and cities. Library IDs stay literal. Series read counts require the whole series in view. All four length tiles stay selected for known lengths. Including unknown lengths clears that range in either order. Both search surfaces exclude hidden sections before ranking suggestions.

- **Files** — `LibraryPageFilter`, `LibrarySearchMatches`, `LibraryFilterSectionsModel`, `LibraryFilterSheetModel`, `LibraryFilterCovers`, `LibraryFilterSections+Views`, `LibraryFilterOverviewModel`, `LibraryPageRangeModel`, `LibraryPagesFilterSection`, `LibrarySearchPanelState` and `LibraryScreenState`.
- **Tests** — ported the three added Kotlin cases and two extended assertions in `LibraryFiltersTest`, `LibrarySearchMatchesTest`, `LibraryFilterCoversTest`, `LibraryFilterOverviewModelTest` and `LibraryPageRangeModelTest`. Added Swift checks in `LibraryFilterSheetModelTest`, `LibrarySearchRenderTests` and `LibraryScreens2SearchTagsAddedTests`.

## 7. Pile removal — same, proof passed

Added one rendered test in `LibraryFoldHeaderTest.swift`. It removes the front book, the last book and then all books with In progress active, between frames and during a turn, with Reduce Motion off and on. Both cases passed. `LibraryPileLayer` and `AppCoverPile` stayed unchanged.

## Verification and handoff

The combined run built successfully. SwiftPM reported a package read error. An import test failed and `YabaiAppTests` stalled. A stack sample showed imports waiting in macOS LaunchServices. I stopped only that test helper. Three AppCore file tests reported `kLSDataUnavailableErr`. The other six targets passed. I reran only the two failed targets outside the sandbox. Both passed without code changes. `git diff --check` was clean.

```text
lockf -k /tmp/yabai-heavy.lock scripts/kit-test.sh --filter 'YabaiUITests|CoreModelTests|FeatureLibraryTests|FeatureLibraryShelvesTests|FeatureListsTests|AppCoreTests|YabaiAppTests|FeatureSettingsTests'
Note: Some test targets reported failures:
  - YabaiAppTests (Swift Testing)
  - AppCoreTests (Swift Testing)

lockf -k /tmp/yabai-heavy.lock scripts/kit-test.sh --filter 'AppCoreTests|YabaiAppTests'
✔ Test run with 150 tests in 26 suites passed after 11.026 seconds.
✔ Test run with 608 tests in 98 suites passed after 1.203 seconds.
```

The two changed `AppIntegrationTests` cases compiled but were outside the requested run. I checked the project’s iPhone walks by reading only. Affected walks include `testLibraryViewsAndFinished`, `testSeriesHasItsOwnPileAndBackInPlaceOfTheSource`, `testTheNumberShowsTheBooksInProgress`, `testLibraryPileAndGrid`, `testCatalogFoldStaysPut`, `testCatalogBookDetails`, `testCatalogFacets`, `testCatalogZZPageRange`, `testCatalogTags`, `testZZWalkSaveFilters`, `testBrowseLibraryFromSeries`, `testConnectRetryDownloadAndAccount` and `testFirstSyncInterrupted`.

**Suggested `IOS_PORT_PLAN.md` update** — mark Part 1 implemented and package-tested. Record that the iPhone uses the pile button for Android’s Back action. Leave simulator and device walks, real-server sync and VoiceOver by ear open. No new iOS-only APIs or design exceptions. No commits or edits outside `ios/`.
