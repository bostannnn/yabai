# Slice 37 — Lists integration

Implemented the non-view work from all 12 files in survey §31. The final offline filters passed. The app still needs its state owner, dependency wiring and SwiftUI hosts. An intermittent line 36 RAR test failure is recorded in §5.

## 1. Files and ownership

Paths below are relative to `ios/YabaiKit/` unless stated otherwise.

| Change | Files |
|---|---|
| New in `Sources/AppCore/` | `AppListsModule.swift`, `AppServerLists.swift`, `AppListDrafts.swift`, `AppListsCatalogData.swift`, `AppListLibraryModes.swift`, `AppSmartListSave.swift`, `ListsRoute.swift`, `ListsPresentation.swift`, `ListsTopBar.swift`, `AddToListHost.swift`, `AppCblImport.swift`, `AppHomeReadingOrder.swift`, `AppListDownloads.swift`, `AppListFinished.swift`, `AppReaderListContextSaver.swift` |
| Changed in `Sources/AppCore/` | `AppUiState.swift` adds internal progress and availability identity tokens |
| New in `Sources/FeatureLists/` | `ListLibraryModes.swift`, `ListDestinations.swift`, `ListCatalogBooks.swift`, `ListPageFilters.swift`, `ListPageMenu.swift` |
| Changed in `Sources/FeatureLists/` | `ListsScreen.swift` makes the ten existing action closures and their initializer arguments main-actor isolated. `UserListPageState.swift` delegates its existing menu to the shared page rule. |
| New in `Tests/AppCoreTests/` | `AppListsCatalogDataTest.swift`, `SourceListOrderTest.swift`, `AppListsTestSupport.swift`, `AppListsAddedTest.swift`, `AppListHostsAddedTest.swift`, `ListsRouteAddedTest.swift` |
| Changed in `Tests/AppCoreTests/` | `AppConnectionStateTest.swift` |
| New in `Tests/FeatureListsTests/` | `AppListLibraryModesTest.swift` |
| Manifest and report | `Package.swift` and `ios/reviews/app-lists-swift.md` |

Only two edges were added, `AppCore → FeatureLists` for the stores, rules and owners and `AppCore → FeatureJournal` for `JournalFinishedList`. No other manifest edits, new packages or access promotions of existing members. The callback isolation change lets the existing screen owner deliver a tap synchronously, including reading selection before it clears. Existing callers in this package compile. No new iOS-only APIs. The Foundation security-scoped URL calls compile on the Mac.

**Split.** `AppListsModule.swift` (173 lines) owns observed state, preference and simple writes and the public entry points. `AppListDrafts.swift` (126) captures the inputs at the tap and sequences creation, edits and restoration. `AppServerLists.swift` (93) owns refresh, server changes, failure handling and the independent mirror. The route has separate destination/effect (198), presentation (80) and bar (125) files. The app target gets no logic in this slice.

## 2. Kotlin coverage

The file names below are in `app/src/main/java/com/example/unifiedreader/`. Swift locations are in AppCore unless prefixed with FL for FeatureLists. The final column includes the remaining view work for line 46.

