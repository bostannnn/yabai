# Slice 58 — Journal screens on the iPhone

The checkpoint has been continued in place. The ten checkpoint items are closed, including the complete declaration/state audit below. This report covers both coding sessions. The Journal, day/item sheets, rating editor and Finished content are implemented in `FeatureJournal`; app routing and reader hosting remain line 46, and list actions remain line 59. Device acceptance and the outside-sandbox full suite are still required.

## 1. Files created or changed

Paths below are relative to `ios/`.

**Changed existing files**

- `YabaiKit/Package.swift`: adds only `FeatureJournal → FeatureLibrary` and `FeatureJournal → YabaiUI`.
- `YabaiKit/Sources/YabaiUI/AppButtons.swift`: makes `EnvironmentValues.appButtonFullWidth` public.
- `YabaiKit/Sources/YabaiUI/AppPanelHeader.swift`: propagates its optional content tint to Back, Close and subtitle.
- `YabaiKit/Sources/YabaiUI/AppSheet.swift`: uses the optional `appCoverColors` tint for the native sheet background and its default header.
- `YabaiKit/Sources/YabaiUI/AppTextField.swift`: optional `focusRequest`, `contentColor`, `labelBackground`; existing callers retain their defaults.
- `YabaiKit/Sources/YabaiUI/AppProgress.swift`: optional `progressOpacity`, default 1, for the compact Most read comparison bar.

**New FeatureJournal files** (all under `YabaiKit/Sources/FeatureJournal/`)

- `JournalScreen.swift`, `JournalStatsContent.swift`, `JournalStatsDashboard.swift`, `JournalStatsSections.swift`.
- `JournalStatsCalendars+Views.swift`, `JournalWhatYouRead.swift`, `JournalSheet.swift`, `JournalItemPage.swift`, `JournalGridLayouts.swift`.
- `JournalFinishedShelves+Views.swift`, `JournalFinishedLists+Views.swift`, `JournalFinishedScreen.swift`.
- `JournalRatingEditor+Views.swift`, `JournalReviewState+Views.swift`, `JournalCoverArt+Views.swift`, `JournalCurrentTime+Views.swift`.

**New kit files** (under `YabaiKit/Sources/YabaiUI/`)

- `AppJournalBarChart.swift`: minimum-height bars, empty stubs, highlights, sparse labels and one chart accessibility description.
- `AppJournalCalendarCell.swift`: capped seven-column calendar layout, heat cell, today ring, finished dot, legend and shared calendar dimensions.
- `AppJournalMetrics.swift`: Journal typography, smaller figure units, books/comics split bar, hairlines, finished badge, small short-visit row and four-row skeleton.
- `AppSheetNavigation.swift`: native page stack inside a kit sheet, per-page scroll-to-top, native internal Back, and hidden native toolbar below `AppPanelHeader`.

**New tests/report**

- `YabaiKit/Tests/FeatureJournalTests/JournalRatingEditorComposeTest.swift`.
- `YabaiKit/Tests/FeatureJournalTests/JournalScreenOwnersAddedTest.swift`.
- `YabaiKit/Tests/FeatureJournalTests/JournalScreenRendersAddedTest.swift`.
- `reviews/journal-screens-swift.md`.

No existing slice-20 logic or tests were edited. No FeatureLibrary source was edited. No Android source, generated token/icon file, external Markdown, app host, signing setting or third-party dependency was changed. No branch, commit or push was made.

The only widened existing member is `EnvironmentValues.appButtonFullWidth`. New public view/owner/seam declarations are listed below; no existing Journal logic member required a visibility change.

## 2. Kotlin coverage and whole-slice declaration audit

`J/` means `feature/journal/src/main/java/com/example/unifiedreader/feature/journal/` in the repository root. Every listed Kotlin file was read in full in the continuation. The table covers every composable, supporting declaration and state/effect in the requested files. A helper folded into a Swift body is named explicitly. Original pure logic stays in the corresponding existing Swift file.

