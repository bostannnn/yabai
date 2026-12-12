# Slice 31 — AppCore covers

## 1. Files and dependencies

New production files are under `YabaiKit/Sources/AppCore/`. The declaration table below lists all nine. Tests live in `YabaiKit/Tests/AppCoreTests/` in the seven suites in §3 plus `CoverTestSupport.swift`. This report is `reviews/app-covers-swift.md`.

Changed existing files

- `YabaiKit/Package.swift` adds `AppCore → FeatureLibraryCovers` (variants, registry, persistent store and resolver) and `AppCore → DataLocal` (EPUB metadata and ZIP entry reads). `AppCoreTests → ReadiumZIPFoundation` writes temporary archives using the already pinned product. No other manifest edits, new packages or pin changes.
- `YabaiKit/Sources/DataLocal/LocalDocumentArchiveParsing.swift` exposes `extractEpubMetadata(url:)`, `readZipEntryBytes(url:entryName:)` and `ImportedEpubMetadata`. The latter exposes the `coverEntryName` getter and its required existing `==` and `hash(into:)` witnesses. Other fields, setter and memberwise initializer stay internal.
- `YabaiKit/Sources/DataRepository/ServerBaseUrlValidation.swift` exposes `RemoteURI`, `init?(_:)`, the `scheme` getter, mutable `fragment` and `rendered()` to reuse strict Java-style parsing and reconstruction as required by AGENTS.md. Both existing source files have access-control edits only. Cache-name production code is unchanged.

## 2. Kotlin coverage

R moved the shared contracts and repository to `source:core` (C), and step 4c added `SourceCoverAccess` and promoted the backfill target. The remaining files are in `app` (A). Session-aware URL rewriting and current and legacy names belong to each server. The controller receives two keyed maps, the preloader only the data sources and the backfiller only the access map. The download providers still form an ordered list. No credential stores enter the backfiller. The repository takes a typed session store for address failover. The older survey's three-server wiring and feature-target placement are superseded. Only two servers remain after the Stump removal. Line 42 is dropped. Shared Swift production code names no server.

Each Kotlin file below maps to the same basename with a Swift extension unless the row gives another destination. Public Swift types expose their initializers, model fields and contract methods. Internal test helpers remain internal. All eight requested files and the two state aliases are covered.

