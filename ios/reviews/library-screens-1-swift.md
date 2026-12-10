# Slice 54 — library screens, part 1

2026-12-10. Coder report. Implementation is in the existing FeatureLibrary and FeatureLibraryShelves targets. App routing, source adapters, the actual cover loader, and lines 55/56 remain host seams. No Android, design-system, plan, generated-token, signing, branch, dependency or resource changes were made.

## 1. Files created or changed

- `YabaiKit/Package.swift`: YabaiUI dependency for FeatureLibraryShelves and the two screen test targets. FeatureLibrary still has no DataRepository dependency.
- `Sources/FeatureLibrary/LibraryCoverImageRequests.swift`: visibility only for `IntSize`, its width/height/initializer, `LibraryBitmapConfig`, `LibraryCoverImageDecodePolicy` and its allowHardware/bitmapConfig properties. The public loader request exposes these existing values.
- `Sources/FeatureLibrary/LibraryCoverPalette.swift`: visibility only for `LibraryCoverPalettes`, its initializer, `inMemory` and `swatches`, so the host can supply the shared cache. Existing algorithms and cache behavior are unchanged.
- New FeatureLibrary files: `LibraryScreen.swift`, `LibraryScreenState.swift`, `LibraryGridPagingWindow.swift`, `LibraryRefreshState.swift`, `LibraryItemContextMenu.swift`; the view files listed in the declaration table below. Existing logic files retain their names; their drawing companions use `+Views.swift`.
- New FeatureLibraryShelves files: `LibraryShelvesZone.swift`, `LibraryShelvesTopSlot.swift`, `LibraryShelvesSections+Views.swift`, `LibraryShelvesCards.swift`, `LibraryShelvesPlaceholders+Views.swift`, `LibraryShelvesPreviewCoverPrefetcher+Views.swift`. The existing placeholder tag and all shelf rules are unchanged.
- YabaiUI additions: `AppCoverControls.swift` (plain press surface, native context-menu bridge, cover badge, cover progress and segmented progress); `AppTextMeasurement.swift` (UTF-16 CoreText line measurement with the kit font).
- Tests: `LibraryScreenInstrumentationTests.swift`, `LibraryGridPagingWindowAddedTests.swift`, `LibraryScreensAddedTests.swift`, `LibraryScreenOwnersAddedTests.swift`, `LibraryScreensTestSupport.swift`; shelves `LibraryShelvesScreensTests.swift`.
- This report. Render artifacts are generated under ignored `YabaiKit/.build/slice54-renders/`.

## 2. Kotlin declarations covered and handoff

`L` denotes `feature/library/.../feature/library`; `S` denotes `feature/library-shelves/.../feature/library/shelves`. Previously ported pure declarations remain in place. The table enumerates the drawing/state declarations left for this line, including their private layout/effect helpers.

