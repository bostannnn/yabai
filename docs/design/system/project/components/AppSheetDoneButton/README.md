# AppSheetDoneButton

Use this Done button at the foot of a sheet where choices take effect immediately. Place it after the scrolling body and pass the sheet's dismiss action to `onClick`.

- The filled `AppButton` spans the sheet with `AppLayout.inset` (20) on every side. It keeps the action colours, press feedback and minimum height of 52. The label can grow with text size.
- Tag sorting and What Lists shows use the default Bold label (700). List order passes `fontWeight = null` to inherit ExtraBold (800) from `AppButton`.
- The decorative `AppIcons.Check` follows Done at its natural size (24), with `AppLayout.headingGap` (8) between them. The whole button has one action. Set `enabled = false` to disable it.
- `LoopPrimaryAction` adds depth, uses `appActionWidth()` and ends a Done action with a smaller, lighter check.
