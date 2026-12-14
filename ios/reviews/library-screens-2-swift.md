# Slice 55 — library screens, part 2

2026-12-11. Coder report covering all three sessions. The existing on-disk slice was continued after two interrupted sessions and the fast-forward to lane A's slice 61. The implementation belongs to `FeatureLibrary`; reusable controls belong to `YabaiUI`. Targeted validation passes; the required default full run stalled in the unchanged DataLocal target. Serial diagnostic validation and the remaining acceptance gate are recorded in section 5.

## 1. Files created or changed

Paths below are relative to `ios/`.

**New FeatureLibrary source files (23)** under `YabaiKit/Sources/FeatureLibrary/`:

- `LibraryBrowseControls.swift`, `LibraryBrowseControls+Views.swift`, `LibrarySortControls.swift`, `LibraryBrowseTopBar.swift`.
- `LibraryFilterSheet.swift`, `LibraryFilterSheet+Views.swift`, `LibraryFilterSheetHost.swift`, `LibraryFilterDock.swift`, `LibraryFilterRow.swift`.
- `LibraryFilterOverviewPresentation.swift`, `LibraryFilterOverviewSections+Views.swift`, `LibraryFilterFacetPage+Views.swift`, `LibraryFilterSections.swift`, `LibraryFilterSections+Views.swift`.
- `LibraryPagesFilterSection.swift`, `LibraryPagesFilterSection+Views.swift`.
- `LibrarySearchPanelState.swift`, `LibrarySearchPanel+Views.swift`, `LibrarySearchResults+Views.swift`.
- `tags/LibraryTagSortSheet.swift`, `tags/LibraryTagSortSheet+Views.swift`, `tags/LibraryTagsSettingsContent.swift`, `tags/LibraryTagsSettingsContent+Views.swift`.

**Existing FeatureLibrary file changed:** `LibraryScreen.swift`, only the slot wiring detailed below. `LibraryScreenState.swift` is unchanged; its additive extension is in the new `LibraryFilterRow.swift`.

**New YabaiUI files (5)** under `YabaiKit/Sources/YabaiUI/`: `AppFacetValueRow.swift`, `AppFlowRow.swift`, `AppMarkedText.swift`, `AppRemovableChip.swift`, `AppValueAction.swift`.

**Existing YabaiUI files changed (8):** `AppCheckRow.swift`, `AppChip.swift`, `AppRangeSlider.swift`, `AppSearchPanel.swift`, `AppSheet.swift`, `AppSideSheet.swift`, `AppTextField.swift`, `AppTimeline.swift`. Their changes are listed in section 4.

**New test files (4)** under `YabaiKit/Tests/FeatureLibraryTests/`: `LibraryBrowseOptionsSelectorTest.swift`, `LibraryScreens2AddedTests.swift`, `LibraryScreens2SearchTagsAddedTests.swift` (includes the store suite), `LibraryScreens2RenderAddedTests.swift`.

**Existing test changed:** `YabaiKit/Tests/YabaiUITests/PartTwoFixRoundOneTest.swift`: the full run exposed a fixed-400-ms wait in `anchoredCardStartsItsOwnEntrance`. Session 3 replaced it with a bounded two-second wait for the observed endpoint, sampling every 16 ms. All original initial/intermediate/final-frame and animation-wiring assertions remain; no production animation changed.

**Report:** `reviews/library-screens-2-swift.md`. Smoke-render artifacts live under ignored `YabaiKit/.build/slice55-renders/`; test logs are copied to ignored `YabaiKit/.build/slice55-validation/`.

No Android, design-system, plan, parity-checklist, signing, generated-token/icon, package-manifest, dependency or resource change. No commit, push or branch operation. No `CoreModel` or lane A series-grouping/source-index change. The removed `libraryRailOrder` implementation/test was not restored: Settings uses slice 61's `SourceType.allCases.inRailOrder(sourceOrder)`.

### Work finished in each session

Attribution uses the user's handoff and the state found on disk, not a fictional per-session commit history.

