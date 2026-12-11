# Slice 59 — Lists screens on the iPhone

## 1. Files created or changed

Implementation is in `YabaiKit/Sources/FeatureLists/`. Existing slice-21 logic files are unchanged. No existing FeatureLists member needed a visibility change.

Created:

- `ListsScreenState.swift`, `ListsScreen+Views.swift`, `ListsParts+Views.swift`.
- `UserListPageState.swift`, `UserListPage+Views.swift`.
- `UserListEditor.swift`, `UserListEditor+Views.swift`.
- `SmartListEditorState.swift`, `SmartListEditor+Views.swift`, `SmartListEditorParts+Views.swift`, `SmartListRuleSheetState.swift`, `SmartListRuleSheets+Views.swift`.
- `AddToListSheet.swift`, `NewListDialog.swift`, `WhatListsShowsSheet.swift`.
- `YabaiKit/Sources/YabaiUI/AppListNumberBadge.swift`.
- Four added test files in `FeatureListsTests`: `ListsScreenOwnersAddedTest.swift`, `ListsPageAndSheetsAddedTest.swift`, `SmartListEditorOwnersAddedTest.swift`, `ListsScreenRendersAddedTest.swift`.
- `YabaiKit/Tests/YabaiUITests/ListsKitAdditionsTest.swift` and this report.

Changed:

- `YabaiKit/Package.swift`: only the direct `FeatureLists → YabaiUI` dependency.
- `YabaiUI/AppCoverControls.swift`: optional `AppContextAction.supporting`, rendered by the native context menu; default remains nil.
- `YabaiUI/AppNativeMenu.swift`: optional icon, defaulting to MoreHoriz, and supporting text. New list can use Add while the page menu retains its existing icon.
- `YabaiUI/AppListCover.swift`: shared 14/20 semibold cover-title style and 24/30 semibold reading-order-card title style.
- `YabaiUI/AppSheet.swift`: reset the selected detent when the requested sheet height changes (rule picker ↔ value sheet). The change stays inside its existing iOS implementation.
- `YabaiUI/AppTextField.swift`: a changed false focus request clears focus as well as a true request acquiring it. Opening a smart-rule sheet therefore dismisses name focus.

No Android, design-system, app-target, dependency lock, signing, branch, or commit changes.

## 2. Kotlin coverage and declaration map

Sources below are relative to `feature/lists/src/main/java/com/example/unifiedreader/feature/lists/`. Swift destinations are relative to `YabaiKit/Sources/FeatureLists/`. Existing pure declarations stay in their slice-21 files; this table names the additions and explicitly accounts for retained logic and omitted tablet drawing.

