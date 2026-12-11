# Slice 62 — R catch-up, part 2

Implementation follows `git diff 0f474ad9..09029a17` (Release 0.47.0 → 0.49.0), including moved-file content comparisons. CoreModel/CoreDatabase and fixtures remain exactly as delivered by slice 61. No package/dependency, Android, signing, branch, commit or push changes.

## 1. Files created or changed

Owners: feature logic stays in its existing feature; shared session/cache/catalog support stays in DataRepository; source-neutral connection and execution contracts stay in AppCore. Reader memory request values remain in FeatureReaderComics with their existing consumers. No lane-B screen file was edited.

- `YabaiKit/Sources/AppCore/AppProgressSyncNoticeController.swift` — removed/renamed.
- `YabaiKit/Sources/AppCore/AppViewModelSupport.swift` — removed/renamed.
- `YabaiKit/Sources/AppCore/AssociateNotNull.swift` — created.
- `YabaiKit/Sources/AppCore/ProgressPushWarningMessage.swift` — created.
- `YabaiKit/Sources/AppCore/RemoteServerAddressPreference.swift` — created.
- `YabaiKit/Sources/AppCore/RemoteSource.swift` — created.
- `YabaiKit/Sources/AppCore/RemoteSourceConnectionSupport.swift` — created.
- `YabaiKit/Sources/AppCore/RemoteSourceErrorMessage.swift` — created.
- `YabaiKit/Sources/AppCore/RemoteSourceHealthCheck.swift` — created.
- `YabaiKit/Sources/AppCore/RemoteSourcePreparation.swift` — created.
- `YabaiKit/Sources/AppCore/RemoteSourceSessionFlow.swift` — created.
- `YabaiKit/Sources/AppCore/TypedRemoteSource.swift` — created.
- `YabaiKit/Sources/DataRepository/RemoteCacheNameHelpers.swift` — removed/renamed.
- `YabaiKit/Sources/DataRepository/RemoteCacheNames.swift` — created.
- `YabaiKit/Sources/DataRepository/RemoteCatalogPaging.swift` — changed.
- `YabaiKit/Sources/DataRepository/RemoteCatalogRepositories.swift` — changed.
- `YabaiKit/Sources/DataRepository/RemoteServerAddressFailover.swift` — changed.
- `YabaiKit/Sources/FeatureDownloads/DownloadEntryEntityMapper.swift` — changed.
- `YabaiKit/Sources/FeatureDownloads/DownloadQueueStore.swift` — changed.
- `YabaiKit/Sources/FeatureDownloads/RemoteItemLocalAvailability.swift` — changed.
- `YabaiKit/Sources/FeatureJournal/JournalSourceOrder.swift` — created.
- `YabaiKit/Sources/FeatureJournal/JournalStateComputer.swift` — changed.
- `YabaiKit/Sources/FeatureJournal/JournalStore.swift` — changed.
- `YabaiKit/Sources/FeatureLibrary/LibraryBookPageHost.swift` — changed.
- `YabaiKit/Sources/FeatureLibrary/LibraryBookPageModel.swift` — changed.
- `YabaiKit/Sources/FeatureLibrary/LibraryCoverPreloadTargets.swift` — changed.
- `YabaiKit/Sources/FeatureLibrary/LibraryDerivedState.swift` — changed.
- `YabaiKit/Sources/FeatureLibrary/LibraryDerivedStateComputer.swift` — changed.
- `YabaiKit/Sources/FeatureLibrary/LibraryPageCounts.swift` — changed.
- `YabaiKit/Sources/FeatureLibrary/LibrarySeriesContinuationResolver.swift` — changed.
- `YabaiKit/Sources/FeatureLibrary/LibrarySourceIndex.swift` — changed.
- `YabaiKit/Sources/FeatureLibrary/RemoteDownloadActionAvailability.swift` — changed.
- `YabaiKit/Sources/FeatureLibraryShelves/LibraryShelvesStateComputer.swift` — changed.
- `YabaiKit/Sources/FeatureNavigation/SourceNavigationPreferencesStore.swift` — changed.
- `YabaiKit/Sources/FeatureReaderComics/ReaderMemoryTrim.swift` — changed.
- `YabaiKit/Sources/FeatureReaderComics/ReaderMemoryTrimRequest.swift` — created.
- `YabaiKit/Sources/FeatureSettings/SettingsScreen.swift` — removed/renamed.
- `YabaiKit/Sources/FeatureSettings/SourceSettingsEntry.swift` — changed.
- `YabaiKit/Sources/FeatureSettings/SourceStartFlow.swift` — changed.
- `YabaiKit/Tests/AppCoreTests/TypedRemoteSourceTest.swift` — created.
- `YabaiKit/Tests/DataRepositoryTests/RemoteCacheNamesTest.swift` — created.
- `YabaiKit/Tests/FeatureDownloadsTests/DownloadAdaptersAddedTest.swift` — changed.
- `YabaiKit/Tests/FeatureDownloadsTests/DownloadPersistenceAddedTest.swift` — changed.
- `YabaiKit/Tests/FeatureDownloadsTests/UnknownDownloadSourceTest.swift` — created.
- `YabaiKit/Tests/FeatureJournalTests/JournalSourceOrderTest.swift` — created.
- `YabaiKit/Tests/FeatureJournalTests/UnknownJournalSourceIntegrationTest.swift` — created.
- `YabaiKit/Tests/FeatureLibraryTests/LibraryDerivedStateComputerTest.swift` — changed.
- `YabaiKit/Tests/FeatureLibraryTests/LibrarySeriesStateTest.swift` — created.
- `YabaiKit/Tests/FeatureLibraryTests/LibraryWindowBadgesTest.swift` — changed.
- `YabaiKit/Tests/FeatureSettingsTests/SourceSettingsOrderTest.swift` — created.

Removed production names: `AppViewModelSupport.swift`, `AppProgressSyncNoticeController.swift`, `RemoteCacheNameHelpers.swift`. Their surviving contents are in the new owning files shown above. `SettingsScreen.swift` contained only the obsolete six URL constants; those defaults now come from the already-ported CoreModel profiles.

## 2. Kotlin coverage and exclusions

This table covers Kotlin changes in the requested modules, mapped app portions, and explicitly deferred source/core contracts. Paths are relative to the repository root. Moved files have both their old and new locations listed when present in the diff. Android build scripts/baselines are outside the Swift port. CoreModel/CoreDatabase were slice 61 and are excluded here. The unchanged data API clients are verified separately below.

