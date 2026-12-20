# AppSideSheet

Use the adaptive sheet for modal content, including Library options, Downloads, Contents and reading settings. Supply the header, actions and body. The kit owns placement, motion, dismissal, the surface and safe areas.

- **Presentation.** Android uses `AppAdaptiveSheet` with `AppSheetOptions`. iOS uses `AppSheetSurface` through the sheet and reader presenters. Keep alerts, system pickers and permanent panes separate.
- **Backdrop.** Use one 22% dim layer without blur. Fade it with dismissal. Keep the existing layer when opening a nested chooser such as Fonts. Use opaque raised paper with a visible edge, including over OLED black.
- **Compact.** Extend the surface to the bottom of the window with 34-unit top corners and a centred 38 × 4 handle. Apply the bottom safe inset inside the surface. Keep controls above the home indicator and system navigation. Fit short menus and scroll longer content.
- **Wide.** Use a side panel, with Contents at the leading edge and reading settings at the trailing edge. The Android presets include 395 dp for reading settings, 440 dp for Library options and Contents, 474 dp for Downloads and 540 dp for book details. Allow space for system bars.
- **Navigation.** Use the shared panel header with a title, optional Back and trailing Close. Keep the passage in place when closing reader controls. Dismiss before launching a follow-up action or picker.
- **Sections.** Use a 20-unit body inset. Place `AppSheetLabel` above a group of rows, `AppGroupLabel` above several groups and `AppSheetDivider` between sections. Leave a 16-unit gap with `AppSheetSectionEnd` unless the last row already supplies padding. Give full-width footer actions a 20-unit inset.
