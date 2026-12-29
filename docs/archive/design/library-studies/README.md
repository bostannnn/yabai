# Yabai Library studies

[Open the standalone comparison](../../../output/directions/Library.html) or open [the source version](index.html) in a browser. The standalone file embeds the catalogue, covers, fonts and font licences. No server is required.

| Study | What to try |
| --- | --- |
| A · Wide | Swipe the artwork. The featured book opens on a continuous dark surface with the next shelf below it. On the tablet the artwork spans the reading area. |
| B · Stack | Tap an adjacent jacket to bring it forward. The bright surface and overlapping covers make depth part of browsing. On a portrait phone the carousel replaces the extra shelf strip. |
| Loop · Refined | Tap the reading card to resume, or its ellipsis for details. The compact card, fixed tablet split, serif titles and source controls retain Loop’s structure. The cover lights the header and sets the progress colour. |

The initial book is *How to Lose a Moon* on page 271. Try *Glass Meridian* and *The Salt Orchard* next to compare colours. All views share the same 36 titles, saved books, progress, search, filters and display preferences. Scroll positions are independent. Reset returns to the opening fixture. Reloading discards changes.

- Use 1, 2 and 3 to switch layouts. Use 0 for Compare. On narrow screens and in landscape the comparison scrolls vertically.
- Choose iPhone for 390 × 844, the horizontal phone icon for 844 × 390, or Android tablet for 1280 × 800. The expand control toggles actual size.
- Swipe the featured book or use the arrow keys. Drag a shelf horizontally. Open a cover for details. Try a long press, Search, Sort and display or Hide shelves.
- Escape closes a sheet or returns to Compare. The reader has page controls and a range slider.

This is a Library interaction study. The reader uses sample prose. The other tabs, saved list, downloads, source subsets and journal are local demonstrations. No files are transferred and no native state changes. A uses the centre of the eight featured jackets as artwork. Other books use an upright cover fallback.

## Build and verification

Run `node docs/archive/design/library-studies/build.cjs` from the repository root to regenerate the standalone file. The build uses Loop's catalogue and local artwork, plus navigation paths and the status bar from the earlier generated Loop fixture in `../directions/loop-data.js`.

Run `node docs/archive/design/library-studies/verify.cjs` with playwright-core available to Node and Chrome installed. The checks exercise the source and standalone loading paths and the standalone device and interaction matrix. The checks use browser geometry, events and DOM state. They do not measure native device performance.

