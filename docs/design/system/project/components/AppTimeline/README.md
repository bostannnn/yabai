# AppTimeline

Time as one line down the start: a dot per pile (a century or a decade) in time order, and the named periods (Russian Revolution, World War II, Cold War) placed where they fall, smaller and in italics.

- Kit: `AppTimeline(entries, onToggle)` with `AppTimelineEntry(label, count, selected, period)`.
- Rows 48 tall; a 2 line in `outline-variant` in a 20 wide rail. It stops short of each dot, so it needs no colour of the ground it stands on. A pile's dot is 10, a period's 8, a picked one 14 in the action colour. The label is 16 Bold (a period 14 italic `on-surface-variant`), the count 13 at the end.
- Filters › When opens it on its own page. A whole century with no pile of its own (20th century) is a stop just before its first decade; a period with no known years goes after the piles.