| Kotlin file and declaration(s) | Swift destination / phone mapping |
|---|---|
| `JournalScreen.kt`: `JournalScreen` | `JournalScreen.swift`: kit sheet/dialog, vertical scrolling, top/bottom insets, save/delete/open callbacks, initial and changed scroll-under-bar notifications. No screen-name title or top bar buttons. |
| `JournalDeleteConfirmationDialog`, `JournalDeleteTarget.Item`, `deleteTarget` | Same file's `AppDialogCard` and `JournalScreenState.deleteItemId`. Verbatim confirmation copy, Cancel/Remove, and `AppToastMessage("Removed from your journal", .removed)` after the delete callback. The single-case sealed wrapper becomes the optional item ID. |
| `JournalStatsContent.kt`: `JournalStatsContent` | Production `JournalStatsContent` in `JournalScreen.swift`; `JournalScreenState` in `JournalStatsContent.swift`. Time/Books/Taste groups come from existing `journalLayout`, with exactly the Kotlin presence conditions and period-filtered finished lists. Empty period exits before groups, including while catalog metadata loads, as Kotlin does. |
| `section`, `JournalGridRow` | The content `VStack`, group spacing and slot dispatch; one full-width panel per row on the phone. Wide 12-column/span/stack drawing is omitted. Its data rules remain in existing `JournalLayout.swift` and the pure policies below. |
| `JournalHeader`, `JournalStatsScope`, `shiftPeriod`, `monthLabel`, `yearLabel`, `EmptyPeriod` | Content header plus `AppSegmentedRow`/`AppSegment`, previous/next icon buttons and `AppEmptyState`. `yearSelected` is the two-case scope; `selectYear`, `select`, `shift`, `title`, `periodName`, `emptyTarget` implement the state/formatting. The phone uses the segmented control; tablet pill/header arrangements are omitted. |
| `selectedMonth`, `selectedYear`, `selectedScope` (`rememberSaveable`) | `JournalScreenSavedState: Codable`. Month/year selections are independent; initial period bounds and minimum-period clamping use the injected zone/current time. |
| `sheetPages`; remembered first/last timestamps, bounds, overview, loading, summary, facets, period lists and groups | `JournalScreenState.pages`; derived owner properties and the content's `periodLists`. Derived values are recomputed from the current snapshot/source order; they introduce no work or cache lifetime. `update`, `clampSelection` and `dismissMissingItem` replace the keyed effects. |
| `rememberLazyListState`, `scrolled`, `latestOnScrolledChanged`, `LaunchedEffect(scrolled)`, `animateItem` | Native vertical `ScrollView`, `onScrollGeometryChange`, initial `onAppear` notification, current callback captured by the view, and kit motion for changed groups. Scroll position is native view state, not part of the saveable period value. |
| `JournalStatsDashboard.kt`: `JournalPanel`, `JournalSectionHeader` | Same-named Swift views. Kit `AppPanel`, inset 20, heading/subtitle/action slots. The Journal's 17-point internal panel heading is distinct from a shelf section heading. |
| `JournalSummaryPanel`, `SummaryFigure`, `figureText` | `JournalSummaryPanel.figure` and kit `AppJournalFigure`. Balanced rows of two, shorter last row fills the width, vertical/horizontal hairlines; letter units are 66% of the number size. Original `summary`, pace/day/page/finished strings are reused. Medium three-across and Expanded all-across branches are omitted. |
| `BooksAndComicsFigure`, `MixLegend` | `JournalSummaryPanel.mix/legend`, kit `AppJournalSplitBar`: proportional book/comic segments and their time labels. |
| `JournalWhenYouReadPanel`, `JournalPagesPanel`, `JournalTimeByMonthPanel`, remembered `pagesBars`, `BarChart` | `JournalChartData.time/pages`, `JournalCharts`, content `chartPanel`, kit `AppJournalBarChart`. First-wins busiest ties, hourly-window highlights, gaps, sparse axis labels, minimum bar height, empty stubs, colors and full accessibility descriptions. Stretch-to-neighbor tablet branch omitted; phone charts are 72 high. |
| `JournalStatsSections.kt`: `allRatingsSummary` | `JournalPeriodOverview.allRatingsSummary`, using the existing ordered map and rating summary logic. |
| `JournalRatingsPanel`, `RatingBars`, `RatingLine` | `JournalRatingsPanel` with `ratingKinds` and `ratingsHeading`. Combined count/read/average heading, kinds sorted by rating count, five distribution rows for at least three ratings. A lone kind below three has only the combined heading; small kinds alongside another kind retain their line. |
| `JournalMostReadPanel`, `MostReadGroup`, `JournalMostReadRowItem` | `JournalMostReadPanel` and `JournalMostReadRowItem`: finished-count subtitle, top three per group, conditional See all, group hairline, comparison bars only when useful, full-count labels on the all-names page. Existing `journalMostReadGroups` controls grouping/order. Side-by-side tablet groups omitted. |
| `JournalStatsCalendars.kt`: `JournalMonthReadingDaysPanel`, `JournalYearReadingDaysPanel`, remembered `daysByKey`/cells | `JournalReadingDaysPanel`: current overview's days and maximum heat; seven day columns, three months across in Year. Native `LazyVGrid` only arranges months; the kit calendar layout sizes every day/blank. |
| `MonthGrid`, `cellSize`, `HeatCell`, `CellText`, `heatColor`, `HeatLegend` | `JournalReadingDaysPanel.month`, `AppJournalCalendarGrid`, `AppJournalCalendarDefaults`, `AppJournalCalendarCell`, `AppJournalHeatLegend`. Monday-first padding, square cells capped at 64/22, empty/future styling, heat palette, external today outline, month finished dot, complete legend. Only days with reading are interactive. Noncompact in-cell minute labels are omitted. |
| `cellDescription`, `CalendarCell`, `monthCells`, `monthStartInYear` | `journalCellDescription`, `JournalCalendarCell`, `journalMonthCells`, explicit-zone calendar month addition. Full date/minutes/finished accessibility text. |
| `journalYearMonthColumns`, `formatJournalCellMinutes` | Existing `JournalStatsCalendars.swift`, unchanged, including 3/4 columns and tablet minute formatting even though only the phone branch is drawn. |
| `JournalWhatYouRead.kt`: `JournalWhatYouReadPanel`, remembered reading, `showAll`, `showOpened`, `animateContentSize` | `JournalWhatYouReadPanel`; `JournalScreenState.reading/shownReading`, `JournalScreenSavedState` flags, `toggleAll/toggleOpened`, kit animation respecting Reduce Motion. Expansion resets when the period-start key changes, as the Kotlin saveable inputs do. |
| `ReadItemRow`, `ReadItemPlaceholders` | `ReadItemRow` using `AppBookRow`, progress/time/day metadata, finished badge and Rate; kit `AppJournalReadPlaceholders`, with four actual skeleton rows/shared pulse. Compact metadata omits the second descriptive line when finished. |
| `OpenedLine`, `OpenedItemRow`, `amount`, `details` | The panel's emphasized disclosure prefix and first-four-name summary; `AppJournalOpenedRow` with 28×42 cover and no standard-row minimum; `JournalReadItem.amount/details` with time-before-page fallback. Eight-row Kotlin preview is deliberately **six** on iPhone, per the brief/system. |
| `JournalSheet.kt`: `JournalSheetPage`, `JournalSheet`, `AppScreenHost` page state, per-page `LazyListState` | `JournalSheetPage`, `JournalSheet`, kit `AppSheetNavigation`. Day/name/all-names/finished/item pages, native push/pop transition and interactive edge Back, `AppPanelHeader`, per-page scroll-to-top; presented through `.halfToFull`. |
| Missing-item `LaunchedEffect` | `JournalScreenState.dismissMissingItem`, called on snapshot update and sheet appearance. Pop missing item pages, close if none remain. |
| `pageTitle`, `dayPage`, `namePage`, `finishedPage`, `allNamesPage` | `JournalPageTitle`, public `JournalDaySheetContent`, `JournalSheetPageContent.bookList` and its enum branches. Complete titles/counts, day summary, finished-first day entries, finished and waiting-only lists, group/name count descriptions. Empty day content is constructible, although an empty calendar cell has no tap action. |
| `JournalSheetBookRow`, `JournalStars` | Same-named Swift views: kit book row, metadata, read-only full/half/outline stars, or Rate when eligible. |
| `JournalItemPage`, `ItemPageLabel`, `itemActivityLine`, `formatSessionDay` | `JournalItemPage.swift`: 96-point Grid cover, title/subtitle/activity, optional Open in library, grouped rating/review/sessions, latest 20 sessions plus earlier count, destructive removal callback. `AppSheetLabel` is the section label counterpart; `journalItemActivityLine` and existing date helpers provide strings. |
| Item `rememberJournalReviewState`, `latestSave`, `DisposableEffect`, focus save | `JournalItemPageState`, `JournalReviewOwner`, rating callback, field focus-loss and page disappearance. Rating saves immediately with trimmed review; note saves only when trimmed text differs from the entry. Updated summary resets the keyed review inputs. |
| `JournalGridLayouts.kt`: `JournalSplitRow`, `JournalEqualRow`, `JournalStack`, remembered policies | No tablet drawing. Phone summary rows use equal-width stacks and calendars use the kit's layout. No extra target/dependency was added for tablet UI. |
| `SplitRowPolicy` (widths, rowHeight, intrinsic widths/heights, bounded height), `StackPolicy` (heights, intrinsic dimensions, extra-height distribution) | Pure `JournalSplitRowPolicy` / `JournalStackPolicy` in `JournalGridLayouts.swift`. Rounding remainder goes to the last child; a short constraint does not shrink stack children. Inputs are pixel measurements, with SwiftUI responsible for phone view measurement. |
| `JournalFinishedShelves.kt`: `finishedItemsNeedingRating`, `periodName` | Existing helper unchanged; owner `periodName` uses the selected period and zone. |
| `JournalFinishedPanel`, `JournalNeedsRatingPanel` | Content slot dispatch constructs `JournalCoverShelfPanel` with the Kotlin titles/counts/order and waiting filter. Empty shelves disappear. |
| `JournalCoverShelfPanel`, `CoverShelfItem`, `rememberScrollState` | `JournalCoverShelfPanel` and its production `JournalCoverShelfRow`, native horizontal `ScrollView`, up to twelve 92-point covers, rating badge, title/subtitle, conditional heading action and terminal “N more” tile. |
| `JournalFinishedLists.kt`: `JournalFinishedList`, `figuresLine`, `figures`, `datesLine`, `days`, `shortReadingTime`, `monthName` | Existing `JournalFinishedLists.swift` logic unchanged. |
| `JournalListCover`, `FinishedListCoverSlots`, `JournalFinishedListsPanel`, `JournalListFinishedDialog` | `JournalFinishedLists+Views.swift`: cover callback type, fourteen slots, 56-point list mosaic, 52-point dialog leading mosaic, four figure panels, book strip, verbatim date/month text and action callbacks. No list mutation or route implementation. |
| `JournalRatingEditor.kt`: `JournalRatingLayout`, sizing/value/label/accessibility/gesture functions | Existing `JournalRatingEditor.swift` unchanged: `finishedStarSlotSizeFor`, `finishedStarSpreadGap`, `ratingStarSlotSizeFor`, `ratingStarRowWidth`, `journalFinishedRatingHint`, `journalRatingLabel`, `journalRatingFeedbackLabel`, `journalRatingValueLabel`, `journalRatingContentDescription`, `journalRatingAccessibilityActions`, `ratingSelectionForRelease`, `ratingFromStarRowOffset`, `isPastTouchSlopFrom`. |
| `JournalRatingEditor`, `JournalFinishedRatingEditor`, `JournalRatingControls` | `JournalRatingEditor` (finished name is a typealias), with Centered/Spread/Stacked branches, responsive slots, normal feedback and Finished hint. |
| `RatingStarStyle`, `JournalRatingStars`, `JournalRatingStar` | `RatingStarStyle`, `JournalRatingStars` loop: outline remains behind full/half fill; selected/preview opacity, 1.08 preview scale and accent background, accessibility action names/default clear, selection and clear haptics. |
| `previewRating`, `lastFeedbackRating`, pointer gesture locals `currentRating`, `movedPastTouchSlop`, `shouldCommit`, per-star `Animatable`/`LaunchedEffect`, preview animations | `JournalRatingEditorState`: preview, feedback generations, accumulated touch-slop crossing, release/cancel methods, appeared-star count; `@GestureState` handles native cancellation. Crossing slop stays true when the finger returns to its start. Sleep is injectable: 220 ms then four 50 ms intervals. Kit spring from 0.6; Reduce Motion reveals all five immediately. No owner starts detached work. |
| `JournalReviewState.kt`: `JournalReviewState`, `shouldSaveJournalReview`, `rememberJournalReviewState` and saver | Existing state/predicate unchanged; `JournalReviewOwner`, `JournalReviewSavedState: Codable`, `saved`/restoring initializer. Key changes are item ID, initial rating and initial review text; Kotlin UTF-16 helpers are used. |
| `JournalCoverArt.kt`: `JournalCoverArt`, `toReadableItem`, `remoteItemIdSegment` | `JournalCoverArt+Views.swift` uses `VisibleResolvedLibraryCover`; existing conversion helpers unchanged. Defaults to ShelfRow; item heading/Finished cover request Grid. Existing FeatureLibrary loader/cache/palette environments remain the owners. |
| `JournalCurrentTime.kt`: `rememberJournalNowEpochMillis`, `millisUntilNextLocalDay` | `JournalCurrentTimeState` in `JournalCurrentTime+Views.swift`, initial injected clock read plus caller-run `run`; existing midnight-delay helper unchanged. Sleeps to next local day with minimum refresh delay, checks cancellation, updates observable `now`. |
| `JournalFinishedScreen.kt`: `JournalFinishedNext`, `JournalFinishedScreen`, `JournalFinishedLayout`, `journalFinishedCardLayout` | `JournalFinishedNext: Hashable/Sendable`, public `JournalFinishedScreen`, layout enum and unchanged 688 threshold rule. Phone Sheet form only. The 640-point Beside and 440-point Card drawings are omitted. |
| `JournalFinishedContent`, `JournalFinishedCover`, `JournalFinishedHeading`, `JournalFinishedDefaults` | Screen body/cover builder and named defaults: centered 96-point cover, Finished/title/author, cover tint, 60 ms cover entrance and kit spring/rise. Default provider/visibility callbacks and Grid/ShelfRow variants are forwarded through the sheet convenience. |
| `JournalFinishedNote`, saveable `open`, `focusOnOpen`, `FocusRequester`, focus effect | `JournalFinishedState.noteOpen/focusNote/openNote/noteFocusChanged`, saveable `JournalFinishedSavedState`, tinted Edit pill, kit field's one-shot focus request, “Private note” / “Only you can see this”. |
| `JournalFinishedNextStrip`, `JournalFinishedActions` | `nextStrip` and `actions`; 48-point next cover, title/label, equal-width Back/Read next buttons or one accent Back button. Back wording comes from `fromList`. |
| Phone `afterHide`; tablet `shown`, scope, `leaving`; cover `rise` | Phone outcome queue is `requestClose`, `closeOutcome`, `presented`, guarded `didDismiss`; cover visibility is observable owner state. Tablet enter/leave animation owners are not instantiated. Native kit dismissal owns phone hide animation; final save and outcome occur after dismissal. |

