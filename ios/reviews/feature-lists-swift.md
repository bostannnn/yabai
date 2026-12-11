# Slice 21 — FeatureLists logic

## 1. Files created or changed

- Created `YabaiKit/Sources/FeatureLists/`: 23 Swift files, listed in the mapping below.
- Created `YabaiKit/Tests/FeatureListsTests/`: the 14 Kotlin-named test files, `FakeServerListDao.swift`, `FakeShelfClient.swift`, `ListsTestSupport.swift`, and `FeatureListsAddedTests.swift` (18 files).
- `YabaiKit/Package.swift`: added only the `FeatureLists` library product, target, and test target. Target dependencies: `CoreModel`, `CoreDatabase`, `FeatureLibrary`, `DataRepository` (for `AsyncMutex`). Test dependencies: `FeatureLists`, `CoreDatabase`, GRDB. No resolution, pins, or other target definitions changed.
- `YabaiKit/Sources/CoreModel/ListRules.swift`: changed only `formEncode` and `formDecode` from private to public; implementations unchanged. The older filter persistence format uses the same Java form encoding as list rules.
- Created this report. Android, app integration, design system, signing, branches, and commits were not changed.

## 2. Kotlin coverage and declaration map

Source: this checkout's `feature/lists/src/main/java/com/example/unifiedreader/feature/lists/`; includes the R refactor. Swift destinations below are under `YabaiKit/Sources/FeatureLists/`. Data-class stored fields, defaults, equality, hashing and copy semantics are included with each model. Kotlin declaration groups sharing a destination occupy one row; no entry in these groups denotes an omitted declaration.

