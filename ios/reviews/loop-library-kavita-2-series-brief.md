# Brief 2 of 3: the page of a series (iPhone, slice 5 of the Library plan)

For a fresh Codex session. [Part 1](loop-library-kavita-1-stacks-brief.md) is built: the rule for the next issue, `librarySeriesPile`, `librarySeriesGrid`, the stacks. Read its report
[loop-library-kavita-1-stacks-swift.md](loop-library-kavita-1-stacks-swift.md) and `AGENTS.md` first.

**Rules.** As in part 1: no skills from your global instructions, no work tools, nothing outside this repository, write only under `ios/`, no commits, no `git stash`, no simulator, no `xcodebuild`, tests only through
`lockf -k /tmp/yabai-heavy.lock scripts/kit-test.sh --filter '<targets>'`, one combined run at the end. Don't touch `FeatureReader*` or `AppCoverPile*.swift`.

**The specification.** `A/LibrarySeriesRoute.kt`, `A/LibraryPileRoute.kt`, `A/LibraryFoldTopBar.kt`, `A/LibraryTopBar.kt`, `A/AppLibraryBrowseController.kt`; `F/LibraryHeader.kt`, `F/LibrarySeriesPile.kt`, `F/LibrarySortControls.kt`, `F/LibraryFoldBar.kt`,
`F/LibraryFoldMetrics.kt`, `F/LibraryBrowsePreferencesStore.kt`, `F/LibrarySearchPanelParts.kt` (`A` and `F` as in part 1). What it looks like: scene `issues` of `../docs/design/loop-system/screens/Yabai.html`, and
"Slice 5" in `../docs/design/loop-system/motion/LIBRARY_BUILD.md`.

## What the page is

The page of a series is the Library's own page with another pile. The issues lie as the pile in front, the next one on top, over their own colour; the list of issues lies over it, slides up, and the bar takes the cover, the words and the line. **The fold, the pile, the strip, the pane and the
bar learn nothing about series:** every value comes from outside, as for the coming page of a list. If one of them needs a new value, give it a plain name (`leadingRoom`, a command, a heading).

- `LibrarySeriesPageState` keeps a `LibraryFoldPage` of its own and gives it `librarySeriesPile` of **all** issues of the series in canonical order (`sourceItems`, not `visibleItems`): search, filters and the order of the grid leave the pile alone. Its pages and the time left come as in
  `LibraryPileRoute`. Off the main actor when the series is long; one series of 1,300 issues must not hold up a frame, and a new progress for one issue doesn't rebuild 1,300 words (twelve lie on the pile).
- While the series' own books aren't known yet (`pendingSeries`, a restored key) the page shows the quiet pile and the loading grid, in the same page. The step from pending to known must not replace the view, or the place in the list and the push animation are lost. One owner for both would be simplest.
- It is still pushed in the `NavigationStack`: the system's push, and the way back by the edge swipe **must keep working** although the navigation bar is hidden. Use what the app has (`appInternalBackAction`, `LibraryTopBar`, the list page in `ListsTab.swift`) and say in the report how you made sure.
  `AppInternalBackAction.swift` is being repaired on another branch (today its gesture sits beside the content and gets no touch; its callers stay as they are). Call it where a swipe should go back and leave that file alone: the repair arrives with a merge. While
  selecting and while searching, the swipe takes back that first, as now.
- The light clock (`LibraryStatusBar`) belongs to whichever of the two pages is in front: over the series' colour it is light too, and it goes when a book opens. During the push there must be no moment with a dark clock. One owner for the marker is better than two.
- The reader opened from the pile and closed again: the pile lies at the next issue (`keepFront == false`, `bookIsClosed`).
- iPad: the same page in two panes, the pile beside the list, with Back at the start of the bar. "Hide shelves" works there and is remembered with the Library's.

## The bar

- At the start: a round Back, "Back to source library" (`leadingRoom` 52, `FoldBackRoom` in the Kotlin: the small cover and the words of the closed bar start that much further in). Its tap leaves the series; while searching it is "Clear search" and clears.
- No name of the source and no connection word over the covers, except when the source is offline: then the word stands beside Back, since the page can't say it elsewhere.
- At the end: "•••" with what it has now plus "Series details" (the button of today's page goes into the menu, first), and in front of it one place for a command. `LibraryPileCommand` (icon, label, count, description, selected, press) replaces `LibraryInProgressButton`: "In progress" is one of these, the series' download will be
  another in part 3. Until then the series' place shows the Downloads button of today.
- The name of the series isn't written twice: it is the title of the words under the pile, and of the bar when closed.

## The list of issues

- The heading is "Issues 25", "Volumes 11", "Books 7" (`LibrarySeriesKind`), plain text, no menu of views. With a search or a filter the count is what is shown, and a search says "Results" as in the Library.
- Unread first or Issue order: `LibrarySeriesOrder`, `librarySeriesGrid`. The chip says the chosen one ("Unread first") and opens the same menu as the Library's sort, with these two and the cover size below. One choice for all series on this device: key `library_series_unread_first` in the
  store of the browse preferences, true unless it was changed, stored only when it is false. It never changes the source's own order. Changing it scrolls to the first row as a new sort does, and the covers move to their places.
- **Trap:** only the grid takes the new order. The reader's next issue, the selection, "download what is left" and the search keep the issues in reading order. While the first order is being worked out, show the loading grid rather than the other order for a moment.
- The alphabet strip stays away in a series. Filters stay where a series has any.
- Tiles as now: "Issue 12", its state under it. Large sizes too.

## Search in a series

The dock's Search searches this series, as now. The field says "Title or number". Rows are "Issue 12", not the series' name in every row (`searchResultTitle`), the heading says "Issues", and the button "Show all 12" (`inSeries` in the Kotlin). "Show all" leaves the results in the page's own list with the bar's "Clear search".
The search field over today's list goes.

## What goes

`LibrarySeriesReadingCard`, `LibraryReadingCard` and its text helpers that nobody else uses, `LibrarySeriesPageTopContent`, `LibrarySeriesBar`, `LibraryHeader`, `LibraryHeaderBlock`, `librarySeriesSummary`, `hasTopContent` and the header row in `LibraryScreen`, `LibraryScreenState`, `LibraryFoldMoves` and the viewport
tracker, if only the old page used them; their tests too. Look before you delete: `git grep` each name in `Sources`, `Tests`, `../YabaiUITests`. `plainPage` stays for a library without a pile (nothing in it, or not connected), as simple as that lets it be. Every file of `YabaiUITests` must still compile: change
what refers to a removed identifier and list these tests in the report. Keep the identifiers that still make sense.

## Tests

The Kotlin's tests for the order, its store and the words. A series of 1, 2, 24, 25 and 1,300 issues through the page state. The pile unchanged by search, filter and order; the grid's order after a change; reading order kept for the reader and the selection; pending to known keeps the screen's identity; the bar with and without `leadingRoom` at
rest, half way and closed; right to left; largest text; High Contrast; Reduce Motion. A rendered page on a phone and in two panes. A body counter: scrolling the list wakes no tile and no word.

**Before you finish:** `lockf -k /tmp/yabai-heavy.lock scripts/kit-test.sh --filter 'YabaiUITests|FeatureLibraryTests|FeatureLibraryShelvesTests|AppCoreTests|YabaiAppTests|FeatureListsTests'`, once, on the final code.

**Report** in `reviews/loop-library-kavita-2-series-swift.md`, short: what you built by file, what went, what differs from Android and why, which app tests changed, questions, the commands and their last lines. No paths of this Mac, no names of work services.