| Kotlin file / deferred declarations | Swift destination / mapping |
|---|---|
| L/LibraryScreen.kt: LibraryScreen, remembered/saveable filter state, tag task, scroll context/restore/report effects, selection sanitation/toggle/start, alphabet observation, grid/leading rows | LibraryScreen.swift and LibraryScreenState.swift. MainActor observable owner; Codable LibraryScreenSavedState; stable item UTF-16 IDs and fixed leading-row keys. Native point offsets convert to/from pixels at the scroll-position boundary, preserving the existing pixel threshold and saved offsets. Small is the screen input default; the stored logic default remains 176. |
| LibraryScreen's PagingData/LazyPagingItems collection and prefetch strategy | LibraryGridPagingWindow.swift: feature-owned source protocol, six-field config and observable window. Registers invalidation observation before loading; skips the initial generation; reloads at max(0, first-visible anchor − initialLoadSize/2). Placeholder and compact counts, indexed access/prefetch, prepend/append, far-end eviction, jumps and failed-load retry. No adapter or repository import. SwiftUI owns layout prefetch; accesses drive the paging window. |
| LibraryScreen: filter summary, filter sheet, dock, search tag strip; sort/browse/search controls | Named slots/callbacks below. Expanded dock is not drawn on the iPhone. Existing pure dock/grid rules retained. |
| L/LibraryCover.kt: LibraryCover, ResolvedLibraryCover, BucketedCoverImage, retained painter, printed-aspect cache, LocalLibraryCoverAsPrinted | LibraryCover+Views.swift and LibraryCoverImageRequests+Views.swift. LibraryCoverImageState owns the retained CGImage and cached clamped aspect; image request is a task key. Default environment loader returns nil and keeps the generated placeholder. Bound book spine, comic pile, bottom-aligned printed shape, fade and overlays. BucketedCoverImage's state/drawing is composed into LibraryCover rather than a second public view. |
| L/VisibleResolvedLibraryCover.kt: VisibleResolvedLibraryCover | VisibleResolvedLibraryCover.swift; visibility effect keyed by item, variant, enabled flag and cover generation. |
| L/LibraryCoverActionCard.kt: LibraryCoverActionCard, marqueeModifier, libraryCoverClickable, marquee/menu constants | LibraryCoverActionCard.swift: kit press surface, metadata, native context menu; LibraryCardMarqueeState has injectable sleep, one pass, 32 UTF-16-unit gate and settled idle state. No tile dots on the phone. |
| L/LibraryGridCoverCard.kt: GridCoverCard, selection scale/ring and stack/overlay composition | LibraryGridCoverCard.swift and LibraryCoverActionCard.swift/LibraryCover+Views.swift. Progress/length/issue labels reuse the ported functions; selection animation respects Reduce Motion. |
| L/LibraryGridPlaceholderCard.kt | LibraryGridPlaceholderCard.swift; themed skeleton in the same grid slot. |
| L/LibraryLoadingPlaceholders.kt: LoadingLibraryState, GridLoadingLibraryState, loading tag, two rows/spacing | LibraryLoadingPlaceholders.swift; both layers folded into LoadingLibraryState, using the screen's already computed columns and kit grid gap. |
| L/LibraryCoverPlaceholder.kt: drawing, PlacedText, placeholderTexts, FittedParagraph, PlaceholderTextMeasure, sized/fontSteps/layout-fit helpers, safe-zone constants | LibraryCoverPlaceholder+Views.swift plus YabaiUI/AppTextMeasurement.swift. Canvas draws the existing spec/palette; UTF-16 CoreText measurements, six fitting steps, line limits, badge reserves, compact glyph and title/number/byline layouts. Pure spec/text/palette rules remain unchanged. |
| L/LibraryCoverPalette.kt: rememberLibraryCoverColors, animateCoverColors, coverTint, CoverTintReach | LibraryCoverPalette+Views.swift: LibraryCoverColorsState, libraryCoverPalettes environment, LibraryAnimatedCoverColors transaction wrapper and libraryCoverTint radial gradient. Palette extraction/storage stays in the existing logic file. |
| L/LibraryCoverImageRequests.kt: rememberLibraryCoverImageRequest | LibraryCoverImageRequest, loader protocol and environment in +Views.swift. Size and decode policy come from the existing functions. URL equality/hashing uses UTF-16 keys. |
| L/LibraryNavigationControls.kt: AlphabetNavigationRail/Item, tags, LibraryBackToTopButton | LibraryNavigationControls+Views.swift; AppLetterStrip (15 points/letter), kit button and toast avoidance. Existing alphabet/back-to-top predicates retained. |
| L/LibraryReadingCard.kt: LibraryReadingCard, LibraryReadingCardColors/defaults, grid span/width helpers, LibrarySeriesReadingCard | LibraryReadingCard.swift; card colors come from the kit theme; 80-point cover, 160-point card, 20 inset, 16 cover gap; details callback and Continue surface. Public width helpers retain Expanded calculations; phone views remain stacked/full width. |
| L/LibraryReadingCardText.kt: LibraryReadingCardText, LibraryReadingCardBar | LibraryReadingCardText.swift; native fitting title, existing lines/percent/time/segment rules; YabaiUI/AppSegmentedProgress. Tall-only drawing is omitted for Compact. |
| L/LibraryRatingBadge.kt: RatingBadge, LibraryRatingBadge | LibraryRatingBadge.swift; alias shares the rendering. See the unresolved token mapping below. |
| L/LibraryReadStatusBadge.kt | LibraryReadStatusBadge.swift; 22-point circle, 14-point check, Read accessibility label. |
| L/LibraryProgress.kt: LibraryCoverProgressBar, dimensions | LibraryProgress+Views.swift; kit AppCoverProgress, 4-point pill, 7-point inset and dark track. Existing progress predicates unchanged. |
| L/LibrarySeriesStack.kt: librarySeriesStack, drawStackEdge, LibrarySeriesStackRaise | LibrarySeriesStack.swift; 7/14 horizontal insets, 6/12 raised edges, token colors/radius. |
| L/LibraryEmptyState.kt: LibraryEmptyState, LibraryEmptyAction | LibraryEmptyState+Views.swift; existing reason priority, verbatim messages and optional kit actions. |
| L/LibraryHeader.kt: LibraryHeaderBlock | LibraryHeader+Views.swift; content title and summary. isLibraryCompactWindow deliberately omitted: this screen is Compact. |
| L/LibraryWindowBadges.kt: rememberLibraryWindowBadges | LibraryWindowBadges+Views.swift; LibraryWindowBadgesState, cancellation and stale-pass protection around the existing prefix/full-window resolver. |
| L/LibraryVisibleCoverPrefetcher.kt: VisibleRemoteCoverPrefetcher, remembered keys, LocalLibraryCoverGeneration | LibraryVisibleCoverPrefetcher+Views.swift and environment in LibraryCoverImageRequests+Views.swift. Existing target selection/dedupe/delays; view task includes generation and viewport state. |
| L/LibraryTopBarControls.kt: LibraryTopBarMoreMenu, LibrarySelectionTopBar, LibrarySelectionMoreMenu, LibrarySelectionTip, rememberLibrarySelectionTip | LibraryTopBarControls+Views.swift and LibraryRefreshState.swift. Selection's lower actions are LibrarySelectionBottomBar; more menu is composed there. Tip persistence/load retained, not displayed because its long-press-to-select instruction is false on iPhone. Native menu sizing belongs to the kit. |
| L/menu/LibraryItemMenuButton.kt: enum and Tonal/CompactOverlay/CompactInline drawing | menu/LibraryItemMenuButton.swift; kit button and the original compact dot sizes/positions. Not drawn under grid/shelf covers. |
| L/LibraryDeleteImportedItemDialog.kt | LibraryDeleteImportedItemDialog.swift; kit dialog, original strings, optional leading cover, confirm/dismiss callbacks. |
| L/LibraryItemPageButton.kt | LibraryItemPageButton.swift; existing context's onOpenItemPage callback. |
| S/LibraryShelvesZone.kt: LibraryShelvesZone, saved selected tab, preview-target effect, CardBesideBand, StackedSpacing/ShelfBesideCardCoverWidth | LibraryShelvesZone.swift: observable LibraryShelvesZoneState, Codable LibraryShelvesSavedState, first/reading-order card and tab fallback. Always stacked on iPhone; 24 gap and fixed Small 96 covers. CardBesideBand's Expanded-only measurement is not drawn; pure width rules remain in FeatureLibrary. |
| S/LibraryShelvesTopSlot.kt | LibraryShelvesTopSlot.swift: synchronous absent/placeholder/content owner and view. Loading hides stale content; ready-empty has no delayed removal. |
| S/LibraryShelvesSections.kt: LibraryShelfTabsBand, ShelfStripCard | LibraryShelvesSections+Views.swift; kit pills, See all callback, native horizontal strip, original tab/strip order and limits. |
| S/LibraryShelvesCards.kt: ShelfCoverLayout, ShelfPreviewCard, ShelfCover | LibraryShelvesCards.swift. ShelfListRow explicitly left for line 56. Covers share the library loader/environment. |
| S/LibraryShelvesPlaceholders.kt: ShelfPreviewPlaceholderRow, LibraryShelvesSlotPlaceholder, count/card skeleton constants | LibraryShelvesPlaceholders+Views.swift; existing tag unchanged. iPhone system overrides: row inset 20, cover/text gap 14, cover gap 16, fixed Small strip. |
| S/LibraryShelvesPreviewCoverPrefetcher.kt: remembered keys and effect | LibraryShelvesPreviewCoverPrefetcher+Views.swift. Existing first-four-per-section selector, local exclusion, item dedupe, 24 ms stagger; generation rebuilds versioned keys without resetting the context's dedupe set. |

