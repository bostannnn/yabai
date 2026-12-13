# Slice 72 — Library and screen fixes from phone walkthrough 1

## 1. Files changed

All paths below are under `ios/YabaiKit/` except this new report, `ios/reviews/library-screen-fixes-swift.md`.

| Owner | Files under Sources | Files under Tests |
| --- | --- | --- |
| FeatureLibraryShelves | LibraryShelvesStateComputer.swift, LibraryShelvesSections.swift, LibraryShelvesZone.swift | LibraryShelfBrowserTabsTest.swift, LibraryShelfTabCountsTest.swift, LibraryShelvesAddedTest.swift, LibraryShelvesScreensTests.swift |
| FeatureLibrary | LibraryFilterSectionsModel.swift, LibraryCover+Views.swift, LibraryBookPage.swift, LibraryBookPage+Views.swift | LibraryBookPageTest.swift |
| FeatureJournal | JournalScreen.swift | None |
| FeatureSettings | SourceStartFlow+Views.swift | SettingsFlowAddedTests.swift, SettingsFixRound1Tests.swift |
| YabaiUI | AppSettingsList.swift, AppTopBar.swift, AppSheet.swift | None |

No Android, plan, design system, signing, app wiring, dependencies or reader changes. No edits to the marquee, text measurement, LibraryScreen, LibrarySourceIndex or AppCatalogStateCoordinator.

## 2. Findings, Kotlin coverage and changes

### Q6 — In progress

**The eight came from the shelf list.** Screenshots 03 and 05 show the same unfiltered Grimmory library of 2,190. The card shows Ninth House at 37%. Under the ordinary Continue reading card, its book was already in the eight. Only the strip omitted it. No raw progress rows were supplied to identify the extra book counted by Filters.

- Kotlin `LibraryShelvesZone.kt:52–60` and Swift `LibraryShelvesZone.swift:45–53` take the first shelf entry unless a reading order overrides the card. Kotlin `LibraryShelvesSections.kt:57–65,133–135` and pre-change Swift `LibraryShelvesSections.swift:14–24`, `LibraryShelvesZone.swift:98–102` counted the full list, suppressed a card-only tab and excluded the card from the strip. Swift `LibraryShelvesSections+Views.swift:16–19` passes that count directly to `AppTabPill.swift:32`.
- Grimmory has no series grouping or database shelf override (`SourceProfiles.swift:184–211`). `AppLibraryShelvesStateBinding.swift:4–6` passes items and progress. Kotlin `LibraryShelvesStateComputer.kt:39–45,68–87` and pre-change Swift `LibraryShelvesStateComputer.swift:38–41,53–68` skip complete and “Just started” books. The latter includes positive progress under 1% or page 1 of several (`LibrarySupport.kt:54–56`, `LibrarySupport.swift:72–75`).
- Filters uses any positive unfinished fraction (`LibraryProgress.kt:15–19`, `LibraryProgress.swift:2–3`, `LibraryDerivedStateComputer.kt:249–255,358–361`, `LibraryDerivedStateComputer.swift:91–95,140–142,268–269`). The chip reads the resulting facet count (`LibraryFilterSheetModel.kt:122`, `LibraryFilterSheetModel.swift:177`, `LibraryScreenBinding.swift:68`). Eight books at 37% and one at 0.5% therefore gave 8 and 9. This explains the discrepancy for identical data without assuming the card was subtracted.
- Swift now uses the existing per-book Filters predicate (`LibraryFilterSectionsModel.swift:228–232`, now package-visible, matching `LibraryFilterSectionsModel.kt:187–191`). A nonempty list gets a tab and its first 12 books in Kotlin order, descending last read then descending fraction. See all already uses the whole list (`LibraryShelfItemsSheet.kt:113–125`, `LibraryShelfItemsSheet.swift:35–46`). A separate reading order still cannot turn an unread recommendation into a started book.

The regression compares the real derived Filters count with the zone, card, strip and browser. It uses nine Grimmory EPUBs including an older book at 0.5%. The separate page-one test retains zero progress as unstarted.

### 12 — Shelf image bounds

