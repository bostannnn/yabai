# Slice 26 — remote comic page source

## 1. Files created or changed

Created in `YabaiKit/Sources/FeatureReaderComics/`:

- `RemoteComicPageSource.swift`
- `ComicPageMemoryCaches.swift`
- `ComicPagePrefetchJobs.swift`
- `ReaderMemoryTrim.swift`
- `ComicSizedLRU.swift`
- `ComicAsyncSemaphore.swift`

Created `AddedRemoteComicPageSourceTests.swift` and `ComicPagePrefetchJobsTest.swift` in the existing test target, and this report. `Package.swift` is unchanged: the existing test target can import the kit's dependencies. No existing target sources, Android files, plan, design system, signing, branches or commits changed.

## 2. Kotlin declarations and destinations

All four supplied Kotlin source files and the three Kotlin tests were read. Destinations below are in `FeatureReaderComics`; a property list covers each named property including constructor properties. The existing model, decoder, preview-store, sizing and prefetch-window behavior is unchanged.

| Kotlin declaration | Swift destination |
|---|---|
| `RemoteComicPageSource<Session>` | `RemoteComicPageSource<Driver>` in the same-named Swift file; final checked Sendable class |
| constructor `sourceType`, `supportedFormats`, `missingSessionMessage`, `scope`, `previewStore`, `readerWorkCoordinator` | same properties and defaults; `driver` added |
| constructor `ioDispatcher` | dropped; loading entry points use `@concurrent`, scope jobs and task-group workers execute off actors |
| `memory` | same property, `ComicPageMemoryCaches` |
| `cacheGeneration` | `Atomic<Int32>` with sequentially consistent loads/increments |
| `inFlightByteRequests`, `inFlightPreviewByteRequests`, `byteRequestLock` | `Requests.pages`, `Requests.previews`, `requests: Mutex<Requests>` |
| `prefetchJobs` | same property |
| `previewPrefetchJobs`, `prefetchLock` | `previewPrefetchJobs: Mutex<…>` |
| `previewVersionByCacheKeyFlow` | same property, `CurrentValueFlow<ModelStringMap<Int64>>` |
| `activeSessionFor`, `downloadPageBytes`, `pagePreviewStrategy`, `downloadPagePreviewBytes`, `onReaderContentFailure` | requirements on `RemoteComicPageDriver`; last three have Kotlin defaults in its extension |
| `getPages` | same public method |
| `observePagePreviewVersion` | same public method; scope-owned collector, distinct sums, terminating zero without session |
| `loadPageMetadata` | same public method |
| `loadPageImage` | same public method |
| `loadPagePreview` | same public method |
| `loadPagePreviewMetadata` | same public method |
| `loadCachedPagePreviewMetadata` | same public method |
| `prefetchPagePreviews` | same public method; worker group, shared index, FIFO permit, identity cleanup |
| both `prefetchAround` overloads | same public overloads |
| `loadPageImageWithPriority` | same private method |
| `cancelBestEffortWorkForVisibleLoad` | same private method; extraction through `cancelRequests(onlyPrefetch:)` |
| `cancelAllPrefetches` | same private method |
| `clear` | same public method |
| `trimMemoryCaches` | same public method |
| `cancelBestEffortWorkForMemoryTrim` | same operations reused through `cancelBestEffortWorkForVisibleLoad` |
| `retainedPageCacheKeys` | same private method, literal ordered set |
| `fetchPreviewBytes` | same private method |
| `cachedPageBytesOrInFlight` | CachedPage branch of `fetchPreviewBytes`, including cache recheck under request lock |
| `fetchDedicatedPreviewBytes` | same private method, `warm: false` |
| `warmDedicatedPreviewBytes` | `fetchDedicatedPreviewBytes(warm: true)`, cancellation handler linked only to the download this caller created |
| `downloadAndCacheDedicatedPreviewBytes` | `downloadAndCache(preview: true)` |
| `fetchPageBytes` | same private method |
| local `downloadAndCachePageBytes` | `downloadAndCache(preview: false)` |
| `pageCacheKey`, `pagePreviewCacheKey`, `pagePreviewPrefetchKey` | same-named internal helpers, text-pinned tests |
| `RemoteComicPreviewByteSource`, entries, `cacheKeyToken` | same public enum and property |
| `RemoteComicPagePreviewStrategy`, entries, `visibleByteSource`, `observableByteSources`, `prefetchesDedicatedPreviewBytes`, `canUseCachedPagePreviewMetadata` | same public enum and properties; driver property read at each Kotlin use |
| flow `increment` | private `increment`, wrapping Int64 addition |
| `ReadableItem.cacheIdentityKey` | internal `cacheIdentityKey`; SourceType.rawValue is the Kotlin uppercase name |
| pages `sortedByPriority` | same internal helper |
| result `traceLabel` | expression in visible-load defer; success/failure/cancelled text retained |
| `RemoteComicPageByteRequestKey`, `cacheKey`, `generation` | private struct, UTF-16 key and Int32 generation |
| `RemoteInFlightByteRequest`, `priority`, `deferred` | private checked-Sendable request class; priority, scope task, broadcast result and individual cancellable waiters |
| `PreviewPrefetchJob`, `priorityPageIndex`, `job` | private struct; UUID identity also stored |
| `PagePreviewCacheVersion`, `LOG_TAG` | private `PagePreviewCacheVersion = "v4"`; Logger category `RemoteComicPageSource` |
| `ComicPageMemoryCaches` | same-named internal class/file |
| `pageBitmapCache`, `pageMetadataCache`, `pagePreviewCache`, `pageBytesCache`, `previewBytesCache` | same properties; sized LRU, default sizing budget |
| bitmap/preview `sizeOf` overrides | closures using existing bitmap/preview byte-count helpers |
| `metadataLoadSemaphore`, `previewLoadSemaphore`, `previewPrefetchSemaphore`, `visibleLoadSemaphore`, `prefetchLoadSemaphore` | same properties backed by `ComicAsyncSemaphore` |
| `semaphoreFor`, `evictAll`, `evictKeys`, `trimForMemory` | same methods |
| `byteCache`, byte `sizeOf` | inline `ComicSizedLRU<Data>` constructions with Data.count |
| `LruCache.removeKeys` | `ComicSizedLRU.removeKeys`, access-order key snapshot then removals |
| `ComicPagePrefetchJobs`, `scope`, `jobs`, `lock` | same class/file, injected scope, dictionary behind Mutex |
| `retarget`, `cancelWhere`, `cancelAll` | same methods; completion removes only its UUID; cancellation occurs outside lock |
| `ReaderMemoryTrimMode`, both entries | same public enum |
| `ReaderMemoryTrimRequest`, `mode`, `retention`, `ClearAll`, `dropPreviewsAndDistantPages` | same public struct and members |
| `ReaderPageCacheRetention`, `item`, `pageIds`, `itemId`, validating init | same public struct; ordered literal set; throwing Kotlin-blank validation |
| `readerMemoryTrimRequestForAndroid` | intentionally not ported; public `ReaderMemoryPressure` and `readerMemoryTrimRequest(for:retention:)` implement the specified appBackgrounded/memoryWarning mapping |
| `readerPageCacheRetentionFor` | same public throwing function |
| `ReaderMemoryRetainedPageRadius` | default radius argument 1 |

