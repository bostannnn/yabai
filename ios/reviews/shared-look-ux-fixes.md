# Shared look fixes for iPhone

- F1 Done. Blank Show all is hidden and ignored. The footer reads “Show all N in All books”.
- F2 Done. Taps and Return toggle picks in place. Rows expose selection to VoiceOver, including recents. Two picks tested in one opening.
- F3 Done. Stop adding discards edits immediately. Leaving by tab still asks.
- F4 Done. Transport failures show the plain message and Details at sign-in and later. TLS and credential errors keep their own messages.
- F5 Done. No matches and Clear search require a finished, current, nonblank query.
- F6 Done. Letters adapt to width. Letters, Done and Details have at least 44 pt targets.
- F7 Done. Empty rings pass 3:1 in all 11 palettes. Detective uses 0.55 opacity. The switch is unchanged.
- F8 Done. Selected counts and status captions pass 4.5:1 on the wash in all 11 palettes.
- F9 Done. Check rows wrap and grow at accessibility sizes.
- F10 Done. Both device themes show their day or night caption and a 2 pt ring.
- F11 Done. Three sliders use AppHorizontalScrub. Vertical swipes leave values alone. Taps, horizontal scrubbing and adjustable actions remain.
- F12 Done. Fields share a baseline and use a label above one focus and error underline. The initializer remains compatible.
- F13 Done. Wide actions fill available widths through 480 pt and cap at 360 pt above that.
- F14 Done. Show and Hide align with the underline’s end and retain a 44 pt target.
- F15 Done. The reading-card menu follows the measured center of the heading.
- F16 Done. Recently read progress captions can use two lines.
- F17 Done. Library, Language and Mood keep their first ranking and append new values. Other rankings are unchanged.

## Files changed
Paths under YabaiKit omit .swift. This report is the only new document.
- `Sources/AppCore/` AppLibraryBrowseController, AppOwnerSync, RemoteSourceErrorMessage
- `Sources/AppGrimmory/` AppGrimmoryCoordinator
- `Sources/AppKavita/` AppKavitaCoordinator
- `Sources/FeatureLibrary/` LibraryCoverActionCard, LibraryFacetButtons, LibraryFilterSectionsModel, LibraryFilterSheetValues, LibraryPagesFilterSection+Views, LibraryReadingCard, LibraryReadingCardText, LibrarySearchPanel+Views, LibrarySearchPanelState, LibrarySearchResults+Views, LoopReadingCard
- `Sources/FeatureLists/` SmartListRuleSheets+Views
- `Sources/FeatureSettings/` ServerConnectionForm+Views, ServerProblem, SourceSettingsEntry, SourceSettingsPage+Views, ThemeSettingsPage+Views
- `Sources/YabaiApp/` AppListLibraryModes, LibrarySearchPanelHost
- `Sources/YabaiUI/` AppButtons, AppCheckRow, AppControls, AppLayout, AppLetterGrid, AppPress, AppRangeSlider, AppTextField, LoopBookControls, LoopCatalogControls, LoopChoiceControls, LoopColors, LoopReaderControls
- `Tests/AppGrimmoryTests/` AppGrimmoryCoordinatorTest
- `Tests/AppKavitaTests/` AppKavitaCoordinatorTest
- `Tests/FeatureLibraryTests/` LibraryCardAccessibilityTests, LibraryFilterGroupsTest, LibraryFilterSheetModelTest, LibraryScreens2SearchTagsAddedTests, LoopCatalogTests
- `Tests/FeatureSettingsTests/` ServerConnectionFormTest, ThemeSettingsPageTest
- `Tests/YabaiAppTests/` AppFrameRoundOneTests, AppFrameTests, ListAddingSessionTests
- `Tests/YabaiUITests/` ComponentRenderTest, ControlsAccessibilityTests, LoopColorsTest

## Evidence and handoff
Kotlin references include LibrarySearchPanel, UnifiedReaderScaffold, AppListLibraryModes, ServerProblem, ThemeSettingsPage, AppTextField, AppLayout, LoopFacetButton, LoopCatalogControls, LibraryFilterSheetValues and LibraryFilterSectionsModel. Android unchanged.
LibraryFilterSheetValuesTest now has six cases covered in Swift, including the new ordering case. This was a targeted fix, with no module-wide port count.
The filtered run passed 144 tests across six targets. The original cancel-and-reopen test was restored but skipped with other file-import tests. The in-memory two-pick test covers immediate cancellation and reopening. Scoped git diff --check was clean.
Suggested IOS_PORT_PLAN entry — F1–F17 implemented. Keep device checks open for touch arbitration, alignment and VoiceOver. No new iOS-only API. No simulator, live server or full-suite run.

```text
scripts/kit-test.sh --filter 'AppKavitaCoordinatorTest|AppGrimmoryCoordinatorTest|ServerConnectionFormTest|ThemeSettingsPageTest|LibraryFilterSheetModelTest|LibraryScreens2SearchTagsAddedTests|LoopCatalogTests|sourceSearchAndCancel|recentIncludesFilteredBooksAndOpenLeavesTheGridAlone|localSearchDoesNotEditTheGridUntilShowAll|openSeriesSearchIgnoresFiltersButKeepsItsKey|settingsSearchIgnoresHiddenSeriesAndTracksCatalogChanges|ownerAndTabSelectionFollowOneAnother|devicePicksAcrossSourcesKeepPickOrder|serverExitAsksOnlyWithNetChanges|leavingTabSavesSearchPickAndRemoval|LibraryCardAccessibilityTests|LibraryReadingTitleFixTests|LoopColorsTest|ControlsAccessibilityTests|ComponentRenderTest|rangeSliderHandlesAndFillMirrorInRTL|settingsAndSheetValueMinimumHeights|AppWeightRuleTest|AppLayoutRuleTest|DesignSystemRuleTest|FeatureMaterialImportRuleTest|twoSearchPicksAndImmediateStopAdding|LibraryFilterGroupsTest|added_exact_pages_return_does_not_add_inline_range_controls|added_search_screen_results_and_scope_header_render|LibraryFilterOverviewModelTest|loopAccountAndFilterStates'
✔ Test "executeConnect persists session and returns sync guidance message" passed after 0.021 seconds.
✔ Test "execute sync non-network failure does not mark source unavailable" passed after 0.021 seconds.
✔ Test carriesTransportFailuresThroughSignInAndSync() passed after 0.023 seconds.
✔ Suite AppGrimmoryCoordinatorTest passed after 0.023 seconds.
✔ Test run with 5 tests in 1 suite passed after 0.024 seconds.
```
