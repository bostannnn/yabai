# Timeline rows, marks and gaps

Use these rows directly on the sheet under the dates in [Journal Days](../JournalScreen/README.md#days).

- **[Journal B · tick in the time column](../../../../after-0.65.1/journal.html)** (owner’s decision, 30 December 2026). For a finish without a visible sitting of that book on that date, put `AppTimelineTick` in the leading slot of [AppBookRow](../AppBookRow/README.md). Centre the 19-unit positive check in the 36-wide time column. Follow it with the usual 40-wide cover, title and “Finished” on the supporting line. Put any rating at the end. At 130% text size and above, move the stars below “Finished” as for a sitting’s duration. Omit the time and duration. Keep the compact mark for a finish with a visible sitting and for starts.
- `AppTimelineMark(text, icon, onClick)` puts an 18-unit icon before a quiet label. A trailing slot can hold a rating. Let the label wrap and give the whole width a tap target at least 48 tall. Set `indent` to align the icon with a cover above it. The list supplies the hairline. In the [Reading log](../ReadingLog/README.md), omit `onClick` on a finish. Keep the icon, label and optional stars together without a button role or tap action.
- `AppTimelineGap(text)` centres a quiet label between two equal hairlines. Leave 8 on either side of the words. It has no action or heading role.
