# Slice 36 · Reader actions and comic source composition

Implemented all nine requested Kotlin files in `AppCore`. The filtered Mac run finished with 453 passed, three disabled and zero failures. No changes outside iOS.

## 1. Files and ownership

Under `YabaiKit/Sources/AppCore/`, added the eleven Swift files named by the declaration table below. Changed `RemoteSourceLibraryLists.swift` to complete the existing cache protocol. The reader coordinator is split across `AppReaderCoordinator.swift` (205 lines, navigation, close and action entry points), `AppReaderOpening.swift` (208, selection generation and access through opening) and `AppReaderCompletion.swift` (47, candidate and next-book lookup). Order and resolution stay in the two small dedicated types/files from Kotlin. The downloaded source splits into `DownloadedRemoteComicPageSource.swift` (143, page source and observations) and `DownloadedComicRecords.swift` (220, record provider, inspection and diagnostics). All are below 250 lines of coordination.

Under `YabaiKit/Tests/AppCoreTests/`, added `AppReaderCompletionOrderTest.swift`, `AppReaderNextItemResolverTest.swift`, `ReadableAccessResolverTest.swift`, `RemoteReaderContentPreparerTest.swift`, `DownloadedRemoteComicPageSourceTest.swift`, `DownloadedComicTestSupport.swift`, `AppReaderCoordinatorAddedTest.swift`, `AppRemoteDownloadControllerAddedTest.swift` and `CompositeComicPageSourceAddedTest.swift`. Added this report at `reviews/app-reader-actions-swift.md`.

**Dependencies and visibility.** No new edges, packages, targets or edits to `Package.swift`. No existing member needed promotion to public. The new reader cache requirements and defaults are public on the existing public protocol. The app shell, Android, signing, design system and port plan are unchanged.

## 2. Kotlin coverage

The Kotlin paths are relative to `app/src/main/java/com/example/unifiedreader/` except for `SourceComicPages.kt` in the matching `source/core` package. Swift file stems below refer to `AppCore`.

