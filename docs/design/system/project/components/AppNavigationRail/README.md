# AppNavigationRail

Expanded windows with sufficient height use a rail at least 88 dp wide. Sources sit at the top and Journal and Settings at the bottom.

- Kit: `AppNavigationRail` + `AppNavigationRailItem`; `SourceNavigationRail` in feature:navigation chooses it (`sourceNavigationUsesRail()`).
- A horizontal gradient blends 3% foreground into the canvas at the leading edge and fades to the canvas at the inner edge. Mirror it in right-to-left layouts. OLED and High Contrast use a solid canvas. High Contrast keeps the separator.
- The active destination has a leading marker and a radial glow in the selected color. Keep the marker visible without the glow in High Contrast.
- Content beside the rail starts `gutter` after its inner edge.
- The keyboard doesn't move the rail: it covers the rail's foot, as it covers the page. A label is never squeezed or hidden to make room for it.
- The rail is the screen's name: nothing on the screen repeats it.
