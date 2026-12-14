# Slice 25 — local comic archive engine

## 1. Files created or changed

Implemented the archive engine in the existing `FeatureReaderComics` target. Created these source files under `YabaiKit/Sources/FeatureReaderComics/`:

- `LocalComicPageLoader.swift`
- `ArchiveComicPageSource.swift`
- `LocalComicPageSource.swift`
- `ComicArchiveCodecs.swift`
- `ComicRarBridge.swift`
- `LocalDocumentRecord.swift`
- `DownloadedRemoteComicEntryCache.swift`
- `DownloadedRemoteComicCacheInvalidationDispatcher.swift`

Changed `RemoteComicPageSource.swift` only to make three existing implementation types module-internal instead of private: `RemoteByteWaiter`, `RemoteInFlightByteRequest`, and `RemotePreviewVersionCursor`. Their implementations and the remote source's behavior are unchanged. The local loader reuses the reviewed cancellation and collector machinery directly.

Created these files under `YabaiKit/Tests/FeatureReaderComicsTests/`:

- `ArchiveTestSupport.swift`
- `LocalComicPageLoaderTest.swift`
- `ComicArchiveSupportTest.swift`
- `RarComicArchiveCodecSolidTest.swift`
- `DownloadedRemoteComicEntryCacheCoordinatorTest.swift`
- `AddedArchiveComicPageSourceTests.swift`
- `AddedLocalComicPageLoaderTests.swift`
- `Fixtures/rar4-solid.rar` — copied from the repository's 464-byte junrar fixture, not downloaded.

`YabaiKit/Package.swift` changes only the `FeatureReaderComicsTests` declaration: links the two already-resolved products `ReadiumZIPFoundation` and `Unrar`, and copies `Fixtures`. No dependency versions or production target declarations changed. Created this report. Build logs are under `YabaiKit/.build/slice25-focused.log` and `slice25-full.log`.

No Android, other-target source, design-system, plan, signing, branch, commit or push changes. No simulator build was attempted.

## 2. Kotlin coverage and declaration destinations

Read the supplied Kotlin source files and all four test files, the architecture rules, the app split and requested dated decisions, and the slice 14/26 reports. Filenames in the tables below are in `FeatureReaderComics` unless a different destination is specified. Rows grouping fields include every named constructor property, case and member; local temporary variables remain inside their corresponding method.

### LocalComicPageLoader.kt

| Kotlin declaration | Swift destination / mapping |
|---|---|
| `LocalComicPageLoader` | Same-named internal final Sendable class/file |
| constructor `context` | Removed: records contain file URLs; cache root is injected into the RAR codec and source |
| constructor `comicArchiveCodecs`, `scope`, `previewStore`, `readerWorkCoordinator` | Same stored properties/defaults; scope is `TaskScope` |
| constructor `ioDispatcher` | `@concurrent` load entry points; shared reads run on injected scope |
| `memory` | Existing `ComicPageMemoryCaches`, unchanged |
| `cacheGenerationByItemId`, `baseCacheGeneration` | Fields of `Requests`, Int32 generations and UTF-16 keys |
| `inFlightByteRequests`, `inFlightPreviewByteRequests`, `byteRequestLock` | `Requests.pages`, `Requests.previews`, `requests: Mutex<Requests>` |
| `prefetchJobs` | Existing `ComicPagePrefetchJobs` |
| `previewPrefetchJobs`, `prefetchLock` | `previewPrefetchJobs: Mutex<…>` with UUID task identities |
| `previewVersionByCacheKeyFlow` | `CurrentValueFlow<ModelStringMap<Int64>>` |
| `loadPageMetadata` | Same-named method, including both coordinator waits and semaphore/cache recheck |
| `loadPageImage` | Same-named method, cache hit, per-item preemption, visible coordinator lifetime and interrupted strings |
| `loadPagePreview` | Same-named method, cancelled preview returns unavailable without fallback; ordinary nil/invalid preview falls back to original bytes |
| `decodePreviewResult` | Same-named helper and generation-guarded metadata insertion |
| `cachedPageMetadata` | Same-named method |
| `observePagePreviewVersion` | Same-named method, reuses `RemotePreviewVersionCursor` in the collecting task |
| `pagePreviewCacheKeys` | Same-named method, `ModelStringSet` for distinct literal keys in input order |
| `prefetchPagePreviews` | Same-named method: window hash, item/options prefix, priority, worker group and preview semaphore |
| both `prefetchAround` overloads | Same-named overloads; existing window/candidate-index and prefetch-job helpers |
| `loadPageImageWithPriority` | Same-named helper and existing priority semaphore |
| `cancelBestEffortWorkForVisibleLoad` | Same-named helper, per-item Prefetch requests then per-item jobs |
| `cancelPrefetchesFor` | Same-named helper; page and preview jobs for the item |
| `cancelAllPrefetches` | Same-named helper |
| `clear` | Same-named method; increments item generation, cancels requests, evicts item keys, cancels item jobs |
| `clearAll` | Same-named method; advances all generations, cancels all requests, evicts memory, cancels jobs |
| `trimMemoryCaches` | Same-named method; ClearAll delegates, Drop advances generations then cancels best effort and trims memory |
| `cancelBestEffortWorkForMemoryTrim` | Same-named helper |
| `ReaderPageCacheRetention.shouldRetainLocalPageCacheKey` | Predicate inside `trimMemoryCaches`, literal item prefix and page suffix |
| `decodePageImage` | Same-named helper, existing decoder, exact failure text and warning |
| `loadEntryBytes` | Same-named helper; visible inline branch and shared Prefetch requests |
| nested `readAndCacheEntryBytes` | Private method, cancellation check and double-checked generation under the request lock |
| `loadPreviewBytes` | Same-named helper, JPEG/metadata validation, shared request, bounded encoding, persistent write and version bump |
| `warmPreviewBytes` | Same-named helper, delegates to scope-owned preview request as Kotlin does |
| `pageCacheKey`, `pagePreviewCacheKey` | Private methods with verbatim key formats |
| `generationFor` | Lock-taking method plus non-locking `Requests.generationFor`, avoiding recursive Mutex acquisition |
| `advanceAllCacheGenerationsLocked` | `Requests.advanceAllCacheGenerationsLocked` |
| companion `LOG_TAG` | `Logger(subsystem: "com.example.unifiedreader", category: "LocalComicPageLoader")`, as requested |
| `List<String>.previewWindowKey` | Internal `previewWindowKey`, existing `kotlinStringHashCode`, UInt32 hex |
| `LocalDocumentRecord.cacheIdentity` | Internal method in `LocalDocumentRecord.swift`, file size/mtime or unknown/counts |
| `ByteArray.hasJpegSignature` | Internal `hasJpegSignature(Data)` |
| `LocalPageByteRequestKey`, `cacheKey`, `generation` | Same struct, UTF-16 array and Int32 |
| `LocalInFlightByteRequest`, `priority`, `deferred` | Reuses existing `RemoteInFlightByteRequest` with its priority, task and individual waiter cells; not copied |
| `LocalPreviewPrefetchJob`, `priorityPageIndex`, `job` | Same struct, with UUID identity |
| flow `increment` | `CurrentValueFlow.update` in `loadPreviewBytes`, wrapping Int64 addition |
| `IntRange.sortedByPriority` | `localSortedByPriority`, distance then index; wrapping Kotlin Int arithmetic |
| `ComicPageLoadResult.traceLabel` | Expression in visible-load `defer`, success/failure/cancelled |

