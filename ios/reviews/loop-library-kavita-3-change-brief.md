# Brief 3 of 3: another library pushes its books in, and one button downloads what is left (iPhone, slice 5 of the Library plan)

For a fresh Codex session. Parts [1](loop-library-kavita-1-stacks-brief.md) and [2](loop-library-kavita-2-series-brief.md) are built; read their reports
[1](loop-library-kavita-1-stacks-swift.md), [2](loop-library-kavita-2-series-swift.md) and `AGENTS.md` first.

**Rules.** As in part 1: no skills from your global instructions, no work tools, nothing outside this repository, write only under `ios/`, no commits, no `git stash`, no simulator, no `xcodebuild`, tests only through
`lockf -k /tmp/yabai-heavy.lock scripts/kit-test.sh --filter '<targets>'`, one combined run at the end. Don't touch `FeatureReader*` or `AppCoverPile*.swift`.

**The specification.** For the look and the times `F/LibraryPush.kt`, `F/LibraryLending.kt`, `A/LibraryRoute.kt`; for the downloads `F/LibrarySeriesDownloads.kt`, `A/LibrarySeriesRoute.kt`, `A/AppSeriesDownloadSize.kt`, `KavitaSeriesDownloadSize.kt` in
`../source/kavita`, `chapterSize` in `../data/kavita/…/KavitaApi.kt`, with their tests (`A`, `F` as in part 1). "Slice 5" in `../docs/design/loop-system/motion/LIBRARY_BUILD.md`.

## 1. Another library

Today a change of the source fades the whole page. From now on the pages stand side by side in the order of the source menu (`inRailOrder`), and the books of one push the books of the other: sideways on a phone, up and down where the iPad shows two panes. The colour of the new books
comes in over the old one, the list changes in its place, and **the bar stands still**.

**One stage in the app's host** (`LibraryHost`, `LibraryRoute`; a file of its own), not SwiftUI's transitions: with `.id` and `.transition` a change turned round half way builds a third page and loses the first one's place.

- `LibraryStage`, `@MainActor @Observable`, holds the pages that can be seen, lowest first: usually one, two during a change. A page has its `LibraryScreenState`, its source and four targets that are written inside `withAnimation`: `side` (0 its place, -1 a page before, 1 a page after), `ground`, `paper`, `content` (opacities).
  The parts of the page read these in small modifiers (`offset`, `opacity`), so SwiftUI moves layers and no body runs per frame.
- A new source: is its page still on the stage, it is that same page (same state, same place in the list, same view); otherwise a new one is laid on top, set beside the shown one without an animation, and moved in the next update. Then every page gets `side` from its place in the menu relative to the shown one. The order comes from the user's own source order; a
  new order during a change doesn't move anything.