| Kotlin file and declaration | Swift owner and behavior | Remaining host work |
|---|---|---|
| AppListsModule.kt · AppListsModule, provideUserListStore, provideListPreferencesStore | Hilt construction deferred to line 45. Existing FL Room stores and DAOs | Supply singletons |
| provideServerListStores | AppListsModule · provideServerListStores flattens the source map in declaration order, keeping the supplied order within each source | Line 45 calls it |
| AppListsViewModel · routeState, catalog, catalogData, keepDownloadedAsked | AppListsViewModel retains the route, last visible item map, shared catalog and run-long requested IDs | Retain for the app lifetime |
| lists, shelves, preferences, choices, finishedLists | AppListsViewModel.observeLists and collect | Start once, see §4 |
| setPinned, setHidden, markPageOpened, setPlaceChoice, setShowing, recordFinished | Same methods on AppListsViewModel, through its device writer | Bind preference changes and Recent |
| refreshShelves, refreshList, quietly, keepsRuledLists | AppListsViewModel and AppServerLists. Reads keep the last copy on ordinary failure. Store owns cooldown | Page effects in ListsRoute |
| setInList, mirrorWantToRead, onServer | AppListsViewModel.setInList and AppServerLists.mirrorWantToRead/changeServer. Server writes go to the matching store. Local Want to read uses the retained catalog and FL wantToReadSeriesChange | Supply failure toast |
| createList, createSmartList, saveSmartDraft, createServerList | AppListsViewModel delegates to AppListDrafts and AppServerLists. Create ruled → set order → callback. Updating a ruled shelf sets order before updating rules | Bind Done/Create |
| setOrder, setHideFinished, setKeepNextDownloaded, markOpened | AppListsViewModel routes the first two by store, the latter two to the device store. markOpened records reading activity separately from markPageOpened | Bind switches and order |
| applyDraft, restoreDraft, deleteList | AppListDrafts and AppListsViewModel. Local details → order → removals if present → reorder. Server rename → removals → set order or reorder. Undo re-adds before restoring order. Mirror removals and re-adds when applicable | Bind editor and Undo |
| AppListsCatalogData.kt · ListsCatalogData, isFor, ListsCatalogInputs, isSameAs, catalogData | Names retained. FL ListCatalogBooks builds listItemsById from all shelves, resolves smart books, Stalled and connected shelf conversions | Share across destinations |
| rememberListsCatalogData | AppListsViewModel.catalogInputs, initialCatalog, refreshCatalog, catalogData | Lists uses the synchronous fallback. Library reads the optional value. Key the refresh task by inputs and cancel on replacement. |
| AppListLibraryModes.kt · startListLibraryMode, endListLibraryMode, listFor, listFilterMode, finishAddingBooks | AppListLibraryModes with ListLibraryActions. Install filters before navigation, restore previous picks on exit, snapshot before device store lookup, add before remove, return to Lists as requested | Bind library selection and LibraryFilterListMode actions |
| withSeriesIssues, ReadableItem.seriesContainerId, AddingChange, addingChange | FL ListLibraryModes. Group by existing seriesGroupKey and CoreModel.seriesContainerId, sort each group in canonical issue order. Only deduplicate when expanding. Removal uses unexpanded picks. | None |
| addBooksSource, takesBooksByHand, changesInFilters | AppCore.addBooksSource reads the selected source. FL UserList properties own eligibility. | Use page and mode actions |
| SmartListSourceDialog | FL SmartListSourceChoice picks the first source, retains a choice and guards Next. ListsPresentation.sources and AppListLibraryModes.pickSmartSource open NewSmart with empty filters. | Draw source rows, save picked source, dismiss via route flag |
| RenameListDialog, renameList | Existing FL UserListPageState.startRename/rename and UserListPage control description visibility, nonblank guard and trim. ListsTopBar.synchronize consumes the request. ListsRoute.rename → AppListsViewModel.renameList chooses smart or manual draft | Bind onRename |
| DeleteListDialog | Existing FL UserListPage confirmation uses the server name when present. ListsTopBar.synchronize and ListsRoute.delete close, delete, go back | Bind onDelete, retain confirmation |
| changeListBooks | FL UserList.changingBooks and AppListsViewModel.changeListBooks keep pick order within the original list, switch a move to Custom, return restoration closure using original catalog | Toast Undo |
| AppSmartListSave.kt · SaveFiltersAsListDialog, MagicShelfLine | AppSmartListSave · saveFiltersChoice/saveFiltersAsList and FL SaveFiltersChoice. Require capability, store and fitting rules. Dismiss before writing DateAdded. Creation callback wins over Saved to Lists / Open toast. | Supply NewListDialog title, subtitle, device line and callbacks. NewSmart creation should end its mode and open the ID. |
| forMagicShelf, smartSpecFromFilters | FL ListRules.forMagicShelf removes only top-level Source. FL smartSpecFromFilters expands place/time tags and retains picks. AppCore overload supplies selectedSource/sourceItems. | None |
| ListsRoute.kt · ListsRoute | ListsRoute.update/disappear, ListsPresentation.content and ListsRoute.actions. Retain the catalog, update mirror map, refresh on connected-set change, track loaded state, missing pages, Recent, selectable IDs, open snapshot, queued actions and picker requests. Smart editor precedes matching manual draft, page, then overview. | Observe inputs and route, run update on changes, mount the selected pushed page/editor or tab, call disappear on exit, use canGoBack/back and bind scrolled |
| ListsRoute · openBook, editList, addBooks | ListsRoute.openBook ignores missing items and dispatches collection containers to onOpenSeries. AppListLibraryModes.editList/addBooks choose saved filters, rule editor, manual editor or adding mode. | Supply series and book-page navigation |
| ListsRoute · SmartListEditor, UserListEditor, UserListPage branches | ListsPresentation.smartEditor/manualEditor/page/downloadLine, ListsRoute.deleteFromEditor. FL smartShelfNames, canDeleteInEditor, canMoveBooks, downloadLine and UserListPageState.filterFacets | Retain/update line 59 owners, supply tags, cover, item menu and delete-import callbacks. Use page.listItems, filterPanels, narrowing, filterFacets, shown/total counts and libraryTitlesById in LibraryFilterSheet. Return changes or empty filters through setNarrowing. |
| ListsRoute · ListsScreen, WhatListsShowsSheet, NewListDialog, import, source pick, rename and delete | ListsPresentation.catalog, underWay only on All with blank search, newServers, ListsRoute.actions/showAgain/create, setShowing and route flags. Creation opens the returned ID. | Pass the same route to ListsScreenState, bind search, choices, grid, sheets, picker and dismissal flags |
| ListsTopBar | ListsTopBar.mode, selectionTitle, save and cancelEditing. Includes editor titles, enabled state and order of clearing each draft | Install the iPhone toolbar and selection bars. Use tab search and native back. Drawer and glass layout are view-only. |
| rememberListCover | Pure view adapter to line 59 libraryListCover and the existing library loader | Provide line 31 URL/cache callbacks |
| openBookFromList | AppHomeReadingOrder · AppListsViewModel.openBookFromList and AppReaderCoordinator.listItemSelection. Mark user, Want to read or smart lists opened. Custom order carries sorted entry IDs. | Supply reader callbacks |
| connectedListServers, smartListSources | ListsRoute.swift uses rail order and stored sessions. List servers require reading lists or shelves. Smart sources append Local last. | None |
| newListServers, magicShelfServers, tagKindOf | FL ListDestinations and ListLibraryModes. Reuse NewListServer factories, store eligibility and the first non-theme kind in the ordered sorting map | Pass AppLibraryTags sortings to the editor and facets |
| NewListMenuButton, ListsMoreMenuButton | ListsTopBar.newSmart/newList/requestImport/whatShows/selectSeveral | Existing ListsToolbarItems draws menus and handles expansion |
| ListPageMoreButton | ListsTopBar.menu/synchronize and FL listPageMenu shared with UserListPageState.menu. Matching snapshot gates list actions. Pin and Hide remain available during loading. | Pass actions to UserListPageToolbarItems and synchronize retained page on route changes |
| ListBooksSelectionBar, change | ListsTopBar.canSelectAllBooks/changeBooks plus FL page selection and selectAll. Remove or move ends selection and toasts a singular/plural count with Undo. | Bind UserListBookSelectionActions, including the select-all visibility condition |
| ListsSelectionBar | ListsRoute.actions → ListsTopBar.pinSelection/hideSelection. Read IDs across places in selection order, exclude already pinned IDs only for Pin, clear selection, write, toast with inverse action. | Bind ListsSelectionActions, Close and Select all via ListsScreenState |
| AddToListHost.kt · AddToListHost, rememberShelfFailureToast | AddToListHost.update/setInList/create, FL AddToListChoices, shelfFailureToast. Refresh on eligible source changes, exclude containers and mixed sources from server choices, keep the Want to read note for any eligible item. | Bind AddToListSheet, NewListDialog, save isNewListOpen, supply Back and dismissal |
| AppBookPageLists.kt · rememberBookListMemberships | AppListsCatalogData · memberships reads the latest optional catalog inside the callback, stored plus connected lists | Run background catalog refresh on library visits |
| AppCblImport.kt · rememberCblImport | AppCblImport · importCbl, readOrder, matchedOrder. Match, create locally, open ID then show FL CblImport.summary. Invalid files use the Kotlin error. | Allow any file and pass URL, current items closure, toast and route.openList |
| AppHomeReadingOrder.kt · rememberHomeReadingOrderCard | AppHomeReadingOrder · homeReadingOrderCard/home. Skip mapping if no order ever opened. FL homeReadingOrder determines the card. Read/Continue follows fraction. | Retain result and key task by lists, items, progress, selected source. Bind onOpenList. |
| AppListDownloads.kt · KeepListBooksDownloaded | AppListDownloads.update/stop, FL booksToKeepDownloaded and AppRemoteDownloadController.keepDownloadedAction for line 36 batch enqueue | Drive on lists, items, progress and availability changes, stop on exit |
| AppListFinished.kt · ListFinishedOverFinished | Same-named owner checks context, waits for kept lists, applies alreadyKeeps/isReadToTheEnd/toFinishedList, records once and supports Done or delete while still present | Show JournalListFinishedDialog over Finished and save dismissal per book |
| rememberJournalFinishedLists, byIdOf, toJournal | AppListsViewModel.journalFinishedLists, FL Array.byIdOf, FinishedList.toJournal. Use shared map or only wanted IDs, preserving book order and skipping missing covers. | Bind journal panel |
| rememberJournalListCover | Pure view adapter | Use the library loader, ShelfRow variant and full width |
| AppReaderListContextSaver.kt · KeepReaderListContext, ReaderListContextSaver | AppReaderListContextSaver.update/save/init and AppUiState.restoreReaderListContext. Save list ID, title, then ordered item IDs. Fewer than two strings means no context. Only the first reader can restore, and restoration requires membership and no current context. | Persist only strings with scene state, drive on context/item/reading changes |

