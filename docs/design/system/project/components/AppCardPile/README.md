# AppCardPile

A short sequence of panels that cover one another as their column scrolls. [Journal](../JournalScreen/README.md) uses one pile on phones and two side by side in [version K](../../../../loop-system/polish/src/round4-journal-pile.html).

- **Layout.** Give each [tablet column](../../layout.md#columns-on-a-tablet) its own pile, cards in order, viewport height and distance scrolled from its first card. Measure the cards in each column at equal width with the grid gap between them.
- **The end.** Each pile stops independently with its last card on top. Reserve bottom clearance in that column alone. Only content that follows in the same column can push the pile away. A column that fits stays still.
- **Motion.** Pin the first card at the top. Leave 8 dp of each earlier edge, up to four. A tall card scrolls far enough to show its bottom before it stops. Cover any part of an older card that would hang below a shorter one.
- **Depth.** Interpolate between consecutive stops. Each step shrinks the card by 3.4% of its original size from the top centre, down to 83%, and adds 20% black up to 62%. Hide it past depth 4.6. Cast a 55% black shadow 10 dp up from a 10 dp inset with an 11 dp blur radius.
- **Place.** Each column remembers its leading card and how far it has moved towards the next. After rotation, insertion above or recreation, restore each card and offset in its own column. If only one column remains, use the leading card from the last column touched. Restore the leading card when a card above it changes height. A change in viewport height alone keeps the scroll position.
- **Access.** Keep focus in reading order. At one full step the old card gives up focus, touch and animation until uncovered. High Contrast keeps the overlap without the shadow, shrink or tint. With Remove animations on Android, cards scroll in place without overlap.
