# Slice 65 · Lists hosts on iPhone

## 1. Files and ownership

The phone frame uses the graph's existing `AppListsViewModel`, stores, application scope, reader, download controller and toast presenter. `LibraryRoute` retains a single `ListHosts` for the frame. Screens keep their line 59 owners while visible. Source eligibility, rules, writes and Undo remain in line 37. The app shell, graph construction, project, signing, dependencies, Android, design files and port plan are unchanged.

All Swift paths below are relative to `YabaiKit/Sources` unless noted.

| Target | Files | Change |
|---|---|---|
| YabaiApp | ListsRoute.swift, ListsTab.swift, ListsScene.swift, AppListEffects.swift | New. Shared host, tab and pushed destinations, saved state and effects |
| YabaiApp | AddToListHost.swift, AppListLibraryModes.swift, AppSmartListSave.swift, ListDialogs.swift, AppListFinished.swift | New. Presenters, selection session, smart save, dialogs, reader and Finished |
| YabaiApp | UnifiedReaderScaffold.swift, UnifiedReaderRoute.swift, AppJournalWarmup.swift, ReaderFinishedHost.swift | Replaced both slots and installed effects, Journal data and Finished overlay |
| YabaiApp | LibraryRoute.swift, LibraryBookPageHost.swift, LibrarySceneStorage.swift, LibraryScreenBinding.swift, LibrarySearchPanelHost.swift, LibraryTopBar.swift | Library actions, book and selection sheets, mode transitions, restoration, filters, bars |
| YabaiAppTests | `YabaiKit/Tests/YabaiAppTests/AppListsHostsTests.swift` | New graph tests |
| Reviews | `reviews/app-lists-hosts-swift.md` | This report |

### Feature changes and access

| File | Host requirement and access |
|---|---|
| FeatureLibrary/LibraryBookPage+Views.swift | Added package `init(state:nestedSheet:)` so the book sheet, including a book above Downloads, can present Add to list. Kept the public initializer. |
| FeatureLibrary/LibraryItemActionContext.swift | Public `listsContaining` and its initializer argument are now `@MainActor @Sendable`. The book view synchronously reads the latest graph-owned memberships. |
| FeatureLibrary/LibraryScreenState.swift | Added package `LibraryScreenInput.filterListMode`, `addingToList` and `LibraryScreenCallbacks.onCancelAdding`. |
| FeatureLibrary/LibraryTopBarControls+Views.swift | Supplied the missing Adding to “…” title and cancel action for selection in a list mode. No access change. |
| FeatureLibrary/LibraryFilterSheetHost.swift | Exposed the existing adapter, `init(screen:dialog:)` and `body` at package scope for the filter sheet slot. Pass the current list mode at construction and update, retaining the existing facet and cover work. |
| FeatureLibrary/LibraryFilterSheet+Views.swift | Internal dialog initializer to present Save as list inside New smart list. Hide ordinary Save and its hint when the picks are empty, matching LibraryScreen.kt. |
| FeatureLists/AddToListSheet.swift | Added package `dialog` slot for New list within the content-height sheet. |
| FeatureLists/ListsScreen+Views.swift | Public `ListsSelectionActions.init(state:title:)` accepts an optional title, including “Select lists” at zero. |
| FeatureLists/UserListPage+Views.swift | Public `UserListBookSelectionActions.init(state:canSelectAll:onMoveToTop:onRemove:)` accepts the bar's Select all condition. |
| FeatureJournal/JournalFinishedScreen.swift | Public `View.journalFinishedSheet` accepts an optional `dialog` presented inside the Finished sheet. |

The extended public view APIs have defaults for existing callers. No further feature changes.

## 2. Kotlin coverage and handoffs

The files are under `app/src/main/java/com/example/unifiedreader/`. The app column names YabaiApp declarations. AC means AppCore and FL means FeatureLists. The latter two contain the existing logic or views called by this slice.