### Explicit seams

- **Line 55:** LibraryScreenSlots.headingActions, appliedFilters, searchTagStrip, filterSheet, dockedPanel. The applied filters and search tags have their own fixed keys below the heading. The Compact screen does not draw dockedPanel. With empty slots the All books/count row remains. LibraryScreenState.saved, openFilters, dismissFilters, input.filterPanelRequest, updateSuggestions and tagSuggestions own the state/effect. Filter/search pools, facets, sort/page counts and tag-sorting environment are available. LibraryScreenCallbacks exposes onFilterStateChanged, onClearFilters, onSaveFiltersAsList, onFilterByTag, onSortModeChanged, onViewModeChanged, onGridCellSizeDpChanged, onFadeReadItemsChanged and onCoverAsPrintedChanged. Line 55 may capture its list-mode configuration in the sheet builder; no dummy FilterListMode/view was added.
- **Line 56:** LibraryItemActionContext.onOpenItemPage; LibraryShelvesZoneState.onBrowseShelf/seeAll; onItemSelected for books/series. No book/series page, See all browser, ShelfListRow or browser prefetch owner was added. Reading-card details and menu Book page use the same context callback. onAddToList remains a callback for line 59.
- **Line 46:** LibraryScreen, LibraryScreenState, LibraryScreenSlots.topContent, LibraryPhoneTopBar's leading builder (for SourceNavigationMenu), connectionStatus, onDownloads/import/retry callbacks; LibrarySelectionTopBar, LibrarySelectionBottomBar and state.hideTabBar. The host updates input.refreshAction; pull-to-refresh awaits the refresh-state end. The host supplies the saved forms, optional shelves selection callback, real cover loader/cache, generation and tag sorting. No route, scaffold or tab was created.
- **Line 45:** adapt the repository paging source/config to FeatureLibrary's protocol/value, provide badgeResolver and alphabetProvider, and install the cover loader. This slice deliberately contains no such adapter.

