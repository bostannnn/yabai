# Brief: what Android's two reviews changed, for the Library and series on the iPhone (part 1 of the review round)

For a fresh Codex session. One round, in this order. `AGENTS.md` first. The list is [`iphone-review-round.md`](iphone-review-round.md), part 1; everything not
named below was looked at and is right already, so leave it.

**Rules.** Use no skills from your global instructions and read no skill files from outside this repository, no work tools, write only under `ios/`, no commits, no `git stash`, no simulator, no `xcodebuild`. Tests only through
`lockf -k /tmp/yabai-heavy.lock scripts/kit-test.sh --filter '<targets>'`; waiting for the lock is normal; one combined run at the end, and after a failure only the failed targets again. Another session is changing
`FeatureLists`, `FeatureReader*`, `FeatureJournal`, `AppCore/AppProgressSummaries.swift`, `AppCore/ListsTopBar.swift` and the lists files of `YabaiApp` (`ListsRoute`, `ListsTab`, `ListHosts`): don't write there. `AppListLibraryModes.swift`
(both files of that name) is yours. Android is the specification and may be read with `git show <commit> -- <path>` from this folder's repository.

`A` = `../app/src/main/java/com/example/unifiedreader`, `F` = `../feature/library/src/main/java/com/example/unifiedreader/feature/library`; their tests are in the same place under `src/test`.

## 1. A series shows all its issues, and what is picked there ends with the visit

Specification: `A/LibraryFiltersAside.kt`, `AppSeriesFiltersTest.kt` (every case becomes a Swift test), commit `6f8ef9d3`.

- `AppUiState` gets `libraryFiltersAside` (source, series key, filters, search query), in `==` and `hash` too. A file of its own in `AppCore` with `withSeriesFiltersApart`, `withFiltersBack`, `ownLibraryFilters`, and one step that opens a series from a list.
- **One place for every way in and out:** `AppStatePublication.update` passes each transformed state through `withSeriesFiltersApart()`. `seriesHome`, `clearingListSeriesFilters` and `restoringSeriesHome` go. Look for every other path that publishes or creates a state without `update` (the first state
  from the saved route, `recompute`, the cold-start seed, a catalog snapshot that drops a series) and make sure that a restart with a series open comes up whole too, and that a stale computation can't publish a state that lost what was set aside.
