# AppBookRow

One row for a book in a list: a 40 wide cover, the title in the book serif at 18 (as on its cover's caption; Manrope only where the serif has no letters for it), one line under it at 13 `on-surface-variant`, an optional trailing value or action.

- Kit: `AppBookRow(title, cover, onClick, contentPadding, supporting, trailing, leading)` and `AppBookRowLine(text, color, maxLines)` for the usual line; `AppBookRowDefaults.coverWidth` 40.
- The title is one line. `titleMaxLines` 2 is for a list where the end of a title tells rows apart, as the volumes of one series do in Downloads.
- The journal's What you read, a journal day's books, the downloads list and a list page all use it.
- A list in an order you set numbers its rows: `AppBookRowNumber(n)` in `leading`, 15 SemiBold `on-surface-variant`, right-aligned in 24, 14 before the cover. A book that left the library keeps its row at 55% from the copy saved with the list.
- 14 from the cover to the text; the caller pads the row to its surface's inset. A row on the page ground (See all's list in the library) takes `inset` 20 at its sides too, inside the gutter. Progress, when shown, is an `AppProgressBar` under the line.