Additional private `sharedRequest` and `cancelRequests` centralize the repeated registration/removal operations without changing the branch conditions. Internal waiter/job diagnostics are used only by deterministic tests.

### ArchiveComicPageSource.kt and LocalComicPageSource.kt

| Kotlin declaration | Swift destination / mapping |
|---|---|
| `ArchiveComicPageSource` | `ArchiveComicPageSource<Provider: ArchiveComicRecordProvider>`, final checked-Sendable class |
| constructor `context` | Injected `cacheDirectory: URL` |
| constructor `comicArchiveCodecs`, `scope`, `previewStore`, `readerWorkCoordinator`, `archiveLabel` | Same init parameters; codecs/scope/store/coordinator passed directly to loader |
| `comicPageLoader` | Same internal property |
| abstract `recordFor`, `knownRecordFor`, `entryNameFor` | Public requirements on `ArchiveComicRecordProvider`; `getPages` is its fourth requirement |
| `entryFor(item,page)`, `knownEntryFor(item,page)` | Call provider's async/known lookup, then the private `entryFor(record,page)` helper |
| `LocalDocumentRecord.entryFor` | Private `entryFor` helper creates `ArchiveEntry` |
| `loadPageMetadata`, `loadPageImage`, `loadPagePreview` | Same public methods and exact archive/page failure strings |
| `loadPagePreviewMetadata` | Forwards to page metadata, preserving proportions |
| `loadCachedPagePreviewMetadata` | Known record only, no archive scan |
| `observePagePreviewVersion` | Known record and mapped entry names; no record yields 0 then ends |
| `prefetchPagePreviews` | Known record, distinct page indexes, compact entry mapping, priority index as in Kotlin |
| both `prefetchAround` overloads | Known-record forwarding |
| `clearItem` | Public method, calls loader's per-item clear |
| `clearMemoryCaches` | Public async throwing method: loader, ZIP no-op, awaited RAR clear, in that order |
| `trimMemoryCaches` | Public async throwing method: loader, ZIP only for ClearAll, RAR for every trim |
| `ArchiveEntry`, `record`, `name` | Internal Sendable/Hashable struct with literal string equality |
| `defaultComicArchiveCodecs` | Public function in `ComicArchiveCodecs.swift`, ZIP then RAR |
| `LocalComicPageSource` | Public struct conforming to the provider protocol in its same-named file |
| constructor `findRecord` | Stored `@Sendable (String) -> LocalDocumentRecord?` |
| `getPages` | Same ids, indexes and `libraryDisplayLabel() + " page N"` descriptions |
| `recordFor`, `knownRecordFor`, `entryNameFor` | Same lookup and page-id mapping |
| inherited source construction | Public `makePageSource` factory constructs the generic source with archiveLabel `"imported"` |

The `ComicPageSource` defaults for observing pages and unavailable diagnostics are unchanged.

Line 36 implements a downloaded-record provider in `AppCore`, using its download repository and `DownloadedRemoteComicEntryCacheCoordinator`. It supplies the four protocol members and constructs `ArchiveComicPageSource(cacheDirectory:comicArchiveCodecs:scope:previewStore:readerWorkCoordinator:archiveLabel:provider:)` with `archiveLabel: "downloaded"`. Its entry-name mapping can use the downloaded page index while imported pages keep their entry names as ids. The composition calls public `clearItem` after invalidation and awaits `clearMemoryCaches` / `trimMemoryCaches`. No `DataLocal`, download feature or server dependency was added to this target.