| Kotlin file and declarations | Swift destination and behavior |
|---|---|
| AppReaderCompletionOrder.kt · AppUiState.readerCompletionOrder, listCompletionCandidates | AppReaderCompletionOrder · same names, UTF-16 membership, append missing listed imports in fallback order |
| AppReaderNextItemResolver.kt · AppReaderNextItemResolver, constructor, nextUnreadAfter | AppReaderNextItemResolver · same names, assembler.summaries reads both live store flows. Last duplicate wins in ModelStringMap. Both library continuation resolvers are reused |
| ReadableAccessResolver.kt · ReadableAccessDecision, LocalFile, DownloadedRemoteFile, PrepareRemoteFile, RemoteStream, BlockedRemoteUnavailable(sourceType) | ReadableAccessResolver · Hashable enum with the same cases and source payload |
| ReadableAccessResolver, constructor, resolve, ReadableItem.canOpenRemoteStream | ReadableAccessResolver.resolve · local, stored or cached, connectivity, profile.remoteStreamFormats, canStoreDocument and preparation fallback in order |
| RemoteReaderContentPreparer.kt · RemoteReaderContentPreparer, constructor, prepare | RemoteReaderContentPreparer · begin performs synchronous checks. prepare(item:) and prepare(_:using:) handle delegated reading, cancellation and reachability. PreparationError carries Kotlin's two error strings |
| RemoteReaderContentPreparationResult, Ready, Failure(failure) | RemoteReaderContentPreparer · same enum cases and SourceProgressSyncFailure |
| AppReaderCoordinator.kt · AppReaderCoordinator, constructor, readerSelectionRequestId | AppReaderCoordinator assembles AppReaderOpening and AppReaderCompletion. AppReaderOpening.selection is wrapping Int32, changed through invalidateSelection |
| onTopLevelSelected, onLibrarySourceSelected | AppReaderCoordinator · corresponding actions invalidate pending selections before updating state |
| onItemSelected, openReader | AppReaderCoordinator.onItemSelected → AppReaderOpening.select and its open closure. Series navigation returns early. Retention and refresh precede the access branch. notifyReaderOpening precedes the state update |
| prepareRemoteFileAndOpen | AppReaderOpening.select, beginPreparation and finishPreparation. Refresh on ready precedes the stale-request guard |
| syncProgressForDownloadedItem, DOWNLOADED_PROGRESS_PULL_BEFORE_OPEN_MILLIS | AppReaderOpening.pullDownloaded · 2,000 ms, suppress downloaded retryable failures, refresh successful current requests |
| syncProgressBeforeOpen, LOG_TAG | AppReaderOpening.syncBeforeOpen and logger, with the extra pre-open warning in select |
| libraryScrollPositionByContext, removeEldestEntry, LIBRARY_SCROLL_POSITION_CACHE_LIMIT, libraryScrollPositionFor, onLibraryScrollPositionChanged, clearLibraryScrollPosition | AppReaderCoordinator.positions and same three methods. Reinsert on read and write, evict eldest above 64 |
| onBackPressed | AppReaderCoordinator.onBackPressed · reader, first selected series in SourceType order, then item. Flush the old selection with isLeavingReader before refresh |
| onReaderNextRequested, onReaderCompletionRequested, nextItemCandidates | AppReaderCoordinator methods → AppReaderCompletion.resolve. Snapshot list order and fallback items before scoped bounded lookups. Completion checks existing state twice |
| dismissReaderCompletion, startReaderCompletionNextItem | AppReaderCoordinator methods and AppReaderCompletion.start · SQL then literal-ID fallback, dismiss then select with StartFromBeginning |
| refreshProgress, observeDirtyProgress, flushPendingProgress, recordRemoteSyncAttempt | AppReaderCoordinator · matching forwards to AppLibraryProgressRefreshCoordinator and AppPendingProgressFlushCoordinator |
| AppRemoteDownloadController.kt · AppRemoteDownloadController, constructor, observeEntries | AppRemoteDownloadController · injected queue, library actions, lookup, policy and shared startup coordinator. Queue observation forwarded |
| onDownloadRemoteItem, onDownloadRemoteItems | Same methods · series members only, ordered distinct batch pool, result before checking newly queued sources |
| onDownloadAgain, onDeleteRemoteLocalFile, deleteRemoteLocalFile | Same methods · delete and refresh before requeue. Immediate removal, Undo restores prior intersections, dismissal deletes against the whole current library |
| checkedForWaitingDownloads, scheduleQueuedDownloads, checkSourceIfUnknown, isUnknown | Same members · mark all newly eligible unknown sources before awaiting the first probe |
| cancelDownload, retryDownload, removeDownload, clearCompletedDownloads, resolveOpenItem | Same methods over RemoteDownloadQueueController |
| DownloadedRemoteComicPageSource.kt · DownloadedRemoteComicPageSource, constructor, init registration, invalidateItemCaches | DownloadedRemoteComicPageSource · injected cacheDirectory, applicationScope, entry cache, dispatcher, optional preview store and reader work. Registered closure calls DownloadedComicRecords.invalidate, archive.clearItem and both codec cache clears |
| entryCacheCoordinator, archiveDiagnosticsByItemId, archiveFormatByItemId | DownloadedComicRecords.loader, diagnostics, formats · existing entry coordinator and locked UTF-16 keys |
| hasStoredDocument, getPages, pagesUnavailableDiagnostic | DownloadedRemoteComicPageSource forwards to DownloadedComicRecords.hasStoredDocument, getPages and diagnostic |
| observePages, observePagesUnavailableDiagnostic | DownloadedRemoteComicPageSource · cold comicFlow, initial then changed resolved pages, initial then inspected diagnostic |
| recordFor, knownRecordFor, entryNameFor, localRecordForCachedEntries, storedDocumentUriFor | DownloadedComicRecords · ArchiveComicRecordProvider witnesses and same helpers. Page index chooses the entry even when the spec still has a numeric fallback ID |
| resolvedArchivePagesFor, archiveEntryNamesFor, inspectArchiveForDiagnostics, resolveArchiveCodecAndEntries, prioritizedCodecs | DownloadedComicRecords · same methods, remembered format first, first codec with images or first inspected codec, existing image filter and natural order |
| readFirstBytes, Uri.fileLengthOrNull, ByteArray.toHexString | DownloadedComicRecords.inspectArchiveForDiagnostics · bounded 12-byte FileHandle read, regular-file attributes and lower-case spaced hex |
| ResolvedComicArchive(codec, allEntries, imageEntries), DownloadedComicArchiveDiagnostic(fileBytes, firstBytesHex, allEntryCount, imageEntryCount, firstEntryNames), List<String>.toComicPageSpecs | DownloadedComicRecords · private Hashable structs storing the chosen codec's format and diagnostic fields, Array.pageSpecs |
| ComicPageSourceCacheController.kt · ComicPageSourceCacheController, clearSourcePageCache, trimReaderMemoryCaches, clearReaderMemoryCaches | RemoteSourceLibraryLists · extended line 35's protocol. Default trim calls clear only on ClearAll. Default clear does nothing |
| CompositeComicPageSource, constructor, pageSourceFor, getPages | ComicPageSourceCacheController · local archive, stored downloaded comic, keyed source, then empty |
| observePages, pagesUnavailableDiagnostic, observePagesUnavailableDiagnostic | CompositeComicPageSource · latest restarts on invalidation. Diagnostics recompute the current source, adding local details only for streaming-capable remote selections |
| loadPageMetadata, loadPageImage, loadPagePreview, loadPagePreviewMetadata, loadCachedPagePreviewMetadata, observePagePreviewVersion, prefetchPagePreviews, both prefetchAround overloads | Same methods on CompositeComicPageSource and the downloaded adapter. Missing-source results are nil metadata, unsupported image, unavailable preview, version zero and no prefetch |
| clearSourcePageCache, clearReaderMemoryCaches, trimReaderMemoryCaches, ReaderMemoryTrimRequest.forSource | CompositeComicPageSource · keyed remote clear, full trim, local then downloaded then remote in enum order. Nested forSource keeps retention by object identity |
| source/core/SourceComicPages.kt · SourceComicPages(pageSource) | ComicPageSourceCacheController · class-bound SourceComicPages protocol refines ComicPageSource with clear and trimMemoryCaches. RemoteComicPageSource<Driver> conforms directly. The non-generic existential holds the actual object, including a future server wrapper's overrides and diagnostic name |