| Kotlin file | Declarations | Swift destination |
|---|---|---|
| ListsRoute.kt | ListsRoute | `ListHosts.update` and `AppListEffects` drive AC ListsRoute.update/disappear and ListsPresentation. `ListsTab` mounts FL ListsScreen and WhatListsShowsSheet. `ListPageHost` pushes UserListPage, SmartListEditor or UserListEditor. |
| ″ | openBook, editList, addBooks | AC ListsRoute.openBook, AppListLibraryModes.editList/addBooks. ListHosts supplies owner selection, source and series navigation and LibraryRoute.requestBook. |
| ″ | ListsTopBar | AC ListsTopBar.mode, save and cancelEditing. ListsTab, ListPageHost, FL toolbar items and ListSelection replace the Compose bar. Native Back and the filter back action handle the stack. |
| ″ | rememberListCover | ListHosts.cover uses VisibleResolvedLibraryCover with the owner's URL and cache callbacks. |
| ″ | openBookFromList | AC AppListsViewModel.openBookFromList → graph.owner.onListItemSelected, including the list's ordered IDs. |
| ″ | connectedListServers, newListServers, smartListSources, magicShelfServers, tagKindOf | AC source helpers and ListsPresentation, FL destinations and sorting lookup. The editor and list facets read graph.tags.sortings. |
| ″ | NewListMenuButton, ListsMoreMenuButton | FL ListsToolbarItems → bar.newList, newSmart, requestImport, whatShows and selectSeveral. |
| ″ | ListPageMoreButton | FL UserListPageToolbarItems → bar.menu and bar.synchronize with the retained page. |
| ″ | ListBooksSelectionBar, change | FL UserListBookSelectionActions → bar.canSelectAllBooks and changeBooks. Pass current catalog for Undo. |
| ″ | ListsSelectionBar | FL ListsSelectionActions → ListsScreenState and AC bar.pinSelection/hideSelection, including inverse toast actions. |
| AppListLibraryModes.kt | startListLibraryMode, endListLibraryMode, listFor, listFilterMode, finishAddingBooks | AC AppListLibraryModes. LibraryRoute.listInput, applyFilters, doneAddingBooks and cancelAdding supply selection, transient picks, Done and return navigation. |
| ″ | withSeriesIssues, ReadableItem.seriesContainerId, AddingChange, addingChange | Existing FL ListLibraryModes via AC finishAddingBooks. Pass picked and shown separately. |
| ″ | addBooksSource, takesBooksByHand, changesInFilters | AC addBooksSource and FL UserList eligibility used by the page menu and modes. |
| ″ | SmartListSourceDialog | SmartSourceDialog with FL SmartListSourceChoice, scene-stored choice and AC pickSmartSource. |
| ″ | RenameListDialog, renameList, DeleteListDialog | FL UserListPageState and UserListPage confirmations → AC ListsRoute.rename/delete and AppListsViewModel.renameList. Editor deletion uses deleteFromEditor. |
| ″ | changeListBooks | AC AppListsViewModel.changeListBooks through ListsTopBar. FL changingBooks and AC restoreDraft own the write and Undo. |
| AddToListHost.kt | AddToListHost, rememberShelfFailureToast | AddPresentation, ListHosts.presentAdd/updateAdd, AddToListPresenter → AC AddToListHost and shelfFailureToast, FL AddToListSheet and NewListDialog. |
| AppBookPageLists.kt | rememberBookListMemberships | LibraryRoute.itemActions binds AC AppListsViewModel.memberships. Reads the current optional catalog at invocation. |
| AppCblImport.kt | rememberCblImport | ListsTab filesImportPicker → ListHosts.importOrder → AC importCbl, current library closure, openList and graph.toasts. |
| AppHomeReadingOrder.kt | rememberHomeReadingOrderCard | AppListEffects and LibraryRoute.refreshHomeOrder key AC homeReadingOrderCard by lists, items, progress and selected source. Publish to the shelves' action context. |
| AppListDownloads.kt | KeepListBooksDownloaded | AppListEffects and ListHosts.updateReader → AC AppListDownloads.update/stop and owner.onKeepDownloaded. |
| AppListFinished.kt | ListFinishedOverFinished | ListHosts.updateFinished and FinishedListPresenter bind the AC owner to JournalListFinishedDialog over ReaderFinishedHost. Save dismissal by item ID. |
| ″ | rememberJournalFinishedLists, byIdOf, FinishedList.toJournal | JournalHost supplies AC journalFinishedLists using the FL conversions and shared or restricted item map. |
| ″ | rememberJournalListCover | ListHosts.journalCover uses the same loader, ShelfRow variant and full width. |
| AppReaderListContextSaver.kt | KeepReaderListContext, ReaderListContextSaver | ListHosts.updateReader, readerData and restoreScene in AppListFinished and ListsScene. AC AppReaderListContextSaver owns the string sequence and restore guard. |
| AppSmartListSave.kt | SaveFiltersAsListDialog, MagicShelfLine | SaveFiltersDialog and ListNameDialog use AC saveFiltersChoice/saveFiltersAsList and FL server options. NewSmart returns to the list. Ordinary save offers Open. |
| ″ | forMagicShelf, smartSpecFromFilters | FL ListRules.forMagicShelf, FL smartSpecFromFilters and AC source-aware overload through the save and Change filters paths. |
| AppListsCatalogData.kt | rememberListsCatalogData | AppListEffects keys a cancellable refreshCatalog task by catalogInputs during Library and Lists visits. AC initialCatalog supplies the synchronous fallback on Lists. |
| ″ | ListsCatalogData.isFor, ListsCatalogInputs.isSameAs, catalogData | Existing AC data identity and builder used by that refresh. No duplicate builder. |