### ComicArchiveCodecs.kt

| Kotlin declaration | Swift destination / mapping |
|---|---|
| `ComicArchiveCodec`, `format`, `matchesFileName`, `listEntries`, `readEntryBytes` | Public Sendable protocol; archive URL replaces Context/Uri |
| defaults `listImageEntries`, `decodePageImage` | Public extension methods; existing filter/comparator/decoder. Codec default decoding is unsampled, unlike the bounded loader decoder |
| `ZipComicArchiveCodec`, `format`, `matchesFileName`, `listEntries`, `readEntryBytes` | Public struct and methods, `ReadiumZIPFoundation.Archive` |
| ZIP `clearLocalArchiveCache` | Public no-op retained for readable call-site order |
| `RarComicArchiveCodec`, constructor context/ioDispatcher | Public struct with injected cacheDirectory; `@concurrent` instead of dispatcher |
| RAR `format`, `matchesFileName`, `listEntries`, `readEntryBytes` | Same public members; Unrar for listing/direct extraction, C bridge for solid path |
| `readArchiveHeaders` | `Unrar.Archive.entries()` in list/read, and internal `rarHeaders` for per-file solid bits |
| `ensureLocalArchiveFile`, `Uri.directFileOrNull` | `archiveFileSignature` validates a regular file URL; no copying |
| `archiveEntryName` | `Unrar.Entry.fileName`; bridge uses the same FileName UTF-8 conversion |
| `solidExtractionDirectory` | Same helper and hash of path:size:mtime-ms |
| companion RAR `clearLocalArchiveCache` | Public static async method, shared root AsyncMutex, removes only solid cache root |
| `solidArchiveEntryBytes` | Internal async function with per-root lock, complete marker, ordered extraction and keep-two trimming |
| `archiveCacheLocks`, `archiveCacheLockFor` | One process-wide Mutex-protected registry of AsyncMutex keyed by resolved root path |
| `Context.clearArchiveCache` | Solid clear method; ZIP/cache-copy roots deliberately absent |
| `RAR_SOLID_EXTRACTION_CACHE_DIRECTORY`, `SOLID_EXTRACTION_COMPLETE_MARKER`, `KEPT_SOLID_EXTRACTIONS` | Same constants: `"comic-archives-solid"`, `".complete"`, 2 |
| `ensureReadableArchiveFile` copy branch | Excluded by mapping 2; only regular-file validation remains |
| `shouldRefreshArchiveCache` (both overloads), `refreshArchiveCacheFile` | Excluded content-URI signature/TTL cache |
| `Uri.archiveCacheKey`, `File.hasReadableContent`, `File.writeTextAtomically` | Excluded copy-cache-only helpers |
| `UNKNOWN_SIGNATURE_CACHE_TTL_MS`, `ZIP_ARCHIVE_CACHE_DIRECTORY`, `RAR_ARCHIVE_CACHE_DIRECTORY` | Excluded copy-cache constants |
| `ComicArchiveCodecsTestAccess`, `zipArchiveCacheDirectory`, `shouldRefreshArchiveCache` | Excluded copy-cache test bridge |

`ComicRarBridge.swift` contains the added native helpers `ComicRarHeader`, `ComicRarError`, `withRar`, `readHeader`, `rarHeaders`, `RarOutput`, and `extractSolidRar`. None is public.

### Record, comparator, signature and downloaded-entry cache

| Kotlin declaration | Swift destination / mapping |
|---|---|
| `LocalDocumentRecord` | Public Sendable/Equatable/Hashable struct in `LocalDocumentRecord.swift` |
| `id`, `uri`, `displayName`, `title`, `format`, `pageCount`, `pageEntryNames` | Same public fields and required initializer arguments |
| `coverFileName`, `coverUri`, `author`, `series`, `issueTitle`, `volume`, `issueNumber`, `epubCoverEntryName`, `summary` | Same optional public fields, default nil |
| `addedAtEpochMillis` | Public Int64, default current epoch milliseconds |
| `NaturalPageOrderComparator.compare` | Public `NaturalPageOrderComparator(String,String) -> Bool`, usable with `sorted(by:)` |
| `NaturalSortToken.Text`, `.Number`, both `compareTo` methods | Private enum, comparison in the comparator; numeric before text |
| `String.naturalSortTokens` | UTF-16 token scan after existing `rootLower`; only ASCII 0–9 are digits; Int64-overflow runs stay text |
| `comicPageImageExtensions` | Same nine extensions in a private `ModelStringSet` |
| `String.isImageEntryName` | Public extension method: slash normalization, empty segments dropped, last-segment dot-file and case-insensitive __MACOSX exclusion |
| `UNKNOWN_ARCHIVE_SIGNATURE` | Internal constant `"unknown"` in `LocalDocumentRecord.swift` |
| `ContentResolver.queryArchiveSignature`, `Cursor.getLongOrNull` | Not ported, mapping 2 |
| `LocalDocumentDataSource`, `LocalDocumentHydrator` | Deferred to DataLocal / line 27 |
| `LOCAL_LIBRARY_ID`, `IMPORTED_EPUB_MIMETYPE`, `IMPORTED_PDF_MIMETYPE`, `PDF_SIGNATURE` | Deferred to line 27 |
| `LocalDocumentRecord.toEntity`, `recordToReadableItem`, `LocalDocumentRecord.comicWriters`, `entityToRecord`, `LocalDocumentRecord.isSupportedLocalFormat` | Deferred to line 27 |
| `String.comicArchiveTitle`, `LocalImportFormatSpec` and its `idPrefix/libraryId/sourceType` | Deferred to line 27 |
| `comicLocalImportFormatSpec`, `epubLocalImportFormatSpec`, `pdfLocalImportFormatSpec` | Deferred to line 27 |
| `FormatType.localImportFormatSpec`, `FormatType.localImportTitleFallback`, `isEpubDocument`, `isPdfDocument`, `String.removeSuffixIgnoreCase`, `String.toFormatTypeOrNull` | Deferred to line 27 |
| `DownloadedRemoteComicArchiveEntryCache`, `pageEntryNamesByItemId`, `get`, `put`, `invalidate` | Same public class/methods, literal-keyed map behind Mutex in `DownloadedRemoteComicEntryCache.swift` |
| `DownloadedRemoteComicEntryCacheCoordinator`, constructor `archiveEntryCache` | Same public class and injected cache in that file |
| `entryLoadMutex`, `generationByItemId` | Existing AsyncMutex, and Mutex-protected literal-keyed Int32 generation map |
| `entryNamesFor`, `invalidate`, `generationFor` | Same methods and empty-cache refresh behavior |
| `loadCurrentEntryNames` | Same retry loop inside the AsyncMutex closure |
| `DownloadedRemoteComicCacheInvalidationDispatcher` | Same public class in its same-named file |
| `listeners` | Ordered callback array behind Mutex |
| `invalidatedItemIds` | Per-item hot AsyncStream observer registrations; see adaptation below |
| `register`, `observeInvalidations`, `invalidate` | Public methods; emit before synchronously invoking a snapshot of listeners, outside the lock |

