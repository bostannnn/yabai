# Timeline marks and gaps

Use these lines directly on the sheet between dated rows. [Journal Days](../JournalScreen/README.md#days) uses both.

- `AppTimelineMark(text, icon, onClick)` puts an 18-unit icon before a quiet label. A trailing slot can hold a rating. Let the label wrap and give the whole width a tap target at least 48 tall. Set `indent` to align the icon with a cover above it. The list supplies the hairline. In the [Reading log](../ReadingLog/README.md), omit `onClick` on a finish. Keep the icon, label and optional stars together without a button role or tap action.
- `AppTimelineGap(text)` centres a quiet label between two equal hairlines. Leave 8 on either side of the words. It has no action or heading role.
