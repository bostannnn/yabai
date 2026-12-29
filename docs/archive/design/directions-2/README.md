# Yabai · Side trips

Open [index.html](index.html) locally. At desktop width it starts in a three-phone comparison. Pick a heading to focus or use Compare to return. Landscape tablets stack in comparison mode. Use the actual size button when viewing a tablet in a narrow window. Reset restores the sample.

## Three experiments

- **Tide Atlas** places each book on an island. Drag over water, select a port, then tap it again to open the book. Switch between day and night. In Journal, follow your route one dated session at a time. Tablet adds a scrollable log alongside the water.
- **Panel Break** lays books out as a comic. Swipe or use the arrows. Each spread has four panels on a phone and six on a tablet. Open a cover, flip the book, rate it or follow a date to a journal issue.
- **Capsule Club** turns choosing a book into a lucky dip. Tap or drag the dial for a random draw from all matching books, or tap a specific capsule. The window shows a subset of the collection. Open the tray, peel the package label, and print the other month's receipt in Journal.

The book index, filters, search, saved titles and ratings work across the gallery. The two months of reading history, paper receipts and two alternating preview passages are simulations. The 36 fictional titles and their art come from Loop. Previewing a page leaves recorded progress unchanged. Selections are local to the page. These are exploratory layouts for iPhone portrait (390 × 844) and Android tablet landscape (1280 × 800).

## Build and verification

The source page reuses the [first gallery's](../directions/index.html) base styles, local catalogue and Loop fonts. It has no network dependencies. Run `node docs/archive/design/directions-2/build.cjs` to embed the assets in `output/directions/Side-Trips.html`. The previous standalone gallery stays in `output/directions/Yabai.html`.

Run `node docs/archive/design/directions-2/verify.cjs` with Google Chrome installed and `playwright-core` on Node's module path. It checks DOM geometry and interactions in the source page and standalone file. No native app changes or device builds are needed.