- `ground`: a page with another one below it goes from 0 to 1 when it comes and back to 0 when it leaves. The lowest one stays 1. The coming ground leaves out the place of the list (from its top corners down; beside the pile from its start), because the old list still lies there: **the dark ground must never shine through the list.**
- The list, in two beats: first what lies on the old paper goes (90 ms), then the new list comes over it (210 ms after those 90, `AppMotion`'s screen fade). The lowest page fades only its `content` and keeps its paper; a page above another fades `paper`, that is the whole list. Turning round uses the same rule from the other side, so nothing needs to know that it was a reversal.
- `side` and `ground` use one spring: stiffness 150, damping 1, mass 1, no bounce. Put it beside `AppMotion.listFold`. A change on the way keeps its speed.
- When the last animation has ended, everything but the shown page leaves the stage. Use the completion of `withAnimation` with a counter: the end of an animation that was turned round means nothing. The leaving page isn't updated any more, takes no touches, isn't read by VoiceOver, its pile can't be swiped, and it lets go of its tasks when it goes.
- Clip at the list's edge: books that leave go behind the list and never over it, and on an iPad not over the rail.
- **The bar is one bar above the stage** and belongs to the shown source at once: name, buttons, badge, number in progress. The pages keep its height free. The small cover and the words of a closed bar are the page's books and move with them, below the buttons. The source menu that was just used closes as it does today.
- The clock: light when the shown page stands on colour, from the first moment, also after turning round. One owner, as in part 2.
- A list that was up stays up, one that was open stays open (`libraryFoldStart` does that now).
- A page without books (nothing in it, not connected, still loading) has no pile to push: its ground is the paper, and it changes in the two beats as a whole.
- Reduce Motion: nothing travels; books, colour and list cross-fade in the same time. High Contrast: the grounds are one colour, so only the books move.
- Leaving a series for another source, a source that is removed while it moves, the tab changed or a book opened in the middle: end at once, with the right page alone.

## 2. Download what is left

- `librarySeriesMissing` (part 1), `LibrarySeriesDownloads` and the place for a command in the series' bar (part 2). The button says the number and the down arrow, aloud "Download 14"; while its files are in the queue "Downloading 14", and a tap opens the queue; nothing left: a check, "On this device", not a button. It is there only when the
  files on the device are known (`seriesFilesKnown`), never for a source without downloads. Offline it is there but off.
- A tap asks first, in the kit's dialog: "Download 14 issues?" (or "1 issue", "3 volumes", "2 books"), below it "Asking Kavita how large they are", then "About 570 MB", or no line when it isn't known. "Not now" and "Download". The size may come late or never and never blocks the button. Closing the dialog ends the question to the server.
- For two seconds after "Download" a second tap does nothing; if the queue took nothing by then, the button works again.
- The size: `KavitaSeriesDownloadSize` line by line: up to 60 all, above that 24 of them scaled up, four at a time, six seconds at most, at least half must answer. `GET api/Download/chapter-size`, with the session and the key as the download uses them; **the key never appears in an error or a log.** Another source: no line.
- `downloadSizeLabel` with the Kotlin's numbers.
- On a phone this button stands in place of the Downloads icon in a series, on an iPad beside it.

## 3. What Android corrected since part 1

Kotlin moved on after its review. `git show <commit>` from here shows each; take over what has a counterpart on the iPhone, and only that. `LibraryFold.json` and `LibrarySeries.json` are already generated anew, so their tests fail until you do: `compact` in a window, `batches` (missing files with nothing, one and all of them in the queue) in a series.

- `e0c2d0d0`: a series with one issue says "The only issue" ("volume" for a manga), and its line is "Issue 1", not "Issue 1 of 1".
- `a466543a`: a manga's tile counts volumes: "4 volumes", with `comicCountLabel` and `seriesCountLabel` in `CoreModel` in place of the copies in `LibraryGridCoverCard`, `LibraryPageSort`, `LibraryBookPageModel`, `UserListPage`, the badge on a cover without a caption and `SeriesGrouping`. Lists that count issues stay as they are.
- `f556b89b`, the Library's part: the pile takes a series from its issues and not from the shelves (`libraryPileEntries`, `hasContent`, `allItems`, the retained presentations); `librarySeriesDownloadBatch` (the button names only what nobody has asked for yet, "Downloading" only when everything has been asked for; it is part of section 2);
  a series' cover never keeps the picture of the issue before (`LibraryJacketIdentity`); `compactWords` in a low window with large text; the offline badge takes no taps while the bar is folded; a download asks for the members of a container only and once per series (`downloadSeriesMembers`); a new order of a series is a new place in the grid (`libraryScrollContextKey`, if the iPhone can show the fault);
  a genre finds the same books in the grid, the count and Select all however a book spells it (`buildFilteredGridRootsQuery`, `holdsName`; look first whether the iPhone's query has the fault). The rotation (`rememberSaveable`) is Android's own.
- `24b7364f`: a right-to-left series lies the same way on its details; a book opened from its details never shows twice (the holds of the film and of the sheet are apart; only if the iPhone's `SheetCoverFlight` shares one flag); a book that leaves the pile never asks for a book that isn't there any more.

## Tests

The stage as a model with a hand-driven clock or by its targets: A to B; back half way; A to B to C; A to B to C to A; a source removed; Reduce Motion; the completion of a turned change ignored; the same `LibraryScreenState` after turning round. Rendered at a few fixed positions, on a phone and in two panes, with bright test colours for the ground:
no pixel of the ground inside the list, no book over the list, the bar the same in every picture. The Kotlin's tests of the downloads and the size, the request with its path and header, cancelled when the dialog closes.

**Before you finish:** `lockf -k /tmp/yabai-heavy.lock scripts/kit-test.sh --filter 'YabaiUITests|CoreModelTests|CoreDatabaseTests|FeatureLibraryTests|FeatureLibraryShelvesTests|FeatureListsTests|AppCoreTests|YabaiAppTests|DataKavitaTests|AppKavitaTests|FeatureNavigationTests'`, once, on the final code.

**Report** in `reviews/loop-library-kavita-3-change-swift.md`, short: what you built by file, what differs from Android and why, what you could not check without a device, questions, the commands and their last lines. No paths of this Mac, no names of work services.