## 3. Tests

Existing suites are retained: 266 FeatureLibrary tests, 42 FeatureLibraryShelves tests, 32 FeatureLibraryCovers tests and 126 YabaiUI tests. Earlier reports account for the original 224 library unit cases (plus six repository cases), 30 shelf unit cases and 17 cover unit cases; this slice changes none of those tests or algorithms.

| Requested instrumentation class | Cases | Active / adapted | Disabled |
|---|---:|---:|---:|
| LibraryScreenTopContentTest | 1 | 1 | 0 |
| LibraryCoverActionCardMarqueeTest | 1 | 1 | 0 |
| LibraryScreenGridActionsTest | 4 | 4; Book page via long-press menu | 0 |
| LibraryLoadingStateTest | 1 | 1 | 0 |
| LibraryCoverPrefetchSmokeTest | 2 | 2 | 0 |
| LibraryShelvesTopSlotTest | 5 | 3 | 2 |
| LibraryShelvesZoneActionsTest (assigned subset) | 2 | 1 | 1 |
| **Total** | **16** | **13** | **3** |

Mac tests use owners, fakes, injectable advancing clocks and ImageRenderer; they do not claim native gesture automation. Pixel equality allows a one-channel delta, as decided for ImageRenderer. The remaining three See all cases in LibraryShelvesZoneActionsTest were not added; they belong to line 56.

