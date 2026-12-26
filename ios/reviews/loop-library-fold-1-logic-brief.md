# Brief 1 of 4: the numbers and the books behind the new Library (iPhone, slice 3 of the Library plan)

For a fresh Codex session. Android has it. This part draws nothing: the app looks the same after it.
The four parts run one after the other: 1 this one, 2 [the header and the bar](loop-library-fold-2-header-brief.md),
3 [the page](loop-library-fold-3-page-brief.md), 4 [what goes](loop-library-fold-4-cleanup-brief.md).

**Rules.** This is a personal project. Load no skills from your own global instructions, use no work tools and nothing outside this
repository. Read `AGENTS.md`. Write only under `ios/`. No commits, no `git stash`, no simulator, no `xcodebuild`. Every build or test
goes through the lock: `lockf -k /tmp/yabai-heavy.lock scripts/kit-test.sh --filter '<targets>'`; waiting for it is normal. Make no
second build folder: the disk is nearly full. While you build, run only the unit tests of the targets you change; I run the rest once at the end.
The Mac is short of memory: **one** combined test run when the code is finished, and a second only if it failed. Not one per target, and none to see whether something compiles so far.
Another session writes `FeatureReader*` and its own new files in `YabaiUI`: leave those alone.

**The specification** is the Kotlin in `../feature/library/src/main/java/com/example/unifiedreader/feature/library/`: `LibraryFoldMetrics.kt`,
`LibraryPileModel.kt`, `LibraryFoldState.kt`, `libraryInProgress` and `LibraryFoldStart` in `LibraryFoldList.kt`, `ShownPile` and `near()` in
`LibraryFoldPage.kt`, `seriesOf` in `LibrarySeriesContinuationResolver.kt`; in `../feature/library-shelves/…/shelves/`: `LibraryPileEntries.kt`,
`pile` in `LibraryShelvesState.kt` and `LibraryShelvesStateComputer.kt`. Their tests: `LibraryFoldMetricsTest`, `LibraryPileModelTest`,
`LibraryPileEntriesTest`, the new one in `LibrarySeriesContinuationResolverTest`. One Swift file per Kotlin file, the same names.

## 1. The header's measures: `FeatureLibrary/LibraryFoldMetrics.swift`

- Line by line, points for dp. Everything counts from the lower edge of the status bar, except the header's share and its limits, which include it.
- `libraryFoldMetrics(width:height:statusBar:fontScale:content:)`, `coverAt`, `booksAside`, `wordsTop`, `coverCenterY`, `range`,
  `libraryFoldGoal`, `libraryFoldEndsBetween`, `libraryStartsUp`. Lengths are `CGFloat`, shares are `Float` as in the pile.
- `libraryListSlidesUp(size:fontScale:)` uses the iPhone app's own `LoopReadingLayout.paneWidth` for the pane. Only an iPad has one: a phone is
  upright outside the reader.
- **Text size.** `fontScale` is what `@ScaledMetric(relativeTo: .body)` makes of 1, held at 2, Android's largest. One small helper beside the metrics
  does that and nothing else reads a text size for the header.
- Every test with its numbers, and the fixture `Tests/FeatureLibraryTests/Fixtures/LibraryFold.json`, made from the Kotlin (windows, text sizes, both
  contents, `coverAt` in eleven steps, touches). I make it before you start. Lengths may differ by 0.01.

## 2. Where the list is: `FeatureLibrary/LibraryFoldState.swift`

`@MainActor @Observable public final class LibraryFoldState`, the only position there is.

- `offset` is how far the list is scrolled, 0 with the header open. `move(to:)` takes it from the scroll view and is called on every frame. `scrolled` is
  `offset` held within `0...range`, `listTop` is `range - scrolled`, `progress`, and `pose`, which is 0 or 1 from half way on with Reduce Motion.
- **iPhone only:** `pulled` is how far the list has been pulled below its place (`max(0, -offset)`): there is a rubber band and a refresh. The books go down with
  the list then, so the wheel gets the gap above them. `listTop` contains it, `progress` doesn't.
- **Trap:** whoever reads `offset`, `scrolled`, `listTop`, `progress`, `pose` or `pulled` in a view's body is evaluated on every frame of a scroll.
  `isUp` (from half way on), `held` and `range` are stored and written only when they change. Write `offset` only when it changes, and hold it at
  `range` plus a little when the list is further down: a scroll through a thousand covers then wakes nobody.
