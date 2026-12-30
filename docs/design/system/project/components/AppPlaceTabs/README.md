# AppPlaceTabs

One start-aligned, horizontally scrolling line shared by Lists and the Journal. Keep every name whole. Each `AppPlaceTab` in `AppPlaceTab.kt` takes a label, optional count, selected state and click action. `AppPlaceTabs.kt` draws the row. Lists puts a space before a count, including zero. The Journal omits counts because there is no single thing to count.

- Bold words in muted ink. Use action ink and a 3 dp underline for the selected tab.
- Use `AppLayout.headingGap` between tabs and on each side of the text, and `LoopLayout.tabVerticalInset` above and below. Keep at least the minimum touch height.
- Expose a single selection group and a tab role with selection state on each word. TalkBack can announce “Grimmory, tab, selected”.
