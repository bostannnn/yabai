# Slice 63 — Stump removal

Swift now exposes Kavita, Grimmory and Local. Stump implementation, profile and grouping are removed. Stored obsolete source names follow the existing unknown-source paths; they are not relabelled or purged.

## 1. Files created or changed

Created `reviews/stump-removal-swift.md`. Updated package wiring, the local AGENTS layout, the source enum/profiles/grouping, catalog allowlist, cover directory constants, navigation icon branch, and the library empty-state text. Updated affected tests and added removed-source persistence coverage. No Android, signing, external documentation, or retained fixture JSON edits. DataStump fixture files were deleted with their target as explicitly requested. Historical `reviews/data-stump*.md` remain.

Changed files (excluding Claude’s pre-existing regenerated JSON):

- `AGENTS.md`
- `YabaiKit/Package.swift`
- `YabaiKit/Sources/CoreDatabase/CatalogSourceTypes.swift`
- `YabaiKit/Sources/CoreModel/DomainModels.swift`
- `YabaiKit/Sources/CoreModel/ListRules.swift`
- `YabaiKit/Sources/CoreModel/SeriesGrouping.swift`
- `YabaiKit/Sources/CoreModel/SourceProfiles.swift`
- `YabaiKit/Sources/FeatureLibrary/LibraryEmptyState+Views.swift`
- `YabaiKit/Sources/FeatureLibraryCovers/RemoteCoverStorageDirectories.swift`
- `YabaiKit/Sources/FeatureNavigation/SourceNavigationMenu.swift`
- `YabaiKit/Tests/AppCoreTests/SourceContractsAddedTest.swift`
- `YabaiKit/Tests/CoreDatabaseTests/JournalSourceGuardTest.swift`
- `YabaiKit/Tests/CoreDatabaseTests/RemoteCatalogSourceGuardTest.swift`
- `YabaiKit/Tests/CoreModelTests/FixtureSupportTest.swift`
- `YabaiKit/Tests/CoreModelTests/LibrarySeriesRootsTest.swift`
- `YabaiKit/Tests/CoreModelTests/ReadableItemManualReadStatusActionTest.swift`
- `YabaiKit/Tests/CoreModelTests/ReviewFindingsTest.swift`
- `YabaiKit/Tests/CoreModelTests/SeriesGroupingTest.swift`
- `YabaiKit/Tests/CoreModelTests/SourceOrderTest.swift`
- `YabaiKit/Tests/CoreModelTests/SourceProfilesSwiftParityTest.swift`
- `YabaiKit/Tests/CoreModelTests/SourceProfilesTest.swift`
- `YabaiKit/Tests/CoreModelTests/SwiftParityTests.swift`
- `YabaiKit/Tests/DataRepositoryTests/AccessFixRoundOneTests.swift`
- `YabaiKit/Tests/DataRepositoryTests/AccessTestSupport.swift`
- `YabaiKit/Tests/DataRepositoryTests/RemoteCacheNameHelpersTests.swift`
- `YabaiKit/Tests/DataRepositoryTests/RemoteCatalogRepositoriesAddedTests.swift`
- `YabaiKit/Tests/DataRepositoryTests/RemoteCatalogRepositoriesTest.swift`
- `YabaiKit/Tests/DataRepositoryTests/RemoteCatalogSyncSupportTest.swift`
- `YabaiKit/Tests/DataRepositoryTests/RemoteServerAddressFailoverTest.swift`
- `YabaiKit/Tests/DataRepositoryTests/RemoteSourceConnectivityPolicyTest.swift`
- `YabaiKit/Tests/DataRepositoryTests/RepositoryBehaviorTests.swift`
- `YabaiKit/Tests/DataRepositoryTests/RepositoryCancellationTests.swift`
- `YabaiKit/Tests/DataRepositoryTests/RepositoryCatalogTests.swift`
- `YabaiKit/Tests/DataRepositoryTests/RepositoryConcurrencyTests.swift`
- `YabaiKit/Tests/DataRepositoryTests/SourceSessionContractsTests.swift`
- `YabaiKit/Tests/DataRepositoryTests/TestSupport.swift`
- `YabaiKit/Tests/FeatureDownloadsTests/DownloadAdaptersAddedTest.swift`
- `YabaiKit/Tests/FeatureDownloadsTests/DownloadLogicAddedTest.swift`
- `YabaiKit/Tests/FeatureDownloadsTests/UnknownDownloadSourceTest.swift`
- `YabaiKit/Tests/FeatureJournalTests/JournalSourceOrderTest.swift`
- `YabaiKit/Tests/FeatureJournalTests/UnknownJournalSourceIntegrationTest.swift`
- `YabaiKit/Tests/FeatureLibraryShelvesTests/LibraryShelvesAddedTest.swift`
- `YabaiKit/Tests/FeatureLibraryShelvesTests/LibraryShelvesStateComputerTest.swift`
- `YabaiKit/Tests/FeatureLibraryTests/LibraryBookPageModelTest.swift`
- `YabaiKit/Tests/FeatureLibraryTests/LibraryBrowsePreferencesCodecAddedTest.swift`
- `YabaiKit/Tests/FeatureLibraryTests/LibraryDerivedStateComputerTest.swift`
- `YabaiKit/Tests/FeatureLibraryTests/LibraryItemCardsTest.swift`
- `YabaiKit/Tests/FeatureLibraryTests/LibraryParityAddedTest.swift`
- `YabaiKit/Tests/FeatureLibraryTests/LibraryPartTwoAddedTest.swift`
- `YabaiKit/Tests/FeatureLibraryTests/LibraryScreenInstrumentationTests.swift`
- `YabaiKit/Tests/FeatureLibraryTests/LibraryScreens2SearchTagsAddedTests.swift`
- `YabaiKit/Tests/FeatureLibraryTests/LibraryScreens3AddedTests.swift`
- `YabaiKit/Tests/FeatureLibraryTests/LibrarySeriesStateTest.swift`
- `YabaiKit/Tests/FeatureLibraryTests/LibraryVisibleCoverPrefetcherTest.swift`
- `YabaiKit/Tests/FeatureLibraryTests/tags/LibraryTagChoiceStoreTest.swift`
- `YabaiKit/Tests/FeatureListsTests/CblImportTest.swift`
- `YabaiKit/Tests/FeatureListsTests/FeatureListsAddedTests.swift`
- `YabaiKit/Tests/FeatureListsTests/ServerShelfSourceGuardTest.swift`
- `YabaiKit/Tests/FeatureNavigationTests/SourceNavigationPreferencesStoreTest.swift`
- `YabaiKit/Tests/FeatureNavigationTests/SourceNavigationScreensTest.swift`
- `YabaiKit/Tests/FeatureNavigationTests/SourceNavigationSourcesTest.swift`
- `YabaiKit/Tests/FeatureNavigationTests/SourceNavigationStateCoordinatorTest.swift`
- `YabaiKit/Tests/FeatureNavigationTests/SourceOrderReorderTest.swift`
- `YabaiKit/Tests/FeatureReaderCoreTests/ReaderOpeningTest.swift`
- `YabaiKit/Tests/FeatureReaderPreferencesTests/ComicReaderModePreferencesStoreTest.swift`
- `YabaiKit/Tests/FeatureReaderPreferencesTests/ComicReadingDirectionPreferencesStoreTest.swift`
- `YabaiKit/Tests/FeatureSettingsTests/AddedSettingsParityTests.swift`
- `YabaiKit/Tests/FeatureSettingsTests/ServerConnectionFormTest.swift`
- `YabaiKit/Tests/FeatureSettingsTests/SettingsHubLabelsTest.swift`
- `YabaiKit/Tests/FeatureSettingsTests/SourceSettingsOrderTest.swift`
- `YabaiKit/Tests/FeatureSettingsTests/SourceStartModelTest.swift`
- `YabaiKit/Tests/FeatureSettingsTests/direction/ComicReadingDirectionLibraryRowsTest.swift`
- `YabaiKit/Tests/YabaiUITests/UISourceRules.swift`

