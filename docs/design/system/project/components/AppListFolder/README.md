# AppListFolder

A list as a folder in a drawer. Loop's scene is Lists in the [motion prototype](../../../../loop-system/motion/index.html?idea=lists). Android has it since December 2026; the iPhone follows.

- Kit: `AppListFolder(words, tones, covers, onClick, size, places, dim, cover)`; `AppListFolderWords` holds the name, one line and small marks, `loopCoverTones` of the list's first book gives the colour. `AppFolderPlaces` tells a page that grows out of the folder where its name and covers are.
- **Size.** 196 high and 112 apart on a phone, 236 and 132 in a tablet's columns (`AppListFolderDefaults.phone()` and `.tablet()`), corner 26, a light upper edge, a shadow that falls up on the folder behind. Larger text gets up to 64 more of both.
- **Words.** The name 20 from the start and 19 from the top, 22 ExtraBold (20 on a tablet), two lines at most. Under it one line of 13: how much is in it or how far you are, then where it lives or what it is: "5 books · Your lists", "9 of 22 read · Kavita", "13 titles · Fills itself". A list with a series in it counts titles, because a series isn't a book. `keep` stands before the line of a pinned list, `tune` before one that fills itself.
- **Covers.** The first three books, 76 wide, 18 from the end and 20 from the top, each 24 further in, 9 lower and 14% darker than the one before it. They load in the small size and only for folders near the screen. A press lifts them by 7.
- **An empty list** is calm: the plain raised surface, "Empty", and the outlines of three books.
- **In a drawer** (`AppFolderDrawerMetrics`) folders slide over each other as the page scrolls: 8 of a covered one stay in view, each sinks back by 3.4% and gets darker. Four edges stay at most, however many lists there are, so four hundred lists cost as much as ten and there is no second, plain layout for long places. The prototype lets the pile grow by 8 for each list.
- The Journal's cards follow the same rule with heights of their own (`AppCardPile`).
- **The end.** On a tablet each column piles like the Journal's Month cards. A shorter column holds its last folder and the edges beneath it while its neighbours catch up. The piles leave together when another section follows. A drawer that ends the page keeps room below it so every column ends with its last folder in front, including the single column on a phone (the owner, 28 December 2026).
- **High Contrast:** no colour and no shadow, an outline in the ink. A focused folder has an outline of 2.
- **TalkBack** reads a folder as one button: "Winter evenings, Pinned, 1 of 9 read · Your lists". A long press, "More for this list", opens its menu.
- With animations off nothing sinks or slides; the folders still lie over each other.
