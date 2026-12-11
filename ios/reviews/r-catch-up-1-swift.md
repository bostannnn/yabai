# Slice 61 — R catch-up, part 1

Implemented against the current checkout and `git diff 0f474ad9..HEAD -- ../core/model/src ../core/database/src`.
The full kit run completed with 2,279 tests across 24 targets: every target passed except the documented
sandbox-only startup-preferences commit assertion in `CoreCommonTests`. CoreModel: 176 tests; CoreDatabase: 69 tests.
No commits, branches, pushes, signing-setting changes, dependencies, schema changes or migrations.

## 1. Files created or changed

Production files in the two owning targets:

- [YabaiKit/Sources/CoreDatabase/CatalogSourceTypes.swift](../YabaiKit/Sources/CoreDatabase/CatalogSourceTypes.swift) — new.
- [YabaiKit/Sources/CoreDatabase/JournalEntityMappers.swift](../YabaiKit/Sources/CoreDatabase/JournalEntityMappers.swift).
- [YabaiKit/Sources/CoreDatabase/RemoteCatalogDao.swift](../YabaiKit/Sources/CoreDatabase/RemoteCatalogDao.swift).
- [YabaiKit/Sources/CoreDatabase/RemoteCatalogEntityMappers.swift](../YabaiKit/Sources/CoreDatabase/RemoteCatalogEntityMappers.swift).
- [YabaiKit/Sources/CoreDatabase/RemoteCatalogTransactions.swift](../YabaiKit/Sources/CoreDatabase/RemoteCatalogTransactions.swift).
- [YabaiKit/Sources/CoreModel/DomainModels.swift](../YabaiKit/Sources/CoreModel/DomainModels.swift).
- [YabaiKit/Sources/CoreModel/LibraryFilterPanels.swift](../YabaiKit/Sources/CoreModel/LibraryFilterPanels.swift).
- [YabaiKit/Sources/CoreModel/LibrarySeriesRoots.swift](../YabaiKit/Sources/CoreModel/LibrarySeriesRoots.swift).
- [YabaiKit/Sources/CoreModel/RemoteDownloadActionItems.swift](../YabaiKit/Sources/CoreModel/RemoteDownloadActionItems.swift).
- [YabaiKit/Sources/CoreModel/RemoteDownloadRequestScope.swift](../YabaiKit/Sources/CoreModel/RemoteDownloadRequestScope.swift).
- [YabaiKit/Sources/CoreModel/SeriesGrouping.swift](../YabaiKit/Sources/CoreModel/SeriesGrouping.swift) — new.
- [YabaiKit/Sources/CoreModel/SourceCapability.swift](../YabaiKit/Sources/CoreModel/SourceCapability.swift) — new.
- [YabaiKit/Sources/CoreModel/SourceOrder.swift](../YabaiKit/Sources/CoreModel/SourceOrder.swift) — new.
- [YabaiKit/Sources/CoreModel/SourceProfiles.swift](../YabaiKit/Sources/CoreModel/SourceProfiles.swift) — new.
- [YabaiKit/Sources/CoreModel/SourceTypeSupport.swift](../YabaiKit/Sources/CoreModel/SourceTypeSupport.swift).

Tests and fixture adapters in the two owning targets:

- [YabaiKit/Tests/CoreDatabaseTests/JournalSourceGuardTest.swift](../YabaiKit/Tests/CoreDatabaseTests/JournalSourceGuardTest.swift) — new.
- [YabaiKit/Tests/CoreDatabaseTests/MapperAndOpenTests.swift](../YabaiKit/Tests/CoreDatabaseTests/MapperAndOpenTests.swift).
- [YabaiKit/Tests/CoreDatabaseTests/RemoteCatalogEntityMappersTest.swift](../YabaiKit/Tests/CoreDatabaseTests/RemoteCatalogEntityMappersTest.swift).
- [YabaiKit/Tests/CoreDatabaseTests/RemoteCatalogGridRootsTest.swift](../YabaiKit/Tests/CoreDatabaseTests/RemoteCatalogGridRootsTest.swift).
- [YabaiKit/Tests/CoreDatabaseTests/RemoteCatalogSourceGuardTest.swift](../YabaiKit/Tests/CoreDatabaseTests/RemoteCatalogSourceGuardTest.swift) — new.
- [YabaiKit/Tests/CoreModelTests/DomainModelsFixtureTest.swift](../YabaiKit/Tests/CoreModelTests/DomainModelsFixtureTest.swift).
- [YabaiKit/Tests/CoreModelTests/FixtureSupport.swift](../YabaiKit/Tests/CoreModelTests/FixtureSupport.swift).
- [YabaiKit/Tests/CoreModelTests/LibrarySeriesRootsFixtureTest.swift](../YabaiKit/Tests/CoreModelTests/LibrarySeriesRootsFixtureTest.swift).
- [YabaiKit/Tests/CoreModelTests/LibrarySeriesRootsTest.swift](../YabaiKit/Tests/CoreModelTests/LibrarySeriesRootsTest.swift).
- [YabaiKit/Tests/CoreModelTests/ReadableItemManualReadStatusActionTest.swift](../YabaiKit/Tests/CoreModelTests/ReadableItemManualReadStatusActionTest.swift).
- [YabaiKit/Tests/CoreModelTests/ReviewFindingsTest.swift](../YabaiKit/Tests/CoreModelTests/ReviewFindingsTest.swift).
- [YabaiKit/Tests/CoreModelTests/SeriesGroupingTest.swift](../YabaiKit/Tests/CoreModelTests/SeriesGroupingTest.swift) — new.
- [YabaiKit/Tests/CoreModelTests/SourceOrderFixtureTest.swift](../YabaiKit/Tests/CoreModelTests/SourceOrderFixtureTest.swift) — new.
- [YabaiKit/Tests/CoreModelTests/SourceOrderTest.swift](../YabaiKit/Tests/CoreModelTests/SourceOrderTest.swift) — new.
- [YabaiKit/Tests/CoreModelTests/SourceProfilesFixtureTest.swift](../YabaiKit/Tests/CoreModelTests/SourceProfilesFixtureTest.swift) — new.
- [YabaiKit/Tests/CoreModelTests/SourceProfilesSwiftParityTest.swift](../YabaiKit/Tests/CoreModelTests/SourceProfilesSwiftParityTest.swift) — new.
- [YabaiKit/Tests/CoreModelTests/SourceProfilesTest.swift](../YabaiKit/Tests/CoreModelTests/SourceProfilesTest.swift) — new.
- [YabaiKit/Tests/CoreModelTests/SwiftParityTests.swift](../YabaiKit/Tests/CoreModelTests/SwiftParityTests.swift).

