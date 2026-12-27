# AppReadPill

The one thing to do on a page, as a pill that floats over the list and stays while it scrolls: on a phone, reading the next issue of a series ([Library home](../LibraryHome/README.md), The page of a series).

- Kit: `AppReadPill(label, onClick, cover)`. 54 tall, round, filled with the theme's ink (`onBackground`) and written on in its paper (`background`), so it is dark in Paper and light in Graphite. High Contrast has a border of 2 as well.
- The issue's cover stands at its start, 28 × 42, then the label, 16 at 700 on one line, then an arrow of 20. 12 before the cover, so its corners stay inside the round end, 22 after the arrow, 12 between. Sizes are `readPill` in tokens.json.
- It stands in the middle, 12 above the dock, and never on the dock or its Search. Where the dock hides on the way down the pill goes down with it and takes its place. The list ends 12 above the pill, so the last row can be read; Back to top and a toast stand above it.
- It rises 30 and fades in after the page has come, and is gone while books are picked. With animations off it is there.
- A cover beside the pill would only repeat the label to TalkBack: the pill is one button with the label as its name.
- One pill to a page. In a window with the rail the action stands in the page's heading instead.
