# Controls, setup and Settings accessibility

## Findings and changes

- Android’s `AppSettingsList.kt:143–144` gives actionable rows a button role. Swift used a gesture plus a container for the hub. `AppSettingsList.swift:73` and `SettingsHub+Views.swift:203–211` now give simple links and hub destinations one native button with title and status. Version stays static. Rows with independent controls preserve them. The source menu keeps the current source label and adds a hint. Reading choices include their library.
- Android’s `AppReorder.kt:156–171` describes a drag handle. Swift exposed both move actions even at boundaries, relying on possibly stale geometry after hiding a filter. `AppReorder.swift:49–62,95–116` uses current source/filter counts, reports position, offers valid moves and accepts focused Up/Down. Single and range sliders accept arrows on iOS, respecting layout direction. Focused gesture controls use Return/Space, with Shift for the secondary hold action. Escape dismisses focused panel content.
- `ServerConnectionForm.kt:161–185,242–270` gates connection and password reveal. Swift now labels reveal and busy states explicitly, distinguishes cover actions from sync and lets password Return submit only when Connect is enabled. Return is an iOS addition. No new credential storage or logging.
- `UnifiedReaderThemeTokens.swift:18–46` scales Manrope, line height and tracking together via a scoped SwiftUI metric. Setup and Settings opt in. Enlarged fields move labels and trailing controls outside the outline, rows and status lines wrap, choices stack and the theme grid uses one column. Fixed book measurements elsewhere remain opt-in.
- `AppProgress.kt:80–92` uses Material’s indeterminate bar. The iOS reduced-motion branch put the segment entirely before the leading edge. `AppProgress.swift:14–20` centers it while paused. Reduced-motion presses use opacity, and panel resizing skips spring animation.

## Coverage

Changed Swift files under `YabaiKit/Sources` include `FeatureNavigation/{SourceNavigationMenu,SourceOrderSettingsGroup}`, `FeatureSettings/FilterChipsSettingsPage` and the `+Views` files for LicensesSettingsPage, ReadingDefaultsGroup, ServerConnectionForm, SettingsHub, SettingsLayout, SourceLibraryGroup, SourceSettingsPage, SourceStartFlow, SyncStatusSettingsPage and ThemeSettingsPage. Kit files are `UnifiedReaderThemeTokens` and `App{AnchoredCard,Buttons,Chip,Controls,FloatingPanel,Menu,Press,Progress,RangeSlider,Reorder,ScreenTitle,SearchField,Segmented,SettingsList,StatusPill,TabPill,TextField,ValueAction}`.

Source comparison covered the Kotlin controls above plus `SettingsHub.kt`, `SourceStartFlow.kt`, `SourceLibraryGroup.kt`, `SourceNavigationDrawer.kt`, `AppControls.kt`, `AppPress.kt` and `AppFloatingPanel.kt`. Android unit-test declarations total 36 in ui-components, 9 in ui-theme, 13 in navigation and 55 in settings. This accessibility pass added six Swift cases across `YabaiUITests/ControlsAccessibilityTests.swift`, `YabaiUITests/PartTwoRenderTest.swift` and `FeatureSettingsTests/SignInAccessibilityTests.swift`. No Kotlin tests ported or removed. No new iOS-only APIs.

`swiftc -frontend -parse` and `git diff --check` finished with `Parsed 35 Swift files and checked tracked diffs.` The coordinating session owns the package test run for `YabaiUITests|FeatureNavigationTests|FeatureSettingsTests`.

Keep device verification open in the port plan. Check VoiceOver navigation and custom actions, Full Keyboard Access, focus after moving an item, AutoFill, large-text popovers and the largest accessibility category on a narrow phone. Mac render tests inject the text scale. They cannot verify actual system scaling or spoken output.
