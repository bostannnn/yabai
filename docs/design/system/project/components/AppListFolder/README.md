# AppListFolder

A list as a folder in a drawer. Loop's scene is Lists in the [motion prototype](../../../../loop-system/motion/index.html?idea=lists). Android has it since December 2026; the iPhone follows.

- Kit: `AppListFolder(words, tones, covers, onClick, size, places, dim, cover)`; `AppListFolderWords` holds the name, one line and small marks, `loopCoverTones` of the list's first book gives the colour. `AppFolderPlaces` tells a page that grows out of the folder where its name and covers are.
- **Size.** 196 high and 112 apart on a phone, 236 and 132 in a tablet's columns (`AppListFolderDefaults.phone()` and `.tablet()`), corner 26, a light upper edge, a shadow that falls up on the folder behind. Larger text gets up to 64 more of both.
- **Words.** The name 20 from the start and 19 from the top, 22 ExtraBold (20 on a tablet), two lines at most. Under it one line of 13: how much is in it or how far you are, then where it lives or what it is: "5 books · Your lists", "9 of 22 read · Kavita", "13 titles · Fills itself". A list with a series in it counts titles, because a series isn't a book. `keep` stands before the line of a pinned list, `tune` before one that fills itself.
- **Covers.** The first three books, 76 wide, 18 from the end and 20 from the top, each 24 further in, 9 lower and 14% darker than the one before it. They load in the small size and only for folders near the screen. A press lifts them by 7.
- **An empty list** is calm: the plain raised surface, "Empty", and the outlines of three books.
- **In a drawer** (`AppFolderDrawerMetrics`) folders slide over each other as their column scrolls. Leave 8 of each covered edge in view, up to four edges. Each covered folder sinks back by 3.4% and gets darker. In every column build only the folders near the screen, even for hundreds of lists.
- The Journal's cards follow the same rule with heights of their own (`AppCardPile`).
- **The end.** Each [tablet column](../../layout.md#columns-on-a-tablet) piles and stops on its own. Only the next section in that column can push the pile away. Give each drawer its own bottom clearance so its last folder can come to the front, as on a phone. A column that fits stays still. A tall folder can scroll to its bottom before the next covers it.
- **Place.** Remember the leading folder by identity and its offset in each column. Open a folder from its current position in that column.
- **High Contrast:** no colour and no shadow, an outline in the ink. A focused folder has an outline of 2.
- **TalkBack** reads a folder as one button: "Winter evenings, Pinned, 1 of 9 read · Your lists". A long press, "More for this list", opens its menu.
- With animations off nothing sinks or slides; the folders still lie over each other.
