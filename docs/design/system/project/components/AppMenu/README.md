# AppMenu

Anchor the menu to its trigger. The default action row has a minimum height of 48 dp on Android and 52 pt on iOS. Supporting text raises the minimum to 56. Compact iOS choice and switch rows retain a 44 pt minimum. Allow taller rows for wrapped text and scroll the menu when space is limited.

- Kit: `AppMenu`, `AppMenuItem`, `AppMenuHeading`, `AppMenuChoiceItem`, `AppMenuSwitchItem`.
- Use a supporting line to explain a choice or show the current sort key and cover size.
- **One inset, `inset-menu` 16** (`AppMenuDefaults.horizontalPadding`), for items, headings and controls: the cover-size slider lines up with the labels.
- Corners `radius-control` 12, as the 2026-10-22 decision says for menus.
- Omit unavailable actions. A local library has no server refresh command.