| Kotlin file | Declarations | Swift destination or adaptation |
|---|---|---|
| C/RemoteCoverDataSource.kt | `CachedRemoteCover(uri, isPersistent, matchesRequestedVariant)` | Value type with URL and the same default match flag |
| C/RemoteCoverDataSource.kt | `RemoteCoverDataSource`, `sourceType`, `usesRemoteDisplayFallback`, `cachedCover`, `getCoverUri`, `warmCacheIndexes`, `clearCachedCovers` | Sendable protocol with default true and no-op warm-up witnesses |
| C/RemoteCoverVariants.kt | `LibraryCoverImageVariant.toCoverAssetVariant` | Public extension covering all six cases |
| C/SourceCoverAccess.kt | `SourceCoverAccess.remoteCoverUrl`, `backfillTarget`, `DownloadedRemoteCoverBackfillTarget(storage, baseFileName, legacyBaseFileNames)` | Protocol and literal-keyed value equality |
| C/SourceCoverRepository.kt | `SourceCoverRepository<Session, Api>`, `sourceType`, `storage`, `credentialStore`, `createApi`, `coverCacheResolver`, `sourceName` | Final `SourceCoverRepository<Driver>` with these inputs, explicit fallback option and shared `SourceType.coverSourceName` |
| C/SourceCoverRepository.kt | `coverCacheFileName`, `legacyCoverCacheFileNames`, `downloadCover` | Public `SourceCoverDriver` requirements with associated `Session` and `Api` |
| C/SourceCoverRepository.kt | `cachedCover`, `getCoverUri`, `warmCacheIndexes`, `clearCachedCovers` | Same methods over `RemoteCoverCacheResolver`, `activeSessionFor`, `runWithStoredSessionAddressFailover` and `writeFileAtomically` |
| A/DownloadedRemoteCoverCacheBackfillSideEffect.kt | `DownloadedRemoteCoverCacheBackfiller`, `comicArchiveCodecs`, `deferredBackfillScope`, `deferredBackfillLock`, `deferredBackfillJobsByItemId` | Same class with injected cache directory, download providers, store, access, renderer, reader and scope. `defaultComicArchiveCodecs` supplies ZIP then RAR. `jobs` uses a mutex and UTF-16 keys |
| A/backfill | `hasStoredDocument`, `supportsDownloadCompletion`, `shouldDeferBackfillForReader`, `scheduleBackfillOriginalCoverFromStoredDocument`, `scheduledBackfillJobFor` | Same methods, caller-owned tasks with identity-checked cleanup |
| A/backfill | `backfillOriginalCoverFromStoredDocument`, `hasCachedCover`, `coverBytesFor`, `comicCoverBytesFor`, `epubCoverBytesFor`, `coverBackfillTarget` | Same methods with target lookup inlined. Check current and legacy names before and after the reader wait and under the store's asynchronous folder lock |
| A/backfill | `DownloadedPdfCoverRenderer.coverBytes`, `AndroidDownloadedPdfCoverRenderer.coverBytes`, `PDF_COVER_RENDER_LONG_EDGE_PX` | Protocol and `CoreGraphicsDownloadedPdfCoverRenderer`, first page, rotated media-box dimensions, Float scaling to `longEdge` 1200, white canvas and ImageIO PNG |
| A/backfill | `DownloadedRemoteCoverBackfiller.hasStoredDocument`, `backfillOriginalCoverFromStoredDocument`, `DownloadedRemoteCoverCacheBackfillSideEffect.supports`, `onDownloadCompleted`, `BackfillableCoverFormats`, `LOG_TAG` | Same protocol and side effect, `backfillableCoverFormats`, logging dropped |
| A/RemoteCoverController.kt | `RemoteCoverController`, `sourceTypeByItemId`, `pendingCoverKeys`, `activeRequestNonceByKey`, `coverRequestJobsByKey`, `nextRequestNonce`, `RemoteCoverRequestKey` | Main-actor class. One ordered `requests` entry contains task and nonce per literal item ID, variant and identity |
| A/controller | `sourceResetVersionBySource`, `_coverResetGeneration`, `coverResetGeneration`, `sourcesBeingReset`, `warmedSources`, `sourceWarmupJobs`, `lastErrorMessageBySource`, `backgroundScope`, `coverRequestSemaphore` | `sourceResetVersions`, public `CurrentValueFlow<Int64>`, reset/warmed sets, `warmups`, per-source errors, `applicationScope` and `semaphore` |
| A/controller | `coverImageUrlFor`, `coverPrefetchKeyFor`, `cachedCoverUri`, `remoteFallbackCoverUrlFor`, `versionRemoteCoverUrl` | Same entry points and version helper with cached lookup and access lookup inlined |
| A/controller | `ensureCoverCached`, `isActiveRequest`, `prepareSource`, `scheduleCacheWarmup`, `onLibraryViewportScrollingChanged` | Same entry points. `fetch` owns the local active check and `warm` owns warm-up completion |
| A/controller | `resetSource`, `refreshSourceAfterCatalogSync`, `removeMissingItems`, `clearSource`, `sourceResetVersion`, `bumpSourceResetVersion`, `cancelRequestsForSource`, `clearCachedUrisForSource` | Same first six methods. `itemIds(for:)` and `removeItems` combine cancellation and registry removal, keeping source ownership until reset finishes |
| A/controller | `REMOTE_COVER_CACHE_CONCURRENCY`, `NO_COVER_IDENTITY_PREFETCH_SEGMENT`, `defaultOnlineCoverConnectivityPolicy`, `LOG_TAG` | Lower camel case constants, every nonlocal source marked reachable by default, logging dropped |
| A/RemoteCoverPreloader.kt | `RemoteCoverPreloadProgress(processedCount, totalCount, currentTitle, failedCount)`, `fraction`, `label`, `RemoteCoverPreloadResult(totalCount, succeededCount, failures)`, `failedCount`, `message` | Public value types and computed properties |
| A/preloader | `RemoteCoverPreloadFailure(item, variant, reason)`, `RemoteCoverPreloadTarget(item, variant)`, `failure` | Public value types and file-private helper |
| A/preloader | `RemoteCoverPreloader`, `preload`, `preloadTargets`, `preloadTarget`, `buildTargets`, `defaultCoverPreloadVariants`, `REMOTE_COVER_PRELOAD_CONCURRENCY` | Same class and preload methods. Target filtering and stable distinct asset variants in `preload`, five defaults in its signature, four permits per batch |
| A/AppViewModelSupport.kt lines 3–4 | `AppUiStateProvider`, `AppUiStateUpdater` | Public main-actor closure aliases in AppCoverPreloadController.swift |
| A/AppCoverPreloadController.kt | `AppCoverPreloadController`, `activeJobsBySource`, `activeClearCacheJobsBySource`, `activeProgressBySource`, `failedTargetsBySource`, `cancellingSources` | Main-actor class with `activeJobs`, `clearJobs`, `activeProgress`, `failedTargets`, `cancellingSources` |
| A/app preload | `preloadCovers`, `retryFailedCovers`, `cancelPreload`, `clearCachedCovers`, `startPreload`, `cancellationMessage`, `updatePreloadState` | Same names. Job bodies in `run` and `clear`, with `handleFailure` and `pending`. `preloadCovers` throws through the existing library target builder |
| A/app preload | `toFailureUiItems`, `toPendingFailureUiItems`, `groupedFailuresByItemForPreloadUi`, `groupedTargetsByItemForPreloadUi` | CoverPreloadFailures.swift array extensions and shared `groupedForPreloadUi` preserving first-seen IDs and variants |
| A/app preload | `coverPreloadFailureTitle`, `coverVariantSummary`, `readableCoverFailureReason`, `JsonStatusRegex`, `JsonTitleRegex`, `MAX_VARIANTS_TO_LIST`, `MAX_FAILURES_TO_SHOW` | CoverPreloadFailures.swift, same functions, regex searches and limits of three and eight |