| Item | State at the start of session 3 | Completion |
|---|---|---|
| Main slice: views, owners, initial tests, kit additions, slice 54 slots | Present from session 1; handoff reports its targeted suites passed | Retained. Session 3 audited the five selector cases and added tests, then ran fresh validation against the fast-forwarded HEAD. It also corrected the existing animation test's load-sensitive wait after the full run exposed it. |
| Search debounce | Session 2 established that current Kotlin has **no debounce**; immediate forwarding and `added_search_debounce_policy_is_immediate_and_focus_belongs_to_task` were already present | Session 3 checked `LibrarySearchPanel.kt` and the controller/host. The existing regression verifies synchronous J → Ja → Japan callbacks, no delayed timer, focus lifecycle and scroll-reset changes. No debounce was added. The original brief was wrong. |
| Exact pages after Back | Session 2 had removed the inline range from `LibraryFilterLengthSection`; the owner still exposed a sticky `showsExactPages` flag after Back | Session 3 tied visible Exact pages to the page stack and reset the saved flag on Back/new open. Added owner and raster regressions covering custom ranges, count refresh, re-entry and unchanged overview after Back. |
| From/To draft reset | Session 2's independent-bound `syncText(previous:)` fix was complete on disk | Session 3 added regression coverage in both directions, include-unknown-only updates and a drag that changes only the upper bound. Production implementation retained. |
| Filters tag-sort long press | Session 2 had wired all value surfaces and nested tag-sheet presentation, but the new `AppValueAction` accessibility call did not compile | Session 3 fixed the default accessibility action closure. Added regressions for About/Set in/When, no filter toggle on hold, source and field identity, sorting callbacks, dismissal, and Kavita Location → Filter by it. Native gesture delivery remains a phone check. |

### Every change to slice 54

Only `LibraryScreen.swift` is modified:

1. `LibraryScreenSlots.init()` now supplies `headingActions = LibraryFilterRow`, `appliedFilters = LibraryAppliedFiltersRow`, `searchTagStrip = LibrarySearchTagStrip`, and `filterSheet = LibraryFilterSheetHost`. Hosts can still override each closure. `topContent` and `dockedPanel` remain unset.
2. The applied-filters slot is invoked only when `state.appliedFilterCount > 0`, so an empty slot does not create a spacing-only row under the heading.
3. Updated the slots' explanatory comment.

The existing heading/count, top bar, grid, scrolling, paging and selection code is unchanged. The new extension on `LibraryScreenState` supplies applied-value presentation, availability of issue/page sorts, `tapAppliedFilter`, `removeAppliedFilter`, and `filterShownCount`, delegating to the existing model functions and callbacks.

## 2. Kotlin declarations covered and destinations

`L` is `feature/library/src/main/java/com/example/unifiedreader/feature/library/`. Swift destinations are under `YabaiKit/Sources/FeatureLibrary/` unless stated otherwise. The table includes private drawing helpers and remembered state; existing pure logic from slices 15/16 is reused.