Deleted files:

- `YabaiKit/Sources/DataRepository/StumpPartialCatalogFetchSupport.swift`
- `YabaiKit/Sources/DataStump/StumpApi.swift`
- `YabaiKit/Sources/DataStump/StumpDtos.swift`
- `YabaiKit/Sources/DataStump/StumpGraphQlResponseHandling.swift`
- `YabaiKit/Tests/DataRepositoryTests/StumpPartialCatalogFetchSupportTest.swift`
- `YabaiKit/Tests/DataStumpTests/FixtureModelAdapters.swift`
- `YabaiKit/Tests/DataStumpTests/FixtureStumpAdapters.swift`
- `YabaiKit/Tests/DataStumpTests/FixtureSupport.swift`
- `YabaiKit/Tests/DataStumpTests/Fixtures/dtos.json`
- `YabaiKit/Tests/DataStumpTests/Fixtures/graphql.json`
- `YabaiKit/Tests/DataStumpTests/Fixtures/progress.json`
- `YabaiKit/Tests/DataStumpTests/Fixtures/requests.json`
- `YabaiKit/Tests/DataStumpTests/HTTPTestSupport.swift`
- `YabaiKit/Tests/DataStumpTests/StumpDtosTest.swift`
- `YabaiKit/Tests/DataStumpTests/StumpFixtureTests.swift`
- `YabaiKit/Tests/DataStumpTests/StumpGraphQlResponseHandlingTest.swift`
- `YabaiKit/Tests/DataStumpTests/StumpPlatformTests.swift`
- `YabaiKit/Tests/DataStumpTests/StumpTransportRegressionTests.swift`

## 2. Kotlin coverage

Requested diff inspected: `git diff 09029a17..ac9a06d1 -- ../core ../data/repository ../feature ../app/src/main`. Also inspected the named Kavita progress-sync test change. Android `source/stump` and `data/stump` have no replacement.

| Kotlin main file | Swift counterpart | Result |
|---|---|---|
| `app/src/main/java/com/example/unifiedreader/AppActiveRouteStore.kt` | — | no Swift counterpart — No Swift route-store counterpart yet; legacy selected-series key cleanup remains for its future port. |
| `app/src/main/java/com/example/unifiedreader/AppLibraryAutoRefreshCoordinator.kt` | — | no Swift counterpart — No Swift counterpart yet. |
| `app/src/main/java/com/example/unifiedreader/AppListLibraryModes.kt` | — | no Swift counterpart — No Swift counterpart yet. |
| `app/src/main/java/com/example/unifiedreader/LibraryBookPageHost.kt` | `YabaiKit/Sources/FeatureLibrary/LibraryBookPageHost.swift` | no change needed — Swift has no obsolete source comment; profile-driven host resolves only Kavita containers. Tests updated. |
| `core/database/src/main/java/com/example/unifiedreader/core/database/dao/CatalogSourceTypes.kt` | `YabaiKit/Sources/CoreDatabase/CatalogSourceTypes.swift` | ported — SQL allowlist now KAVITA, GRIMMORY, LOCAL. |
| `core/model/src/main/kotlin/com/example/unifiedreader/core/model/DomainModels.kt` | `YabaiKit/Sources/CoreModel/DomainModels.swift` | ported — Remove enum member; optional raw lookup and item-prefix lookup reject the old source. |
| `core/model/src/main/kotlin/com/example/unifiedreader/core/model/LibraryFilterPanels.kt` | `YabaiKit/Sources/CoreModel/LibraryFilterPanels.swift` | no change needed — Swift does not contain the obsolete comment; profile-driven behavior needs no additional edit. |
| `core/model/src/main/kotlin/com/example/unifiedreader/core/model/LibrarySeriesRoots.kt` | `YabaiKit/Sources/CoreModel/LibrarySeriesRoots.swift` | no change needed — Swift does not contain the obsolete comment; grouping follows the remaining profile. |
| `core/model/src/main/kotlin/com/example/unifiedreader/core/model/ListRules.kt` | `YabaiKit/Sources/CoreModel/ListRules.swift` | ported — Source hint now Kavita, Grimmory, Local. |
| `core/model/src/main/kotlin/com/example/unifiedreader/core/model/SeriesGrouping.kt` | `YabaiKit/Sources/CoreModel/SeriesGrouping.swift` | ported — Remove the obsolete grouping policy. |
| `core/model/src/main/kotlin/com/example/unifiedreader/core/model/ServerTimestamps.kt` | `YabaiKit/Sources/CoreModel/ServerTimestamps.swift` | no change needed — Swift comment is already source-neutral. |
| `core/model/src/main/kotlin/com/example/unifiedreader/core/model/SourceProfiles.kt` | `YabaiKit/Sources/CoreModel/SourceProfiles.swift` | ported — Remove profile, default addresses, and enum switch branch. |
| `data/repository/src/main/kotlin/com/example/unifiedreader/RemoteCacheNames.kt` | `YabaiKit/Sources/DataRepository/RemoteCacheNames.swift` | no change needed — Swift comment is already source-neutral; cache-name behavior unchanged. |
| `feature/library-covers/src/main/java/com/example/unifiedreader/feature/library/covers/RemoteCoverStorageDirectories.kt` | `YabaiKit/Sources/FeatureLibraryCovers/RemoteCoverStorageDirectories.swift` | ported — Remove the two obsolete directory constants. |
| `feature/library/src/main/java/com/example/unifiedreader/feature/library/LibraryEmptyState.kt` | `YabaiKit/Sources/FeatureLibrary/LibraryEmptyState.swift`<br>`YabaiKit/Sources/FeatureLibrary/LibraryEmptyState+Views.swift` | ported — Exact Android empty-state text, now Kavita or Grimmory. |
| `feature/library/src/main/java/com/example/unifiedreader/feature/library/LibraryGridCoverCard.kt` | `YabaiKit/Sources/FeatureLibrary/LibraryGridCoverCard.swift` | no change needed — Swift has no obsolete server comment. |
| `feature/navigation/src/main/java/com/example/unifiedreader/feature/navigation/SourceNavigationDrawer.kt` | `YabaiKit/Sources/FeatureNavigation/SourceNavigationMenu.swift` | ported — Remove obsolete icon branch in the iPhone source-menu counterpart. |
| `feature/settings/src/main/java/com/example/unifiedreader/feature/settings/SourceSettingsEntry.kt` | `YabaiKit/Sources/FeatureSettings/SourceSettingsEntry.swift` | no change needed — Swift has no obsolete server comment; defaults follow CoreModel profiles. |

`feature/library/detekt-baseline.xml` is Android tooling, not Swift behavior. No AppStump target existed. The three unported app files above remain deferred; the ported book host already delegates to source-profile grouping and contains neither obsolete comment.

## 3. Tests

Counts below are current Kotlin `@Test` declarations in each changed test file, not expanded parameterized invocations. These are the affected test files, not a claim that every unrelated test in every module was newly ported.