| Kotlin file | Swift counterpart | Result |
|---|---|---|
| `app/src/main/java/com/example/unifiedreader/AppProgressSyncNoticeController.kt` | `YabaiKit/Sources/AppCore/ProgressPushWarningMessage.swift` | ported warning-message extraction only; controller remains deferred |
| `app/src/main/java/com/example/unifiedreader/AppViewModelSupport.kt` | `YabaiKit/Sources/AppCore/RemoteSourceConnectionSupport.swift`<br>`YabaiKit/Sources/AppCore/RemoteSourceErrorMessage.swift`<br>`YabaiKit/Sources/AppCore/AssociateNotNull.swift` | ported named extractions; associateNotNull preserved separately; app UI-state aliases/server adapters remain deferred |
| `app/src/main/java/com/example/unifiedreader/BookDescriptionRepository.kt` | `YabaiKit/Sources/FeatureLibrary/BookDescriptionRepository.swift` | no change needed — injected source lookup was already neutral; no Hilt constructor is ported |
| `app/src/main/java/com/example/unifiedreader/ComicPageMemoryCaches.kt` | `YabaiKit/Sources/FeatureReaderComics/ComicPageMemoryCaches.swift` | no change needed — Kotlin visibility only; both Swift cache consumers already live in FeatureReaderComics |
| `app/src/main/java/com/example/unifiedreader/ComicPagePrefetchJobs.kt` | `YabaiKit/Sources/FeatureReaderComics/ComicPagePrefetchJobs.swift` | no change needed — Kotlin visibility only; both Swift consumers already live in FeatureReaderComics |
| `app/src/main/java/com/example/unifiedreader/DownloadedRemoteComicCacheInvalidationDispatcher.kt` | `YabaiKit/Sources/FeatureReaderComics/DownloadedRemoteComicCacheInvalidationDispatcher.swift` | no change needed — moved verbatim; existing Swift owning target retained |
| `app/src/main/java/com/example/unifiedreader/EncryptedCredentialStore.kt` | `YabaiKit/Sources/DataRepository/KeychainCredentialStore.swift` | no change needed — Keychain adaptation retained; Android cipher/preferences are not ported |
| `app/src/main/java/com/example/unifiedreader/EncryptedSourceSessionStore.kt` | `YabaiKit/Sources/DataRepository/KeychainSourceSessionStore.swift` | no change needed — move unchanged; Keychain adaptation retained |
| `app/src/main/java/com/example/unifiedreader/GrimmoryCacheHelpers.kt` | `YabaiKit/Sources/DataRepository/RemoteCacheNames.swift` | ported shared cache-name portion to RemoteCacheNames; server-specific declarations remain unported/out of scope |
| `app/src/main/java/com/example/unifiedreader/LibraryBookPageHost.kt` | `YabaiKit/Sources/FeatureLibrary/LibraryBookPageHost.swift` | ported |
| `app/src/main/java/com/example/unifiedreader/ReaderMemoryTrim.kt` | `YabaiKit/Sources/FeatureReaderComics/ReaderMemoryTrim.swift` | ported |
| `app/src/main/java/com/example/unifiedreader/RemoteAccessSessionSupport.kt` | `YabaiKit/Sources/DataRepository/RemoteAccessSessionSupport.swift` | no change needed — public Swift API already matches; Kotlin changes are visibility for cross-module/inline use |
| `app/src/main/java/com/example/unifiedreader/RemoteCatalogRepositories.kt` | `YabaiKit/Sources/DataRepository/RemoteCatalogRepositories.swift` | ported |
| `app/src/main/java/com/example/unifiedreader/RemoteComicPageSource.kt` | `YabaiKit/Sources/FeatureReaderComics/RemoteComicPageSource.swift` | no change needed — moved verbatim; public Swift driver/base already in this target |
| `app/src/main/java/com/example/unifiedreader/RemoteCoordinatorSupport.kt` | `YabaiKit/Sources/AppCore/RemoteCoordinatorSupport.swift` | no change needed — public Swift surface already matches the Kotlin visibility-only move |
| `app/src/main/java/com/example/unifiedreader/RemoteDocumentDownloadRepository.kt` | `YabaiKit/Sources/FeatureDownloads/RemoteDocumentDownloadRepository.swift` | no change needed — moved verbatim; stays in FeatureDownloads as instructed |
| `app/src/main/java/com/example/unifiedreader/RemoteItemLocalAvailability.kt` | `YabaiKit/Sources/FeatureDownloads/RemoteItemLocalAvailability.swift` | ported — source-keyed cache lookup over the existing lower-level read-cache probe; no deferred SourceDocumentReadCache contract added |
| `app/src/main/java/com/example/unifiedreader/RemoteServerAddressFailover.kt` | `YabaiKit/Sources/DataRepository/RemoteServerAddressFailover.swift` | ported |
| `app/src/main/java/com/example/unifiedreader/RemoteSourceConnectivityPolicy.kt` | `YabaiKit/Sources/DataRepository/RemoteSourceConnectivityPolicy.swift` | no change needed — moved unchanged |
| `app/src/main/java/com/example/unifiedreader/ServerBaseUrlValidation.kt` | `YabaiKit/Sources/DataRepository/ServerBaseUrlValidation.swift` | no change needed — validation and public warning/functions already ported |
| `app/src/main/java/com/example/unifiedreader/SourceSessionContracts.kt` | `YabaiKit/Sources/DataRepository/SourceSessionContracts.swift` | no change needed — public session protocols/helpers already ported |
| `app/src/main/java/com/example/unifiedreader/SourceSyncResults.kt` | `YabaiKit/Sources/AppCore/SourceSyncResults.swift` | no change needed — public Swift surface already matches the Kotlin visibility-only move; typed Ready projection is in TypedRemoteSource.swift |
| `app/src/main/java/com/example/unifiedreader/TokenRefresh.kt` | `YabaiKit/Sources/DataRepository/TokenRefresh.swift` | no change needed — public Swift API already matches Kotlin visibility-only move |
| `app/src/test/java/com/example/unifiedreader/ComicPagePrefetchJobsTest.kt` | `YabaiKit/Tests/FeatureReaderComicsTests/ComicPagePrefetchJobsTest.swift` | no change needed — existing port matches the moved/changed Kotlin surface |
| `app/src/test/java/com/example/unifiedreader/EncryptedSourceSessionStoreTest.kt` | `YabaiKit/Tests/DataRepositoryTests/KeychainSourceSessionStoreTests.swift` | no change needed — all 3 cases already ported using injected secure storage; Android ciphertext assertions remain platform-adapted |
| `app/src/test/java/com/example/unifiedreader/RemoteAccessSessionSupportTest.kt` | `YabaiKit/Tests/DataRepositoryTests/RemoteAccessSessionSupportTest.swift` | no change needed — existing port matches the moved/changed Kotlin surface |
| `app/src/test/java/com/example/unifiedreader/RemoteCatalogRepositoriesTest.kt` | `YabaiKit/Tests/DataRepositoryTests/RemoteCatalogRepositoriesTest.swift` | no change needed — existing port matches the moved/changed Kotlin surface |
| `app/src/test/java/com/example/unifiedreader/RemoteCoordinatorSupportTest.kt` | `YabaiKit/Tests/AppCoreTests/RemoteCoordinatorSupportTest.swift` | no change needed — existing port matches the moved/changed Kotlin surface |
| `app/src/test/java/com/example/unifiedreader/RemoteDocumentDownloadRepositoryTest.kt` | `YabaiKit/Tests/FeatureDownloadsTests/RemoteDocumentDownloadRepositoryTest.swift` | no change needed — existing port matches the moved/changed Kotlin surface |
| `app/src/test/java/com/example/unifiedreader/RemoteServerAddressFailoverTest.kt` | `YabaiKit/Tests/DataRepositoryTests/RemoteServerAddressFailoverTest.swift` | no change needed — existing port matches the moved/changed Kotlin surface |
| `app/src/test/java/com/example/unifiedreader/RemoteSourceConnectivityPolicyTest.kt` | `YabaiKit/Tests/DataRepositoryTests/RemoteSourceConnectivityPolicyTest.swift` | no change needed — existing port matches the moved/changed Kotlin surface |
| `app/src/test/java/com/example/unifiedreader/UnknownJournalSourceIntegrationTest.kt` | `YabaiKit/Tests/FeatureJournalTests/UnknownJournalSourceIntegrationTest.swift` | ported repository/count/write-state case and cache-preservation portion; server push calls/timestamp assertions deferred to server slices |
| `data/repository/src/main/kotlin/com/example/unifiedreader/EncryptedCredentialStore.kt` | `YabaiKit/Sources/DataRepository/KeychainCredentialStore.swift` | no change needed — Keychain adaptation retained; Android cipher/preferences are not ported |
| `data/repository/src/main/kotlin/com/example/unifiedreader/EncryptedSourceSessionStore.kt` | `YabaiKit/Sources/DataRepository/KeychainSourceSessionStore.swift` | no change needed — move unchanged; Keychain adaptation retained |
| `data/repository/src/main/kotlin/com/example/unifiedreader/GrimmoryCredentialCipher.kt` | — | out of scope (Keychain is the required iOS storage; no cipher/preferences port) |
| `data/repository/src/main/kotlin/com/example/unifiedreader/RemoteAccessSessionSupport.kt` | `YabaiKit/Sources/DataRepository/RemoteAccessSessionSupport.swift` | no change needed — public Swift API already matches; Kotlin changes are visibility for cross-module/inline use |
| `data/repository/src/main/kotlin/com/example/unifiedreader/RemoteCacheNames.kt` | `YabaiKit/Sources/DataRepository/RemoteCacheNames.swift` | ported |
| `data/repository/src/main/kotlin/com/example/unifiedreader/RemoteServerAddressFailover.kt` | `YabaiKit/Sources/DataRepository/RemoteServerAddressFailover.swift` | ported |
| `data/repository/src/main/kotlin/com/example/unifiedreader/RemoteSourceConnectivityPolicy.kt` | `YabaiKit/Sources/DataRepository/RemoteSourceConnectivityPolicy.swift` | no change needed — moved unchanged |
| `data/repository/src/main/kotlin/com/example/unifiedreader/ServerBaseUrlValidation.kt` | `YabaiKit/Sources/DataRepository/ServerBaseUrlValidation.swift` | no change needed — validation and public warning/functions already ported |
| `data/repository/src/main/kotlin/com/example/unifiedreader/SourceSessionContracts.kt` | `YabaiKit/Sources/DataRepository/SourceSessionContracts.swift` | no change needed — public session protocols/helpers already ported |
| `data/repository/src/main/kotlin/com/example/unifiedreader/StumpPartialCatalogFetchSupport.kt` | `YabaiKit/Sources/DataRepository/StumpPartialCatalogFetchSupport.swift` | no change needed — moved verbatim; server-owned Swift copy deliberately waits for line 42 in DataRepository |
| `data/repository/src/main/kotlin/com/example/unifiedreader/TokenRefresh.kt` | `YabaiKit/Sources/DataRepository/TokenRefresh.swift` | no change needed — public Swift API already matches Kotlin visibility-only move |
| `data/repository/src/test/kotlin/com/example/unifiedreader/EncryptedSourceSessionStoreTest.kt` | `YabaiKit/Tests/DataRepositoryTests/KeychainSourceSessionStoreTests.swift` | no change needed — all 3 cases already ported using injected secure storage; Android ciphertext assertions remain platform-adapted |
| `data/repository/src/test/kotlin/com/example/unifiedreader/RemoteAccessSessionSupportTest.kt` | `YabaiKit/Tests/DataRepositoryTests/RemoteAccessSessionSupportTest.swift` | no change needed — existing port matches the moved/changed Kotlin surface |
| `data/repository/src/test/kotlin/com/example/unifiedreader/RemoteServerAddressFailoverTest.kt` | `YabaiKit/Tests/DataRepositoryTests/RemoteServerAddressFailoverTest.swift` | no change needed — existing port matches the moved/changed Kotlin surface |
| `data/repository/src/test/kotlin/com/example/unifiedreader/RemoteSourceConnectivityPolicyTest.kt` | `YabaiKit/Tests/DataRepositoryTests/RemoteSourceConnectivityPolicyTest.swift` | no change needed — existing port matches the moved/changed Kotlin surface |
| `data/repository/src/test/kotlin/com/example/unifiedreader/StumpPartialCatalogFetchSupportTest.kt` | `YabaiKit/Tests/DataRepositoryTests/StumpPartialCatalogFetchSupportTest.swift` | no change needed — moved verbatim; existing Swift tests retained |
| `feature/downloads/src/main/java/com/example/unifiedreader/feature/downloads/DownloadEntryEntityMapper.kt` | `YabaiKit/Sources/FeatureDownloads/DownloadEntryEntityMapper.swift` | ported |
| `feature/downloads/src/main/java/com/example/unifiedreader/feature/downloads/DownloadQueueStore.kt` | `YabaiKit/Sources/FeatureDownloads/DownloadQueueStore.swift` | ported |
| `feature/downloads/src/test/java/com/example/unifiedreader/feature/downloads/UnknownDownloadSourceTest.kt` | `YabaiKit/Tests/FeatureDownloadsTests/UnknownDownloadSourceTest.swift` | ported |
| `feature/journal/src/main/java/com/example/unifiedreader/feature/journal/JournalModels.kt` | `YabaiKit/Sources/CoreModel/JournalModels.swift`<br>`YabaiKit/Sources/FeatureJournal/JournalModels.swift` | no change needed — aliases use CoreDatabase’s nullable mappers from slice 61 |
| `feature/journal/src/main/java/com/example/unifiedreader/feature/journal/JournalScreen.kt` | — | out of scope (no Swift screen counterpart; presentation route is line 58) |
| `feature/journal/src/main/java/com/example/unifiedreader/feature/journal/JournalSourceOrder.kt` | `YabaiKit/Sources/FeatureJournal/JournalSourceOrder.swift` | ported |
| `feature/journal/src/main/java/com/example/unifiedreader/feature/journal/JournalStateComputer.kt` | `YabaiKit/Sources/FeatureJournal/JournalStateComputer.swift` | ported |
| `feature/journal/src/main/java/com/example/unifiedreader/feature/journal/JournalStatsContent.kt` | — | out of scope (no ported Swift counterpart in the requested slice) |
| `feature/journal/src/main/java/com/example/unifiedreader/feature/journal/JournalStore.kt` | `YabaiKit/Sources/FeatureJournal/JournalStore.swift` | ported |
| `feature/journal/src/test/java/com/example/unifiedreader/feature/journal/JournalSourceOrderTest.kt` | `YabaiKit/Tests/FeatureJournalTests/JournalSourceOrderTest.swift` | ported |
| `feature/library-shelves/src/main/java/com/example/unifiedreader/feature/library/shelves/LibraryShelvesStateComputer.kt` | `YabaiKit/Sources/FeatureLibraryShelves/LibraryShelvesStateComputer.swift` | ported |
| `feature/library/src/main/java/com/example/unifiedreader/RemoteBookDescriptionSource.kt` | `YabaiKit/Sources/FeatureLibrary/BookDescriptionRepository.swift` | no change needed — existing public protocol/value already reside in FeatureLibrary |
| `feature/library/src/main/java/com/example/unifiedreader/feature/library/LibraryBookPageModel.kt` | `YabaiKit/Sources/FeatureLibrary/LibraryBookPageModel.swift` | ported |
| `feature/library/src/main/java/com/example/unifiedreader/feature/library/LibraryCoverPreloadTargets.kt` | `YabaiKit/Sources/FeatureLibrary/LibraryCoverPreloadTargets.swift` | ported |
| `feature/library/src/main/java/com/example/unifiedreader/feature/library/LibraryDerivedState.kt` | `YabaiKit/Sources/FeatureLibrary/LibraryDerivedState.swift` | ported |
| `feature/library/src/main/java/com/example/unifiedreader/feature/library/LibraryDerivedStateComputer.kt` | `YabaiKit/Sources/FeatureLibrary/LibraryDerivedStateComputer.swift` | ported |
| `feature/library/src/main/java/com/example/unifiedreader/feature/library/LibraryPageCounts.kt` | `YabaiKit/Sources/FeatureLibrary/LibraryPageCounts.swift` | ported |
| `feature/library/src/main/java/com/example/unifiedreader/feature/library/LibrarySeriesContinuationResolver.kt` | `YabaiKit/Sources/FeatureLibrary/LibrarySeriesContinuationResolver.swift` | ported |
| `feature/library/src/main/java/com/example/unifiedreader/feature/library/LibrarySourceIndex.kt` | `YabaiKit/Sources/FeatureLibrary/LibrarySourceIndex.swift` | ported |
| `feature/library/src/main/java/com/example/unifiedreader/feature/library/LibraryWindowBadges.kt` | `YabaiKit/Sources/FeatureLibrary/LibraryWindowBadges.swift`<br>`YabaiKit/Sources/FeatureLibrary/LibraryDerivedStateComputer.swift` | ported through shared `containerFactory`; no direct file edit needed |
| `feature/library/src/main/java/com/example/unifiedreader/feature/library/RemoteDownloadActionAvailability.kt` | `YabaiKit/Sources/FeatureLibrary/RemoteDownloadActionAvailability.swift` | ported |
| `feature/library/src/main/java/com/example/unifiedreader/feature/library/tags/LibraryTagsSettingsContent.kt` | — | out of scope (Compose screen has no counterpart in this checkout; lane B / slice 55) |
| `feature/library/src/test/java/com/example/unifiedreader/feature/library/LibraryBookPageModelTest.kt` | `YabaiKit/Tests/FeatureLibraryTests/LibraryBookPageModelTest.swift` | no change needed — existing port matches the moved/changed Kotlin surface |
| `feature/library/src/test/java/com/example/unifiedreader/feature/library/LibraryDerivedStateComputerTest.kt` | `YabaiKit/Tests/FeatureLibraryTests/LibraryDerivedStateComputerTest.swift` | ported |
| `feature/library/src/test/java/com/example/unifiedreader/feature/library/LibraryItemCardsTest.kt` | `YabaiKit/Tests/FeatureLibraryTests/LibraryItemCardsTest.swift` | no change needed — existing port matches the moved/changed Kotlin surface |
| `feature/library/src/test/java/com/example/unifiedreader/feature/library/LibrarySeriesStateTest.kt` | `YabaiKit/Tests/FeatureLibraryTests/LibrarySeriesStateTest.swift` | ported |
| `feature/library/src/test/java/com/example/unifiedreader/feature/library/LibraryWindowBadgesTest.kt` | `YabaiKit/Tests/FeatureLibraryTests/LibraryWindowBadgesTest.swift` | ported |
| `feature/navigation/src/main/java/com/example/unifiedreader/feature/navigation/SourceNavigationPreferencesStore.kt` | `YabaiKit/Sources/FeatureNavigation/SourceNavigationPreferencesStore.swift` | ported |
| `feature/reader-comics/src/main/java/com/example/unifiedreader/ComicPageMemoryCaches.kt` | `YabaiKit/Sources/FeatureReaderComics/ComicPageMemoryCaches.swift` | no change needed — Kotlin visibility only; both Swift cache consumers already live in FeatureReaderComics |
| `feature/reader-comics/src/main/java/com/example/unifiedreader/ComicPagePrefetchJobs.kt` | `YabaiKit/Sources/FeatureReaderComics/ComicPagePrefetchJobs.swift` | no change needed — Kotlin visibility only; both Swift consumers already live in FeatureReaderComics |
| `feature/reader-comics/src/main/java/com/example/unifiedreader/ReaderMemoryTrimRequest.kt` | `YabaiKit/Sources/FeatureReaderComics/ReaderMemoryTrimRequest.swift` | ported |
| `feature/reader-comics/src/main/java/com/example/unifiedreader/RemoteComicPageSource.kt` | `YabaiKit/Sources/FeatureReaderComics/RemoteComicPageSource.swift` | no change needed — moved verbatim; public Swift driver/base already in this target |
| `feature/reader-comics/src/test/java/com/example/unifiedreader/ComicPagePrefetchJobsTest.kt` | `YabaiKit/Tests/FeatureReaderComicsTests/ComicPagePrefetchJobsTest.swift` | no change needed — existing port matches the moved/changed Kotlin surface |
| `feature/settings/src/main/java/com/example/unifiedreader/feature/settings/FilterChipsSettingsPage.kt` | — | out of scope (no Swift counterpart; all Compose was deferred by slice 23) |
| `feature/settings/src/main/java/com/example/unifiedreader/feature/settings/SettingsScreen.kt` | `YabaiKit/Sources/FeatureSettings/SourceSettingsEntry.swift` | ported — removed redundant constants; ordering helper added; Compose route remains deferred |
| `feature/settings/src/main/java/com/example/unifiedreader/feature/settings/SourceSettingsEntry.kt` | `YabaiKit/Sources/FeatureSettings/SourceSettingsEntry.swift` | ported |
| `feature/settings/src/main/java/com/example/unifiedreader/feature/settings/SourceStartFlow.kt` | `YabaiKit/Sources/FeatureSettings/SourceStartFlow.swift` | ported |
| `feature/settings/src/test/java/com/example/unifiedreader/feature/settings/SourceSettingsOrderTest.kt` | `YabaiKit/Tests/FeatureSettingsTests/SourceSettingsOrderTest.swift` | ported |
| `source/core/src/main/java/com/example/unifiedreader/DownloadedRemoteComicCacheInvalidationDispatcher.kt` | `YabaiKit/Sources/FeatureReaderComics/DownloadedRemoteComicCacheInvalidationDispatcher.swift` | no change needed — moved verbatim; existing Swift owning target retained |
| `source/core/src/main/java/com/example/unifiedreader/PendingProgressPush.kt` | — | out of scope (explicitly deferred to its own app/server slice; no new contract or dependency added) |
| `source/core/src/main/java/com/example/unifiedreader/ProgressPushPlan.kt` | — | out of scope (explicitly deferred to its own app/server slice; no new contract or dependency added) |
| `source/core/src/main/java/com/example/unifiedreader/ProgressPushWarningMessage.kt` | `YabaiKit/Sources/AppCore/ProgressPushWarningMessage.swift` | ported |
| `source/core/src/main/java/com/example/unifiedreader/ReaderProgressEntityCodec.kt` | — | out of scope (explicitly deferred to its own app/server slice; no new contract or dependency added) |
| `source/core/src/main/java/com/example/unifiedreader/ReaderSessionProgressStoreAdapter.kt` | — | out of scope (explicitly deferred to its own app/server slice; no new contract or dependency added) |
| `source/core/src/main/java/com/example/unifiedreader/RemoteCoordinatorSupport.kt` | `YabaiKit/Sources/AppCore/RemoteCoordinatorSupport.swift` | no change needed — public Swift surface already matches the Kotlin visibility-only move |
| `source/core/src/main/java/com/example/unifiedreader/RemoteCoverDataSource.kt` | — | out of scope (explicitly deferred to its own app/server slice; no new contract or dependency added) |
| `source/core/src/main/java/com/example/unifiedreader/RemoteCoverVariants.kt` | — | out of scope (explicitly deferred to its own app/server slice; no new contract or dependency added) |
| `source/core/src/main/java/com/example/unifiedreader/RemoteDocumentDownloadRepository.kt` | `YabaiKit/Sources/FeatureDownloads/RemoteDocumentDownloadRepository.swift` | no change needed — moved verbatim; stays in FeatureDownloads as instructed |
| `source/core/src/main/java/com/example/unifiedreader/RemoteServerAddressPreference.kt` | `YabaiKit/Sources/AppCore/RemoteServerAddressPreference.swift` | ported |
| `source/core/src/main/java/com/example/unifiedreader/RemoteSource.kt` | `YabaiKit/Sources/AppCore/RemoteSource.swift` | ported |
| `source/core/src/main/java/com/example/unifiedreader/RemoteSourceConnectionSupport.kt` | `YabaiKit/Sources/AppCore/RemoteSourceConnectionSupport.swift` | ported |
| `source/core/src/main/java/com/example/unifiedreader/RemoteSourceErrorMessage.kt` | `YabaiKit/Sources/AppCore/RemoteSourceErrorMessage.swift` | ported |
| `source/core/src/main/java/com/example/unifiedreader/RemoteSourceHealthCheck.kt` | `YabaiKit/Sources/AppCore/RemoteSourceHealthCheck.swift` | ported |
| `source/core/src/main/java/com/example/unifiedreader/RemoteSourceKey.kt` | — | out of scope (Hilt-only and explicitly deferred) |
| `source/core/src/main/java/com/example/unifiedreader/RemoteSourcePreparation.kt` | `YabaiKit/Sources/AppCore/RemoteSourcePreparation.swift` | ported |
| `source/core/src/main/java/com/example/unifiedreader/SourceComicPages.kt` | — | out of scope (explicitly deferred to its own app/server slice; no new contract or dependency added) |
| `source/core/src/main/java/com/example/unifiedreader/SourceCoverAccess.kt` | — | out of scope (explicitly deferred to its own app/server slice; no new contract or dependency added) |
| `source/core/src/main/java/com/example/unifiedreader/SourceCoverRepository.kt` | — | out of scope (explicitly deferred to its own app/server slice; no new contract or dependency added) |
| `source/core/src/main/java/com/example/unifiedreader/SourceDocumentReadCache.kt` | — | out of scope (explicitly deferred to its own app/server slice; no new contract or dependency added) |
| `source/core/src/main/java/com/example/unifiedreader/SourceSyncResults.kt` | `YabaiKit/Sources/AppCore/SourceSyncResults.swift` | no change needed — public Swift surface already matches the Kotlin visibility-only move; typed Ready projection is in TypedRemoteSource.swift |
| `source/core/src/main/java/com/example/unifiedreader/TypedRemoteSource.kt` | `YabaiKit/Sources/AppCore/TypedRemoteSource.swift` | ported |
| `source/core/src/test/java/com/example/unifiedreader/RemoteCoordinatorSupportTest.kt` | `YabaiKit/Tests/AppCoreTests/RemoteCoordinatorSupportTest.swift` | no change needed — existing port matches the moved/changed Kotlin surface |
| `source/core/src/test/java/com/example/unifiedreader/RemoteDocumentDownloadRepositoryTest.kt` | `YabaiKit/Tests/FeatureDownloadsTests/RemoteDocumentDownloadRepositoryTest.swift` | no change needed — existing port matches the moved/changed Kotlin surface |
| `source/core/src/test/java/com/example/unifiedreader/TypedRemoteSourceTest.kt` | `YabaiKit/Tests/AppCoreTests/TypedRemoteSourceTest.swift` | ported |
| `source/stump/src/main/java/com/example/unifiedreader/StumpPartialCatalogFetchSupport.kt` | `YabaiKit/Sources/DataRepository/StumpPartialCatalogFetchSupport.swift` | no change needed — moved verbatim; server-owned Swift copy deliberately waits for line 42 in DataRepository |
| `source/stump/src/test/java/com/example/unifiedreader/StumpPartialCatalogFetchSupportTest.kt` | `YabaiKit/Tests/DataRepositoryTests/StumpPartialCatalogFetchSupportTest.swift` | no change needed — moved verbatim; existing Swift tests retained |