- `goal(velocity:)`: held means up, otherwise `libraryFoldGoal`. `LibraryFoldSnap: ScrollTargetBehavior` uses it: a target between open and up goes on or back; a
  target in the list stays. `context.velocity` counts from 120 points a second as a flick. See `FoldSnap` in `YabaiApp/LoopFoldTrial.swift`, which was tried on a
  simulator. While held, a target below `range` becomes `range`, whatever the speed.
- Leave out Android's own fling, its delay after a scroll and its stretch at the edges: the system does those here.

## 3. The books

- `FeatureLibrary/LibraryPileModel.swift`: `LibraryPileEntry`, `LibraryPileSeries`, `LibraryPile`, `LibraryPileBook`, `libraryPileMost` (12),
  `libraryPileOf`, `LibraryPileWords`, `libraryPileWords`. `libraryReadingTimeLeftLabel`, `shortPlace` and `LibraryReadingOrderCard` exist; open
  `shortPlace` to the module, make no copy. A words object is `Equatable`: the views compare it. The reading order's card holds a closure, so a book is not.
- Words exactly as on Android: "Issue 4 of 12", "Volume 3", "Up next", "Not started", "9 more after it", "The last one", "212 pages", "Continue", "Read".
  Up to 24 issues the line has parts, above that it has none.
- `FeatureLibraryShelves/LibraryPileEntries.swift`, `LibraryShelvesState.pile`, the computer that fills it, `LibrarySeriesContinuationResolver.seriesOf`. Keep the order of the
  Kotlin's `LinkedHashMap` (`ModelStringMap`), and its stable sort: two books read at the same moment keep their places. Swift's `sorted` doesn't promise that, so say in a test
  that yours does.
- `libraryPileOf` and `libraryPileEntries` are `O(books)`; they run with every progress change, so no scan of the catalogue per book.

## 4. The page's object: `FeatureLibrary/LibraryFoldPage.swift`

`@MainActor @Observable public final class LibraryFoldPage`, what the header, the list and the bar share. No views.

- Holds `fold: LibraryFoldState`, `pile: AppCoverPileState`, `metrics`, the books as they lie there, their words, `isLoading`, and what a tap does (`read`, `details`).
- `update(_ pile: LibraryPile)`: `ShownPile` of the Kotlin. While the pile moves (`pile.isMoving`) the books keep their places, and the last update is taken when it
  rests. After that the front book stays in front if it was looked for (`settled > 0` before), otherwise the first one is. The same ids in the same order only change words.
- `bookIsClosed()`: the pile opens at the first book each time the reader closes.
- `measure(size:statusBar:fontScale:)` builds the metrics only when something changed. While `held`, the height stays what it was: the selection's bar takes room from the page, and
  the covers keep their size while they make way for it.
- `near()`: the front one and its two neighbours, each once, also with one or two books. `readFront()` runs the reading order's own way in if the book has one.
- `libraryInProgress(source:filters:viewCounts:onPile:)`: the count for the button, whether the list shows only them, and the filters after a tap. Nil for less than two, unless it is
  shown. It counts with `withView` and `libraryView`, as the heading's menu does.
- `libraryFoldStart(saved:before:startsUp:)`: where a new list opens. A saved row in the list stays; else a list that was up stays up and one that was open stays open, with its offset; the
  first one opens up only in a low window. Rows count as they do now: 0 is the window, 1 the heading, the covers from 2.

## 5. Small things in `YabaiUI`

- **How a swipe feels is still being chosen.** It lives in `AppCoverPileSwipe.swift`, `AppCoverPileState.swift` and `AppCoverPileTurns.swift` and nowhere else. `LibraryFoldPage` sets `pile.swipe = .standard` once, and nothing in the
  Library knows more about it: not the other cases, no speeds, no `spread`. Don't change those files beyond the points below.
- `pileRamp` becomes public. `AppCoverPileState.restock(books:front:)`: other books, or another order, with one in front at once. `AppMotion.listFold`: damping 1,
  stiffness 190, mass 1, an `Animation` like its neighbours.
- `AppIcons.PileN` draws the glyph `pileN`, which I have put into `Generated/LoopPaths.swift`, with a stroke of 1.9. Add it to the glyph test.

**Before you finish:** `lockf -k /tmp/yabai-heavy.lock scripts/kit-test.sh --filter 'YabaiUITests|FeatureLibraryTests|FeatureLibraryShelvesTests'`, once, on the final code.

**Report** in `reviews/loop-library-fold-1-logic-swift.md`, short: what you built by file, what differs from Android and why, how far the fixture differs,
questions, the commands and their last lines. Keep paths of this Mac and names of work services out of it: the repository is public.