### Checkpoint closure

1. Summary: balanced rows, full-width final row, hairlines, smaller units and split bar implemented.
2. Charts/Taste/Most read: highlights, labels, descriptions, stubs, ratings heading/low-count behavior, group suppression and comparison rows implemented.
3. Calendar: heat palette, height caps, today/future styles, descriptions and full legend implemented; empty cells remain noninteractive.
4. Reading: actual skeletons, progress, amount fallback, days, finished metadata, small short visits and **six then Show all** implemented.
5. Shelves/lists: badge, subtitle, terminal tile, mosaic widths, four figures and fourteen cover slots implemented.
6. Sheet: missing-item pop/close, native page transitions/internal Back, page headings/item activity and removal toast implemented; unused `onOpenItem` constructor argument removed. Journal row taps open the journal item page.
7. Rating: layered stars/style, preview drawing, haptics, cancellation and accumulated drag-slop handling implemented.
8. Finished: typography, note tint/focus, next strip, equal buttons, cover callbacks/header tint and host-aligned save policy implemented. `onDisappear` alone remains deliberately insufficient for a final close.
9. Tablet omission note retained; pure sizing/card/column rules preserved. No tablet screens added.
10. Full requested declaration/state audit, tests and actual-production-view render inspection completed; device/full-suite limits are listed below.