- `openListSeries` is one state change, so the grid is computed once.
- `AppLibraryBrowseController`: filters are either picked on the open page or the library's own (`ofLibrary` in Kotlin). Picked in a series: only for the visit, never saved. The library's own (a list's library mode, Settings › Filter chips): what the series had picked goes. `clearLibraryFilters` follows the same
  rule; `AppOwnerLibrary.clearFilters` too. `restoreState` clears what was set aside.
- `suspendedFilters` (Show all sets the filters aside until the search ends) is per source. In Kotlin it is per screen since `6f8ef9d3`, and a series that was left keeps none (`LibrarySearchPanelController.setAside`, `LibrarySearchPanelControllerTest`). Do the same here.
- **Search opened over Journal or Settings while a series is open under the Library** (`crossTab` in `LibrarySearchPanelHost.swift`): it searches the whole library. Show all, a tag, or a book from it closes the series, and the query or filter must then stand in the library, not be replaced by what was set aside. Today the query is set
  before `openLibrarySource`. The panel also has to show the library's own filters and query there.
- `AppListLibraryModes` (AppCore): `previousFilters` are `ownLibraryFilters(source)`; `listFilterMode` is nil while a series is open, and Filters doesn't open by itself there for the list (`LibraryRoute.listInput`). Adding books to a list keeps working in a series.
- Watch the place in the library's grid: Back from a series must return to the same `libraryBrowseContextKey`, with the scroll position kept under it.

## 2. "See all" on a book's page, Local and Grimmory

`libraryBookPageSeriesAction` adds the series to the filters already on, so In progress hides the rest. It must be a filter with only that series, and the search ends (`LibraryBookPageHost.kt`, `LibraryRoute.kt`, `onShowWholeSeries`). They don't come back by themselves. Kavita's `.open` stays.

## 3. The pile's button returns to the view it was pressed in

Specification: `F/LibraryPileReturn.kt`, `LibraryPileReturnTest.kt` (its first three cases). On Android Back does this; the iPhone has no Back there, so **the button itself** returns.

- `LibraryPileReturn` in `FeatureLibrary`: a value type with `opened`, `picked`, `before`, `Codable`, names compared exactly like the rest of the port (`ModelStringSet`).
- `LibraryRoute` owns it, not `LibraryScreenState`: a series, a book, a search or another tab must not lose it. It also survives the end of the app: keep it with the scene (`LibrarySceneStorage.swift`), independent of whether the saved context still matches, and let a saved scene from the version before still open.
- The button (`LibraryTopBar.tools`, `libraryInProgress`): opening remembers the filters of that moment; pressed again it goes to `before(...)`, or to all books when nothing is remembered (In progress was picked in the heading's menu).
- `picked` is told of every pick the reader makes in the library: the heading's menu, Filters, a chip, a tag, Clear, See all. Not of what is picked in a series. A search with Show all, which sets the filters aside for a while, changes nothing.
- VoiceOver: the button says what it will do as it does now; no new words on screen.

## 4. A full sync that ends takes nobody out of what they opened

`RemoteSourceConnectionForm.afterSync` as in commit `663c6fff`: it opens the Library only while `topLevel == .Settings` and no reader is open. Bring over both new tests and the changed one (`RemoteSourceConnectionControllerTest`, `AppViewModelTest`). Look for Swift tests that relied on the old rule.

## 5. The progress of a server's first sync shows at once

Commit `eaedbecf`, `refreshAfterSyncs` in `A/AppLibraryProgressRefreshCoordinator.kt` with its tests. First find out whether the iPhone has the gap: does anything read the progress again when a sync ends and nothing else changes? Say what you found, with the file. If it has it, port the function on `state.states` and start it in
`AppOwnerStartup.start`. It must not run on the main actor for every state for longer than a comparison of `isConnecting` and `itemsIdentity`, never hold the owner alive, and end with the scope.

## 6. Filters and search

Commit `eaedbecf`, with its tests (`LibraryFiltersTest`, `LibrarySearchMatchesTest`, `LibraryFilterSectionsModelTest`, `LibraryFilterOverviewModelTest`, `LibraryFilterSheetModelTest`, `LibraryFilterCoversTest`, `LibraryPageRangeModelTest`, or whatever they are called there). Finding the books by a name in any spelling is done (`holdsName`).

- **A picked name shows as picked however it is spelled,** and a second tap takes it off: `toggleName` for all named panels (not Library), `holdsName` for `selected` in `LibraryFilterSheetModel` and `LibraryFilterSectionsModel`, also in the find groups and the places with their cities.
- **"All 1 read"** only while all of a series' books are in view: `readCount(series, shown)` as in Kotlin.
- **Lengths:** Short with Very long shows its pick; all four lengths show theirs; all four with the unknown ones filter nothing and are no range (`keepsEverything`); the chip says "Known lengths" for a range without bounds.
- **Search offers no tag, genre or author whose Filters section is hidden:** `panels` in `librarySearchTagSuggestions`, given by the panel and by the screen's own row of suggestions (`LibrarySearchPanelState`, `LibraryScreenState`), computed again when the sections change. `filtersOnly` goes if `panels` covers it.

## 7. Proof only

The Library must not close when a book leaves the pile while it is drawn. `LibraryPileLayer` and `AppCoverPile` check their bounds; add one rendered test that takes out the front book, then the last one, then all of them, between frames and in the middle of a turn, with Reduce Motion off and on. Change nothing if it passes.

## Before you finish

One combined run: `YabaiUITests|CoreModelTests|FeatureLibraryTests|FeatureLibraryShelvesTests|FeatureListsTests|AppCoreTests|YabaiAppTests|FeatureSettingsTests` (leave out a name that doesn't exist). The app tests in `YabaiUITests/` of the project must still compile by reading: name the ones a change touches.
Write the report to `reviews/iphone-review-1-swift.md` and give the same as your answer: per section what was wrong, what you changed and in which files, what you decided yourself, the tests, what failed on the way, what you couldn't check. Plain English, no paths of this Mac.
