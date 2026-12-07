# AppTabBar (iPhone)

The navigation on the iPhone: the system's floating tab bar, in place of the drawer. Decided 2026-12-07 for the iOS port; the Android app keeps the drawer on Compact.

- **Tabs:** Library, Lists, Journal, Settings, in that order. The app opens on Library.
- **Search** is the round button beside the capsule (the system's search tab). A tap turns the bar into the search field at the bottom, above the keyboard, and searches the tab you were on: the current source's library, or the lists. On a series page it searches the series; on Journal and Settings, the current source's library.
- **Sources** are not tabs. The Library tab's top bar starts with the source button (the source's icon and name, `keyboard_arrow_down`); its menu lists the connected sources in the user's order, then "Add a server" while one is unconnected. The Library tab remembers its source.
- **It shrinks while you scroll down** to the current tab's icon, and comes back on a scroll up or a tap. It is hidden in the readers and on first launch.
- **No "continue reading" strip above it** (the system's accessory slot stays empty). The reading card on the library home does that job; adding the strip later touches nothing else.
- **It is the screen's name**, like the rail: nothing on a top-level screen repeats it, and a page you opened keeps Back and its name in the top bar while the tab bar stays.
- **Sizes and glass are the system's** (`TabView`, a search-role tab, minimise on scroll down, as of iOS 26; check the names at the slice). The app sets only the tint: the selected tab takes `primary-container` (in a character theme `primary`). Content scrolls under it and ends `content-bottom` 24 above it.
- The top-level screens are portrait only; see `layout.md` ("The iPhone").