| Kotlin test file | Kotlin tests at ac9a06d1 | Swift counterpart | Change / omission |
|---|---:|---|---|
| `core/database/src/test/java/com/example/unifiedreader/core/database/UnifiedReaderDatabaseMigrationTest.kt` | 35 | — | No counterpart: iOS starts at Room v37 schema with its own migration v1. The changed Android v24→25 content-type backfill never ran on iOS; historical Android migrations remain untouched. |
| `core/database/src/test/java/com/example/unifiedreader/core/database/dao/RemoteCatalogSourceGuardTest.kt` | 7 | `YabaiKit/Tests/CoreDatabaseTests/RemoteCatalogSourceGuardTest.swift` | Port new removed-source storage/visibility/paging test; all six mapper checks also run for removed and future names. |
| `core/model/src/test/java/com/example/unifiedreader/core/model/ReadableItemManualReadStatusActionTest.kt` | 4 | `YabaiKit/Tests/CoreModelTests/ReadableItemManualReadStatusActionTest.swift` | Remove the Stump-only manual-action workaround case. |
| `core/model/src/test/kotlin/com/example/unifiedreader/core/model/LibrarySeriesRootsTest.kt` | 3 | `YabaiKit/Tests/CoreModelTests/LibrarySeriesRootsTest.swift` | Remove the Stump-only collapse case. |
| `core/model/src/test/kotlin/com/example/unifiedreader/core/model/SeriesGroupingTest.kt` | 7 | `YabaiKit/Tests/CoreModelTests/SeriesGroupingTest.swift` | Only Kavita groups; delete Stump shape/fallback assertions; Grimmory is the foreign-source download item. |
| `core/model/src/test/kotlin/com/example/unifiedreader/core/model/SourceOrderTest.kt` | 3 | `YabaiKit/Tests/CoreModelTests/SourceOrderTest.swift` | Three-source declaration/default order; single-pass Swift extension uses Grimmory. |
| `core/model/src/test/kotlin/com/example/unifiedreader/core/model/SourceProfilesTest.kt` | 4 | `YabaiKit/Tests/CoreModelTests/SourceProfilesTest.swift` | Remove Stump profile case; other profiles unchanged. |
| `data/repository/src/test/kotlin/com/example/unifiedreader/RemoteAccessSessionSupportTest.kt` | 2 | `YabaiKit/Tests/DataRepositoryTests/RemoteAccessSessionSupportTest.swift` | Shared AccessTestSupport session fixture uses Grimmory. |
| `data/repository/src/test/kotlin/com/example/unifiedreader/RemoteCatalogSyncSupportTest.kt` | 5 | `YabaiKit/Tests/DataRepositoryTests/RemoteCatalogSyncSupportTest.swift` | Empty-series message uses Kavita, exactly as Android. |
| `feature/journal/src/test/java/com/example/unifiedreader/feature/journal/JournalSourceOrderTest.kt` | 3 | `YabaiKit/Tests/FeatureJournalTests/JournalSourceOrderTest.swift` | Three-source order and expected keys. |
| `feature/library-shelves/src/test/java/com/example/unifiedreader/feature/library/shelves/LibraryShelvesStateComputerTest.kt` | 10 | `YabaiKit/Tests/FeatureLibraryShelvesTests/LibraryShelvesStateComputerTest.swift` | Grimmory is the other source. |
| `feature/library/src/androidTest/java/com/example/unifiedreader/feature/library/LibraryCoverPrefetchSmokeTest.kt` | 2 | `YabaiKit/Tests/FeatureLibraryTests/LibraryScreenInstrumentationTests.swift` | Existing Swift state-level counterparts use Kavita; Compose instrumentation itself is not run on macOS. |
| `feature/library/src/test/java/com/example/unifiedreader/feature/library/LibraryBookPageModelTest.kt` | 18 | `YabaiKit/Tests/FeatureLibraryTests/LibraryBookPageModelTest.swift` | Remove Stump manual-action suppression assertion. |
| `feature/library/src/test/java/com/example/unifiedreader/feature/library/LibraryDerivedStateComputerTest.kt` | 16 | `YabaiKit/Tests/FeatureLibraryTests/LibraryDerivedStateComputerTest.swift` | Other-source cache case uses Grimmory; remove Stump-only finished-series case. |
| `feature/library/src/test/java/com/example/unifiedreader/feature/library/LibraryItemCardsTest.kt` | 11 | `YabaiKit/Tests/FeatureLibraryTests/LibraryItemCardsTest.swift` | Remove Stump prefetch assertion and two Stump container cases/helper; surviving cases unchanged. |
| `feature/library/src/test/java/com/example/unifiedreader/feature/library/LibrarySeriesStateTest.kt` | 3 | `YabaiKit/Tests/FeatureLibraryTests/LibrarySeriesStateTest.swift` | Match new Kavita-only issue map and cache test with Grimmory selected and a Kavita selection key. |
| `feature/library/src/test/java/com/example/unifiedreader/feature/library/LibraryVisibleCoverPrefetcherTest.kt` | 4 | `YabaiKit/Tests/FeatureLibraryTests/LibraryVisibleCoverPrefetcherTest.swift` | Second-server samples use Grimmory. |
| `feature/lists/src/test/java/com/example/unifiedreader/feature/lists/CblImportTest.kt` | 3 | `YabaiKit/Tests/FeatureListsTests/CblImportTest.swift` | Cross-source sample uses Grimmory; Swift tie-break regression remains meaningful. |
| `feature/navigation/src/test/java/com/example/unifiedreader/feature/navigation/SourceNavigationPreferencesStoreTest.kt` | 3 | `YabaiKit/Tests/FeatureNavigationTests/SourceNavigationPreferencesStoreTest.swift` | Three-source ordering; keep old literals deliberately as unknown-source regressions; add live stored-order test. |
| `feature/navigation/src/test/java/com/example/unifiedreader/feature/navigation/SourceNavigationSourcesTest.kt` | 5 | `YabaiKit/Tests/FeatureNavigationTests/SourceNavigationSourcesTest.swift` | Both servers connected hides Add; adapt unknown/known-session cases to two servers. |
| `feature/navigation/src/test/java/com/example/unifiedreader/feature/navigation/SourceNavigationStateCoordinatorTest.kt` | 4 | `YabaiKit/Tests/FeatureNavigationTests/SourceNavigationStateCoordinatorTest.swift` | Three-source order; moving Grimmory up now makes it first. |
| `feature/navigation/src/test/java/com/example/unifiedreader/feature/navigation/SourceOrderReorderTest.kt` | 1 | `YabaiKit/Tests/FeatureNavigationTests/SourceOrderReorderTest.swift` | Grimmory replaces Stump in partial order. |
| `feature/reader-core/src/test/java/com/example/unifiedreader/feature/reader/core/ReaderOpeningTest.kt` | 5 | `YabaiKit/Tests/FeatureReaderCoreTests/ReaderOpeningTest.swift` | Other-server failure case uses Grimmory. |
| `feature/reader-preferences/src/test/java/com/example/unifiedreader/feature/reader/preferences/ComicReaderModePreferencesStoreTest.kt` | 3 | `YabaiKit/Tests/FeatureReaderPreferencesTests/ComicReaderModePreferencesStoreTest.swift` | Use Kavita series key as Android; add opaque removed-source ID persistence test. |
| `feature/reader-preferences/src/test/java/com/example/unifiedreader/feature/reader/preferences/ComicReadingDirectionPreferencesStoreTest.kt` | 3 | `YabaiKit/Tests/FeatureReaderPreferencesTests/ComicReadingDirectionPreferencesStoreTest.swift` | Use Kavita series key as Android; add opaque removed-source ID persistence test. |
| `feature/settings/src/test/java/com/example/unifiedreader/feature/settings/ServerConnectionFormTest.kt` | 6 | `YabaiKit/Tests/FeatureSettingsTests/ServerConnectionFormTest.swift` | Delete Stump address assertions. |
| `feature/settings/src/test/java/com/example/unifiedreader/feature/settings/SettingsHubLabelsTest.kt` | 10 | `YabaiKit/Tests/FeatureSettingsTests/SettingsHubLabelsTest.swift` | Grimmory label/status samples. |
| `feature/settings/src/test/java/com/example/unifiedreader/feature/settings/SourceSettingsOrderTest.kt` | 3 | `YabaiKit/Tests/FeatureSettingsTests/SourceSettingsOrderTest.swift` | Two remote entries and three-source order; action forwarding assertions retained. |
| `feature/settings/src/test/java/com/example/unifiedreader/feature/settings/SourceStartModelTest.kt` | 6 | `YabaiKit/Tests/FeatureSettingsTests/SourceStartModelTest.swift` | Grimmory failure label. |
| `feature/settings/src/test/java/com/example/unifiedreader/feature/settings/direction/ComicReadingDirectionLibraryRowsTest.kt` | 5 | `YabaiKit/Tests/FeatureSettingsTests/direction/ComicReadingDirectionLibraryRowsTest.swift` | Other-source comic library is Grimmory. |
| `source/kavita/src/test/java/com/example/unifiedreader/KavitaProgressSyncSupportTest.kt` | 13 | — | No Swift counterpart / AppKavita target yet; leave for the source port. |

