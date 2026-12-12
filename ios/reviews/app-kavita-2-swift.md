# Slice 40 — AppKavita part 2

The offline Mac run passed 142 tests in 13 suites. This slice ports 40 Kotlin cases and adds 21 Swift cases. The 33 page tests passed three further runs. App assembly and phone verification remain open.

## 1. Files and dependencies

All production files below are in `YabaiKit/Sources/AppKavita/`. In addition to the 14 new files, `KavitaAuthHelpers.swift` now holds the shared stored-session request wrapper and a conversion from the refined credential-store protocol to the generic session-store protocol. Each adapter retains its own renewal runner and cooldown.

The test files are in `YabaiKit/Tests/AppKavitaTests/`. Added the four mapped suites below, `KavitaTestSupport.swift`, `KavitaSourceAdditionsTest.swift` and `KavitaListAdaptersAdditionsTest.swift`. In `KavitaCatalogSyncServiceTest.swift` and `KavitaProgressSyncSupportTest.swift`, changed only test helper visibility from file-private scope to module scope for reuse. This report is `reviews/app-kavita-2-swift.md`.

Only two dependency arrays changed in `YabaiKit/Package.swift`.

| Target | Added imports and dependencies |
|---|---|
| AppKavita | CoreCommon, FeatureLibrary, FeatureLibraryCovers, FeatureReaderComics, FeatureDownloads, FeatureLists, FeatureSettings |
| AppKavitaTests | CoreCommon, FeatureLibrary, FeatureLibraryCovers, FeatureReaderComics, FeatureDownloads, FeatureLists. FeatureSettings was already present. |

No lower target changed, no lower declarations became public and no private lower-target helpers were copied. No iOS-only APIs or new external dependencies. Android, Gradle, app wiring, signing, parity files and the plan are unchanged.

## 2. Kotlin coverage

The source root is `../source/kavita/src/main/java/com/example/unifiedreader/`.

| Kotlin | Swift | Behavior |
|---|---|---|
| AppKavitaCoordinator.kt | AppKavitaCoordinator.swift | Connect and refresh validation, saved account, renewal, success, warnings, failures and cover clearing. Internal KavitaSyncPreparation joins the existing KavitaSyncReady in KavitaSessionSaving.swift. |
| AppKavitaRemoteSource.kt | AppKavitaRemoteSource.swift | Typed requests, saved-session flow, progress, fast refresh and series closing. |
| KavitaRemoteSourceHealthCheck.kt | KavitaRemoteSourceHealthCheck.swift | Current access token first, renewal on unauthorized, address failover and missing session. |
| KavitaProgressSyncService.kt | KavitaProgressSyncService.swift | Pull conflict policy, subset flush, renewed tokens and failure blocking. |
| KavitaContentRepository.kt | KavitaContentRepository.swift | Atomic chapter download, local reuse and invalidation. |
| KavitaPageSource.kt | KavitaPageSource.swift | Page driver, full-image previews, chapter dimensions, per-key shared work, clear and trim. |
| KavitaCoverRepository.kt | KavitaCoverRepository.swift | KavitaCoverDataSource, cache driver, URL rewrite and authenticated bytes. Remote display fallback is false. |
| KavitaCoverAccess.kt | KavitaCoverAccess.swift | Active URL, shared directory constants and backfill keys. |
| KavitaBookDescriptionSource.kt | KavitaBookDescriptionSource.swift | Series summary cache, including a successful empty summary. |
| KavitaWantToReadAdapter.kt | KavitaWantToReadAdapter.swift | Series ID lookup, ordered add and remove. |
| KavitaCollectionClientAdapter.kt | KavitaCollectionClientAdapter.swift | Ownership including promoted and Kavita+ collections, current collection on edit, series IDs. |
| KavitaReadingListClientAdapter.kt | KavitaReadingListClientAdapter.swift | Ownership, years, chapter IDs, ordered edits and server entry positions. |
| KavitaJournalSessionClientAdapter.kt | KavitaJournalSessionClientAdapter.swift | Authenticated subset push and no-session return. |
| KavitaSourceJournalPusher.kt | KavitaSourceJournalPusher.swift | Source and journal-artifact filtering through DataKavita. |
| KavitaSourceModule.kt | Deferred to app assembly on line 45 | Hilt construction and registrations only. See wiring below. |