## 3. Tests

All 28 Kotlin tests were ported with camel-case names. None were skipped or disabled. There are 19 additional Swift tests, for 47 slice tests. These Android modules have no cross-platform fixture run.

| Suite under AppCoreTests | Kotlin | Ported | Added | Coverage and adaptation |
|---|---:|---:|---:|---|
| RemoteCoverControllerTest.swift | 15 | 15 | 0 | Main actor, file URLs, gated requests and resets, scope drain in place of virtual time. A checked continuation returns a stale URL even after cancellation |
| RemoteCoverPreloaderTest.swift | 4 | 4 | 2 | Recording provider and thrown Swift cancellation. Added all variant mappings, shelf deduplication, missing URI and exact progress/result strings |
| AppCoverPreloadControllerTest.swift | 2 | 2 | 3 | Same issue grouping and retry labels. Added mixed failure reasons and display cap, cancellation and reset, and retrying failed variants only |
| DownloadedRemoteCoverCacheBackfillSideEffectTest.swift | 3 | 3 | 6 | Temporary files, green 6×9 JPEG, ZIP writer and a recording PDF renderer. Added natural CBZ order and CBR-to-ZIP fallback, EPUB, two-page PDF with full-size PNG pixel checks, current/legacy hits, local/unsupported items, one job per active-reader item |
| RemoteCoverCacheFileNameTest.swift | 4 | 4 | 0 | All assertions retained, including the duplicate calls. The absent server wrapper delegates exactly to `remoteLegacyCacheFileNames(extension:fileKey:)` with `remoteFileId` and nil session, tested directly |
| SourceCoverRepositoryTest.swift | 0 | 0 | 4 | Fake addressed session, driver and store with real file resolver. Warm legacy hit, miss and persistence, exact hit without session, clearing, failed download, backup selection and saved address, source and session guards |
| AddedCoverCoordinationTest.swift | 0 | 0 | 4 | Both four-permit peaks, one fetch per repeated visible key, ordered counts, offline display, URL versioning, missing items and error suppression |

The provider doubles model the server adapters' fallback flags and unchanged fixture URLs without linking concrete servers. The reader test checks that completion returns while the lease is still held, then joins the scheduled task after closing the lease. The PDF test checks a white corner and black center at native resolution. An initial downsampled pixel assertion failed and was replaced by the full-size check.

## 4. Decisions, deviations and questions

