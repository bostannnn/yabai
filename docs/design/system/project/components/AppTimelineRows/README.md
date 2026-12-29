# Timeline marks and gaps

Use these lines directly on the sheet between dated rows. [Journal Days](../JournalScreen/README.md#days) uses both.

- `AppTimelineMark(text, icon, onClick)` puts an 18-unit icon before a quiet label. A trailing slot can hold a rating. Let the label wrap and give the whole width a tap target at least 48 tall. Set `indent` to align the icon with a cover above it. The list supplies the hairline.
- `AppTimelineGap(text)` centres a quiet label between two equal hairlines. Leave 8 on either side of the words. It has no action or heading role.
