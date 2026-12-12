# Slice 41 · AppGrimmory

All 51 requested Kotlin cases and 25 additional Swift tests passed on macOS. The three filtered runs passed. App assembly and phone verification remain open.

## 1. Files changed

- `YabaiKit/Package.swift` adds only the AppGrimmory library, target and AppGrimmoryTests target.
- `YabaiKit/Sources/AppGrimmory/` has 24 new files. `YabaiKit/Tests/AppGrimmoryTests/` has 10, including test support. The mappings below list them all.
- `YabaiKit/Sources/AppCore/SourceDocumentReadCache.swift` adds the public read-cache protocol from `source/core/src/main/java/com/example/unifiedreader/SourceDocumentReadCache.kt`. It refines FeatureDownloads.RemoteDocumentReadCache with the async file URL lookup.
- `YabaiKit/Sources/DataGrimmory/GrimmoryDtos.swift:1980` makes `grimmoryLongOrNull` public for magic shelf IDs. Its implementation is unchanged. This is the only existing lower-target declaration promoted. No lower-target implementation was copied.
- `reviews/app-grimmory-swift.md` is this report.

The target imports CoreModel, DataGrimmory, DataRepository, FeatureReaderCore, AppCore, YabaiUI, FeatureLibrary, FeatureLibraryCovers, FeatureDownloads, FeatureLists and FeatureSettings. Tests use AppGrimmory and CoreDatabase in addition to the relevant kit modules. No dependency on AppKavita, no third-party additions and no iOS-only API. No changes to the app, Android, signing, design system, parity files or port plan.

## 2. Kotlin coverage

The source root is `source/grimmory/src/main/java/com/example/unifiedreader/`. All Swift files in this table live in `YabaiKit/Sources/AppGrimmory/`.

| Kotlin | Swift |
|---|---|
| AppGrimmoryCoordinator.kt | AppGrimmoryCoordinator.swift |
| AppGrimmoryRemoteSource.kt | AppGrimmoryRemoteSource.swift |
| GrimmoryAuthHelpers.kt | GrimmoryAuthHelpers.swift |
| GrimmoryBookDescriptionSource.kt | GrimmoryBookDescriptionSource.swift |
| GrimmoryCacheHelpers.kt | GrimmoryCacheHelpers.swift |
| GrimmoryCatalogSyncService.kt | GrimmoryCatalogSyncService.swift |
| GrimmoryCatalogSyncUploads.kt | GrimmoryCatalogSyncUploads.swift |
| GrimmoryContentRepository.kt | GrimmoryContentRepository.swift |
| GrimmoryCoverAccess.kt | GrimmoryCoverAccess.swift |
| GrimmoryCoverRepository.kt | GrimmoryCoverRepository.swift |
| GrimmoryCredentialStore.kt | GrimmoryCredentialStore.swift and KeychainGrimmoryCredentialStore.swift |
| GrimmoryDocumentReadCache.kt | GrimmoryDocumentReadCache.swift |
| GrimmoryJournalSessionClientAdapter.kt | GrimmoryJournalSessionClientAdapter.swift |
| GrimmoryMagicShelfClientAdapter.kt | GrimmoryMagicShelfClientAdapter.swift |
| GrimmoryProgressSyncService.kt | GrimmoryProgressSyncService.swift |
| GrimmoryProgressSyncSupport.kt | GrimmoryProgressSyncSupport.swift |
| GrimmoryRemoteSourceHealthCheck.kt | GrimmoryRemoteSourceHealthCheck.swift |
| GrimmorySessionConversions.kt | GrimmorySessionConversions.swift |
| GrimmoryShelfClientAdapter.kt | GrimmoryShelfClientAdapter.swift |
| GrimmorySingleServerSupport.kt | GrimmorySingleServerSupport.swift |
| GrimmorySourceJournalPusher.kt | GrimmorySourceJournalPusher.swift |
| GrimmorySyncSteps.kt | GrimmorySyncSteps.swift |
| RemoteDocumentReadCache.kt | RemoteDocumentReadCache.swift |
| GrimmorySourceModule.kt | Hilt wiring only. See line 45 below. |

### Wiring for line 45

Use `.GRIMMORY` for all keyed registrations. Share the concrete credential store, catalog service, content repository, cover repository, progress service and ordered list stores across the app. Use the same connectivity policy, reader store, journal, catalog writer, URLSession and cover resolver as elsewhere. Keep the two directory roots distinct. The Android module supplies constructors and map entries only.