| Kotlin declaration or state | Swift destination / treatment |
|---|---|
| `ListsScreen.kt`: `ListCover` | `ListsParts+Views.swift`: public main-actor cover closure; `libraryListCover` uses `FeatureLibrary.LibraryCover` and its environment loader seam |
| `ListsScreen`, local `Tile`, `PanelSegment` | `ListsScreen+Views.swift`: `ListsScreen`, `drawingRow`, `cell`, `tile`, `ListsPanelSegment`; all cell kinds rendered |
| `WithMenu`, `menuFor` | Kit `appContextMenu`; native menu owns presentation; `ListsScreenState.menu` supplies the exact actions and suppresses them during selection |
| `openFold`, `shown`, remembered `page`, `cells`, trimmed query | `ListsScreenState`; independently retained page/cell/presentation keys, explicit `synchronize`, `setFilter`, `setChoice`, `setQuery`, `toggleFold` |
| `shownBefore`, place-change effect | `ListsScreenState.Snapshot.shownBefore`, reset counter and grid reset; the view scrolls to the top on that counter |
| `gridState`, `scrolled`, effect, remembered coroutine scope | Existing route grid values bound to SwiftUI `ScrollPosition`, lazy row geometry and scroll geometry. View `.task` restores the saved row and pixel offset; scroll work stays with the view |
| `letterCells`, `current`, `strip`, fitted strip height and end-gutter placement | Retained `letterTargets`, `currentLetter`, `letterStrip` in the owner; `AppLetterStrip` uses the real first visible row and scrolls to its target |
| Local `tap` and selectable IDs | Owner `tap`, `select`, `selectAll`, `pinSelection`, `hideSelection`; original `ListsScreenActions` remains the host contract |
| Phone search content / toolbar / selection placement | Public `ListsSearchResults`, `ListsToolbarItems`, `ListsSelectionActions`; the app host supplies the search role and system-bar/tab-bar placement |
| `ListsParts.kt`: `ListCoverOf`, remembered cover items | `ListCoverOf` and retained `ListPresentation.coverItems` |
| `ListTile`, `ListRow` | Same names in `ListsParts+Views.swift`, kit cover/row/check/progress, native long-press menu |
| `ListMenu` | `listMenuActions`: Pin/Unpin, Hide/Show, Select several, Edit; disabled Edit includes the Kotlin reason |
| `ListsToolRow`, `sortOpen` | `ListsToolRow` and local `@State`, one horizontal kinds-and-sort row |
| `ListsHeading`, `FoundBookRow` | Heading and Books branches of `ListsScreen.cell`, using `AppSectionHeading` and `AppBookRow` |
| `ListsFolds`, `namesLine` | `ListsFolds` view; unchanged pure `namesLine` from `ListsParts.swift` |
| `ListUnderWayCard`, compact Continue branch | Public `ListUnderWayCard`; Continue sits beneath the text; the card precedes Places on iPhone |
| Parts size constants | Private named constants beside their views, with kit typography styles. `ListTabGap` is represented by the kit's small gap |
| `ListsRouteState.kt`: `rememberListsRouteState` | `ListsScreenState` owns/reuses the existing observable route. `save`/restore wrap `ListsRouteState.Snapshot` plus grid index/offset and shown-before; no changes to route logic |
| `UserListPage.kt`: `UserListPage`, `UserListHeader`, `UserListEmpty`, `UserListBookTile` | `UserListPage+Views.swift`: production `pageContent`, `header`, `book`, `ListBookCoverFace`, and kit empty state. Kavita collections use series rows |
| `UserListOrderChip`, expanded menu state | Page `AppMenu` and local `orderOpen`; Order and Hide finished wrap below Books/Filters |
| `next`, `narrowing`, `filterPanels`, `listItems`, `statusOf`, `narrowedIds`, `shown`, `shownKeys`, `mixesSources` | `UserListPageState`, retained book and shown-model keys; `setNarrowing`, `update`; duplicate entry IDs retain distinct stable keys |
| Page `filtersOpen` and remembered facets | Host seam `onFilters(UserListPageState)`; installing the library Filters panel is explicitly line 37/46 work. The state exposes books, listItems, filterPanels, narrowing, onDeviceItemIds and `setNarrowing`; the host retains `libraryTitlesById` and `tagKindOf` when it builds that Filters panel |
| Page `scrolled` effect | Real page scroll geometry calls `onScrolledChanged` |
| `listFilterPanels`, `seriesRowLine`, `seriesSummaryLine`, `headerCaption`, `rowLine`, `pageLine`, `pills` | Existing slice-21 pure functions reused unchanged |
| `UserListPageDefaults` | Existing alpha constants retained; view extension adds Kotlin dimensions, including both 72 and 96 cover widths; iPhone uses 72 |
| Page menu, rename and delete | `UserListPageState.menu`, `startRename`, `rename`; kit dialog cards; `UserListPageToolbarItems` exposes the system-bar menu |
| Book menu / selection | Library item-menu seam plus Select, including Select for missing entries; `UserListBookSelectionActions` supplies Select all, Move to the top where supported, Remove |
| `UserListEditor.kt`: `UserListEditor`, local form/order/books/delete | `UserListEditor+Views.swift`, single column, host-owned bar in `UserListEditorToolbarItems` |
| `currentDraft`, `update`, `move`, confirmation, reorder state | `UserListEditorState`: synchronous draft, explicit mutation methods, `confirmDelete`, caller notifications, kit `AppReorderState`; `Snapshot` saves the small draft value |
| `EditorBookRow`, row menu state | Kit `AppBookRow`, `AppReorderHandleIcon`, `AppNativeMenu`; Move up / Move to the top / Move down follow Kotlin ordering and switch to Custom |
| `SmartListEditor.kt`: draft, `toSmartDraft`, `RuleSlot`, `withRule`, `sortLabel` | Existing pure declarations reused unchanged |
| `SmartListEditor`, local form/matches/order/delete/`KeepItSection`/`ChoiceRow` | `SmartListEditor+Views.swift`, `keepIt`, `orderSection`, `SmartListMatches`; kit menus and dialog; public toolbar-items view |
| Remembered `pool`, `context`, `matches`, `itemsById` | `SmartListEditorState`, input-keyed pool/context/matches and retained matching cover items; clock sampled when the context's inputs change |
| `ruleCounts` and `emptiedBy` produce-state passes | `analyzeSmartListRules` is `@concurrent`; the view's `.task(id: analysisRevision)` cancels on key change. Cancellation/revision checks prevent obsolete results from publishing; the default worker retains a separate saved-rules key for the emptied-by pass; worker injectable for deterministic tests |
| `slot`, `pickedField`, `confirmDelete`, focus effect | Owner state and explicit `edit`, `pick`, `backFromValues`, `saveRule`, `closeRule`; opening a rule clears name focus |
| Local `setRules`, `close`, changes and group changes | Owner `setRules`, `change`, `addGroup`, `removeGroup`, `removeRule`, `setMatchAll`, `closeRule`; rule edits clear saved filter picks and abandoned empty groups are removed |
| `SmartListEditorDefaults` | Same named dimensions; `matchGridColumns`/`matchGridLimit` preserve the pure Expanded grid calculation although that grid is not drawn |
| `SmartListEditorParts.kt`: `SmartListKeepItPanel`, `KeepItPlaceRow` | `keepIt` and shared `KeepItRow`; device/server copy retained |
| `SmartListRulesPanel`, `JoinRow`, `RuleRow`, field `icon` | `SmartListEditorParts+Views.swift`, including group joins, indents, removals, counts and error colour for device-only rules on a server |
| `phrase`, `PhraseValueLimit`, `MatchRows`, `MatchStripCount` | Existing pure definitions reused |
| `SmartListMatches`, `MatchesNote`, `MatchesStrip`, `MoreMatches` | `SmartListMatches`, kit note panel, 12-cover horizontal strip and remainder text |
| `SmartListRuleSheets.kt`: `ListRulePickerSheet` | `ListRulePickerSheetContent`, retained picker sections, smart editor's kit sheet at half-to-full height |
| `ListRuleValueSheet`, `rule`, `matching` | `ListRuleValueState`, `ListRuleValueSheetContent`, `ListRuleValueSheetFooter`; same kit sheet changes to content height and optional Back |
| `NamesValues`, query, counted/values/chosen | Value owner exposes a Codable field/query snapshot, retains counts and selections, derives visible sections on query/rule changes, updates on pool/context/shelf changes; tag grouping retains the host `tagKindOf` callback |
| `NumberValues`, `TimeValues`, `NumberField` | Content subviews `numbers`, `time`, `number`; UTF-16 decimal digit filtering, six-unit limit, existing Kotlin integer parser |
| `newRule`, `withOperator`, `cleaned`, `missingHint`, `ruleValueCounts`, tag label, field plural, `SearchFromCount` | Existing pure declarations reused |
| `AddToListSheet.kt`: sheet, `ListCheckRow`, `checkRowLine` | `AddToListState`, `AddToListSheetContent`, `AddToListSheet`, `UserList.checkRowLine`; content-height kit sheet, immediate callback, no optimistic store mutation |
| `NewListDialog.kt`: dialog, name/chosen saved state, derived server, focus effect | `NewListDialogState.Snapshot`, `NewListDialog`, `.task` requests name focus; Create disabled for a trimmed empty name |
| `KeepItRow`, `KeepItTileGap`, `KeepItTileInset`, `OnThisDeviceLine`, `NewListServer` and copy factories | Same file; literal string equality/hash, existing `ModelCopying`, reading-list/shelf factories |
| `WhatListsShowsSheet.kt`: sheet, `seeAllHidden`, hidden/named lists, local `change` | `WhatListsShowsState`, `WhatListsShowsContent`, `WhatListsShowsSheet`; half-to-full kit sheet, five hidden first, See all |
| `SwitchRow`, `HiddenShownFirst`, `countLabel`, `toggled` | Kit settings/switch rows and private named helpers in the same file |