**Scope after R.** Section 29 predates the refactor. The access choice attributed to AppModule.kt:820–882 now lives in CompositeComicPageSource in ComicPageSourceCacheController.kt. Provider assembly belongs to line 45. R replaced concrete page-source parameters with a SourceType-keyed map. The two profile decisions here are the stream-format set in ReadableAccessResolver and COMIC_PAGE_STREAMING for composite diagnostics. Series selection uses isSeriesContainer and keyed selectedSeriesKeys. No concrete server remains in these production files. The two current servers are Kavita and Grimmory. Only Kavita contributes remote comic pages today. A remote-only Grimmory comic therefore has no comic source until prepared, while its EPUB uses the book stream/read-cache path. No Stump code or contribution was added. RemoteItemLocalAvailability.kt stays in FeatureDownloads. AppViewModelTest.kt remains outside this slice.

## 3. Tests

The five Kotlin suites contain 30 cases. **26 ran as ports, three retain their names and assertions disabled, and one needs line 43.** Added 27 runnable cases. Swift Testing display names retain the English Kotlin names. No Kotlin fixtures exist for these Android modules.

| Suite | Kotlin | Ran as ports | Adaptation |
|---|---:|---:|---|
| AppReaderCompletionOrderTest | 4 | 4 | AppUiState values and ordered ID arrays |
| AppReaderNextItemResolverTest | 3 | 3 | PendingStore flows and LibraryTestDocuments in place of Kotlin fakes, identical issue data and finished snapshot |
| ReadableAccessResolverTest | 9 | 8 | File URLs and test downloads. Real server cache deferred below |
| RemoteReaderContentPreparerTest | 3 | 3 | Async calls, file URLs and a counted preparation fake |
| DownloadedRemoteComicPageSourceTest | 11 | 8 | Temporary Readium ZIP archives, generated stored RAR with CRCs, 32×48 white PNG via CoreGraphics/ImageIO, real image and persistent preview checks. Three Android-only cache cases disabled |

**Disabled under the slice 25 archive decision.** Android creates private copies for content URIs. iOS opens app-owned files directly. The tests still include their original existence assertions. Enabling the keep case alone would pass without exercising a copy cache.

- `downloaded comic invalidation clears copied rar archive cache`
- `clear all trim clears copied zip archive cache`
- `non clear trim keeps copied zip archive cache`

**Set aside for line 43.** `ReadableAccessResolverTest.offline cached readable file opens locally where supported` constructs GrimmoryDocumentReadCache, RemoteDocumentReadCache, a server API factory and credentials. Recreate its cached EPUB and no-remote-read assertion over the real server target. The added keyed protocol test exercises the access decision only.

**Added coverage.** Each new test has an `added` prefix.