| Binding or contract | Construction and inputs |
|---|---|
| GrimmoryCredentialStore | `store = KeychainGrimmoryCredentialStore(storage: secureStorage)` over DataRepository.SessionSecureStorage. |
| GrimmoryApiFactory | `factory = ClosureGrimmoryApiFactory { KtorGrimmoryApi(httpClient: httpClient, baseUrl: $0) }` for the selected address. |
| GrimmoryCatalogSyncer | `syncer = GrimmoryCatalogSyncService(grimmoryApiFactory: factory, remoteCatalogWriter: writer, readerSessionStore: reader, journalRepository: journal)`. Use the default clock. |
| Coordinator | `coordinator = AppGrimmoryCoordinator(grimmoryCatalogSyncer: syncer, grimmoryCredentialStore: store, remoteSourceConnectivityPolicy: policy)`. |
| AppCore.RemoteSource | `AppGrimmoryRemoteSource(grimmoryCoordinator: coordinator, grimmoryCredentialStore: store)` through TypedRemoteSource. |
| AppCore.RemoteSourceHealthCheck | `GrimmoryRemoteSourceHealthCheck(grimmoryApiFactory: factory, grimmoryCredentialStore: store)`. Startup probe budget remains unchanged. |
| AppCore.RemoteServerAddressPreference | `SourceSessionServerAddressPreference<GrimmoryStoredSession>(store: store) { session in session.copy { $0.activeBaseUrl = nil } }`. Keep both configured addresses. |
| GrimmoryCoverDataSource and AppCore.RemoteCoverDataSource | `GrimmoryCoverRepository(grimmoryApiFactory: factory, grimmoryCredentialStore: store, coverCacheResolver: resolver)`. |
| AppCore.SourceCoverAccess | `GrimmoryCoverAccess(credentialStore: store)`. |
| GrimmoryContentRepository, GrimmoryContentDataSource and FeatureDownloads.RemoteItemDownloadDataSource | `GrimmoryContentRepository(filesDirectory: filesDirectory, grimmoryApiFactory: factory, grimmoryCredentialStore: store, cacheInvalidationDispatcher: { dispatcher.invalidate(itemId: $0) })`. Supply the shared DownloadedRemoteComicCacheInvalidationDispatcher through this closure. |
| AppGrimmory.RemoteDocumentReadCache | `cache = AppGrimmory.RemoteDocumentReadCache(cacheDirectory: cacheDirectory, grimmoryApiFactory: factory, grimmoryCredentialStore: store, remoteSourceConnectivityPolicy: policy)`. Use the caches root. |
| AppCore.SourceDocumentReadCache | `GrimmoryDocumentReadCache(cache: cache)`. The wrapper also satisfies FeatureDownloads.RemoteDocumentReadCache for local availability. |
| DataRepository.SourceProgressSync | `GrimmoryProgressSyncService(grimmoryApiFactory: factory, grimmoryCredentialStore: store, readerSessionStore: reader)`. |
| FeatureLibrary.RemoteBookDescriptionSource | `GrimmoryBookDescriptionSource(grimmoryApiFactory: factory, grimmoryCredentialStore: store)`. |
| DataGrimmory.GrimmoryJournalSessionClient | `sessionClient = GrimmoryJournalSessionClientAdapter(grimmoryApiFactory: factory, grimmoryCredentialStore: store)`. |
| DataRepository.SourceRemoteJournalPusher | `GrimmorySourceJournalPusher(sessionClient: sessionClient, journalRepository: journal)` for journal entries and reading sessions. |
| FeatureLists.ServerShelfClient for magic shelves | `magic = GrimmoryMagicShelfClientAdapter(grimmoryApiFactory: factory, grimmoryCredentialStore: store)`. |
| FeatureLists.ServerShelfClient for plain shelves | `plain = GrimmoryShelfClientAdapter(grimmoryApiFactory: factory, grimmoryCredentialStore: store)`. |
| FeatureLists.ServerShelfStore array | With `dao = ServerListDao(database: database)`, register `[RoomServerShelfStore(dao: dao, client: magic), RoomServerShelfStore(dao: dao, client: plain)]` in this order. |

## 3. Tests

All 50 tests from the server module and one deferred app test were ported. The Swift Testing display names retain the Kotlin names. The table counts a case as adapted whenever a platform mechanism changed, even with the same behavioral assertions. No tests skipped or weakened for convenience. No Kotlin fixtures exist for this Android module.