### Host seams: line 46

- Construct and retain `JournalScreenState(snapshot:sourceOrder:saved:time:)`; forward repository snapshots with `update`, set `sourceOrder` when it changes, persist `saved` as `JournalScreenSavedState`. The screen runs `time.run()` in its `.task`; `JournalCurrentTimeState` accepts a zone, clock and sleep for tests.
- Mount `JournalScreen(state:contentTopInset:onScrolledChanged:finishedLists:listCover:onSaveJournalEntry:onDeleteItemJournal:onOpenInLibrary:)` in the Journal tab. Host owns the tab bar, status/safe-area inset, navigation and repository callbacks. The screen does not open a reader by itself.
- `onSaveJournalEntry(JournalItemRef, Int?, String)` writes the rating/review; `onDeleteItemJournal(String)` removes local journal data; optional `onOpenInLibrary(ReadableItem)` routes to the library. Provide the kit toast host (`appToastState`) for removal feedback.
- Covers: provide existing `libraryCoverImageLoader` and palette/generation environments, plus `journalCoverImageUrlProvider` and `journalOnCoverVisible` when resolving remote covers. The callbacks use `LibraryCoverURLProvider` / `LibraryCoverVisibleAction`. No image download/cache owner is duplicated here.
- `JournalDaySheetContent(day:overview:timeZone:onOpenItem:)` is separately mountable; normal presentation stays inside `JournalScreen` through the kit's half-to-full sheet.
- For a reader finish, construct one `JournalFinishedState(initialRating:initialReviewText:next:fromList:saved:onSave:onClose:)` per finished item; restore/save `JournalFinishedSavedState`, forward changed entry inputs with `updateEntry`. `JournalFinishedNext` carries `item`, `title`, `label`.
- Present using `journalFinishedSheet(state:item:title:subtitle:colors:coverImageUrlProvider:onCoverVisible:)`, or embed `JournalFinishedScreen` in the host's own kit surface. Both take the existing `AppCoverColors`; the direct screen also accepts injected entrance sleep.
- Rating commits call `onSave` immediately. Final note persistence uses existing `shouldSaveJournalReview` with the initial baseline, preserving the raw note as `ReaderFinishedHost` does. An untouched empty screen does not create an empty review; clearing an existing review does save.
- Call `requestClose(.dismiss/.backToLibrary/.backToList/.readNext)` or `back()` to request dismissal. `didDismiss()` is the final-close seam: save if needed, then invoke the outcome once. The convenience sheet calls it in native `onDismiss`. A direct host **must call it for every final removal**, including interactive dismiss and host/reader teardown. Temporary `onDisappear` is not a close. Reader lifecycle, list continuation and actual route transitions are line 46 work.
- `JournalRatingEditorState`, `JournalRatingEditor` / `JournalFinishedRatingEditor`, `JournalRatingStars`, `JournalStars`, `JournalReviewOwner` and saved review values can be used by those hosts. SwiftUI gestures/accessibility invoke the same owner methods tested on the Mac.