### Handoffs by slice

| Source | Filled here |
|---|---|
| 37 → 38, 45 | Reused the production graph's eagerly observed lists, device and server stores, source adapters, list-mode actions, ordered reader selection, restoration and connectivity-aware download enqueue. No second subscriptions or new dependency wiring. Live-server acceptance remains separate. |
| 37 → 46 → 65 | AppListEffects observes model publications independently of app state. The retained route handles Recent, server refresh, missing pages, mirror map and queued requests. The shell cancels catalog and home computations on key changes and stops pending work on exit. Scene storage covers the overview route, grid, editor snapshots, New list and source choice, Library Add to list IDs and nested New, reader strings and dismissal of the finished list. |
| 46 tab and search | UnifiedReaderScaffold uses ListsTab and ListsSearchResults in the two former ListsSlot builders. AppTabBar binds Lists search to the same route's searchQuery. Leaving or opening a result clears the search. Line 46 already completed the unrelated sync-settings projection and SourceListOrderTest case 3. |
| 46 book page and Library selection | LibraryScreenBinding now supplies `onAddToList` for item actions and the originating book page, `listsContaining`, `onOpenList` and `onAddSelectionToList`. A menu or selection presents at the root. A book keeps its own presenter with Back. LibraryBookPageHost also handles the book reached through Downloads. |
| 46 Library modes | `onSelectableItemsChanged`, `onCancelAdding`, the selection bars and temporary filter callbacks feed AC modes. `ListAddingSession` owns the scaffold-only effects of waiting for the requested library, ending the mode on departure and seeding existing picks once per nonempty browse context. The same rules run for paging updates and pending series. |
| 46 smart save | `onSaveFiltersAsList` presents ordinary Save as list after the panel closes. The New smart list primary action presents within the panel. Change filters uses AC Save changes or Discard. Library, search and book-page filter edits avoid persisting temporary picks. |
| 46 outside Lists | `readingOrderCard` gets Read/Continue and open-list actions. Reader selection and restoration go through graph.owner. JournalHost fills `finishedLists` and `listCover`. ReaderFinishedHost presents the list over Finished. The graph's toast actions supply failure, Open and Undo. |
| 59 overview and search | ListsScreenState shares the route, catalog, underWay, items and choices. AC actions cover filter, place, open list/book, continue, pin, hide, edit, selection and What Lists shows. ListHosts wraps navigation to leave search. Both views use native insets and the kit cover loader. |
| 59 page and actions | ListsPresentation.page supplies selectability and opening, editing, adding and selection. ListPageHost supplies order, Hide finished, keep-downloaded text and switch, shared item menu, imported-file deletion, rename, delete, scroll and selection bars. ListHosts.openFilters/updateFilters supply the list's panels, narrowing, facets, tags, titles and counts. Clear affects only the page. |
| 59 editors and sheets | Retain and update manual and smart owners with entry maps, server choices, shelf names, progress, availability and tags. Use editor toolbar Save/Done, Cancel and Delete. Bind WhatListsShowsState to showing and Show again, AddToListState to the eligible destinations, and NewListDialogState to the appropriate local/server choices. |