Three original instrumentation names remain explicitly disabled, with their stale assertions retained:

1. `reading_card_shows_issue_title_and_page`: expects separate exact “Chapter 7” and “Page 3 of 10” nodes. Current Kotlin LibraryReadingCard.kt:83,123 uses libraryPrimaryText = “Akira” and joins librarySecondaryText with the page as “Chapter 7 · Page 3 of 10”.
2. `loading_transition_does_not_show_stale_shelves_for_new_browse_context`: its initial exact Chapter/Page checks have the same contradiction.
3. `readingCardDetailsOpensTheBookPage`: expects uppercase “CONTINUE READING”; the current Kotlin renders the sentence-case headline verbatim, potentially with a date suffix.

These are source contradictions, not unavailable-device excuses. Active added tests exercise the current Kotlin text, 30% label, details callback, no duplicated reading card in the tabs, and loading/context transition. The existing logic was not changed to satisfy stale assertions. This needs reviewer resolution before claiming all instrumentation cases pass unchanged.

**17 added cases** (13 library, four shelves), in addition to the 16 retained instrumentation names. Added coverage includes rail/nonrail six-field paging configs; access/prefetch boundaries, placeholders, prepend/append, maxSize eviction, jump, first-visible invalidation refresh key, retained data and retry after failure; item-kind menu order and eligibility; selection start/toggle/order/Select all/tab-bar flag and all ending actions; server-only pull refresh and end-state waiting; rail sort/search conditions; 393-point three-column Small grid and Pages label; 96-point shelves, strip limit and saved tab/See all seam; generation reruns in both prefetch owners; retained image/identity/cancellation/decode sizing; scroll restoration/report dedupe and drag cancellation; two-pass window badges; saved filter-sheet state. Four smoke renders cover a book tile, comic series pile, reading card and empty state.

No new Kotlin-generated fixture files: the brief provides no Android execution/fixture route and prohibits Android changes. Existing unit fixtures and assertions remain intact. No simulator build was attempted.

## 4. Deviations, native APIs and questions

- Applied iPhone decisions: Small initial grid and fixed Small shelf strip; native context menu instead of long-press selection/under-cover dots; selection bottom bar replaces the host's tabs; split system top bar; only Compact drawing; native refreshable on servers. Shelf placeholder spacing follows the system rather than Android's old values.
- Compose remembered effects become MainActor observable owners and view tasks. No detached background work or hidden repository dependency. Saved forms are Codable. The selection tip is retained but not shown because its text describes the Android gesture.
- **Rating-color token gap:** Android's active theme maps syncAccent/onSyncAccent to Material secondary/onSecondary (`app/.../UnifiedReaderTheme.kt:638`). The generated iOS system catalog exposes secondaryContainer/onSecondaryContainer but does not expose secondary/onSecondary. This implementation uses that existing paired container palette for the rating badge, avoiding invented colors or generated-token edits. Exact Android rating color parity is unresolved; the design-system owner should specify/export the missing pair or approve this system mapping. Read/progress accents use the existing primary/onPrimary pair.
- CoreText measurements use the kit's Manrope face and the native system serif/weight used by the kit. Glyph rasterization and native layout/scroll behavior are not pixel-identical to Compose. No new font resource was added.
- iOS-only APIs introduced: `UIFont.systemFont(ofSize:weight:)`, `UIFontDescriptor.withDesign(.serif)`, and `UIFont(descriptor:size:)`, solely in AppTextMeasurement under `#if os(iOS)`. macOS uses the corresponding NSFont APIs. Both feed CoreText. SwiftUI's ScrollPosition/onScrollGeometryChange/onScrollPhaseChange, Canvas, ImageRenderer, context menu, refreshable and Observation are available on both package platforms. Existing kit code owns platform-specific toolbar/dialog presentation.
- UI control additions in YabaiUI are listed above. They are thin native/kit controls, not new dependencies. The context-menu bridge uses native buttons/dividers only inside YabaiUI. Existing icons are used everywhere; compact dots are the original custom drawing.
- Phone-only checks still needed: actual long-press presentation/order, system toolbar grouping and safe areas, replacement of the tab bar, refresh gesture completion, drag/rail hit testing, long-distance lazy-grid restoration under paging/rotation/back gestures, VoiceOver, Dynamic Type and real-loader image transitions. Mac renders do not prove these.