## 3. Tests

The four Kotlin files contain 15 tests (4 + 2 + 3 + 6). Eleven are in this brief, including two partial ports completed here. Nine new Swift test methods carry Kotlin cases and two existing methods gained the deferred assertions. No slice 37 case was skipped or needs real server code. No Android fixtures were generated.

| Kotlin suite | Port and mechanism |
|---|---|
| AppListLibraryModesTest | 4/4 in FeatureListsTests. Preserve the Akira issues, unrelated series, EPUB, pick order, rule fields, fit and unpicked/hidden books. Swift throws for invalid series keys and uses #require for the group key. |
| AppListsCatalogDataTest | 2/2 in AppCoreTests. Recreate sharedTest.sampleItem as a value with its remote library and ID. Compare the full ReadableItem value for assertSame. Copy the state to retain input identities, rebuild the connected set and assign a fresh equal items array for the negative case. |
| SourceListOrderTest | 1 and 2 of 3 in AppCoreTests, including disconnected and default ordering and reversed destinations. Test 3, “sync status server groups follow the rail without changing their contents”, belongs to line 46 with UnifiedReaderScaffold.kt:843. There is no Swift toSyncSettingsUiState yet. |
| AppConnectionStateTest | Added the missing smart and connected list checks to 4, local-only smart sources to 5, all of 6 with literal descriptions and input order. Tests 1–3 and prior assertions retained. The suite now covers 6/6. |