### Cancellation and generation paths

- Shared page and preview byte requests retain priority and request-generation keys. Registration happens under the request Mutex. The scope task starts through a one-shot gate after its task handle is installed. Completion removes the map entry only if it still references that request. This prevents a finishing old request from deleting its replacement.
- The existing shared-request type broadcasts cancellation immediately to all its awaiters, even if a codec is still unwinding or ignores cancellation. Individual awaiter cancellation ends only its own wait. The codec task checks cancellation before inserting bytes, preventing cancelled reads from refilling caches.
- Visible bytes run inline in the caller's task and retain the Kotlin branch that cancels an existing Prefetch request or awaits an existing Visible one. Kotlin never registers a Visible page-byte request, so that latter branch is retained but unreachable through this loader's public call sequence.
- A visible image miss first cancels this item's Prefetch page/preview byte requests and both kinds of prefetch jobs. Other items remain untouched. A visible bitmap hit returns before preemption, as Kotlin does.
- Metadata turns shared-request cancellation into nil only if its own caller is still active. Preview returns unavailable immediately when its preview-byte request is cancelled; it does not start the archive-byte fallback in that branch. Image calls return the exact `"Page load was interrupted."` / `"Page prefetch was interrupted."` messages for a cancelled shared request and a live caller. Every cancellation catch checks the caller via `Task.checkCancellation()` before fallback.
- Preview warming deliberately differs from the remote source: local Kotlin `warmPreviewBytes` simply joins a request on the injected scope. Cancelling or replacing a warming job does not own/cancel that shared read. Explicit clear, trim and visible preemption cancel it through the request maps. A regression test replaces the warm window and verifies both scope-owned requests finish once.
- Preview jobs are keyed by item, options and the unsigned Java hash of entry names joined by `|`. Same key/priority returns without replacement; another window for that item/options cancels the previous job. Priority changes replace the job. Workers take indexes from a shared counter, sorted by distance then index, and wait on the existing preview-prefetch semaphore. The group checks cancellation after draining. Completion removes only its UUID.
- `clear(itemId:)` increments the current item generation. `clearAll` and both trim paths advance the base above the maximum of all current item generations, then erase per-item generation overrides. Drop trim cancels only Prefetch byte requests but all warming jobs; visible inline reads finish without repopulating caches. Clear cancels all mapped requests. Memory eviction and retention use the Kotlin order and literal prefix/suffix tests.
- Byte writes check generation before and inside the request lock. Decoded image/metadata writes retain Kotlin's outer generation checks. Persistent-preview reads intentionally retain Kotlin's unguarded memory insertion, and preview persistence/version bumps retain its outer generation guard after the inner byte insertion.
- Task cancellation, stream yields and waiter resumption occur outside this slice's Mutex locks. The source's RAR clearing awaits the same process-wide AsyncMutex as extraction. Version observation pulls from CurrentValueFlow in the collector's task, independent of the download scope.

## 3. Tests

There are 24 supplied Kotlin tests across the four files: 15 faithful ports, 1 explicitly adapted test, 8 named disabled tests, and none silently missing. Added 22 test declarations. The parameterized natural-order test contains eight ordinary-name pairs. The focused run reports 283 tests in 40 suites: the prior 237 plus this slice's 46 declarations. Ten are disabled in the whole target: this slice's eight and the two pre-existing native UI lifecycle/rendering exclusions.

| Kotlin test file | Kotlin count | Faithful | Adapted | Disabled |
|---|---:|---:|---:|---:|
| LocalComicPageLoaderTest | 8 | 8 | 0 | 0 |
| ComicArchiveSupportTest | 12 | 4 | 0 | 8 |
| RarComicArchiveCodecSolidTest | 2 | 1 | 1 | 0 |
| DownloadedRemoteComicEntryCacheCoordinatorTest | 2 | 2 | 0 | 0 |
| Total | 24 | 15 | 1 | 8 |

