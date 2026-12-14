# Slice 39 review — AppKavita part 1

## Findings

**Keep slice 39 open.** Cancelling an individual URL request can leave sync running, mark reading progress as failed, or prompt a full resync. All three outcomes have the same cause.

**Reproduction for all findings — ran Swift, read Kotlin.** I used an ephemeral URLSession with a local URLProtocol that held the selected request open. A test double delegated that call to the real `KtorKavitaApi` and supplied the other responses. I cancelled the in-flight `URLSessionTask` and verified that it threw `URLError(.cancelled)` (−999) while `Task.isCancelled` was false. No live server was involved.

Kotlin rethrows a request's `CancellationException` even when its caller remains active (`core/model/.../SuspendCatching.kt:14–22`). The Swift Kavita client also recognizes −999 as cancellation (`DataKavita/KavitaCatalogTitleEnrichment.swift:54–60`). `CoreModel/SuspendCatching.swift:8–10` only rethrows `CancellationError`, and `Task.checkCancellation()` cannot detect a separately cancelled URL request. The findings below are specific to this distinction. Injected Swift `CancellationError` propagated in the controls.

Kotlin file names below are relative to `../source/kavita/src/main/java/com/example/unifiedreader/`. Swift file names are relative to `YabaiKit/Sources/AppKavita/`. Other modules are named explicitly.

### 1. High — Cancelled metadata or renewal requests still lead to catalog writes

**Ran** `catalogTransportCancellation` and `runnerTransportCancellation`. The catalog contained library 5, series 12 and chapter 42. I ran full and fast sync separately for each failure.

| Input | Kotlin outcome | Swift outcome |
|---|---|---|
| Cancel `getSeriesMetadata("12")` | `KavitaSeriesMetadataFetch.kt:29–40` rethrows before detail requests or any catalog write. | `KavitaSeriesMetadataFetch.swift:21–32` returns the unenriched series. Both modes fetched details, wrote chapter 42 and one sync group, and returned success with no push failures. |
| Cancel early refresh of a saved JWT two days into a three-day lifetime | `KavitaAuthHelpers.kt:50–62` and `KavitaCatalogSyncService.kt:542–550` stop before the library request. | `KavitaAuthHelpers.swift:41–60` and `KavitaCatalogSyncService.swift:392–398` continued to libraries. Both modes wrote the same chapter and group and returned success. |
| Cancel the same refresh in the stored-session runner | `KavitaAuthHelpers.kt:88–115` delegates to `data/repository/.../RemoteAccessSessionSupport.kt:65–74`, which rethrows before invoking the request block. | `KavitaAuthHelpers.swift:79–97` delegates to the existing `DataRepository/RemoteAccessSessionSupport.swift:51–56`. The block ran with the old access token. |

### 2. Medium — A cancelled progress upload changes the saved retry state

**Ran** `pushTransportCancellation`. I queued a dirty CBZ at page 3 for chapter 42 with complete catalog IDs, returned no newer server position and cancelled `updateProgress` during a pending flush.

- **Kotlin** — `KavitaProgressSyncSupport.kt:35–60` and `source/core/.../ProgressPushPlan.kt:44–56` propagate cancellation before the failure handler. The snapshot stays `DIRTY`.
- **Swift** — `KavitaProgressSyncSupport.swift:21–44` passes the error into the existing `AppCore/ProgressPushPlan.swift:31–44`. The function returned one failure containing −999 and changed the snapshot to `FAILED`.

### 3. Medium — Journal cancellation reports success and marker cancellation recommends a full resync

**Ran** `catalogTransportCancellation` and `recentTransportCancellation` with the same one-chapter catalog.