| Kotlin file | Swift file | Faithful | Adapted | Added |
|---|---|---:|---:|---:|
| GrimmoryCatalogSyncServiceTest.kt | GrimmoryCatalogSyncServiceTest.swift | 21 | 3 | 4 |
| GrimmoryProgressSyncServiceTest.kt | GrimmoryProgressSyncServiceTest.swift | 10 | 1 | 1 |
| RemoteDocumentReadCacheTest.kt | RemoteDocumentReadCacheTest.swift | 0 | 5 | 1 |
| AppGrimmoryCoordinatorTest.kt | AppGrimmoryCoordinatorTest.swift | 2 | 2 | 0 |
| GrimmoryEpubProgressUploadTest.kt | GrimmoryEpubProgressUploadTest.swift | 0 | 4 | 1 |
| GrimmoryCredentialStoreTest.kt | GrimmoryCredentialStoreTest.swift | 0 | 2 | 2 |
| GrimmoryTestSupport.kt | GrimmoryTestSupport.swift | — | — | — |
| app/RemoteSourceConnectivityStartupCoordinatorTest.kt, Grimmory probe and RecordingStartupGrimmoryApi | GrimmoryRemoteSourceHealthCheckTest.swift | 1 | 0 | 1 |
| Additional source tests | GrimmorySourceAdditionsTest.swift | 0 | 0 | 12 |
| Additional list tests | GrimmoryListAdaptersAdditionsTest.swift | 0 | 0 | 3 |
| **Total** | **76** | **34** | **17** | **25** |

### Test adaptations

- The two dropped-connection catalog tests use `URLError(.cannotConnectToHost)` for Java ConnectException. The worker-thread case checks an off-main book list, MainActor callback isolation, main-thread delivery and the final step before return. Swift has no injected JVM executor.
- The cancelled upload and the two coordinator cancellation cases assert CancellationError and unchanged state. Swift cancellation carries no exception message.
- Five reader-cache tests use isolated temporary cache roots and real file URLs in place of Robolectric application directories, File and Uri. Four EPUB tests keep the original locator strings and assertions using Foundation.
- The two credential tests use a shared in-memory SessionSecureStorage. Save, reload and clear exercise the shared Keychain mapping. A failing read leaves the stored bytes available for the next start. Android field encryption is outside this store.
- The support file includes FakeGrimmoryCatalogSyncer with a suspending gate, FakeGrimmoryCredentialStore and shared reader and journal fakes. The startup fake counts refreshes and fails unexpected catalog calls. The two synchronous URL methods report a test issue on use.

### Added checks

All added test functions begin with `added`. They exercise progress delivery before failure, four-slot history order, journal and upload cancellation, missing credentials, literal UTF-16 identity, missing refresh tokens, EPUB anchor and escape handling, shared cache downloads and delegation, and the unconfigured probe. Source tests cover sync routing, messages and progress, empty series closure, cover invalidation, active-source filtering, cover access and errors, a persistent download, present and absent descriptions, saved-token renewal, a missing journal session and both journal artifact types. List tests cover ownership and membership, magic rule conversion and updates, disconnected reads and refusal messages.

### Case mapping

Each row identifies the original test by its Kotlin name and its Swift function in the file above. The startup case is the one from the app module.