| Kotlin file and declaration(s) | Swift destination / mapping |
|---|---|
| `LibraryFilterSheet.kt`: `LibraryFilterListMode` | `LibraryFilterSheet.swift`: public callback-bearing value for list title, count-before, primary/cancel labels, enabled state and actions. |
| Same: `LibraryFilterSheet` | `LibraryFilterSheet+Views.swift`: public view, kit `.full` sheet, pinned primary footer, header actions and nested tag sheet. |
| Same: `LibraryFilterDockedPanel` | Intentionally undrawn on the iPhone. No dock view was added. |
| Same: `LibraryFilterContent`, remembered page/pageLetter/findQuery, overview list state, `LaunchedEffect(openRequest)` | `LibraryFilterSheetState`, `LibraryFilterSheetSavedState`, `LibraryFilterContent`, `LibraryFilterOverview`. Small Codable stack, letter destination, Find/facet queries and overview section; explicit open/push/back methods and request deduplication. Scroll/focus work is in view tasks. Exact pages is a page in this stack. |
| Same: `LibraryFilterOverview`, `LibraryFilterOverviewSection` | `LibraryFilterSheet+Views.swift` and `LibraryFilterOverviewSections+Views.swift`. Existing group/visibility/count models drive one column; Find replaces the sections; footer remains outside the scroller. |
| Same: `LibraryFilterFacetRow`, `clearing(panel)` | Series' no-cover fallback uses `AppSettingsRow`; `clearPage()` uses existing `visibleInPanels` to clear only the current panel. No second filter-clearing algorithm. |
| `LibraryFilterOverviewSections.kt`: `LibraryFilterSeriesCovers`, `libraryFilterSeriesCovers` | `LibraryFilterOverviewPresentation.swift`: source-neutral cover provider over ordered literal string keys, first series, year/title ordering and completed-book counts. `LibraryFilterSheetHost` omits it for an empty pool. Actual covers reuse slice 54. |
| Same: `LibraryFilterTilesSection`, `LibraryFilterChecksSection` | Same-named views in `LibraryFilterOverviewSections+Views.swift`; reuse `libraryFilterTiles` and `libraryFilterSectionOptions`, counts and Library's more tile. |
| Same: `LibraryFilterLettersSection`, `LibraryFilterStacksSection` | Same file; `AppLetterGrid`, letter-scroll target and `AppCoverStack`, eight-series limit, three covers, existing `libraryFilterSeriesLine`. |
| Same: `LibraryFilterPlacesChecksSection`, `LibraryFilterTimelineSection` | Same file; existing place/timeline models → check rows/share bars/cities and timeline entries. Optional sort long presses added as the design system requires. |
| Same: `LibraryFilterLengthSection`, remembered `exact`, `LibraryFilterShowAllButton` | Same file, plus shared show-all button in `LibraryFilterSections+Views.swift`. Four bucket tiles and Exact pages action. Phone navigation replaces Android's inline slider expansion. |
| `LibraryFilterRow.kt`: `LibraryFilterRow`, `LibraryFiltersChip`, `LibraryAppliedFilterChip` | `LibraryFilterRow.swift`: heading actions with badge count and sort, separate horizontal `LibraryAppliedFiltersRow`, kit `AppRemovableChip`. Applied values/order/removal use `appliedLibraryFilters`. |
| `LibraryFilterFacetPage.kt`: `LibraryFilterFacetPage`, remembered query, letter-scroll effect | `LibraryFilterFacetPage+Views.swift` with owner state. Search, selected/letter groups, own Set in/When forms, Back and the existing letter-index function. Exact pages uses `LibraryPagesFilterSection` in the same sheet. |
| Same: `FacetValueRow`, `libraryFacetPageLetterIndex` | Kit `AppFacetValueRow` (round check); already ported index function reused unchanged. |
| `LibraryFilterSections.kt`: `rememberLibraryFilterFacetsWithTags` | `LibraryFilterSections.swift`: `LibraryFilterFacetsState`, off-main computation, cancellation/revision gate; the slot host merges `withTagFacets` into the supplied facets. |
| Same: `LibraryFilterTopChipsSection`, `LibraryFilterFindResults`, `LibraryFilterFindRow`, `LibraryFilterShowAll` | `LibraryFilterSections+Views.swift`: wrapping chips, existing grouped Find model, kit `AppFacetValueRow` with UTF-16 marked text, common show-all action. |
| `LibraryPagesFilterSection.kt`: `LibraryPagesFilterSection`, `LibraryPageBoundField`, drag positions and field focus/draft state | `LibraryPagesFilterSection.swift` / `+Views.swift`: `LibraryPagesFilterState`, histogram/range/scale, From/To, unknown-length switch. Existing range parser/snap helpers; apply drag on release; commit field on focus loss/submit; reset each draft only when its own bound changes. |
| `LibraryFilterDock.kt`: `LibraryFilterDockState`, load/show/hide/set, `rememberLibraryFilterDockState` | `LibraryFilterDock.swift`: pure Codable reducer over loaded/show/hide events, Int32 wrapping request counter, changed-before-load race, optional persistence outcome. Context/preferences access and remembered loader intentionally omitted: nothing is docked or persisted on iPhone. |
| `LibraryBrowseControls.kt`: `LibraryBrowseOption`, `LibraryBrowseOptionSection`, `LibraryBrowseLockedOption` | `LibraryBrowseControls.swift`: Hashable/Sendable values with literal string equality/hash. |
| Same: `LibraryBrowseOptionsMenu`, saved `expanded`, cover size and option selection | `LibraryBrowseControlsState`, `LibraryBrowseControlsSavedState`, `LibraryBrowseControls+Views.swift`. Generic section/option IDs, disabled/locked choices, kit `.half` sheet; sort closes it, view changes keep it open. Cover size precedes Fade then Cover shape per phone decision. |
| `LibrarySortControls.kt`: `LibraryBrowseOptionsSelector`, `LibraryGridSizeSliderTag`, sort section ID | `LibrarySortControls.swift` initializes/updates the generic owner; view typealias in `LibraryBrowseControls+Views.swift`; existing label/options/selection rules and slider identifier retained. |
| `tags/LibraryTagSortSheet.kt`: `LibraryTagSortTarget`, `LibraryTagSortSheet`, produced books and sort closure | `tags/LibraryTagSortSheet.swift` / `+Views.swift`: public target/owner/view/content, kit `.content` sheet, cancellable book task, source-scoped immediate sort callbacks, up to five books and Filter by it. |
| Same: `browseRow`, `LibraryTagRows`, `libraryTagUnsorted`, `libraryTagSortGuess`, `libraryTagSheetSubtitle`, `libraryTagSheetExplanation`, `libraryTagBooks`, `libraryTagBookLine` | Same logic file; kind iteration supplies the three row choices. Guess stays explanatory until saved; Locations only select a region. Original book matching, other-tag limit and strings retained. |
| `tags/LibraryTagsSettingsContent.kt`: `LibraryTagsSettingsContent`, remembered target, produced page model | `tags/LibraryTagsSettingsContent.swift` / `+Views.swift`: public `LibraryTagsSettingsState` and content. Existing `LibraryTagsPageModel`/`LibraryTagChoiceStore`, optional store observation and serialized writes in view tasks, source selection through `inRailOrder`. |
| Same: `LibraryTagsGuessReview`, `LibraryTagsNewRows`, `LibraryTagsSorted` and saved tab/query | `guessReview`, `newRows`, `sorted` in the view; `LibraryTagsSettingsSavedState` and owner tab/query methods. Threshold, accept actions, source scope and model groups retained. |
| Same: `LibraryTagsRegionPanels`, `LibraryTagsSection`, `LibraryTagsLabel`, `LibraryTagsLabelledChips`, `LibraryTagsChips`, `tagCountLabel`, saved unfolded-by-count | View `sorted` place branch, `tagSection`, kit `AppGroupLabel`, `labelled`, `timeGroups`, `chips`; one Compact column. Owner `shownChips`/`unfold` retain count-keyed folding and limits 8/12/24. |
| `LibrarySearchPanel.kt`: `LibrarySearchPanelOutcome` | Existing slice 16 declaration in `LibrarySearchPanel.swift`, unchanged. |
| Same: `LibrarySearchPanel`, remembered outcome, produced suggestions, shown list, query scroll reset | `LibrarySearchPanelState.swift`, `LibrarySearchPanel+Views.swift`: public owner/content with `AppSearchPanel`, 50-book limit, immediate query callbacks, cancellable suggestions, explicit close and one-shot outcome application. Full-screen content with bottom field for the future host. |
| Same: `LibrarySearchPanelNote`, `LibrarySearchShowAll`, `LibrarySearchPanelMaxRows` | Owner `note`/`showAllLabel`, `LibrarySearchPanelResults` cases and constant. Hint/Filter by/Books/no-match/Show all ordering retained; Show all is last on the phone. |
| `app/.../LibrarySearchPanelHost.kt`: `LibrarySearchPanelController`, host outcomes | Controller in `LibrarySearchPanelState.swift` keeps isOpen/queryAtOpen. Desktop anchor is omitted. Existing `librarySearchPanelHostModel` and `librarySearchPanelHostResult` are reused; app route/host is not recreated. |
| `LibrarySearchResults.kt`: `LibrarySearchTagStrip`, `LibrarySearchResultRow`, snippet `browseRowLabel` / `marked` | `LibrarySearchResults+Views.swift`: prefix/count chips; existing snippet model, `AppBookRow`, slice 54 cover, first-row highlight, tag-kind label and kit `AppMarkedText`. |
| Same: `librarySearchReadState` | Existing `LibrarySearchResults.swift`, unchanged and called by the result row. |
| `LibraryBrowseTopBar.kt`: `LibraryBrowseTopBarContainer` | Intentionally not drawn: slice 54 supplies the system glass-button top bar with no search field. |
| Same: `LibraryBrowseTopBarSearchField`, `LibraryBrowseTopBarSearchFieldTag` | `LibraryBrowseTopBar.swift`: public thin `AppSearchField` wrapper, label `Library search query` and identifier `library-search-field`. The search panel's kit field row uses those same semantics. |

