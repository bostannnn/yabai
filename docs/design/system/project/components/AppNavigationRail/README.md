# AppNavigationRail

Expanded windows with sufficient height use a rail at least 88 dp wide. Sources sit at the top and Journal and Settings at the bottom.

- Kit: `AppNavigationRail` + `AppNavigationRailItem`; `SourceNavigationRail` in feature:navigation chooses it (`sourceNavigationUsesRail()`).
- **On the back layer** (decided 2026-12-27, Android). The rail has no ground, line or shade of its own: it lies on the colour of the book in front, `AppBackLayer`, which starts at the screen's edge and goes on behind the clock. See [the frame](../../layout.md).
- Icons and labels are white in every theme, as all text on a book's colour is. The chosen place is at 100% and weight 800, the others at 72% and weight 600.
- **The mark** of the chosen place is a glass lozenge behind icon and label: 72 x 64, radius 22, white at 15% with an inner line of white at 20%. It glides from the old place to the new one (`AppMotion.spatial`) and is there at once with animations off. It grows with the text size.
- High Contrast: the back layer is the plain raised surface, the mark is filled with the theme's ink and the chosen icon and label are cut out of it; the other places are at 100%.
- Content beside the rail starts `gutter` after the sheet's edge, which is the rail's inner edge.
- The keyboard doesn't move the rail: it covers the rail's foot, as it covers the page. A label is never squeezed or hidden to make room for it.
- The rail is the screen's name: nothing on the screen repeats it.