| Kotlin file and declarations | Swift destination / mapping |
|---|---|
| `UserListModels.kt`: `UserListKind`, `UserListOrder`, `label` | `UserListModels.swift`, raw-string enums with the Kotlin names |
| `UserListEntry`, all 12 fields | Same file, public value model; literal UTF-16 string equality/hash |
| `UserList`, all 15 fields; `isReadingOrder`, `isEditable`, `orders`, `isBuiltFromRules`, `contains` | Same file, public value model and extension |
| `ServerListRef`, `UserListDraft`; `isServerShelf`, `isOnServer` | Same file, public value models and extension |
| `ShelfOrders`, `RuleOrders`, `OwnOrders` | Same file, arrays returned by the corresponding `orders` switch branches |
| `UserListIds.WantToRead`, `.Stalled`, `.newId`; `ReadableItem.toUserListEntry`, `UserListEntry.asReadableItem`, `UserList.toDraft` | Same file; lowercase UUID text preserves Java's format |
| `UserListStore.kt`: `UserListStore`, every requirement | `UserListStore.swift`, Sendable protocol; default arguments use forwarding overloads |
| `RoomUserListStore`: `lists`, `finishedLists`, `createList`, `createSmartList`, `updateSmartList`, `updateDetails`, `setOrder`, `setHideFinished`, `setKeepNextDownloaded`, `addItems`, `removeItems`, `reorder`, `deleteList`, `markOpened`, `recordFinished`, `updateList` | Same file, generic over `UserListsDao`; exact read/write order preserved |
| `RoomUserListStore.io` | DAO async calls and consumer-owned concurrent flow tasks; no dispatcher abstraction |
| `wantToReadList`, `UserListEntity.toModel`, `UserListEntryEntity.toModel`, `FinishedListEntity.toModel`, `FinishedList.toEntity` | Same file; unknown source/format entries omitted, enum defaults preserved |
| `ReadableItem.toEntity`, `enumOrDefault` | Same file as `toListEntity` and inline raw-value enum initializers with the Kotlin fallbacks |
| `ServerShelves.kt`: `RemoteShelf`, `RemoteShelfContents`, `ServerShelf` | `ServerShelves.swift`; every field/default, including the dependent default for `ServerShelf.kind` |
| `ServerShelfClient`: `sourceType`, `isOrdered`, `kind`, `fetchShelves`, `createShelf`, `renameShelf`, `deleteShelf`, `setOnShelf`, `fetchItems`, `move`, `createRuled`, `updateRuled` | Same file; real extension defaults throw `ListsError.illegalState` for unsupported operations |
| `ServerShelfStore`: all properties and `refresh`, `createShelf`, `createRuled`, `updateRuled`, `rename`, `delete`, `setInShelf`, `removeFromShelf`, `reorder`, `refreshList`, `setOrder`, `setHideFinished` | Same file, public Sendable protocol and default-argument forwarding overloads |
| `ShelfRefreshCooldownMillis`; `RoomServerShelfStore` and all overrides | Same file; injected clock, `AsyncMutex`, locked timestamp storage |
| `refreshLock`, `lastRefreshAttemptAt`, `listRefreshedAt`, `changeShelf`, `updateLocal`, `io` | Same file; mutex and literal-key map; last helper becomes async DAO calls |
| `serverShelfId`, `serverListId`, `ServerShelf.toUserList`, `shelfChangeFailedMessage`, `initialShelfOrder` | Same file; exact IDs, model fields, exception-category-specific toast |
| `RemoteShelf.toEntity`, `ServerListEntity.toRemote`, `ServerListEntity.toModelOrNull`, `fullOrder` | Same file, internal/private helpers; unknown sources return nil |
| `ServerListStores.all`, `.forList`, `.forKind`, `.forNewList`, `.lists` | Same file; existential stores and combined flows |
| `ListPreferences.kt`: `ListPreference`, `isPinned`; `ListsKind`, `label`, `matches`; `ListsSort`, `label`, `heading`; `ListsView`; `ListsFinished`, `label`; `ListsPlaceChoice`, `ListsShowing`, `ListsChoices`, `placeChoice` | `ListPreferences.swift`; ordered maps/sets; saved Rows still resolves to Covers |
| `ListPreferencesStore`, `RoomListPreferencesStore`: `preferences`, `choices`, `setPinned`, `setHidden`, `markOpened`, `setPlaceChoice`, `setShowing`, `io` | Same file; `ListsPreferencesDao` protocol; separate setting writes remain separate |
| `HideOthersKey`, `HideEmptyKey`, `HideCollectionsKey`, `FinishedKey`, `decodeListsChoices`, nested `sources`, `enumOrNull` | Same file; keys and decoding retained, enum lookup inline |
| `FinishedLists.kt`: `FinishedList`, `isReadToTheEnd`, `toFinishedList`, `alreadyKeeps` | `FinishedLists.swift`; uses existing `CoreModel.JournalReadingSession` |
| `HomeReadingOrder.kt`: `HomeReadingOrder`, `overline`, `thenLine`, `homeReadingOrder` | `HomeReadingOrder.swift`; first maximum wins a last-read tie |
| `ListDownloads.kt`: `KeepDownloadedCount`, `nextToKeepDownloaded`, `booksToKeepDownloaded`, `keepDownloadedLine`, `titles` | `ListDownloads.swift`; source-neutral existing download helper |
| `WantToReadMirror.kt`: `ServerWantToRead` (`sourceType`, `seriesIdOf`, `add`, `remove`), `wantToReadSeriesChange` | `WantToReadMirror.swift`; narrow app-supplied protocol retained |
| `CollectionSeries.kt`: `KavitaSeriesIdPrefix`, `listItemsById` | `CollectionSeries.swift`; profile capability, existing grouping/container helpers; first book for book series |
| `CblImport.kt`: `CblReadingList`, `CblBook`, `CblImport`, `total`, `summary` | `CblImport.swift`, public value models |
| `parseCbl`, `matchCbl`, `agreement`, `placeholder`, `seriesKey`, `numberKey`, `xmlText`, `BookTag`, `Attribute`, `NameTag` | Same file; placeholder construction inline; regex token selection plus Foundation `XMLParser` text decoding, detailed below |
| `SmartLists.kt`: `SmartListSpec`, `SmartListLimits`, `SmartListFilter`, both `encode` functions, `decodeSmartListSpec`, `decodeSmartListFilter` | `SmartLists.swift`; current and legacy wire formats |
| `listRuleContext`, `smartListPool`, `smartListEntries`, `smartListRuleCounts`, `smartListEmptiedBy`, `withSmartBooks`, nullable `readingStatus` | Same file; last helper is internal `readingStatus(_:)` |
| `FilterLinePrefix`, `encodeValue`, `decodeValue`; nested `values`, `enums` | Same file; value codecs reuse newly public `CoreModel.formEncode/formDecode` |
| `UserListBooks.kt`: `UserListBook`, `isMissing`, `isFinished`, `StalledAfterMillis`, `sortedEntries`, `sortEntries`, `books`, `nextToRead`, `stalledList` | `UserListBooks.swift` |
| `UserListUnderWay`, `readingOrderUnderWay`, `orderedForScreen`, `bookCountLabel`, `tileCaption`, `bookListMemberships`, `summaryLine`, `sortTitle` | Same file; `sortTitle` inline as `primaryText ?? title` |
| `ListsBrowse.kt`: `ListsFilter.All/Yours/Server`, `key`, `fromKey`, `label`, `ServerRowLimit`, `RecentLimit`, `FoundBookLimit` | `ListsBrowse.swift`; enum associated value, computed optional `sourceType` for Swift callers |
| `ListsCatalog`: `own`, `server`, `preferences`, `showing`, `progressByItemId`, `servers`, `preference`, `isLeftOut`, `isFinished`, `openedAt`, `listsOf`, `visibleOf`, `places` | Same file, immutable Sendable class; existing `inRailOrder` |
| `isLeftOutBy`, `ListsServerRow`, `ListsOverview`, `overview`, nested `inRow`, `ListsGroup`, `ListsPlacePage`, `placePage`, `sortLists`, `ServerKinds`, `byName` | Same file; kinds inline; existing `AppLetterStripDefaults` reused |
| `ListsFoundBook`, `ListsSearchResult`, `search`, entry `matches`, `whereLine`, list `rowLine`, `yearsLabel`, `readFraction`, `placeCaption` | Same file; entry matching inline; literal-key grouping |
| `ListsCells.kt`: `ListsCell.Places/Tools/Card/Heading/Tile/Strip/Rows/Letter/Books/Folds/Hidden/NoMatch`, each `key`, `Rows.lineOf` | `ListsCells.swift`; associated-value cases; `lineOf` on the enum |
| `PlacedListsCell`, `buildListsCells`, nested `rows`, `lists`, `gapBefore`, `gapAfter` | Same file; `CGFloat` points and existing token-backed `AppLayout` |
| `ListsRouteState.kt`: `ListsRouteState`, all properties, `isEditing`, `openList`, `canGoBack`, `back`, `Saver` | `ListsRouteState.swift`; main-actor observable class, `save/restore` and Codable `Snapshot` |
| `gridState`, `ListLibraryMode.NewSmart/ChangeFilters/AddBooks`, `sourceType` and each case's fields | Same file; `ListsGridState` stores index/offset for the screen to bind; mode is a literal-string-aware enum |
| `SmartListEditor.kt`: `SmartListDraft`, `isNew`, `savedRules`, `canSave`, `spec`, `toSmartDraft`, `RuleSlot`, `withRule`, nested `put`, `sortLabel` | `SmartListEditor.swift`; public for line 59 |
| `SmartListEditorDefaults` | No non-size members exist in this checkout; its four sizes remain line 59's |
| `SmartListEditorParts.kt`: `phrase`, nested `joined`, `PhraseValueLimit`, `MatchRows`, `MatchStripCount` | `SmartListEditorParts.swift` |
| `SmartListRuleSheets.kt`: `newRule`, `withOperator`, `cleaned`, `missingHint`, `ruleValueCounts`, `LibraryTagKind.label`, `plural`, `SearchFromCount` | `SmartListRuleSheets.swift` |
| `UserListPage.kt`: `listFilterPanels`, `UserListPageDefaults.badgeAlpha/ringBackdropAlpha`, `seriesRowLine`, `seriesSummaryLine`, `headerCaption`, book `rowLine`, `pageLine`, `pills` | `UserListPage.swift`; existing rule `pill()` reused |
| `ListsParts.kt`: `ListsFold`, `namesLine` | `ListsParts.swift` |
| `ListsScreen.kt`: `ListsScreenActions`, all ten callbacks | `ListsScreen.swift`, struct of public Sendable closures |