The other ten production files were covered on line 39. No new module or EPUB implementation was required.

### Wiring for line 45

Use the same concrete Keychain store throughout. In the table, `factory` and `store` stand for the first two rows, `policy` is the shared DataRepository connectivity policy, and `reader` and `journal` are the shared ReaderSessionStore and JournalRepository. Register keyed bindings under `.KAVITA`. Reuse the application-scoped instances for page work, covers, descriptions, progress, catalog, credential storage and shelf stores.

| Binding or contract | Construction and inputs |
|---|---|
| AppKavita.KavitaApiFactory | `ClosureKavitaApiFactory { KtorKavitaApi(httpClient: httpClient, baseUrl: $0) }` over the shared URLSession. Build the client for the selected address. |
| AppKavita.KavitaCredentialStore | `KeychainKavitaCredentialStore(storage: secureStorage)` using DataRepository.SessionSecureStorage. The store owns the account and API key mapping. |
| AppKavita.KavitaCatalogSyncer | `KavitaCatalogSyncService(kavitaApiFactory: factory, remoteCatalogWriter: writer, readerSessionStore: reader, journalRepository: journal)`. |
| AppKavita coordinator | `AppKavitaCoordinator(kavitaCatalogSyncer: syncer, kavitaCredentialStore: store, remoteSourceConnectivityPolicy: policy)`. |
| AppCore.RemoteSource | `AppKavitaRemoteSource(kavitaCoordinator: coordinator, kavitaCredentialStore: store)` conforms through TypedRemoteSource. |
| AppCore.RemoteSourceHealthCheck | `KavitaRemoteSourceHealthCheck(kavitaApiFactory: factory, kavitaCredentialStore: store)`. Default startup probe budget remains false. |
| AppCore.RemoteServerAddressPreference | `SourceSessionServerAddressPreference<KavitaStoredSession>(store: store) { session in session.copy { $0.activeBaseUrl = nil } }`. Pass the concrete store. Keep both configured addresses. |
| AppCore.RemoteCoverDataSource through KavitaCoverDataSource | `KavitaCoverRepository(kavitaApiFactory: factory, kavitaCredentialStore: store, coverCacheResolver: resolver)` with the shared RemoteCoverCacheResolver. |
| AppCore.SourceCoverAccess | `KavitaCoverAccess(credentialStore: store)`. |
| FeatureDownloads.RemoteItemDownloadDataSource | `KavitaContentRepository(filesDirectory: filesDirectory, kavitaApiFactory: factory, kavitaCredentialStore: store, cacheInvalidationDispatcher: dispatcher)`. Use the app files root and shared DownloadedRemoteComicCacheInvalidationDispatcher. |
| DataRepository.SourceProgressSync | `KavitaProgressSyncService(kavitaApiFactory: factory, kavitaCredentialStore: store, readerSessionStore: reader)`. |
| FeatureLibrary.RemoteBookDescriptionSource | `KavitaBookDescriptionSource(kavitaApiFactory: factory, kavitaCredentialStore: store)`. |
| DataKavita.KavitaJournalSessionClient | `KavitaJournalSessionClientAdapter(kavitaApiFactory: factory, kavitaCredentialStore: store)`. Pass the concrete adapter to the next row. |
| DataRepository.SourceRemoteJournalPusher | `KavitaSourceJournalPusher(sessionClient: sessionClient, journalRepository: journal)`. |
| FeatureLists.ServerShelfClient, ordered | `KavitaReadingListClientAdapter(kavitaApiFactory: factory, kavitaCredentialStore: store)` as readingLists. |
| FeatureLists.ServerShelfClient, collections | `KavitaCollectionClientAdapter(kavitaApiFactory: factory, kavitaCredentialStore: store)` as collections. |
| FeatureLists.ServerShelfStore array | With `dao = ServerListDao(database: database)`, register `[RoomServerShelfStore(dao: dao, client: readingLists), RoomServerShelfStore(dao: dao, client: collections)]` in this order. |
| FeatureLists.ServerWantToRead | `KavitaWantToReadAdapter(kavitaApiFactory: factory, kavitaCredentialStore: store)`. Android provides this directly. |
| FeatureReaderComics.ComicPageSource, Android SourceComicPages binding | `KavitaPageSource(kavitaApiFactory: factory, kavitaCredentialStore: store, remoteSourceConnectivityPolicy: policy, scope: applicationScope, previewStore: previewStore, readerWorkCoordinator: work)`. Supply the caller's CoreCommon.TaskScope, PersistentComicPagePreviewStore and ReaderWorkCoordinator. Route clear and trim to this same instance. There is no Swift SourceComicPages wrapper in this checkout. |