`JournalStatsContent.swift` contains pure summary helpers only: Kotlin’s added live `sourceOrder` forwarding is in the deferred Compose function. The callable `computePeriodOverview` now accepts the live rail order. `LibrarySeriesStateTest.kt` is new; there is no separate production `LibrarySeriesState.kt` in this commit.

Confirmed empty output from:

```sh
git diff --stat 0f474ad9..09029a17 -- ../data/kavita ../data/grimmory ../data/stump
```

No Swift change in DataKavita, DataGrimmory, DataStump or their tests. Comparing the checkout to `09029a17` in Android feature/data/source/app trees found only the existing iOS fixture writers added to the three data clients; production and target test sources used here match the specified commit.

### Slice 61 caller-site handoff

Each row below is the original slice-61 location (line numbers deliberately preserve that report’s references), followed by what it now does. No source-specific compatibility selection fields remain. The separate changed Kotlin test calls in LibraryDerivedStateComputerTest and LibraryWindowBadgesTest were also migrated to selectedSeriesKeys.

| Slice 61 location | Now |
|---|---|
| `YabaiKit/Sources/DataRepository/RemoteCatalogPaging.swift:76` | Throws on an unexpected nil mapper result; never drops a counted/paged row. |
| `YabaiKit/Sources/DataRepository/RemoteCatalogRepositories.swift:72` | Retained nullable mapper with compactMap (or nullable single lookup), matching Kotlin; no compatibility source check. |
| `YabaiKit/Sources/DataRepository/RemoteCatalogRepositories.swift:83` | Retained nullable mapper with compactMap (or nullable single lookup), matching Kotlin; no compatibility source check. |
| `YabaiKit/Sources/DataRepository/RemoteCatalogRepositories.swift:97` | Retained nullable mapper with compactMap (or nullable single lookup), matching Kotlin; no compatibility source check. |
| `YabaiKit/Sources/DataRepository/RemoteCatalogRepositories.swift:105` | Retained nullable mapper with compactMap (or nullable single lookup), matching Kotlin; no compatibility source check. |
| `YabaiKit/Sources/DataRepository/RemoteCatalogRepositories.swift:119` | Retained nullable mapper with compactMap (or nullable single lookup), matching Kotlin; no compatibility source check. |
| `YabaiKit/Sources/DataRepository/RemoteCatalogRepositories.swift:130` | Retained nullable mapper with compactMap (or nullable single lookup), matching Kotlin; no compatibility source check. |
| `YabaiKit/Sources/DataRepository/RemoteCatalogRepositories.swift:146` | Retained nullable mapper with compactMap (or nullable single lookup), matching Kotlin; no compatibility source check. |
| `YabaiKit/Sources/DataRepository/RemoteCatalogRepositories.swift:159` | Retained nullable mapper with compactMap (or nullable single lookup), matching Kotlin; no compatibility source check. |
| `YabaiKit/Sources/DataRepository/RemoteCatalogRepositories.swift:259` | Retained nullable mapper with compactMap (or nullable single lookup), matching Kotlin; no compatibility source check. |
| `YabaiKit/Sources/DataRepository/RemoteCatalogRepositories.swift:270` | Retained nullable mapper with compactMap (or nullable single lookup), matching Kotlin; no compatibility source check. |
| `YabaiKit/Sources/DataRepository/RemoteCatalogRepositories.swift:274` | Retained nullable mapper with compactMap (or nullable single lookup), matching Kotlin; no compatibility source check. |
| `YabaiKit/Sources/DataRepository/RemoteCatalogRepositories.swift:281` | Retained nullable mapper with compactMap (or nullable single lookup), matching Kotlin; no compatibility source check. |
| `YabaiKit/Sources/DataRepository/RemoteCatalogRepositories.swift:288` | Uses item.isSeriesContainer() / item.seriesGroupKey() and item.sourceType for the container ID. |
| `YabaiKit/Sources/DataRepository/RemoteCatalogRepositories.swift:293` | Retained nullable mapper with compactMap (or nullable single lookup), matching Kotlin; no compatibility source check. |
| `YabaiKit/Sources/DataRepository/RemoteCatalogRepositories.swift:303` | Retained nullable mapper with compactMap (or nullable single lookup), matching Kotlin; no compatibility source check. |
| `YabaiKit/Sources/DataRepository/RemoteCatalogRepositories.swift:335` | Retained nullable mapper with compactMap (or nullable single lookup), matching Kotlin; no compatibility source check. |
| `YabaiKit/Sources/DataRepository/RemoteCatalogRepositories.swift:444` | Uses item.isSeriesContainer() / item.seriesGroupKey() and item.sourceType for the container ID. |
| `YabaiKit/Sources/DataRepository/RemoteCatalogRepositories.swift:445` | Uses item.isSeriesContainer() / item.seriesGroupKey() and item.sourceType for the container ID. |
| `YabaiKit/Sources/FeatureJournal/JournalStore.swift:98` | Retained nullable mapper with compactMap (or nullable single lookup), matching Kotlin; no compatibility source check. |
| `YabaiKit/Sources/FeatureJournal/JournalStore.swift:133` | Retained nullable mapper with compactMap (or nullable single lookup), matching Kotlin; no compatibility source check. |
| `YabaiKit/Sources/FeatureJournal/JournalStore.swift:134` | Retained nullable mapper with compactMap (or nullable single lookup), matching Kotlin; no compatibility source check. |
| `YabaiKit/Sources/FeatureJournal/JournalStore.swift:135` | Retained nullable mapper with compactMap (or nullable single lookup), matching Kotlin; no compatibility source check. |
| `YabaiKit/Sources/FeatureJournal/JournalStore.swift:158` | Retained nullable mapper with compactMap (or nullable single lookup), matching Kotlin; no compatibility source check. |
| `YabaiKit/Sources/FeatureJournal/JournalStore.swift:177` | Retained nullable mapper with compactMap (or nullable single lookup), matching Kotlin; no compatibility source check. |
| `YabaiKit/Sources/FeatureJournal/JournalStore.swift:191` | Retained nullable mapper with compactMap (or nullable single lookup), matching Kotlin; no compatibility source check. |
| `YabaiKit/Sources/FeatureJournal/JournalStore.swift:211` | Retained nullable mapper with compactMap (or nullable single lookup), matching Kotlin; no compatibility source check. |
| `YabaiKit/Sources/FeatureJournal/JournalStore.swift:244` | Retained nullable mapper with compactMap (or nullable single lookup), matching Kotlin; no compatibility source check. |
| `YabaiKit/Sources/FeatureJournal/JournalStore.swift:251` | Retained nullable mapper with compactMap (or nullable single lookup), matching Kotlin; no compatibility source check. |
| `YabaiKit/Sources/FeatureJournal/JournalStore.swift:258` | Retained nullable mapper with compactMap (or nullable single lookup), matching Kotlin; no compatibility source check. |
| `YabaiKit/Sources/FeatureLibrary/LibraryBookPageHost.swift:20` | Item’s own keyed seriesGroupKey and containerFactory(item.sourceType). |
| `YabaiKit/Sources/FeatureLibrary/LibraryBookPageHost.swift:21` | Item’s own keyed seriesGroupKey and containerFactory(item.sourceType). |
| `YabaiKit/Sources/FeatureLibrary/LibraryBookPageModel.swift:22` | Delegates directly to the CoreModel isSeriesContainer() predicate. |
| `YabaiKit/Sources/FeatureLibrary/LibraryDerivedStateComputer.swift:217` | Profile-gated container factory for the supplied source; root status resolves issueGroupsFor(item.sourceType). |
| `YabaiKit/Sources/FeatureLibrary/LibraryDerivedStateComputer.swift:220` | Profile-gated container factory for the supplied source; root status resolves issueGroupsFor(item.sourceType). |
| `YabaiKit/Sources/FeatureLibrary/LibraryDerivedStateComputer.swift:268` | Profile-gated container factory for the supplied source; root status resolves issueGroupsFor(item.sourceType). |
| `YabaiKit/Sources/FeatureLibrary/LibraryPageCounts.swift:15` | Container predicate and issueGroupsFor(item.sourceType), without named-source branches. |
| `YabaiKit/Sources/FeatureLibrary/LibraryPageCounts.swift:17` | Container predicate and issueGroupsFor(item.sourceType), without named-source branches. |
| `YabaiKit/Sources/FeatureLibrary/LibrarySeriesContinuationResolver.swift:75` | Profile chooses remote keyed grouping versus local comic-metadata grouping. |
| `YabaiKit/Sources/FeatureLibrary/LibrarySeriesContinuationResolver.swift:76` | Profile chooses remote keyed grouping versus local comic-metadata grouping. |
| `YabaiKit/Sources/FeatureLibrary/LibrarySourceIndex.swift:38` | Source-keyed issues/root maps, selectedSeriesKeys and source-profile grouping; download IDs use the item’s source. |
| `YabaiKit/Sources/FeatureLibrary/LibrarySourceIndex.swift:41` | Source-keyed issues/root maps, selectedSeriesKeys and source-profile grouping; download IDs use the item’s source. |
| `YabaiKit/Sources/FeatureLibrary/LibrarySourceIndex.swift:48` | Source-keyed issues/root maps, selectedSeriesKeys and source-profile grouping; download IDs use the item’s source. |
| `YabaiKit/Sources/FeatureLibrary/LibrarySourceIndex.swift:49` | Source-keyed issues/root maps, selectedSeriesKeys and source-profile grouping; download IDs use the item’s source. |
| `YabaiKit/Sources/FeatureLibrary/LibrarySourceIndex.swift:50` | Source-keyed issues/root maps, selectedSeriesKeys and source-profile grouping; download IDs use the item’s source. |
| `YabaiKit/Sources/FeatureLibrary/LibrarySourceIndex.swift:51` | Source-keyed issues/root maps, selectedSeriesKeys and source-profile grouping; download IDs use the item’s source. |
| `YabaiKit/Sources/FeatureLibrary/LibrarySourceIndex.swift:69` | Source-keyed issues/root maps, selectedSeriesKeys and source-profile grouping; download IDs use the item’s source. |
| `YabaiKit/Sources/FeatureLibrary/LibrarySourceIndex.swift:70` | Source-keyed issues/root maps, selectedSeriesKeys and source-profile grouping; download IDs use the item’s source. |
| `YabaiKit/Sources/FeatureLibrary/RemoteDownloadActionAvailability.swift:61` | Profile downloadFormats membership or generic series-container predicate. |
| `YabaiKit/Sources/FeatureLibrary/RemoteDownloadActionAvailability.swift:62` | Profile downloadFormats membership or generic series-container predicate. |
| `YabaiKit/Sources/FeatureLibraryShelves/LibraryShelvesStateComputer.swift:114` | Selected source profile chooses generic item.seriesGroupKey() or local metadata fallback. |
| `YabaiKit/Sources/FeatureLibraryShelves/LibraryShelvesStateComputer.swift:115` | Selected source profile chooses generic item.seriesGroupKey() or local metadata fallback. |
| `YabaiKit/Tests/DataRepositoryTests/RemoteCatalogRepositoriesAddedTests.swift:45` | Already uses the current keyed constructor / nullable mapper; same test input and expected output retained. |
| `YabaiKit/Tests/DataRepositoryTests/RemoteCatalogRepositoriesAddedTests.swift:193` | Already uses the current keyed constructor / nullable mapper; same test input and expected output retained. |
| `YabaiKit/Tests/DataRepositoryTests/RemoteCatalogRepositoriesAddedTests.swift:197` | Already uses the current keyed constructor / nullable mapper; same test input and expected output retained. |
| `YabaiKit/Tests/DataRepositoryTests/RemoteCatalogRepositoriesAddedTests.swift:198` | Already uses the current keyed constructor / nullable mapper; same test input and expected output retained. |
| `YabaiKit/Tests/DataRepositoryTests/RemoteCatalogRepositoriesAddedTests.swift:237` | Already uses the current keyed constructor / nullable mapper; same test input and expected output retained. |
| `YabaiKit/Tests/DataRepositoryTests/RemoteCatalogRepositoriesAddedTests.swift:340` | Already uses the current keyed constructor / nullable mapper; same test input and expected output retained. |
| `YabaiKit/Tests/DataRepositoryTests/RemoteCatalogRepositoriesAddedTests.swift:343` | Already uses the current keyed constructor / nullable mapper; same test input and expected output retained. |
| `YabaiKit/Tests/DataRepositoryTests/RemoteCatalogRepositoriesAddedTests.swift:371` | Already uses the current keyed constructor / nullable mapper; same test input and expected output retained. |
| `YabaiKit/Tests/DataRepositoryTests/RemoteCatalogRepositoriesAddedTests.swift:372` | Already uses the current keyed constructor / nullable mapper; same test input and expected output retained. |
| `YabaiKit/Tests/DataRepositoryTests/RemoteCatalogRepositoriesAddedTests.swift:376` | Already uses the current keyed constructor / nullable mapper; same test input and expected output retained. |
| `YabaiKit/Tests/DataRepositoryTests/RemoteCatalogRepositoriesAddedTests.swift:378` | Already uses the current keyed constructor / nullable mapper; same test input and expected output retained. |
| `YabaiKit/Tests/DataRepositoryTests/RemoteCatalogRepositoriesAddedTests.swift:392` | Already uses the current keyed constructor / nullable mapper; same test input and expected output retained. |
| `YabaiKit/Tests/DataRepositoryTests/RemoteCatalogRepositoriesAddedTests.swift:397` | Already uses the current keyed constructor / nullable mapper; same test input and expected output retained. |
| `YabaiKit/Tests/DataRepositoryTests/RemoteCatalogRepositoriesAddedTests.swift:398` | Already uses the current keyed constructor / nullable mapper; same test input and expected output retained. |
| `YabaiKit/Tests/DataRepositoryTests/RemoteCatalogRepositoriesAddedTests.swift:404` | Already uses the current keyed constructor / nullable mapper; same test input and expected output retained. |
| `YabaiKit/Tests/DataRepositoryTests/RemoteCatalogRepositoriesAddedTests.swift:410` | Already uses the current keyed constructor / nullable mapper; same test input and expected output retained. |
| `YabaiKit/Tests/DataRepositoryTests/RemoteCatalogRepositoriesAddedTests.swift:459` | Already uses the current keyed constructor / nullable mapper; same test input and expected output retained. |
| `YabaiKit/Tests/DataRepositoryTests/RemoteCatalogRepositoriesAddedTests.swift:460` | Already uses the current keyed constructor / nullable mapper; same test input and expected output retained. |
| `YabaiKit/Tests/DataRepositoryTests/RemoteCatalogRepositoriesAddedTests.swift:478` | Already uses the current keyed constructor / nullable mapper; same test input and expected output retained. |
| `YabaiKit/Tests/DataRepositoryTests/RemoteCatalogRepositoriesAddedTests.swift:479` | Already uses the current keyed constructor / nullable mapper; same test input and expected output retained. |
| `YabaiKit/Tests/DataRepositoryTests/RemoteCatalogRepositoriesAddedTests.swift:480` | Already uses the current keyed constructor / nullable mapper; same test input and expected output retained. |
| `YabaiKit/Tests/DataRepositoryTests/RemoteCatalogRepositoriesAddedTests.swift:481` | Already uses the current keyed constructor / nullable mapper; same test input and expected output retained. |
| `YabaiKit/Tests/DataRepositoryTests/RemoteCatalogRepositoriesTest.swift:57` | Already uses the current keyed constructor / nullable mapper; same test input and expected output retained. |
| `YabaiKit/Tests/DataRepositoryTests/RemoteCatalogRepositoriesTest.swift:177` | Already uses the current keyed constructor / nullable mapper; same test input and expected output retained. |
| `YabaiKit/Tests/FeatureJournalTests/RoomJournalRepositoryAddedTests.swift:75` | Already uses the current keyed constructor / nullable mapper; same test input and expected output retained. |
| `YabaiKit/Tests/FeatureJournalTests/RoomJournalRepositoryAddedTests.swift:84` | Already uses the current keyed constructor / nullable mapper; same test input and expected output retained. |
| `YabaiKit/Tests/FeatureLibraryTests/LibraryBookPageModelTest.swift:185` | Already uses the current keyed constructor / nullable mapper; same test input and expected output retained. |
| `YabaiKit/Tests/FeatureLibraryTests/LibraryBookPageModelTest.swift:300` | Already uses the current keyed constructor / nullable mapper; same test input and expected output retained. |
| `YabaiKit/Tests/FeatureLibraryTests/LibraryItemCardsTest.swift:95` | Already uses the current keyed constructor / nullable mapper; same test input and expected output retained. |
| `YabaiKit/Tests/FeatureLibraryTests/LibraryItemCardsTest.swift:112` | Already uses the current keyed constructor / nullable mapper; same test input and expected output retained. |
| `YabaiKit/Tests/FeatureLibraryTests/LibraryItemCardsTest.swift:131` | Already uses the current keyed constructor / nullable mapper; same test input and expected output retained. |
| `YabaiKit/Tests/FeatureLibraryTests/LibraryItemCardsTest.swift:144` | Already uses the current keyed constructor / nullable mapper; same test input and expected output retained. |
| `YabaiKit/Tests/FeatureLibraryTests/LibraryItemCardsTest.swift:152` | Already uses the current keyed constructor / nullable mapper; same test input and expected output retained. |
| `YabaiKit/Tests/FeatureLibraryTests/LibraryItemCardsTest.swift:173` | Already uses the current keyed constructor / nullable mapper; same test input and expected output retained. |
| `YabaiKit/Tests/FeatureLibraryTests/LibraryItemCardsTest.swift:187` | Already uses the current keyed constructor / nullable mapper; same test input and expected output retained. |
| `YabaiKit/Tests/FeatureLibraryTests/LibraryPartTwoAddedTest.swift:199` | Already uses the current keyed constructor / nullable mapper; same test input and expected output retained. |
| `YabaiKit/Tests/FeatureLibraryTests/LibraryPartTwoAddedTest.swift:200` | Already uses the current keyed constructor / nullable mapper; same test input and expected output retained. |