All original display names are retained. The loader's fake codec returns the exact Kotlin PNG bytes and records reads behind a CurrentValueFlow. Gates use continuations or a cancellation-aware semaphore. Explicit waiter/job state is awaited with Task.yield where necessary; no sleeps or timing thresholds are used.

The adapted RAR test retains the name `the fixture's later files cannot be read from a fresh archive`, with an explanatory source comment: UnRAR can read those entries directly, unlike junrar. It verifies all later per-file headers are solid, every codec read matches the native archive extraction, and the extraction cache's complete marker exists. `every file of a solid archive reads, not only the first` reads last-first through the codec and compares every file against native extraction results, preserving the original test's assertions and order.

The eight disabled tests are:

| Original display name | Reason |
|---|---|
| zip codec caches content uri archive before reading deep entries | Content-URI copy cache excluded by mapping 2 |
| zip codec keeps colliding uri hash archives isolated | Same |
| zip codec keeps previous cached archive when refresh fails | Same |
| cache refresh is skipped for unknown signature while ttl is still fresh | Signature/TTL cache excluded by mapping 2 |
| cache refresh happens for unknown signature after ttl expires | Same |
| cache refresh happens when signature changes | Same |
| comic archive title strips cbz and cbr suffixes case insensitively | `comicArchiveTitle`, line 27 |
| build item progress summary clamps page index and returns null for empty page count | AppProgressSummaries, AppCore |

Added coverage:

| Test suite | Added declarations | Coverage |
|---|---:|---|
| AddedComicArchiveCodecTests | 5 | Natural order table (case, text/numbers, prefixes, overflow, non-ASCII digit); ZIP central order, directories, missing names, UTF-8, corrupt/missing/non-file input, CRC mismatch, default decode; file/unknown cache identity, JPEG signature and window hash |
| AddedRarComicArchiveCodecTests | 3 | Fixture listing, non-solid direct first read, solid extraction/marker/cache hit, clear, keep-two eviction, changed archive mtime, corrupt/missing/non-file fallback |
| AddedDownloadedComicInvalidationTests | 3 | Synchronous listener order with reentrant registration, per-item streams/no replay/16-buffer/drop, populated entry-cache hit |
| AddedArchiveComicPageSourceTests | 3 | Imported page ids/indexes/descriptions and observation; both labels' archive/page failures; no-record preview version; page/preview metadata parity and known-only cached lookup; clearItem/clear-all/both trim modes clear memory and RAR cache |
| AddedLocalComicPageLoaderTests | 8 | Independent cancelled waiter sharing, scope cancellation during uncooperative read, item-only clear, preview clear without fallback, persistent JPEG/key/version, same-priority warm no-op, replacement warm ownership, exact failure strings |

The RAR eviction test initially failed. FileManager's directory enumeration resolves `/var/...` to `/private/var/...`, so comparing whole URLs included the current extraction among the older ones. Comparing the immediate child names excludes it correctly; root-lock identity resolves symlinks. The test then passed, with deliberately assigned modification dates and no sleeps.

No executable Kotlin fixture-writer procedure was provided for this slice. Android code/build was left untouched. These tests exercise the supplied Kotlin expectations and the repository RAR fixture; they are not an independently executed Kotlin JSON oracle for every public function. No new JSON files claim otherwise.

## 4. Adaptations, deviations and questions

### ZIP API finding

The installed Readium fork exposes an async throwing `ReadiumZIPFoundation.Archive(url:accessMode:defaultReadChunkSize:pathEncoding:)`; `pathEncoding: .utf8` overrides the archive's encoding flag. Its `entries()` returns central-directory order. Entry names are explicitly decoded with `entry.path(using: .utf8)` for listing and exact UTF-16 matching, since `Entry.path` itself otherwise uses the flag/codepage 437. `Archive.get` uses Swift canonical String equality, so the codec deliberately searches entries using existing `textEquals`.

The consumer extraction API computes and returns a CRC with `skipCRC32: false`, but does not compare it with the central-directory checksum. The codec compares the returned CRC with `entry.checksum`. A test damages that stored CRC and checks nil. No package fetch or version change was needed.

### UnRAR C bridge and cache

Only `ComicRarBridge.swift` imports Cunrar. It calls `RAROpenArchiveEx` in `RAR_OM_EXTRACT` mode, `RARReadHeaderEx`, `RARProcessFile(..., RAR_SKIP, ...)` for header enumeration, and `RARCloseArchive` in a defer. It reads `RHDF_SOLID` and `RHDF_DIRECTORY` on every header. Solid extraction reopens once, walks in archive order, creates each non-directory output at `sha256Hex(entryName)`, and calls `RARProcessFile(..., RAR_TEST, nil, nil)` with a `RARSetCallback` callback handling `UCM_PROCESSDATA`.

The callback writes chunks to the current FileHandle and records any write or cancellation error; returning -1 stops UnRAR and the Swift caller rethrows the recorded error. `RarOutput` is synchronous thread-confined state, never declared unchecked Sendable. Its retained Unmanaged context lives for the entire C walk. A defer clears the callback and releases the context; the enclosing defer closes the archive handle. Each output handle closes before moving to the next entry or propagating an error. Every C handle/context creation has a matching cleanup path.

The solid cache retains the exact root, key, marker and two-extraction budget. The marker is written only after the whole extraction succeeds. Failed incomplete directories are removed before retry. Reads touch the extraction directory mtime. Cache reads and clearing share a process-wide per-root AsyncMutex. Eviction uses directory modification time; immediate child-name comparison handles Foundation's resolved-directory URLs.

