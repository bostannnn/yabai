# Brief 2: a trial of the list that slides over the pile, in two ways (iPhone, before slice 3 of the Library plan)

For a fresh Codex session, 26 December 2026. A throwaway screen, Debug only. It answers one question: **which way of holding the header shows no gap
between the list, the bar and the front cover in a hard throw?** The answer goes into slice 3; this code doesn't, so keep it small and plain.

**Rules.** This is a personal project. Load no skills from your own global instructions, use no work tools and nothing outside this
repository. Read `AGENTS.md`. Write only the files named below, all under `ios/`. **Another Codex session is finishing `YabaiUI`,
`LoopPileGallery.swift` and its hook in `YabaiRoot.swift` in this same folder:** read them, don't change them, and edit `YabaiRoot.swift` last, with one small insertion. If something of theirs
doesn't compile for a moment, wait and try again. No commits,
no `git stash`, no simulator, no `xcodebuild`. Every build or test goes through the lock:
`lockf -k /tmp/yabai-heavy.lock scripts/kit-test.sh --filter 'YabaiAppTests'`; waiting for it is normal.

**Read first:** "Slice 3" in `../docs/design/loop-system/motion/LIBRARY_BUILD.md`, the pile you build on (`YabaiUI/AppCoverPile*.swift`, `LoopCoverField.swift`, `reviews/loop-pile-1-brief.md`), `YabaiApp/LoopPileGallery.swift`
(books, pictures, launch arguments: reuse them), and Android's fold for the numbers, read-only:
`git show b69f5853:feature/library/src/main/java/com/example/unifiedreader/feature/library/LibraryFoldMetrics.kt` (also `LibraryFoldState.kt`).

## Files

- `YabaiKit/Sources/YabaiApp/LoopFoldTrial.swift`: what both ways share. `LoopFoldTrialPage.swift` and `LoopFoldTrialBehind.swift`: one way each. All `#if DEBUG`.
- `YabaiKit/Sources/YabaiApp/YabaiRoot.swift`: show the trial instead of the app when the launch arguments hold `-YabaiFoldTrial page` or `-YabaiFoldTrial behind`, and always
  when the compilation condition `YABAI_FOLD_TRIAL` is set (and `DEBUG`), next to the gallery's hook. The app's own start must not run then: no database, no preferences.
- `YabaiUITests/LoopFoldTrialTests.swift`.

## The page

As in the Library, on a phone held upright; other shapes may look odd.

- The header: `LoopCoverField` from the very top of the screen, on it the tools' row (a library's name and three `AppIcon`s, still), `AppCoverPile` with 8 to 12 books and the words
  (title, author, one line of progress). 57 % of the screen high, 420 to 540. The bar is Android's `LibraryFoldBar` plus the status bar.
- The list: a heading row, then 500 books in three columns in one `LazyVStack` of rows, cover 2:3 with two lines of text below, on the theme's ground with a round
  upper edge (28) and a hairline, like the Library's. Its pictures come from the gallery's books; **every cell loads its own**, away from the main actor, decoded at the
  cell's size, keeping only about three screens of them, so the trial has the Library's load. Without pictures: draw 24 different covers once and
  treat them the same (the owner's phone has no folder).
- The movement, from the scroll offset and nothing else: the list covers the header; the front cover goes along `coverAt(progress)` into the bar (160 wide becoming 34), the
  neighbours gather in the first half (`gathered` = progress × 2), the words are gone after a third, a small title and the percentage stand in the bar in the last third. At the bar's
  lower edge the list is cut off: it never shows under the bar.
- Pulling down: the list goes down with the finger, the header stays, and the colour behind goes on below it: no strip of another colour.
- A scroll that would end between open and bar goes on or back (a `ScrollTargetBehavior`): over 42 % of the way, or by the direction of a flick.
- The pile turns under a sideways swipe on the header's part of the page, and the page scrolls under a vertical one.

## The two ways

Everything that has to fit the list's edge to the pixel (the edge itself, the front cover, the bar) follows the way's own mechanism. What only fades may come a frame later.

1. **`page`: a plain row above the `LazyVStack`.** The header is the first row of the scroll view's content, held in place by `visualEffect` (its proxy's frame in `.scrollView`), and the
   list comes up over it. The front cover's scale and place and the words' opacity are `visualEffect`s too, never state. Once the list is up the bar has to lie over it: a second piece of the
   same content, above the list and held the same way, whose opacity switches in its `visualEffect` at the moment the list's edge reaches it, so it can't be a frame late.
2. **`behind`: a layer outside the scroll view.** The first row is a transparent window that takes the touches; the header lies behind the scroll view and gets the offset from
   `onScrollGeometryChange` through one `@Observable` value that only its modifiers read. The scroll view is cut off at the bar's lower edge by a mask that never moves.

If a way can't be built as written, build the nearest thing that works and say exactly what stopped you.

## Marks, for the recording

With `-YabaiFoldMarks` (and a switch on the page) the page draws, without soft edges and above everything in its layer:

- the list, in its own content, a strip 4 high from its upper edge down, x from 0 to 16, pure magenta (1, 0, 1), cut off with the list at the bar;
- the header, moved by exactly the value and mechanism that moves the front cover, a strip 4 high at the place where it believes the list's upper edge to be, x from 16 to 32, pure
  cyan (0, 1, 1). In `page` this needs a piece that isn't covered by the list: put it above the list;
- the front cover, moved the same way, a square of 12 at its centre, pure yellow (1, 1, 0).

I go through a recording frame by frame and measure how far the strips are apart, so any lag has to show in them. Don't draw both from one value.

## Switching

At the bottom, over the list, a small bar on a raised surface: `AppSegmented` (or what the kit has) with "In the page" and "Behind it", a switch "Marks", and "Late frames 3 of 140": a display link counts,
from the moment the list starts to move until it rests, frames that came more than half a frame late. Changing the way goes back to the top. Identifiers: `fold-way-page`, `fold-way-behind`,
`fold-list`, `fold-late`.

## The test

`LoopFoldTrialTests` (simulator only, `Loop QA` devices): for each way launch with `-YabaiFoldTrial <way> -YabaiFoldMarks` and the covers' folder from `LOOP_PILE_COVERS`, wait for the first
covers, then six hard throws up and back down (`swipeUp(velocity:)` with 6,000 points a second and the reverse until the top is reached again), one slow drag through the whole fold and
back, one drag released half way. Pause half a second between them. Attach a screenshot open, half way (hold a drag) and up. Check in the end that the header is open again and that a tap on the first
book under the open header hits that book.

**Before you finish:** `YabaiAppTests` and `YabaiUITests` (the package's, with the source rules) pass. iOS-only code can't be compiled here: read it twice.

**Report** in `reviews/loop-pile-2-trial-swift.md`, short: how each way is built, what stood in the way, what only a simulator can show, the commands and their last lines. No paths
of this Mac and no names of work services in it.