## 3. Tests

Six Kotlin unit cases across the named files. Line 37 already ported AppListLibraryModesTest (4/4 in FeatureListsTests) and AppListsCatalogDataTest (2/2 in AppCoreTests). No duplicates, omissions or instrumentation cases in this scope. The filters below cover changed targets only, plus the UI source rules.

Added **15 Swift Testing cases** in AppListsHostsTests using the existing withFrame harness, temporary directories, isolated preferences and in-memory Keychain. No live server was required.

| Case | Check |
|---|---|
| deviceListOpensPushedPageAndEditorRestores | Device store → overview → page, retained and restored manual draft, save and Back |
| searchIsScopedToListsAndOpensTheMatch | Cyrillic query excludes the other list and opens the match in Lists |
| bookPageAddMembershipRemoveAndUndo | Create, imported book's Add action, nested New restoration, sheet toggle, live membership, open, removal, toast and Undo |
| libraryFiltersSavePicksAndOfferOpen | Store format, genre and source, then follow the Open toast |
| leavingBookSavesContextForFirstReaderOfRestoredScene | Open a real imported book from a list, leave, recreate the frame and restore list ID, title and ordered book IDs |
| keepDownloadedQueuesNextThreeRemoteBooks | Supply four remote items to the effect, check the first three in the real persistent queue |
| cblPickerCreatesReadingOrderWithMissingIssue | Request Files, pass a temporary two-issue Salt.cbl to the URL handler, match against the remote catalog, check missing ID, order and toast |
| finishedRecordsOrderAndShowsItOverFinished | Complete a book from a list, check the overlaid card, dismissal and Journal record |
| selectionAddsToNewListAndAddingModeSeedsOnlyOnce | Library selection → New, existing membership, change picks, repeat update and Done |
| newSmartOpensFiltersThenRestoresLibraryAndChangeFiltersDiscards | New smart flow, previous picks and Discard |
| selectionPinUndoPreservesAnExistingPin | Only newly pinned lists are unpinned |
| ruleOnlySmartListKeepsItsEditorAcrossUpdates | Rule editor retention and persisted rename |
| localNarrowingDoesNotChangeTheLibrary | List-only panels, counts, Clear and dismissal |
| homeOrderFollowsFinishedBookAndOpensItsList | Next book and card callback in the shelves context |
| mountedEffectsTrackTheStoreWithoutAnotherAppStateUpdate | Mac NSHostingView observes an independent store write, page request and What Lists shows |

## 4. Deviations, questions and remaining checks

- Used the Compact layout with per-tab navigation, bottom search and system sheets. Omitted drawer, rail, wide or docked panels, tablet columns and expanded inline toolbar/search arrangements. Add to list uses the content detent. No Stump-specific changes.
- Reader context follows the Kotlin saver. Only the first reader of a restored scene can inherit it, for an item in the saved sequence and without a current context. An unrelated later open in the same scene does not revive it.
- **Plan wording.** Queue line 65 mentions Add to list from the reader. The requested Android hosts and phone brief expose book-page and Library selection actions. There is no separate standalone reader action in this scope. The reader receives list context, continuation and completion. Clarify the queue wording if a separate new reader command is intended.
- The home card receives an open-list callback. Both existing shelves views render the read action and book details without an extra dedicated list button. The graph test invokes the callback directly.
- iOS-only use in the new selection host is `toolbar(_:for: .tabBar)` and `navigationBarBackButtonHidden`. Reused the kit's internal Back gesture bridge, native tab search, dialog presenter, system sheet detents and Files importer. No new UIKit implementation.
- **Simulator** — build the unchanged Xcode app, check both Lists search exits, transitions into a page and editor, filtered Back and interactive edge swipe, toolbar visibility, selection replacement of the tab bar, nested New and Save dialogs, dynamic sheet height, Files cancellation and security-scoped URLs, Finished overlay and scene recreation.
- **Phone** — check navigation and selection through long paged libraries and series, live source eligibility, server refresh and failures, device and server writes with Undo, real downloads under connectivity changes, cover loading, reading order continuation, Finished and Journal after relaunch. The Mac tests exercise owners and the queue. They do not measure native presentation, file provider access or transfer completion.