Accepted platform differences from the brief: file URLs only, no content-URI copy cache; UnRAR supports RAR 5 as well as RAR 4; native ImageIO decoding uses the previously decided image/budget mappings. RAR 5 was not separately fixture-tested here. No new iOS-only API was used; Foundation, os Logger and existing decoder APIs compile on Mac and iOS. The simulator remains the reviewing session's check.

### Other API mappings

`clearMemoryCaches`, `trimMemoryCaches` and RAR `clearLocalArchiveCache` are async throwing so callers can await the per-root AsyncMutex and disk work, instead of blocking an actor or launching unowned work. The memory/cache-clear call order remains the Kotlin order. Line 36 must await these functions from its caller-owned task scope.

`observeInvalidations(itemId:)` returns an AsyncStream<Void>, registering immediately when called. It is hot, has no replay, buffers the oldest 16 pending events per observer, and drops extra emissions. This is the explicitly requested per-observer mapping of the shared-flow behavior. `invalidate` first yields matching events, then invokes a snapshot of listeners synchronously in registration order. Reentrant registration cannot deadlock and takes effect on the next invalidation.

Kotlin behaviors preserved as questions for later product changes, not changed here:

1. Visible page requests are not registered in the in-flight map; concurrent visible reads may duplicate archive work.
2. Replacing a preview warm leaves its already-started shared byte request alive on the injected scope. Clear, trim and visible preemption explicitly cancel it.
3. Clear does not reset preview versions or delete the persistent preview store. Drop trim retains all page metadata. Preview-derived metadata can be the encoded preview's smaller dimensions, as Kotlin currently writes it.
4. The downloaded-entry coordinator keeps Kotlin's generation check followed by cache put; invalidation is not made atomic with that pair. The supplied test covers invalidation during an awaited read, not an atomicity guarantee Kotlin does not provide.
5. The image-entry predicate excludes a dot-file at the final segment, not every dot-prefixed parent directory; that is the Kotlin implementation.

### Every public addition

- `LocalDocumentRecord`; initializer; all 17 fields listed in the declaration table; explicit `==` and `hash(into:)` for Kotlin literal string semantics.
- `NaturalPageOrderComparator(_:_:)` and `String.isImageEntryName()`.
- `ComicArchiveCodec`; requirements `format`, `matchesFileName(fileName:)`, `listEntries(archiveURL:)`, `readEntryBytes(archiveURL:entryName:)`; extension methods `listImageEntries(archiveURL:)`, `decodePageImage(archiveURL:entryName:)`.
- `ZipComicArchiveCodec`; init; format; matchesFileName; listEntries; readEntryBytes; static clearLocalArchiveCache.
- `RarComicArchiveCodec`; init(cacheDirectory:); format; matchesFileName; listEntries; readEntryBytes; static async clearLocalArchiveCache.
- `defaultComicArchiveCodecs(cacheDirectory:)`.
- `ArchiveComicRecordProvider`; getPages, recordFor, knownRecordFor, entryNameFor requirements.
- `ArchiveComicPageSource`; initializer; getPages; loadPageMetadata; loadPageImage; loadPagePreview; loadPagePreviewMetadata; loadCachedPagePreviewMetadata; observePagePreviewVersion; prefetchPagePreviews; both prefetchAround overloads; clearItem; async clearMemoryCaches; async trimMemoryCaches.
- `LocalComicPageSource`; init(findRecord:); its four provider methods; makePageSource factory.
- `DownloadedRemoteComicArchiveEntryCache`; init; get; put; invalidate.
- `DownloadedRemoteComicEntryCacheCoordinator`; init(archiveEntryCache:); entryNamesFor; invalidate.
- `DownloadedRemoteComicCacheInvalidationDispatcher`; init; register; observeInvalidations; invalidate.

The loader, cache keys, signature constant/helper, solid-extraction function/constants, C bridge, ArchiveEntry and testing diagnostics stay internal/private. The three reused remote helper types become internal, not public.

## 5. Commands and final output

Required focused command, final run exit 0:

```text
scripts/kit-test.sh --disable-automatic-resolution --filter FeatureReaderComicsTests
✔ Test "every file of a solid archive reads, not only the first" passed after 0.256 seconds.
✔ Test "the fixture's later files cannot be read from a fresh archive" passed after 0.257 seconds.
✔ Suite RarComicArchiveCodecSolidTest passed after 0.257 seconds.
✔ Test run with 283 tests in 40 suites passed after 0.257 seconds.
```

Required full offline command, exit 1 solely for the documented CoreCommon sandbox exception:

```text
scripts/kit-test.sh --disable-automatic-resolution
✔ Suite SourceContractsAddedTest passed after 0.006 seconds.
✔ Test run with 44 tests in 3 suites passed after 0.006 seconds.
Note: Some test targets reported failures:
  - CoreCommonTests (Swift Testing)
```

The full run includes:

```text
✔ Test run with 283 tests in 40 suites passed after 0.277 seconds.
```

The sole failing assertion is `LibraryPreferencesAdditionsTest.swift:66`, `Added: startup batch applies changes in order and preserves unrelated values`, where startup.commit is false because UserDefaults.synchronize cannot persist in this sandbox. All other targets pass. This is the AGENTS.md sandbox exception, not an archive-engine failure.