| Kotlin name | Swift function |
|---|---|
| execute sync non-network failure does not mark source unavailable | `AppGrimmoryCoordinatorTest.executeSyncNonNetworkFailureDoesNotMarkSourceUnavailable()` |
| executeConnect persists session and returns sync guidance message | `AppGrimmoryCoordinatorTest.executeConnectPersistsSessionAndReturnsSyncGuidanceMessage()` |
| execute connect rethrows cancellation | `AppGrimmoryCoordinatorTest.executeConnectRethrowsCancellation()` |
| execute sync rethrows cancellation | `AppGrimmoryCoordinatorTest.executeSyncRethrowsCancellation()` |
| connect validates Grimmory access without writing the catalog | `GrimmoryCatalogSyncServiceTest.connectValidatesGrimmoryAccessWithoutWritingTheCatalog()` |
| sync fetches grimmory catalog and writes remote room entities | `GrimmoryCatalogSyncServiceTest.syncFetchesGrimmoryCatalogAndWritesRemoteRoomEntities()` |
| sync enriches grimmory journal books with detail genres before writing catalog | `GrimmoryCatalogSyncServiceTest.syncEnrichesGrimmoryJournalBooksWithDetailGenresBeforeWritingCatalog()` |
| sync with nothing new on the server writes nothing and keeps the covers | `GrimmoryCatalogSyncServiceTest.syncWithNothingNewOnTheServerWritesNothingAndKeepsTheCovers()` |
| sync keeps the saved catalog and reports the upload when the server stops answering after the save | `GrimmoryCatalogSyncServiceTest.syncKeepsTheSavedCatalogAndReportsTheUploadWhenTheServerStopsAnsweringAfterTheSave()` |
| an upload the main address drops is retried on the backup without fetching the catalog again | `GrimmoryCatalogSyncServiceTest.anUploadTheMainAddressDropsIsRetriedOnTheBackupWithoutFetchingTheCatalogAgain()` |
| refresh loads reading history only for a book read on the server since the last sync | `GrimmoryCatalogSyncServiceTest.refreshLoadsReadingHistoryOnlyForABookReadOnTheServerSinceTheLastSync()` |
| refresh after a sync with nothing new writes nothing and loads no journal history | `GrimmoryCatalogSyncServiceTest.refreshAfterASyncWithNothingNewWritesNothingAndLoadsNoJournalHistory()` |
| refresh writes only the book added on the server | `GrimmoryCatalogSyncServiceTest.refreshWritesOnlyTheBookAddedOnTheServer()` |
| sync reports grimmory journal push failures | `GrimmoryCatalogSyncServiceTest.syncReportsGrimmoryJournalPushFailures()` |
| sync's bar moves until the book list is in, then fills by the counted work | `GrimmoryCatalogSyncServiceTest.syncsBarMovesUntilTheBookListIsInThenFillsByTheCountedWork()` |
| sync works off the caller's thread and hands it every step there, in order, before returning | `GrimmoryCatalogSyncServiceTest.syncWorksOffTheCallersThreadAndHandsItEveryStepThereInOrderBeforeReturning()` |
| reading history counts one book without a plural and large counts with separators | `GrimmoryCatalogSyncServiceTest.readingHistoryCountsOneBookWithoutAPluralAndLargeCountsWithSeparators()` |
| sync can reuse saved access token without logging in | `GrimmoryCatalogSyncServiceTest.syncCanReuseSavedAccessTokenWithoutLoggingIn()` |
| sync refreshes saved token when catalog fetch is unauthorized | `GrimmoryCatalogSyncServiceTest.syncRefreshesSavedTokenWhenCatalogFetchIsUnauthorized()` |
| sync refreshes saved token when progress upload is unauthorized | `GrimmoryCatalogSyncServiceTest.syncRefreshesSavedTokenWhenProgressUploadIsUnauthorized()` |
| sync refreshes saved token when journal pull is unauthorized | `GrimmoryCatalogSyncServiceTest.syncRefreshesSavedTokenWhenJournalPullIsUnauthorized()` |
| sync maps Grimmory read status to finished journal cache | `GrimmoryCatalogSyncServiceTest.syncMapsGrimmoryReadStatusToFinishedJournalCache()` |
| sync pulls remote progress from grimmory books endpoint | `GrimmoryCatalogSyncServiceTest.syncPullsRemoteProgressFromGrimmoryBooksEndpoint()` |
| sync clears progress for grimmory item no longer in catalog | `GrimmoryCatalogSyncServiceTest.syncClearsProgressForGrimmoryItemNoLongerInCatalog()` |
| sync keeps clean progress when grimmory omits book progress | `GrimmoryCatalogSyncServiceTest.syncKeepsCleanProgressWhenGrimmoryOmitsBookProgress()` |
| sync clears clean progress when grimmory marks book unread | `GrimmoryCatalogSyncServiceTest.syncClearsCleanProgressWhenGrimmoryMarksBookUnread()` |
| sync keeps dirty progress when grimmory omits book progress | `GrimmoryCatalogSyncServiceTest.syncKeepsDirtyProgressWhenGrimmoryOmitsBookProgress()` |
| sync keeps dirty progress when grimmory marks book unread | `GrimmoryCatalogSyncServiceTest.syncKeepsDirtyProgressWhenGrimmoryMarksBookUnread()` |
| store saves reloads and clears grimmory session | `GrimmoryCredentialStoreTest.storeSavesReloadsAndClearsGrimmorySession()` |
| store keeps stored session when credential decrypt fails | `GrimmoryCredentialStoreTest.storeKeepsStoredSessionWhenCredentialDecryptFails()` |
| sends the CFI even when the chapter anchor comes first | `GrimmoryEpubProgressUploadTest.sendsTheCFIEvenWhenTheChapterAnchorComesFirst()` |
| sends the chapter and its progress instead of the reader locator when there is no CFI | `GrimmoryEpubProgressUploadTest.sendsTheChapterAndItsProgressInsteadOfTheReaderLocatorWhenThereIsNoCFI()` |
| sends a bare CFI as it is and drops anything else | `GrimmoryEpubProgressUploadTest.sendsABareCFIAsItIsAndDropsAnythingElse()` |
| sends only the percent for an EPUB without a locator | `GrimmoryEpubProgressUploadTest.sendsOnlyThePercentForAnEPUBWithoutALocator()` |
| push pending progress only uploads items with remote Grimmory ids | `GrimmoryProgressSyncServiceTest.pushPendingProgressOnlyUploadsItemsWithRemoteGrimmoryIds()` |
| push keeps a Grimmory copy read later on another device instead of the queued save | `GrimmoryProgressSyncServiceTest.pushKeepsAGrimmoryCopyReadLaterOnAnotherDeviceInsteadOfTheQueuedSave()` |
| sync item ignores grimmory item without remote id | `GrimmoryProgressSyncServiceTest.syncItemIgnoresGrimmoryItemWithoutRemoteId()` |
| sync item does not let remote unread reset clear dirty local progress | `GrimmoryProgressSyncServiceTest.syncItemDoesNotLetRemoteUnreadResetClearDirtyLocalProgress()` |
| failed Grimmory upload does not strand progress in syncing state | `GrimmoryProgressSyncServiceTest.failedGrimmoryUploadDoesNotStrandProgressInSyncingState()` |
| newer local progress is not marked failed after Grimmory upload error | `GrimmoryProgressSyncServiceTest.newerLocalProgressIsNotMarkedFailedAfterGrimmoryUploadError()` |
| finished Grimmory progress uploads explicit finished state | `GrimmoryProgressSyncServiceTest.finishedGrimmoryProgressUploadsExplicitFinishedState()` |
| unread reset Grimmory progress uses reset endpoint | `GrimmoryProgressSyncServiceTest.unreadResetGrimmoryProgressUsesResetEndpoint()` |
| cancelled Grimmory upload rethrows without marking progress failed | `GrimmoryProgressSyncServiceTest.cancelledGrimmoryUploadRethrowsWithoutMarkingProgressFailed()` |
| pdf progress upload converts zero based local page to one based Grimmory page | `GrimmoryProgressSyncServiceTest.pdfProgressUploadConvertsZeroBasedLocalPageToOneBasedGrimmoryPage()` |
| comic progress upload sends one based page and percent from the page count | `GrimmoryProgressSyncServiceTest.comicProgressUploadSendsOneBasedPageAndPercentFromThePageCount()` |
| grimmory startup health check refreshes its session without fetching catalogs | `GrimmoryRemoteSourceHealthCheckTest.grimmoryStartupHealthCheckRefreshesItsSessionWithoutFetchingCatalogs()` |
| online grimmory epub read writes reader cache without persistent download | `RemoteDocumentReadCacheTest.onlineGrimmoryEpubReadWritesReaderCacheWithoutPersistentDownload()` |
| successful grimmory reader cache fetch marks source reachable | `RemoteDocumentReadCacheTest.successfulGrimmoryReaderCacheFetchMarksSourceReachable()` |
| missing grimmory reader cache does not fetch while source is offline | `RemoteDocumentReadCacheTest.missingGrimmoryReaderCacheDoesNotFetchWhileSourceIsOffline()` |
| cached grimmory reader cache reuse does not mark source reachable | `RemoteDocumentReadCacheTest.cachedGrimmoryReaderCacheReuseDoesNotMarkSourceReachable()` |
| cached grimmory reader cache opens while source probe is checking | `RemoteDocumentReadCacheTest.cachedGrimmoryReaderCacheOpensWhileSourceProbeIsChecking()` |

