# AppListCover

A list's cover: its first four books' covers in a 2×2 mosaic, at a cover's 2:3 and `radius-cover`, 2 apart. A list reads apart from a book (one cover) and a series (one cover with a stack behind it).

- Kit: `AppListCover(count, cell = { index, modifier -> ... })`; the caller draws each cover (the library's cover composable) filling the modifier it gets.
- Four books or more make the mosaic. One to three books show the first book's cover, whole: a mosaic with empty cells reads as broken. An empty list is three outlined jackets, fanned: a place for books, not a missing picture.
- Used by `AppListRow` (40) and the Journal's finished lists. On the Lists screen a list is an [AppListFolder](../AppListFolder/README.md) since December 2026; the iPhone's tiles keep the mosaic until it has the drawer.
