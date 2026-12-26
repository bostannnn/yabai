# Brief 3 of 4: the list that slides over the books (iPhone, slice 3 of the Library plan)

For a fresh Codex session, after [part 1](loop-library-fold-1-logic-brief.md) and [part 2](loop-library-fold-2-header-brief.md). It gives the app its new Library.
[Part 4](loop-library-fold-4-cleanup-brief.md) removes what it replaces: here the old shelves and their pages only lose their way in.

**Rules.** Those of part 1. Changed here: `FeatureLibrary/LibraryScreen.swift`, `LibraryScreenState.swift`, `LibraryViewportTracker.swift`, `LibraryScrollRestore.swift`, `LibraryTopBarControls+Views.swift`, and
`YabaiApp/LibraryRoute.swift`, `LibraryTopBar.swift`. None of them may grow; new code goes into new files (`LibraryFoldList.swift`, `LibraryFoldMoves.swift`, `LibraryFoldPane.swift`, `YabaiApp/LibraryPileRoute.swift`).

**The specification** is the Kotlin: `LibraryScreen.kt`, `LibraryFoldList.kt`, `LibraryFoldState.kt`, `LibraryGridOverlays.kt` in `../feature/library/src/main/java/com/example/unifiedreader/feature/library/`; `LibraryPileRoute.kt` and
`LibraryFoldTopBar.kt` in `../app/src/main/java/com/example/unifiedreader/`; what a reader sees: `LoopLibraryPileTest.kt` and `LibraryFoldTest.kt` in the `androidTest` folders. Then "On a phone the books you are reading lie behind the list" in
`../docs/design/system/project/components/LibraryHome/README.md` and, in `../docs/design/loop-system/motion/LIBRARY_BUILD.md`, slice 3 with its table and "The iPhone's trial".

**How it looks:** Android's pictures are in `../../library-phone-157d08/output/captures/loop-library-phone/` (`now`, `states`; the prototype's own in `prototype`). Look at the ones you need; the iPhone should show the same.

## 1. The page

From back to front: the page's ground, `LibraryPileLayer`, and over it a column of the bar (59 high) and the list.

- **The `ScrollView` starts at the bar's lower edge** and goes on under the tab bar. So it cuts the covers off there by itself, the bar's buttons and the list never share a touch, and the refresh wheel stands below the bar. No mask.
  It has a constant round clip at its upper corners (28): it is the list's edge while the list is up.
