# AppSettingsGroup

A labelled group of rows on the page's ground, with no box around them (Loop): the settings hub and every settings page, the source page's groups, About.

- Kit: `AppSettingsGroup(label)` holding `AppSettingsRow`s separated by `AppSettingsRowDivider()`.
- The label is `AppGroupLabel` (`group-label`: 14 at weight 650, `on-surface-variant`, a character theme's `label-accent`), **flush with the rows' edge**, `heading-gap` 8 above them. A count may follow it, `heading-gap` apart, in supporting weight ("Rules 1,284 match"). A page's content sections (the account page's Library, the theme page's Dark and Light) use `AppSectionHeading` instead.
- Rows keep an 8 inset inside the group; hairlines between them run its whole width. A **selected** row (the wide settings hub) sits on a 16 radius wash of the action colour, its icon and title in that colour.
- Rows: `AppSettingsRow(title, icon, supporting, selected, onClick, trailing, leading)`. Inset 20, min height 64, icon 24 then 16 to the text. One trailing thing: a chevron (`navigate_next`), a switch, a value, a button or a drag handle.
- **A row says its value.** The supporting line is the current state ("Synced 09:12", "8 in Kavita, 6 in Grimmory", "Kavita, Grimmory, Local"), not a description of what the page does.
- **A state gets the status dot.** `supportingTone = AppStatusTone.Good / Neutral / Problem` puts `AppStatusPill`'s 8 dot 8 before the line: Good in `primary` (`on-surface-selected` on a selected row), Neutral the `outline` ring, Problem the dot and the line in `error`. The hub's server rows use it.
- **One button per row.** A row that can do more puts one button (filled for the thing it is for, tonal otherwise) and a ••• `AppIconButton` whose `AppMenu` holds the rest. Something that deletes (Remove cached covers) never sits on the row; it lives in the •••.
- Dividers start under the text (60) and use `outline-variant` at 60%.
- The selected row (two panes) fills with `primary-container`; its supporting text and chevron drop to 72%.
- Use it instead of hand-made rows: the sync queue row, the reading-defaults row, the filter-chips row and first launch's choices are rows of this family.
- Drag handles lead the row (the filter chips page): `leading = { AppReorderHandleIcon(state, index, label) }`, the 24 arrow on the inset line with its grab area reaching 8 past it on each side. A row with a drag handle has no chevron; its trailing switch stays.