### Driver and future Kavita wrapper

`RemoteComicPageDriver: Sendable` has associated `Session: StoredSourceSession`. The application constructs the server driver and this generic base. No source-specific branches were added.

Kavita's wrapper conforms to `ComicPageSource` and forwards its methods. Its `loadPageMetadata` first checks/loads Kavita's own metadata, then calls `try await base.loadPageMetadata(item:page:)` on fallback. Its `clear()` calls `base.clear()` first, then clears its own maps. It can forward `trimMemoryCaches(request:)` directly; if it needs wrapper-wide clearing for ClearAll, it branches on that request and calls its own clear. All three base methods are public; no inheritance or unchecked Sendable is needed.

### Cancellation implementation

- Scope-owned shared byte requests carry their own cancellation/result state. `TaskScope.launch` runs the download; registration and identity cleanup use the source's request lock. Individual waiters use one-shot result/continuation cells. Cancelling an awaiter completes only its cell and does not cancel the shared request. A cancellation handler on the scope task broadcasts cancellation immediately even when the underlying driver has not returned yet; a gated regression test covers this.
- Cancelling a shared request cancels its task outside every source lock and broadcasts CancellationError to all waiters, including callers that are not cancelled themselves. A download ignoring cancellation cannot subsequently cache because the task checks cancellation before writes.
- Metadata and preview fetch catches check the caller's `Task.isCancelled` through `Task.checkCancellation()` before converting shared CancellationError to nil/unavailable. Image-load catches similarly return the exact Visible/Prefetch interrupted messages only for a live caller.
- Download catches check task cancellation before any nil fallback or failure hook, covering URLSession's URLError.cancelled. Explicit CancellationError is rethrown. Non-cancellation page download errors invoke the hook once; preview errors do not.
- Visible bytes run inline on the caller, outside the injected scope. The path removes/cancels a Prefetch request and retains the Kotlin branch that awaits an existing Visible request. **Kotlin never inserts a Visible request into the map**, so that latter branch is unreachable through this base's public API; no fabricated Visible registration was added.
- Dedicated warming shares its request through the same map. A cancellation handler cancels a newly created download when its warming parent is cancelled; joining an existing request does not take ownership of it. Workers are task-group children, and the group checks cancellation after draining.
- Preview job replacement is atomic under its map lock; a start signal lets cancellation of the old job happen outside the lock before the replacement proceeds. UUID cleanup cannot remove a replacement.
- Clear increments generation, evicts memory, removes/cancels shared requests and cancels both prefetch mechanisms. Drop trim increments generation, cancels Prefetch requests/jobs, drops preview/byte caches and distant bitmaps, retaining metadata as Kotlin does. Byte writes double-check generation under the request lock.
- No task cancellation or continuation resumption occurs while holding a Mutex that callbacks could reenter. Semaphore handoffs and waiter resolution extract their continuations before resuming them.