- Rows as today, with the same numbers: 0 the window (in the place of the old card), 1 the heading, from 2 the covers. Saved positions stay valid.
- `LazyVStack(pinnedViews: .sectionHeaders)`, the heading as the header of the section with the covers. It isn't pinned from a text size of 1.3 on, in a low window, and while tags are suggested: there it would take the covers' room.
- **Few books:** the covers (or the empty view's words) are at least as high as the window below the bar and the heading, so that the list can come all the way up. A least height, no measuring.
- **The header is measured from the whole window**, safe areas included. The tab bar hides on the way down and changes the safe area: the header may not change its size then.

## 2. The position

- One `onScrollGeometryChange` calls `fold.move(to:)` at once, in the same frame, never through the tracker's queue.
- **Trap, measured on a simulator:** while the system refreshes, it adds the wheel's 60 to `contentInsets.top`, and `contentOffset.y + contentInsets.top` is 0 again although the list lies 60 lower. The covers would then lie under the wheel. Take the
  offset against the inset that the list has at rest, which is 0 here.
- `LibraryFoldSnap` from part 1 ends a throw. Whatever else stopped the list between open and up (a keyboard, VoiceOver, a turned tablet) is taken on by the goal without speed once the scroll is idle.
- `bringUp()` and `open()` scroll with `ScrollPosition.scrollTo(y:)` inside `withAnimation(AppMotion.listFold)`: the system follows that spring (measured). `open()` goes to the first cover and then to the books; from further than
  80 rows it jumps first; while held it ends at the list's first row. With Reduce Motion both jump.
- **Reduce Motion:** the list itself scrolls as ever, the books don't travel: the header turns into the bar at half way, with a cross-fade (`AppMotion.effects`).

## 3. The tracker

`LibraryViewportTracker` learns the new leading rows. Its queue, its restoring and its performance stay.

- **Trap:** a pinned heading has a new frame on every frame of a scroll. Never measure where it is. Its height, and the window's from the metrics, give the frames of rows 0 and 1.
- A cover under the pinned heading isn't visible: the first row is the first one below it. A row that is asked for (a letter, a restored place) comes to rest below it, with the grid's gap.
- Open is `(0, 0)`. Just up is `(1, 0)`, not the first cover. Between them is `(0, offset)`, and that is never where a visit is restored to: it goes on or back.
- `AppLayout.contentTop` is only the top margin of pages without a header.

## 4. When the list moves by itself

- **Held:** while picking books, for results, and while adding to a list. The list comes up and stays; a pull ends where it was. If it came up only for that and still lies at its first row, it opens again afterwards.
- While picking, the heading stays, as on Android: nothing under the finger may move when a cover's menu starts it. The old rule that a selection hides the shelf and the heading (`showsSelectionGridOnly`, `restAtTop`) goes for this page.
- **A picked filter or view** brings the list up. **Another order, library or view** leaves the header as it is (`libraryFoldStart`): the list starts at its own first row if it was up. So does the jump to the top when a new book arrives in a list sorted by Date added.
- The Library tab tapped again, Back to top and the clock in the status bar open the header.
- After the reader closes, the first book lies in front.
- The letters show only while the list is up, start below the heading and mark the first cover below it. Back to top counts from the first cover on: the way up over the books isn't a way down the list.
- The dock hides and comes back as today (`LibraryDockTravel`).

## 5. The bar

- `LibraryFoldBar` carries the source's name with its menu, the connection's pill, the button with the number, Downloads and More, all in white on the colour (`loopOverReadingArt`). The name keeps its room last: the pill loses its word first, then the
  name shortens. The pill still tries again; while checking it says so.
- Results: Close and the name as today. Picking and adding to a list: `LibrarySelectionTopBar`, in white, on the colour, in the same 59 where it fits, else as high as it needs.
- "Hide shelves" and "Hide Continue reading" go, except for the pane of an iPad (section 7).
- **The status bar is white** over the colour, in Paper too, and only while the Library's pile is on the screen: not in a series, another tab, a sheet or the reader. Tried on a simulator (iOS 27.2): iOS doesn't do it by itself, and
  neither `toolbarColorScheme(.dark)` with the navigation bar hidden nor a clear navigation bar does. What works is a second, clear `UIWindow` above
  the app's, which lets every touch through and whose root controller has `preferredStatusBarStyle` `.lightContent`. One small iOS-only file in
  `YabaiApp`; the window exists only while the pile is on the screen, and it must not become the key window.
- High Contrast: the raised surface, the theme's ink, edges as on the other tools. Seen in part 2's pictures: the round tools over the colour (`LoopReadingControl` with `loopOverReadingArt`) are
  white discs with a white icon there. They were made for the light header, which goes; over the deep colour they look like `LoopPileGlass`: the theme's ground with an edge in the ink.
- With large text the source's name and the number touch in the gallery (`.accessibility2`, 393 wide). In the app the name shortens first and keeps its middle on the tools' middle.

## 6. Which page has the books

`LibraryPileRoute.swift`, the Kotlin's rules: none in a series and where there is nothing to lie on (empty, not connected, out of reach without books). Those pages look as they do today, with today's bar.
While it is searched, the library keeps the pile it had. While it is read from the device, it is loading. `pileToShow` is the rule: books or no longer loading → as it is now; a library
on its first sync has nothing in progress yet and gets the short header at once; else the pile it had. Only a pile that isn't loading is kept. Port `LibraryPileRouteTest`'s cases for it. `LibraryFoldPage` belongs to the route, one for each source's home, and outlives a visit to another tab.
Reading time, page counts and the reading order's card come from where the old card took them. A tap reads, "Details" opens the book page out of the front cover.

A reading progress that comes in changes words, not the list: `isReaderProgressUpdate` and the retained presentations stay as they are, and the grid's bodies don't run for it (`LibraryObservationTests`).

## 7. An iPad

- Upright, or in a window without room for a pane: the same page as a phone, with the cover 200 × 300. In a window under 480 high it starts with the list up and the books are a pull away. A phone is always upright here.
- **On its side** (`libraryListSlidesUp` is false): the books lie in the pane, open and still, and the list stands beside them. The colour runs along the whole upper edge, behind the status bar and the whole bar; the list's ground
  starts below the bar at the pane's edge with a round upper corner. The pane's height is the window's; with large text it scrolls by itself. Its touches are the window's from part 2.
- The button that hides the shelves takes the pane away with a fade, without sliding, and the list gets its width. The bar then looks as if folded: the small cover, its title, "Continue". `shelvesHidden` stays for this alone.
- Filters open in the pane's place, as today, and the pane comes back after them with its book.

## 8. Tests

- Unit tests on the Mac, in the manner of `LibraryViewportTests` (a hosted window and a real scroll view): the two traps above, every row of section 4, the places of section 3 after restoring, few books, a list that gets short while it is up, a filter that changes
  the number of books, a size that changes in the middle of the way. `LibraryScrollWorkTests`: a scroll through the list builds no more bodies than before.
- `YabaiUITests/LoopLibraryPileTests.swift` with the names and questions of Android's `LoopLibraryPileTest` that XCTest can ask, on the synthetic library, with identifiers `library-pile`, `library-list-top`, `library-in-progress`, `library-continue`. You can't run it and
  I run it only before a version. Change other app tests only where they wouldn't compile, and name them.

**Before you finish:** `lockf -k /tmp/yabai-heavy.lock scripts/kit-test.sh --filter 'YabaiUITests|FeatureLibraryTests|FeatureLibraryShelvesTests|AppCoreTests|YabaiAppTests'`, once, on the final code. A test with waits can fail on a busy Mac: run
that group again with `--no-parallel` before you call it a fault. iOS-only code can't be compiled here: read it twice.

**Report** in `reviews/loop-library-fold-3-page-swift.md`, short, as in part 1: also which rows of the table have a test, which need a picture, and what of the old Library has no way in any more.