### Public Swift API changes

- `LibraryDerivedStateInput.selectedKavitaSeriesKey` and `.selectedStumpSeriesKey` and their initializer arguments → `selectedSeriesKeys: ModelOrderedMap<SourceType, String>`. Equality/cache keys compare UTF-16 values, independent of insertion order.
- `JournalStateComputer.snapshot` and `computePeriodOverview` add `sourceOrder: [SourceType] = SourceType.allCases` (before the existing Swift-only time-zone argument).
- Added `orderedSourceSettingsEntries(_:sourceOrder:)`.
- `RemoteItemLocalAvailability`’s optional single `remoteDocumentReadCache` initializer parameter → `documentReadCaches: [SourceType: any RemoteDocumentReadCache] = [:]`. The existing minimal probe protocol stays in FeatureDownloads; it is not the deferred two-method SourceDocumentReadCache contract. A later source adapter can conform without an upward feature dependency.
- Added `RemoteSource`, `TypedRemoteSource`, `RemoteSourcePreparation` and bound `Ready`, `SourceSyncPreparation.Ready`, `RemoteSourceSessionFlow`, health-check/probe result contracts, and `RemoteServerAddressPreference` / `SourceSessionServerAddressPreference`.
- The erased `RemoteSource.sessionFlow` exposes synchronous `.value` and an AsyncSequence. Typed implementations supply `typedSessionFlow: CurrentValueFlow<Session?>`. The read-only adapter preserves live values, conflation, nil emissions and cancellation without a forwarding task or additional dependency.
- Added public `ReadableItem.remoteCacheFileName` and `remoteLegacyCacheFileNames` overloads, preserving Kotlin’s receiver-dependent defaults and explicit nil.
- Existing AppCore hydration/error/warning APIs and reader memory types keep their signatures at their new filenames. The download mapper’s rename to `toDomainOrNull` is internal. Paging now throws for an impossible unknown-source row instead of changing page size/count alignment.