Additional implementation files: `ListsFlows.swift` (the journal-shaped internal `mapListsFlow` and `combineListsFlows`); `ListsSupport.swift` (`ListsPair`, `ListsError`, checked take, case/identity adapters). No import of `FeatureJournal`.

### Non-view declarations left for line 59

These are deliberately outside the requested parts, or are explicitly excluded sizes. View bodies and their local remembered/computed rendering state also stay with line 59.

| File | Declaration | Remaining work |
|---|---|---|
| `ListsRouteState.kt` | `rememberListsRouteState` | SwiftUI state ownership and snapshot persistence; Compose function explicitly excluded |
| `ListsScreen.kt` | `ListCover` | Composable callback becomes the screen's cover-view contract |
| `NewListDialog.kt` | `NewListServer`, `sourceType`, `description`, `name`, companion `shelf`, `readingList` | Dialog option model and its copy were not requested in slice 21 |
| `NewListDialog.kt` | `OnThisDeviceLine` | Dialog-only string constant |
| `NewListDialog.kt` | `KeepItTileGap`, `KeepItTileInset` | View dimensions |
| `WhatListsShowsSheet.kt` | `HiddenShownFirst`, `countLabel`, `Set<SourceType>.toggled` | Sheet-only helpers, explicitly outside the selected Compose parts |
| `AddToListSheet.kt` | `UserList.checkRowLine` | Add-to-list sheet-only caption |
| `SmartListEditor.kt` | `SmartListEditorDefaults.joinWidth/groupJoinWidth/matchCoverMinWidth/matchStripCoverWidth` | All are Dp sizes; no empty namespace added |
| `SmartListEditorParts.kt` | `GroupRuleInset` | View dimension |
| `UserListPage.kt` | `UserListPageDefaults.cellSizeDp/mosaicWidth/mosaicWidthCompact/titleGap/badgeInset/badgePaddingH/badgePaddingV/checkSize/checkIconSize` | Sizes; alpha constants are already ported |
| `ListsParts.kt` | `ListTileGap`, `ListBadgeInset`, `ListBadgeSize`, `ListTabGap`, `UnderWayCoverWidth`, `UnderWayLineGap` | View dimensions |
| `SmartListEditor.kt` | local `setRules`, `close` callback | View event handlers; clearing saved Filters and removing an abandoned empty group |
| `SmartListEditorParts.kt` | local `change` | Group-edit callback inside `SmartListRulesPanel` |
| `SmartListRuleSheets.kt` | local `toggle` | NamesValues selection handler |
| `ListsScreen.kt` | local `tap` | Selection-versus-navigation handler |
| `UserListEditor.kt` | local `update`, `move` | Draft/reorder event handlers |