## 3. Tests

Kotlin supplied 3 tests, all represented with the same display names in `ComicPagePrefetchJobsTest`. The retarget/cancelWhere cases retain their expectations. The window-order test has a scheduler adaptation: it asserts target visitation order and the set of executed uncached jobs, rather than asserting execution order supplied by Kotlin's UnconfinedTestDispatcher. Swift scope tasks can execute concurrently; it does not artificially gate one load behind another to manufacture that order. This is a weaker assertion of execution order, explicitly recorded here.

Added 26 tests (25 in `AddedRemoteComicPageSourceTests`, one semaphore test in `ComicPagePrefetchJobsTest`); together with the 3 Kotlin ports, this slice adds 29 tests. Added tests are prefixed `added:`. They construct real PNGs with CoreGraphics/ImageIO and use fake sessions/drivers, one-shot gates, cancellation-aware semaphores and observable counters. Queue-registration waits use Task.yield against explicit state, never sleeps. Internal pending-waiter/job counts support deterministic request-sharing tests.

Coverage includes page generation, exact key text and persistent file names, slash normalization, all image failures, hook count, image/metadata caches, shared requests, cancellation of shared requests versus callers, visible preemption, generation invalidation, cached-page preview joins, dedicated persistence, PageImagePreview downloads, preview metadata from memory/store, version totals and no-session completion, trim policy, preview warming/replacement/clear, prefetch window cache skipping and retargeting, LRU sizing/order, FIFO semaphore cancellation, retention validation/clamping/order and platform pressure mapping.

No Android fixture writer or executable fixture procedure was supplied for these four app files. Android files/build were not modified; there is no independently executed Kotlin JSON oracle. No server-specific tests belonging to lines 36/40/42 were moved here.