### Explicit host seams

- **Line 46 (app hosts/routes/tab bar):** host `LibraryScreen`/`LibraryScreenState`; optionally replace `LibraryScreenSlots`. Host `LibrarySearchPanel(state:)` with `LibrarySearchPanelState` and `LibrarySearchPanelController`, update source items/results/filter/progress inputs, and handle `onQueryChanged`, `onFiltersChanged`, `onOpenItem`, `onClosed`. The close outcome is applied after the kit dismissal. Supply `LibraryTagSortingContext` through `libraryTagSorting`, including `items`, `sortingBySource`, `onSort` and `coverImageUrlProvider`. No app route or tab was created. Host owns coherent library recomputes and persisted browse settings through existing `LibraryScreenCallbacks.onFilterStateChanged`, `onClearFilters`, `onSortModeChanged`, `onViewModeChanged`, `onGridCellSizeDpChanged`, `onFadeReadItemsChanged`, `onCoverAsPrintedChanged`. The view-mode callback remains a seam; Kotlin has no separate view-mode picker here.
- **Line 56 (book/series/See all):** reuse public `LibraryBrowseOptionsMenu` + `LibraryBrowseControlsState` for generic shelf sorting, `LibraryBrowseTopBarSearchField` where a field remains, and `LibrarySearchPanel` with a series context/no tag pool. A book-page tag uses existing `onFilterByTag`; `LibrarySearchTagStrip` exposes the same callback. Public `LibraryTagSortSheet`, `LibraryTagSortSheetState`, `LibraryTagSortTarget` can host a book tag's sort action. Existing `onItemSelected`/`LibraryItemActionContext.onOpenItemPage` are unchanged. No detail page or See all browser was added.
- **Line 59 (lists):** `LibraryScreenCallbacks.onSaveFiltersAsList` receives the current filters. `LibraryFilterSheet`/`LibraryFilterSheetState` expose `onSaveAsList`; `LibraryFilterListMode` exposes `onPrimary`, `onCancel`, title, labels, enabled state and count-before. The existing save action calls back then dismisses. List creation/rules storage/restoring the library's filter context stay with the host.
- **Settings host:** public `LibraryTagsSettingsContent(state:coverImageUrlProvider:)` + `LibraryTagsSettingsState` with `onSourceChanged`, optional `LibraryTagChoiceStore` or `onSort`, and its Codable saved state. Settings supplies the enclosing page, scrolling and Back/navigation title; this slice draws no Settings shell.

