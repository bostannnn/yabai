# Shared look on iPhone • independent review

25 December 2026 · **Partly fixed.** Fix the blank-search path first. A reader can turn off every filter without getting the control that brings them back. The normal nonempty search, per-source sort storage, cross-source picks, EPUB end guard and offline cover state work well.

I compared the current working tree with Android. Swift file paths below start at `YabaiKit/Sources/` unless marked as tests. Kotlin filenames refer to the corresponding Android modules. “Ran” means a filtered Mac test, including temporary probes that asserted the observed result. “Read” means a source comparison. No phone, simulator, live server or VoiceOver session.

## Findings in priority order

### 1. Blank Show all strands the reader without their filters

**Ran.** With PDF selected and an EPUB in the source, open Search and tap Show all without typing. The grid loses the filter, the query is empty and Clear search is absent. A later unrelated search and clear brings the PDF filter back. The saved preference survives.

`FeatureLibrary/LibrarySearchPanelState.swift:73–81`, `AppCore/AppLibraryBrowseController.swift:11–18,54–59`, `YabaiApp/LibraryTopBar.swift:27–29`. Android `LibrarySearchPanel.kt:89,108,159–160,208–210` offers the footer only for a nonblank search with matches outside Add books. `LibrarySearchPanelHost.kt:53–66,130–133` restores filters when the query clears.

Hide the footer for blank input, guard the controller against blank Show all and use Android’s “Show all N in All books” wording. Change `Tests/FeatureLibraryTests/LibraryScreens2SearchTagsAddedTests.swift:29–34` and `Tests/YabaiAppTests/AppFrameRoundOneTests.swift:49–52`, which expect the extra copy or the blank footer.

### 2. Search closes after every list pick and hides membership

**Ran the tap and dismissal. Read the row and accessibility wiring.** In Add books, search for Salt and tap it. The panel starts closing with zero picks. The count becomes one only after dismissal. Reopen Search and the row gives no indication that another tap will remove Salt. Show all is also offered.

`FeatureLibrary/LibrarySearchPanel+Views.swift:72–85`, `LibrarySearchPanelState.swift:111–120,133`, `YabaiApp/LibrarySearchPanelHost.swift:55–60`. Android `UnifiedReaderScaffold.kt:374` supplies the selection to `LibrarySearchPanel.kt:81–96,107–108,136–143`. It toggles in place, shows checked rows even for recents and omits the footer.

Pass the adding session’s membership and toggle callbacks into the panel. Keep it open for taps and Return, expose selection to VoiceOver and hide Show all. `Tests/YabaiAppTests/ListAddingSessionTests.swift:89–92` manually finishes closing before inspecting the count. Test two picks in one panel instead.

### 3. Stop adding offers to save a cancelled edit

**Ran.** Pick one book and press Stop adding. A Save/Discard dialog appears and list mode remains active. Android’s explicit close goes straight back to the unchanged list. Switching tabs with edits correctly asks on both platforms.

`YabaiApp/AppListLibraryModes.swift:134–141`, `UnifiedReaderScaffold.swift:255–261`. Compare `LibraryTopBarControls.kt:165–173`, `UnifiedReaderScaffold.kt:285–300` and `AppListLibraryModes.kt:82–89,137–150`. Remove the save request from explicit cancel and keep it in departure reconciliation. Restore the immediate cancel-and-reopen check in `Tests/YabaiAppTests/ListAddingSessionTests.swift:225–231`. The added manual Discard step masks the change.

### 4. Common iOS connection failures bypass Details

**Ran with constructed Foundation errors.** On first sign-in, both a missing host and a refused connection can show the full “Unable to connect to Kavita” message inline with no Details button. The English descriptions “A server with the specified hostname could not be found.” and “Could not connect to the server.” miss the substring list.

`AppKavita/AppKavitaCoordinator.swift:94,195–202`, `AppCore/RemoteSourceErrorMessage.swift:5–11`, `FeatureSettings/ServerConnectionForm+Views.swift:70–72`, `ServerProblem.swift:24–31`. Android `ServerProblem.kt:27–39` recognizes its network wording and shows “Can't reach Kavita. Check the address, and that the server is on.” The Swift test at `Tests/FeatureSettingsTests/ServerConnectionFormTest.swift:9–20` feeds Android-style messages.