## 3. Tests

Current Kotlin unit-test inventory at `09029a17` (not a claim that every UI test was newly ported):

| Module | Kotlin test files | Kotlin @Test cases |
|---|---:|---:|
| feature/library | 40 | 227 |
| feature/library-shelves | 6 | 30 |
| feature/navigation | 4 | 13 |
| feature/downloads | 5 | 49 |
| feature/settings | 15 | 55 |
| feature/journal | 8 | 88 |
| feature/reader-comics | 20 | 133 |
| data/repository | 11 | 44 |
| source/core | 3 | 21 |

New Kotlin cases requested by this slice:

| Kotlin test | Cases | Swift result |
|---|---:|---|
| UnknownDownloadSourceTest | 3 | 3 ported: every source/status, legacy/current encoding, mixed known/unknown actions, button counts, scheduling/worker/retry/remove/clear, raw rows and real file preservation |
| JournalSourceOrderTest | 3 | 3 ported: month/year and live period order; all statistics unchanged; missing sources appended |
| LibrarySeriesStateTest | 3 | 3 ported: independent keyed maps, exact browse keys, cache equality and invalidation |
| SourceSettingsOrderTest | 3 | 3 ported: rail order, declaration-order fallback, unchanged data and summaries |
| TypedRemoteSourceTest | 3 | 3 ported: captured typed request/session, action/callback/progress forwarding, cancellation propagation |
| UnknownJournalSourceIntegrationTest | 2 | 1 fully ported; 1 partially ported (raw cache-preservation assertions). Server push implementations/calls and their timestamp assertions wait for server slices; no feature dependency added |

