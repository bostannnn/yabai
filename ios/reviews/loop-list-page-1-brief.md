# Brief 1 of 2: the page of a list in two layers, on an iPhone and an upright iPad

For a fresh Codex session. Android has it. The two parts run one after the other: 1 this one, 2 [the iPad on its side](loop-list-page-2-brief.md).

**Rules.** This is a personal project. Load no skills from your own global instructions, use no work tools and nothing outside this repository. Read
`AGENTS.md`. Write only under `ios/`. No commits, no `git stash`, no simulator, no `xcodebuild`. Tests go through the lock:
`lockf -k /tmp/yabai-heavy.lock scripts/kit-test.sh --filter '<targets>'`; waiting for it is normal. **One** combined run when the code is finished
(`FeatureListsTests|YabaiUITests`), a second only if it failed. The Mac is short of memory.
Another session is changing `FeatureLibrary` (the fold, the pile, the grid's tiles) and `AppCore`: change nothing in `FeatureLibrary`. Use what it offers.
No new module, package or dependency. No raw SwiftUI controls, literal colours, fonts or dp in features (rule tests; `Color.clear` counts). Never raise a baseline.

**The specification** is the Kotlin in `../feature/lists/src/main/java/com/example/unifiedreader/feature/lists/`: `UserListPage.kt`, `ListPagePhone.kt`,
`ListPageSheet.kt`, `ListEmptyPlaces.kt`, `ListPagePile.kt`, `ListPanePlaces.kt` (`paneTargets`), `UserListHeader.kt`, `ListBooksHeading.kt`, and the tests `ListPagePileTest`, `ListPageLayersTest`.
The words are under "A list's page" in `../docs/design/system/project/components/ListsScreen/README.md`. The Library's version of the same movement is in
`FeatureLibrary/LibraryFold*.swift`: read `LibraryFoldHeading`, `LibraryFoldState` and `LibraryFoldScroll` for how it stays smooth.

## 1. Logic, by fixtures: `FeatureLists/ListPagePile.swift`, `ListHeaderPose.swift`

- `ListPileFacts` (items, progress, pages, time left), `listPagePile(name:books:library:)` returning `LibraryPile`, `listPaneWidth(size:scale:empty:)` over the iPhone app's own
  `LoopReadingLayout.paneWidth` (its `largeType` from 1.3 as in the Library: use the same comparison), `paneTargets`, `listHeaderPose`.
- `Tests/FeatureListsTests/Fixtures/ListPage.json` is made from the Kotlin and is already there; add `resources: [.copy("Fixtures")]` to the test target. `piles`: `books` is `[id, percent or -1, gone]`;
  an id `cN` is issue N of "Ink" (CBZ, Kavita, `series` and `issueNumber`), `sN` issue N of "Salt", `pN` a PDF "Book N"; the catalogue is c1…c30, s1…s6, p1…p20 **reversed**; the percent is the
  progress (100 is finished, -1 none); pages are `{p3: 72}`. Compare `next`, and per pile book id, pages, the series' count and index, and `begun`. `headers` is
  `[height, room, scroll, remaining, translation, alpha]`, `targets` the arguments of `paneTargets` and its pairs `[slot, id]`. Port the tests of the two Kotlin files too.
- **A book counts as begun when the Library says so** (`readingStatus() == .IN_PROGRESS`), not from the first percent. `resumeLabel` in `UserListPage.swift` still asks `fraction > 0`: correct it ("Read next" until then) and look for
  the same mistake elsewhere in `FeatureLists`.

## 2. The page: replace `UserListPageLayers.swift`

One scroll view under the bar. Its first row is the header; under it comes the sheet.

- **The header stands still** in the colour of the list's first book while the sheet goes up over it, and fades (`listHeaderPose`). A header taller than the room first scrolls until its last button can be
  reached. Its buttons work while it is visible, and a drag that begins on it scrolls the page. Once invisible it takes no touches and VoiceOver skips it.
- **The sheet** has the page's ground and `radiusSheet` corners, passes over the header up to the bar and stays there. The covers go under its round upper edge, never over the colour beside the corners. Pulled down past the top, the sheet
  goes down with the finger and shows colour, not ground. A short list still fills the page, and it can always be scrolled so far that the sheet reaches the bar (Android's `LibraryFoldTail`).
- **"Books 48", Select books, Filter and order** stand at the sheet's top and stay there while the covers scroll under them; from 1.3 times the text size they scroll away. While books are picked, the selection actions stand there instead,
  at the same height if the text allows, so the covers don't move. Nothing else is pinned.
- **The bar** never scrolls. Once the name in the header is covered, the bar shows the list's name in the colour's ink: the bar now stays on the colour the whole way up, so it no longer turns to the page's ground. Its height and its buttons stay as they are.
- `flight.colorAtTop` therefore is true for every list with books, in every place of the scroll. High Contrast keeps its own grounds as today.
- **Beside the rail** (`\.loopRailVisible`; an iPad on its side with large text, or a narrow window) the colour begins below the clock with a round upper left corner, like `PileGround` in `FeatureLibrary/LibraryPileLayer.swift`: a white
  clock on the pale rail can't be read. An empty list's quiet ground may go up under the clock.
- **An empty list you pick** (there is a `firstBooksAction`): on the sheet stand the outlines of the covers to come, in the grid's own columns and gaps, fading out downwards to nothing (`ListEmptyPlaces.kt`), drawn, without rows,
  buttons or words for VoiceOver. An empty list that fills itself keeps its panel with the reason.
- Everything the page does today stays: sorting, hide finished, filters, the description that opens, rules as pills, collections as rows, the keep-downloaded switch in •••, the context menus, dialogs, the animation of changed rows, large text up to accessibility sizes.

**The flight must go on working** (`ListFlight*.swift`, `ListFlightTests`, `ListFlightRenderTests`). It needs the frame of the name, of the first covers and of the sheet's top, all without the scroll's effect on the header, and `places.scrolled`:
true once the first covers no longer lie where the folder's would go. `FlightPart(.field(height:))`, `.sheet`, `.rest`, `.words` keep their meaning. The sheet that comes up during the flight begins at the sheet's rest.
Also: **the colour reaches the clock when the page does.** Today `colorUnderClock` waits for the landing. It becomes true as soon as the growing window reaches the middle of the clock (`isUnderClock` in `ListFlight.kt`), and on the
way back false when it leaves it. Take the presented value (`presented(_:during:)`, `swipe`), and write the observed property only when it changes.

**When a list opens, the keyboard of the search leaves,** and it doesn't come back on Back by itself.

**Speed.** A scroll must not rebuild the page. Read the offset only in small modifiers or `visualEffect`; keep the grid lazy; a list can have 5,000 books. Say in a test that scrolling doesn't evaluate the page's body, as the Library's tests do.

**Traps found before.** A scroll view rests past padding around a `scrollTargetLayout`: make the space the first item. No `.accessibilityElement(children: .contain)` around controls that reach past the safe area over a scroll view. A white clock can't be had
from the page itself: `YabaiApp/LibraryStatusBar.swift` does it, asked by `ListsTab`.

## 3. Tests and pictures

Behaviour tests through the types above. One hosted render test (as in `LoopListPageRenderTests`) that writes the open page, half way, all the way up, an empty list and a short list into `.build/loop-list-page/` at 393×852, in Paper and Graphite; look at them yourself and correct what is wrong.

## Report

`reviews/loop-list-page-1-swift.md`: what was built, where it differs from the Kotlin and why, what you didn't check, what the test run said. No paths of this Mac, no names of work services: the repository is public.