## 5. Commands and final output

Final validation results are recorded below after all edits. Commands run offline through the required script; package resolution never fetched. Routine investigation used scoped reads/searches, git diff/status and the provided reports/design files. No command changed Android, signing or external state.

Focused validation after the final code edit (exit 0 for each):

```text
scripts/kit-test.sh --disable-automatic-resolution --filter FeatureLibraryTests
✔ Test run with 288 tests in 52 suites passed after 2.568 seconds.

scripts/kit-test.sh --disable-automatic-resolution --filter FeatureLibraryShelvesTests
✔ Test run with 53 tests in 11 suites passed after 0.156 seconds.

scripts/kit-test.sh --disable-automatic-resolution --filter YabaiUITests
✔ Test run with 126 tests in 20 suites passed after 1.464 seconds.
```

The shelves total is **53 registered, 50 executing/passing and three explicitly skipped stale-source cases**. Library has 288 executing/passing; YabaiUI has 126. FeatureLibraryCovers' unchanged 32 cases pass in the full run.

Full offline validation (exit 1): **2,081 registered, 23 skipped (20 pre-existing + three above), 2,058 executing, 2,057 passing, one failed test**. The only failure is the documented CoreCommonTests/LibraryPreferencesAdditionsTest.swift:66 startup commit result: `UserDefaults.synchronize()` returns false in this sandbox. AGENTS.md explicitly identifies it as a sandbox failure, not a slice blocker. The reviewing session must run the full command outside this sandbox; this report does not call the full run successful.

```text
scripts/kit-test.sh --disable-automatic-resolution
✔ Suite SourceContractsAddedTest passed after 0.013 seconds.
✔ Test run with 44 tests in 3 suites passed after 0.013 seconds.
Note: Some test targets reported failures:
  - CoreCommonTests (Swift Testing)
```

**Zero warnings in the changed production or test targets.** The focused library command reports only ZIPFoundation's existing watchOS `.v4` manifest deprecation; later incremental commands report no warnings. No existing warning was edited.

```text
swift format format --in-place <new Swift files and changed Swift files>
(no output; exit 0)
git diff --check
(no output; exit 0)
```

Final logs: `YabaiKit/.build/slice54-{library,shelves,ui,full}.log`. The four PNG smoke renders in `YabaiKit/.build/slice54-renders/` were inspected. Native gestures and the simulator remain unverified. Earlier compile/test iterations found incorrect token names, an imported-file fixture missing its import flag, the stale Android text assertions, and the observation-registration test needing to await the initial load; these were corrected without weakening existing unit tests. Final scroll conversion preserves pixel offsets at the SwiftUI point boundary.

## 6. Proposed plan and design-system updates (not edited)

- Suggested status: **slice 54 implemented and Mac-validated, awaiting review/iOS validation, with three stale instrumentation assertions and the rating-color token gap explicitly unresolved**.
- Record slice 54's owners/views, source-independent paging boundary, public loader/environment contracts and host seams; preserve lines 45/46/55/56/59 as described above.
- Do not mark the three stale instrumentation assertions or phone parity complete. Resolve their mismatch against current Kotlin, and run the iOS build/device pass in the reviewing session.
- Document AppCoverButton, appContextMenu/AppContextAction, AppCoverBadge, AppCoverProgress/AppSegmentedProgress and CoreText fitting as kit counterparts. Specify the missing secondary/onSecondary rating palette pair (or approve the paired container tokens). No new layout decision is needed for Small covers, reading-card dimensions or placeholder spacing; those are already in the system.
- Record the final test outcomes and any sandbox-only full-suite failure exactly as below; do not describe an unsuccessful full run as passing.