All composables remain unported: `AddToListSheet/ListCheckRow`, `WhatListsShowsSheet/SwitchRow`, `NewListDialog/KeepItRow`, `UserListEditor/EditorBookRow`, `ListsScreen/PanelSegment` and local `WithMenu/Tile`, `SmartListEditor/KeepItSection/ChoiceRow`, the SmartListEditorParts panels/rows/matches views and `icon`, the SmartListRuleSheets picker/value/names/number/time views, `UserListPage/UserListEmpty/UserListHeader/UserListOrderChip/UserListBookTile`, and the ListsParts cover/tile/row/menu/tools/heading/folds/found-book/under-way views.

App-side `AppListsModule`, `AppListLibraryModes`, `AppSmartListSave`, `RemoteSourceLibraryLists`, `AddToListHost`, `ListsRoute`: not ported, as assigned to line 37. No extra app-only dependency was encountered: the Kotlin client/mirror interfaces already supply the required narrow boundaries.

## 3. Mapping decisions and public surface

1. **Stores/flows:** each concrete DAO conforms to a FeatureLists-owned protocol with exactly the calls its store makes. Observations use associated AsyncSequence types, avoiding a direct GRDB import in production. `onStart` inserts Want to read before collecting the combined observations. Maps and combine run in consumer-owned concurrent tasks, cancel upstreams on termination, wait for every initial value, and fail immediately on upstream error. There is no constructor-launched or detached work and no CoreCommon dependency. `AsyncMutex` serializes whole refresh attempts across awaits; timestamp fields use short synchronous locks. No continuation operation is performed under a FeatureLists mutex.
2. **Writes:** server calls precede cache writes; creation persists the new shelf before adding books; reordering saves after each successful remote move. Refresh replaces exactly one source/kind in the DAO's existing transaction. Per-setting preference writes and the user-store read/modify/write sequence remain separate, as in Kotlin. Time is injected into all stores.
3. **IDs/collections:** exact persisted key formats; lowercase UUIDs; ordered UTF-16-keyed maps/sets; ordered enum sets. `ListsPair` adapts Kotlin Pair, whose Swift tuple equivalent cannot synthesize Hashable. First maxima and stable sort ties retained. Model string equality and hashing use the existing literal helpers.
4. **Server facts:** unknown server rows return nil and remain on disk when disconnected; list kind, profile capabilities, existing series helpers, rail order, and existing download policy supply the behavior. No new server switch or fallback source.
5. **CBL:** Foundation XMLParser decodes text with external entity resolution disabled. Kotlin's regex token/attribute selection is retained around it because the source accepts fragments, incomplete containers, duplicate attributes (last wins), double-quoted attributes only, and only five named entities. A whole-document XMLParser pass would reject previously accepted input. Protected text preserves unknown/numeric entity spelling and CRs; matching remains an ordered series/number index, first maximum on tied agreement, missing-book placeholders kept. BOM and entity cases pass.
6. **Presentation logic:** `ListsCells` uses existing `YabaiUI.AppLayout` values and browse uses existing `AppLetterStripDefaults`, accessible through the already-linked FeatureLibrary dependency. No Package.swift dependency was added for this and no views or literal layout sizes were introduced. Kotlin Char letters are one-character String values. `ListsGridState` retains grid index/offset; actual scrolling is line 59's. The route snapshot saves only open list ID, query and filter key, as Kotlin does.
7. **Exceptions:** functions reaching existing throwing rule decoding/grouping or Kotlin's throwing `take`/rounding operations are `throws`; async DAO/network errors propagate. `createRuled` alone ignores ordinary refresh failures as Kotlin does, while rethrowing cancellation and checking task cancellation before fallback. `ListsError.illegalState` represents the server-refusal category for `shelfChangeFailedMessage`. Empty Rows/Books cell keys throw instead of trapping; Swift checks on key access, whereas Kotlin computes the key during construction.

