# Slice 60 — Settings and first launch, Swift fix round 1

Findings 2, 4, 5 and 6 are fixed. All three requested Mac filters passed. The changes remain uncommitted.

## 1. Files changed and regression coverage

Source paths below are relative to `YabaiKit/Sources/FeatureSettings/` except where noted. I added `YabaiKit/Tests/FeatureSettingsTests/SettingsFixRound1Tests.swift`, `YabaiKit/Tests/FeatureNavigationTests/SourceOrderFixRound1Tests.swift` and this report. The two previous reports are unchanged.

| Finding | Changed file and behavior | Fix-round tests |
|---|---|---|
| 2 | `FilterChipsSettingsPage.swift` refreshes the retained owner's callback on every input update. Drag, hide, show and Reset use that callback. Equal panels preserve the local order and drag. | `filterCallbackReplacementDuringDrag` |
| 2 | `../FeatureNavigation/SourceOrderSettingsGroup.swift` refreshes the non-observed callback independently of order changes. The next move uses the preceding local move. | `replacementDuringDragKeepsLocalOrderAndCallsNewHost` |
| 4 | `UnifiedReaderTheme.swift` places the enclosing appearance in an optional environment value before the content override. `ThemeSettingsPage+Views.swift` falls back to the content scheme outside the root. | `systemPreviewFollowsEnclosingScheme` renders the production modifier with Paper and Graphite, each under light and dark. It compares a pixel inside the System thumbnail to the unrooted light and dark previews. |
| 5 | `SourceStartFlow+Views.swift` updates choices by ordered source/session pairs and the connect presentation by selected source, connection, connectivity, last sync, pending sign-in and availability of another server. The flow binds current actions separately. First sync uses a status-only model from `SourceSettingsPage+Views.swift`, avoiding the Library presentation and defaults join. | `startChoicesAndConnectUseSeparateInputs`, `mountedStartFlowUpdatesOnOwnerAndHostChanges`, `firstSyncOmitsLibraryAndJoinedRows` |
| 5 | `SourceSettingsPage+Views.swift` keeps the defaults join on the page owner keyed by the two library lists. A progress update or new action leaves those rows intact. | `readingDefaultsOnlyRejoinForLibraryChanges` |
| 5 | `ThemeSettingsPage+Views.swift` retains groups and previews by selection and enclosing appearance. `FilterChipsSettingsPage.swift` updates hidden panels on a source or membership change. | `themeTilesFollowSelectionAndEnclosingAppearanceOnly`, `hiddenPanelsSurviveReadsAndReordering` |
| 5 | `SettingsScreen.swift` passes current entries through. Only the hub needs ordering. `SettingsHub+Views.swift` retains ordered status rows by source status inputs and rail order, and groups by those rows and the remaining hub inputs. Form edits, progress ticks and callback replacements leave the ordered rows intact. Page lookup still uses the first matching live entry. | `hubKeepsGroupsAcrossProgressAndRefreshesStatusAndOrder` |
| 6 | `SourceLibraryGroup+Views.swift` exposes the optional Fast sync action only when the source profile allows it. | `fastSyncUsesProfileAndCallback` checks each profile with and without a callback. A source assertion checks policy ownership because the current profiles yield the same menu as the old hard-coded check. |

## 2. Kotlin coverage

- Finding 2 covers `FilterChipsSettingsPage.kt:94–131`, Navigation's `DrawerOrderSettingsGroup.kt:44–49` and the latest move callback in `AppReorder.kt`.
- Finding 4 covers `ThemeSettingsPage.kt` and `ThemeMode.kt` with the iPhone System mapping in the Settings design guideline.
- Finding 5 covers `SettingsScreen.kt:82–84`, `SettingsHub.kt`, `SourceSettingsEntry.kt`, `SourceSettingsPage.kt:51–56`, `ReadingDefaultsGroup.kt`, `SourceStartFlow.kt:101–114,279–286`, `SourceStartModel.kt`, `ThemeSettingsPage.kt` and `FilterChipsSettingsPage.kt`.
- Finding 6 covers `SourceLibraryGroup.kt:77–85` and the profile decision in the app's `SourceStartRoute.kt:105–109`.