Both final logs have no warnings in FeatureReaderComics or its tests. The warning in both is ZIPFoundation's manifest using deprecated `.watchOS(.v4)`. The initial broader dependency compilation also reported existing unnecessary await/try warnings in DataGrimmoryTests. No UnRAR C++ warning was emitted by these runs (its existing build artifacts were available). SwiftPM automatic resolution was disabled on every test invocation; nothing was fetched. Initial test compile errors (macro key-path inference, initializer argument order) and the eviction failure were fixed before the final commands.

`git diff --check` passes with no output. Boundary inspection shows only the eight new source files, three helper visibility edits in the existing remote file, the test-target manifest change, seven test Swift files, the fixture and this report. Existing tests and reviews were not modified.

## 6. Proposed IOS_PORT_PLAN.md update

Line 25: local comic archive engine implemented in FeatureReaderComics, ready for independent review. Offline focused run: 283 tests in 40 suites pass, with eight new named exclusions and the one documented RAR adaptation. Full kit passes except the known CoreCommon sandbox commit failure. No FeatureReaderComics warnings.

Line 27 can use LocalDocumentRecord, NaturalPageOrderComparator, isImageEntryName and the codecs; database mapping, import specs and title helpers remain its work. Line 36 supplies the downloaded provider and composes the generic ArchiveComicPageSource, using the entry cache/coordinator/dispatcher; it awaits archive cache clear/trim. Keep the existing decoder/cache/scope policies. Line 60 must include the already-decided UnRAR licence notice. No plan or design-system edit was made.

## Fix round 1

Fixed the four findings in `reader-comics-archive.md`. All reproductions were added before editing production code and run against the submitted implementation. No Java, Android changes, dependency changes or binary fixtures were used. Tests build the ZIP archives at runtime and copy the existing 464-byte RAR fixture before changing payload byte 455.

### 1. P2 — RAR header probe and cache hits

Failing tests in `FixRound1ArchiveTests.swift`, from `/tmp/slice25-fix1-red.log`:

```text
✘ Test "fix round 1: the first RAR file reads with a damaged last payload" recorded an issue at FixRound1ArchiveTests.swift:15:5: Expectation failed: try await codec.readEntryBytes(archiveURL: archive, entryName: "file1.txt") == Data("file1\n".utf8)
✘ Test "fix round 1: a solid RAR cache hit survives payload damage with the same signature" recorded an issue at FixRound1ArchiveTests.swift:26:5: Expectation failed: try await codec.readEntryBytes(archiveURL: archive, entryName: "file9.txt") == Data("file9\n".utf8)
✘ Test "fix round 1: a solid RAR cache hit does no native work on an unreadable archive" recorded an issue at FixRound1ArchiveTests.swift:39:5: Expectation failed: try await codec.readEntryBytes(archiveURL: archive, entryName: "file9.txt") == Data("file9\n".utf8)
```

`rarHeaders` now opens in `RAR_OM_LIST`, where `RAR_SKIP` seeks without decompressing solid payloads. Listing reuses this scan. An uncached read makes one list-mode scan, stopping at the first matching non-directory header. The name conversion remains exactly `Unrar.Entry.fileName`'s `String(cString:)` conversion. Non-solid reads use one C extraction pass that stops at the requested entry; solid reads use `solidArchiveEntryBytes` and the existing full-extraction/marker policy.

The completed-cache check now precedes all native work under the cache-root lock. The unreadable-source regression verifies both that file permissions prevent reading the archive and that its cache identity is unchanged, then successfully reads the cached bytes. The damaged-source regression restores mtime after flipping the payload byte and likewise verifies the unchanged identity. These tests passed after the fix.

### 2. P2 — Process-wide UnRAR error state

Initial stress failure in `/tmp/slice25-fix1-red.log`:

```text
✘ Test "fix round 1: damaged RAR reads cannot contaminate healthy listings" recorded an issue at FixRound1ArchiveTests.swift:65:5: Expectation failed: failures == 0
↳   failures → 14
```

That run used 100 damaged reads alongside 100 healthy listings on one codec/cache root. Before implementing native exclusion, the shorter 16-iteration version also failed in `/tmp/slice25-fix1-stress-red.log`:

```text
✘ Test "fix round 1: damaged RAR reads cannot contaminate healthy listings" recorded an issue at FixRound1ArchiveTests.swift:65:5: Expectation failed: failures == 0
↳   failures → 2
✘ Test run with 1 test in 1 suite failed after 0.425 seconds with 1 issue.
```

One process-wide `AsyncMutex` now guards every native session. `withRar` opens, scans/extracts and closes its handle within `withNativeRarSession`. Production no longer needs `Unrar.Archive.entries()` before the header probe. The two existing Unrar.swift test oracles also use the same lock, preserving their bytes/assertions while preventing their native work from contaminating concurrent codec tests.

The lock order is cache root, then native. `readEntryBytes` owns the root lock through the cache check, header decision and extraction; the private `solidArchiveEntryBytes` helper runs within that already-held root lock. Clearing uses only the root lock. Listing takes only the native lock. Native locks are released between the header probe and extraction, and never held while waiting for a cache root. There is no blocking mutex held across native work.

The 16-iteration regression passed after the fix (0.627 seconds alone), but took 1.269 seconds under the whole target's parallel load. The retained test uses eight iterations per task to keep that stress short; it still checks every healthy listing against all nine original filenames.

### 3. P2 — Duplicate ZIP names

Failure before the fix, `/tmp/slice25-fix1-red.log`:

