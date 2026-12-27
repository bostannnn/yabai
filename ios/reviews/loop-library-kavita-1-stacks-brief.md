# Brief 1 of 3: the next issue, and a series as a stack (iPhone, slice 5 of the Library plan)

For a fresh Codex session. Android has it. The three parts run one after the other: 1 this one,
2 [the page of a series](loop-library-kavita-2-series-brief.md), 3 [another library, and downloads](loop-library-kavita-3-change-brief.md).

**Rules.** This is a personal project. Load no skills from your own global instructions, use no work tools and nothing outside this
repository. Read `AGENTS.md`. Write only under `ios/`. No commits, no `git stash`, no simulator, no `xcodebuild`. Every build or test
goes through the lock: `lockf -k /tmp/yabai-heavy.lock scripts/kit-test.sh --filter '<targets>'`; waiting for it is normal. Make no
second build folder. Run only the unit tests of the targets you change: **one** combined run when the code is finished, and more only if it failed.
Don't touch `FeatureReader*`, or how the pile is swiped (`AppCoverPile*.swift` in `YabaiUI`).

**The specification** is the Kotlin. `F` is `../feature/library/src/main/java/com/example/unifiedreader/feature/library`, `A` is `../app/src/main/java/com/example/unifiedreader`:
`F/LibrarySeriesNext.kt`, `F/LibrarySeriesPile.kt`, `F/LibraryPileModel.kt`, `F/LibrarySeriesStacks.kt`, `F/LibraryHeader.kt`, `F/LibraryItemCards.kt`, `F/LibraryGridCoverCard.kt`, `F/LibraryCoverActionCard.kt`, `F/LibrarySupport.kt`, `librarySeriesMissing` in
`F/LibrarySeriesDownloads.kt`, `A/AppSeriesStackResolver.kt`, `LibraryPileEntries.kt` in `../feature/library-shelves`, `kavitaIssueNumber` in `../data/kavita`. Read their tests too.
"Slice 5 on Android" in `../docs/design/loop-system/motion/LIBRARY_BUILD.md` says what was decided and why. One Swift file per Kotlin file, the same names.

## 1. One rule for the next issue

- `librarySeriesNextIssue` changes: an issue that was only opened isn't started (`readingStatus()`), and a series nobody began has no next issue. New: `librarySeriesFront`, `LibrarySeriesStack`, `librarySeriesStack`,
  `librarySeriesGrid`, `librarySeriesPile`, `librarySeriesMissing`, `LibrarySeriesKind` and `librarySeriesKind`, `LibrarySeriesOrder`.
- `LibraryPileModel.swift` follows the Kotlin of today: `keepFront`, `description`, `overallShare`, "Read again", "All 12 read", "The last unread", "12 of 214", grouped numbers. `LibraryFoldPage.update` with `keepFront == false` goes to
  the first book when the one in front was finished, as `ShownPile` in `F/LibraryFoldPage.kt` does.