`LibraryShelvesSections.kt:186–205` and `LibraryShelvesCards.kt:47–81` give the shared tile a 2:3 slot. `LibraryCover.kt:98–110,214–218` fills it with a centred crop. Swift `LibraryShelvesSections+Views.swift:39–55` → `LibraryShelvesCards.swift:11,53–59` → `LibraryCoverActionCard.swift:83–86` already set the Small width and aspect ratio. In `LibraryCover+Views.swift:118–124` the old scaled-to-fill Image could retain a 96×171 child frame inside the clipped 96×144 view. That measurement alone does not prove a top-aligned visual crop.

`LibraryCoverArtwork` (same file, lines 130–143) draws a centred aspect fill inside a clipped Canvas at the face size, with no oversized image child. The button keeps its label. This shared drawing path also serves the grid. As printed still sizes the face first (lines 50–70). Card, badge, shadow and marquee layout are unchanged. The render test uses a 96×171 source with transparent ends and checks both edge pixels and the 96×144 output.

### 16 — Status bar

The previous iPhone hosts relied on automatic behavior, with no explicit soft edge. Settings uses `SettingsLayout+Views.swift:27–37` and `AppScreenHost.swift:9–16`. Lists has its own scroll view (`ListsScreen+Views.swift:32`, `ListsTab.swift:30`), as does Library (`LibraryScreen.swift:359` for the bar). All three go through `AppTopBar.swift:16–23`. Its iOS branch now requests the [system soft edge](https://developer.apple.com/documentation/swiftui/scrolledgeeffectstyle/soft) at the top. [SwiftUI applies the style to scroll views in the hierarchy](https://developer.apple.com/documentation/swiftui/view/scrolledgeeffectstyle(_:for:)), so no grid scroll callback, inset or extra overlay is needed. The selection background remains intact.

Journal goes straight from `AppJournalWarmup.swift:64` to `JournalScreen.swift:21–26`. It gets the same style directly. Finished is a shelf in Library and its See all browser uses `LibraryShelfBrowserTopBar.swift:36`. The separate completion screen is a content-height sheet (`JournalFinishedScreen.swift:179`), so the content-height scroll view in `AppSheet.swift:54–63` gets it too. There is no separate Finished tab (`AppTabBar.swift:35–40`). Other screens using the shared bar or content-height sheet inherit the style. This is native iPhone chrome. No new Android screen port. Mac validation covers compilation of the shared code and UI rules. Visual behavior needs iOS.

### 17 — Book page

Kotlin `LibraryBookPage.kt:280–289,308–309` puts a titleless header inside the scrolling hero. The phone pins its custom header in `AppSheet.swift:49–53` but Swift `LibraryBookPage+Views.swift` previously always passed nil. Lines 120–126 now track only whether the bottom of the actual title has passed the vertical scroll viewport's top. Lines 212–221 pass the same `pageText().title` as the hero and animate insertion/removal with the kit effects animation unless Reduce Motion is on. `AppPanelHeader.swift:20` already truncates to one line. Back and Close stay pinned. `LibraryBookPage.swift:49–50,114` resets visibility on book changes. The test covers visibility in both directions, related navigation, Back and reopening.

### 15 — First launch

Kotlin `SourceStartFlow.kt:86–110,144–161,186–200` has one clickable row and the same server selection for both sources. Swift `AppSettingsList.swift:105–109` contains child accessibility elements for rows with independent controls. On first launch this exposed icon, text and chevron individually. The opt-in `AppSettingsRow(buttonLabel:)` path at lines 100–103 uses one plain native Button with decorative contents hidden. `SourceStartFlow+Views.swift:20,272–280` supplies title and supporting line for both servers and Files. Other rows retain independent controls.

The first choice had two risks. XCUITest targeted a label fragment (`W7SimulatorTests.swift:15–23`). Also, setting page alone allowed the push binding to become true while the destination's observation-ignored model was still nil until the next `StartPages.update` (`SourceStartFlow+Views.swift:88–103,128,205–227`). The row action now builds or reuses the selected presentation synchronously before publishing page (lines 32–39). There is no Kavita-specific work, authentication or sync on selection. A Mac test reads the destination immediately after one action, without a second receive or sleep. The original simulator timing cause remains unconfirmed.

No repeating work was found in the visible chooser. `ThemeSettingsPage+Views.swift:114` and `AppGround.swift:3` use static canvases. `AppSettingsList.swift:85–109` and `AppPress.swift:38` have finite transitions. `UnifiedReaderRoute.swift:69–80` replaces the tab shell during first launch. The toast timer returns without a message (`AppToast.swift:104–105`). No skeleton, repeating animation, timer, progress timeline or spinner runs in the chooser. SyncBar is conditional on a running sync on another page (`SourceStartFlow+Views.swift:315–318`). No idle workaround was added. The 70-second wait needs a fresh simulator measurement.

## 3. Tests

This is a fixes slice. No new Kotlin test ports were assigned, skipped or disabled. Current Kotlin `@Test` counts under `src/test` plus `src/androidTest` are 30 + 10 for library-shelves, 224 + 16 for library, 55 + 0 for settings, 88 + 5 for journal and 36 + 0 for ui-components. Existing ports remain in place. No APK, reader, unrelated feature or new fixture generation work was assigned.

Four Swift tests added, described with their fixes above.

- `LibraryShelfTabCountsTest.addedInProgressMatchesFilters`
- `LibraryShelvesScreensAddedTests.addedSmallShelfArtworkFillsAndClipsTallImageToCard`
- `LibraryBookPageTest.addedPinnedTitleFollowsHeroVisibilityAndResetsBetweenBooks`
- `SettingsFlowAddedTests.addedFirstLaunchChoiceLabelsAndImmediateKavitaDestination`

Updated shelf expectations in the following tests.

- `LibraryShelfBrowserTabsTest.justStarted` includes the positive first page and excludes zero.
- `LibraryShelfTabCountsTest.onlyBook` and `LibraryShelvesAddedTest.onlyReadingCard` retain the tab alone and alongside Finished.
- `LibraryShelvesZoneActionsTest.shelfTabsSwitchTheStrip` expects both books in order.
- `LibraryShelvesZoneActionsTest.readingCardDetailsOpensTheBookPage` and its active replacement `LibraryShelvesScreensAddedTests.added_current_kotlin_reading_card_text_and_details` expect the single tab. The former remains disabled for its existing stale uppercase headline assertion.

`LibraryShelfTabCountsTest.wholeShelf` only drops the obsolete ID argument. `SettingsFlowAddedTests.choices`, `.connect` and `SettingsFixRound1Tests.mountedStartFlowUpdatesOnOwnerAndHostChanges` pass the current server entries into selection.

## 4. Deviations, kit and remaining checks

- `LibraryShelvesStateComputer.swift:57–59` admits positive “Just started” books so shelf membership agrees with Filters for the same books.
- `LibraryShelvesSections.swift:15–21` keeps a card-only tab and `LibraryShelvesZone.swift:99–100` keeps the card in the strip, per the user's 2026-12-13 choice.
- `LibraryBookPage+Views.swift:216–220` pins Close and fades in the offscreen book title to preserve context on iPhone.
- iPhone-specific native scrolling and the button accessibility representation preserve the actions. YabaiUI adds only the optional `buttonLabel` path to the row API. No new header option, tokens, assets or dependencies.
- The only new API used exclusively in iOS branches is `scrollEdgeEffectStyle(.soft, for: .top)` in AppTopBar, JournalScreen and AppSheetLayout. Canvas, title geometry in `.scrollView`, animation, button and accessibility modifiers compile in shared SwiftUI code.

**Design system follow-up.** In Library home, document the iPhone's positive unfinished progress rule, nonempty tab, card-inclusive strip and one-line title handoff beneath the sheet handle. In titles.md say the hero and pinned title take turns. In layout.md specify the system soft top edge and one labelled button per first-launch choice. The existing cover rule already calls for centred 2:3 cropping and an As printed override.

**Simulator review for Claude.** Build iOS and run W7SimulatorTests on a fresh install. Check exactly one full-width button per choice, with title and subtitle only. Tap Kavita first, including its icon and empty row area on separate passes, and check for Connect Kavita within two seconds. Check Back, Grimmory, Files, Not now and direct Add server. Time launch to idle separately from XCUITest hierarchy queries and fixed sleeps. If the delay repeats, capture a main-thread and animation trace. Check all scrolling tabs, Finished browser and overflowing completion sheet, including a return to the top and the Library selection bar. Check the single- and multiline hero threshold, truncation, fade back, Reduce Motion, Back, Close and related books. Inspect tall and wide covers, As printed and the accessibility frame.

**Phone review.** Recheck the real Grimmory snapshot with no filters, compare the shelf tab, See all and Filters, and identify any residual difference by book ID. Recheck real artwork, status-bar contrast under the clock, battery and island, and title motion during a physical flick. A Mac render cannot establish the phone's accessibility tree, tap latency or compositor behavior.

**Scope question.** Filters on a grouped Kavita root can count a whole series as one, including a series with a finished issue and an unread successor (`LibraryDerivedStateComputer.kt:345–355`, Swift lines 257–266). Shelves enumerate individual books. I kept Kotlin's grouping and the strip limit. Comparing distinct scopes or changing series semantics would require a separate decision.

## 5. Commands and final output

All five requested filters exited 0 offline. No full suite, simulator build or device run. The first exploratory shelf build overlapped a change to the Settings selection signature and failed on the stale module interface. The subsequent build and a final repeat of the shelf filter passed. The log excerpts below are from the final run of each filter. The only compiler warning was in the cached ZIPFoundation manifest for its deprecated watchOS v4 deployment target. None came from the changed targets.

The logs contain eight pre-existing skips (three stale Kotlin shelf text checks, two device-only library checks and three Android settings checks for window classes or old preference migration). The nine known issues in AppThemeAddedTests also appear in the slice 71 log (six surface aliases and three alpha comparisons). The three UI source rules passed. I inspected the first-launch Mac render at `YabaiKit/.build/slice60-renders/launch.png` for row layout.

```text
scripts/kit-test.sh --disable-automatic-resolution --filter FeatureLibraryShelvesTests
✔ Test added_prefetch_delays_direction_dedupe_generation_and_variant() passed after 2.633 seconds.
✔ Suite LibraryShelfItemsBrowserAddedTests passed after 2.634 seconds.
✔ Test run with 70 tests in 15 suites passed after 2.634 seconds.

scripts/kit-test.sh --disable-automatic-resolution --filter FeatureLibraryTests
✔ Test readyEmptyTopContentContractDoesNotLeaveDelayedGridShift() passed after 4.082 seconds.
✔ Suite LibraryScreenTopContentTest passed after 4.085 seconds.
✔ Test run with 370 tests in 68 suites passed after 4.086 seconds.

scripts/kit-test.sh --disable-automatic-resolution --filter FeatureSettingsTests
✔ Suite SettingsFlowAddedTests passed after 1.188 seconds.
✔ Suite SettingsFixRound1Tests passed after 1.188 seconds.
✔ Test run with 116 tests in 23 suites passed after 1.189 seconds.

scripts/kit-test.sh --disable-automatic-resolution --filter YabaiUITests
✔ Test nativeNavigationFrame() passed after 0.019 seconds.
✔ Suite ComponentRenderTest passed after 3.525 seconds.
━ Test run with 141 tests in 25 suites passed after 3.526 seconds with 9 known issues.

scripts/kit-test.sh --disable-automatic-resolution --filter YabaiAppTests
✔ Test finishedRecordsOrderAndShowsItOverFinished() passed after 0.103 seconds.
✔ Suite AppListsHostsTests passed after 7.711 seconds.
✔ Test run with 82 tests in 13 suites passed after 7.712 seconds.

git diff --check
(no output, exit 0)
```

Source checks used `rg`, `nl`, `sed`, `git diff` and the walkthrough screenshots. No changes were made to Android or the dependency cache configuration.

## 6. Proposed IOS_PORT_PLAN.md update

Slice 72 implemented and Mac-filter verified. Record the three In progress differences and the pinned title handoff in Decisions. Shelf art now draws in its frame, the phone requests soft top edges, and first launch has single-button rows with the Connect model ready at selection. Keep the simulator idle wait and first-tap latency open for measurement. Leave the parity checklist pending the simulator review, outside-sandbox full suite and line 73 phone walkthrough.