## 3. Tests and audit scope

Current Kotlin tree: **227 `@Test` cases in 40 unit-test files and 16 in seven instrumentation files**. Slices 15/16 and 54 own the already ported logic and earlier screen cases; these were not rewritten. This slice is assigned exactly five instrumentation cases from `LibraryBrowseOptionsSelectorTest.kt`.

| Original Kotlin test name | Port / adaptation |
|---|---|
| `browseMenuShowsAndUpdatesGridCellSize` | Owner opens the half sheet instead of Compose menu; Last read, size-control availability, Large → slider position 0 → callback 70 and Tiny retained, slider identifier checked. |
| `browseMenuShowsIssueCountSortWhenAvailable` | Half-sheet owner open; Number of issues option and selected ISSUE_COUNT callback retained. |
| `browseMenuShowsLockedSortLabel` | Half-sheet owner open; Order, Manual order and unchanged LAST_READ retained. |
| `browseMenuTogglesFadeReadItems` | Half-sheet owner open; Fade read books action and true callback retained. |
| `genericBrowseMenuSelectsOptionById` | Half-sheet owner open; Custom order/Title and exact `sort:title` callback retained. |

**Five named ports, five active, zero disabled, no weakened behavioral outcome.** Each test comments on its menu-to-sheet gesture adaptation. Owner tests prove state/labels/actions; they do not claim native UI automation. No assigned case required a device-only disabled placeholder.

**32 added tests**, all named `added_…`: 12 in `LibraryScreens2AddedTests`, 13 search/tags/facets cases plus one store case in `LibraryScreens2SearchTagsAddedTests`, and six render cases. Session 1/2 left 27 additions; session 3 adds five regressions and strengthens existing host-outcome assertions to independent expected queries/filters/items rather than computing the expectation with the same helper.

Coverage:

