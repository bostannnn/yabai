# AppRangeSlider

A range on one track, as on Loop's [Page range](../../../../loop-system/screens/Yabai.html?view=pages&mode=graphite): a 4 tall line, soft where it is out of the range and in the action colour inside it, between two round 24 handles in the action colour with a rim of the ground.

- Kit: `AppRangeSlider(values, onValuesChange, valueRange, onValueChangeFinished)`, `AppHistogram(counts, highlighted)`, `AppSliderScale`, and `LoopNumberField` for a bound you type.
- `AppHistogram` stands on the same width: one bar per step, 92 tall at most, 4 apart, corners 4, each as tall as the square root of its count so a few long books still show beside many short ones. Bars inside the range take the action colour, the rest the soft ground.
- `LoopNumberField` is a label over a 31 number on a thin line, two side by side: Minimum and Maximum. An empty field is no bound ("Any").
- The caller snaps the handles to its stops and applies the range on release (`onValueChangeFinished`), not on every step.
- The Length page of Filters: the four lengths as `LoopFacetButton`s (Short, Medium, Long, Very long, each with its pages), then Minimum and Maximum, the histogram, the slider and its scale, how many books that leaves, and, while some books have no page count, an "Include unknown length" switch saying how many. Stops: 0, 10, 20, 30, 40, 50, 75, 100, 150, 200, 250, 300, 400, 500, 750, 1,000+ (the last has no upper bound).
- What counts as pages is what the book page shows: a comic's or a PDF's page count, an EPUB's printed pages (only Grimmory knows them). A series tile's length is all its issues together, as the Pages sort counts it.
