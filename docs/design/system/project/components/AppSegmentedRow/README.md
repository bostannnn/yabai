# AppSegmentedRow

Use a shared track for two or three mutually exclusive text choices. Android segments have a minimum height of 38 dp with a 3 dp inset. iOS uses 36 pt with a 4 pt inset and stacks options at larger type sizes. For illustrated preferences, use `LoopGraphicChoice` on iOS or `AppSegmentedRow(graphic = true)` on Android. Use `LoopViewTab` when switching views.

- Kit: `AppSegmentedRow` + `AppSegment`.
- Any setting with two or three values is one row of these (label + segmented row); lists are only for fonts and chapters. More values than three, ordered by size, take a stepped `AppSlider` with the value's name at the label's end (the sort menu's cover size).
- Month / Year in the journal, reader settings.