Affected Kotlin files contain 207 test declarations: 159 in files with Swift counterparts and 48 in files without counterparts (Android migration history and deferred Kavita progress sync). The prefetch instrumentation maps to the existing state-level Swift tests; native Compose rendering is not run here. Stump-only deleted tests intentionally have no replacement. DataStump had 12 Kotlin tests (8 DTO, 4 GraphQL); its removed Swift target contained 33 test declarations including fixture/platform/transport additions. The one Kotlin partial-catalog recovery test and its Swift counterpart are deleted, along with eight Swift-only recovery/cancellation/concurrency tests and their now-unused helpers. Seven other Stump-only Kotlin cases were deleted from the core model and library test files, matching Android. See per-target execution results below for Swift test counts.

Inventory of former Stump test usages (includes Swift-only Added, parity, concurrency, cancellation and regression cases as well as ports):

| Swift test file | Test function | Disposition |
|---|---|---|
| `YabaiKit/Tests/AppCoreTests/SourceContractsAddedTest.swift` | `addedSecondSyncTimeStoreReadsFirstWrite` | Retained with supported-source samples / three-source ordering; assertions maintained. |
| `YabaiKit/Tests/CoreModelTests/LibrarySeriesRootsTest.swift` | `case3` | Removed: only exercised deleted Stump behavior. |
| `YabaiKit/Tests/CoreModelTests/ReadableItemManualReadStatusActionTest.swift` | `case1` | Removed: only exercised deleted Stump behavior. |
| `YabaiKit/Tests/CoreModelTests/ReviewFindingsTest.swift` | `finding3EmptyStumpContainerThrows` | Removed: only exercised deleted Stump behavior. |
| `YabaiKit/Tests/CoreModelTests/ReviewFindingsTest.swift` | `finding4JournalMapsKeepInsertionOrder` | Retained surviving assertions; removed obsolete Stump grouping/profile branch. |
| `YabaiKit/Tests/CoreModelTests/ReviewFindingsTest.swift` | `finding5SelectedDownloadIdComesFirst` | Retained surviving assertions; removed obsolete Stump grouping/profile branch. |
| `YabaiKit/Tests/CoreModelTests/SeriesGroupingTest.swift` | `stumpShape` | Removed: only exercised deleted Stump behavior. |
| `YabaiKit/Tests/CoreModelTests/SeriesGroupingTest.swift` | `coversAndWording` | Retained with supported-source samples / three-source ordering; assertions maintained. |
| `YabaiKit/Tests/CoreModelTests/SeriesGroupingTest.swift` | `downloadMembers` | Retained with supported-source samples / three-source ordering; assertions maintained. |
| `YabaiKit/Tests/CoreModelTests/SeriesGroupingTest.swift` | `catalogBooks` | Retained with supported-source samples / three-source ordering; assertions maintained. |
| `YabaiKit/Tests/CoreModelTests/SourceOrderTest.swift` | `nonDefaultOrder` | Retained with supported-source samples / three-source ordering; assertions maintained. |
| `YabaiKit/Tests/CoreModelTests/SourceOrderTest.swift` | `missingSources` | Retained with supported-source samples / three-source ordering; assertions maintained. |
| `YabaiKit/Tests/CoreModelTests/SourceOrderTest.swift` | `singlePassSequence` | Retained with supported-source samples / three-source ordering; assertions maintained. |
| `YabaiKit/Tests/CoreModelTests/SourceProfilesSwiftParityTest.swift` | `orderedProfileSets` | Remote stream order uses Kavita; remaining profile assertions unchanged. |
| `YabaiKit/Tests/CoreModelTests/SourceProfilesTest.swift` | `case2` | Removed: only exercised deleted Stump behavior. |
| `YabaiKit/Tests/CoreModelTests/SwiftParityTests.swift` | `seriesContainersPreserveSourceSpecificCoversAndAggregates` | Retained surviving assertions; removed obsolete Stump grouping/profile branch. |
| `YabaiKit/Tests/CoreModelTests/SwiftParityTests.swift` | `rootsDownloadsAndFacetEntriesKeepMembership` | Retained with supported-source samples / three-source ordering; assertions maintained. |
| `YabaiKit/Tests/DataRepositoryTests/AccessFixRoundOneTests.swift` | `cancelledFailoverDoesNotRetryPersistOrRecordFailure` | Retained with supported-source samples / three-source ordering; assertions maintained. |
| `YabaiKit/Tests/DataRepositoryTests/AccessFixRoundOneTests.swift` | `cancelledPushLoopRethrowsBeforeRecordingFailure` | Retained with supported-source samples / three-source ordering; assertions maintained. |
| `YabaiKit/Tests/DataRepositoryTests/RemoteCacheNameHelpersTests.swift` | `alternateNamesPreserveOrderDedupeAndExcludeBaseAndWrongSource` | Uses Grimmory session/item and its thumbnail URL shape; keeps alternate-address ordering/deduplication/foreign-source assertions. |
| `YabaiKit/Tests/DataRepositoryTests/RemoteCatalogRepositoriesAddedTests.swift` | `startupSeedReplacesOnlyItsSourceKeepingOthersOrder` | Retained with supported-source samples / three-source ordering; assertions maintained. |
| `YabaiKit/Tests/DataRepositoryTests/RemoteCatalogRepositoriesAddedTests.swift` | `seriesMemberLookupsForContainersIssuesAndStandaloneSources` | Retained surviving assertions; removed obsolete Stump grouping/profile branch. |
| `YabaiKit/Tests/DataRepositoryTests/RemoteCatalogRepositoriesTest.swift` | `roomRemoteCatalogRepositoryStartupSeedReadsSelectedSourceCacheWithoutHydratingCatalog` | Retained with supported-source samples / three-source ordering; assertions maintained. |
| `YabaiKit/Tests/DataRepositoryTests/RemoteCatalogSyncSupportTest.swift` | `fetchSeriesEntriesWithProgressReportsEmptySource` | Retained with supported-source samples / three-source ordering; assertions maintained. |
| `YabaiKit/Tests/DataRepositoryTests/RemoteServerAddressFailoverTest.swift` | `knownPathsAreSourceSpecificAndWholeMatches` | Retained Kavita/Grimmory paths; deleted Stump-only URL samples. |
| `YabaiKit/Tests/DataRepositoryTests/RemoteSourceConnectivityPolicyTest.swift` | `failureRecordingSyncAggregationAndSourceIsolation` | Two phases retain both attempted-source failure handling and unattempted-source isolation. |
| `YabaiKit/Tests/DataRepositoryTests/RepositoryBehaviorTests.swift` | `registryDispatchAndFailures` | Retained; Kavita is the other remote server; unsupported actions use a Kavita series container. |
| `YabaiKit/Tests/DataRepositoryTests/RepositoryBehaviorTests.swift` | `artifactOrderingAndCapabilities` | Retained; Kavita is the other remote server; unsupported actions use a Kavita series container. |
| `YabaiKit/Tests/DataRepositoryTests/RepositoryBehaviorTests.swift` | `journalRegistryAndSave` | Retained; Kavita is the other remote server; unsupported actions use a Kavita series container. |
| `YabaiKit/Tests/DataRepositoryTests/RepositoryBehaviorTests.swift` | `readStatusUnsupportedAndErrors` | Unsupported action covered by a Kavita series container; local-save/error assertions retained. |
| `YabaiKit/Tests/DataRepositoryTests/RepositoryBehaviorTests.swift` | `keepUploadsOrderAndStates` | Retained; Kavita is the other remote server; unsupported actions use a Kavita series container. |
| `YabaiKit/Tests/DataRepositoryTests/RepositoryCancellationTests.swift` | `cancelledStumpWithSuccessfulChildren` | Removed: only exercised deleted Stump behavior. |
| `YabaiKit/Tests/DataRepositoryTests/RepositoryCancellationTests.swift` | `cancelledStumpDuringCacheRecovery` | Removed: only exercised deleted Stump behavior. |
| `YabaiKit/Tests/DataRepositoryTests/RepositoryCancellationTests.swift` | `cancelledStumpWithEmptySeries` | Removed: only exercised deleted Stump behavior. |
| `YabaiKit/Tests/DataRepositoryTests/RepositoryCatalogTests.swift` | `literalIdentityAndValueTypes` | Retained with supported-source samples / three-source ordering; assertions maintained. |
| `YabaiKit/Tests/DataRepositoryTests/RepositoryCatalogTests.swift` | `writerDefaults` | Retained with supported-source samples / three-source ordering; assertions maintained. |
| `YabaiKit/Tests/DataRepositoryTests/RepositoryCatalogTests.swift` | `stumpEmptyAndComplete` | Removed: only exercised deleted Stump behavior. |
| `YabaiKit/Tests/DataRepositoryTests/RepositoryCatalogTests.swift` | `stumpPreservationAndWarnings` | Removed: only exercised deleted Stump behavior. |
| `YabaiKit/Tests/DataRepositoryTests/RepositoryCatalogTests.swift` | `stumpOuterErrors` | Removed: only exercised deleted Stump behavior. |
| `YabaiKit/Tests/DataRepositoryTests/RepositoryConcurrencyTests.swift` | `exactProgressCounts` | Retained with supported-source samples / three-source ordering; assertions maintained. |
| `YabaiKit/Tests/DataRepositoryTests/RepositoryConcurrencyTests.swift` | `stumpOrderAndLimit` | Removed: only exercised deleted Stump behavior. |
| `YabaiKit/Tests/DataRepositoryTests/RepositoryConcurrencyTests.swift` | `stumpFatalErrors` | Removed: only exercised deleted Stump behavior. |
| `YabaiKit/Tests/DataRepositoryTests/SourceSessionContractsTests.swift` | `activeSessionAndForSourceFilterWithoutReordering` | Retained with supported-source samples / three-source ordering; assertions maintained. |
| `YabaiKit/Tests/DataRepositoryTests/StumpPartialCatalogFetchSupportTest.swift` | `partialSeriesDetailFailuresPreserveCachedEntriesForAffectedStumpSeries` | Removed: only exercised deleted Stump behavior. |
| `YabaiKit/Tests/FeatureDownloadsTests/DownloadAdaptersAddedTest.swift` | `added_localAvailabilityWithoutReadCache` | Retained with supported-source samples / three-source ordering; assertions maintained. |
| `YabaiKit/Tests/FeatureDownloadsTests/DownloadAdaptersAddedTest.swift` | `added_sideEffectCallsOnlyFirstMatchingSync` | Retained with supported-source samples / three-source ordering; assertions maintained. |
| `YabaiKit/Tests/FeatureDownloadsTests/DownloadLogicAddedTest.swift` | `added_batchFilteringMixedSourcesAndSchedulingGate` | Retained with supported-source samples / three-source ordering; assertions maintained. |
| `YabaiKit/Tests/FeatureDownloadsTests/DownloadLogicAddedTest.swift` | `added_waitingSourcesKeepFirstSeenOrderAndQueuedCancelIsImmediate` | Retained with supported-source samples / three-source ordering; assertions maintained. |
| `YabaiKit/Tests/FeatureJournalTests/JournalSourceOrderTest.swift` | `missingSources` | Retained with supported-source samples / three-source ordering; assertions maintained. |
| `YabaiKit/Tests/FeatureLibraryShelvesTests/LibraryShelvesAddedTest.swift` | `sourceAndTies` | Retained Local and Grimmory branches; deleted obsolete third source. |
| `YabaiKit/Tests/FeatureLibraryShelvesTests/LibraryShelvesStateComputerTest.swift` | `continueReading` | Retained with supported-source samples / three-source ordering; assertions maintained. |
| `YabaiKit/Tests/FeatureLibraryTests/LibraryBookPageModelTest.swift` | `test17` | Retained with supported-source samples / three-source ordering; assertions maintained. |
| `YabaiKit/Tests/FeatureLibraryTests/LibraryDerivedStateComputerTest.swift` | `test0` | Retained with supported-source samples / three-source ordering; assertions maintained. |
| `YabaiKit/Tests/FeatureLibraryTests/LibraryDerivedStateComputerTest.swift` | `test11` | Removed: only exercised deleted Stump behavior. |
| `YabaiKit/Tests/FeatureLibraryTests/LibraryItemCardsTest.swift` | `test5` | Retained with supported-source samples / three-source ordering; assertions maintained. |
| `YabaiKit/Tests/FeatureLibraryTests/LibraryItemCardsTest.swift` | `test7` | Removed: only exercised deleted Stump behavior. |
| `YabaiKit/Tests/FeatureLibraryTests/LibraryItemCardsTest.swift` | `test8` | Removed: only exercised deleted Stump behavior. |
| `YabaiKit/Tests/FeatureLibraryTests/LibraryItemCardsTest.swift` | `test12` | Retained with supported-source samples / three-source ordering; assertions maintained. |
| `YabaiKit/Tests/FeatureLibraryTests/LibraryParityAddedTest.swift` | `orderedCoordinator` | Retained with supported-source samples / three-source ordering; assertions maintained. |
| `YabaiKit/Tests/FeatureLibraryTests/LibraryPartTwoAddedTest.swift` | `bookHostLookup` | Retained with supported-source samples / three-source ordering; assertions maintained. |
| `YabaiKit/Tests/FeatureLibraryTests/LibraryPartTwoAddedTest.swift` | `bookHostContainers` | Retained surviving assertions; removed obsolete Stump grouping/profile branch. |
| `YabaiKit/Tests/FeatureLibraryTests/LibraryScreenInstrumentationTests.swift` | `changed_prefetch_key_is_fetched_again_on_the_next_visible_pass` | Uses Kavita, matching Android. |
| `YabaiKit/Tests/FeatureLibraryTests/LibraryScreenInstrumentationTests.swift` | `cover_generation_change_fetches_visible_covers_again_without_an_item_change` | Retained with supported-source samples / three-source ordering; assertions maintained. |
| `YabaiKit/Tests/FeatureLibraryTests/LibraryScreens2SearchTagsAddedTests.swift` | `added_tags_page_loading_source_order_threshold_accept_and_source_scope` | Retained with supported-source samples / three-source ordering; assertions maintained. |
| `YabaiKit/Tests/FeatureLibraryTests/LibraryScreens3AddedTests.swift` | `added_action_tiles_conditions_partial_download_and_removals_at_end` | Deleted Stump-only action suppression assertion; retained all surviving state assertions. |
| `YabaiKit/Tests/FeatureLibraryTests/LibrarySeriesStateTest.swift` | `indexKeepsSelectionsSeparate` | Retained with supported-source samples / three-source ordering; assertions maintained. |
| `YabaiKit/Tests/FeatureLibraryTests/LibrarySeriesStateTest.swift` | `browseKeys` | Retained with supported-source samples / three-source ordering; assertions maintained. |
| `YabaiKit/Tests/FeatureLibraryTests/LibrarySeriesStateTest.swift` | `selectionCache` | Retained with supported-source samples / three-source ordering; assertions maintained. |
| `YabaiKit/Tests/FeatureLibraryTests/LibrarySeriesStateTest.swift` | `literalSelectionCacheKeys` | Retained with supported-source samples / three-source ordering; assertions maintained. |
| `YabaiKit/Tests/FeatureLibraryTests/LibraryVisibleCoverPrefetcherTest.swift` | `test3` | Retained with supported-source samples / three-source ordering; assertions maintained. |
| `YabaiKit/Tests/FeatureListsTests/CblImportTest.swift` | `match` | Retained with supported-source samples / three-source ordering; assertions maintained. |
| `YabaiKit/Tests/FeatureListsTests/CblImportTest.swift` | `emptyCblVolumeUsesKotlinAgreement` | Retained with supported-source samples / three-source ordering; assertions maintained. |
| `YabaiKit/Tests/FeatureListsTests/FeatureListsAddedTests.swift` | `records` | Retained with supported-source samples / three-source ordering; assertions maintained. |
| `YabaiKit/Tests/FeatureNavigationTests/SourceNavigationPreferencesStoreTest.swift` | `startupPersistence` | Retained with supported-source samples / three-source ordering; assertions maintained. |
| `YabaiKit/Tests/FeatureNavigationTests/SourceNavigationPreferencesStoreTest.swift` | `startupNormalization` | Retained with supported-source samples / three-source ordering; assertions maintained. |
| `YabaiKit/Tests/FeatureNavigationTests/SourceNavigationPreferencesStoreTest.swift` | `sourceParsing` | Old stored literals now test the unknown-source path; retained parsing/order assertions. |
| `YabaiKit/Tests/FeatureNavigationTests/SourceNavigationPreferencesStoreTest.swift` | `ioRetry` | Retained with supported-source samples / three-source ordering; assertions maintained. |
| `YabaiKit/Tests/FeatureNavigationTests/SourceNavigationPreferencesStoreTest.swift` | `connectedSources` | Old stored literals now test the unknown-source path; retained parsing/order assertions. |
| `YabaiKit/Tests/FeatureNavigationTests/SourceNavigationPreferencesStoreTest.swift` | `commitVersusApply` | Retained with supported-source samples / three-source ordering; assertions maintained. |
| `YabaiKit/Tests/FeatureNavigationTests/SourceNavigationScreensTest.swift` | `destinations` | Retained with supported-source samples / three-source ordering; assertions maintained. |
| `YabaiKit/Tests/FeatureNavigationTests/SourceNavigationScreensTest.swift` | `menu` | Retained with supported-source samples / three-source ordering; assertions maintained. |
| `YabaiKit/Tests/FeatureNavigationTests/SourceNavigationScreensTest.swift` | `reorder` | Retained with supported-source samples / three-source ordering; assertions maintained. |
| `YabaiKit/Tests/FeatureNavigationTests/SourceNavigationSourcesTest.swift` | `addServer` | Retained with supported-source samples / three-source ordering; assertions maintained. |
| `YabaiKit/Tests/FeatureNavigationTests/SourceNavigationSourcesTest.swift` | `loadedSession` | Retained with supported-source samples / three-source ordering; assertions maintained. |
| `YabaiKit/Tests/FeatureNavigationTests/SourceNavigationSourcesTest.swift` | `unknownSession` | Retained with supported-source samples / three-source ordering; assertions maintained. |
| `YabaiKit/Tests/FeatureNavigationTests/SourceNavigationSourcesTest.swift` | `recordAfterLoading` | Retained with supported-source samples / three-source ordering; assertions maintained. |
| `YabaiKit/Tests/FeatureNavigationTests/SourceNavigationStateCoordinatorTest.swift` | `restore` | Retained with supported-source samples / three-source ordering; assertions maintained. |
| `YabaiKit/Tests/FeatureNavigationTests/SourceNavigationStateCoordinatorTest.swift` | `move` | Retained with supported-source samples / three-source ordering; assertions maintained. |
| `YabaiKit/Tests/FeatureNavigationTests/SourceNavigationStateCoordinatorTest.swift` | `persist` | Retained with supported-source samples / three-source ordering; assertions maintained. |
| `YabaiKit/Tests/FeatureNavigationTests/SourceNavigationStateCoordinatorTest.swift` | `reorder` | Retained with supported-source samples / three-source ordering; assertions maintained. |
| `YabaiKit/Tests/FeatureNavigationTests/SourceOrderReorderTest.swift` | `normalize` | Retained with supported-source samples / three-source ordering; assertions maintained. |
| `YabaiKit/Tests/FeatureReaderCoreTests/ReaderOpeningTest.swift` | `reasons` | Retained with supported-source samples / three-source ordering; assertions maintained. |
| `YabaiKit/Tests/FeatureReaderPreferencesTests/ComicReaderModePreferencesStoreTest.swift` | `removal` | Uses Kavita, matching Android. |
| `YabaiKit/Tests/FeatureReaderPreferencesTests/ComicReadingDirectionPreferencesStoreTest.swift` | `removal` | Uses Kavita, matching Android. |
| `YabaiKit/Tests/FeatureSettingsTests/AddedSettingsParityTests.swift` | `goneRows` | Retained with supported-source samples / three-source ordering; assertions maintained. |
| `YabaiKit/Tests/FeatureSettingsTests/AddedSettingsParityTests.swift` | `modeRows` | Retained with supported-source samples / three-source ordering; assertions maintained. |
| `YabaiKit/Tests/FeatureSettingsTests/AddedSettingsParityTests.swift` | `statusAndChoices` | Retained with supported-source samples / three-source ordering; assertions maintained. |
| `YabaiKit/Tests/FeatureSettingsTests/ServerConnectionFormTest.swift` | `test1` | Retained with supported-source samples / three-source ordering; assertions maintained. |
| `YabaiKit/Tests/FeatureSettingsTests/SettingsHubLabelsTest.swift` | `test3` | Retained with supported-source samples / three-source ordering; assertions maintained. |
| `YabaiKit/Tests/FeatureSettingsTests/SettingsHubLabelsTest.swift` | `test7` | Retained with supported-source samples / three-source ordering; assertions maintained. |
| `YabaiKit/Tests/FeatureSettingsTests/SourceSettingsOrderTest.swift` | `entriesFollowOrder` | Retained with supported-source samples / three-source ordering; assertions maintained. |
| `YabaiKit/Tests/FeatureSettingsTests/SourceSettingsOrderTest.swift` | `missingFromSavedOrder` | Retained with supported-source samples / three-source ordering; assertions maintained. |
| `YabaiKit/Tests/FeatureSettingsTests/SourceSettingsOrderTest.swift` | `summaryOrder` | Three-source labels and order. |
| `YabaiKit/Tests/FeatureSettingsTests/SourceStartModelTest.swift` | `test4` | Retained with supported-source samples / three-source ordering; assertions maintained. |
| `YabaiKit/Tests/FeatureSettingsTests/direction/ComicReadingDirectionLibraryRowsTest.swift` | `test4` | Retained with supported-source samples / three-source ordering; assertions maintained. |