## 4. Deviations and questions

Decided mappings: final generic driver instead of inheritance, CGImage/ImageIO and existing 512 MiB sizing budget, FIFO semaphore instead of kotlinx Semaphore, TaskScope tasks instead of Deferred, native pressure enum instead of Android levels, ContinuousClock/Logger instead of SystemClock/Log. No iOS-only API was added; all new production APIs build on Mac and iOS. The default prefetch window is constructed with `try?` and a guard because the existing Swift initializer throws; its constant valid defaults cannot fail.

Kotlin behaviors retained:

1. Visible requests are not registered in the in-flight map; concurrent visible calls can download separately. The requested public-API test of waiting for an in-flight Visible request cannot be constructed from this Kotlin implementation.
2. Retargeting cancels page-prefetch *caller jobs*, but their already shared scope-owned byte requests survive. Clear, visible-load cancellation and memory trim cancel those requests explicitly. The retarget test checks this distinction.
3. Drop trim retains all metadata, not just metadata for retained bitmaps. Clear does not reset preview versions or delete the persistent preview store.
4. Store-read cache writes and cached-preview metadata writes have no generation guard in Kotlin; preserved. Dedicated store writes/version increments retain the Kotlin outer generation check and the byte-cache inner check.

### Public API inventory

- `RemoteComicPageDriver`, its associated Session, five requirements and the three extension defaults.
- `RemoteComicPreviewByteSource`, three cases, cacheKeyToken.
- `RemoteComicPagePreviewStrategy`, three cases and four strategy properties.
- `RemoteComicPageSource`, initializer, getPages, observePagePreviewVersion, loadPageMetadata, loadPageImage, loadPagePreview, loadPagePreviewMetadata, loadCachedPagePreviewMetadata, both prefetchAround overloads, prefetchPagePreviews, clear, trimMemoryCaches.
- `ReaderMemoryTrimMode` and its two cases.
- `ReaderMemoryTrimRequest`, mode, retention, init, ClearAll, dropPreviewsAndDistantPages.
- `ReaderPageCacheRetention`, item, pageIds, itemId, throwing init.
- `ReaderMemoryPressure` and its two cases; readerMemoryTrimRequest(for:retention:), readerPageCacheRetentionFor.

Everything else added is internal or private. Bitmap/preview LRUs hold the existing result enums because Swift has no Kotlin nested Success type; only successes are inserted by the source.

## 5. Commands and final output

Ran the required offline targeted command:

```text
scripts/kit-test.sh --disable-automatic-resolution --filter FeatureReaderComicsTests
✔ Suite FixRound1ComicsScreensTest passed after 0.442 seconds.
✔ Test run with 235 tests in 31 suites passed after 0.442 seconds.
```

Exit 0. The final targeted build log has no warnings or errors. Initial compiler errors were fixed before this run. The initial dependency build reported pre-existing warnings in DataGrimmoryTests, outside this slice.

Then ran the required full offline command:

```text
scripts/kit-test.sh --disable-automatic-resolution
✔ Suite SourceContractsAddedTest passed after 0.020 seconds.
✔ Test run with 44 tests in 3 suites passed after 0.021 seconds.
Note: Some test targets reported failures:
  - CoreCommonTests (Swift Testing)
```

Exit 1 solely for the documented sandbox failure: `LibraryPreferencesAdditionsTest.swift:66`, “Added: startup batch applies changes in order and preserves unrelated values”, whose `startup.commit` returns false because `UserDefaults.synchronize()` cannot persist in this sandbox. All other targets passed, including the final 235 comics tests. This is the known sandbox exception, not a slice failure. No final full-build warning or compiler error was reported.

Read-only boundary checks: `git status --short` lists only the six new source files, two new test files and this report; `git diff --check` exited 0. No simulator build was attempted.

## 6. Proposed IOS_PORT_PLAN.md update

