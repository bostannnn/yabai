# AppTabPill

A tab as a pill: 36 tall, 16 inside, text only until selected, then on `surface-container-high` with `on-surface` text. An optional count follows in Regular at 80%, in tabular figures. Quieter than an `AppChip`, so a row of tabs reads as "which list" and chips under it as "which value".

- Kit: `AppTabPill(label, selected, onClick, count)`; 4 apart in a row that scrolls when it doesn't fit.
- The iPhone's shelf tabs (In progress, Up next, Finished) and See all's, until it has the new Library. Android no longer has them.
- **Segmented**, two or three tabs fill one track (`AppTabTrack`): each takes an equal share while every label fits its share, then a share by the length of its label, and at very large text a line of its own. A label never breaks, and the selected pill always reaches its track's edge inset.