## 4. Platform differences and questions

- The public KeychainGrimmoryCredentialStore and initializer replace the internal Android SharedPreferences store so the app can construct it. The cipher, Android Keystore and encrypted preferences are omitted. Account `unified_reader_grimmory_credentials` has only shared fields. The initializer requires a refresh token. The shared AccessTokenStoredSession protocol exposes it as optional, backed by a required String. Missing storage fields yield no session. Other Kotlin internal declarations stay internal.
- A public protocol and ClosureGrimmoryApiFactory implement the Kotlin fun interface. The download repository specializes the shared final generic type. Its invalidation closure keeps FeatureReaderComics outside the allowed dependency list. The cover repository uses the shared driver contract. Each adapter retains its own request runner.
- The work dispatcher is replaced by a structured concurrent child and an AsyncStream drained on caller isolation before returning or throwing. DataGrimmory owns the four-slot journal group. Catalog fetch failover and post-save failover run independently. A cancelled URL request propagates as cancellation at guarded catches. No detached work or new scheduler.
- FileManager, URL, AsyncMutex and writeFileAtomically replace Android file paths, Uri and coroutine mutexes. Both document caches use the remote file ID and the shared cover identity rules. The read cache only supports book-reader formats and only records reachability after a network fetch.
- Foundation parses stored EPUB locator JSON and decodes the path before upload. Invalid UTF-8 uses replacement characters. Nonstandard JSON accepted by Android JSONObject, non-string href coercion and every malformed percent sequence have not been proven equivalent. The magic-shelf rule refusal retains the message in GrimmoryError. Swift does not retain the JVM cause chain.
- No simulator, device, real Keychain, live server, or full-suite run. The full suite belongs to the reviewing session. No design-system change is needed.

