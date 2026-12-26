# LoopEmptyMessage

Nothing to list, on a page or in a sheet: what is missing, one plain sentence of what to try, and the one step that brings the books back. Loop's scene is [no matches](../../../../loop-system/screens/Yabai.html?view=none&mode=graphite).

- Kit: `LoopEmptyMessage(title, body, action)`. The title 29 on 34 ExtraBold, the sentence 15 on 23 `on-surface-variant`, 370 wide at most, centred, `heading-gap` 8 apart.
- The title says it in a few words ("No matches", "No books match"), the sentence what to try, and the button names the step ("Clear search", "Clear filters"). The words you typed stay in the field above it.
- The step is the full button with an arrow, as in Loop. Inside a sheet whose foot already holds the main action (Filters) it is the quiet one, so there is one main button at a time.
- TalkBack announces the title when it appears. For a place that has nothing yet, with an illustration or two actions, use `AppEmptyState`.
