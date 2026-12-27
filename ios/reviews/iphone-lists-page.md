# The page of a list on iPhone and iPad, in the Library's two layers

Only after the folder that becomes its list is committed and merged. Android has it since 27 December (merge 5d62f0c8 in local `main`): what it
is under "Lists as folders" in `docs/design/loop-system/implementation/STATUS.md`, the rules in `docs/design/system/project/components/ListsScreen/README.md`
("A list's page"), pictures in `output/captures/loop-list-page/Compare.html` of the worktree charming-tesla-8f7002 (`after/phone-*.jpg` is the phone).

**On the iPhone and an upright iPad**
- The header stands still in the folder's colour; the sheet with the books goes up over it, the header fades under it, the bar takes the
  list's name in the colour's ink. "Books 48", Select and the joined pair Filter and order stay at the sheet's top (from 1.3 times the text they scroll away).
- An empty list you pick shows the outlines of the covers to come on its sheet, fading out downwards (`ListEmptyPlaces.kt`).
- A list's name is in Manrope ExtraBold, on the folder and on the page. Check that no list name is in another font.
- A book counts as begun when the Library says so (`readingStatus`), not from the first percent: "Read next" until then.
- The keyboard of a search leaves when a list opens; the clock stays readable over the selection bar.

**On an iPad on its side**
- The list's books lie in the Library's pile at the left, in the list's own order with the next unread one in front, read ones too
  (`ListPagePile.kt`: `listPagePile`, `nextToRead`, tests `ListPagePileTest`); the pane hides as in the Library.
- One row over the covers: Back, the name with its count, the pane's button, Filter and order, •••; one line under it with Add books and Edit at
  its end. While books are picked the selection takes that row, so the covers stay where they are.
- The folder's covers fly into the pile; the name doesn't fly, it fades. The colour reaches the clock when the page does (`flightWindow`, `isUnderClock`).

**How:** the three things from slice 3 that work with any books: `LibraryFoldPage`, `LibraryPileLayer` with `LibraryFoldBar`, `FoldList`
(see "What the next pieces should know" under "Slice 3 on iPhone" in `LIBRARY_BUILD.md`). Nothing about lists goes into them. Logic by fixtures from Kotlin.
The session iphone-pile is working on slice 5 (Kavita) at the same time and changes the page of a series and the grid's tiles: keep to the Lists
files, and ask it first (SendMessage) if you need a change in the fold, the pile or `FoldList`.