- Three individual cases cover literal list IDs, matching and mismatched read-cache keys, and invalidating entries plus a real solid-extraction cache path while keeping the download.
- Six composite cases cover local, downloaded, missing and remote-only routes, optional injected routing for a second source, cancellation and restart on download/removal, diagnostic restart and inspection, keyed clear, bitmap retention and protocol defaults.
- Thirteen reader cases cover blocked and unsupported opens, preparation after sync, both HTTP cancellation paths, virtual timeout, immediate downloaded comics, stale selections, exit flush while held, list order and imported fallback, 64-entry eviction, retryable failures and series back navigation.
- Five download cases use the real queue and an in-memory GRDB store. They cover series enqueue, readiness, scheduling, cancellation, retry and removal, batch deduplication and one-time probes, Undo and dismissal with another library preserved, download again and cancelled scope.

## 4. Mappings, deviations and questions

- Reader and download actions run on the main actor. Synchronous selection, access, immediate preparation results, refreshes, state changes and delete snapshots run before return. Jobs use the caller's TaskScope. Discardable handles let tests join jobs. Download again starts a separate scoped enqueue after deletion, as in Kotlin.
- A throwing task group races the downloaded pull against an injected millisecond sleeper. Only expiry produces nil. The loser is cancelled and joined. Parent cancellation and cancelled URL requests propagate without logging or reporting a sync failure, including a cancellation returned inside Result. Downloaded EPUB/PDF wait, comics open first.
- No new constructor launches a collector. The dispatcher registers a synchronous listener. ModelFlow starts observation per iterator on the injected application scope. Termination cancels producers. Each invalidation cancels and joins the previous inner collector before selecting again. The existing dirty-progress observer is forwarded with its line 34 scope and task handle.
- File URLs become absolute URL strings at the LocalDocumentRecord boundary. The existing archive engine returns CGImage and owns decoding, memory caching and previews. Archive trim and clear are async throwing. The dispatcher callback itself is synchronous, so entry, format, diagnostic and page invalidation happen inline and locked RAR extraction cleanup runs on the application scope. That cleanup can finish after invalidate returns. ZIP copy cleanup is the existing iOS no-op.
- OSLog.Logger uses subsystem `com.example.unifiedreader`, category `UnifiedReader`, and the two Kotlin warning texts followed by the error. No iOS-only API was needed.
- **Questions for review.** Kotlin returns PrepareRemoteFile even without download support, resulting in the preparer's unsupported-download error. A successful stale preparation still refreshes progress before the selection guard. Completion lookup only rechecks whether another completion exists. These behaviors are preserved.

## 5. Verification

Ran `scripts/kit-test.sh --disable-automatic-resolution --filter AppCoreTests` from `ios/` after the final changes. Only AppCore and its tests changed. The run lists 456 tests, with 453 individual passes and three explicit skips. No warnings in the changed targets. The pinned ZIPFoundation manifest emitted its existing watchOS v4 deprecation warning. The full suite and simulator were outside the requested run.

```text
✔ Test noPushCheckpointDetectsDuplicateWithSeparateStartupPolicy() passed after 0.482 seconds.
✔ Suite AppProgressSyncStartupRetryCoordinatorTest passed after 0.485 seconds.
✔ Test "progress changes do not rebuild catalog snapshots" passed after 0.497 seconds.
✔ Suite ObserveAppCatalogSnapshotsUseCaseTest passed after 0.499 seconds.
✔ Test run with 456 tests in 70 suites passed after 0.499 seconds.
```

Formatted new Swift files with `xcrun swift-format format`. `git diff --check` finished with no output. No dependency fetch, commit or signing operation.

## 6. Suggested IOS_PORT_PLAN.md update

Mark line 36 implemented, pending reviewer sign-off. Replace the AppModule range with CompositeComicPageSource in ComicPageSourceCacheController.kt and the keyed SourceComicPages contribution. Record the AppCore cache protocol owner, async trim and scoped invalidation cleanup, the three Android-only skips and the real read-cache test for line 43.

| Line | Remaining work |
|---|---|
| 37 | Supply list contexts, list integration and keep-downloaded actions. Reuse the new order and download paths |
| 38 | Wire the state owner, callbacks, pending observation, reader actions, download scheduling on reachability changes and server-independent AppViewModel tests |
| 43 | Run the named real-cache case and server-backed AppViewModel integration tests with the two server targets |
| 45 | Construct shared scope, work coordinator, caches, dispatcher, archive sources, keyed remote instances and action owners. Supply server contributions and start long-lived observers |
| 46 | Connect reader/list hosts, navigation, back, completion, toast lifecycle and background/memory warning handling via readerMemoryTrimRequest and the composite |