### Host seams: line 59

`JournalFinishedList` remains the existing value. `JournalListCover` draws one `ReadableItem`; `JournalFinishedListsPanel(lists:periodName:now:cover:)` draws the journal list rows. `JournalListFinishedDialog(list:cover:now:onDeleteList:onDone:)` supplies dialog content/actions; the list host presents it through the kit, routes outside dismissal to `onDone`, and performs deletion only through `onDeleteList`. `FinishedListCoverSlots` is 14. No list storage, list routes or list-reader coordination was added.

## 3. Tests

Current Android source contains **88 unit tests**: FinishedLists 2, Finishes 13, Layout 4, OverviewModel 10, RatingEditor 10, ReadingModel 10, SourceOrder 3, StateComputer 36. Every name has its existing Swift counterpart; these files and assertions were retained unchanged. Slice 20's 85 cases plus the three source-order cases account for those 88. Existing Swift-only database/compatibility tests also remain unchanged. No Kotlin unit test was dropped or disabled by this slice.

All **five** `JournalRatingEditorComposeTest.kt` cases are active Mac tests with the original names:

| Test | Adaptation and retained assertions |
|---|---|
| `selectingFourAndHalfStarsCommitsReliably` | Original relative tap position drives preview/release; retains selection 9, history `[9]`, “Rated 4.5” feedback and semantics description. |
| `draggingAcrossStarGuttersPreviewsAndCommitsFinalRating` | Same move coordinates drive preview; retains “Selecting 4.5”, no save before release, final 9/history/feedback. |
| `tappingSelectedRatingAgainClearsRatingWithoutSeparateButton` | Same no-slop tap; retains nil rating, `[nil]` history and “No rating”. |
| `accessibilityActionsExposeHalfStarChoicesAndClear` | Reads/invokes the exact action values used by SwiftUI instead of Compose custom-action nodes; retains all ten half-star labels, selection and Clear. |
| `accessibilityClickClearsSelectedRatingWhenHintIsExposed` | Invokes the owner wired to the default SwiftUI accessibility action; retains clear hint, nil selection and history. |

