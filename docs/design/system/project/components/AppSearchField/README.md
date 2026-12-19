# AppSearchField

Loop search uses a capsule and a 15 pt or sp label. The default minimum height is 46 pt on iOS and 48 dp on Android. Hosts can supply their own height. Keep the search glyph, a hint that names the scope, Clear for a populated query and the optional trailing connection status. Show focus with an accent edge.

- Kit: `AppSearchField(query, onQueryChange, placeholder, containerColor, trailingContent, onClick, onSearch)`.
- In the library bar it is centred on the bar, up to 640 (see AppTopBar). The placeholder says the place: "Search Kavita", "Search Neon Ronin", "Search shelves".
- **The library bar's field is a door, not a field**: `onClick` makes it a button that opens the search panel (`AppSearchPanel`), where you type. While a search is applied to All books (after Show all) it shows the words and Clear.
- `onSearch` is what the keyboard's search key does; without it the key only hides the keyboard.
- On a dialog, pass `AppSearchFieldDefaults.dialogContainerColor`.