Carry the connection failure category through to the existing `unreachable` argument before converting the error to text. Keep authentication errors separate.

### 5. A previous No matches message can clear a newer query

**Ran.** After “xyz” returns no results, type “Salt” or erase the query. Until the next result arrives the panel still offers No matches and Clear search. That button can erase “Salt”. Previous book taps and Return are correctly guarded.

`FeatureLibrary/LibrarySearchPanelState.swift:73–89,110–120`, `LibrarySearchPanel+Views.swift:62–68`. Android `LibrarySearchPanel.kt:123–125` checks `resultsAreCurrent` before showing the empty state. Gate the empty state and its button on a matching, completed nonblank query. Test the interval before the next update.

### 6. Filter letters, Done and Details are under 44 pt

**Ran SwiftUI layout measurements.** At 350 pt the 26-letter grid was 110 pt tall. Nine columns and 4 pt gaps allow about 35 × 34 pt per letter. Done rendered at 83 × 40 and Details at 46 × 40. The surrounding padding lies outside those buttons.

`YabaiUI/AppLetterGrid.swift:5–7,22–26,35–40`, `AppLayout.swift:24`, `AppButtons.swift:35–38`, `YabaiApp/AppListLibraryModes.swift:166–169`, `FeatureSettings/ServerProblem.swift:44`. Android `AppLetterGrid.kt:45–56,67,84–85` shares the dense grid. `LibraryTopBarControls.kt:186–195` and `ServerProblem.kt:42–56` use the shared buttons. Apply the requested iPhone minimum inside the hit area and derive the number of columns from available width.

### 7. Unchecked controls disappear against light surfaces

**Ran sRGB contrast calculations for all 11 palettes.** Unchecked filter rings on the flat panel ground measure 2.28:1 in Paper, 2.25 in Sepia, 2.34 in Panel Pop and 2.06 in Detective. In Paper, the off switch track is 1.58:1 against the page and its white thumb is 1.67:1 against the track. Both fall short of 3:1. VoiceOver has a value for these controls.

`YabaiUI/LoopChoiceControls.swift:31–36`, `AppControls.swift:28–40`, `LoopSurfaceDepth.swift:48–60`. Android `LoopChoiceControls.kt:60–65` and `AppControls.kt:72–78` share the alpha choices. Give the empty ring and off track a theme-specific outline reaching 3:1 and check thumb contrast. This is a shared accessibility issue.

### 8. Selected filter counts fall below 4.5:1

**Ran across 11 palettes.** On a selected format, the count measures 4.26:1 in Blueprint, 4.28 in Panel Pop and 4.36 in OLED. Panel Pop’s selected reading-status caption measures 4.42:1. Measurements use the flat end of the panel gradient, or the container in OLED.

`FeatureLibrary/LibraryFacetButtons.swift:17–25` and `YabaiUI/LoopCatalogControls.swift:180–181` use plain muted ink. Android `LoopFacetButton.kt:41–46,65–66` uses the shared wash and `LoopCatalogControls.kt:207` changes the selected status ink. Use the existing wash, onWash and mutedOnWash roles and test the actual pairs. `Tests/YabaiUITests/LoopColorsTest.swift:42–50` checks the safer combinations even where the views bypass them.

### 9. Long place names truncate at accessibility size

**Ran a constrained layout and read the line limit.** With Accessibility 2 requested, “Saint Vincent and the Grenadines” measured 247 pt in the Mac renderer. A 280 × 52 pt Set in row leaves at most 228 pt after its 24 pt check and two 14 pt gaps, even before the count and bar inset. The single line cannot fit.

`FeatureLibrary/LibraryFilterOverviewSections+Views.swift:117–122`, `YabaiUI/AppCheckRow.swift:31–38`. Android `AppCheckRow.kt:51,78–87` also ellipsizes, with a minimum row height. For iPhone accessibility sizes, permit multiline labels and use a minimum height. The Mac measurement establishes the width conflict only.

### 10. Follow device leaves the second theme identifiable only by border colour

**Ran the tile model and read the view.** In light mode Paper has a check. Graphite’s “Used at night” is available to VoiceOver, while sighted readers get a different one-point border, the same width as an unrelated tile. The switch explanation is good.

