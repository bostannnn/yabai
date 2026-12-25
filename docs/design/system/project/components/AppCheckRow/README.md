# AppCheckRow

Use the [Loop selections example](../../../../loop-system/screens/Yabai.html?view=choicesKit&mode=graphite) for multi-select rows. Make the whole row a single accessible toggle and announce the checked state.

- Start with a minimum row height of 52. Allow a second line or cover art to increase it. Keep the 24-unit circle at the trailing edge, with a 1.5-unit outline when empty (`emptyRing`: 3:1 on every ground, so stronger on light themes) and an action fill and 2.7-stroke check when selected.
- A choice that would leave nothing (no book has it under the other filters) keeps its place, dimmed to 38% (`AppChoiceDefaults.unavailableAlpha`), and can't be ticked. A ticked one always can be unticked.
- Keep value counts, proportional bars and nested locations in their owning filter rows. Preserve the hierarchy in the accessible description.
- A switch uses a distinct 47 × 28 track, 22-unit thumb and 3-unit inset. The enabled state shows a check on the leading side.