**Question for review.** In `AppGrimmoryCoordinator.kt`, an unchanged catalog skips the cover reset, but the coordinator leaves `SourceSyncExecutionResult.Success.hasCatalogChanges` at its default of true. The Swift code preserves this distinction and tests it. Should Android eventually forward the flag?

### Partial parity coverage

No checkboxes were changed. These are logic paths awaiting app wiring and phone verification.

| Checklist | Lines and scope |
|---|---|
| `parity/data-sync.md` | 20–48 for failover, renewal, incremental writes, conflict handling and progress delivery. 112–152 for Grimmory auth, endpoint use, sync, refresh, EPUB and page mapping, journal pull and push. 196–197 for file identity and temporary cache. 266–271 for the refresh-only probe. 293 for refresh routing. 305–309 for credential persistence. |
| `parity/library.md` | 192 for book descriptions, 196 for read resets, 210 for refresh routing, 251–258 for cover lookup and backfill. |
| `parity/journal-lists-downloads-settings.md` | 32–37 for journal uploads, 204–205 and 459 for shelves, 236–241 and 254 for downloads and cover side effects, 270 and 276–286 for connection and sync feedback. |
| `parity/readers.md` | 69–76 for remote-file access and progress support, 424 for the Grimmory EPUB upload mapping. Reader screens and rendering remain outside this slice. |

## 5. Verification

Ran from `ios/` using the existing package cache. Final lines from each filtered run follow. The package emitted a pre-existing ZIPFoundation watchOS deployment warning. An earlier rebuild also emitted unnecessary try/await warnings in existing DataGrimmoryTests. No warnings in AppGrimmory or AppGrimmoryTests.

```text
scripts/kit-test.sh --disable-automatic-resolution --filter AppGrimmoryTests
✔ Suite RemoteDocumentReadCacheTest passed after 0.012 seconds.
✔ Test run with 76 tests in 9 suites passed after 0.013 seconds.
```

```text
scripts/kit-test.sh --disable-automatic-resolution --filter AppCoreTests
✔ Suite ObserveAppCatalogSnapshotsUseCaseTest passed after 0.348 seconds.
✔ Test run with 463 tests in 70 suites passed after 0.348 seconds.
```

```text
scripts/kit-test.sh --disable-automatic-resolution --filter DataGrimmoryTests
✔ Suite GrimmoryPlatformTests passed after 0.201 seconds.
✔ Test run with 99 tests in 10 suites passed after 0.202 seconds.
```

`xcrun swift-format format -i` ran on the new server and test files. A local file and name comparison matched 23 server source stems and all 50 module test names in order. `git diff --check` exited successfully with no output.

## 6. Suggested port-plan entry

Mark queue line 41 implemented pending review. AppGrimmory covers the 23 server files plus the shared source document cache contract. The 50 module tests and deferred startup probe are ported with 25 additional tests. Record the Keychain mapping, caller-isolated progress relay, public ID parser and injected invalidation callback. Line 45 should assemble the shared services and register the two list stores in magic-first order. Leave device parity open.