Tablet drawing deliberately omitted: Medium/Expanded Lists row columns, adaptive multi-column phone alternatives, side-by-side editor form/books or form/matches, Expanded `MatchesGrid`, the 96-point page cover, and Continue beside the reading card. Existing pure cell/browse functions still accept their original column arguments. The smart matches grid's pure sizing rule and all named size constants are retained.

## 3. Host seams left for lines 37 and 46

No stores are written by these views. Hosts publish updated values after their actions succeed.

| Host integration | Views, owners, callbacks and values |
|---|---|
| Lists tab and search | `ListsScreenState(catalog, underWay, itemsById, choices, route/saved, actions)`, `update`, `save`, `back`; `ListsScreen`, `ListsSearchResults`, `contentTopInset`, `onScrolledChanged`; route `searchQuery` is the tab search binding |
| Lists actions | Existing `ListsScreenActions`: `onFilterChange`, `onPlaceChoiceChange`, `onOpenList`, `onContinue`, `onOpenBook`, `onPin`, `onHide`, `onEdit`, `onSelectionChange`, `onShowWhatListsShows` |
| System bar and replacement tab-bar actions | `ListsToolbarItems(onNewSmart, onNewList, onImport, onWhatShows, onSelect)`, `ListsSelectionActions`; `UserListPageToolbarItems(actions:)`; host supplies Back and places toolbar items in the trailing glass group |
| Pushed list page | `UserListPageState(list, books, onDeviceItemIds, canSelect, onOpenBook, onEdit, onAddBooks, onFilters, onSelectionChange)`; `UserListPage` takes `onSetOrder`, `onSetHideFinished`, `keepDownloadedLine`, `onSetKeepDownloaded`, `onScrolledChanged`, `itemActionContext`, `onDeleteImported`, `onRename`, `onDelete`, cover and inset |
| Library item menu | `LibraryItemActionContext` from FeatureLibrary; shared `libraryItemMenuEntries` / `performLibraryItemMenuAction`; the host supplies downloads, finished state, navigation and delete-import actions via that existing context |
| Books selected in a list | `UserListBookSelectionActions(state, onMoveToTop, onRemove)` and state `selection`, `select`, `selectAll`; host mounts it in place of its tab bar and supplies store writes/toasts/Undo |
| Manual editor | `UserListEditorState(draft, entriesById, itemsById, canDelete, orders, serverName, canReorder, showsBooks, onDraftChange)`; `save`/`restoreDraft`; `UserListEditor(onDelete, contentTopInset, cover)`; `UserListEditorToolbarItems(onCancel, onDone)` exposes `canSave` and current draft |
| Smart editor | `SmartListEditorState(draft, items, progressByItemId, onDevice, servers, canDelete, shelfNames, now, worker, tagKindOf, onDraftChange)`; `save`/`restoreDraft`; `SmartListEditor(onDelete, contentTopInset, cover)`; `SmartListEditorToolbarItems(onCancel, onSave)`, `canSave` |
| Add to list | `AddToListState(items, lists, serverLists, wantToReadNote)`, `update`; `AddToListSheet(isPresented, state, onSetInList, onNewList, onDismiss, onBack)` and its standalone content. Server sections require every item to have that server source |
| New / Save as list dialog | `NewListDialogState(servers, saved)`, `NewListServer.readingList` / `.shelf`; `NewListDialog(subtitle, title, onDeviceLine, onCreate, onDismiss)` inside host `.appDialog`. Host determines the eligible server options and the created list/store |
| What Lists shows | `WhatListsShowsState(catalog)`, `update`; `WhatListsShowsSheet(isPresented, state, onShowingChange, onShowAgain, onDismiss)` |
| Covers | `ListCover`, default `libraryListCover`; reuse the library's environment-backed loader/cache. No new network loader or cache |
| Explicitly not integrated | `ListsRoute`, `AddToListHost`, `AppListsModule`, `AppListLibraryModes`, `AppSmartListSave`, `AppListFinished`; library adding / Change filters modes; Filters panel/facets over list books; book/series opening; stores, toasts and Undo |