The following inventory lists every added public declaration. The inventory includes each listed type’s public initializer and available synthesized/explicit equality and hashing. Models originating from Kotlin data classes also conform to `ModelCopying`. Public stored fields are listed by name below. Enum cases are public as part of the listed enum. Protocol requirements are public as part of the listed protocol. Repeated member names within a file include all their type/extension overloads.

| Swift file | Added public declarations (including all overloads) |
|---|---|
| `CblImport.swift` | `CblReadingList`, `name`, `books`, `CblBook`, `series`, `number`, `volume`, `year`, `CblImport`, `items`, `found`, `total`, `summary`, `parseCbl`, `matchCbl` |
| `CollectionSeries.swift` | `listItemsById` |
| `FinishedLists.swift` | `FinishedList`, `id`, `listId`, `name`, `startedAtEpochMillis`, `finishedAtEpochMillis`, `bookCount`, `seriesCount`, `readMillis`, `itemIds`, `isReadToTheEnd`, `toFinishedList`, `alreadyKeeps` |
| `HomeReadingOrder.swift` | `HomeReadingOrder`, `underWay`, `then`, `overline`, `thenLine`, `homeReadingOrder` |
| `ListDownloads.swift` | `KeepDownloadedCount`, `nextToKeepDownloaded`, `booksToKeepDownloaded`, `keepDownloadedLine` |
| `ListPreferences.swift` | `ListPreference`, `pinnedAtEpochMillis`, `hidden`, `openedAtEpochMillis`, `ListsPlaceChoice`, `kind`, `sort`, `view`, `ListsShowing`, `hideOthers`, `hideEmpty`, `hideCollections`, `finished`, `ListsChoices`, `places`, `showing`, `isPinned`, `ListsKind`, `label`, `matches`, `ListsSort`, `heading`, `ListsView`, `ListsFinished`, `placeChoice`, `ListPreferencesStore`, `ListsPreferencesDao`, `RoomListPreferencesStore`, `preferences`, `choices`, `setPinned`, `setHidden`, `markOpened`, `setPlaceChoice`, `setShowing` |
| `ListsBrowse.swift` | `ListsServerRow`, `filter`, `count`, `lists`, `ListsOverview`, `pinned`, `yours`, `servers`, `hiddenCount`, `ListsGroup`, `letter`, `ListsPlacePage`, `choice`, `kinds`, `sorts`, `recent`, `heading`, `groups`, `finished`, `hidden`, `letters`, `ListsFoundBook`, `entry`, `ListsSearchResult`, `books`, `ListsFilter`, `key`, `sourceType`, `fromKey`, `label`, `ServerRowLimit`, `RecentLimit`, `FoundBookLimit`, `ListsCatalog`, `own`, `server`, `preferences`, `showing`, `progressByItemId`, `preference`, `isLeftOut`, `isFinished`, `openedAt`, `listsOf`, `visibleOf`, `places`, `overview`, `placePage`, `search`, `isLeftOutBy`, `rowLine`, `yearsLabel`, `readFraction`, `placeCaption`, `whereLine` |
| `ListsCells.swift` | `ListsCell`, `key`, `lineOf`, `PlacedListsCell`, `cell`, `top`, `bottom`, `buildListsCells` |
| `ListsParts.swift` | `ListsFold`, `namesLine` |
| `ListsRouteState.swift` | `ListsRouteState`, `openListId`, `searchQuery`, `filter`, `editDraft`, `smartDraft`, `scrolled`, `isNewListOpen`, `isImportRequested`, `selection`, `selectableIds`, `isWhatListsShowsOpen`, `isSmartSourcePickOpen`, `isRenameOpen`, `isDeleteOpen`, `isAddBooksRequested`, `isChangeFiltersRequested`, `bookSelection`, `openListSnapshot`, `libraryMode`, `gridState`, `isEditing`, `openList`, `canGoBack`, `back`, `Snapshot`, `filterKey`, `save`, `restore`, `ListsGridState`, `firstVisibleItemIndex`, `firstVisibleItemScrollOffset`, `ListLibraryMode`, `sourceType` |
| `ListsScreen.swift` | `ListsScreenActions`, `onFilterChange`, `onPlaceChoiceChange`, `onOpenList`, `onContinue`, `onOpenBook`, `onPin`, `onHide`, `onEdit`, `onSelectionChange`, `onShowWhatListsShows` |
| `ListsSupport.swift` | `ListsPair`, `first`, `second`, `ListsError` |
| `ServerShelves.swift` | `RemoteShelf`, `remoteId`, `name`, `icon`, `iconType`, `isPublic`, `isOwned`, `sortField`, `itemCount`, `rules`, `startYear`, `endYear`, `RemoteShelfContents`, `shelf`, `itemIds`, `ServerShelf`, `id`, `sourceType`, `remote`, `order`, `hideFinished`, `isOrdered`, `kind`, `ServerShelfClient`, `move`, `createRuled`, `updateRuled`, `ServerShelfStore`, `refresh`, `refreshList`, `createShelf`, `ShelfRefreshCooldownMillis`, `ServerListsDao`, `RoomServerShelfStore`, `shelves`, `reorder`, `rename`, `delete`, `setInShelf`, `removeFromShelf`, `setOrder`, `setHideFinished`, `serverShelfId`, `serverListId`, `toUserList`, `shelfChangeFailedMessage`, `ServerListStores`, `all`, `forList`, `forKind`, `forNewList`, `lists` |
| `SmartListEditor.swift` | `SmartListDraft`, `listId`, `name`, `onServer`, `rules`, `order`, `limit`, `filter`, `RuleSlot`, `group`, `index`, `isNew`, `savedRules`, `canSave`, `spec`, `toSmartDraft`, `sortLabel`, `withRule` |
| `SmartListEditorParts.swift` | `PhraseValueLimit`, `MatchRows`, `MatchStripCount`, `phrase` |
| `SmartListRuleSheets.swift` | `SearchFromCount`, `newRule`, `withOperator`, `cleaned`, `missingHint`, `plural`, `label`, `ruleValueCounts` |
| `SmartLists.swift` | `SmartListSpec`, `rules`, `limit`, `filter`, `SmartListFilter`, `sourceType`, `filters`, `SmartListLimits`, `encode`, `decodeSmartListSpec`, `listRuleContext`, `smartListPool`, `smartListEntries`, `smartListRuleCounts`, `smartListEmptiedBy`, `withSmartBooks`, `decodeSmartListFilter` |
| `UserListBooks.swift` | `UserListBook`, `entry`, `item`, `progress`, `UserListUnderWay`, `list`, `next`, `position`, `count`, `finishedCount`, `isMissing`, `isFinished`, `StalledAfterMillis`, `sortEntries`, `sortedEntries`, `books`, `tileCaption`, `nextToRead`, `summaryLine`, `stalledList`, `readingOrderUnderWay`, `orderedForScreen`, `bookCountLabel`, `bookListMemberships` |
| `UserListModels.swift` | `UserListEntry`, `itemId`, `position`, `addedAtEpochMillis`, `sourceType`, `libraryId`, `title`, `primaryText`, `secondaryText`, `coverUrl`, `kind`, `format`, `publishedYear`, `UserList`, `id`, `name`, `description`, `order`, `hideFinished`, `createdAtEpochMillis`, `updatedAtEpochMillis`, `lastOpenedAtEpochMillis`, `entries`, `server`, `keepNextDownloaded`, `smart`, `startYear`, `endYear`, `ServerListRef`, `remoteId`, `isOwned`, `UserListDraft`, `listId`, `itemIds`, `removedItemIds`, `UserListKind`, `UserListOrder`, `label`, `UserListIds`, `WantToRead`, `Stalled`, `newId`, `isReadingOrder`, `isEditable`, `orders`, `isBuiltFromRules`, `contains`, `toDraft`, `isServerShelf`, `isOnServer`, `toUserListEntry`, `asReadableItem` |
| `UserListPage.swift` | `listFilterPanels`, `UserListPageDefaults`, `badgeAlpha`, `ringBackdropAlpha`, `seriesRowLine`, `rowLine`, `seriesSummaryLine`, `headerCaption`, `pageLine`, `pills` |
| `UserListStore.swift` | `UserListStore`, `createList`, `createSmartList`, `UserListsDao`, `RoomUserListStore`, `lists`, `updateSmartList`, `updateDetails`, `setOrder`, `setHideFinished`, `setKeepNextDownloaded`, `addItems`, `removeItems`, `reorder`, `deleteList`, `markOpened`, `finishedLists`, `recordFinished` |
| `WantToReadMirror.swift` | `ServerWantToRead`, `wantToReadSeriesChange` |
| `CoreModel/ListRules.swift` | `formEncode`, `formDecode` (visibility only) |