`FeatureSettings/ThemeSettingsPage+Views.swift:11–15,80–85,114–123`. Android `ThemeSettingsPage.kt:146–149,171–190` shows “by day” and “by night” and marks both with a two-unit ring. Render those captions beside the names and use the paired ring width. Keep the existing spoken values.

## Original iPhone checklist

| # | Status | Evidence |
|---|---|---|
| 1 | Fixed for Kotlin parity | ✓ requires the visible end. Moving back saves the earlier locator and clears completion. Neither finished host has a separate Undo action. Dismiss alone leaves completion in place. |
| 2 | Partly | Whole-source and series search work. Blank Show all and pending empty results need fixes 1 and 5. |
| 4 | Partly | Device-list picks, count and order survive source changes. Search and explicit cancel differ in findings 2 and 3. |
| 6 | Partly | Loop action colours are in use. Selected filter text still misses the contrast target. |
| 7 | Partly | Settings alignment and Details are implemented. Native connection messages can miss the friendly path. |
| 8 | Fixed | Dark comic chrome and status appearance pass the model checks. |
| 11 | Fixed | Unreachable remote books fade to 60% and announce availability. Local, downloaded and series items are exempt. Retry holds the prior state only for the same source. |
| 15 | Fixed | Reading card grows and list text scales. The separate filter-row limit is finding 9. |
| 16 | Fixed | Shelf, grid and row titles use the book serif, including comics. |
| 17 | Fixed | Preview and live EPUB subtitles share the numbered-title rule. |
| 18 | Fixed | Fresh fields are empty. No old server host or owner name found in the scoped source scan. LAN examples and synthetic test hosts remain. |
| 19 | Partly | Row and switch explain Follow device. The paired tiles lack the visible day and night captions. |
| 20 | Fixed | Repeat reverses, the sheet stays open, changing sort resets that source only, and both stores retain the other source’s direction. |
| 21 | Fixed | One invitation and action, three outlines and a 360 pt action cap. |
| 22 | Partly | Language names, saved codes, section order and zero-count disabling work. Values can still swap positions by count on both platforms. Findings 6–9 affect these controls. |
| 23 | Partly | Search ground, underline fields, comic tabs and Paper tab tint are addressed. The earlier report’s disabled Connect minimum remains below the requested text threshold. |

The original review marks 3, 5, 9, 10, 12–14 and 24 inapplicable or absent on iPhone. Journal was excluded.

## Evidence and limits

- **Finish.** `FeatureReaderEPUB/EpubReaderScreenEffects.swift:90–101`, `EpubReaderScreenState.swift:221–232` and `YabaiApp/ReaderFinishedHost.swift:96–112` agree with `EpubReaderEntry.kt:502,535–549,577` and `ReaderFinishedHost.kt:93–102`. The review summary’s separate Undo wording goes beyond these hosts. The passing test at `Tests/FeatureReaderEPUBTests/EpubCompletionPersistenceTests.swift:37–63` sends a previous-page event.
- **Filters.** A scratch test narrowed five English and two Japanese books to two Japanese PDFs. Japanese moved above English, which stayed disabled. Both `FeatureLibrary/LibraryFilterSectionsModel.swift:144–150` and `LibraryFilterSectionsModel.kt:76–78` sort by current count after retaining values. Keeping literal row positions would require a shared change to preserve first-seen order.
- **Test comparison.** For the five `LibraryFilterSheetValuesTest.kt` cases, five Swift equivalents cover the intended behavior, zero weakened and zero missing. The two-source storage case from `LibraryBrowsePreferencesStoreTest.kt:76–88` has partial permanent coverage in `LibraryBrowsePreferencesCodecAddedTest.swift:9–25`. The temporary two-source test checked both stores. One existing cancellation test weakened its original guarantee as described in finding 3. No module-wide port count claimed.
- **Scope.** Changed only `reviews/shared-look-ux-review.md`. Removed nine temporary tests from three test targets. No imports of reader files, full-package run, commits or changes to the excluded work. The private-host scan compared removed URL hosts with iOS source, test fixtures and scripts and checked for owner names and local paths. It cannot establish the provenance of every example string.
- **Suggested plan entry.** Record the three shared-look passes as reviewed with search, list cancellation, connection errors and accessibility follow-up pending. Keep the existing device checks open.

