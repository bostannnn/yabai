# Slice 20 — FeatureJournal logic

## 1. Files created or changed

- Added fourteen matching Swift source files under `YabaiKit/Sources/FeatureJournal/`.
- Added seven named Kotlin test suites plus `JournalTestSupport.swift`, `JournalAddedTests.swift`, and `RoomJournalRepositoryAddedTests.swift` under `YabaiKit/Tests/FeatureJournalTests/`.
- `YabaiKit/Package.swift`: one product, one target depending only on CoreModel/CoreDatabase/DataRepository, and one test target depending on FeatureJournal/CoreDatabase/GRDB. No FeatureLibrary dependency.
- `CoreModel/JournalModels.swift`: visibility only for existing `journalCalendar()` and the existing explicit-time-zone overload of `periodBounds`. Bodies unchanged.
- `CoreModel/JavaFixedDecimal.swift`: the permitted Java fixed-decimal helper.
- This report. No Android, external Markdown, signing, branches, commits, or dependencies changed.

## 2. Kotlin coverage and mappings

The whole-file logic and the requested five partial files are represented below. Domain aliases and mappers are reused from their owners. No Compose views were ported.

1. Dates use `calendarIn`, which reuses `journalCalendar`, pins Gregorian/US rules, sets Sunday and minimum one day, and accepts a zone. Date formatters set `en_US_POSIX`, their exact patterns, and explicit AM/PM symbols. Time-sensitive entry points accept a defaulted zone; tests use America/New_York.
2. Day walks add calendar days; bucket walks add an hour before clearing smaller fields, or set day one/midnight before adding a month. Repeated-hour occurrences are retained by subtracting minute/second fields from the hour-added instant. Year-end and spring/fall DST tests are included. Screen calendar cells, week rendering, and period navigation stay with line 58.
3. `RoomJournalRepository<J,C>` uses `JournalStore` and `JournalCatalogStore`; real DAOs conform without changing CoreDatabase. Associated observation types preserve GRDB signatures. `AsyncMutex` encloses read/decision/write progress recording. The clock is an injected Sendable closure. Cold flow adapters use nonisolated concurrent task closures. The combine helper starts child collectors, waits for all first values, serializes updates through an internal stream, and cancels children when consumption stops. It never yields under an application mutex. All repository methods, including cache replacement and upload state methods, are implemented.
4. `javaFixedDecimal` parses the shortest Swift decimal representation into Decimal, rounds the magnitude half up, restores the sign, and pads the fraction. Tests cover 0.25, 0.35, -0.25 and all ten rating labels. Count grouping uses US NumberFormatter with half-even rounding. No Foundation binary printf rounding is used for %.1f.
5. Text is preserved verbatim. Root-case/trim/literal-prefix helpers come from CoreModel. First-character case mapping operates on a UTF-16 unit. New models with string fields have literal UTF-16 equality/hashing.
6. String grouping, distinct keys, and associate-last behavior use ModelStringMap/ModelStringSet. Enum count maps use ModelOrderedMap; stable Swift sorts retain input ties. First maxima are explicitly selected. The catalog title index is lazy and computed once per lookup.
7. Screen-facing results/helpers, repository, state computer, and DAO contracts are public; implementation helpers remain internal/private. Full public inventory below.

CoreDatabase currently has `ReadableItemLibraryEntity.toDomain()`, while Android now calls `toDomainOrNull()`. The repository checks the source enum before invoking the existing mapper, preserving Kotlin's invalid-source exclusion without changing or copying the mapper.

### Declaration map

Properties of data classes travel with their matching Swift type. Local variables and closure parameters are not separate API declarations. Kotlin extension overloads are listed separately where present.