**16 added Swift tests** have names starting with `added`. AppListsAddedTest (7) covers initial values, five arrivals, store order, catalog reuse/invalidation and memberships, delayed pin before hide/open, both cancellation errors and failure copy, last issue mirroring, per-run download requests, real .cbl URL → GRDB including local CBZ and invalid input, and reader save/restore. AppListHostsAddedTest (5) covers adding, Change filters save/discard and New smart cancel, local versus magic-shelf creation, page refresh and selective pin Undo, home reader opening and a single journal finish. ListsRouteAddedTest (3) covers the missing-page delay, server removal and Undo sequence and Add to list eligibility/refresh. FeatureLists adds one literal UTF-16 and duplicate-pick case. App tests use real in-memory RoomUserListStore over GRDB, controllable preferences, server stores and a mirror double. No production service was contacted.

## 4. Mappings, differences and questions

- **Refactor and removal.** The 2,138-line survey predates R. The same 12 files remain the app integration boundary. The combined provider now receives a keyed map. Kavita supplies reading lists then collections and Grimmory supplies magic shelves then shelves. The former app Want-to-read binding belongs to the source module. No Stump branch remains in these Kotlin files and no Stump Swift was added. Existing unknown-source filtering stays with storage. RemoteSourceLibraryLists from line 35 carries the library cache and page-cache controller only. None of these 12 files calls it, so it remains on the source lifecycle path.
- **No server names in AppCore.** Use SourceType.allCases for assembly, ordered sessions and READING_LISTS/SERVER_SHELVES for visibility, newListKind and existing readingList/shelf factories for wording, SERVER_COLLECTIONS and isSeriesContainer for navigation, and generic series grouping for expansion. SMART_SHELVES plus a ruled store control the smart editor and magic-shelf option. SERVER_SHELVES gates shelf names. WANT_TO_READ and displayName supply the note. The injected mirror provides source and series IDs. ServerListStores routes by source and kind. Existing FL CollectionSeries owns collection materialization.
- **Concurrency.** The Kotlin body has five Eagerly stateIn calls, despite the brief counting four and an older class comment describing a timeout. The code wins. Lists start empty, preferences empty, choices default, shelves and finished lists nil. Run observeLists once on the caller's TaskScope. Independent child collectors retain their last value on termination and check cancellation on the main actor before publication. No constructor launches work. Local and preference writes share a SerialWriter. Server mutations and mirroring each have a separate writer so local changes can complete independently. The server writer serializes even changes to different server stores, which can delay a second change during a slow request. Refreshes are independent. Server changes handle CancellationError and URLError.cancelled as cancellation and check the surrounding task before reporting other failures. Silent refresh ignores ordinary failure. Mirror text uses the lists error payload or localized description and the Kotlin fallback if absent.
- **Effects.** Route state, mode/filter navigation, mirror decisions, selection, Undo setup and dismissals happen synchronously on the main actor. Only the missing-page effect waits 500 ms after both tables load. Downloads cancel a replaced one-second debounce, compute off-main and register fresh IDs before enqueue. The home card preserves synchronous main-thread taps and uses the caller's scope for a non-main callback. Finished-list creation is keyed by list, kept rows and book as in Kotlin.
- **Identity.** Store arrays compare live storage. AppUiState uses line 33's items token and two analogous internal tokens for progress and availability, excluded from equality and hashing. Reassigning an equal map or set can cause an extra pass because Swift value types lack Kotlin reference identity. The screen retains the last catalog until the keyed background pass completes. Only the first missing Lists result is computed synchronously.
- **File mapping.** The picker hands off an optional URL. Nil does nothing. Start security-scoped access before reading and defer stop after a successful start. Ordinary local URLs remain readable when start returns false. Read all bytes, decode UTF-8 with replacement, use the filename before its last dot or Reading order, reuse parseCbl/matchCbl on the concurrent executor, and check cancellation before creating or toasting. The file test used a local temporary URL. A Files-provider security grant and scene restoration on a device remain unverified.
- **Questions for integration.** The existing line 59 selection controls always draw Select all for books and show “0 selected” for empty list selection. The Kotlin bar hides Select all when all books are picked and says “Select lists” on empty list selection. The new bar exposes canSelectAllBooks and selectionTitle for the line 46 host. No SwiftUI drawing changes were made. As on Android, removing a selection from Want to read uses the last visible catalog, and Change filters ends immediately even if the later write fails.