Each test documents its adaptation. **Disabled: 0.** Native event delivery, VoiceOver presentation and haptic feel still require a phone; the five behavioral cases can all run through their owners on the Mac.

Added tests in `JournalScreenOwnersAddedTest` (**17**): period switching and Codable restore; review reset/restore; each Finished close saves once; all button cases and Reduce Motion; manual midnight clock; Monday calendar padding; real eight-read data displaying six then all and one-minute visits; populated/empty day contents; empty groups/last-reading navigation/missing item pop; amount fallback/compact metadata; Finished untouched/clear/save policy; note focus/saved state/save-before-outcome order; cancelled preview/haptic deduplication/stagger timings/cover delay; item note/rating reset/save; chart labels/highlights/calendar accessibility; pure layout rounding/constrained stack/card threshold; dragging away and back retains accumulated slop and commits rather than clearing.

Added render tests (**5 test functions**, one with two Finished arguments) export **10 PNGs** under `YabaiKit/.build/slice58-renders/`:

- `journal.png`: actual `JournalStatsContent`, 393 points wide, top viewport through the chart panels.
- `day.png`: actual `AppPanelHeader` and `JournalDaySheetContent`, with nine session entries and one finish.
- `finished-next.png`, `finished-alone.png`: actual kit header and `JournalFinishedScreen` with/without next item.
- `year.png`, `empty.png`: actual calendar panel and empty Journal content.
- `reading-expanded.png`: actual What you read panel with all eight reads and the opened panel expanded.
- `shelf-start.png`, `shelf-end.png`: exact production shelf row outside the native horizontal scroll container, including rating/subtitle and the terminal tile.
- `loading.png`: actual four-row skeleton.

