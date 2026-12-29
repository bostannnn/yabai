# AppHeatGrid

Compare the same columns across several rows. [Your rhythm](../JournalScreen/README.md) uses seven weekdays and 24 hours.

- Pass `AppHeatGrid(rows, axisLabels)`. Each `AppHeatGridRow` has a short label, a weight from 0 to 1 per column and a full spoken description. Use the same scale for all rows.
- A 16 sp label column grows with text. Leave 2 dp between cells and rows. Cells are squares with a 3 dp radius, centred beside the label. Row labels and axis use the muted small label style.
- Use the local action colour. Empty cells stay visible at 6% opacity. Positive weights rise linearly from 36% to 100%, or from 60% to 100% in High Contrast.
- Place equally spaced axis labels 8 dp below the cells, from the first boundary to the last. For a day use 00, 06, 12, 18, 24.
- TalkBack reads one description per row. Include the full label and the values it represents. The visible initials and axis are silent.
