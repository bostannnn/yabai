# Names and titles

The rail, the drawer and the iPhone's tab bar already say where you are, so a screen never repeats its own name. The library dropped its "Kavita" and "Grimmory" headers in 9.11; every other screen follows the same rule.

## The rule

1. **No screen-name titles in content.** Journal and a source's library start with their content: the period, the reading card. No "Journal" eyebrow. Settings is the exception: its hub has no content of its own to start with, so it starts with its name.
2. **The bar names only a page you went into.** A page opened from another screen shows Back and its name in the bar: "Theme", "Kavita", "Filter chips", "In progress". A top-level screen's bar has no name: the library's bar holds its search field ("Search Kavita"), the journal and the settings hub have no bar at all. A ☰ stands at the start of a top-level bar only where neither the dock nor the rail fits (a phone on its side).
3. **A title that is the content stays.** A series' name, a Kavita list's name, the journal's period ("October 2026"), a list's name on its page, a book's title on its page and a first-launch question ("Where are your books?") are content, set in `display-title` (the period in `period-title`).
4. **Say it once per surface.** A sheet's header names the sheet ("Filters", "Downloads"); nothing under it repeats that. A reader panel's header does not repeat the book title the reader bar shows. The shelf browser's tabs name the shelf and count it, so its bar does not.

## Examples

| Screen | Bar | First content |
|---|---|---|
| Library home | Search Kavita · Downloads · ••• | the reading card |
| Series | ← · Search Neon Ronin · ••• | the series name in `display-title`, its summary |
| Shelf browser | ← · Search shelves · ••• | the shelf tabs (In progress 3 · Up next 1 · Finished 12) |
| Journal | no bar; ☰ stands on the period's line where neither the dock nor the rail shows (a phone on its side) | October 2026 ‹ › with Month · Year |
| Lists | Search lists · New list · ••• | the reading order under way, else Your lists |
| A list | ← · Search The Long Eclipse · ••• | the list's name in `display-title` |
| Settings hub | none | "Settings", then the Appearance group |
| Settings, Expanded | none | hub: "Settings"; page: its name ("Theme") on the same line |
| Settings page (Compact, Medium) | ← Theme, the name in the heading face (28) | the page's first line |
| A page opened from a settings page | ← Edit account, back to that page; on Expanded beside the hub, on the line of "Settings" | the page's first line |
| Book page, filters, downloads | (sheet) | `AppPanelHeader`: Close, and the title where the sheet has one |
| Drawer | — | the sources, under a `group-label` "Sources" |

On the iPhone the tab bar replaces the drawer and holds search (`AppTabBar`), so a top-level bar has no ☰ and no search field: the Library tab's bar starts with the source button (the source's icon and name), the one place a top-level bar carries a name, because it is the control that changes it. Pages you opened are as above, with the name beside Back rather than small and centred.