Total: **16 complete new Kotlin cases + 1 partial**, **0 whole cases silently dropped**. Kotlin object-identity assertions over Swift value types use value checks: LibraryDerivedState additionally checks hit counters to distinguish cache reuse from recomputation; typed request/session tests retain reference sentinels. SourceSettingsEntry checks its data fields because struct identity is unavailable. CancellationError is a Swift value type, so the cancellation assertion checks its type rather than JVM exception identity.

Changed Kotlin cases retain inputs/assertions: LibraryDerivedStateComputer’s two selection calls now pass keyed maps; LibraryWindowBadges’ sourceItems call now passes an empty keyed map. LibraryBookPageModel, LibraryItemCards and RemoteCatalogRepositories test changes were already made in slice 61 with the exact source arguments; no further edit was needed. Nullable-mapper handoff test calls were already current.

Moved tests audited: EncryptedSourceSessionStore (3), RemoteAccessSessionSupport (2), RemoteServerAddressFailover (7), RemoteSourceConnectivityPolicy (2), RemoteCoordinatorSupport (16), RemoteDocumentDownloadRepository (2), ComicPagePrefetchJobs (3). All **35** existing cases are present; no missing case to add. The three secure-storage cases retain slice 22’s Keychain/injected-storage adaptation; Android ciphertext-prefix assertions have no iOS equivalent. The names/case counts and moved-file contents were compared. StumpPartialCatalogFetchSupport and its existing tests stay in DataRepository pending line 42.