- As in line 26, a final generic repository makes cache and failover behavior non-overridable while the driver binds concrete API and session types without casts. The fallback parameter defaults to true. Both current adapters must pass false.
- The two controllers and state callbacks share the visible registry's main actor so synchronous lookups and state transitions remain ordered. The caller supplies every task scope. Fetch and bulk work use separate four-permit `ComicAsyncSemaphore` instances. The task-group parent reports progress serially in completion order and awaits the UI callback. The store already owns the asynchronous storage lock. No synchronous mutex spans a suspension.
- File URLs replace Android URIs and injected directories replace Context. CoreGraphics and ImageIO replace PdfRenderer and Bitmap. No PDFView or iOS-only APIs. Rasterization can vary by platform. Invalid or empty PDFs that CoreGraphics cannot open yield nil. The tests exercise valid first-page rendering and ZIP fallback for an archive marked CBR. No real server, device, simulator or Android run.
- Dropped Android logging, timing used solely for logs, Hilt annotations and dispatcher arguments. User-facing messages remain. No constructor collectors or startup tasks were needed.
- **Question for Android parity.** `core/model/.../SuspendCatching.kt` rethrows cancellation before the `onFailure` branch in `AppCoverPreloadController.kt`. A user cancellation therefore leaves the running “Cancelling cover preload…” state until a later update. The job still leaves the map and reset works. The Swift port retains the unreachable final-message branch and verifies the observable behavior. Should Android eventually publish the terminal state?

## 5. Verification

Only the requested filters ran. The full suite is reserved for the external review. The initial DataLocal command with automatic resolution disabled still triggered SwiftPM's attempt to clone GRDB's optional SQLiteCustom/src submodule. Connection to the local proxy failed. Subsequent runs used the existing cache with these process-local exports and no network access.

```sh
export GIT_ALLOW_PROTOCOL=file GIT_CONFIG_COUNT=1
export GIT_CONFIG_KEY_0=submodule.SQLiteCustom/src.update GIT_CONFIG_VALUE_0=none
export NSUnbufferedIO=YES
```

Early build diagnostics required public equality and hash witnesses on the newly public metadata. The first AppCore run exposed the PDF sampling issue described above. Final logs show no warnings in changed targets. The dependency manifest at `.build/checkouts/ZIPFoundation/Package.swift:24` warns that watchOS v4 is deprecated.

`scripts/kit-test.sh --disable-automatic-resolution --filter AppCoreTests`

```text
✔ Test addedCbzFirstNaturalImageAndCbrFallbackToZip() passed after 0.114 seconds.
✔ Suite DownloadedRemoteCoverCacheBackfillSideEffectTest passed after 0.115 seconds.
✔ Test run with 181 tests in 25 suites passed after 0.116 seconds.
```

`scripts/kit-test.sh --disable-automatic-resolution --filter DataLocalTests` stalled twice. On the unbuffered retry all 54 tests started with no completion for over 90 seconds. Both processes were interrupted. The same filter passed twice serially, including after the last changes.

`scripts/kit-test.sh --disable-automatic-resolution --filter DataLocalTests --no-parallel`

```text
✔ Test "comic archive title strips cbz and cbr suffixes case insensitively" passed after 0.001 seconds.
✔ Suite LocalDocumentComicWriterTest passed after 0.001 seconds.
✔ Test run with 54 tests in 7 suites passed after 1.477 seconds.
```

`scripts/kit-test.sh --disable-automatic-resolution --filter FeatureLibraryCoversTests`

```text
✔ Test "Added: small source keeps its size and sampled large source fits its proportions" passed after 0.159 seconds.
✔ Suite LibraryCoverThumbnailGeneratorTest passed after 0.159 seconds.
✔ Test run with 32 tests in 6 suites passed after 0.160 seconds.
```

`git diff --check` exited 0 with no output. Separate scans found no trailing whitespace in new files and no server names, force unwraps or unchecked sendability in the new production code.

## 6. Suggested IOS_PORT_PLAN.md update

Line 31 implemented, pending review. AppCore owns the shared cover contracts, typed repository, downloaded-file backfill and visible and bulk preload coordination after R. All 28 Kotlin tests ported, 19 added. AppCore 181 and FeatureLibraryCovers 32 passed. DataLocal 54 passed serially after the parallel stall. Record the main-actor controller isolation, typed driver and two production edges in Decisions. No design-system change is needed.

- Line 33 should forward the library actions for cover lookup, source warm-up, prefetch key, reset generation, requests and scroll changes on the main actor.
- Line 38 should supply the state closures and caller-owned scopes, delegate preload, retry, cancel and clear actions, and connect source lifecycle updates and error presentation.
- Line 40 should provide the Kavita driver, access implementation, session-aware legacy naming, URL rewrite and authenticated download.
- Line 41 should provide the Grimmory driver and access implementation, including file-ID names, address rewriting and authenticated download. Both server implementations should disable display fallback. The app wiring supplies the keyed maps and shared store.