## 5. Commands and final output

Ran from `ios/`. Swift Testing's final lines for the two offline commands follow. No full-suite, simulator or Android run. No warnings in AppCore, FeatureLists or their tests. The dependency manifest for ZIPFoundation warns about watchOS v4. The initial cold build also showed unrelated DataGrimmoryTests warnings.

```text
scripts/kit-test.sh --disable-automatic-resolution --filter AppCoreTests
✔ Test addedPendingPageOffersPreferencesThenClosesOnlyIfStillMissing() passed after 0.779 seconds.
✔ Suite ListsRouteAddedTest passed after 0.780 seconds.
✔ Test run with 483 tests in 75 suites passed after 0.781 seconds.

scripts/kit-test.sh --disable-automatic-resolution --filter FeatureListsTests
✔ Suite FeatureListsAddedTests passed after 0.465 seconds.
✔ Test run with 106 tests in 21 suites passed after 0.465 seconds.

git diff --check
(no output)
```

Two earlier AppCore runs failed only at `DownloadedRemoteComicPageSourceTest.swift:170`, `addedInvalidationClearsEntriesAndSolidExtractionButPreservesDownload` (`current != old`). The identical final rerun passed with no intervening edits. Cause unverified. No reader archive code or test was changed. The AppCore filter also reports three pre-existing skipped Android content-URI cache tests (non-clear trim, clear-all trim and downloaded comic invalidation). No new skips.

## 6. Suggested port-plan entry and handoffs

Record line 37 as implemented, pending reviewer sign-off. AppCore owns the five eager observations, ordered writes, mirror, retained catalog, library modes, route effects, reader/journal integration, downloads and CBL URLs. FeatureLists owns pure rules. Add the two manifest edges and the identity and callback decisions above. Point to this report and note the intermittent RAR assertion for line 36 follow-up. No design-system change required.

| Line | Work remaining |
|---|---|
| 38 | Supply ListLibraryActions over current AppUiState, AppLibraryBrowseController, library navigation and top-level selection. Use AppReaderCoordinator.listItemSelection with update, scope, refresh and sync-failure closures. Apply restoreReaderListContext to current state. Provide AppRemoteDownloadController.keepDownloadedAction with the existing connectivity policy. |
| 43 | No named tests from this brief were set aside. Exercise the real source adapters, authentication, list persistence and reader/download integration when the production graph exists. |
| 45 | Construct shared user/preference DAOs and Room stores, ordered source stores and the source Want-to-read adapter. Call provideServerListStores, retain one AppListsViewModel and launch observeLists on the injected application scope. Keep providers construction-only. |
| 46 | Mount and retain the line 59 owners and line 37 effects as mapped in §2, including background refresh and cancellation, scene and dialog state, picker, tags, covers, toasts, Filters sheet, home, journal and selection controls. Port the scaffold sync-settings mapping and SourceListOrderTest case 3. |

The reviewer owns `../IOS_PORT_PLAN.md`. This slice did not edit it.