## 3. Tests

The source module has 100 Kotlin tests. Line 39 ported 62. This slice covers the remaining 38 and the two app startup checks set aside by line 35. Of those 40, **22 are faithful and 18 adapted**, with zero skipped. Swift Testing display names match the Kotlin names. The table counts a change to a JVM exception, file/image API or scheduling mechanism as an adaptation. Ordinary translation to Swift async tests counts as faithful.

| Kotlin file | Swift file | Faithful | Adapted | Added in file |
|---|---|---:|---:|---:|
| source/kavita AppKavitaCoordinatorTest.kt | AppKavitaCoordinatorTest.swift | 6 | 2 | 0 |
| source/kavita KavitaCoverRepositoryTest.kt | KavitaCoverRepositoryTest.swift | 0 | 3 | 1 |
| source/kavita KavitaPageSourceTest.kt | KavitaPageSourceTest.swift | 14 | 13 | 6 |
| app RemoteSourceConnectivityStartupCoordinatorTest.kt, two Kavita cases | KavitaRemoteSourceHealthCheckTest.swift | 2 | 0 | 1 |
| Swift additions | KavitaSourceAdditionsTest.swift | 0 | 0 | 10 |
| Swift additions | KavitaListAdaptersAdditionsTest.swift | 0 | 0 | 3 |

`KavitaTestSupport.kt` maps to `KavitaTestSupport.swift`. The catalog fake records all three calls and can emit progress. FakeKavitaCredentialStore aliases slice 39's FakeStore. The page and cover cases share that fake and StubKavitaApi. The startup suite supplies RecordingStartupKavitaApi. Added tests reuse RecordingKavitaApi, kavitaCatalogItem, KavitaTestReaderSessionStore, KavitaRecordingJournalRepository and journalEntry. No Kotlin fixtures exist for this Android module.

### Individual mappings

Each entry gives the Kotlin source line and exact case name, followed by its Swift method in the corresponding suite above.

#### AppKavitaCoordinatorTest

| Kotlin line and case | Swift method | Adaptation |
|---|---|---|
| 17 · execute sync non-network failure does not mark source unavailable | `executeSyncNonNetworkFailureDoesNotMarkSourceUnavailable` | Faithful |
| 43 · execute fast sync skips cover reset when catalog is unchanged | `executeFastSyncSkipsCoverResetWhenCatalogIsUnchanged` | Faithful |
| 77 · execute fast sync resets covers when catalog changed | `executeFastSyncResetsCoversWhenCatalogChanged` | Faithful |
| 112 · sync on the saved sign-in keeps a pair renewed while it ran | `syncOnTheSavedSignInKeepsAPairRenewedWhileItRan` | Faithful |
| 141 · sync that renews and then fails keeps the renewed pair | `syncThatRenewsAndThenFailsKeepsTheRenewedPair` | Faithful |
| 167 · password connect saves its own sign-in, not a renewal of the old one | `passwordConnectSavesItsOwnSignInNotARenewalOfTheOldOne` | Faithful |
| 196 · execute connect rethrows cancellation | `executeConnectRethrowsCancellation` | Swift CancellationError carries no message. Check the thrown type and unchanged store. |
| 226 · execute sync rethrows cancellation | `executeSyncRethrowsCancellation` | Swift CancellationError carries no message. Check the thrown type and unchanged store. |

#### KavitaCoverRepositoryTest