DAO protocols include the following public requirements and associated sequence types; concrete conformances add no replacement DAO implementation:

- `UserListsDao`: `ListsObservation`, `EntriesObservation`, `FinishedObservation`, `observeLists`, `observeEntries`, `observeFinishedLists`, `getList`, `upsertList`, `insertListIfMissing`, `addEntries`, `deleteEntries`, `deleteAllEntries`, `reorder`, `deleteList`, `markOpened`, `insertFinishedList`.
- `ServerListsDao`: `ListsObservation`, `ItemsObservation`, `observeLists`, `observeItems`, `getList`, `getLists`, `getItems`, `upsertList`, `replaceKind`, `replaceItems`, `addItems`, `deleteItems`, `deleteList`.
- `ListsPreferencesDao`: `PreferencesObservation`, `SettingsObservation`, `observePreferences`, `observeSettings`, `setPinned`, `setHidden`, `markOpened`, `upsertSetting`.

## 4. Tests: ported, adapted, disabled and added

| Kotlin test class | Kotlin cases | Faithfully ported |
|---|---:|---:|
| CblImportTest | 3 | 3 |
| CollectionSeriesTest | 3 | 3 |
| FinishedListsTest | 2 | 2 |
| HomeReadingOrderTest | 2 | 2 |
| ListDownloadsTest | 3 | 3 |
| ListsBrowseTest | 9 | 9 |
| ListsSourceOrderTest | 1 | 1 |
| RuledServerListStoreTest | 2 | 2 |
| ServerShelfSourceGuardTest | 3 | 3 |
| ServerShelfStoreTest | 13 | 13 |
| SmartListEditorPartsTest | 4 | 4 |
| SmartListsTest | 5 | 5 |
| UserListBooksTest | 8 | 8 |
| WantToReadMirrorTest | 2 | 2 |
| **Total** | **60** | **60** |

