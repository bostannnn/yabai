# Slice 26 review — remote comic page source

Reviewed the six uncommitted source files and two uncommitted test files in `FeatureReaderComics`, against the four specified Kotlin files, the three Kotlin tests, and the coder's explicit mappings. `Package.swift` has no diff. Result: **two behavioral findings and one weakened test**. No production code was changed.

## Findings

### 1. P2 — Cancelled preview warming releases its permit before its download finishes

- **Swift:** `YabaiKit/Sources/FeatureReaderComics/RemoteComicPageSource.swift:304–318`, `:345–347`, `:425–428`; `ComicAsyncSemaphore.swift:44–45` releases the permit when the warming call exits.
- **Kotlin:** `../app/src/main/java/com/example/unifiedreader/RemoteComicPageSource.kt:395–403`, `:707–734`.
- **Input:** Start dedicated preview warming for page 0. Its download observes cancellation but must await transport cleanup before returning. Replace the warming job with priority/page 1 while that cleanup is gated. Both downloads use the same source, whose `PREVIEW_PREFETCH_CONCURRENCY` is 1.
- **Kotlin result:** `warmDedicatedPreviewBytes` owns its `async` download inside `coroutineScope`. Cancellation reaches the child, but the warming call does not leave that scope, or release its surrounding permit, until the child finishes. The replacement cannot start downloading page 1 before page 0 finishes cleanup. This follows the documented [coroutineScope child-completion contract](https://kotlinlang.org/api/kotlinx.coroutines/kotlinx-coroutines-core/kotlinx.coroutines/coroutine-scope.html).
- **Observed Swift result:** Page 1 starts downloading while page 0 is still inside its cancelled download. `sharedRequest` runs the download on the application scope; `request.value()` stops waiting immediately on caller cancellation, and the warming cancellation handler only calls `request.cancel()`. Nothing joins the actual download task before returning the semaphore permit. Repeated retargeting can therefore leave multiple unfinished downloads outside the intended warming limit.
- **Verification:** **Ran** `warmingChildLifetime` in temporary `Slice26ReviewScratchTests.swift`. Two gates held page 0's cancellation cleanup and observed page 1 entering; the test asserted that page 0 had not finished when page 1 began. No sleeps. Kotlin result was established by source and the coroutine contract, not by executing Android.
- **Required correction:** Preserve the agreed cancellable-task mapping, but also join the newly owned warming download through completion when unwinding. Joining an existing shared request must retain its separate ownership semantics.

### 2. P2 — Preview-version observation ends when the download scope is cancelled

- **Swift:** `YabaiKit/Sources/FeatureReaderComics/RemoteComicPageSource.swift:150–162`, specifically `scope.launch` at line 152 and `continuation.finish()` at line 159.
- **Kotlin:** `../app/src/main/java/com/example/unifiedreader/RemoteComicPageSource.kt:101–126`, specifically the direct `MutableStateFlow.map(...).distinctUntilChanged()` return at lines 124–126.
- **Input:** With a valid session, collect the first preview version (`0`), cancel the injected source/download scope, and keep the collecting caller alive.
- **Kotlin result:** The collector stays subscribed. This returned flow does not run on the injected scope; cancellation of that scope cancels its download jobs, not an independently running collector. [StateFlow does not complete normally](https://kotlinlang.org/api/kotlinx.coroutines/kotlinx-coroutines-core/kotlinx.coroutines.flow/-state-flow/).
- **Observed Swift result:** The next iterator call returns `nil` (end of stream), although `Task.isCancelled` in the collecting caller is false. The extra scope-owned forwarding task couples observation to the download lifetime and silently stops further version notifications.
- **Verification:** **Ran** `versionScopeLifetime` in the scratch file: initial `0`, `scope.cancel()`, then `nil`, with the caller still active. Kotlin result is source/documentation based.
- **Required correction:** Keep the returned observation alive for its collector's lifetime, preserving the current value and distinct sums without tying collection to cancellation of the download scope.

### 3. P3 — The ported window-order test no longer checks the original ordering assertion

- **Swift:** `YabaiKit/Tests/FeatureReaderComicsTests/ComicPagePrefetchJobsTest.swift:19–20`.
- **Kotlin:** `../app/src/test/java/com/example/unifiedreader/ComicPagePrefetchJobsTest.kt:17–25`.
- **Input:** Targets `p2, p3, p1`, with `p3` cached; suppose the recorded started jobs are `p1, p2`.
- **Kotlin result:** `assertEquals(listOf("p2", "p1"), started)` rejects that order.
- **Observed Swift assertion result:** `Set(started) == ["p2", "p1"]` accepts it. The additional `visited` assertion checks the order of `isCached` calls, not the order of started jobs. Set conversion also loses multiplicity.
- **Verification:** **Ran** `weakenedOrderAssertion`, feeding the reversed sequence to the two assertion forms: the Swift set assertion passes and the Kotlin-equivalent ordered comparison is false. This proves an assertion gap; it is **not** a claim that production Kotlin guarantees job execution order on an arbitrary dispatcher, or that a reversed production execution was reproduced. The coder's report correctly discloses this weakening.
- **Required correction:** Restore equivalent deterministic order coverage, or obtain an explicit acceptance of this test deviation. The agreed TaskScope mapping is not itself a finding.

## Kotlin test accounting

The supplied Kotlin test file contains **3 tests: 2 faithfully ported, 1 weakened, 0 missing**. Names are preserved as Swift Testing display names.

| Kotlin test | Review result |
|---|---|
| `loads the targets in window order and skips cached pages` | Weakened: ordered started-job comparison becomes a set comparison (finding 3). |
| `retargeting cancels pages outside the new window and keeps the ones inside` | Faithful cases and result assertions: only p1 cancelled, p2 not restarted, p2/p3 finish. Gates adapt scheduling. |
| `cancelWhere stops only the matching pages` | Faithful: cancelling a:: leaves only b::1 in the finished list. |

The other three Kotlin source files have no supplied Kotlin tests. This slice adds **26 tests** beyond the ports (25 in `AddedRemoteComicPageSourceTests.swift`, one semaphore test in `ComicPagePrefetchJobsTest.swift`). Three temporary reviewer probes were run and deleted; none were left in the test target.

## Review coverage and limits

Read all of `RemoteComicPageSource.kt`, `ComicPageMemoryCaches.kt`, `ComicPagePrefetchJobs.kt`, `ReaderMemoryTrim.kt`, and `ComicPagePrefetchJobsTest.kt`. Read Kavita/Stump subclasses for the wrapper/call context, the coder's report, relevant plan decisions, and the architecture rules. Followed existing Swift helpers only where necessary for a call or lifetime. No supplied Kotlin file was excluded from comparison.

Outside the findings, source comparison and the targeted run found no additional demonstrable mismatch in:

- Live versus cancelled callers awaiting shared requests; interrupted image messages; metadata nil fallback; preview unavailable fallback; cancellation checks before download-error fallback, including URL cancellation. Visible downloads stay inline. Kotlin also never registers a Visible request in the map, so its branch for joining one cannot be exercised through the public base API.
- Generation guards on bitmap, metadata, preview, and byte writes; inner byte-lock rechecks; the intentionally unguarded store-read writes. Dedicated persistence/version updates retain Kotlin's outer generation check. Clear and drop trim preserve Kotlin's distinction between inline Visible loads and scope-owned Prefetch work.
- Request identity cleanup and generation-keyed sharing; preview worker count and distance/index sorting; same-priority no-op and UUID-based self-removal; prefetch window selection and cached-page skipping. Finished jobs remove themselves before task completion in Swift; this supplies the normal completed-job cleanup despite no `isCompleted` property.
- Image/preview operation order, non-dedicated metadata caching, dedicated-download versus non-dedicated-decode version increments, strategy properties, and verbatim cache keys/messages.
- LRU promotion, replacement accounting, oversized insertion, eviction/access order, and snapshot-based `removeKeys`, against the [Android LruCache documentation](https://developer.android.com/reference/android/util/LruCache). FIFO permits and cancelled queue removal match the exercised [Kotlin semaphore contract](https://kotlinlang.org/api/kotlinx.coroutines/kotlinx-coroutines-core/kotlinx.coroutines.sync/-semaphore/acquire.html).
- Retention radius, clamping, ordered page IDs, blank-ID validation, and the stipulated iOS memory-pressure mapping. The shared helper files name no server. Public metadata/clear/trim methods support the stipulated wrapper.

No deadlock was observed in the exercised paths. Source inspection found task cancellation and waiter resumption extracted from the relevant reentrant locks; this is not exhaustive proof over all interleavings. The scratch tests specifically cover the lifetime gaps above, not every possible cancellation race.

**Not checked:** Android execution or Kotlin-generated JSON fixtures; real server/network integration; iOS/simulator compilation; phone memory/performance; exhaustive race stress; previously reviewed helper internals beyond call tracing; exotic Unicode or numeric extremes. No full-package test run was performed in this review. The coder's previously reported full-suite/CoreCommon sandbox result is not claimed as a fresh review result. No new iOS-only API is introduced by these six files.

## Commands and evidence

All test runs used the offline command, without allowing package resolution to fetch:

```text
scripts/kit-test.sh --disable-automatic-resolution --filter FeatureReaderComicsTests
```

Baseline, exit 0:

```text
✔ Suite ComicPageCurlCompositeCacheTest passed after 0.907 seconds.
✔ Test run with 235 tests in 31 suites passed after 0.908 seconds.
```

With the three temporary assertion probes, exit 0:

```text
REVIEW test: reversed [p1, p2] passes Swift set assertion, fails Kotlin list assertion
REVIEW version: active collector received end-of-stream after download scope.cancel()
REVIEW warm: second download began while cancelled first download was still in cleanup; concurrency limit = 1
✔ Suite FixRound1ComicsScreensTest passed after 0.394 seconds.
✔ Test run with 238 tests in 32 suites passed after 0.395 seconds.
```

The probes assert the observed deviations, so their passing result does not mean parity. Final verification after deleting the scratch file, exit 0:

```text
✔ Suite FixRound1ComicsScreensTest passed after 0.395 seconds.
✔ Test run with 235 tests in 31 suites passed after 0.395 seconds.
```

Read-only checks: `git status --short`, `git diff -- YabaiKit/Package.swift`, and `git diff --check`. No tracked diff or Package.swift change. Source/test inspection used `cat`, `sed`, `grep`, and `nl` (`rg` is unavailable). A process-list diagnostic was denied by the sandbox; it was not needed for test completion. No warning/error was reported for FeatureReaderComics in the completed runs.

## Files and plan handoff

Only `ios/reviews/reader-comics-remote.md` is retained from this review. The temporary scratch test was deleted. Production sources, the coder's tests/report, Package.swift, Android, design-system files, and `IOS_PORT_PLAN.md` were not changed.

Suggested plan status for line 26: **reviewed; pending the two lifetime fixes and resolution of the weakened order test**. Preserve the previously agreed driver, TaskScope, LRU/semaphore, cache-budget and iOS trim mappings. Re-run the targeted tests with regression coverage after correction. Do not mark the slice as parity-complete on the existing passing suite alone. No design-system change is needed.