## 4. Tests and validation

Android has **zero instrumentation tests** for the requested UI files. Slice 21's **60 Kotlin unit tests in 14 files remain unchanged**, with none skipped or weakened. This checkout began with 72 total FeatureLists tests (the old slice-21 report recorded 71 at its earlier checkpoint).

Added **23 FeatureLists tests** (several parameterized across all eight list kinds): route/place/choice and scroll snapshot restoration; realistic cells, letters/current letter, folds, under-way ordering and retained keys; menus and disabled Edit reasons; selection/Pin/Hide; matching list and book search/no match; headers/summary/empty states and page menus; number pills/Next/finished/missing/Hide finished; rename, selection and manual draft snapshot; manual menu/drag reorder/remove/delete; rule picker/value edits, key invalidation, cancellation and new counts, Keep it, changed pool, number/search values; Add ticks/all-items rule/Number 7 of 14/server restriction; New list focus/options/empty name/snapshot; What Lists shows switches/segments/five hidden/See all; three renders.

Added **2 YabaiUI tests** for native-menu supporting copy/shared title styles and number-badge rendering. Existing FeatureLibrary tests are unchanged.

No Kotlin/JVM fixture runner was specified for this UI slice. Added owner expectations are traced from the supplied Kotlin and reuse the slice-21 vectors; no independent JVM-generated fixture run is claimed.

