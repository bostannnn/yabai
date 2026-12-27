# Brief 2 of 2: the page of a list on an iPad on its side

For a fresh Codex session, after [part 1](loop-list-page-1-brief.md) and [its report](loop-list-page-1-swift.md). **The same rules**; read them there. One combined test run at the end
(`FeatureListsTests|FeatureLibraryTests|YabaiUITests|YabaiAppTests`).
Exception to "nothing in `FeatureLibrary`": in `LibraryPileLayer.swift` you may make `PileField` and `PileGround` `package`, with a `package init` and `package var body`. Nothing else there changes, and nothing about lists goes into it.

**The specification** is `ListPageWide.kt`, `ListPanePlaces.kt`, `ListIntroduction` in `UserListHeader.kt`, `rememberListPile` in `ListPagePile.kt`, and the words under "A list's page", "On a landscape tablet", in
`../docs/design/system/project/components/ListsScreen/README.md`. How the Library does it on an iPad is `FeatureLibrary/LibraryFoldPane.swift`: the same pane, the same width, the same way of hiding.

## 1. The page: `FeatureLists/ListPageWide.swift`

Used when `listPaneWidth(…)` gives a width: a list with books, room for a pane, text under 1.3. In every other case the page of part 1. The two share the grid, the headings, the dialogs and the state; turning the iPad keeps the selection, the filters and whether the pane is hidden.

- **At the left the Library's pile** with the list's books in the list's own order, the next unread one in front, read ones too: a `LibraryFoldPage` the page keeps for the open list, filled by `update(listPagePile(…))`,
  `LibraryPileLayer(inPane: true)`, `LibraryPileWindow`, over `PileField` in `PileGround`. The words, Read, Details and the long press work as in the Library; Read opens the book through the list (`onOpenBook`), Details through `itemActionContext.onOpenItemPage`.
  Filters and Hide finished narrow the grid only. A new order or a book that was read updates the pile without a jump while it is moving (`LibraryFoldPage.update` handles that).
- `listPagePile` runs off the main actor and only when the list, its books or the facts change. The facts (catalogue, progress, pages, time left) come from `ListsTab` in `YabaiApp`, from the same values `LibraryPileRoute.update` uses. Pass a value, not a closure over the whole state,
  so that a list doesn't rebuild with every change in the app. A server's series list (`ServerCollection`) has a pile of its series.
- **At the right the sheet,** from just below the clock, with the round upper corners. One row stays over the covers: Back, the name (26, ExtraBold, one line) with its count ("48", "17 of 64"), the button that hides the pane (the Library's glyphs, spoken "Hide the books in front" / "Show the books in front"), Filter and order, •••.
  The covers scroll under it. Below it, scrolling with the covers, one line with what it is and how much is read ("Your list · Kavita and Local · 24 read"), Add books and Edit at its end (Change filters for a smart list, neither for a list that can't be changed), the description, the rules, then the covers.
  If the row is too narrow, Filter and order go into a second row, as in `LibraryBesideFrame.Commands`; the name gets shorter first.
- **While books are picked** the selection takes that row, in the same height, so the covers stay where they are; the pile is dimmed (0.42) and takes no touches. The pane stays.
- **The pane hides as in the Library on the iPad:** no slide. The small book with its name and progress goes into a bar on the colour over the whole width (`LibraryFoldBar`, with `fold` moved to its range), a tap reads on, and the sheet begins under that bar with more columns. The button in the row brings the pane back.
- Beside the rail the colour begins below the clock (`PileGround` does that). `flight.colorUnderClock` stays false there, as today.
- Large text up to 1.3, right to left, Reduce Motion, High Contrast (its own grounds), VoiceOver order: the row, the line, the covers, then the pile.

## 2. The flight

- **The folder's covers fly into the pile**: `paneTargets` with the visible books of the pile, the front one, whether it was turned and whether the pane is hidden. They land exactly on the pile's own covers, size and place (the pile's numbers: `LibraryFoldMetrics.cover`, `coverTop`, and the poses of
  `AppCoverPile`; calculate them, or take frames without touching `FeatureLibrary`), in the pile's order of depth, with its shade behind the front one. The pile's covers wait until they have landed.
- **The name doesn't fly here, it fades** with the folder's words, and comes with the sheet. `ListFlightPlan.name` becomes optional. The sheet comes from the trailing edge, as in `ListPageWide.kt` (`sheetBelow`), the pile's words with the rest.
- Back and the swipe back go the same way. After the pile was turned only the front cover flies home, to its own slot in the folder if it has one, else to the first. From the hidden pane the same with the small book.
- A list whose folder isn't on the screen fades, as today.

## 3. Tests and pictures

Behaviour tests: the row, the pile's front and order through the page, hiding and coming back, selecting without a moved cover, targets of the flight. One hosted render test at 1180×820 with the rail's inset: the page, one book picked, the pane hidden, a narrow window without a pane, into
`.build/loop-list-page/`, Paper and Graphite. Look at them and correct what is wrong. The count of body evaluations while the pile is turned: the grid isn't built again.

## Report

`reviews/loop-list-page-2-swift.md`, as in part 1.