The caller files and every changed API call site outside these two targets are enumerated below.
This report, `reviews/slice-61.md`, is also new.

The four modified fixture JSON files and two new JSON files were present at session start, as was the modified
Android `IosFixtureWriterTest.kt`. None was edited. `Package.swift`, Android sources, `docs/`, Markdown outside
`ios/`, and `UnifiedReaderDatabase.swift` were not changed. The schema remains v37.

## 2. Kotlin files covered

- `core:model` production: `SourceCapability.kt`; `core/model/SourceProfiles.kt`, `SeriesGrouping.kt`,
  `SourceOrder.kt`, `DomainModels.kt`, `LibraryFilterPanels.kt`, `LibrarySeriesRoots.kt`,
  `RemoteDownloadActionItems.kt`, `RemoteDownloadRequestScope.kt`, `SourceTypeSupport.kt`.
- `core:database` production: `dao/CatalogSourceTypes.kt`, `dao/RemoteCatalogDao.kt`,
  `entity/RemoteCatalogEntityMappers.kt`, `entity/JournalEntityMappers.kt`. Swift's two rebuild paths live
  in `RemoteCatalogTransactions.swift` and now use `compactMap`.
- All production changes in the requested two-module diff are covered. The fixture writer was read as the
  oracle-input specification; it was already regenerated for this slice and was not changed or rerun.
- Feature/data refactor changes (profile call sites, keyed indexes, rail ordering, download-batch guards) remain
  for slice 62. No `FeatureDownloads` file required a compile repair: its own queue mapper is distinct from
  the nine renamed catalog/journal mappers and remains untouched.
- The SQL allowlist is used only by `countGridRoots()` and `getMemberItemIds(rootId:)`, matching Kotlin.
  There is no maintained 121-query list in the test sources; the earlier “121/121 identical” statement is in
  historical review reports. The two changed SQL strings now match Kotlin, including the shared allowlist.

### Public Swift API changes

Added:

- `SourceCapability` (all 11 cases); `SourceListKind` (`ReadingList`, `Shelf`).
- `SourceProfile` with all 23 properties and a public initializer; `SourceType.profile`.
- `SeriesGrouping`, with internal initializer and properties, immutable `@Sendable` cover function and
  reference equality/hash semantics, matching Kotlin's ordinary class. Its two policies remain internal.
- `AllLibraryFilterPanels` public; comic/local panel lists and all six default server URL constants internal.
- `Sequence<SourceType>.inRailOrder(_:) -> [SourceType]`.
- `seriesContainerId(sourceType:seriesKey:) throws -> String`;
  `ReadableItem.isSeriesContainer()`, `seriesGroupKey()`, `belongsToSeries(_:)`;
  `buildSeriesContainer(sourceType:seriesKey:issues:) throws -> ReadableItem`;
  `deriveSeriesGrouping(sourceType:items:) throws -> LibrarySeriesGrouping`.
- `SeriesContainerError.missingSeriesGrouping` (the existing `.emptyIssues` remains).

Removed, with no wrappers: both Kavita/Stump variants of `seriesContainerId`, `isSeriesContainer`,
`seriesGroupKey`, `belongsToSeries`, `buildSeriesContainer`, and `deriveSeriesGrouping` (12 declarations).

Renamed to `toDomainOrNull()` with optional return values:

- `LibraryEntity` and `RemoteLibraryCacheEntity` → `Library?`.
- `ReadableItemEntity`, `ReadableItemLibraryEntity`, `LibraryGridRootEntity`,
  `LibraryMemberBadgeProjection` → `ReadableItem?`.
- `JournalReadingEventEntity` → `JournalReadingEvent?`;
  `JournalReadingSessionEntity` → `JournalReadingSession?`;
  `ItemJournalEntryEntity` → `ItemJournalEntry?`.

The existing manual-status, preference-key, catalog-series-key, filter-panel, printed-page-count,
download-scope and grid-root APIs retain their signatures and now follow the profile/keyed implementation.

## 3. Tests

Current Kotlin module inventories: CoreModel has 126 `@Test` methods (97 behavior/source-rule tests and
29 fixture-writer entry points); CoreDatabase has 94 (including 35 Android migration tests).
This slice changes/ports the following 45 behavior tests; unrelated existing ports remain unchanged.