| Kotlin line and case | Swift method | Adaptation |
|---|---|---|
| 57 · cachedCover marks original as fallback and getCoverUri backfills grid thumbnail | `cachedCoverMarksOriginalAsFallbackAndGetCoverUriBackfillsGridThumbnail` | Temporary file URLs and a 6×9 blue JPEG at quality 0.9 via CoreGraphics and ImageIO replace Android File, Uri and Bitmap. |
| 109 · getCoverUri rewrites synced primary cover URL to active backup server | `getCoverUriRewritesSyncedPrimaryCoverURLToActiveBackupServer` | Temporary file URLs and a 6×9 blue JPEG at quality 0.9 via CoreGraphics and ImageIO replace Android File, Uri and Bitmap. |
| 154 · cachedCover reuses primary address cache while connected through backup address | `cachedCoverReusesPrimaryAddressCacheWhileConnectedThroughBackupAddress` | Temporary file URLs and a 6×9 blue JPEG at quality 0.9 via CoreGraphics and ImageIO replace Android File, Uri and Bitmap. |

#### KavitaPageSourceTest

| Kotlin line and case | Swift method | Adaptation |
|---|---|---|
| 54 · load page image reuses cached bitmap for repeated requests | `loadPageImageReusesCachedBitmapForRepeatedRequests` | Faithful |
| 69 · kavita remote page source supports cbr comics | `kavitaRemotePageSourceSupportsCbrComics` | Faithful |
| 86 · successful kavita page load marks source reachable | `successfulKavitaPageLoadMarksSourceReachable` | Faithful |
| 105 · failed kavita page load marks source unavailable | `failedKavitaPageLoadMarksSourceUnavailable` | URLError.timedOut represents the retryable IOException. |
| 127 · prefetch around requests nearest surrounding pages for kavita comics | `prefetchAroundRequestsNearestSurroundingPagesForKavitaComics` | Check the exact candidate order and the actual request multiset separately. Swift schedules concurrent jobs without the virtual dispatcher’s FIFO start order. |
| 145 · custom prefetch window requests a larger forward-biased range for kavita comics | `customPrefetchWindowRequestsALargerForwardBiasedRangeForKavitaComics` | Wait for TaskScope to drain in place of virtual time. |
| 165 · page preview uses full page image instead of kavita thumbnail endpoint | `pagePreviewUsesFullPageImageInsteadOfKavitaThumbnailEndpoint` | Faithful |
| 179 · page metadata uses kavita chapter dimensions before full image bytes | `pageMetadataUsesKavitaChapterDimensionsBeforeFullImageBytes` | Faithful |
| 200 · wide kavita page preview uses full page image without consulting dimensions | `wideKavitaPagePreviewUsesFullPageImageWithoutConsultingDimensions` | Faithful |
| 222 · page metadata falls back to full image when kavita chapter dimensions fail | `pageMetadataFallsBackToFullImageWhenKavitaChapterDimensionsFail` | Faithful |
| 238 · page preview ignores kavita chapter dimension failures | `pagePreviewIgnoresKavitaChapterDimensionFailures` | Faithful |
| 255 · concurrent kavita metadata requests share one chapter dimensions request | `concurrentKavitaMetadataRequestsShareOneChapterDimensionsRequest` | Faithful |
| 289 · clearing kavita source cache clears chapter dimensions metadata | `clearingKavitaSourceCacheClearsChapterDimensionsMetadata` | Faithful |
| 316 · kavita chapter dimensions metadata is keyed by server url | `kavitaChapterDimensionsMetadataIsKeyedByServerUrl` | Faithful |
| 366 · page image preview warms authoritative page metadata | `pageImagePreviewWarmsAuthoritativePageMetadata` | Faithful |
| 383 · preview prefetch is disabled for kavita page image previews | `previewPrefetchIsDisabledForKavitaPageImagePreviews` | Wait for TaskScope to drain. |
| 399 · preview prefetch priority is ignored for kavita page image previews | `previewPrefetchPriorityIsIgnoredForKavitaPageImagePreviews` | Wait for TaskScope to drain. |
| 419 · visible preview requests the matching full page image | `visiblePreviewRequestsTheMatchingFullPageImage` | Faithful |
| 432 · page image preview does not reuse persistent thumbnail bytes after source recreation | `pageImagePreviewDoesNotReusePersistentThumbnailBytesAfterSourceRecreation` | Temporary directory URL and caller scope replace File and the dispatcher. |
| 469 · page preview version updates after page image preview bytes are cached | `pagePreviewVersionUpdatesAfterPageImagePreviewBytesAreCached` | Subscribe and read the initial zero before loading, then await the next version. |
| 489 · clear invalidates cached kavita pages | `clearInvalidatesCachedKavitaPages` | Faithful |
| 503 · clear prevents in flight request from re populating cache | `clearPreventsInFlightRequestFromRePopulatingCache` | Gate the network response across clear using Swift tasks. |
| 523 · cancelled visible caller cancels page request and releases coordinator | `cancelledVisibleCallerCancelsPageRequestAndReleasesCoordinator` | Cancel and join the visible task at the blocked request, then drain the scope. |
| 555 · visible load interrupts in flight metadata page request | `visibleLoadInterruptsInFlightMetadataPageRequest` | Wait for the second page request before releasing the gate. |
| 579 · visible load interrupts in flight prefetched page request | `visibleLoadInterruptsInFlightPrefetchedPageRequest` | Gate page 3 specifically so unrelated prefetch jobs cannot occupy both permits. Wait for its second request. |
| 608 · completed metadata request warms byte cache before later visible load | `completedMetadataRequestWarmsByteCacheBeforeLaterVisibleLoad` | Drain the fetch scope before the subsequent visible request. |
| 636 · load aborts when kavita session is cleared before deferred byte fetch starts | `loadAbortsWhenKavitaSessionIsClearedBeforeDeferredByteFetchStarts` | The visible byte fetch runs inline. Clear the session on its second read to reproduce the deferred-fetch boundary. |