| Kotlin file/declaration | Swift destination / disposition |
|---|---|
| `JournalFinishes.kt` — `JournalStartedOverPercent` | JournalFinishes.swift — JournalStartedOverPercent |
| `JournalFinishes.kt` — `List<JournalReadingEvent>.withFinishesOncePerRead` | JournalFinishes.swift — withFinishesOncePerRead |
| `JournalFormatting.kt` — `JournalReadingEventType.label` | JournalFormatting.swift — label |
| `JournalFormatting.kt` — `JournalReadingEvent.progressLabel` | JournalFormatting.swift — progressLabel |
| `JournalFormatting.kt` — `Int.stars` | JournalFormatting.swift — stars |
| `JournalFormatting.kt` — `SourceType.displayName` | JournalFormatting.swift — displayName |
| `JournalFormatting.kt` — `String.displayName` | JournalFormatting.swift — displayName |
| `JournalFormatting.kt` — `formatShortDate` | JournalFormatting.swift — formatShortDate |
| `JournalFormatting.kt` — `formatDateTime` | JournalFormatting.swift — formatDateTime |
| `JournalFormatting.kt` — `localDateKey` | JournalFormatting.swift — localDateKey |
| `JournalLayout.kt` — `JournalSlot {` | JournalLayout.swift — JournalSlot { |
| `JournalLayout.kt` — `JournalCellLayout` | JournalLayout.swift — JournalCellLayout |
| `JournalLayout.kt` — `JournalGroupLayout` | JournalLayout.swift — JournalGroupLayout |
| `JournalLayout.kt` — `journalLayout` | JournalLayout.swift — journalLayout |
| `JournalLayout.kt` — `cell` | JournalLayout.swift — cell |
| `JournalModels.kt` — `ItemJournalEntry` | CoreModel domain types/helpers or CoreDatabase entity mappers (reused; JournalModels.swift re-exports CoreModel) |
| `JournalModels.kt` — `JournalActivityDay` | CoreModel domain types/helpers or CoreDatabase entity mappers (reused; JournalModels.swift re-exports CoreModel) |
| `JournalModels.kt` — `JournalEventRecorder` | CoreModel domain types/helpers or CoreDatabase entity mappers (reused; JournalModels.swift re-exports CoreModel) |
| `JournalModels.kt` — `JournalFacetRow` | CoreModel domain types/helpers or CoreDatabase entity mappers (reused; JournalModels.swift re-exports CoreModel) |
| `JournalModels.kt` — `JournalFacetSection` | CoreModel domain types/helpers or CoreDatabase entity mappers (reused; JournalModels.swift re-exports CoreModel) |
| `JournalModels.kt` — `JournalFacetType` | CoreModel domain types/helpers or CoreDatabase entity mappers (reused; JournalModels.swift re-exports CoreModel) |
| `JournalModels.kt` — `JournalItemRef` | CoreModel domain types/helpers or CoreDatabase entity mappers (reused; JournalModels.swift re-exports CoreModel) |
| `JournalModels.kt` — `JournalItemSummary` | CoreModel domain types/helpers or CoreDatabase entity mappers (reused; JournalModels.swift re-exports CoreModel) |
| `JournalModels.kt` — `JournalMediaType` | CoreModel domain types/helpers or CoreDatabase entity mappers (reused; JournalModels.swift re-exports CoreModel) |
| `JournalModels.kt` — `JournalPeriod` | CoreModel domain types/helpers or CoreDatabase entity mappers (reused; JournalModels.swift re-exports CoreModel) |
| `JournalModels.kt` — `JournalPeriodOverview` | CoreModel domain types/helpers or CoreDatabase entity mappers (reused; JournalModels.swift re-exports CoreModel) |
| `JournalModels.kt` — `JournalProgressInput` | CoreModel domain types/helpers or CoreDatabase entity mappers (reused; JournalModels.swift re-exports CoreModel) |
| `JournalModels.kt` — `JournalReadingEvent` | CoreModel domain types/helpers or CoreDatabase entity mappers (reused; JournalModels.swift re-exports CoreModel) |
| `JournalModels.kt` — `JournalReadingEventType` | CoreModel domain types/helpers or CoreDatabase entity mappers (reused; JournalModels.swift re-exports CoreModel) |
| `JournalModels.kt` — `JournalReadingSession` | CoreModel domain types/helpers or CoreDatabase entity mappers (reused; JournalModels.swift re-exports CoreModel) |
| `JournalModels.kt` — `JournalReadingSessionInput` | CoreModel domain types/helpers or CoreDatabase entity mappers (reused; JournalModels.swift re-exports CoreModel) |
| `JournalModels.kt` — `JournalReadingSessionRecorder` | CoreModel domain types/helpers or CoreDatabase entity mappers (reused; JournalModels.swift re-exports CoreModel) |
| `JournalModels.kt` — `JournalRepository` | CoreModel domain types/helpers or CoreDatabase entity mappers (reused; JournalModels.swift re-exports CoreModel) |
| `JournalModels.kt` — `JournalSnapshot` | CoreModel domain types/helpers or CoreDatabase entity mappers (reused; JournalModels.swift re-exports CoreModel) |
| `JournalModels.kt` — `JournalStats` | CoreModel domain types/helpers or CoreDatabase entity mappers (reused; JournalModels.swift re-exports CoreModel) |
| `JournalModels.kt` — `JournalTimeBucket` | CoreModel domain types/helpers or CoreDatabase entity mappers (reused; JournalModels.swift re-exports CoreModel) |
| `JournalModels.kt` — `JournalReadingEventEntity.toDomain` | CoreModel domain types/helpers or CoreDatabase entity mappers (reused; JournalModels.swift re-exports CoreModel) |
| `JournalModels.kt` — `JournalReadingEvent.toEntity` | CoreModel domain types/helpers or CoreDatabase entity mappers (reused; JournalModels.swift re-exports CoreModel) |
| `JournalModels.kt` — `JournalReadingSessionEntity.toDomain` | CoreModel domain types/helpers or CoreDatabase entity mappers (reused; JournalModels.swift re-exports CoreModel) |
| `JournalModels.kt` — `JournalReadingSession.toEntity` | CoreModel domain types/helpers or CoreDatabase entity mappers (reused; JournalModels.swift re-exports CoreModel) |
| `JournalModels.kt` — `ItemJournalEntryEntity.toDomain` | CoreModel domain types/helpers or CoreDatabase entity mappers (reused; JournalModels.swift re-exports CoreModel) |
| `JournalModels.kt` — `ItemJournalEntry.toEntity` | CoreModel domain types/helpers or CoreDatabase entity mappers (reused; JournalModels.swift re-exports CoreModel) |
| `JournalModels.kt` — `periodBounds` | CoreModel domain types/helpers or CoreDatabase entity mappers (reused; JournalModels.swift re-exports CoreModel) |
| `JournalModels.kt` — `ReadableItem.toJournalEntry` | CoreModel domain types/helpers or CoreDatabase entity mappers (reused; JournalModels.swift re-exports CoreModel) |
| `JournalModels.kt` — `JournalItemRef.toJournalEntry` | CoreModel domain types/helpers or CoreDatabase entity mappers (reused; JournalModels.swift re-exports CoreModel) |
| `JournalModels.kt` — `JournalReadingEvent.toItemRef` | CoreModel domain types/helpers or CoreDatabase entity mappers (reused; JournalModels.swift re-exports CoreModel) |
| `JournalModels.kt` — `JournalReadingSession.toItemRef` | CoreModel domain types/helpers or CoreDatabase entity mappers (reused; JournalModels.swift re-exports CoreModel) |
| `JournalModels.kt` — `ItemJournalEntry.toItemRef` | CoreModel domain types/helpers or CoreDatabase entity mappers (reused; JournalModels.swift re-exports CoreModel) |
| `JournalOverviewModel.kt` — `journalHeatLevel` | JournalOverviewModel.swift — journalHeatLevel |
| `JournalOverviewModel.kt` — `JournalActivityDay.heatValue` | JournalOverviewModel.swift — heatValue |
| `JournalOverviewModel.kt` — `JournalActivityDay.finishedCount` | JournalOverviewModel.swift — finishedCount |
| `JournalOverviewModel.kt` — `JournalReadingRun` | JournalOverviewModel.swift — JournalReadingRun |
| `JournalOverviewModel.kt` — `longestReadingRun` | JournalOverviewModel.swift — longestReadingRun |
| `JournalOverviewModel.kt` — `JournalActivityDay.epochDay` | JournalOverviewModel.swift — epochDay |
| `JournalOverviewModel.kt` — `JournalReadingRun.rangeLabel` | JournalOverviewModel.swift — rangeLabel |
| `JournalOverviewModel.kt` — `JournalActivityDay.longLabel` | JournalOverviewModel.swift — longLabel |
| `JournalOverviewModel.kt` — `JournalActivityDay.startEpochMillis` | JournalOverviewModel.swift — startEpochMillis |
| `JournalOverviewModel.kt` — `shortMonthName` | JournalOverviewModel.swift — shortMonthName |
| `JournalOverviewModel.kt` — `longMonthName` | JournalOverviewModel.swift — longMonthName |
| `JournalOverviewModel.kt` — `JournalDayEntry` | JournalOverviewModel.swift — JournalDayEntry |
| `JournalOverviewModel.kt` — `JournalPeriodOverview.dayEntries` | JournalOverviewModel.swift — dayEntries |
| `JournalOverviewModel.kt` — `journalDaySummary` | JournalOverviewModel.swift — journalDaySummary |
| `JournalOverviewModel.kt` — `JournalDayEntry.line` | JournalOverviewModel.swift — line |
| `JournalOverviewModel.kt` — `formatJournalTime` | JournalOverviewModel.swift — formatJournalTime |
| `JournalOverviewModel.kt` — `formatJournalMinutes` | JournalOverviewModel.swift — formatJournalMinutes |
| `JournalOverviewModel.kt` — `journalRatingStarRow` | JournalOverviewModel.swift — journalRatingStarRow |
| `JournalOverviewModel.kt` — `JournalRatingSummary` | JournalOverviewModel.swift — JournalRatingSummary |
| `JournalOverviewModel.kt` — `journalRatingSummary` | JournalOverviewModel.swift — journalRatingSummary |
| `JournalOverviewModel.kt` — `formatJournalAverage` | JournalOverviewModel.swift — formatJournalAverage |
| `JournalOverviewModel.kt` — `JournalMostReadGroup` | JournalOverviewModel.swift — JournalMostReadGroup |
| `JournalOverviewModel.kt` — `JournalMostReadRow` | JournalOverviewModel.swift — JournalMostReadRow |
| `JournalOverviewModel.kt` — `journalMostReadGroups` | JournalOverviewModel.swift — journalMostReadGroups |
| `JournalOverviewModel.kt` — `group` | JournalOverviewModel.swift — group |
| `JournalOverviewModel.kt` — `JournalPeriodOverview.mediaByItemId` | JournalOverviewModel.swift — mediaByItemId |
| `JournalOverviewModel.kt` — `JournalPeriodOverview.facetSummaries` | JournalOverviewModel.swift — facetSummaries |
| `JournalOverviewModel.kt` — `JournalPeriodOverview.isEmpty` | JournalOverviewModel.swift — isEmpty |
| `JournalOverviewModel.kt` — `JournalSnapshot.lastReadAtEpochMillis` | JournalOverviewModel.swift — lastReadAtEpochMillis |
| `JournalOverviewModel.kt` — `Int.counted` | module-internal counted(value,noun) |
| `JournalPageCounting.kt` — `JournalReadingEvent.positivePageDelta` | JournalPageCounting.swift — positivePageDelta |
| `JournalPageCounting.kt` — `JournalReadingSession.positivePageDelta` | JournalPageCounting.swift — positivePageDelta |
| `JournalPageCounting.kt` — `journalItemPages` | JournalPageCounting.swift — journalItemPages |
| `JournalPageCounting.kt` — `journalPlausiblePages` | JournalPageCounting.swift — journalPlausiblePages |
| `JournalPageCounting.kt` — `JournalReadingEvent.mediaType` | JournalPageCounting.swift — mediaType |
| `JournalPageCounting.kt` — `knownPageDelta` | private helper, same file |
| `JournalPageCounting.kt` — `MaxBookPagesPerMinute` | 4 in journalPlausiblePages |
| `JournalPageCounting.kt` — `MaxComicPagesPerMinute` | 30 in journalPlausiblePages |
| `JournalPageCounting.kt` — `PageTurnSlack` | 3 in journalPlausiblePages |
| `JournalReadingModel.kt` — `JournalReadItem` | JournalReadingModel.swift — JournalReadItem |
| `JournalReadingModel.kt` — `JournalWhatYouRead` | JournalReadingModel.swift — JournalWhatYouRead |
| `JournalReadingModel.kt` — `JournalPeriodOverview.whatYouRead` | JournalReadingModel.swift — whatYouRead |
| `JournalReadingModel.kt` — `JournalSummary` | JournalReadingModel.swift — JournalSummary |
| `JournalReadingModel.kt` — `JournalPeriodOverview.summary` | JournalReadingModel.swift — summary |
| `JournalReadingModel.kt` — `runReaching` | inlined in JournalPeriodOverview.summary |
| `JournalReadingModel.kt` — `JournalSummary.daysLine` | JournalReadingModel.swift — daysLine |
| `JournalReadingModel.kt` — `JournalSummary.pagesLine` | JournalReadingModel.swift — pagesLine |
| `JournalReadingModel.kt` — `JournalSummary.finishedLine` | JournalReadingModel.swift — finishedLine |
| `JournalReadingModel.kt` — `JournalSummary.paceLine` | JournalReadingModel.swift — paceLine |
| `JournalReadingModel.kt` — `formatJournalCount` | JournalReadingModel.swift — formatJournalCount |
| `JournalReadingModel.kt` — `formatJournalReadingTime` | JournalReadingModel.swift — formatJournalReadingTime |
| `JournalReadingModel.kt` — `journalReadingHours` | JournalReadingModel.swift — journalReadingHours |
| `JournalReadingModel.kt` — `journalReadingHoursLabel` | JournalReadingModel.swift — journalReadingHoursLabel |
| `JournalReadingModel.kt` — `journalBusiestMonth` | JournalReadingModel.swift — journalBusiestMonth |
| `JournalReadingModel.kt` — `JournalPeriodOverview.showsMostRead` | JournalReadingModel.swift — showsMostRead |
| `JournalReadingModel.kt` — `JournalSnapshot.booksLoading` | JournalReadingModel.swift — booksLoading |
| `JournalReadingModel.kt` — `JournalPagesBar` | JournalReadingModel.swift — JournalPagesBar |
| `JournalReadingModel.kt` — `JournalPeriodOverview.pagesBars` | JournalReadingModel.swift — pagesBars |
| `JournalReadingModel.kt` — `JournalMostReadGroup.barsCompare` | JournalReadingModel.swift — barsCompare |
| `JournalReadingModel.kt` — `hourLabel` | local hour function in journalReadingHoursLabel |
| `JournalReadingModel.kt` — `localDate` | calendar startOfDay at call sites |
| `JournalReadingModel.kt` — `JournalOpenedOnlyMillis` | 300_000 in whatYouRead |
| `JournalReadingModel.kt` — `JournalReadingHoursMax` | 1...6 in journalReadingHours |
| `JournalReadingModel.kt` — `JournalReadingHoursShare` | 0.6 in journalReadingHours |
| `JournalStateComputer.kt` — `JournalStateComputer` | JournalStateComputer.swift — JournalStateComputer |
| `JournalStateComputer.kt` — `snapshot` | JournalStateComputer.swift — snapshot |
| `JournalStateComputer.kt` — `computeItemSummaries` | JournalStateComputer.swift — computeItemSummaries |
| `JournalStateComputer.kt` — `summaryItemRef` | inlined in computeItemSummaries |
| `JournalStateComputer.kt` — `computeStats` | JournalStateComputer.swift — computeStats |
| `JournalStateComputer.kt` — `computePeriodOverview` | JournalStateComputer.swift — computePeriodOverview |
| `JournalStateComputer.kt` — `JournalSnapshot.firstJournalAtEpochMillis` | JournalStateComputer.swift — firstJournalAtEpochMillis |
| `JournalStateComputer.kt` — `computeActivityDays` | JournalStateComputer.swift — computeActivityDays |
| `JournalStateComputer.kt` — `JournalActivityDayAccumulator` | DayAccumulator and dayDate |
| `JournalStateComputer.kt` — `item` | JournalStateComputer.swift — item |
| `JournalStateComputer.kt` — `calendar` | JournalStateComputer.swift — calendar |
| `JournalStateComputer.kt` — `JournalActivityDayItem {` | JournalStateComputer.swift — JournalActivityDayItem { |
| `JournalStateComputer.kt` — `splitSessionPages` | inlined in computeActivityDays |
| `JournalStateComputer.kt` — `computeAverageReadingTimeBuckets` | JournalStateComputer.swift — computeAverageReadingTimeBuckets |
| `JournalStateComputer.kt` — `computeTopFacetSections` | JournalStateComputer.swift — computeTopFacetSections |
| `JournalStateComputer.kt` — `List<JournalItemSummary>.topFacetRows` | JournalStateComputer.swift — topFacetRows |
| `JournalStateComputer.kt` — `JournalCatalogItemLookup` | JournalStateComputer.swift — JournalCatalogItemLookup |
| `JournalStateComputer.kt` — `find` | JournalStateComputer.swift — find |
| `JournalStateComputer.kt` — `ReadableItem.journalCatalogMatchKeys` | JournalCatalogItemLookup.keys and lazy byKey |
| `JournalStateComputer.kt` — `JournalReadingEvent.journalCatalogMatchKeys` | JournalCatalogItemLookup.keys and lazy byKey |
| `JournalStateComputer.kt` — `JournalReadingSession.journalCatalogMatchKeys` | JournalCatalogItemLookup.keys and lazy byKey |
| `JournalStateComputer.kt` — `ItemJournalEntry.journalCatalogMatchKeys` | JournalCatalogItemLookup.keys and lazy byKey |
| `JournalStateComputer.kt` — `journalCatalogMatchKeys` | JournalCatalogItemLookup.keys and lazy byKey |
| `JournalStateComputer.kt` — `JournalCatalogMatchKey` | CatalogKey |
| `JournalStateComputer.kt` — `String.normalizedJournalCatalogText` | rootLower(trimmed(...)) in JournalCatalogItemLookup.keys |
| `JournalStateComputer.kt` — `List<JournalReadingEvent>.inPeriod` | JournalStateComputer.swift — inPeriod |
| `JournalStateComputer.kt` — `List<JournalReadingSession>.overlappingPeriod` | JournalStateComputer.swift — overlappingPeriod |
| `JournalStateComputer.kt` — `List<ItemJournalEntry>.ofItemsReadIn` | JournalStateComputer.swift — ofItemsReadIn |
| `JournalStateComputer.kt` — `JournalReadingEvent.localDayKey` | JournalStateComputer.swift — localDayKey |
| `JournalStateComputer.kt` — `computePagesReadByMedia` | inlined in computeStats |
| `JournalStateComputer.kt` — `computeActiveDaysByMedia` | inlined in computeStats |
| `JournalStateComputer.kt` — `JournalReadingSession.activeDayKeys` | JournalStateComputer.swift — activeDayKeys |
| `JournalStateComputer.kt` — `JournalReadingSession.activeMillisByDay` | inlined in computeActivityDays |
| `JournalStateComputer.kt` — `JournalReadingSession.activeDurationWithin` | JournalStateComputer.swift — activeDurationWithin |
| `JournalStateComputer.kt` — `JournalReadingSession.splitIntoBuckets` | inlined in computeAverageReadingTimeBuckets |
| `JournalStateComputer.kt` — `daysInPeriod` | inlined calendar range in computeAverageReadingTimeBuckets |
| `JournalStateComputer.kt` — `daysInMonthBucket` | inlined calendar range in computeAverageReadingTimeBuckets |
| `JournalStateComputer.kt` — `JournalItemRef.mediaType` | JournalStateComputer.swift — mediaType |
| `JournalStateComputer.kt` — `ItemJournalEntry.mediaType` | JournalStateComputer.swift — mediaType |
| `JournalStateComputer.kt` — `DateFormatSymbolsHolder {` | JournalStateComputer.swift — DateFormatSymbolsHolder { |
| `JournalStateComputer.kt` — `Map<K, Int>.enumOrder` | inlined enum allCases iteration in computeStats |
| `JournalStore.kt` — `RoomJournalRepository` | JournalStore.swift — RoomJournalRepository |
| `JournalStore.kt` — `observeSnapshot` | JournalStore.swift — observeSnapshot |
| `JournalStore.kt` — `observeSnapshot` | JournalStore.swift — observeSnapshot |
| `JournalStore.kt` — `observeSnapshotForCatalog` | JournalStore.swift — observeSnapshotForCatalog |
| `JournalStore.kt` — `snapshotFor` | JournalStore.swift — snapshotFor |
| `JournalStore.kt` — `observeWriteState` | JournalStore.swift — observeWriteState |
| `JournalStore.kt` — `recordReaderProgress` | JournalStore.swift — recordReaderProgress |
| `JournalStore.kt` — `recordReadingSession` | JournalStore.swift — recordReadingSession |
| `JournalStore.kt` — `saveJournalEntry` | JournalStore.swift — saveJournalEntry |
| `JournalStore.kt` — `saveJournalEntry` | JournalStore.swift — saveJournalEntry |
| `JournalStore.kt` — `deleteItemJournal` | JournalStore.swift — deleteItemJournal |
| `JournalStore.kt` — `takeBackFinishesSince` | JournalStore.swift — takeBackFinishesSince |
| `JournalStore.kt` — `getReadingSessionsForItem` | JournalStore.swift — getReadingSessionsForItem |
| `JournalStore.kt` — `replaceCleanSourceJournalCache` | JournalStore.swift — replaceCleanSourceJournalCache |
| `JournalStore.kt` — `getDirtyJournalEntriesForSource` | JournalStore.swift — getDirtyJournalEntriesForSource |
| `JournalStore.kt` — `getCleanJournalEntriesForSource` | JournalStore.swift — getCleanJournalEntriesForSource |
| `JournalStore.kt` — `getDirtyReadingSessionsForSource` | JournalStore.swift — getDirtyReadingSessionsForSource |
| `JournalStore.kt` — `markJournalEntrySyncState` | JournalStore.swift — markJournalEntrySyncState |
| `JournalStore.kt` — `updateJournalEntryRemoteReviewNoteId` | JournalStore.swift — updateJournalEntryRemoteReviewNoteId |
| `JournalStore.kt` — `markReadingSessionSyncState` | JournalStore.swift — markReadingSessionSyncState |
| `JournalStore.kt` — `buildJournalReadingSession` | JournalStore.swift — buildJournalReadingSession |
| `JournalStore.kt` — `SourceType.localJournalWriteSyncState` | inline source comparison in both save overloads |
| `JournalStore.kt` — `buildJournalEvent` | JournalStore.swift — buildJournalEvent |
| `JournalStore.kt` — `takeBackVisitFinish` | JournalStore.swift — takeBackVisitFinish |
| `JournalStore.kt` — `JournalPosition` | JournalStore.swift — JournalPosition |
| `JournalStore.kt` — `isStartingOver` | JournalStore.swift — isStartingOver |
| `JournalStore.kt` — `isMeaningfullyAfter` | JournalStore.swift — isMeaningfullyAfter |
| `JournalStore.kt` — `from` | JournalStore.swift — from |
| `JournalStore.kt` — `from` | JournalStore.swift — from |
| `JournalStore.kt` — `MIN_CONTINUED_PAGE_DELTA` | 3 in JournalPosition.isMeaningfullyAfter |
| `JournalStore.kt` — `MIN_CONTINUED_PERCENT_DELTA` | 0.02 in JournalPosition.isMeaningfullyAfter |
| `JournalStore.kt` — `Long.localDayKey` | JournalStore.swift — localDayKey |
| `JournalFinishedLists.kt` — `JournalFinishedList` | JournalFinishedLists.swift — JournalFinishedList |
| `JournalFinishedLists.kt` — `JournalListCover` | line 58: Compose cover closure |
| `JournalFinishedLists.kt` — `JournalFinishedListsPanel` | Line 58: Compose view/lifecycle; excluded |
| `JournalFinishedLists.kt` — `JournalListFinishedDialog` | Line 58: Compose view/lifecycle; excluded |
| `JournalFinishedLists.kt` — `FinishedListCoverSlots` | line 58: cover view slot count |
| `JournalFinishedLists.kt` — `JournalFinishedList.figuresLine` | JournalFinishedLists.swift — figuresLine |
| `JournalFinishedLists.kt` — `JournalFinishedList.figures` | JournalFinishedLists.swift — figures |
| `JournalFinishedLists.kt` — `JournalFinishedList.datesLine` | JournalFinishedLists.swift — datesLine |
| `JournalFinishedLists.kt` — `JournalFinishedList.days` | JournalFinishedLists.swift — days |
| `JournalFinishedLists.kt` — `shortReadingTime` | JournalFinishedLists.swift — shortReadingTime |
| `JournalFinishedLists.kt` — `monthName` | JournalFinishedLists.swift — monthName |
| `JournalRatingEditor.kt` — `MaxRating` | JournalRatingEditor.swift — MaxRating |
| `JournalRatingEditor.kt` — `MaxStars` | JournalRatingEditor.swift — MaxStars |
| `JournalRatingEditor.kt` — `RatingStarSlotSize` | JournalRatingEditor.swift — RatingStarSlotSize |
| `JournalRatingEditor.kt` — `RatingStarGap` | JournalRatingEditor.swift — RatingStarGap |
| `JournalRatingEditor.kt` — `FinishedStarSlotSize` | JournalRatingEditor.swift — FinishedStarSlotSize |
| `JournalRatingEditor.kt` — `FinishedStarGap` | JournalRatingEditor.swift — FinishedStarGap |
| `JournalRatingEditor.kt` — `StarEntranceDelayMillis` | JournalRatingEditor.swift — StarEntranceDelayMillis |
| `JournalRatingEditor.kt` — `StarEntranceStaggerMillis` | JournalRatingEditor.swift — StarEntranceStaggerMillis |
| `JournalRatingEditor.kt` — `JournalRatingStarsTag` | JournalRatingEditor.swift — JournalRatingStarsTag |
| `JournalRatingEditor.kt` — `JournalRatingLayout { Centered, Spread, Stacked }` | JournalRatingEditor.swift — JournalRatingLayout { Centered, Spread, Stacked } |
| `JournalRatingEditor.kt` — `JournalRatingEditor` | Line 58: Compose view/lifecycle; excluded |
| `JournalRatingEditor.kt` — `JournalFinishedRatingEditor` | Line 58: Compose view/lifecycle; excluded |
| `JournalRatingEditor.kt` — `finishedStarSlotSizeFor` | JournalRatingEditor.swift — finishedStarSlotSizeFor |
| `JournalRatingEditor.kt` — `finishedStarSpreadGap` | JournalRatingEditor.swift — finishedStarSpreadGap |
| `JournalRatingEditor.kt` — `RatingStarStyle` | line 58: view colours |
| `JournalRatingEditor.kt` — `JournalRatingControls` | Line 58: Compose view/lifecycle; excluded |
| `JournalRatingEditor.kt` — `ratingStarSlotSizeFor` | JournalRatingEditor.swift — ratingStarSlotSizeFor |
| `JournalRatingEditor.kt` — `JournalRatingStars` | Line 58: Compose view/lifecycle; excluded |
| `JournalRatingEditor.kt` — `updatePreview` | JournalRatingEditor.swift — updatePreview |
| `JournalRatingEditor.kt` — `JournalRatingStar` | Line 58: Compose view/lifecycle; excluded |
| `JournalRatingEditor.kt` — `ratingStarRowWidth` | JournalRatingEditor.swift — ratingStarRowWidth |
| `JournalRatingEditor.kt` — `StarEntranceScale` | JournalRatingEditor.swift — StarEntranceScale |
| `JournalRatingEditor.kt` — `journalFinishedRatingHint` | JournalRatingEditor.swift — journalFinishedRatingHint |
| `JournalRatingEditor.kt` — `journalRatingLabel` | JournalRatingEditor.swift — journalRatingLabel |
| `JournalRatingEditor.kt` — `journalRatingFeedbackLabel` | JournalRatingEditor.swift — journalRatingFeedbackLabel |
| `JournalRatingEditor.kt` — `journalRatingValueLabel` | JournalRatingEditor.swift — journalRatingValueLabel |
| `JournalRatingEditor.kt` — `journalRatingContentDescription` | JournalRatingEditor.swift — journalRatingContentDescription |
| `JournalRatingEditor.kt` — `journalRatingAccessibilityActions` | JournalRatingEditor.swift — journalRatingAccessibilityActions |
| `JournalRatingEditor.kt` — `ratingSelectionForRelease` | JournalRatingEditor.swift — ratingSelectionForRelease |
| `JournalRatingEditor.kt` — `ratingFromStarRowOffset` | JournalRatingEditor.swift — ratingFromStarRowOffset |
| `JournalRatingEditor.kt` — `Offset.isPastTouchSlopFrom` | JournalRatingEditor.swift — isPastTouchSlopFrom |
| `JournalReviewState.kt` — `JournalReviewState` | JournalReviewState.swift — JournalReviewState |
| `JournalReviewState.kt` — `rememberJournalReviewState` | Line 58: Compose view/lifecycle; excluded |
| `JournalReviewState.kt` — `shouldSaveJournalReview` | JournalReviewState.swift — shouldSaveJournalReview |
| `JournalCurrentTime.kt` — `rememberJournalNowEpochMillis` | Line 58: Compose view/lifecycle; excluded |
| `JournalCurrentTime.kt` — `millisUntilNextLocalDay` | JournalCurrentTime.swift — millisUntilNextLocalDay |
| `JournalCurrentTime.kt` — `MinClockRefreshDelayMillis` | JournalCurrentTime.swift — MinClockRefreshDelayMillis |
| `JournalCoverArt.kt` — `JournalCoverArt` | Line 58: Compose view/lifecycle; excluded |
| `JournalCoverArt.kt` — `JournalItemRef.toReadableItem` | JournalCoverArt.swift — toReadableItem |
| `JournalCoverArt.kt` — `String.remoteItemIdSegment` | JournalCoverArt.swift — remoteItemIdSegment |

## 3. Tests

| Kotlin suite | Kotlin count | Swift disposition |
|---|---:|---|
| JournalFinishedListsTest | 2 | 2 ported |
| JournalFinishesTest | 13 | 13 ported |
| JournalLayoutTest | 4 | 4 ported |
| JournalOverviewModelTest | 10 | 10 complete |
| JournalRatingEditorTest | 10 | 10 ported |
| JournalReadingModelTest | 10 | 10 complete, including all six calendar-cell assertions |
| JournalStateComputerTest | 36 | 36 complete |
| Total | 85 | 85 complete; 0 weakened, deferred or disabled |
| Added Swift tests | — | 17: 14 original additions + 3 round-1 regressions |
| Total Swift tests | — | 102 enabled; 0 disabled |

Dates are pinned to America/New_York. The fixed January/December epoch constants in the period-rating test are adapted to the intended local calendar dates, avoiding their UTC-midnight boundary changing the intended year in New York. Assertion wrappers become Swift Testing; tuples are checked field-by-field. All original display names are retained.

`JournalRatingEditorComposeTest` is not ported: instrumentation/UI belongs to line 58.

14 added tests: decimal half-up; all rating labels; 23/25-hour midnight; remote-prefix extraction; Sunday/DST day walk; month/year-end buckets; complete cover conversion; real-DAO sequential/concurrent progress; session normalization; both save overloads across all sources with remote-field preservation; take-back plus deletion; sorted write state; snapshot with extra catalog override; combine initial-value gate/latest-value updates/upstream cancellation.

Kotlin-generated JSON fixtures were not produced. `kotlinc` is absent from PATH; `/usr/bin/java -version` reports no runtime; the usual Android Studio runtime is absent. This brief provides no runnable fixture command or authorized Android fixture-writer change. No SDK/JDK/package was downloaded. The named Kotlin assertions and real-DAO tests provide executable coverage, but **the separate fixture requirement remains unfulfilled**.

## 4. Deviations and questions

- No intended journal behavior changes. CoreModel changes are limited to permitted visibility exposure and the formatter.
- The three assertions/test boundaries reserved for line 58 above must be completed there; implementing their helpers here would contradict the explicit source scope.
- JSON fixture validation needs a working Kotlin runner and an approved fixture writer. Do not mark the fixture gate complete.
- Swift dates outside Foundation's supported calendar range use safe fallback paths; equivalence for such values was not exercised. Tests cover modern dates and DST.
- No iOS-only APIs were introduced; Foundation CGPoint and Observation compile on macOS and iOS.

## 5. Commands and results

Final validation results are appended below. Builds used `scripts/kit-test.sh` with `--disable-automatic-resolution`; SwiftPM fetched nothing. Intermediate compile failures were corrected. The full parallel run passed FeatureJournal and then stalled in DataLocalTests; it was interrupted and retried with `--no-parallel`, per the brief. The original added DST assertion failed once in a parallel run; after making its Int64 expected value explicit and adding diagnostic context, its isolated run and the subsequent full FeatureJournal run passed. No source behavior was changed to suppress it.

Warnings observed: ZIPFoundation manifest uses deprecated watchOS `.v4`; the initial clean build also emitted existing UnRAR C++ warnings. No FeatureJournal warnings in the final focused/full build logs.

## 6. Proposed IOS_PORT_PLAN.md handoff

Slice 20 logic implemented as FeatureJournal with CoreModel/CoreDatabase/DataRepository only. Record the test counts and validation outcomes below. Keep the fixture gate open pending a Kotlin runner; do not describe fixture parity as proved.

- Line 29 (reader hooks): inject the existing CoreModel JournalEventRecorder/JournalReadingSessionRecorder contracts, with RoomJournalRepository as implementation. Preserve visitStartedAtEpochMillis and explicit session syncState. Application task ownership remains with the caller.
- Line 34 (uploads): use JournalRepository's dirty/clean entry/session reads, cache replacement options and sync-state/remote-note updates. This target contains no transport or server wiring.
- Line 58 (screens): consume computePeriodOverview, the public overview/reading/layout/rating helpers and JournalFinishedList; own clock observation, review persistence, UI gestures and all deferred Compose declarations below. The app constructs the concrete repository with the shared DAOs.

### Public additions

The following inventory includes public types, members, initializers, functions and constants (protocol requirements are public through their protocol). No existing CoreModel behavior was changed.


**JavaFixedDecimal.swift**

- `public func javaFixedDecimal(_ value: Double, digits: Int) -> String {`

**JournalCoverArt.swift**

- `public func toReadableItem() -> ReadableItem {`

**JournalCurrentTime.swift**

- `public let MinClockRefreshDelayMillis: Int64 = 1_000`
- `public func millisUntilNextLocalDay(_ epochMillis: Int64, timeZone: TimeZone = .current) -> Int64 {`

**JournalFinishedLists.swift**

- `public struct JournalFinishedList: Hashable, Sendable {`
- `public var id: String`
- `public var name: String`
- `public var startedAtEpochMillis: Int64`
- `public var finishedAtEpochMillis: Int64`
- `public var bookCount: Int`
- `public var seriesCount: Int`
- `public var readMillis: Int64`
- `public var books: [ReadableItem]`
- `public init(`
- `public static func == (a: Self, b: Self) -> Bool {`
- `public func hash(into h: inout Hasher) {`
- `public func figuresLine() -> String {`
- `public func figures(zone: TimeZone = .current) -> [(String, String)] {`
- `public func datesLine(_ nowEpochMillis: Int64, zone: TimeZone = .current) -> String {`
- `public func days(zone: TimeZone = .current) -> Int64 {`

**JournalFinishes.swift**


**JournalFormatting.swift**

- `public var label: String {`
- `public func progressLabel(timeZone: TimeZone = .current) -> String {`
- `public func stars() -> String {`
- `extension SourceType { public func displayName() -> String { rawValue.displayName() } }`
- `public func displayName() -> String {`
- `public func formatShortDate(_ epochMillis: Int64, timeZone: TimeZone = .current) -> String {`
- `public func formatDateTime(_ epochMillis: Int64, timeZone: TimeZone = .current) -> String {`

**JournalLayout.swift**

- `public enum JournalSlot: CaseIterable, Hashable, Sendable {`
- `public struct JournalCellLayout: Hashable, Sendable {`
- `public var span: Int`
- `public var slots: [JournalSlot]`
- `public init(_ span: Int, _ slots: [JournalSlot]) {`
- `public struct JournalGroupLayout: Hashable, Sendable {`
- `public var label: String`
- `public var rows: [[JournalCellLayout]]`
- `public init(label: String, rows: [[JournalCellLayout]]) {`
- `public func journalLayout(month: Bool, wide: Bool, present: Set<JournalSlot>)`
- `public static func == (lhs: Self, rhs: Self) -> Bool {`
- `public func hash(into hasher: inout Hasher) {`

**JournalModels.swift**


**JournalOverviewModel.swift**

- `public func journalHeatLevel(_ value: Int, _ maxValue: Int) -> Int {`
- `public var heatValue: Int { max(Int((readingMillis + 59_999) / 60_000), eventCount > 0 ? 1 : 0) }`
- `public var finishedCount: Int { finishedBooks + finishedComics }`
- `public func startEpochMillis(timeZone: TimeZone = .current) -> Int64 {`
- `public func longLabel(timeZone: TimeZone = .current) -> String {`
- `public struct JournalReadingRun: Hashable, Sendable {`
- `public let length: Int`
- `public let first: JournalActivityDay`
- `public let last: JournalActivityDay`
- `public func rangeLabel() -> String {`
- `public func longestReadingRun(_ days: [JournalActivityDay]) -> JournalReadingRun? {`
- `public func shortMonthName(_ month: Int) -> String {`
- `public func longMonthName(_ month: Int) -> String {`
- `public struct JournalDayEntry: Hashable, Sendable {`
- `public let summary: JournalItemSummary`
- `public let finishedAtEpochMillis: Int64?`
- `public let lastReadAtEpochMillis: Int64`
- `public let pages: Int`
- `public let readingMillis: Int64`
- `public func line(timeZone: TimeZone = .current) -> String {`
- `public func dayEntries(_ day: JournalActivityDay, timeZone: TimeZone = .current)`
- `public func mediaByItemId() -> ModelStringMap<JournalMediaType> {`
- `public func facetSummaries(_ row: JournalFacetRow) -> [JournalItemSummary] {`
- `public var isEmpty: Bool {`
- `public func journalDaySummary(_ day: JournalActivityDay, _ entries: [JournalDayEntry]) -> String {`
- `public func formatJournalTime(_ epochMillis: Int64, timeZone: TimeZone = .current) -> String {`
- `public func formatJournalMinutes(_ millis: Int64) -> String {`
- `public func journalRatingStarRow(_ rating: Int) -> Int { max(1, clamped(rating, 1, 10) / 2) }`
- `public struct JournalRatingSummary: Hashable, Sendable {`
- `public let starCounts: [Int]`
- `public let count: Int`
- `public let average: Double`
- `public func journalRatingSummary(_ countsByRating: ModelOrderedMap<Int, Int>)`
- `public func formatJournalAverage(_ value: Double) -> String { javaFixedDecimal(value, digits: 1) }`
- `public struct JournalMostReadGroup: Hashable, Sendable {`
- `public let title: String`
- `public let section: JournalFacetSection`
- `public let rows: [JournalMostReadRow]`
- `public struct JournalMostReadRow: Hashable, Sendable {`
- `public let row: JournalFacetRow`
- `public let books: Int`
- `public let comics: Int`
- `public var countLabel: String {`
- `public func journalMostReadGroups(`
- `public func lastReadAtEpochMillis() -> Int64? {`
- `public static func == (lhs: Self, rhs: Self) -> Bool {`
- `public func hash(into hasher: inout Hasher) {`

**JournalPageCounting.swift**


**JournalRatingEditor.swift**

- `public let MaxRating = 10`
- `public let MaxStars = 5`
- `public let RatingStarSlotSize: CGFloat = 46`
- `public let RatingStarGap: CGFloat = 6`
- `public let FinishedStarSlotSize: CGFloat = 52`
- `public let FinishedStarGap: CGFloat = 4`
- `public let StarEntranceDelayMillis: Int64 = 220`
- `public let StarEntranceStaggerMillis: Int64 = 50`
- `public let StarEntranceScale: Float = 0.6`
- `public let JournalRatingStarsTag = "journal-rating-stars"`
- `public enum JournalRatingLayout: Hashable, Sendable { case Centered, Spread, Stacked }`
- `public func finishedStarSlotSizeFor(_ maxWidth: CGFloat) -> CGFloat {`
- `public func finishedStarSpreadGap(_ maxWidth: CGFloat, _ slot: CGFloat) -> CGFloat {`
- `public func ratingStarSlotSizeFor(_ maxWidth: CGFloat) -> CGFloat {`
- `public func ratingStarRowWidth(starSlotSize: CGFloat, starGap: CGFloat) -> CGFloat {`
- `public func journalFinishedRatingHint(selectedRating: Int?, previewRating: Int?) -> String {`
- `public func journalRatingLabel(_ rating: Int?) -> String {`
- `public func journalRatingFeedbackLabel(selectedRating: Int?, previewRating: Int?) -> String {`
- `public func journalRatingValueLabel(_ rating: Int) -> String {`
- `public func journalRatingContentDescription(displayedRating: Int?, selectedRating: Int?) -> String {`
- `public func journalRatingAccessibilityActions(selectedRating: Int?) -> [(`
- `public func ratingSelectionForRelease(`
- `public func ratingFromStarRowOffset(`
- `public func isPastTouchSlopFrom(origin: CGPoint, touchSlop: CGFloat) -> Bool {`

**JournalReadingModel.swift**

- `public struct JournalReadItem: Hashable, Sendable {`
- `public let summary: JournalItemSummary`
- `public let readingMillis: Int64`
- `public let readingDays: Int`
- `public let pages: Int`
- `public let finishedAtEpochMillis: Int64?`
- `public var needsRating: Bool { finishedAtEpochMillis != nil && summary.entry?.rating == nil }`
- `public struct JournalWhatYouRead: Hashable, Sendable {`
- `public let read: [JournalReadItem]`
- `public let opened: [JournalReadItem]`
- `public struct JournalSummary: Hashable, Sendable {`
- `public var readingMillis: Int64`
- `public var readingDays: Int`
- `public var daysSoFar: Int`
- `public var isCurrent: Bool`
- `public var currentRun: JournalReadingRun?`
- `public var longestRun: JournalReadingRun?`
- `public var finished: Int`
- `public var waitingForRating: Int`
- `public var soleFinishedTitle: String?`
- `public var bookMillis: Int64`
- `public var comicMillis: Int64`
- `public var pages: Int`
- `public var bookPages: Int`
- `public var comicPages: Int`
- `public var booksLoading: Bool = false`
- `public var millisPerReadingDay: Int64? {`
- `public func daysLine(_ period: JournalPeriod, timeZone: TimeZone = .current) -> String {`
- `public func pagesLine() -> String? {`
- `public func finishedLine() -> String? {`
- `public func paceLine() -> String? {`
- `public func whatYouRead(timeZone: TimeZone = .current) -> JournalWhatYouRead {`
- `public func summary(_ nowEpochMillis: Int64, loading: Bool = false, timeZone: TimeZone = .current)`
- `public var showsMostRead: Bool { !finishedItems.isEmpty }`
- `public func pagesBars(timeZone: TimeZone = .current) -> [JournalPagesBar] {`
- `public struct JournalPagesBar: Hashable, Sendable {`
- `public let label: String`
- `public let name: String`
- `public let pages: Int`
- `public func formatJournalCount(_ value: Int) -> String {`
- `public func formatJournalReadingTime(_ millis: Int64) -> String {`
- `public func journalReadingHours(_ buckets: [JournalTimeBucket]) -> (Int, Int)? {`
- `public func journalReadingHoursLabel(_ buckets: [JournalTimeBucket]) -> String {`
- `public func journalBusiestMonth(_ buckets: [JournalTimeBucket]) -> Int? {`
- `public var booksLoading: Bool {`
- `public var barsCompare: Bool { Set(rows.map { $0.row.count }).count > 1 }`
- `public static func == (lhs: Self, rhs: Self) -> Bool {`
- `public func hash(into hasher: inout Hasher) {`
- `public static func == (lhs: Self, rhs: Self) -> Bool {`
- `public func hash(into hasher: inout Hasher) {`

**JournalReviewState.swift**

- `@MainActor @Observable public final class JournalReviewState {`
- `public var selectedRating: Int?`
- `public var reviewText: String`
- `public init(initialRating: Int?, initialReviewText: String) {`
- `public func shouldSaveJournalReview(`

**JournalStateComputer.swift**

- `public struct JournalStateComputer: Sendable {`
- `public init(nowEpochMillis: @escaping @Sendable () -> Int64 = currentEpochMillis) {`
- `public func snapshot(`
- `public func computeItemSummaries(`
- `public func computeStats(`
- `public func computePeriodOverview(`
- `public func firstJournalAtEpochMillis() -> Int64? {`
- `public func computeActivityDays(`

**JournalStore.swift**

- `public protocol JournalStore: Sendable {`
- `public protocol JournalCatalogStore: Sendable {`
- `public final class RoomJournalRepository<J: JournalStore, C: JournalCatalogStore>:`
- `public init(`
- `public func observeSnapshot() -> ModelFlow<JournalSnapshot> {`
- `public func observeSnapshot(extraCatalogItems: ModelFlow<[ReadableItem]>) -> ModelFlow<`
- `public func observeSnapshotForCatalog(catalogItems: ModelFlow<[ReadableItem]>) -> ModelFlow<`
- `public func observeWriteState() -> ModelFlow<JournalSnapshot> {`
- `public func recordReaderProgress(input: JournalProgressInput) async throws {`
- `public func recordReadingSession(input: JournalReadingSessionInput) async throws {`
- `public func saveJournalEntry(item: ReadableItem, rating: Int?, reviewText: String) async throws {`
- `public func saveJournalEntry(item: JournalItemRef, rating: Int?, reviewText: String) async throws`
- `public func deleteItemJournal(itemId: String) async throws {`
- `public func takeBackFinishesSince(itemId: String, sinceEpochMillis: Int64) async throws {`
- `public func getReadingSessionsForItem(itemId: String) async throws -> [JournalReadingSession] {`
- `public func replaceCleanSourceJournalCache(`
- `public func getDirtyJournalEntriesForSource(sourceType: SourceType) async throws`
- `public func getCleanJournalEntriesForSource(sourceType: SourceType) async throws`
- `public func getDirtyReadingSessionsForSource(sourceType: SourceType) async throws`
- `public func markJournalEntrySyncState(itemId: String, syncState: SyncState) async throws {`
- `public func updateJournalEntryRemoteReviewNoteId(itemId: String, remoteReviewNoteId: String?)`
- `public func markReadingSessionSyncState(sessionId: String, syncState: SyncState) async throws {`

**CoreModel/JournalModels.swift visibility additions:** `public func journalCalendar() -> Calendar`; `public func periodBounds(period:nowEpochMillis:timeZone:) -> (Int64,Int64)`.

### Non-view declarations reserved for line 58

| File | Declaration | Purpose |
|---|---|---|
| JournalFinishedScreen.kt | JournalFinishedNext (item, title, label, onRead) | Next-book presentation and action. |
| JournalFinishedScreen.kt | JournalFinishedLayout | Beside/Card/Sheet variants. |
| JournalFinishedScreen.kt | journalFinishedCardLayout | Selects the card arrangement by available width. |
| JournalFinishedScreen.kt | CoverRiseDelayMillis | Delays the cover entrance. |
| JournalFinishedScreen.kt | JournalFinishedDefaults | Namespace of finished-screen geometry. |
| JournalFinishedScreen.kt | besideCardWidth, cardWidth, bandWidth, bandCoverWidth, bandCoverMargin | Wide/narrow card and cover-band dimensions. |
| JournalFinishedScreen.kt | cardCoverWidth, sheetCoverWidth, coverCornerRadius, coverRise | Cover sizes, shape, entrance distance. |
| JournalFinishedScreen.kt | sheetTop, coverGap, closeSize, closeMargin, closeClearance | Header, cover, and close-control placement. |
| JournalFinishedScreen.kt | noteGap, noteButtonHeight, noteButtonPadding, iconGap | Note control geometry. |
| JournalFinishedScreen.kt | nextGap, nextPadding, nextCoverWidth, nextCornerRadius | Next-book card geometry. |
| JournalFinishedScreen.kt | buttonHeight, buttonPadding | Finished-screen button dimensions. |
| JournalFinishedShelves.kt | JournalPeriodOverview.periodName | Month name or year for shelf copy. |
| JournalFinishedShelves.kt | CoverShelfWidth, CoverShelfCount | Cover shelf sizing/count. |
| JournalGridLayouts.kt | SplitRowPolicy | Weighted horizontal intrinsic layout. |
| JournalGridLayouts.kt | SplitRowPolicy.widths | Divides free width and assigns rounding remainder to last child. |
| JournalGridLayouts.kt | SplitRowPolicy.rowHeight | Maximum child intrinsic height at its assigned width. |
| JournalGridLayouts.kt | SplitRowPolicy.measure | Measures and places equal-height row children. |
| JournalGridLayouts.kt | SplitRowPolicy.minIntrinsicHeight, maxIntrinsicHeight | Delegates to rowHeight. |
| JournalGridLayouts.kt | SplitRowPolicy.minIntrinsicWidth, maxIntrinsicWidth | Sums intrinsic child widths and gaps. |
| JournalGridLayouts.kt | StackPolicy | Vertical layout with distributed extra height. |
| JournalGridLayouts.kt | StackPolicy.heights | Child intrinsic heights at the given width. |
| JournalGridLayouts.kt | StackPolicy.measure | Distributes extra height and places stacked children. |
| JournalGridLayouts.kt | StackPolicy.minIntrinsicHeight, maxIntrinsicHeight | Sums child heights and gaps. |
| JournalGridLayouts.kt | StackPolicy.minIntrinsicWidth, maxIntrinsicWidth | Takes the maximum child width. |
| JournalScreen.kt | None | Contains only a composable entry point. |
| JournalSheet.kt | JournalSheetPage | Sealed sheet navigation model. |
| JournalSheet.kt | JournalSheetPage.Day, Item, Name, AllNames, Finished | Carries day, item ID, facet selection, facet group, or waiting-only mode. |
| JournalSheet.kt | LazyListScope.pageTitle | Adds a title and optional summary row. |
| JournalSheet.kt | LazyListScope.dayPage | Populates a day's book entries. |
| JournalSheet.kt | LazyListScope.namePage | Populates books for a facet name. |
| JournalSheet.kt | LazyListScope.finishedPage | Populates finished-book rows. |
| JournalSheet.kt | LazyListScope.allNamesPage | Populates all names of a facet group. |
| JournalSheet.kt | itemActivityLine | Joins finish, session-count, and reading-time copy. |
| JournalSheet.kt | formatSessionDay | Formats EEE d MMM. |
| JournalSheet.kt | MaxSessionsShown | Caps visible reading sessions. |
| JournalStatsCalendars.kt | Modifier.cellSize | Sizes a cell by aspect ratio and maximum height. |
| JournalStatsCalendars.kt | JournalActivityDay.cellDescription | Accessibility date/time/finished copy. |
| JournalStatsCalendars.kt | CalendarCell (localDayKey, dayOfMonth) | Calendar grid cell data. |
| JournalStatsCalendars.kt | monthCells | Builds padded Monday-first display cells (despite the US Calendar's Sunday-first rules). |
| JournalStatsCalendars.kt | monthStartInYear | Selects a month within the year. |
| JournalStatsCalendars.kt | MonthCellAspect, MonthCellMaxHeight, MonthCellGap | Month cell geometry. |
| JournalStatsCalendars.kt | YearCellMaxHeight, YearCellGap, YearMonthGap | Year calendar geometry. |
| JournalStatsContent.kt | LazyListScope.section | Adds an animated width-constrained lazy-list section. |
| JournalStatsContent.kt | shiftPeriod | Adds a month/year and returns the new period boundary. |
| JournalStatsContent.kt | JournalPeriodOverview.monthLabel, yearLabel | Formats period headings. |
| JournalStatsContent.kt | JournalStatsScope (label, period; MONTH, YEAR) | Screen period selector model. |
| JournalStatsContent.kt | JournalMaxWidth, JournalTwoColumnMinWidth | Dashboard width constraints. |
| JournalStatsDashboard.kt | JournalPanelPadding, JournalPanelVerticalPadding | Panel insets. |
| JournalStatsDashboard.kt | figureText | Styles alphabetic units smaller within a figure. |
| JournalStatsSections.kt | JournalPeriodOverview.allRatingsSummary | Merges book/comic rating counts. |
| JournalStatsSections.kt | MostReadVisibleRows, RatingBarsMinCount | Visible facet rows and rating-bar threshold. |
| JournalWhatYouRead.kt | JournalReadItem.amount | Chooses reading-time or page-count copy. |
| JournalWhatYouRead.kt | JournalReadItem.details | Joins subtitle with Book/Comic label. |
| JournalWhatYouRead.kt | WhatYouReadRows, OpenedNamesShown | Limits visible reading/opened rows. |

Additional non-view UI declarations in the partially selected files: `JournalListCover` and `FinishedListCoverSlots` in JournalFinishedLists.kt; `RatingStarStyle` in JournalRatingEditor.kt. The remember-functions and views in those five files remain line 58's as specified.

### Final validation evidence

- `scripts/kit-test.sh --disable-automatic-resolution --filter FeatureJournalTests` — exit 0, after final formatting:

```text
✔ Test "Added: real DAO progress writes serialize and coalesce" passed after 0.009 seconds.
✔ Test "Added: saving both entry inputs preserves remote fields and source sync state" passed after 0.010 seconds.
✔ Test "Added: combine waits for every input and cancels all upstreams" passed after 0.046 seconds.
✔ Suite RoomJournalRepositoryAddedTests passed after 0.046 seconds.
✔ Test run with 99 tests in 9 suites passed after 0.046 seconds.
```

- `scripts/kit-test.sh --disable-automatic-resolution` — FeatureJournal passed; existing DataLocalTests stalled, interrupted with exit 130.
- `scripts/kit-test.sh --disable-automatic-resolution --no-parallel` — completed with exit 1: **2,200 registered tests across 24 test targets; one issue**, exclusively the documented CoreCommon sandbox preference-commit assertion. No other test target failed.

```text
✘ Test "Added: startup batch applies changes in order and preserves unrelated values" recorded an issue at LibraryPreferencesAdditionsTest.swift:66:5: Expectation failed: startup.commit(StartupPreferencesEdit([
...
✔ Suite SourceContractsAddedTest passed after 0.012 seconds.
✔ Test run with 44 tests in 3 suites passed after 0.020 seconds.
Note: Some test targets reported failures:
  - CoreCommonTests (Swift Testing)
```

- `git diff --check` — no output (clean).
- `xcrun swift-format format --in-place` — applied only to new FeatureJournal sources/tests and JavaFixedDecimal.swift, no output.
- Source scan for `try!`, `fatalError`, `precondition`, `@unchecked`, `Task.detached`, `DispatchQueue` in FeatureJournal — no matches.
- `/usr/bin/java -version` — `Unable to locate a Java Runtime.` No Kotlin fixtures claimed.

The slice is ready for independent code review and the outside-sandbox full-suite check; fixture parity remains a separate unresolved gate.

After adding explicit Hashable/Sendable conformances to the private position/key value types, the final focused command was repeated (exit 0):

```text
✔ Test "Added: saving both entry inputs preserves remote fields and source sync state" passed after 0.011 seconds.
✔ Test "Added: combine waits for every input and cancels all upstreams" passed after 0.050 seconds.
✔ Suite RoomJournalRepositoryAddedTests passed after 0.050 seconds.
✔ Test run with 99 tests in 9 suites passed after 0.050 seconds.
```