No requested path was omitted. Other screens and the app integration were outside the fix round. No Kotlin files changed.

## 3. Tests

Settings has 55 Kotlin cases, 52 executable ports and three prior skips for legacy SharedPreferences migration and two Expanded side-pane cases. Navigation has 13 Kotlin cases with 13 existing ports. The affected composables have no Kotlin tests to port. I added 10 Swift tests in Settings and one in Navigation. No existing tests changed or new skips were added.

Before the fixes, the initial six tests failed on both stale callbacks, both conflicting appearance combinations, hidden-panel storage, the full server model in first sync and the hard-coded Fast sync gate. Five further tests exercise the new owners and mounted flow. The mounted reorder tests replace the host callback with the data unchanged and invoke the retained drag handler directly. Storage checks compare live array buffers across updates.

## 4. Deviations and questions

Findings 1 and 3 remain unchanged by review decision. The host restores the page key and views retain their sub-state across rotation.

No new behavior deviation or open question identified. No new iOS-only API. Mac checks do not verify device appearance changes, touch gestures or live server integration. No simulator, Android execution or full suite.

## 5. Commands and final output

Inspected `git status --short`, `git diff HEAD`, the reports, project guidance and relevant source and tests. Ran `xcrun swift-format format --in-place` on edited Settings view files and new tests. `git diff --check` was silent. Used local package resolution throughout. No fetch. No warnings in the changed targets. ZIPFoundation's manifest emitted its existing watchOS v4 deprecation warning.

The initial name filter also matched unrelated EPUB and DataLocal fix-round tests. Subsequent focused runs named the two suites. An intermediate compile required explicit main-actor isolation on the SwiftUI dynamic property conformances. The focused run and all three final filters passed.

```text
scripts/kit-test.sh --disable-automatic-resolution --filter FixRound1Tests
Note: Some test targets reported failures:
  - FeatureSettingsTests (Swift Testing)
  - FeatureNavigationTests (Swift Testing)

scripts/kit-test.sh --disable-automatic-resolution --filter '(SettingsFixRound1Tests|SourceOrderFixRound1Tests)'
✔ Test run with 10 tests in 1 suite passed after 0.888 seconds.
✔ Test run with 1 test in 1 suite passed after 0.170 seconds.

scripts/kit-test.sh --disable-automatic-resolution --filter FeatureSettingsTests
✔ Suite SettingsFixRound1Tests passed after 0.980 seconds.
✔ Suite SettingsScreensAddedTests passed after 0.980 seconds.
✔ Test run with 113 tests in 22 suites passed after 0.980 seconds.

scripts/kit-test.sh --disable-automatic-resolution --filter FeatureNavigationTests
✔ Test replacementDuringDragKeepsLocalOrderAndCallsNewHost() passed after 0.155 seconds.
✔ Suite SourceOrderFixRound1Tests passed after 0.156 seconds.
✔ Test run with 22 tests in 6 suites passed after 0.156 seconds.

scripts/kit-test.sh --disable-automatic-resolution --filter YabaiUITests
✔ Test nativeNavigationFrame() passed after 0.012 seconds.
✔ Suite ComponentRenderTest passed after 2.080 seconds.
━ Test run with 140 tests in 24 suites passed after 2.082 seconds with 9 known issues.
```

All nine known issues are existing `AppThemeAddedTests` expectations, six for surfaceCard, two for Blueprint and one for Detective File.

## 6. Port plan handoff

For line 60 of `../IOS_PORT_PLAN.md`, record the four round-one fixes, 11 added regressions and passing targeted Mac checks. Keep simulator and device validation pending and host wiring on line 46. No plan or design-system edit needed for these fixes.
