# Brief 2: the page of a list (iPhone)

For a fresh Codex session, 27 December 2026. Second of three jobs. Brief 1 (the drawer) is done; read `reviews/loop-lists-1-swift.md` and use its pieces. Brief 3 adds the way from a folder to this page.

**Rules and files** are those of `reviews/loop-lists-1-brief.md`: read its first two paragraphs. Filter for tests: `FeatureListsTests|YabaiUITests|YabaiAppTests`.

**The look** is the prototype's `ListPage` on the phone (`../docs/design/loop-system/motion/src/lists.js`: `say`, `next`, the constructor's phone branch; `src/app.css`: `.listpage`, `.say`, `.facts`, `.resume`, `.tools`, `.stick`, `.front`, `.grid`).
There the page has the Library's two layers. Another session builds those now and they are not on this branch. So: **one `ScrollView`**, the header scrolls away, the sheet with the books follows. Put the container alone in
`UserListPageLayers.swift`, `UserListPageLayers<Header, Sheet>`, so that exactly this file is replaced later. Don't copy that session's code.

## 1. The page comes over the drawer, not onto a navigation stack

`ListsTab` shows the page in a `ZStack` over `ListsScreen` instead of `navigationDestination(isPresented: pagePushed)`. For now it appears and goes with a plain fade; brief 3 replaces that. The drawer stays alive below it (its scroll place), hidden
from VoiceOver and from touches while the page is there. The editor, the reader, a book's page, Filters and Add books keep opening as today, now from `ListsTab`'s own stack level; check each. The page owns its bar: the system navigation bar stays hidden.
Coming back from an editor, a reader or another tab finds the page as it was. `host.pagePushed` keeps its meaning. Back order stays: book selection first, then the page.

`YabaiUI/AppInteractiveBack.swift` (new): `appInteractiveBack(enabled:, onChange: (share, velocity), onEnd: (Bool commit, velocity))`, a left `UIScreenEdgePanGestureRecognizer` like `AppInternalBackAction`'s (attach, detach, nothing on the Mac), but with `.began/.changed/.cancelled`.
Commit when `share > 0.5` or the finger leaves with more than 400 points a second, never when it goes back. The decision is a pure function with a test. In this job the page uses it only to close at the end.

## 2. The header: `UserListHeader.swift`, rewritten

The deep colour of the list's first book (brief 1's tones) from the top of the screen to the sheet, under the status bar; an empty list has the plain ground with normal ink. Status bar text light over the deep colour, normal once the bar has the page's ground (look at how `YabaiRoot` does it for the comic
reader; if that needs a file that isn't yours, say so in the report and leave it).

- **Bar**, 52 high, sticks to the top: Back (`.ArrowBack`, "Back"), then the name, small and one line, only after the large one has scrolled under the bar, then the tools. Round buttons on glass over the deep colour (`LoopReadingControl` with `loopOverReadingArt`, as the reading card had; use it, don't edit it). Once the sheet's top
  reaches the bar, the bar takes the page's ground and ink. The change follows the scroll with a `visualEffect` or a Bool that flips once, no state per frame.
- **Name**: 800 32/1.12 Manrope, tracking -1.6, left at the gutter + 4, up to three lines (all of it at accessibility sizes). `package` style constants, brief 3 needs them. Header trait.
- Caption (`state.caption`) 650 15/1.3 in the second ink. A description below it when there is one, three lines, a tap shows all.
- **Facts** 13.5: count in heavy ("22 issues", "5 books", "13 titles": brief 1's `countLabel`), then `state.headerSummary`'s other parts without the count twice, then total pages if the library knows them for every book. Leave out what isn't known.
- Smart list: its rules as quiet chips in the second ink, in one line that scrolls sideways; a tap edits as today. Stalled and magic shelf: their sentence.
- **Resume row** (`.resume`): the small cover, "Continue · page N" / "Read next" and the title, an arrow in a circle; today's `state.next` and `onOpenBook`. Not for collections.
- Empty list: "No books yet. Pick titles from your library." and the primary "Add books", `empty-list-add-books`.

**Tools** in the bar: `+` "Add books" when the list takes books, and ⋯ "More for this list". Nothing may get lost: today's page has commands "Add books", "Edit", "Change filters" and the switch "Keep the next N downloaded" between header and books; the first books now start higher, so Edit and Keep move into ⋯
("Edit", "Order and books"; "Keep the next N downloaded" with its line as supporting text and a tick when on). Extend `listPageMenu` / its caller; the order there: change filters, add, edit, select, keep, rename, pin, hide, delete. If the native menu has no tick, add the state to its supporting text and its accessibility value.

## 3. The sheet

`ground` of the page, corners 28 on top, the small grip line is only for the two layers later: leave it out. First line: "Books 22" / "Titles 13" / "Series 4" (20/26 as today, count in the second ink), at the right Filters, order (the pill says the order: "List order"), and Select, as today's conditions. With large text
they wrap as today. Under it the selection panel while books are selected (sticks below the bar, so that it doesn't scroll away: that is better than today). Then the grid: today's three columns, numbers, checks, dimming of read books, menus, series rows of a collection, and all its empty texts. Finished shows each book's stars as `state.shown` says.
The books are lazy as today. Hundreds of books must scroll without the header's work.

`state.scrolled`, `onScrolledChanged`, dialogs (rename, delete, remove an imported book) and all identifiers stay. Changed identifiers or labels: list them in the report, for the app tests; correct `ios/YabaiUITests` only where they don't compile.

Landscape and iPad: the same single column, header text and grid inside the safe area; from 700 points of width five or more columns of 140 at least (`UserListPageDefaults.cellSizeDp`).

## 4. Tests and pictures

`YabaiAppTests/AppListsHostsTests` and the `FeatureLists` page tests hold; new ones for menu contents by kind of list, facts by kind, the back decision, page over drawer (drawer hidden from accessibility). Hosted renders in Graphite and Paper at 393 × 852: your own list with a book being read, a smart list with rules, a server's
reading list that is read-only, Finished with stars, an empty list, a list in selection, accessibility text, 852 × 393. Contrast of all header text on the deep ground. Look at the pictures and correct what is wrong.

**Report**: `reviews/loop-lists-2-swift.md`, as brief 1 asks, plus one paragraph: what exactly the page needs from the Library's two layers (state, snapping, heading, ground), by behaviour.

## Since brief 1

Changed after your colleague's report: `ListHosts.folderArt` is one object for the frame's life, the folder's shadow is 11, the drawer is no longer clipped (its header is opaque and the content runs under the tab bar),
`listsOverviewCoverLiesInItsFolder` looks for the cover in the fan. `DesignTokensTests.sourceProvenanceMatchesIncludingUsageAndSchema` fails on `main` too and is fixed on another branch: leave it.