| Kotlin test file | Kotlin tests | Swift coverage |
|---|---:|---|
| `SeriesGroupingTest` | 8 | All 8 newly ported; same inputs/assertions, except reference identity as noted below |
| `SourceOrderTest` | 3 | All 3 newly ported |
| `SourceProfilesTest` | 5 | All 5 newly ported, explicit expected values independent of production profiles |
| `LibrarySeriesRootsTest` | 4 | All 4 existing ports updated to keyed calls |
| `ReadableItemManualReadStatusActionTest` | 5 | Existing 4 retained; new container case added |
| `JournalSourceGuardTest` | 2 | Both newly ported |
| `RemoteCatalogSourceGuardTest` | 6 | All 6 newly ported, using real in-memory SQLite and observations/paging |
| `RemoteCatalogEntityMappersTest` | 2 | Both existing ports updated to optional mapping |
| `RemoteCatalogGridRootsTest` | 10 | All existing assertions retained; changed mappings use `#require` as Kotlin uses `checkNotNull` |

No in-scope test was skipped. Kotlin `assertSame(items, grouping.rootItems)` is an unchanged-content assertion
in Swift because `Array` is a value type; no reference-identity contract exists on Swift arrays.
The 35 Android migration tests are outside this diff and were not ported in this slice.

Added three Swift-specific tests: profile UTF-16 equality/hashing (including asset fields), insertion order
of profile sets, and a single-pass `Sequence` for rail sorting. No new iOS-only APIs were introduced.

Added `SourceProfilesFixtureTest` and `SourceOrderFixtureTest`; updated the DomainModels and LibrarySeriesRoots
handlers and the exception adapter. Every key and every case runs; no fixture cases are excluded. Existing
download fixture handlers already consume the appended cross-source cases. All 29 fixture suites pass.

| Changed/new fixture | Functions | Cases |
|---|---:|---:|
| `DomainModels.json` | 14 | 302 |
| `LibrarySeriesRoots.json` | 2 | 70 |
| `RemoteDownloadActionItems.json` | 1 | 25 |
| `RemoteDownloadRequestScope.json` | 1 | 25 |
| `SourceProfiles.json` | 2 | 5 |
| `SourceOrder.json` | 1 | 25 |

The pre-existing Swift-only `MapperAndOpenTests` source-fallback checks now assert unknown sources are nil;
non-source enum defaults are still asserted on known LOCAL/KAVITA rows. All assertions outside CoreModel and
CoreDatabase were retained; only API calls/optional extraction changed.

## 4. Deviations and questions

- Kotlin's `requireNotNull` failure is represented by throwing `SeriesContainerError.missingSeriesGrouping`,
  mapped to `{"throws":"IllegalArgumentException"}` by the fixture runner. Missing policy is checked before
  empty issues, preserving exception precedence. Empty supported-source issue lists still throw `.emptyIssues`,
  mapped to `NoSuchElementException`. No traps or forced unwraps were added to production.
- `SourceProfile` uses existing `ModelOrderedSet` and UTF-16 helpers; `SeriesGrouping` retains identity equality.
  Explicit source checks remain around caller replacements so slice 62's refactor is not pulled into this slice.
- `containerFactory` in FeatureLibrary obtains the known source's empty-key prefix through the keyed throwing
  API, then closes over that prefix. This preserves its existing nonthrowing closure signature and output.
  Other nonthrowing optional/guarded callers use `try?` only for a source known to have a policy.
- No unresolved Kotlin/fixture behavior differences. No Android changes proposed. No design-system changes needed.

## 5. Commands and verification

- `git diff 0f474ad9..HEAD -- ../core/model/src ../core/database/src` — scope read, followed by full changed
  source/test files and the specified fixture-writer functions.
- `scripts/kit-test.sh --filter 'CoreModelTests|CoreDatabaseTests'` — passed after compile repairs:

```text
✔ Test run with 173 tests in 56 suites passed after 3.859 seconds.
✔ Test run with 69 tests in 12 suites passed after 0.419 seconds.
```

- `scripts/kit-test.sh` — built successfully, then stopped making progress in parallel `DataLocalTests`.
  Interrupted (exit 130) and retried serially, following the sandbox behavior recorded in the port plan.
- A prior build left two `.cstemp` artifacts in `.build/out/Products/Debug`, causing test-bundle signing to
  reject an invalid subcomponent. Removed those two generated temporary files and rebuilt successfully.
  No signing settings were touched.
- `scripts/kit-test.sh --no-parallel` — full run, 2,279 tests / 384 suites / 24 targets. CoreModel includes the
  three added Swift-specific tests. Every target passed except the documented sandbox-only CoreCommon assertion:

```text
✔ Test run with 176 tests in 57 suites passed after 9.145 seconds.
✔ Test run with 69 tests in 12 suites passed after 0.944 seconds.
✘ Test run with 14 tests in 3 suites failed after 0.242 seconds with 1 issue.
✔ Test run with 44 tests in 3 suites passed after 0.020 seconds.
Note: Some test targets reported failures:
  - CoreCommonTests (Swift Testing)
```

The sole failing assertion is `LibraryPreferencesAdditionsTest.swift:66`,
“Added: startup batch applies changes in order and preserves unrelated values”: `startup.commit(...)` is false.
The full serial command therefore exits 1 for the explicitly allowed sandbox exception.
No new warnings in touched targets. The full run reports only the existing ZIPFoundation manifest's deprecated
watchOS v4 warning. Earlier compilation also reported existing warnings in untouched DataGrimmory tests.