Three new Swift-specific tests, and no new fixtures:

1. Keyed selection map values compare literal UTF-16 while map insertion order does not affect cache reuse.
2. Cache-name overloads distinguish omitted receiver-dependent arguments from explicit nil.
3. Source existential dispatch and a typed session-flow projection preserve synchronous reads and optional nil emissions.

Existing download persistence tests now expect nil for unknown sources while still requiring malformed known-source data to throw. Existing read-cache adapter test supplies its cache under the matching source key. No JSON fixture was touched or generated. Kotlin/Gradle was not run; evidence is direct ported assertions plus Swift execution, not newly generated Kotlin fixture output.

## 4. Deviations, questions and platform details

No intended known-source behavior change beyond the specified Kotlin refactor. Unknown stored download batches now stay hidden and preserved. Journal/store filtering remains the slice-61 nullable mapping.

- TypedRemoteSource is a Swift protocol with associated request/session types and nonempty forwarding defaults rather than an abstract subclass. A prepared operation captures immutable ready data and its source; future preparations cannot replace it. Swift protocol defaults do not enforce Kotlin’s `final` keyword on conformers; callers should use the provided binding implementation.
- Stored sessions and credentials remain in the existing Keychain store. No Android encrypted preferences or Grimmory cipher was introduced.
- The source-neutral library container factory asks CoreModel for the empty-key prefix only after confirming a series profile, then appends the key. Its `try?` guards an invariant that cannot fail for a present profile; it is no longer tied to a fixed server. Item-derived IDs similarly use the item’s source after obtaining its group key. No CoreModel visibility change was necessary.
- ComicPageMemoryCaches/ComicPagePrefetchJobs remain internal in Swift: both the remote base and the local archive loader already share FeatureReaderComics, unlike the Kotlin app/module split that required visibility changes. Behavior and existing tests are unchanged.
- No iOS-only API was added; no simulator build attempted.
- The full parallel run stalled in DataLocalTests, as recorded for slice 27. It was interrupted and the whole suite rerun with `--no-parallel`; no DataLocal code/test was changed.
- Only the documented startup-preferences `commit` assertion fails in this sandbox. Outside-sandbox confirmation remains with the reviewer. No additional blocking question.