#### KavitaRemoteSourceHealthCheckTest

| Kotlin line and case | Swift method | Adaptation |
|---|---|---|
| 201 · kavita startup health check accepts current access token before refreshing | `kavitaStartupHealthCheckAcceptsCurrentAccessTokenBeforeRefreshing` | Faithful |
| 225 · kavita startup health check refreshes after rejected access token | `kavitaStartupHealthCheckRefreshesAfterRejectedAccessToken` | Faithful |

### Added coverage

The 21 added tests use the `added` prefix. They check fast and full routing, progress order and fractions, source messages and series, missing API keys, URL cancellation, progress upload and pull, atomic download and invalidation, cached summaries including a missing one, journal gating and ratings, all three list adapters, cover access and fallback, and an unconfigured probe. Six page additions check failure retry, preservation of successful dimensions, independent caller cancellation, clear, URL and scope cancellation, active address and slash normalization, UTF-16 keys and dimension numbering.

## 4. Differences and questions

- Swift uses the caller's TaskScope and the existing concurrency of the reader and catalog targets. There is no dispatcher argument. The page source wraps the final RemoteComicPageSource and supplies its driver. A Mutex protects literal-keyed metadata and request maps. A per-request CurrentValueFlow replays completion to independently cancellable waiters. Clear removes the entries under the lock, then publishes cancellation and cancels work outside it. A late completion must still own its entry to write the cache. Kotlin checks identity when removing the request, but writes successful metadata without that extra guard. Swift prevents a cancelled, uncooperative fetch from repopulating a cleared cache.
- Swift's prefetch scheduler can start independent downloads out of candidate order. The exact ordered candidate list and the complete request set were verified separately. The existing base runs visible requests inline. The test for losing a session before the byte fetch uses the actual second session lookup.
- The cover repository composes the final generic repository. The content repository is a public specialization with a convenience initializer over a files-directory URL. Kotlin File and Uri map to URL. The app supplies the already-ported Keychain store. No Android context, Hilt, work dispatcher or credential cipher was introduced.
- Public TypedRemoteSource requirements expose the four request methods that Kotlin inherits as protected. The concrete types in this slice already have public Kotlin constructors. No Kotlin internal type needed promotion for app assembly. KavitaSyncPreparation, KavitaSyncReady and the coordinator's preparation and execution methods remain internal. Swift spells out the two ordinary RemoteSource message defaults because protocol extensions have no super call.
- Swift uses KavitaError for exact localized error strings. CancellationError has no Kotlin message payload. Cancelled URL requests follow the project cancellation rule. There are no other known intentional behavior changes.