- **Journal pull.** Cancel `getCurrentUserId` with a journal repository and fast-sync journal pull enabled. Kotlin rethrows after the catalog write, before journal push (`KavitaCatalogSyncService.kt:192–208, 309–327`). Swift discards the error at `KavitaCatalogSyncService.swift:305–313`. Both modes left the journal cache untouched, emitted `Uploading journal changes` and returned success with no failures (lines 182–191, 233–246).
- **Recent updates.** Cancel `getRecentlyUpdatedSeries` in fast sync. Kotlin propagates cancellation unchanged (`KavitaCatalogSyncService.kt:474–484`). Swift wrapped −999 as the underlying error at `KavitaCatalogSyncService.swift:319–328, 402–409`. The writer stayed empty, but the caller received “Kavita fast sync needs recent update markers. Run Sync Kavita for a full resync, then try Fast Sync again.”

## Test parity

**62 faithful in scope, including 5 necessary platform adaptations. Zero weakened, zero missing.** I compared test names, inputs, calls, fakes, assertions and failure paths. The 13 Swift additions are separate.

| Test file stem | Direct | Adapted | Added |
|---|---:|---:|---:|
| KavitaCatalogSyncServiceTest | 31 | 1 | 3 |
| KavitaAuthHelpersTest | 4 | 0 | 0 |
| KavitaCredentialStoreTest | 0 | 2 | 0 |
| KavitaSyncStepsTest | 3 | 0 | 0 |
| KavitaProgressSyncSupportTest | 11 | 2 | 0 |
| KavitaEpubProgressTest | 8 | 0 | 0 |
| KavitaAdditionsTest | 0 | 0 | 10 |
| **Total** | **57** | **5** | **13** |

The caller-thread case checks every callback on MainActor and the series request off the main thread. The two credential cases inspect the secure-storage record and reload and clear behavior. The failover case substitutes the equivalent URL connection error. The cancelled-upload case checks the thrown type and the dirty, unfinished snapshot. Swift's `CancellationError` has no JVM message to compare. That case covers a different cancellation path from finding 2.

## Scope and verification

I reviewed the manifest diff, the untracked target and tests, and `reviews/app-kavita-1-swift.md`. The ten Kotlin files covered were `KavitaSessionContracts`, `SharedPreferencesKavitaCredentialStore`, `KavitaSessionConversions`, `KavitaSessionSaving`, `KavitaAuthHelpers`, `KavitaCatalogFetch`, `KavitaCatalogSyncService`, `KavitaSeriesMetadataFetch`, `KavitaSyncSteps` and `KavitaProgressSyncSupport`, plus `AppKavitaCoordinator.kt:315`.

Additional scratch checks covered full-to-fast request order, fractions, writer fingerprint bytes, unchanged progress clearing, all eight stored field names, missing access token, comic and EPUB upload order and page numbers, missing IDs, explicit resets, authorization failures and native cancellation. The two service error literals matched Kotlin byte for byte. I found no further discrepancy in scope.

I ran `scripts/kit-test.sh --disable-automatic-resolution --filter AppKavitaTests`. The scratch tests asserted the observed Swift outcomes, including the divergences above. With all nine present the run ended with

```text
✔ Suite Slice39Review passed after 0.070 seconds.
✔ Test run with 84 tests in 8 suites passed after 0.071 seconds.
```

I deleted `YabaiKit/Tests/AppKavitaTests/Slice39Review.swift` and reran the same command. It exited 0.

```text
✔ Test "sync fetches kavita series details serially" passed after 0.043 seconds.
✔ Suite KavitaCatalogSyncServiceTest passed after 0.044 seconds.
✔ Test run with 75 tests in 7 suites passed after 0.045 seconds.
```

Only `reviews/app-kavita-1.md` was added by this review. For `../IOS_PORT_PLAN.md`, record slice 39 as reviewed with URL request cancellation still open. Recheck all affected paths after the fix, including the shared runner and progress helper.

## Not checked

I did not run Kotlin, the full Swift suite, the simulator, live Kavita, or device Keychain. I did not review the remaining coordinator and source integrations or their 38 tests (8 coordinator, 3 cover repository and 27 page source). Those are outside slice 39.