All original display names, inputs and assertions retained. No original tests weakened, skipped, disabled or left out. Adaptations:

- 12 coroutine tests: nine in `ServerShelfStoreTest`, two in `RuledServerListStoreTest`, one in `ServerShelfSourceGuardTest`; `runTest`/`first` become async Swift Testing and ModelFlow iteration. Their fake DAO uses actor-isolated storage plus CurrentValueFlow observations; the fake client uses locked state. Plain, magic and offline clients retain each original scenario. No original case required Room.
- Collection representations use the existing literal-keyed ordered maps/sets, `ListsPair` for Pair, and String for Char; test data/order/assertions remain the same. Kotlin thrown operations use `try`; no assertion removed to make Swift compile.
- The two new store tests use real `UserListDao` and `ListPreferenceDao` instances in an in-memory GRDB database, following CoreDatabase/FeatureJournal test setup. Server behavior remains covered by the original fakes; the concrete ServerListDao conformance is compiled but not exercised by these added tests.

Eleven added tests (all have an `Added:` display-name prefix):

1. CBL UTF-8 BOM input.
2. CBL entity in both list and book titles.
3. UserListStore lifecycle over real GRDB DAOs: create, rename (including blank), add/deduplicate, remove, reorder, delete, order, hide-finished, keep-next, mark-opened; pin, hide and unhide preferences; built-in Want to read initialization.
4. Smart-list updates, finished records, preferences and setting decode round trips over real GRDB DAOs.
5. ListsRouteState Codable snapshot round trip, transient-state reset and back-navigation precedence.
6. Combine waits for every input, publishes latest values, and cancels upstreams.
7. Ending collection after one value stops every combine upstream.
8. Cell keys, grouping, gaps, no-match, folds and empty-key error.
9. Combine ends on first upstream failure and cancels open siblings.
10. Rule-editor helpers, grouped rules and page strings.
11. UTF-16 identity keys, stable title-sort ties, root case mapping and first-maximum CBL tie.

