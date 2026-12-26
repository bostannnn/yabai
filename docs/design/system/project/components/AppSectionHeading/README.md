# AppSectionHeading

The heading on the page ground above a grid or a list: `section-heading`, 20 at weight 790 on every width, `on-surface` (a character theme's `label-accent`), with an optional count in 15 at weight 650 `on-surface-variant`, and optional actions at the end of its row.

- Kit: `AppSectionHeading(text, count)`; the caller puts actions (Filters, sort, Hide finished) after it in the same row.
- **A heading that is a menu** (`onClick`, `onClickLabel`; `onChoose` on iPhone): the library's heading names what the grid shows, and a tap opens a [LoopMenu](../LoopMenu/README.md) that changes it. A 16-unit arrow in `on-surface-variant` follows the count, the target is 48 high, and TalkBack and VoiceOver read it as a heading and a button with the count as its value and what a tap does ("Choose what shows"). A heading without a choice has no arrow (decided 2026-12-26).
- It sits **on the gutter line**, flush with the grid under it, `heading-gap` 8 above it.
- Use it for the library's All books, a search's Results, the shelf browser, and the Lists screen's sections (Your lists, Kavita reading lists) and a list page's books.
- Not inside panels (a panel's title is its own) and not in sheets (`AppPanelHeader`, then `sheet-label`s).
- **Count under the text** when the row is too narrow for the heading, its count and the actions at their whole labels: the count (and a menu's arrow) moves onto a line of its own under the text, still one heading, and the actions keep their labels (the iPhone's All books row; see LibraryHome; decided 2026-12-13).
