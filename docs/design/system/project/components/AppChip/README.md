# AppChip

A selectable filter or sort value uses a pill with a minimum height of 36 and an optional tabular count. Android uses a tinted fill and an accent edge for selected standalone chips. Joined chips share the surrounding edge. iOS retains its selected container and drops the individual edge.

- Kit: `AppChip(selected, onClick, label, count, leadingIcon, onLongClick)`.
- Use chips for filter values, the Lists place row and a smart list's rules. The Library's Filters and Sort buttons use `LoopCatalogCommand`.
- `onLongClick` is optional: Filters' Set in, When and About values and the book page's tags open the tag's sort sheet with it (see Tags).
- Counts are digits with a separator ("1,474"; `appCount`), not in brackets.