Line 26: remote source and source-neutral helpers implemented in FeatureReaderComics; 235 target tests pass, full suite passes apart from the documented CoreCommon sandbox commit failure. Ready for independent review; record the window-order test adaptation and unreachable Visible-sharing branch. Line 25 should reuse `ComicPageMemoryCaches`, `ComicPagePrefetchJobs`, `ReaderMemoryTrimMode`, `ReaderMemoryTrimRequest`, `ReaderPageCacheRetention`, `readerPageCacheRetentionFor`, and the native pressure mapping. The internal sized LRU and FIFO semaphore belong to that same target and can be reused directly. Do not duplicate cache budgets or decoding helpers. Lines 40/42 supply drivers, and Kavita wraps metadata/clear as described above. No plan or design-system file was edited.

## Fix round 1

Fixed review findings 1 and 2 only. Finding 3 is accepted as a test adaptation by the fix-round brief; `ComicPagePrefetchJobsTest.swift` and the review document are unchanged. This section supersedes the earlier scope-owned observation mapping and the earlier description of warming cancellation.

### Finding 1 — keep the warming permit through owned download cleanup

Regression: `added: fix round 1, cancelled warming keeps its permit until download cleanup completes` (`fixRound1WarmingCleanup`). With `PREVIEW_PREFETCH_CONCURRENCY == 1`, page 0's download catches cancellation and waits at a cleanup gate. A replacement warms page 1. The test checks that another awaiter immediately receives `.unavailable` from the shared cancellation, while the owning warm still holds its permit. It releases cleanup only after observing the owner's completion wait and the replacement's semaphore wait (or the erroneous second download in the failing implementation), then verifies page 1 starts after cleanup. All coordination uses gates and explicit state counters; there are no sleeps or elapsed-time assertions.

Before the fix, the regression ran and failed (exit 1):

```text
✘ Test "added: fix round 1, cancelled warming keeps its permit until download cleanup completes" recorded an issue at AddedRemoteComicPageSourceTests.swift:447:9: Expectation failed: cleanupFinished.withLock { $0 }
✘ Test "added: fix round 1, cancelled warming keeps its permit until download cleanup completes" recorded an issue at AddedRemoteComicPageSourceTests.swift:472:5: Expectation failed: calls.withLock { $0 } == 1
✘ Test "added: fix round 1, cancelled warming keeps its permit until download cleanup completes" failed after 0.049 seconds with 2 issues.
```

After the fix:

```text
✔ Test "added: fix round 1, cancelled warming keeps its permit until download cleanup completes" passed after 0.036 seconds.
```

`RemoteInFlightByteRequest.finish` now retains the underlying task handle separately from its published result. Cancellation still broadcasts immediately to ordinary awaiters. When a cancelled warming caller created the request, its catch cancels the request and awaits the task's `result` before rethrowing. `Task.result` waits for actual completion even in the cancelled caller. The surrounding semaphore therefore keeps its permit until download cleanup completes, matching `RemoteComicPageSource.kt:707–734` (`coroutineScope` owns the newly created child) and `:395–403` (the permit surrounds that call). A warm that joined an existing request neither cancels nor joins it. The handle is copied under the request lock; cancellation and waiting occur outside all locks. The unstructured tasks still run on the injected `TaskScope`.

Three internal state-count accessors extend the existing test diagnostics: preview result waiters, preview completion waiters, and queued preview-prefetch permit waiters. The counters/accessors were present for the failing run without changing either lifetime behaviour; the actual completion wait was added only after that failure.

### Finding 2 — collect preview versions in the collector's task

Regression: `added: fix round 1, preview version collector survives download scope cancellation` (`fixRound1VersionCollectorLifetime`). A gated collector receives the initial `0`, stays alive while the injected download scope is cancelled, and receives `1` after a cached-page preview is decoded. The bytes are loaded by the inline visible path first, so the later bump requires no download-scope task. The test also checks that the collector itself is not cancelled and only one page download occurred.

Before the fix, the regression ran and failed (exit 1):