- Heading badge, sort and locked labels; applied-value order, section-open tap, removal and empty row.
- `filterPanelRequest`, section/stack navigation, Find's grouped matches, letter destination, Clear, list mode, Show/dismiss/Save, Exact pages.
- Page draft parsing/focus, independent-bound resets, unknown-length setting, drag preview versus release.
- Sort closes; size/fade/shape/view callbacks keep open; five stops 70/96/140/176/240 and unavailable/selected sort rules.
- Dock load/user-action race and repeated requests; Codable sheet/browse/tag state round trips.
- Immediate search edits and focus; hint/tags/books/no-matches/Show all ordering; 50-result cap; all four host outcomes and duplicate close; Results heading; unsupported tag filtering; submit; cancellation and default tag-strip slot.
- Tag guesses versus saved choices, regions, Location rules, five-book preview, Settings threshold/source order/accept/tab/find/fold/sheet changes; serialized store writes; contextual tag facets and cancellation.
- Filters sort actions for About/Set in/When, source/field identity, no toggle on sort, Location and Filter by it.
- ImageRenderer: actual overview content, facet content, Sort and view, search results/bottom field, applied chips/zero-height empty row, and Exact pages return with no inline range added. Native scroll/modal containers are not rasterized by ImageRenderer, so the renders use their actual child views. Visual inspection of overview, sort and search renders also showed ImageRenderer's unsupported-view markers in native text-field/switch areas; these smoke tests validate surrounding layout and repeatability, not native control appearance. Repeated rasters allow the decided one-per-channel gradient delta.

The session-3 slice audit was confined to the four interrupted follow-ups, the five selector tests and the added tests as requested. Full-run troubleshooting additionally read the unchanged DataLocal tests and its existing coder/review reports; no DataLocal file was changed. The declaration table records the whole slice; it is not a claim that session 3 restarted session 2's entire audit. No fresh Kotlin fixture export or Android run was performed; no Android fixture-writer change was authorized by this brief. Existing fixture/tests remain intact.

## 4. Deviations, kit additions and remaining checks

### Deliberate phone mappings and questions

- Filters is full height with one internal stack and pinned actions; Exact pages is pushed rather than expanded inline. A custom non-bucket range opens its range page initially; Back returns to tiles and does not reopen on a count-only refresh.
- Sort and view is half height, with live cover-size updates and view controls keeping it open. Applied chips have a separate horizontal row. Tag sort is content height; Settings tags is one column.
- Search is full-screen content with the bottom field. No debounce exists in the Kotlin panel, controller or host; the brief's debounce request is corrected here. Suggestions still run asynchronously and cancel with the view. Cancel/Open restore query-at-open; Show all keeps it; tag filtering clears it.
- The Kotlin Filters drawing files currently lack the design system's tag-sort long press. The Swift wiring deliberately follows the binding `LibraryTags` guideline on chips, places, timeline, facet and Find values. Guesses are never silently applied.
- Kotlin's controller anchor and top-bar search container are absent on the phone. The existing system glass buttons from slice 54 remain. Dock rules are ported purely; nothing is drawn or persisted for a dock.
- Counts, filter grouping, tag suggestions, range calculations and sorting use the existing models. No source-specific dependency, new target or detached work was introduced.

### Every YabaiUI addition/change

| File | Purpose |
|---|---|
| `AppFacetValueRow` (new) | Shared 52-point sheet value row: round or square check, count, marked Find text, optional exclusive sort action and accessibility state. |
| `AppFlowRow` (new) | Wraps chips with the system heading gap in both directions. |
| `AppMarkedText` (new) | Validated UTF-16 ranges for bold Find matches or search-highlight spans, using existing typography/colors. |
| `AppRemovableChip` (new) | Selected pill with independent open/remove actions, original 200-point label cap and Remove label. |
| `AppValueAction` (new) | Internal exclusive long-press/tap primitive for value rows, including default and named Sort tag accessibility actions. |
| `AppCheckRow`, `AppTimeline` | Optional long-press callback through `AppValueAction`; tap behavior retained when absent. |
| `AppChip` | Optional quiet prefix for search's section label and accent count badge for Filters; existing independent normal count/long press retained. |
| `AppRangeSlider` | `AppHistogram.highlighted` accepts nil, rendering all bars unhighlighted when the model gives an empty range without constructing an invalid ClosedRange. |
| `AppSearchPanel` / field row | Owner-driven autofocus, query accessibility label/identifier, scroll reset, optional cancel callback; default query-restoring close remains for existing callers. Field stays pinned at the bottom. |
| `AppSheet`, `AppSideSheet` | Defaulted `scrollsContent` option. Filters owns its own scrolling/letter navigation while kit header/footer remain pinned; existing callers retain automatic scrolling. |
| `AppTextField` | Defaulted numeric keyboard and focus-change callback, submit clears numeric focus; lets the pages owner commit on blur/Done. |

