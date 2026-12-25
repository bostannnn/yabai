C1 done — Dark comic bars, page strip and buttons. The status bar follows the open comic, and panels keep the app palette.
C2 done — The live and preview EPUB subtitles now use Kotlin’s numbered-title rule.
C3 done — Loop action colours and selected washes, including the theme preview and reading progress.
C4 done — Server errors have Details, Retry uses the accent and Settings rows share the page edge.
C5 done — Search ground, shared sign-in fields, disabled contrast, clear comic tabs and stronger Paper dock selection.
C6 done — Unreachable covers use 0.6. iPhone grid titles already have their column’s full width.
C7 done — Library reserves the actions and retry target, drops the status word and then truncates the source.

## Scope and evidence

Kotlin references include `ReaderBarsOverDark.kt`, `EpubReaderChrome.kt`, `ServerProblem.kt`, `SourceSettingsPage.kt`, `ServerConnectionForm.kt`, `AppSettingsList.kt`, `AppButtons.kt`, `AppStatusPill.kt` and `LibraryTopBar.kt`. The iPhone uses Loop’s reader material and its own native tab bar. Library has no menu in the caption, and Lists draws its menu as an overlay. Neither subtracts title width. No journal-specific or Android edits.

The three relevant Kotlin test files contain 6 cases in ThemeCharacterTest, 14 in EpubTableOfContentsModelTest and 7 in ServerConnectionFormTest. Ported all three cases in scope, including the eight subtitle expectations. Other cases cover unrelated behaviour. Added Swift checks for all 11 palettes, status appearance, whole-word collapse, VoiceOver copy, cover opacity, Settings edges, search ground and rendered disabled buttons and progress.

## Files

Under `YabaiKit/Sources` and `YabaiKit/Tests`, with .swift omitted, plus this report.

- `YabaiUI` — AppChip, AppListRow, AppMarkedText, AppPress, AppProgress, AppReaderTextControls, AppSearchPanel, AppSettingsList, AppStatusPill, AppTabBar, AppTabPill, AppTextField, AppTileGrid, LibraryHeadingLayout, LoopDock, LoopLibraryControls, LoopNameField, LoopReaderControls, LoopReadingChrome
- `FeatureReaderCore` — ReaderChrome, ReaderDockProgress+Views, ReaderOverlayTokens
- `FeatureReaderComics` — ComicPagePreviewStrip+Views, ComicsReaderChrome+Views, ComicsReaderPreferencesSheet+Views
- `FeatureReaderEPUB` — EpubReaderChrome
- `FeatureLibrary` — LibraryCoverActionCard, LibraryReadingCardText, LibraryScreen, LibrarySearchPanel+Views, tags/LibraryTagsSettingsContent+Views
- `FeatureNavigation` — SourceNavigationMenu
- `FeatureSettings` — LicensesSettingsPage+Views, ServerConnectionForm+Views, ServerProblem, SourceSettingsPage+Views, SyncStatusSettingsPage+Views, ThemeSettingsPage+Views, UnifiedReaderTheme
- `FeatureLists` — ListsScreen+Views, UserListPage+Views
- `FeatureTranslation` — TranslationPanelContent, TranslationSettingsContent
- `YabaiApp` — LibraryTopBar, YabaiRoot
- `YabaiUITests` — AppCoverColorsTest, AppTabBarTintTests, AppThemeAddedTests, LoopColorsTest, PartTwoRenderTest
- `FeatureNavigationTests` — SourceMenuLabelTests
- `FeatureLibraryTests` — LibraryCardAccessibilityTests
- `FeatureReaderCoreTests` — ReaderBarsOverDarkTests
- `FeatureReaderEPUBTests` — EpubTableOfContentsModelTest, EpubSliderTests
- `FeatureSettingsTests` — ServerConnectionFormTest, UnifiedReaderThemeAddedTests
- `YabaiAppTests` — LoopConnectivityReviewTests

## Verification

Ran `scripts/kit-test.sh --filter` on the changed targets and source rules. Fixed two test compile mistakes and the stale EPUB trailing-space expectation. Final focused run passed 97 tests. Nine existing known issues in AppThemeAddedTests cover surface cards and character alpha values.

```text
✔ Suite LibraryCardAccessibilityTests passed after 0.840 seconds.
✔ Test run with 4 tests in 1 suite passed after 0.840 seconds.
```

Ran `scripts/kit-test.sh --skip` once across the package. The skip pattern covers the file-import cases listed in [the earlier review](shared-look-ux-b.md#remaining-failures-by-test-name) and `LibraryPreferencesAdditionsTest/startupBatch`. No test source was disabled. Scoped `git diff --check` exited 0 without output.

The package run reported 3,929 tests across 28 targets and one failure. `SourceMenuLabelTests.narrowToolbarKeepsTheWholeSourceLabel` caught the default menu compressing. Restored its default and kept compression explicit in the Library. Added a narrow-width render at Large and Accessibility 2.

```text
✔ Test run with 574 tests in 94 suites passed after 2.335 seconds.
Note: Some test targets reported failures:
  - FeatureNavigationTests (Swift Testing)
```

The final filtered check passed all 27 tests. No second package run.

```text
scripts/kit-test.sh --filter 'FeatureNavigationTests|LoopConnectivityReviewTests|libraryStatusDropsTheWholeWordBeforeTheSourceShortens'
✔ Test librarySourceCanShortenWithoutWrappingAtLargeType() passed after 0.501 seconds.
✔ Test narrowToolbarKeepsTheWholeSourceLabel() passed after 0.501 seconds.
✔ Suite SourceMenuLabelTests passed after 0.501 seconds.
✔ Test run with 25 tests in 7 suites passed after 0.502 seconds.
```

## iPhone checks and plan

No new iOS-only API. The shared field reuses `keyboardType`, `textContentType`, `textInputAutocapitalization` and `autocorrectionDisabled`. Window appearance uses `preferredColorScheme` and the existing `ScreenAppearance` probe. I used a 60% blend toward Paper ink for the native selected tab. Its modelled contrast is 8.0:1 against a 13% shaded raised surface. Disabled button contrast starts at 3.67:1. The native glass can vary with content.

For `IOS_PORT_PLAN.md`, record C1–C7 implemented in the shared checkout. Leave hardware review open for comic status text and restoration in Follow device, panel appearance, Paper dock glass, password AutoFill and narrow Library controls at large type with VoiceOver. No signing, simulator or device run.