71 tests in 15 suites pass. No Kotlin/JVM runner or generated JSON fixture corpus was supplied for this slice, so verification uses the 60 original test vectors ported directly plus the added cases; no independent JVM-generated fixture run is claimed. No simulator build was run. No iOS-only API is used by this target.

## 5. Deviations and questions

No intended domain-behavior changes. Platform adaptations are the observable route state and scroll-value bridge, consumer-owned asynchronous flows, throwing Swift APIs, and the XMLParser text-decoding bridge described above. Empty Rows/Books invalid construction reports its error on `key` access rather than on construction; normal nonempty rows are identical.

Kotlin quirks intentionally retained: Want to read is inserted when the lists flow is collected; a failed refresh attempt still starts the cooldown; saved Rows preference decodes to Covers; an empty smart-list rule set produces no entries; finished-record deduplication uses the source's book-count comparison. No question requires a plan/design change before review.

## 6. Commands and final output

- `xcrun swift-format format --in-place YabaiKit/Sources/FeatureLists/*.swift YabaiKit/Tests/FeatureListsTests/*.swift`: exit 0, no output.
- `scripts/kit-test.sh --disable-automatic-resolution --filter FeatureListsTests`: exit 0. Final line: `✔ Test run with 71 tests in 15 suites passed after 0.042 seconds.`
- `scripts/kit-test.sh --disable-automatic-resolution`: the parallel run stalled in the existing DataLocal portion; interrupted (exit 130) and retried serially as permitted by the brief.
- `scripts/kit-test.sh --disable-automatic-resolution --no-parallel`: exit 1; 24 of 25 target runs passed, including FeatureLists (71 tests). Only CoreCommonTests failed: `LibraryPreferencesAdditionsTest.swift:66`, startup batch `commit` expectation. This is the documented sandbox `UserDefaults.synchronize()` failure; outside-sandbox confirmation remains the reviewer's full-suite check. Other pre-existing disabled tests remain disabled.
- Final serial output: `✔ Test run with 48 tests in 4 suites passed after 0.016 seconds.` followed by `Note: Some test targets reported failures: - CoreCommonTests (Swift Testing)`.
- `git diff --check`: exit 0, no output. No FeatureLists compiler warnings. ZIPFoundation's manifest warning is pre-existing. Dependency resolution was disabled throughout.

## 7. Plan update and handoff (reviewer edits IOS_PORT_PLAN.md)

**Line 21:** FeatureLists logic implemented; all 14 whole files and requested non-view parts covered, 60 Kotlin tests plus 11 additions passing. Swift 6 / strict concurrency, existing models/rules/database/library helpers reused. Full serial suite has only the documented CoreCommon sandbox failure; no iOS-only API. Review the declaration map and noted invalid-cell error timing. Do not mark screens or app integration complete.

**Line 37 / AppCore integration:** construct `RoomUserListStore`, `RoomListPreferencesStore`, and one `RoomServerShelfStore` per supplied `ServerShelfClient`; share the existing DAOs, supply clocks where needed, and assemble `ServerListStores`. Implement the existing `ServerWantToRead` boundary in the source/app layer. Collect store flows in the caller's lifetime; join library/progress with `listItemsById`, shelf `toUserList`, smart-book evaluation, finished-list and home-reading-order helpers. Route app operations through store APIs and preserve cancellation on error paths. There is no source-specific implementation or constructor side effect here.

**Line 59 / screens:** consume `ListsCatalog`, `ListsCell`/`PlacedListsCell`, `ListsScreenActions`, route state and Codable snapshot, editor drafts/rule helpers, page/filter/caption helpers, and the existing library panel types. Bind `ListsGridState` to the actual scroll control and forward Sendable callbacks onto MainActor UI state. Port the non-view leftovers enumerated above (especially NewListServer and sheet-only captions) with their views, using the design-system tokens/components/icons. No Compose views, dp dimensions, or app-side AddToListHost/ListsRoute were ported in this slice.