**iOS-only API newly relied on:** `AppTextField` uses `.keyboardType(numeric ? .numberPad : .default)` behind `#if os(iOS)`. No other new iOS-only API was introduced. Observation, view tasks, ScrollViewReader/scroll position, exclusive gestures, accessibility actions and ImageRenderer compile on the Mac; the pre-existing kit owns system sheet/keyboard presentation.

### What the design system should now say

Do not change `../docs` in this slice. Suggested clarifications:

1. Document `AppCheckRow` and `AppTimeline` optional sort long press and accessible Sort tag action, as already required by `LibraryTags`; tapping still changes the selection, holding only opens sorting.
2. Document the shared facet/Find value row, removable selected chip, wrapping chip layout and UTF-16 marked-text primitive, retaining existing row/type/color tokens.
3. Document Filters' badge versus an ordinary chip count, and search chips' quieter section prefix.
4. Clarify that on iPhone Exact pages is an internal page, including automatic entry for a custom range, and Back never leaves a second slider in the overview.
5. Document caller-owned sheet scrolling for nested facet navigation while keeping kit header/footer pinned; numeric-field focus/commit hooks and empty histogram highlights.
6. State explicitly that current library search edits propagate immediately; suggestion computation is asynchronous, not debounced.

### What was not checked without a phone

No simulator build or device run was attempted. Claude/reviewer must check iOS compilation and actual sheet detents, nested tag-sheet presentation/dismissal, half-sheet interaction with the visible grid, keyboard safe areas and number-pad dismissal, focus on first search presentation, native Back/tab-icon cancellation through the host, scroll-to-letter/section behavior, tap-versus-hold arbitration inside scrollers, VoiceOver actions, Dynamic Type and long labels, and covers supplied by the app's real loader. Mac owner tests and child-view raster smoke tests do not establish these behaviors.

## 5. Commands and final output

**All three targeted suites pass, with no compiler warnings in FeatureLibrary, YabaiUI or their test targets. The required default full-run gate is not passed in this sandbox.** It recorded the old animation test's endpoint failure, then stalled in unchanged DataLocal; the animation wait was fixed and verified in a fresh default YabaiUI run. DataLocal also stalled when run alone in default parallel mode. Its existing reports (`data-local.md`, validation section; `data-local-swift.md`, fix-round validation) record the same behavior. No DataLocal source/test was changed to suppress it.

The full **serial diagnostic** completed: **2,316 registered tests across 389 suites / 24 target runs; 25 existing skips, 2,290 passing, one failure**. The sole failure is the unchanged `CoreCommonTests/LibraryPreferencesAdditionsTest.startupBatch`, at line 66: the startup commit returns false from `UserDefaults.synchronize()`. This is the sandbox limitation explicitly documented in AGENTS.md; values/types/order assertions do not fail. It was not disabled or weakened. DataLocal passes serially: 54 registered tests in seven suites, 2.965 seconds. All slice 55 tests pass in this full serial run too.

| Required target | Registered | Executed / passed | Existing skips | Exit |
|---|---:|---:|---:|---:|
| FeatureLibraryTests | 338 | 336 | 2 | 0 |
| YabaiUITests, after animation-wait correction | 126 | 126 | 0 | 0 |
| FeatureLibraryShelvesTests | 53 | 50 | 3 | 0 |

No new skip was added. Existing library skips are `grid_library_loading_state_uses_grid_skeleton_device` and `readyEmptyTopContentContractDoesNotLeaveDelayedGridShift_device` (iPhone UI automation). Existing shelves skips are `readingCardDetailsOpensTheBookPage`, `loading_transition_does_not_show_stale_shelves_for_new_browse_context`, and `reading_card_shows_issue_title_and_page` (the Kotlin text contradictions documented by slice 54). The five slice 55 instrumentation ports and all 32 additions execute.

Final output lines (full logs in `YabaiKit/.build/slice55-validation/`):