### Persisted source readers and regressions

| Store / decoder | Test names | Expected old-value behavior |
|---|---|---|
| Catalog entities, cache, projections and DAO paging | `RemoteCatalogSourceGuardTest.removedSourceRowsStayOnDisk`, `sixMappers(unknown:)` | Unknown, excluded from mapped lists/counts/pages; raw rows retained. |
| Journal event/session/entry mappers | `JournalSourceGuardTest.knownAndUnknownSources(unknownSource:)` | All three return nil. |
| Journal repository snapshots/cache | `UnknownJournalSourceIntegrationTest.unknownSourcesOmitted`, `cacheRefreshPreservesHiddenRows` (both parameterized) | Hidden from counts/write state; raw rows retained through known-source refresh. |
| Download queue outer source and encoded nested action sources | `UnknownDownloadSourceTest.roundTripsAndHiddenBatches`, `observedLists`, `hiddenRowsSurvive` (all parameterized) | Hide whole batch, preserve stored rows/files through retry/remove/clear actions. |
| Server shelves | `ServerShelfSourceGuardTest.sources`, `offline` (parameterized) | Drop unknown shelf from mapped list, retain stored row. |
| Source order startup/live preferences and connected snapshots | `SourceNavigationPreferencesStoreTest.sourceParsing`, `removedSourceLiveOrder`, `connectedSources` | Ignore removed names, normalize known order, keep disk data on read. |
| Library browse source-keyed preferences | `LibraryBrowsePreferencesCodecAddedTest.removedSourcePreferencesAreIgnored` | Iterate known sources, omit obsolete keys. |
| Library tag-choice database store | `LibraryTagChoiceStoreTest.removedSourceChoices` | Unknown source omitted from published sortings; raw database row retained. |
| Comic reader mode library/series preferences | `ComicReaderModePreferencesStoreTest.removedSourceKeysArePreserved` | Opaque IDs are preserved, as in Kotlin; no SourceType decoding occurs. |
| Comic direction library/series preferences | `ComicReadingDirectionPreferencesStoreTest.removedSourceKeysArePreserved` | Same opaque-ID behavior. |
| User-list entries, list source visibility preferences, smart-list filters and route snapshot | `FeatureListsAddedTests.removedSourcePersistence` | Drop obsolete entries/choices, keep rows/settings; unknown filter becomes nil / All. |
| Source sync timestamps | `SourceContractsAddedTest.addedRemovedSourceSyncTimeIsHiddenAndKept` | Ignore obsolete key in published map, preserve its stored value on known-source writes. |
| Settings page key | `AddedSettingsParityTests.removedSourceSettingsPageIsUnknown` | Unknown page returns nil. |
| Enum raw strings, item-ID prefixes, tagged fixture JSON | `FixtureSupportTest.removedSourceNamesAreUnknownWithoutTrapping`; regenerated `DomainModels`/`ListRules` fixtures | Raw lookup/prefix return nil; a typed fixture enum throws `FixtureFailure`, never traps. |