- `LibraryPileEntries.swift`: the Library's pile shows `librarySeriesFront` of each series, and a series that was only opened isn't on it. Twelve are taken after that. No scan of the catalogue per book.
- The progress line of the pile and of the bar is drawn in parts only if each part is at least 7 points wide (`PileProgress` in `LibraryPileWords.swift`; see the Kotlin's `LibraryPileWords.kt`); otherwise one line with `overallShare`.
- Fixtures made from the Kotlin, already there: `Tests/FeatureLibraryTests/Fixtures/LibrarySeries.json` and `Tests/DataKavitaTests/Fixtures/KavitaIssueNumbers.json` (range, number, volume name, result). `titles.json` and `dtos.json` there are new too where the
  rule changed them. In `LibrarySeries.json` an issue is its place in the list, id `i0`, `i1`, …; `form` says how it is numbered: `issue` "4", `volume` "v4", `half` "4.5", `named` "4" with the title "The Lamp 4", `none` nothing; the series is "Moth Parade", the title "Moth
  Parade 4", source Kavita, CBZ. `progress`: place, fraction, finished, page, pages, read at. `next`: place, being read. `stack`: front, then behind. `missing`: every third issue (places 1, 4, 7, …) is on the device. `pile`: place, index in the series, read at, title, line,
  share, parts or null, facts, action, spoken; every even place has 1000 + place pages, and `time` is what is left for every book. Never change a fixture to pass a test; tell me instead.
- `kavitaIssueNumber`: Kavita numbers a manga volume without chapters -100000. It becomes "v2" from the volume's name.
- `LibrarySupport.kt`'s labels in a series: a volume is "Volume 2" and doesn't say its number twice (`withoutIssueNumberPrefix`).

## 2. A comic series in the grid is a stack of real covers

Today `ComicPile` draws the front cover twice more behind itself. Now the front is the next issue and behind it lie the two after it.

- `AppCore/AppSeriesStackResolver.swift` is the Kotlin's resolver. It reads the members once per window with their numbers and cover addresses, off the main actor, and returns one stack per root. A series with one issue in the database shows that issue's cover and nothing behind it.
- `FeatureLibrary/LibrarySeriesStacks.swift` holds the stacks of the grid: `@MainActor @Observable`, one per `LibraryScreenState`. It asks for the visible rows and one screen after them (`librarySeriesStackTargets`), never while a fling is going (use the delay the cover prefetch
  uses), remembers 256 and drops the old ones in a batch, asks again after a new progress or a new cover generation, and keeps the old covers on screen until the answer is there.
- **Trap:** a dictionary that a tile's body reads wakes every tile when one answer comes. Each tile observes its own entry only (one small observable per series, or the entry goes into `LibraryGridCellModel` so that `Equatable` keeps the others asleep). Test it with a body counter like `pileBody`: with 60 tiles, an answer for one wakes one.
- **Trap:** nothing here may run per frame of a scroll. The viewport tracker already reports the visible rows; use that report.
- The front cover comes in the grid's size. Until its file is there the tile keeps the picture it shows, not a placeholder; the covers behind come in the size `ShelfPreview` and use `onCoverVisible`, so that they are stored too. While they are missing, today's shaded copies stand there. Not more than three
  pictures per tile are decoded, and the two behind only at the size they are drawn.
- A manga read from the right stacks to the left: `seriesReadingDirectionFor`. In a right-to-left language SwiftUI has already turned the offset round, so both together stack to the right again.
- What a tap, the menu, the selection, the sheet of a book and its flight do doesn't change: they mean the series, not the issue in front. VoiceOver adds "next: Issue 4".
- An EPUB series, or one from Grimmory's books, keeps today's drawn edges.
- While books are being selected the stack stays.

## 3. The number of issues is said once

A comic series' tile says "4 issues" three times now: on the cover, in the author's place and in the last line. As on Android (`GridLabels`, `countOnCover`, `repeatsNumber` in `F/LibraryGridCoverCard.kt`): the badge on the cover only when the tile has no caption; the second line is dropped when it repeats the
title, the number or "N issues"; the last line keeps it. The same for "Issue 12" with "Issue 12" under it. Check the search rows for it too (`F/LibrarySearchResults.kt`).

## Tests

The Kotlin's tests with their numbers, the two fixtures, the resolver on an in-memory database, the lookups (fling, 256, an answer that comes after the list changed is dropped, an error leaves what is there), the body counter, a rendered tile with real pictures
behind it (left, right to left, one issue, none known). Put the generated pictures where the render tests put theirs, not into git.

**Before you finish:** `lockf -k /tmp/yabai-heavy.lock scripts/kit-test.sh --filter 'YabaiUITests|FeatureLibraryTests|FeatureLibraryShelvesTests|DataKavitaTests|AppCoreTests|YabaiAppTests'`, once, on the final code. If the tests of the app's own target have another name, use that.

**Report** in `reviews/loop-library-kavita-1-stacks-swift.md`, short: what you built by file, what differs from Android and why, fixture differences, questions, the commands and their last lines. Keep paths of this Mac and names of work services out of it: the repository is public.
