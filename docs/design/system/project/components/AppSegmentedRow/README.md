# AppSegmentedRow

Follow [Loop selections](../../../../loop-system/screens/Yabai.html?view=choicesKit&mode=graphite). Choose the control according to what changes.

- Use view tabs for Books and Comics. Set a 46-unit minimum height, an 18-unit gap and a 3-unit underline on the selected tab.
- For mutually exclusive text settings use a soft track with 3-unit insets and gaps. Each segment has a 38-unit minimum height. Use a tinted selection with an inset edge.
- When two solid text switches share a line, use `AppFittedSegment` in each `AppSegmentedRow`. It keeps the 38-unit touch height, uses 3-unit side padding and fits each short label on one line from 14 down to 10 sp. Give both tracks equal width and leave 8 between them.
- For Auto, Single and Spread use the matching Loop glyphs above 13-unit labels. Use 62-unit tiles with a 14-unit radius and 7-unit gaps. Keep options reachable when text scales.