`SourceType` has no Codable conformance in this checkout, and no store decodes it with JSONDecoder. Codable route snapshots store string keys and use their guarded lookup on restore. ReaderCore per-item state and reader mode/direction keys are opaque IDs, not source enum serializers. No broad Codable fallback or replacement source was introduced.

## 4. Deviations and questions

No intended behavior change beyond Android’s removal. The remaining servers retain existing profile facts, ordering and capabilities. No new targets or dependencies. No new iOS-only API. Android historical migrations are unchanged; iOS has no counterparts to rewrite. The existing kit schema is Room v37’s shape with its own v1 migration.

Reader mode/direction keys deliberately remain opaque and preserved: adding a source parser there would diverge from Kotlin. BookOrbit is not added as a supported source.

## 5. Commands and verification

All 15 touched targets passed their filtered runs. Swift Testing reported **1,582 tests**, with **13 pre-existing skips** listed below; this slice adds no skips. Ten new test declarations cover the Kotlin removed-catalog case plus nine Swift persistence/decoder regressions; nine existing unknown-source tests are parameterized over both BOOKORBIT and STUMP. Existing navigation parser cases also retain duplicate-known-name coverage alongside the removed name.

Commands:

```sh
git diff 09029a17..ac9a06d1 -- ../core ../data/repository ../feature ../app/src/main
scripts/kit-test.sh --disable-automatic-resolution --filter CoreModelTests
# Separately, once per target listed below (all test products had been built):
scripts/kit-test.sh --skip-build --disable-automatic-resolution --filter <TargetTests>
# DataRepository rebuilt and rerun after fixing its expected Grimmory URL:
scripts/kit-test.sh --disable-automatic-resolution --filter DataRepositoryTests
```