## 5. Commands and final output

Inspected the scoped Kotlin, design references, plan, handoff reports and current sources with git status, git diff, rg, cat and sed. Ran `xcrun swift-format format --in-place` on the new Swift files. `git diff --check HEAD -- .` exited 0 without diagnostics. In `YabaiKit/Sources/YabaiApp` the following syntax check passed. It does not type-check the iOS SDK branches or link the app.

```sh
xcrun --sdk iphoneos swiftc -frontend -parse -sdk "$(xcrun --sdk iphoneos --show-sdk-path)" -target arm64-apple-ios26.0 *.swift
```

An intermediate SwiftUI expression exceeded the compiler's type-check budget. Split the modifier chain and grouped scene fields into one key. An intermediate parallel run passed all 15 new cases but timed out in the existing `stop(graph)` wait of `releasingGraphDropsDownloadAndReaderDependencies`. Serialized the new suite to limit concurrent database startup. The existing test then passed in 3.676 seconds without changes to its assertions or timeout.

The four target filters and the three source-rule suites below exited 0. FeatureLibrary's two existing iPhone-only lazy-grid probes were skipped on macOS. No source warnings from the changed code. SwiftPM still emitted the existing dependency manifest warning `ZIPFoundation/Package.swift:24:58: 'v4' is deprecated: watchOS 9.0 is the oldest supported version`. The dependency and diagnostic settings are unchanged. No full suite or xcodebuild run.

```text
scripts/kit-test.sh --disable-automatic-resolution --filter YabaiAppTests
✔ Test finishedRecordsOrderAndShowsItOverFinished() passed after 0.077 seconds.
✔ Suite AppListsHostsTests passed after 6.277 seconds.
✔ Test run with 75 tests in 13 suites passed after 6.277 seconds.

scripts/kit-test.sh --disable-automatic-resolution --filter FeatureLibraryTests
✔ Test long_title_marquee_settles_after_its_pass() passed after 5.794 seconds.
✔ Suite LibraryCoverActionCardMarqueeTest passed after 5.800 seconds.
✔ Test run with 366 tests in 68 suites passed after 5.801 seconds.

scripts/kit-test.sh --disable-automatic-resolution --filter FeatureListsTests
✔ Test "stored STUMP list entries and source choices are ignored and retained" passed after 1.170 seconds.
✔ Suite FeatureListsAddedTests passed after 1.171 seconds.
✔ Test run with 106 tests in 21 suites passed after 1.171 seconds.

scripts/kit-test.sh --disable-automatic-resolution --filter FeatureJournalTests
✔ Test addedReadingAndShelfRenders() passed after 7.282 seconds.
✔ Suite JournalScreenRendersAddedTest passed after 7.284 seconds.
✔ Test run with 137 tests in 15 suites passed after 7.285 seconds.

scripts/kit-test.sh --disable-automatic-resolution --filter 'AppLayoutRuleTest|DesignSystemRuleTest|FeatureMaterialImportRuleTest'
✔ Test "no literal corner radii in screen code" passed after 1.797 seconds.
✔ Suite DesignSystemRuleTest passed after 1.798 seconds.
✔ Test run with 9 tests in 3 suites passed after 1.798 seconds.
```

## 6. Proposed IOS_PORT_PLAN.md update

Mark line 65 implemented for the phone, pending review, outside-sandbox suite, simulator build and device checks. Replace the line 46 placeholder note with the live Lists tab and search, pushed list and editors, book and selection Add to list, filters and smart save, CBL Files import, reading-order card, downloads, Finished, Journal and reader context. Record 15 added graph tests and the existing six Kotlin cases from line 37. Link this report. Retain the earlier design follow-ups. No new design tokens or project changes are needed.