**Every PNG was opened and visually inspected.** ImageRenderer does not draw native scroll-container contents, so tests mount the actual production content views outside those containers, not hand-built substitutes. Finished effects use injected immediate sleep and the renderer is allowed to settle before capture; this caught initially invisible entrance stars. Tests assert width, minimum height and nonblank pixels (the monochrome skeleton has its own lower color-count threshold). These are smoke renders, not pixel-golden comparisons or proof of native modal/keyboard behavior. No reference screenshot was invented. No Kotlin fixture generation was performed; existing logic and fixture/test inputs remain unchanged, and new owner/gesture cases directly use the original Kotlin rules and deterministic local inputs.

Final focused results are recorded in section 5. The first session's 121-test checkpoint and stalled full run are superseded by these focused checks; the full run was not repeated.

## 4. Deviations, native APIs, questions and limits

Intentional phone adaptations: six reading rows (Kotlin uses eight); single-column panels; two summary cells per row; three months across; half-to-full day sheet; native kit modal, controls, navigation, typography and book rows; the phone Finished sheet only. Material pointer events become SwiftUI `DragGesture` and named accessibility actions. Android haptic kinds become native selection/medium-impact feedback. A named 10-point touch-slop constant is used on the Swift side; accumulated crossing behavior matches Kotlin. No other known intentional logic deviation was introduced.

Tablet branches left out: Medium/Expanded summary arrangements and header layout; 12-column panel splits/side-by-side Most read; chart stretch to a neighbor; month-cell minute text; four-month Year drawing; Finished 640 Beside and 440 Card drawings and their card/scrim enter/leave state. The original pure column/layout/formatting/card-threshold rules remain available. Kotlin's stack overflow under a too-short constraint is preserved and tested, not “fixed”.

Strings follow the requested Kotlin sources. Review note policies deliberately differ by surface, as the Kotlin does: the journal item page trims on save and tests text change; reader Finished preserves raw text and uses `shouldSaveJournalReview`. The original slice-20 date/DST behavior is untouched. Literal item identity and keyed review comparisons use the existing Kotlin UTF-16 helper.