**Question about content failure.** In `KavitaPageSource.kt:81–99, 142–169`, the page failure hook records connectivity. Only clear empties both chapter maps. Failure to obtain dimensions removes the in-flight request without caching a result, so the next lookup retries. A page-image failure leaves previously fetched dimensions intact. The implementation and an added test follow that Kotlin behavior. Evicting successful dimensions after a page-image failure would change the reference behavior.

### Parity checklist lines covered in part

| File under parity/ | Lines and scope |
|---|---|
| data-sync.md | 20–28 and 34–45 for address and token handling and conflict decisions. 50–65, 71–87, 89–106 for Kavita session, endpoint consumers, refresh selection and progress. 262–273, 281, 288–292 for health checks, connectivity, flush and fast refresh. |
| readers.md | 124, 130–138, 187–194, 204–208 for CBZ/CBR pages, dimensions, image previews, caching, prefetch and trimming. |
| library.md | 174 and 192 for series descriptions, 210 for refresh, 251–257 and 265–268 for disk covers, variants and backfill access. |
| journal-lists-downloads-settings.md | 32–37 for journal entries, 170–172, 206–209 and 457–458 for reading lists, collections and Want to read, 229–242 for stored files and download side effects, 270 for source state. |

These are logic contributions. No boxes were ticked. Phone UI, a live server, simulator, startup assembly and the full package run were outside this slice.

## 5. Verification

Read the port plan, architecture rules, design-system index, source module, tests, Swift contracts and parity files with `cat`, `sed`, `rg` and `nl`. Checked the working tree with `git status --short`, `git diff` and `git diff --check` (clean whitespace check). Used `swift format format --in-place` on new Swift files. A local name comparison found 8/8 coordinator, 3/3 cover, 27/27 page and 2/2 startup test names.

The first builds exposed a missing argument label and a Swift type-checker diagnostic failure converting the refined store existential. The final code opens it in a protocol extension in AppKavita. No AppKavita or AppKavitaTests warnings remain. SwiftPM printed an unrelated watchOS deployment-target deprecation in the cached ZIPFoundation manifest. No packages were fetched.

Final output from `scripts/kit-test.sh --disable-automatic-resolution --filter AppKavitaTests` (exit 0):

```text
✔ Suite KavitaCoverRepositoryTest passed after 0.046 seconds.
✔ Test "sync fetches kavita series details serially" passed after 0.061 seconds.
✔ Suite KavitaCatalogSyncServiceTest passed after 0.069 seconds.
✔ Test run with 142 tests in 13 suites passed after 0.070 seconds.
```

This SwiftPM rejects `--num-repetitions` as an unknown option. Ran `scripts/kit-test.sh --disable-automatic-resolution --skip-build --filter AppKavitaTests.KavitaPageSourceTest` three separate times (all exit 0).

```text
✔ Test run with 33 tests in 1 suite passed after 0.047 seconds.
✔ Test run with 33 tests in 1 suite passed after 0.017 seconds.
✔ Test run with 33 tests in 1 suite passed after 0.012 seconds.
```

No lower-target filtered runs were needed. The unfiltered suite was intentionally left to the reviewing session.

## 6. Suggested IOS_PORT_PLAN.md update

Mark line 40 implemented and ready for review. The fourteen remaining behavior files from source/kavita are in AppKavita, including AppKavitaRemoteSource after the server refactor. The two line-35 Kavita health checks are covered. All 100 source-module tests are now represented across lines 39 and 40. Line 40 ports 40 cases including the two app cases (22 faithful, 18 adapted), adds 21 and passes 142 total. No lower-target visibility changes. Keep line 45 assembly and on-device parity open. Update the stale pending notes at data-sync.md lines 56 and 266–267 when the reviewer records this slice.