```text
✘ Test "added: fix round 1, preview version collector survives download scope cancellation" recorded an issue at AddedRemoteComicPageSourceTests.swift:496:7: Expectation failed: bumped == 1
✘ Test "added: fix round 1, preview version collector survives download scope cancellation" failed after 0.049 seconds with 1 issue.
```

After the fix:

```text
✔ Test "added: fix round 1, preview version collector survives download scope cancellation" passed after 0.040 seconds.
```

`observePagePreviewVersion` now creates an `AsyncThrowingStream(unfolding:)` with a private per-collector actor cursor, following the existing `ComicPreferenceCursor` pattern. Each `next()` pulls directly from `previewVersionByCacheKeyFlow` in the collecting task. There is no `scope.launch`, detached task, or forwarding producer. The cursor preserves the current value first, the same unique cache keys and wrapping Int64 sums, and a per-collector distinct filter. This matches the direct `map { sum }.distinctUntilChanged()` in `RemoteComicPageSource.kt:101–126`. The upstream flow stays alive independently of the download scope; stopping/cancelling the collector ends its collection. The no-session branch remains one `0` and done.

### Scope, test accounting and verification

Files changed in this round:

- `YabaiKit/Sources/FeatureReaderComics/RemoteComicPageSource.swift`: the two lifetime fixes and internal test diagnostics.
- `YabaiKit/Tests/FeatureReaderComicsTests/AddedRemoteComicPageSourceTests.swift`: the two regression tests above; all previous tests unchanged.
- `reviews/reader-comics-remote-swift.md`: this appendix only.

Kotlin coverage: corrected the two specified paths in `RemoteComicPageSource.kt`; read its full source, the three helper files and `ComicPagePrefetchJobsTest.kt`. The helpers needed no changes. The supplied Kotlin tests remain 3 represented, with 2 faithful ports and the 1 explicitly accepted window-order adaptation, 0 missing and 0 skipped. This round adds 2 regressions, bringing the slice's added tests from 26 to 28 and the full FeatureReaderComics target from 235 to 237. No new behaviour mapping, dependency, target, iOS-only API or deviation was introduced. No outstanding question from findings 1 or 2 remains. No Android execution, new Kotlin fixtures, simulator build or full-package rerun was performed in this fix round.

Every test invocation used the same offline command; package resolution/fetching was never enabled:

```text
scripts/kit-test.sh --disable-automatic-resolution --filter FeatureReaderComicsTests
```

Initial test compilation exposed a Swift Testing macro/throwing-closure inference issue; moving the throwing iterator calls into local bindings fixed the test harness before the failing regression run. Both regressions then failed against the original lifetime behaviour:

```text
✘ Test run with 237 tests in 31 suites failed after 0.646 seconds with 3 issues.
Note: Some test targets reported failures:
  - FeatureReaderComicsTests (Swift Testing)
```

Final run, exit 0, with no warnings or compiler errors anywhere in its log:

```text
✔ Test "added: finished loads leave no load bookkeeping after pruning and clear" passed after 0.636 seconds.
✔ Suite ComicPageCurlCompositeCacheTest passed after 0.640 seconds.
✔ Test run with 237 tests in 31 suites passed after 0.641 seconds.
```

`git diff --check` exited 0. Before/after file comparisons confirm the prior test contents and prior report contents are preserved, and hashes confirm `reviews/reader-comics-remote.md` and `ComicPagePrefetchJobsTest.swift` are unchanged. Build logs and before-edit snapshots are retained under `YabaiKit/.build/slice26-fix-round1/`.

Proposed `../IOS_PORT_PLAN.md` update: line 26 has review findings 1 and 2 fixed with demonstrated failing/passing regressions; finding 3's test adaptation is explicitly accepted; 237 FeatureReaderComics tests pass offline without warnings. Preserve the final generic driver, shared TaskScope requests, LRU/semaphore and iOS trim mappings. Ready for fix verification. The plan and design system were not edited.