**iOS-only APIs relied on:** the new `AppSheetNavigation` hides `.navigationBar` using `toolbarVisibility` under `#if os(iOS)`. Its `NavigationStack` owns interactive Back; it deliberately does not install the modal-only `appInternalBackAction` as a second edge recognizer, which could double-pop a three-page stack. The existing kit field's conditional `keyboardType`, native sheet detents/dismissal, and FeatureLibrary's platform image loader remain in their original owners. No UIKit import or iOS-only API was added to FeatureJournal itself. Observation, `NavigationStack`, gestures, `sensoryFeedback`, focus and ImageRenderer compile in the Mac targets.

Not checked without a phone/simulator: native detents and drag dismissal, actual header/background tint over the reader, push/pop and internal edge gesture interaction, native half-star hit delivery/cancellation and haptics, VoiceOver action ordering/default action, Dynamic Type and keyboard/focus behavior, safe-area/tab-bar placement, remote-cover loading, reader teardown and list continuation. The next reviewer must build for the iOS simulator; this session did not. No claim of delivery through an app route or reader host is made.

Questions: no remaining implementation question blocks this slice. Host ownership above is deliberate scope, and the design documentation additions below are for the reviewer/design-system session.

## 5. Commands and final output

Only the three allowed test targets were run in this continuation, always with offline resolution disabled. Narrow render-test filters were also used while diagnosing image mounting. The full-suite command was **not run**: the first session stalled in DataLocal, and the user explicitly assigned the outside-sandbox full run to Claude.

Final results (filled from the completed logs):

```text
scripts/kit-test.sh --disable-automatic-resolution --filter FeatureJournalTests
✔ Test run with 134 tests in 14 suites passed after 1.049 seconds.

scripts/kit-test.sh --disable-automatic-resolution --filter YabaiUITests
✔ Test run with 127 tests in 21 suites passed after 0.781 seconds.

scripts/kit-test.sh --disable-automatic-resolution --filter FeatureLibraryTests
✔ Test run with 367 tests in 68 suites passed after 2.524 seconds.

git diff --check
(no output; exit 0)
```

Logs: `/tmp/slice58-journal-final.log`, `/tmp/slice58-ui-final.log`, `/tmp/slice58-library-final.log`. No changed-target warnings in the final runs. The existing ZIPFoundation manifest reports its watchOS `.v4` deprecation; no package fetch was allowed. During development, compilation caught an invalid fixture setter and the new monochrome skeleton failed an overstrict nonblank-color threshold; both were corrected before the final passes. The earlier DataLocal stall and denied termination belong to the first-session checkpoint, not a passing full-suite result.

Read/inspection commands included `git status --short`, `git diff HEAD`, scoped `sed`/`grep`/Python reads and declaration/test-name inventory, and `view_image` for each PNG. `rg` is unavailable in this environment. No simulator build, Android build, commit or publication command was run.

## 6. Proposed IOS_PORT_PLAN and design-system updates

The reviewer should record line 58 as **implemented, focused Mac validation complete; awaiting outside-sandbox full suite and iPhone acceptance**. It now supplies Journal/day/item/rating/Finished views, observable owners, saveable values, injectable time/entrance work and the line-46/59 callbacks above. Record the added FeatureLibrary/YabaiUI dependency edges, five instrumented-case adaptations, 17 owner tests and five render tests. Keep app hosts/routes and list actions assigned to lines 46/59. Do not mark the phone acceptance checklist or full suite passed on this report alone.

The design system should document the smallest kit counterparts introduced here:

- Journal bar chart (72 high, 2/3-point empty/minimum stubs, highlighted windows/busiest bar, sparse labels), calendar heat scale/capped cells/today ring/legend, and the exact Journal typography/figure-unit/split-bar styles.
- Finished badge, compact short-visit row and shared four-row skeleton; preserve the already-decided **six then Show all** rule.
- Cover-tinted sheet background and all header chrome; field focus request and explicit content/label-background tint for the private note.
- Native internal sheet page navigation with kit header and native edge Back and per-page scroll-to-top; public full-width button setting for equal Finished actions; compact comparison-bar fill opacity.
- Finished's final-close contract: native dismissal completes before the final save/outcome; transient disappearance does not close it. Native entry/haptic feel is accepted on the phone.

`../IOS_PORT_PLAN.md`, `../docs/` and the parity checklist were not edited.