| Filter | Final output line |
|---|---|
| `CoreModelTests` | `✔ Test run with 172 tests in 57 suites passed after 10.155 seconds.` |
| `CoreDatabaseTests` | `✔ Test run with 70 tests in 12 suites passed after 0.710 seconds.` |
| `DataRepositoryTests` | `✔ Test run with 155 tests in 25 suites passed after 0.254 seconds.` |
| `FeatureLibraryTests` | `✔ Test run with 366 tests in 68 suites passed after 5.198 seconds.` |
| `FeatureLibraryCoversTests` | `✔ Test run with 32 tests in 6 suites passed after 0.233 seconds.` |
| `FeatureLibraryShelvesTests` | `✔ Test run with 68 tests in 15 suites passed after 0.699 seconds.` |
| `FeatureNavigationTests` | `✔ Test run with 21 tests in 5 suites passed after 0.013 seconds.` |
| `FeatureSettingsTests` | `✔ Test run with 78 tests in 16 suites passed after 0.013 seconds.` |
| `FeatureJournalTests` | `✔ Test run with 137 tests in 15 suites passed after 2.377 seconds.` |
| `FeatureListsTests` | `✔ Test run with 73 tests in 15 suites passed after 0.052 seconds.` |
| `FeatureReaderCoreTests` | `✔ Test run with 114 tests in 21 suites passed after 0.912 seconds.` |
| `FeatureReaderPreferencesTests` | `✔ Test run with 37 tests in 9 suites passed after 0.017 seconds.` |
| `FeatureDownloadsTests` | `✔ Test run with 83 tests in 11 suites passed after 0.132 seconds.` |
| `AppCoreTests` | `✔ Test run with 49 tests in 4 suites passed after 0.015 seconds.` |
| `YabaiUITests` | `✔ Test run with 127 tests in 21 suites passed after 1.857 seconds.` |

Pre-existing skips (unchanged):

- `CoreModelTests`: "no runCatching inside suspend code" skipped: "Kotlin source-scanning rule across Android modules; Swift cancellation behavior is tested in SwiftParityTests."
- `CoreModelTests`: "the scanner finds runCatching in suspend functions and coroutine blocks only" skipped: "Tests the Kotlin syntax scanner, which has no Swift runtime equivalent."
- `DataRepositoryTests`: realKeychainRoundTripIsolationAndAccessibility() skipped.
- `FeatureLibraryTests`: readyEmptyTopContentContractDoesNotLeaveDelayedGridShift_device() skipped: "Requires iPhone UI automation to compare the first lazy-grid card's native bounds across the held animation clock; the mounted Mac test checks the actual slot and heading/grid boundary."
- `FeatureLibraryTests`: grid_library_loading_state_uses_grid_skeleton_device() skipped: "Requires iPhone UI automation for the skeleton tag inside the native lazy grid; macOS hides skeleton children from accessibility. The active test renders the screen's state-driven branch."
- `FeatureLibraryShelvesTests`: readingCardDetailsOpensTheBookPage() skipped: "Stale Kotlin assertion expects CONTINUE READING; current LibraryReadingCardText.kt renders the sentence-case headline verbatim."
- `FeatureLibraryShelvesTests`: reading_card_shows_issue_title_and_page() skipped: "Stale Kotlin assertion: current Kotlin uses series as primary and joins issue title with page (LibraryReadingCard.kt:83,123; LibraryReadingCardModel.kt)."
- `FeatureLibraryShelvesTests`: loading_transition_does_not_show_stale_shelves_for_new_browse_context() skipped: "Stale Kotlin exact-text assertion expects standalone Chapter/Page nodes; current Kotlin joins them. See added_current_kotlin_loading_transition."
- `FeatureSettingsTests`: "legacy shared preferences migrate into data store" skipped: "No older iOS install: no legacy SharedPreferences or migration, per the port decision."
- `FeatureSettingsTests`: "only expanded windows keep the hub beside the page" skipped: "No window size classes on the phone; pages always push over the hub."
- `FeatureSettingsTests`: "tablet portrait on the emulator stacks and landscape keeps the side pane" skipped: "No window size classes on the phone; pages always push over the hub."
- `FeatureReaderCoreTests`: "Added (slice 49 check): frames at three times the canvas scale curl in canvas units" skipped: "No Metal device is visible in this sandbox; run on the Mac outside it"
- `FeatureReaderCoreTests`: "Added: Metal compiles and renders outside flat front and the roll" skipped: "No Metal device is visible in this sandbox; run on the Mac outside it"