## Commands and last lines

Read-only inspection used `cat`, `nl -ba`, `sed`, `rg`, scoped `git diff` and `git status --short`. A local Python scan compared old hosts without printing addresses. A process-status check during the final build was blocked by the sandbox. The filtered run finished independently.

The first run included a scratch assertion that Portuguese (Brazil) would exceed a 350 pt row. It fit, so I dropped that claim. The same command then passed 84 tests including nine probes with the compact place-name case.

```text
scripts/kit-test.sh --filter 'reviewUX|EpubCompletionPersistenceTests|EpubTableOfContentsModelTest|LibraryFiltersFixtureTest|LibraryFilterSheetModelTest|LibraryBrowseStateCoordinatorTest|reversedSortRoundTripsAndOldKeyStaysNatural|devicePicksAcrossSourcesKeepPickOrder|serverExitAsksOnlyWithNetChanges|leavingTabSavesSearchPickAndRemoval|recentIncludesFilteredBooksAndOpenLeavesTheGridAlone|localSearchDoesNotEditTheGridUntilShowAll|openSeriesSearchIgnoresFiltersButKeepsItsKey|changingQueryImmediatelyRetiresTagsAndPreviousRowActions|LibraryCardAccessibilityTests|LibraryReadingTitleFixTests|checkingHoldsOnlyTheCurrentSourcesLastAnswer|userRetryShowsCheckingBeforeRefusal|LoopColorsTest|SharedListLookTests|ThemeSettingsPageTest|ServerConnectionFormTest|ReaderBarsOverDarkTests'
Note: Some test targets reported failures:
  - YabaiUITests (Swift Testing)

# Repeat after correcting the scratch case
✔ Test userRetryShowsCheckingBeforeRefusal() passed after 0.643 seconds.
✔ Suite RemoteSourceConnectivityStartupCoordinatorTest passed after 0.644 seconds.
✔ Test run with 1 test in 1 suite passed after 0.644 seconds.

rg --files YabaiKit/Tests -g 'ReviewUXScratch.swift' | wc -l
0

# Existing tests only after cleanup, 88 passed across nine target summaries
scripts/kit-test.sh --filter 'EpubCompletionPersistenceTests|EpubTableOfContentsModelTest|LibraryFiltersFixtureTest|LibraryFilterSheetModelTest|LibraryBrowseStateCoordinatorTest|reversedSortRoundTripsAndOldKeyStaysNatural|devicePicksAcrossSourcesKeepPickOrder|serverExitAsksOnlyWithNetChanges|leavingTabSavesSearchPickAndRemoval|recentIncludesFilteredBooksAndOpenLeavesTheGridAlone|localSearchDoesNotEditTheGridUntilShowAll|openSeriesSearchIgnoresFiltersButKeepsItsKey|changingQueryImmediatelyRetiresTagsAndPreviousRowActions|LibraryCardAccessibilityTests|LibraryReadingTitleFixTests|checkingHoldsOnlyTheCurrentSourcesLastAnswer|userRetryShowsCheckingBeforeRefusal|LoopColorsTest|SharedListLookTests|ThemeSettingsPageTest|ServerConnectionFormTest|ReaderBarsOverDarkTests|added_sort_and_view_controls_keep_open_five_stops_and_callback_values|added_saveable_sheet_sort_and_tags_roundtrip|previewAndConfirmedReaderPositionUseTheSameChapterAndPage|emptyManualListHasOneInvitation|tileNamesCanWrapAtAccessibilitySizes|LibraryPagingFeatureTest|SourceProfilesTest'
✔ Test reversedNeverPages(_:) with 7 test cases passed after 0.020 seconds.
✔ Suite LibraryPagingFeatureTest passed after 0.021 seconds.
✔ Test userRetryShowsCheckingBeforeRefusal() passed after 0.644 seconds.
✔ Suite RemoteSourceConnectivityStartupCoordinatorTest passed after 0.645 seconds.
✔ Test run with 5 tests in 2 suites passed after 0.646 seconds.
```
