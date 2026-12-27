# Brief: the last fixes before the iPhone's next version, the Library and series

For a fresh Codex session, 27 December 2026. A review of everything since 0.54.0 found these. Check each one in the code first; if something already prevents it, write that
in the report and change nothing. Fix the rest in one round, each with the smallest change that is right.

**Rules.** This is a personal project. Load no skills from your own global instructions, use no work tools and nothing outside this repository.
Read `AGENTS.md`. Write only under `ios/`. No commits, no `git stash`, no simulator, no `xcodebuild`. Every build or test goes through the lock:
`lockf -k /tmp/yabai-heavy.lock scripts/kit-test.sh --filter '<targets>'`; waiting for it is normal. No second build folder.
No new module or dependency, no raw SwiftUI control or literal number or colour in a feature file, never raise a design baseline.
Don't edit `IOS_PORT_PLAN.md` or `parity/`.

**Files.** Another session works in `FeatureLists`, `FeatureReaderComics`, `YabaiUI/AppListFolder.swift`, `AppCore/AppListDrafts.swift`, `AppCore/ListsRoute.swift`, `YabaiApp/ListsRoute.swift` and
`YabaiApp/ListsTab.swift` at the same time, in this same folder: read them, don't write them. If a build fails in one of its files, wait three minutes and build again. Yours are `FeatureLibrary`,
`AppCore/AppLibraryBrowseController.swift`, `AppCore/LibraryFiltersAside.swift`, `AppCore/RemoteCoverController.swift`, `YabaiUI/AppCoverPileState.swift`, `YabaiApp/Library*`, and their tests.

## 1. Filter chips moved during a search keep the saved filters (`AppLibraryBrowseController.swift`)

"Show all" puts the picks aside and clears the live ones. Reordering chips in Settings then saves the cleared ones, so the genre is gone after a restart. Panel changes go to the picks that wait outside
(`suspendedFilters[source]`, also the ones inside `LibraryFiltersAside`) when there are any; those are saved, without the picks of a hidden panel; the search stays as it is.

## 2. "Known lengths" survives a restart (`LibraryPageRangePreferences.swift`, `LibraryBrowsePreferencesCodec.swift`)

All four lengths without unknown ones is a range with no bounds and `includeUnknown == false`. Writing drops it and reading refuses it. Write it as `::0` and accept exactly that; a range that keeps everything is still
left out. Kotlin has the same gap, so there is no fixture for it: test both saved copies here.

## 3. The issues shown are the issues that can be picked (`LibrarySeriesPage.swift`, `LibraryScreenState.swift`)

`sameList` compares the number of issues, not the issues. After a refresh that swaps one, the old grid stays for a moment while Select all already takes the new ones. Show and pick from the same list at every moment. No
flash of an empty grid when only progress changed.

## 4. A search on a landscape iPad keeps its pile (`LibraryFoldPane.swift`, `LibraryFoldList.swift`, `LibraryFoldScroll.swift`, `LibraryPileLayer.swift`, `LibraryPileWindow.swift`)

`holdsFold` is about the list over the pile on a phone. Beside each other nothing is covered, yet the pile disappears and an empty coloured pane stays. Beside the list the pile and a series' name stay visible and can be used
during a search, with a filter mode and while books are added to a list; only picking books puts the pile out of reach, as on Android (`LibraryPaneContent`, `LibraryScreen.kt`). Turning the iPad during a search changes
between both rules.

## 5. Covers that were missing come once the server answers (`RemoteCoverController.swift`, `LibraryCoverActionCard.swift`, `VisibleResolvedLibraryCover.swift`)

While the first connection check runs, a stack's issues and the pile's covers are only looked up in the cache. When the server turns out to be there, nothing asks again. Ask again for what is on screen when a source's covers
can be fetched, once per change, and only for covers that are missing: a cover that is shown must not blink.

## 6. "Downloading 5" opens Downloads also without a connection (`LibrarySeriesDownloads.swift`)

As `LibrarySeriesDownloads.kt` does: a running batch first, then the check for a connection.

## 7. The pile's button always comes back to the pile (`LibraryFoldMoves.swift`, `LibraryScrollRestore.swift`)

With a genre picked meanwhile, the view it returns to can have a saved place far down, and that wins. When the filters are the ones in `backToPile`, the place is the pile, whatever was saved.

One more in the same code, seen once in about ten presses on a simulator and not explained: the button opened In progress and the list stayed down, though it should come up. Look for a way that can happen: the saved place of
In progress, `backToPile` left over from a press that changed nothing, a `scrollCommand` or `pendingScrollRestore` that is dropped while the viewport's id changes, a second pass with the same context. If you find it, fix it
with a test. If not, say what you ruled out; don't guess.

## 8. A second swipe with Reduce Motion (`AppCoverPileState.swift`)

The fade of the first swipe ends while the finger already pulls again and sets `isMoving = false`; a change of the books then takes the finger's gesture away. It stays moving while a finger is down, and waiting changes come
after the gesture has settled.

## At the end

Run the package targets `FeatureLibraryTests`, `AppCoreTests`, `YabaiUITests` (the package target, if there is one) and `YabaiAppTests` once, together. Keep the app tests in `ios/YabaiUITests` compiling and name the ones whose
expectations change. Leave a report in `reviews/iphone-last-round-library-swift.md`: per point what was true, what changed, which tests cover it, and what you couldn't check. No paths of this Mac in it.