- `git diff --check` — exit 0, no output.
- Removed-API search across Swift sources/tests — no matches for any of the 12 old twins.
- Remaining `toDomain()` methods belong to unaffected API DTOs and FeatureDownloads' own mapper.
- `Package.swift` and database schema diff — empty.

## 6. Port-plan handoff

Mark line 61 implemented and ready for review: model profiles/capabilities, keyed grouping, rail-order helper,
profile-based model policies, catalog SQL/mapping guard and journal optional mapping are complete. All regenerated
fixtures pass unchanged. Schema stays v37; no dependency changes. Record the full serial suite's known
CoreCommon sandbox exception and the parallel DataLocal stall. Line 62 remains open and can proceed with the
feature/data/AppCore refactor; the call-site changes below are compatibility updates only.

## Caller-site handoff for slice 62

Each row is one changed call site outside CoreModel/CoreDatabase, with its current Swift line. Multiple calls on
one source line are described together. Multiline mapper calls are anchored at the conversion line.
No non-core file besides these 17 caller/test files was changed.

| File and line | Site and change |
|---|---|
| [YabaiKit/Sources/DataRepository/RemoteCatalogPaging.swift:76](../YabaiKit/Sources/DataRepository/RemoteCatalogPaging.swift#L76) | `load` — optional mapper; collection drops nil or lookup remains optional. |
| [YabaiKit/Sources/DataRepository/RemoteCatalogRepositories.swift:72](../YabaiKit/Sources/DataRepository/RemoteCatalogRepositories.swift#L72) | `collectLibraries` — optional mapper; collection drops nil or lookup remains optional. |
| [YabaiKit/Sources/DataRepository/RemoteCatalogRepositories.swift:83](../YabaiKit/Sources/DataRepository/RemoteCatalogRepositories.swift#L83) | `collectItems` — optional mapper; collection drops nil or lookup remains optional. |
| [YabaiKit/Sources/DataRepository/RemoteCatalogRepositories.swift:97](../YabaiKit/Sources/DataRepository/RemoteCatalogRepositories.swift#L97) | `hydrate` — optional mapper; collection drops nil or lookup remains optional. |
| [YabaiKit/Sources/DataRepository/RemoteCatalogRepositories.swift:105](../YabaiKit/Sources/DataRepository/RemoteCatalogRepositories.swift#L105) | `hydrate` — optional mapper; collection drops nil or lookup remains optional. |
| [YabaiKit/Sources/DataRepository/RemoteCatalogRepositories.swift:119](../YabaiKit/Sources/DataRepository/RemoteCatalogRepositories.swift#L119) | `seedForStartupSource` — optional mapper; collection drops nil or lookup remains optional. |
| [YabaiKit/Sources/DataRepository/RemoteCatalogRepositories.swift:130](../YabaiKit/Sources/DataRepository/RemoteCatalogRepositories.swift#L130) | `seedForStartupSource` — optional mapper; collection drops nil or lookup remains optional. |
| [YabaiKit/Sources/DataRepository/RemoteCatalogRepositories.swift:146](../YabaiKit/Sources/DataRepository/RemoteCatalogRepositories.swift#L146) | `seedItemsByIds` — optional mapper; collection drops nil or lookup remains optional. |
| [YabaiKit/Sources/DataRepository/RemoteCatalogRepositories.swift:159](../YabaiKit/Sources/DataRepository/RemoteCatalogRepositories.swift#L159) | `seedItemsByIds` — optional mapper; collection drops nil or lookup remains optional. |
| [YabaiKit/Sources/DataRepository/RemoteCatalogRepositories.swift:259](../YabaiKit/Sources/DataRepository/RemoteCatalogRepositories.swift#L259) | `getItemsForSourceType` — optional mapper; collection drops nil or lookup remains optional. |
| [YabaiKit/Sources/DataRepository/RemoteCatalogRepositories.swift:270](../YabaiKit/Sources/DataRepository/RemoteCatalogRepositories.swift#L270) | `getItemById` — optional mapper; collection drops nil or lookup remains optional. |
| [YabaiKit/Sources/DataRepository/RemoteCatalogRepositories.swift:274](../YabaiKit/Sources/DataRepository/RemoteCatalogRepositories.swift#L274) | `shelvesInputItems` — optional mapper; collection drops nil or lookup remains optional. |
| [YabaiKit/Sources/DataRepository/RemoteCatalogRepositories.swift:281](../YabaiKit/Sources/DataRepository/RemoteCatalogRepositories.swift#L281) | `getItemsByIds` — optional mapper; collection drops nil or lookup remains optional. |
| [YabaiKit/Sources/DataRepository/RemoteCatalogRepositories.swift:288](../YabaiKit/Sources/DataRepository/RemoteCatalogRepositories.swift#L288) | `getSeriesMemberItems` — keyed predicate/key with the original source check. |
| [YabaiKit/Sources/DataRepository/RemoteCatalogRepositories.swift:293](../YabaiKit/Sources/DataRepository/RemoteCatalogRepositories.swift#L293) | `getSeriesMemberItems` — optional mapper; collection drops nil or lookup remains optional. |
| [YabaiKit/Sources/DataRepository/RemoteCatalogRepositories.swift:303](../YabaiKit/Sources/DataRepository/RemoteCatalogRepositories.swift#L303) | `getMemberItemsForRoots` — optional mapper; collection drops nil or lookup remains optional. |
| [YabaiKit/Sources/DataRepository/RemoteCatalogRepositories.swift:335](../YabaiKit/Sources/DataRepository/RemoteCatalogRepositories.swift#L335) | `getCachedLibraries` — optional mapper; collection drops nil or lookup remains optional. |
| [YabaiKit/Sources/DataRepository/RemoteCatalogRepositories.swift:444](../YabaiKit/Sources/DataRepository/RemoteCatalogRepositories.swift#L444) | `seriesContainerIdOrNull` — keyed ID with the same explicit source. |
| [YabaiKit/Sources/DataRepository/RemoteCatalogRepositories.swift:445](../YabaiKit/Sources/DataRepository/RemoteCatalogRepositories.swift#L445) | `seriesContainerIdOrNull` — keyed ID with the same explicit source. |
| [YabaiKit/Sources/FeatureJournal/JournalStore.swift:98](../YabaiKit/Sources/FeatureJournal/JournalStore.swift#L98) | `observeSnapshot` — optional mapper; collection drops nil or lookup remains optional. |
| [YabaiKit/Sources/FeatureJournal/JournalStore.swift:133](../YabaiKit/Sources/FeatureJournal/JournalStore.swift#L133) | `journalInputs` — optional mapper; collection drops nil or lookup remains optional. |
| [YabaiKit/Sources/FeatureJournal/JournalStore.swift:134](../YabaiKit/Sources/FeatureJournal/JournalStore.swift#L134) | `journalInputs` — optional mapper; collection drops nil or lookup remains optional. |
| [YabaiKit/Sources/FeatureJournal/JournalStore.swift:135](../YabaiKit/Sources/FeatureJournal/JournalStore.swift#L135) | `journalInputs` — optional mapper; collection drops nil or lookup remains optional. |
| [YabaiKit/Sources/FeatureJournal/JournalStore.swift:158](../YabaiKit/Sources/FeatureJournal/JournalStore.swift#L158) | `recordReaderProgress` — optional mapper; collection drops nil or lookup remains optional. |
| [YabaiKit/Sources/FeatureJournal/JournalStore.swift:177](../YabaiKit/Sources/FeatureJournal/JournalStore.swift#L177) | `saveJournalEntry` — optional mapper; collection drops nil or lookup remains optional. |
| [YabaiKit/Sources/FeatureJournal/JournalStore.swift:191](../YabaiKit/Sources/FeatureJournal/JournalStore.swift#L191) | `saveJournalEntry` — optional mapper; collection drops nil or lookup remains optional. |
| [YabaiKit/Sources/FeatureJournal/JournalStore.swift:211](../YabaiKit/Sources/FeatureJournal/JournalStore.swift#L211) | `getReadingSessionsForItem` — optional mapper; collection drops nil or lookup remains optional. |
| [YabaiKit/Sources/FeatureJournal/JournalStore.swift:244](../YabaiKit/Sources/FeatureJournal/JournalStore.swift#L244) | `getDirtyJournalEntriesForSource` — optional mapper; collection drops nil or lookup remains optional. |
| [YabaiKit/Sources/FeatureJournal/JournalStore.swift:251](../YabaiKit/Sources/FeatureJournal/JournalStore.swift#L251) | `getCleanJournalEntriesForSource` — optional mapper; collection drops nil or lookup remains optional. |
| [YabaiKit/Sources/FeatureJournal/JournalStore.swift:258](../YabaiKit/Sources/FeatureJournal/JournalStore.swift#L258) | `getDirtyReadingSessionsForSource` — optional mapper; collection drops nil or lookup remains optional. |
| [YabaiKit/Sources/FeatureLibrary/LibraryBookPageHost.swift:20](../YabaiKit/Sources/FeatureLibrary/LibraryBookPageHost.swift#L20) | `libraryBookPageHostModel` — keyed ID with the same explicit source. |
| [YabaiKit/Sources/FeatureLibrary/LibraryBookPageHost.swift:21](../YabaiKit/Sources/FeatureLibrary/LibraryBookPageHost.swift#L21) | `libraryBookPageHostModel` — keyed ID with the same explicit source. |
| [YabaiKit/Sources/FeatureLibrary/LibraryBookPageModel.swift:22](../YabaiKit/Sources/FeatureLibrary/LibraryBookPageModel.swift#L22) | `ReadableItem.isSeriesContainer` property — keyed predicate with the original source check. |
| [YabaiKit/Sources/FeatureLibrary/LibraryDerivedStateComputer.swift:217](../YabaiKit/Sources/FeatureLibrary/LibraryDerivedStateComputer.swift#L217) | `containerFactory` — keyed ID with the same explicit source. |
| [YabaiKit/Sources/FeatureLibrary/LibraryDerivedStateComputer.swift:220](../YabaiKit/Sources/FeatureLibrary/LibraryDerivedStateComputer.swift#L220) | `containerFactory` — keyed ID with the same explicit source. |
| [YabaiKit/Sources/FeatureLibrary/LibraryDerivedStateComputer.swift:268](../YabaiKit/Sources/FeatureLibrary/LibraryDerivedStateComputer.swift#L268) | `readingStatus` — keyed predicate/key with the original source check. |
| [YabaiKit/Sources/FeatureLibrary/LibraryPageCounts.swift:15](../YabaiKit/Sources/FeatureLibrary/LibraryPageCounts.swift#L15) | `buildPageCountByItemId` — keyed predicate/key with the original source check. |
| [YabaiKit/Sources/FeatureLibrary/LibraryPageCounts.swift:17](../YabaiKit/Sources/FeatureLibrary/LibraryPageCounts.swift#L17) | `buildPageCountByItemId` — keyed predicate/key with the original source check. |
| [YabaiKit/Sources/FeatureLibrary/LibrarySeriesContinuationResolver.swift:75](../YabaiKit/Sources/FeatureLibrary/LibrarySeriesContinuationResolver.swift#L75) | `seriesIssueGroupKey` — keyed predicate/key with the original source check. |
| [YabaiKit/Sources/FeatureLibrary/LibrarySeriesContinuationResolver.swift:76](../YabaiKit/Sources/FeatureLibrary/LibrarySeriesContinuationResolver.swift#L76) | `seriesIssueGroupKey` — keyed predicate/key with the original source check. |
| [YabaiKit/Sources/FeatureLibrary/LibrarySourceIndex.swift:38](../YabaiKit/Sources/FeatureLibrary/LibrarySourceIndex.swift#L38) | `resolveDownloadActionItems` — keyed predicate/key with the original source check. |
| [YabaiKit/Sources/FeatureLibrary/LibrarySourceIndex.swift:41](../YabaiKit/Sources/FeatureLibrary/LibrarySourceIndex.swift#L41) | `resolveDownloadActionItems` — keyed predicate/key with the original source check. |
| [YabaiKit/Sources/FeatureLibrary/LibrarySourceIndex.swift:48](../YabaiKit/Sources/FeatureLibrary/LibrarySourceIndex.swift#L48) | `trackedRemoteDownloadItemIds` — keyed predicate/key with the original source check. |
| [YabaiKit/Sources/FeatureLibrary/LibrarySourceIndex.swift:49](../YabaiKit/Sources/FeatureLibrary/LibrarySourceIndex.swift#L49) | `trackedRemoteDownloadItemIds` — keyed ID with the same explicit source. |
| [YabaiKit/Sources/FeatureLibrary/LibrarySourceIndex.swift:50](../YabaiKit/Sources/FeatureLibrary/LibrarySourceIndex.swift#L50) | `trackedRemoteDownloadItemIds` — keyed predicate/key with the original source check. |
| [YabaiKit/Sources/FeatureLibrary/LibrarySourceIndex.swift:51](../YabaiKit/Sources/FeatureLibrary/LibrarySourceIndex.swift#L51) | `trackedRemoteDownloadItemIds` — keyed ID with the same explicit source. |
| [YabaiKit/Sources/FeatureLibrary/LibrarySourceIndex.swift:69](../YabaiKit/Sources/FeatureLibrary/LibrarySourceIndex.swift#L69) | `build` — keyed grouping with the same explicit source. |
| [YabaiKit/Sources/FeatureLibrary/LibrarySourceIndex.swift:70](../YabaiKit/Sources/FeatureLibrary/LibrarySourceIndex.swift#L70) | `build` — keyed grouping with the same explicit source. |
| [YabaiKit/Sources/FeatureLibrary/RemoteDownloadActionAvailability.swift:61](../YabaiKit/Sources/FeatureLibrary/RemoteDownloadActionAvailability.swift#L61) | `supportsOfflineDownload` — keyed predicate/key with the original source check. |
| [YabaiKit/Sources/FeatureLibrary/RemoteDownloadActionAvailability.swift:62](../YabaiKit/Sources/FeatureLibrary/RemoteDownloadActionAvailability.swift#L62) | `supportsOfflineDownload` — keyed predicate/key with the original source check. |
| [YabaiKit/Sources/FeatureLibraryShelves/LibraryShelvesStateComputer.swift:114](../YabaiKit/Sources/FeatureLibraryShelves/LibraryShelvesStateComputer.swift#L114) | `seriesGroupKey` — keyed predicate/key with the original source check. |
| [YabaiKit/Sources/FeatureLibraryShelves/LibraryShelvesStateComputer.swift:115](../YabaiKit/Sources/FeatureLibraryShelves/LibraryShelvesStateComputer.swift#L115) | `seriesGroupKey` — keyed predicate/key with the original source check. |
| [YabaiKit/Tests/DataRepositoryTests/RemoteCatalogRepositoriesAddedTests.swift:45](../YabaiKit/Tests/DataRepositoryTests/RemoteCatalogRepositoriesAddedTests.swift#L45) | `pagingOrderingConfigAndWindows` — optional mapper; test assertion/expected value retained. |
| [YabaiKit/Tests/DataRepositoryTests/RemoteCatalogRepositoriesAddedTests.swift:193](../YabaiKit/Tests/DataRepositoryTests/RemoteCatalogRepositoriesAddedTests.swift#L193) | `observationsPickUpWritesAndStopOnCancellation` — optional mapper; test assertion/expected value retained. |
| [YabaiKit/Tests/DataRepositoryTests/RemoteCatalogRepositoriesAddedTests.swift:197](../YabaiKit/Tests/DataRepositoryTests/RemoteCatalogRepositoriesAddedTests.swift#L197) | `observationsPickUpWritesAndStopOnCancellation` — optional mapper; test assertion/expected value retained. |
| [YabaiKit/Tests/DataRepositoryTests/RemoteCatalogRepositoriesAddedTests.swift:198](../YabaiKit/Tests/DataRepositoryTests/RemoteCatalogRepositoriesAddedTests.swift#L198) | `observationsPickUpWritesAndStopOnCancellation` — optional mapper; test assertion/expected value retained. |
| [YabaiKit/Tests/DataRepositoryTests/RemoteCatalogRepositoriesAddedTests.swift:237](../YabaiKit/Tests/DataRepositoryTests/RemoteCatalogRepositoriesAddedTests.swift#L237) | `realDaoReplaceThenReadRoundTripAndCacheIsolation` — optional mapper; test assertion/expected value retained. |
| [YabaiKit/Tests/DataRepositoryTests/RemoteCatalogRepositoriesAddedTests.swift:340](../YabaiKit/Tests/DataRepositoryTests/RemoteCatalogRepositoriesAddedTests.swift#L340) | `coldSeedCannotShrinkSourceThatGainedItems` — optional mapper; test assertion/expected value retained. |
| [YabaiKit/Tests/DataRepositoryTests/RemoteCatalogRepositoriesAddedTests.swift:343](../YabaiKit/Tests/DataRepositoryTests/RemoteCatalogRepositoriesAddedTests.swift#L343) | `coldSeedCannotShrinkSourceThatGainedItems` — optional mapper; test assertion/expected value retained. |
| [YabaiKit/Tests/DataRepositoryTests/RemoteCatalogRepositoriesAddedTests.swift:371](../YabaiKit/Tests/DataRepositoryTests/RemoteCatalogRepositoriesAddedTests.swift#L371) | `startupSeedReplacesOnlyItsSourceKeepingOthersOrder` — optional mapper; test assertion/expected value retained. |
| [YabaiKit/Tests/DataRepositoryTests/RemoteCatalogRepositoriesAddedTests.swift:372](../YabaiKit/Tests/DataRepositoryTests/RemoteCatalogRepositoriesAddedTests.swift#L372) | `startupSeedReplacesOnlyItsSourceKeepingOthersOrder` — optional mapper; test assertion/expected value retained. |
| [YabaiKit/Tests/DataRepositoryTests/RemoteCatalogRepositoriesAddedTests.swift:376](../YabaiKit/Tests/DataRepositoryTests/RemoteCatalogRepositoriesAddedTests.swift#L376) | `startupSeedReplacesOnlyItsSourceKeepingOthersOrder` — optional mapper; test assertion/expected value retained. |
| [YabaiKit/Tests/DataRepositoryTests/RemoteCatalogRepositoriesAddedTests.swift:378](../YabaiKit/Tests/DataRepositoryTests/RemoteCatalogRepositoriesAddedTests.swift#L378) | `startupSeedReplacesOnlyItsSourceKeepingOthersOrder` — optional mapper; test assertion/expected value retained. |
| [YabaiKit/Tests/DataRepositoryTests/RemoteCatalogRepositoriesAddedTests.swift:392](../YabaiKit/Tests/DataRepositoryTests/RemoteCatalogRepositoriesAddedTests.swift#L392) | `seriesMemberLookupsForContainersIssuesAndStandaloneSources` — keyed ID with the same explicit source. |
| [YabaiKit/Tests/DataRepositoryTests/RemoteCatalogRepositoriesAddedTests.swift:397](../YabaiKit/Tests/DataRepositoryTests/RemoteCatalogRepositoriesAddedTests.swift#L397) | `seriesMemberLookupsForContainersIssuesAndStandaloneSources` — optional mapper; test assertion/expected value retained. |
| [YabaiKit/Tests/DataRepositoryTests/RemoteCatalogRepositoriesAddedTests.swift:398](../YabaiKit/Tests/DataRepositoryTests/RemoteCatalogRepositoriesAddedTests.swift#L398) | `seriesMemberLookupsForContainersIssuesAndStandaloneSources` — optional mapper; test assertion/expected value retained. |
| [YabaiKit/Tests/DataRepositoryTests/RemoteCatalogRepositoriesAddedTests.swift:404](../YabaiKit/Tests/DataRepositoryTests/RemoteCatalogRepositoriesAddedTests.swift#L404) | `seriesMemberLookupsForContainersIssuesAndStandaloneSources` — optional mapper; test assertion/expected value retained. |
| [YabaiKit/Tests/DataRepositoryTests/RemoteCatalogRepositoriesAddedTests.swift:410](../YabaiKit/Tests/DataRepositoryTests/RemoteCatalogRepositoriesAddedTests.swift#L410) | `seriesMemberLookupsForContainersIssuesAndStandaloneSources` — optional mapper; test assertion/expected value retained. |
| [YabaiKit/Tests/DataRepositoryTests/RemoteCatalogRepositoriesAddedTests.swift:459](../YabaiKit/Tests/DataRepositoryTests/RemoteCatalogRepositoriesAddedTests.swift#L459) | `observationFailureOnlyStopsItsOwnCollector` — optional mapper; test assertion/expected value retained. |
| [YabaiKit/Tests/DataRepositoryTests/RemoteCatalogRepositoriesAddedTests.swift:460](../YabaiKit/Tests/DataRepositoryTests/RemoteCatalogRepositoriesAddedTests.swift#L460) | `observationFailureOnlyStopsItsOwnCollector` — optional mapper; test assertion/expected value retained. |
| [YabaiKit/Tests/DataRepositoryTests/RemoteCatalogRepositoriesAddedTests.swift:478](../YabaiKit/Tests/DataRepositoryTests/RemoteCatalogRepositoriesAddedTests.swift#L478) | `compositeOrderAndUpdates` — optional mapper; test assertion/expected value retained. |
| [YabaiKit/Tests/DataRepositoryTests/RemoteCatalogRepositoriesAddedTests.swift:479](../YabaiKit/Tests/DataRepositoryTests/RemoteCatalogRepositoriesAddedTests.swift#L479) | `compositeOrderAndUpdates` — optional mapper; test assertion/expected value retained. |
| [YabaiKit/Tests/DataRepositoryTests/RemoteCatalogRepositoriesAddedTests.swift:480](../YabaiKit/Tests/DataRepositoryTests/RemoteCatalogRepositoriesAddedTests.swift#L480) | `compositeOrderAndUpdates` — optional mapper; test assertion/expected value retained. |
| [YabaiKit/Tests/DataRepositoryTests/RemoteCatalogRepositoriesAddedTests.swift:481](../YabaiKit/Tests/DataRepositoryTests/RemoteCatalogRepositoriesAddedTests.swift#L481) | `compositeOrderAndUpdates` — optional mapper; test assertion/expected value retained. |
| [YabaiKit/Tests/DataRepositoryTests/RemoteCatalogRepositoriesTest.swift:57](../YabaiKit/Tests/DataRepositoryTests/RemoteCatalogRepositoriesTest.swift#L57) | `roomRemoteCatalogRepositoryStartupSeedReadsSelectedSourceCacheWithoutHydratingCatalog` — optional mapper; test assertion/expected value retained. |
| [YabaiKit/Tests/DataRepositoryTests/RemoteCatalogRepositoriesTest.swift:177](../YabaiKit/Tests/DataRepositoryTests/RemoteCatalogRepositoriesTest.swift#L177) | `getSeriesMemberItemsResolvesASeriesFromAContainerOrAnIssue` — keyed ID with the same explicit source. |
| [YabaiKit/Tests/FeatureJournalTests/RoomJournalRepositoryAddedTests.swift:75](../YabaiKit/Tests/FeatureJournalTests/RoomJournalRepositoryAddedTests.swift#L75) | `save` — optional mapper; test assertion/expected value retained. |
| [YabaiKit/Tests/FeatureJournalTests/RoomJournalRepositoryAddedTests.swift:84](../YabaiKit/Tests/FeatureJournalTests/RoomJournalRepositoryAddedTests.swift#L84) | `save` — optional mapper; test assertion/expected value retained. |
| [YabaiKit/Tests/FeatureLibraryTests/LibraryBookPageModelTest.swift:185](../YabaiKit/Tests/FeatureLibraryTests/LibraryBookPageModelTest.swift#L185) | `test8` — keyed container constructor, unchanged test inputs. |
| [YabaiKit/Tests/FeatureLibraryTests/LibraryBookPageModelTest.swift:300](../YabaiKit/Tests/FeatureLibraryTests/LibraryBookPageModelTest.swift#L300) | `test15` — keyed container constructor, unchanged test inputs. |
| [YabaiKit/Tests/FeatureLibraryTests/LibraryItemCardsTest.swift:95](../YabaiKit/Tests/FeatureLibraryTests/LibraryItemCardsTest.swift#L95) | `test6` — keyed container constructor, unchanged test inputs. |
| [YabaiKit/Tests/FeatureLibraryTests/LibraryItemCardsTest.swift:112](../YabaiKit/Tests/FeatureLibraryTests/LibraryItemCardsTest.swift#L112) | `test7` — keyed container constructor, unchanged test inputs. |
| [YabaiKit/Tests/FeatureLibraryTests/LibraryItemCardsTest.swift:131](../YabaiKit/Tests/FeatureLibraryTests/LibraryItemCardsTest.swift#L131) | `test8` — keyed container constructor, unchanged test inputs. |
| [YabaiKit/Tests/FeatureLibraryTests/LibraryItemCardsTest.swift:144](../YabaiKit/Tests/FeatureLibraryTests/LibraryItemCardsTest.swift#L144) | `test9` — keyed container constructor, unchanged test inputs. |
| [YabaiKit/Tests/FeatureLibraryTests/LibraryItemCardsTest.swift:152](../YabaiKit/Tests/FeatureLibraryTests/LibraryItemCardsTest.swift#L152) | `test10` — keyed container constructor, unchanged test inputs. |
| [YabaiKit/Tests/FeatureLibraryTests/LibraryItemCardsTest.swift:173](../YabaiKit/Tests/FeatureLibraryTests/LibraryItemCardsTest.swift#L173) | `test11` — keyed container constructor, unchanged test inputs. |
| [YabaiKit/Tests/FeatureLibraryTests/LibraryItemCardsTest.swift:187](../YabaiKit/Tests/FeatureLibraryTests/LibraryItemCardsTest.swift#L187) | `test12` — keyed container constructor, unchanged test inputs. |
| [YabaiKit/Tests/FeatureLibraryTests/LibraryPartTwoAddedTest.swift:199](../YabaiKit/Tests/FeatureLibraryTests/LibraryPartTwoAddedTest.swift#L199) | `bookHostContainers` — keyed container constructor, unchanged test inputs. |
| [YabaiKit/Tests/FeatureLibraryTests/LibraryPartTwoAddedTest.swift:200](../YabaiKit/Tests/FeatureLibraryTests/LibraryPartTwoAddedTest.swift#L200) | `bookHostContainers` — keyed container constructor, unchanged test inputs. |