The Keychain test is opt-in via `YABAI_KEYCHAIN_TESTS=1`. The two Metal cases require a visible Metal device. The native iPhone/Compose checks and the documented stale Android UI assertions remain as previously configured. Full-suite and simulator runs were not attempted, as requested. CoreCommon was not touched or run, so its known sandbox-only commit failure is not part of this result.

Final build, from `ios/YabaiKit`:

```sh
CLANG_MODULE_CACHE_PATH="$PWD/.build/module-cache" \
SWIFTPM_MODULECACHE_OVERRIDE="$PWD/.build/module-cache" \
swift build --disable-sandbox --disable-automatic-resolution \
  --cache-path "$PWD/.build/spm-cache" \
  --config-path "$PWD/.build/spm-config" \
  --security-path "$PWD/.build/spm-security"
```

Final output: `Build complete! (3,15 secs)`. No new warnings in touched targets. The pinned ZIPFoundation manifest emits its existing watchOS `.v4` deprecation warning. The initial test-product compilation also reported existing unnecessary `try`/`await` warnings in untouched DataGrimmory tests.

The first standard filtered invocation failed while SwiftPM attempted remote updates through the unavailable proxy. An offline `--skip-update` retry reached GRDB's optional submodule initialization and failed there. The existing GRDB checkout's HEAD exactly matched Package.resolved; registering that checkout in local `.build/workspace-state.json` allowed the build to use the cached dependencies. No pinned versions or dependency source files changed. The new list test initially used the wrong observation helper; it was corrected to the existing `mapListsFlow` adapter. One stale expected cover URL was corrected to Grimmory's path; the final DataRepository rerun passed.

`git diff --check` completed with no output. Production source/package scan has zero Stump hits. The 20 regenerated CoreModel JSON files and two Android fixture-writer changes visible in git status are Claude's pre-existing changes; this slice did not edit them. No commit, branch, push, signing change, or change outside ios was made.

### Remaining literal inventory

Command: `grep -rni stump YabaiKit --exclude-dir=.build`. The ignored `.build` directory contains generated copies of fixtures, tests, binaries and index data; it is excluded from the source audit. Every remaining source-tree hit is listed below, grouped by file and exact line numbers:

| File and lines | Why each hit remains |
|---|---|
| `YabaiKit/Tests/FeatureSettingsTests/AddedSettingsParityTests.swift:11` | Old settings route key must resolve to no page. |
| `YabaiKit/Tests/FeatureNavigationTests/SourceNavigationPreferencesStoreTest.swift:38,44,48,93` | Old saved order and connected-source names are ignored, including duplicate removed names; known duplicates/order still tested. |
| `YabaiKit/Tests/CoreDatabaseTests/RemoteCatalogSourceGuardTest.swift:17,19,41` | New Kotlin removed-source storage/paging case and all-six-mapper argument. |
| `YabaiKit/Tests/CoreDatabaseTests/JournalSourceGuardTest.swift:6` | Removed-name argument for all three journal mappers. |
| `YabaiKit/Tests/CoreModelTests/FixtureSupportTest.swift:7,8,9` | Optional raw lookup/item prefix rejection and throwing tagged fixture enum decode. |
| `YabaiKit/Tests/CoreModelTests/Fixtures/DomainModels.json:10443` | Unchanged oracle input: obsolete item-ID prefix produces unknown source. |
| `YabaiKit/Tests/CoreModelTests/Fixtures/ListRules.json:8449,8455,8457` | Unchanged oracle case name/input/output: unknown enum text keeps its raw display value. |
| `YabaiKit/Tests/FeatureJournalTests/UnknownJournalSourceIntegrationTest.swift:9,48` | Removed-name arguments for snapshot filtering and raw-row preservation. |
| `YabaiKit/Tests/FeatureLibraryTests/LibraryBrowsePreferencesCodecAddedTest.swift:55,56,59` | Obsolete source-keyed preferences ignored by the codec without rewriting stored text. |
| `YabaiKit/Tests/FeatureLibraryTests/tags/LibraryTagChoiceStoreTest.swift:9,14` | Obsolete tag-choice database row hidden but retained. |
| `YabaiKit/Tests/FeatureDownloadsTests/UnknownDownloadSourceTest.swift:9,38,59` | Removed-name arguments for outer/nested sources, observed counts, raw-row/file preservation. |
| `YabaiKit/Tests/AppCoreTests/SourceContractsAddedTest.swift:11,16` | Obsolete sync timestamp key is hidden but not deleted by a known-source write. |
| `YabaiKit/Tests/FeatureListsTests/ServerShelfSourceGuardTest.swift:8,42` | Removed-name arguments for shelf mapping and offline row preservation. |
| `YabaiKit/Tests/FeatureListsTests/FeatureListsAddedTests.swift:12,19,23,25,26,32,33,34,35` | Old user-list rows, source choices, smart filter and route keys are rejected/hidden without purging stored rows/settings. |
| `YabaiKit/Tests/FeatureReaderPreferencesTests/ComicReaderModePreferencesStoreTest.swift:12,13` | Opaque old library/series IDs stay preserved, matching Kotlin (no enum parse). |
| `YabaiKit/Tests/FeatureReaderPreferencesTests/ComicReadingDirectionPreferencesStoreTest.swift:12,13` | Same opaque-key preservation for direction preferences. |


## 6. Suggested IOS_PORT_PLAN.md update

Mark the Swift work for slice 63 complete (15 filtered targets passed; final build passed): Stump removed from Swift and package wiring; supported sources Kavita, Grimmory, Local; removed-source data hidden and retained; source-specific Stump queue items/targets are obsolete. The pending app route-store port must clear the old selected-series preference key per Android. Record the filtered target results above; full suite and simulator remain for Claude outside this sandbox. Do not mark deferred app/source files as ported.

## 7. Fix by Claude after the review (`reviews/stump-removal.md`)

The review found no production mismatch and three test findings; Claude fixed them directly (smaller than a Codex round):

- P2 `DownloadLogicAddedTest.added_waitingSourcesKeepFirstSeenOrderAndQueuedCancelIsImmediate`: with two servers the
  paused and the running entry shared Grimmory, so dropping the status filter went unnoticed. Added a case of its own:
  queued Kavita plus running-only Grimmory gives `[KAVITA]`.
- P2 `SourceNavigationStateCoordinatorTest.reorder` (Swift-only): only Kavita is connected now, so startup must skip
  Grimmory moved first (`startupSource == .KAVITA`), as the Stump version did.
- P3 `LibraryVisibleCoverPrefetcherTest.remoteItem`: Kavita, as the Kotlin helper at `ac9a06d1`.

`FeatureDownloadsTests` 83, `FeatureNavigationTests` 21, `FeatureLibraryTests` 366 pass after the fix.