```text
scripts/kit-test.sh --disable-automatic-resolution --filter FeatureLibraryTests
✔ Test readyEmptyTopContentContractDoesNotLeaveDelayedGridShift() passed after 4.301 seconds.
✔ Suite LibraryScreenTopContentTest passed after 4.304 seconds.
✔ Test run with 338 tests in 60 suites passed after 4.304 seconds.
Exit 0

scripts/kit-test.sh --disable-automatic-resolution --filter YabaiUITests
✔ Test nativeNavigationFrame() passed after 0.126 seconds.
✔ Suite ComponentRenderTest passed after 5.195 seconds.
✔ Test run with 126 tests in 20 suites passed after 5.196 seconds.
Exit 0

scripts/kit-test.sh --disable-automatic-resolution --filter FeatureLibraryShelvesTests
✔ Test loading_state_with_content_shows_placeholder_instead_of_ready_shelves() passed after 0.851 seconds.
✔ Suite LibraryShelvesTopSlotTest passed after 0.858 seconds.
✔ Test run with 53 tests in 11 suites passed after 0.859 seconds.
Exit 0

scripts/kit-test.sh --disable-automatic-resolution
[earlier: anchoredCardStartsItsOwnEntrance endpoint assertion failed]
◇ Suite AddedLocalDocumentConcurrencyTests started.
◇ Suite ImportedComicArchiveRepositoryTest started.
[progress stopped in DataLocal; interrupted, tool exit 130]

NSUnbufferedIO=YES scripts/kit-test.sh --disable-automatic-resolution --filter YabaiUITests
✔ Test nativeNavigationFrame() passed after 0.006 seconds.
✔ Suite ComponentRenderTest passed after 0.782 seconds.
✔ Test run with 126 tests in 20 suites passed after 0.782 seconds.
Exit 0 — after the animation-wait correction

NSUnbufferedIO=YES scripts/kit-test.sh --disable-automatic-resolution --no-parallel
✔ Suite SourceContractsAddedTest passed after 0.017 seconds.
✔ Test run with 44 tests in 3 suites passed after 0.025 seconds.
Note: Some test targets reported failures:
  - CoreCommonTests (Swift Testing)
Exit 1 — only the documented startup-commit sandbox failure

git diff --check
(no output; exit 0)
```

Other diagnostic runs:

- Initial FeatureLibrary build: exit 1, missing `named` argument in the interrupted `AppValueAction.accessibilityAction(onClick)` call; corrected to the default action closure before the passing runs.
- `scripts/kit-test.sh --disable-automatic-resolution --filter DataLocalTests`: progress stopped; interrupted with tool exit 130. The behavior agrees with the existing slice 27 reports.
- A first isolated codec filter used slash separators and matched no tests; exit 0 with `No matching test cases were run`, not counted as verification.
- Corrected diagnostic: `NSUnbufferedIO=YES scripts/kit-test.sh --disable-automatic-resolution --filter DataLocalTests.AddedLocalDocumentConcurrencyTests --no-parallel`: `✔ Test run with 5 tests in 1 suite passed after 0.081 seconds.`, exit 0.
- Source/design/plan/review reads, `git status --short`, `git diff HEAD`, scoped grep/Python inventories and ImageRenderer artifact inspection. `rg` is unavailable. A read-only process diagnostic was denied by the sandbox; no alternative process-inspection route was used.

The rebuild emitted existing, out-of-scope diagnostics: ZIPFoundation's deprecated watchOS `.v4` manifest, two unnecessary `try` expressions in `DataGrimmoryTests/GrimmoryMagicShelfRulesTest.swift` (102/129), and an unnecessary `await` in `GrimmoryJournalSyncSupportTest.swift` (518). There are no warnings in the changed targets. No dependency fetch occurred; every test command used the prescribed script and `--disable-automatic-resolution`. No simulator command was run.

Remaining acceptance step: run the default full command outside this restricted environment, then the reviewer's iOS compile/device checks. The serial diagnostic is reported separately and is not substituted for the required default parallel pass.

## 6. What `../IOS_PORT_PLAN.md` should now say

Mark line 55 implemented with targeted validation complete, awaiting the reviewing environment's successful default full run and iOS build. Include the precise serial result from section 5; do not mark the default full gate passed. Record the four phone surfaces/slot wiring, the public search and Settings owners, 5 adapted instrumentation cases plus 32 added tests, the kit additions above, immediate search (no Kotlin debounce), and Exact pages in the sheet stack. Keep line 46 host routing/tab bar, line 56 detail/series/See all, line 59 list storage and phone validation as explicit remaining work. Preserve slice 61's shared `inRailOrder`; do not reintroduce a feature-local copy. Do not tick phone parity from Mac tests alone.