## 5. Commands and final output

Reads: AGENTS.md, architecture and port-plan sections, slice 61 handoff, target coder reports, requested Kotlin diff and moved-file comparisons, current Swift callers/tests. `rg` is unavailable; scoped git/grep/Python searches were used. No dependency fetch or installation occurred.

Commands:

```sh
git diff 0f474ad9..09029a17 -- <each requested module>
git diff 0f474ad9:app/src/main/java/com/example/unifiedreader/<file>.kt 09029a17:<new path>
git diff --stat 0f474ad9..09029a17 -- ../data/kavita ../data/grimmory ../data/stump
scripts/kit-test.sh --disable-automatic-resolution --filter 'AppCoreTests|FeatureLibraryTests|FeatureJournalTests|FeatureDownloadsTests|FeatureSettingsTests'
scripts/kit-test.sh --disable-automatic-resolution
scripts/kit-test.sh --disable-automatic-resolution --no-parallel
git diff --check
```

Initial focused check: 618 tests passed. Later Swift-specific tests were exercised by the full run. Full serial result: **2,299 registered tests in 24 target runs**, 23 targets passed; CoreCommonTests reports the single documented sandbox assertion. Existing skips are unchanged (24 reported skipped cases). No new warnings from touched targets. The pinned ZIPFoundation manifest’s deprecated watchOS-version warning remains; the cold build also showed existing DataGrimmory test effect-marker warnings, outside this slice.

Final full serial command exited **1**, solely for the documented CoreCommonTests sandbox assertion:

```text
◇ Test "sync forwards action callbacks and progress to the typed implementation" started.
✔ Test "sync forwards action callbacks and progress to the typed implementation" passed after 0.001 seconds.
◇ Test "prepared execution propagates cancellation" started.
✔ Test "prepared execution propagates cancellation" passed after 0.001 seconds.
◇ Test "Swift erased source dispatch and session flow retain nil emissions and synchronous values" started.
✔ Test "Swift erased source dispatch and session flow retain nil emissions and synchronous values" passed after 0.001 seconds.
✔ Suite TypedRemoteSourceTest passed after 0.001 seconds.
✔ Test run with 48 tests in 4 suites passed after 0.018 seconds.
Note: Some test targets reported failures:
  - CoreCommonTests (Swift Testing)
```

The failure is `LibraryPreferencesAdditionsTest.swift:66`: `startup.commit(...)` returns false in the sandbox. `git diff --check` exited 0 with no output. Boundary checks found no edits outside ios/, no fixture JSON change, no CoreModel/CoreDatabase or Package.swift change, and no data API-client change.

## 6. What IOS_PORT_PLAN.md should now say

Mark line **62** implemented against `09029a17`, ready for independent review. Feature/data callers now use keyed series state and source profiles; settings/journal ordering follows the rail; unknown download rows hide complete batches; source-neutral prepared-operation/health/address contracts are available in AppCore without new dependencies. Record 16 complete + 1 partial new Kotlin case, 3 Swift-specific tests, and 2,299 registered tests with only the sandbox startup-preferences failure. Keep the server-push portion of UnknownJournalSourceIntegrationTest for server integration, the StumpPartialCatalogFetchSupport move for line 42, and all explicitly deferred contracts/UI slices with their existing owners. No design-system or plan edit was made here.

## Server names left outside the server targets

Regenerated by Claude after the review (finding 3 of `r-catch-up-2.md`: the coder's line-by-line table, 2,437 rows,
missed 11 production lines and 730 test lines). Scan: case-insensitive `kavita|stump|grimmory` over
`YabaiKit/Sources` and `YabaiKit/Tests`, outside `DataKavita`, `DataGrimmory`, `DataStump`. As on Android
("Remaining names and validation" in `SOURCE_REFACTOR_PLAN.md`), a name may stay where it is the server's own fact,
a persisted name, or copy.

Production, every file (matching lines):

| File | Lines | Why it stays |
|---|---:|---|
| `CoreModel/SourceProfiles.swift` | 27 | The profiles themselves: display names, start lines, default addresses, the `SourceType.profile` switch. |
| `CoreModel/SeriesGrouping.swift` | 6 | The Kavita and Stump grouping policies and the Kavita series-cover rule, owned by the profile (step 4b). |
| `CoreModel/DomainModels.swift` | 3 | The `SourceType` cases, and `kavitaCatalogSeriesKey`, which the Kotlin model keeps. |
| `CoreModel/ListRules.swift` | 2 | List-rule labels ("Grimmory shelf", the Source rule's example text), as in the Kotlin. |
| `CoreDatabase/CatalogSourceTypes.swift` | 1 | The SQL allowlist of known source names (Guard, slice 61). |
| `DataRepository/StumpPartialCatalogFetchSupport.swift` | 37 | Stump's own code; moved to `source:stump` on Android, moves to `AppStump` with line 42. |
| `DataRepository/LibraryRepository.swift` | 3 | The sample catalog's data, unchanged by R. |
| `FeatureLibrary/LibraryDerivedStateComputer.swift` | 1 | The Kavita-only ordered-list browse key, which the Kotlin keeps (`source == SourceType.KAVITA`). |
| `FeatureLibrary/LibraryEmptyState+Views.swift` | 1 | Empty-library copy naming the servers, as the Kotlin screen does. |
| `FeatureLibraryCovers/RemoteCoverStorageDirectories.swift` | 6 | Persisted cover-directory names; the Kotlin file keeps the same six constants. |
| `FeatureNavigation/SourceNavigationMenu.swift` | 3 | The source icon per server; on Android a kit function (`core:ui-components`), not part of the profile. |
| `YabaiUI/Generated/DesignTokens.swift` | 1 | A comment generated from the design system. |
| `YabaiUI/KitGalleryPartTwo.swift` | 1 | Example data in the kit gallery. |

`AppCore`, `FeatureDownloads`, `FeatureJournal`, `FeatureLibraryShelves`, `FeatureSettings` and `FeatureReaderComics`
production code has no server name left.

Tests (matching lines per target; all test data, case names or helpers): AppCoreTests 30, CoreDatabaseTests 253,
CoreModelTests 135, CoreNetworkTests 8, DataGrimmoryTests 601, DataKavitaTests 699, DataRepositoryTests 426,
DataStumpTests 279, FeatureDownloadsTests 35, FeatureJournalTests 29, FeatureLibraryShelvesTests 25,
FeatureLibraryTests 360, FeatureNavigationTests 58, FeatureReaderComicsTests 19, FeatureReaderCoreTests 15,
FeatureReaderEPUBTests 5, FeatureReaderPDFTests 2, FeatureReaderPreferencesTests 21, FeatureSettingsTests 87,
YabaiUITests 1.