Renders are in `YabaiKit/.build/slice59-renders/`: `lists-top.png`, `list-page.png`, `add-to-list.png`, all at **393 points**, all visually inspected. Tests render the production child views outside native scroll containers, as previous slices do: ImageRenderer cannot rasterize native horizontal/vertical scrolling. This checks typography, spacing, cover layout, finished/missing indicators and sheet rows; it does not prove a native scroll/menu/sheet interaction.

Final command results are recorded in section 6. All three required filtered runs passed.

## 5. Behaviour, kit/design-system notes, and limits

- The phone owner chooses **Rows for place pages**. Slice-21 `ListsChoices.placeChoice` still normalizes persisted choices to Covers, unchanged. The owner applies the iPhone drawing decision after that lookup, enabling the specified rows/letter headings/strip while overview sections remain covers/strips. This is the decided phone adaptation, not a persisted-preference change.
- The reading-order card precedes Places, list pages use 72-point covers and three Small columns, and the editors use a single column. Host placement supplies the native bar and tab-search role.
- Kit additions are listed in section 1. The design system should document optional supporting text on native menu actions (including disabled reasons), the Add icon variant of `AppNativeMenu`, the list-cover title/reading-order-card typography, and `AppListNumberBadge` (white tabular number on the Kotlin 0.62 black capsule). The focus-request contract should explicitly allow clearing focus when a rule sheet opens; changing a presented sheet from half-to-full to content height (and back) resets its selected detent. No token source or generated token file was edited.
- No iOS-only API was introduced in FeatureLists. The kit sheet change uses its existing iOS-only `PresentationDetent` state (`.large`, `.medium`, `.height`) behind the existing `#if os(iOS)` guard. SwiftUI scroll-position/geometry, native context menus, focus and Observation compile for the package's Mac platform; existing kit internals retain their platform guards.
- Device verification remains: glass toolbar grouping, actual context-menu subtitles/disabled reasons, keyboard handoff and focus, half-to-full sheet dragging, scrolling/restoration with real covers and safe-area/tab-bar insets, dynamic type, native drag reorder and gesture cancellation. No simulator or iPhone build was attempted.
- Questions carried from source: empty ordinary-list summary is exactly `No books yet`; an empty collection summary is `0 series`. Unsupported magic-shelf rules retain the web-app guidance. No correction to those behaviours was made.

## 6. Commands and plan update

Required filtered runs only; **the full suite was not run**. All builds used offline resolution (`--disable-automatic-resolution`). The existing ZIPFoundation manifest prints its watchOS-v4 deprecation warning; warnings from changed targets are checked separately.

```text
scripts/kit-test.sh --disable-automatic-resolution --filter FeatureListsTests
✔ Test run with 95 tests in 19 suites passed after 1.506 seconds.

scripts/kit-test.sh --disable-automatic-resolution --filter YabaiUITests
✔ Test run with 129 tests in 22 suites passed after 3.525 seconds.

scripts/kit-test.sh --disable-automatic-resolution --filter FeatureLibraryTests
✔ Test run with 367 tests in 68 suites passed after 4.491 seconds.
```

All three commands exited 0. No warnings in FeatureLists or YabaiUI in the final build logs. The source-rule failure found during development (the letter-strip's inline padding calculation) was corrected by naming the same token-based calculation; the final source-rule suite passes.

`git diff --check`: exit 0, no output. New Swift sources/tests were formatted with `xcrun swift-format format --in-place`; existing tracked files retain their formatting to keep their changes small.

The reviewer should update `../IOS_PORT_PLAN.md` line 59 to record the Lists iPhone screen/owner implementation, its declaration/host-seam map and filtered test results, and retain the phone validation items above. Lines 37 and 46 remain outstanding for app assembly, stores/actions, library modes/Filters and native navigation/tab placement. Do not mark the app integration or phone acceptance complete from this Mac run.