```text
✘ Test "fix round 1: duplicate ZIP names read the last central entry without reordering listing" recorded an issue at FixRound1ArchiveTests.swift:74:5: Expectation failed: try await codec.readEntryBytes(archiveURL: archive, entryName: "page1.png") == Data("new page".utf8)
```

Exact UTF-16 name lookup now uses the last matching central-directory entry, matching `ZipFile.getEntry`. Listing order is unchanged. The regression creates the two entries with ReadiumZIPFoundation and checks both duplicate listing entries and the second payload. It passed after the fix.

### 4. P3 — Invalid UTF-8 ZIP names

Failures before the fix, `/tmp/slice25-fix1-red.log`:

```text
✘ Test "fix round 1: invalid UTF-8 ZIP names reject the entire archive" recorded an issue at FixRound1ArchiveTests.swift:83:5: Expectation failed: try await codec.listEntries(archiveURL: archive) == []
✘ Test "fix round 1: invalid UTF-8 ZIP names reject the entire archive" recorded an issue at FixRound1ArchiveTests.swift:84:5: Expectation failed: try await codec.readEntryBytes(archiveURL: archive, entryName: "page1.png") == nil
```

Both ZIP operations now validate every entry's raw central-directory name bytes before filtering or selecting entries. The dependency hides `fileNameData`, so the codec recovers those bytes through the public `path(using: .isoLatin1)` API and a lossless ISO Latin-1 encode, then requires successful UTF-8 decoding. It does not interpret an empty UTF-8-decoded name as a failure. No dependency source or ZIP parsing implementation was added.

The regression writes a stored ZIP with valid `page1.png` and raw CP437 `caf\x82.png` names, with both local and central UTF-8 flags cleared. Both operations now reject it, including a request for the valid entry. A seventh test verifies that a genuinely empty name remains valid and readable. Both passed after the fix.

### Files and scope

Changed in this fix round only:

- `YabaiKit/Sources/FeatureReaderComics/ComicArchiveCodecs.swift`: cache-first RAR routing and lock order; ZIP last-name lookup and UTF-8 validation.
- `YabaiKit/Sources/FeatureReaderComics/ComicRarBridge.swift`: list-mode probe, process-wide async native lock and direct single-entry extraction, reusing the callback output handling.
- `YabaiKit/Tests/FeatureReaderComicsTests/RarComicArchiveCodecSolidTest.swift`: await async header inspection and protect the existing Unrar.swift oracles with the shared native lock.
- `YabaiKit/Tests/FeatureReaderComicsTests/FixRound1ArchiveTests.swift`: seven new tests and runtime archive builders.
- `reviews/reader-comics-archive-swift.md`: this appended section.

Kotlin coverage for this round is `ComicArchiveCodecs.kt` (ZIP lookup/failure fallbacks, RAR header/direct/solid paths and extraction cache); the two relevant original test files were reread. The slice's original 24 Kotlin tests remain 15 faithful, one required RAR adaptation and eight documented exclusions, with none newly weakened or skipped. Seven Swift regression declarations were added, bringing the target from 283 to 290 registered tests. No other slice behavior or deferred Kotlin file was changed. No new behavior deviation or product question was introduced; no iOS-only API was added. Simulator execution remains outside this round.

### Final validation

The regression-only run after the fixes passed:

```text
scripts/kit-test.sh --disable-automatic-resolution --filter FixRound1ArchiveTests
✔ Suite FixRound1ArchiveTests passed after 1.002 seconds.
✔ Test run with 7 tests in 1 suite passed after 1.002 seconds.
```

Required final focused run, exit 0 (`/tmp/slice25-fix1-focused-final.log`):

```text
scripts/kit-test.sh --disable-automatic-resolution --filter FeatureReaderComicsTests
✔ Suite ComicsReaderRestoreSmokeTest passed after 1.209 seconds.
✔ Test "added: finished loads leave no load bookkeeping after pruning and clear" passed after 1.217 seconds.
✔ Suite ComicPageCurlCompositeCacheTest passed after 1.226 seconds.
✔ Test run with 290 tests in 41 suites passed after 1.232 seconds.
```

The retained eight-iteration stress passed in 0.379 seconds in that run.

Required full run, exit 1 only for the documented CoreCommon sandbox exception (`/tmp/slice25-fix1-full.log`):

```text
scripts/kit-test.sh --disable-automatic-resolution
✔ Suite SourceContractsAddedTest passed after 0.042 seconds.
✔ Test run with 44 tests in 3 suites passed after 0.042 seconds.
Note: Some test targets reported failures:
  - CoreCommonTests (Swift Testing)
```

The full run also reports:

```text
✔ Test run with 290 tests in 41 suites passed after 2.700 seconds.
```

The sole failing assertion is `LibraryPreferencesAdditionsTest.swift:66`, `Added: startup batch applies changes in order and preserves unrelated values`: `startup.commit` returns false because `UserDefaults.synchronize()` cannot persist in this sandbox. Every other target passed. No FeatureReaderComics or test-source warnings; the existing ZIPFoundation manifest warning about `.watchOS(.v4)` remains. `git diff --check` passes with no output.

Suggested `../IOS_PORT_PLAN.md` update: **slice 25 fix round 1 complete; all four review findings fixed with regressions observed failing before the fixes; ready for review of this round.** Focused validation passes 290 tests in 41 suites; full kit passes except the known CoreCommon sandbox commit failure. Retain the approved library/provider mappings, existing test exclusions and deferred line 27/36/60 responsibilities. No plan or design-system file was edited, and this report does not claim independent acceptance or simulator validation.
