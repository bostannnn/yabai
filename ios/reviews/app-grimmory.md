# Slice 41 review · AppGrimmory

## Findings

I ran a temporary Swift test for each finding. Kotlin results below come from the Android source. Unqualified filenames refer to the Grimmory source or test directories on each platform.

### P2 · Opening a downloaded book can lose the selection

**Ran** `reader` with the real `GrimmoryProgressSyncService`, registry, content repository and `AppReaderCoordinator`. With connectivity online, select a downloaded EPUB and immediately switch to Lists in the same main-actor turn. I tried both a missing session and a saved session with a missing remote book ID.

- **Kotlin** — `GrimmoryProgressSyncService.kt:20–26` returns before the first suspension in both cases. The main-immediate launch in `app/AppReaderCoordinator.kt:109–125,239–258` opens the EPUB before selection returns. Switching tabs at lines 35–47 retains the open reader.
- **Swift** — `GrimmoryProgressSyncService.swift:7–29` has the same guards but inherits `completesSyncImmediately == false` from `DataRepository/SourceProgressSync.swift:14`. `AppCore/AppReaderOpening.swift:79–96` schedules a task. `AppCore/AppReaderCoordinator.swift:36–44` invalidates the selection before that task opens the book. Both runs ended with no selected item and no active reader. Waiting for the task without switching tabs opened the EPUB.

Implement the immediate-completion check for the no-I/O guards. This is the pending slice 41 requirement in `../IOS_PORT_PLAN.md:62–64,77`.

### P2 · Cancelling during reading history can still start a journal upload

**Ran** `cancelDuringHistory`. Sync book 42 with a dirty rating of 8. Cancel the parent while the single history request is pending, then let that request return a normal empty result. The request observed cancellation before returning.

- **Kotlin** — `data/grimmory/GrimmoryJournalSyncSupport.kt:75–83,112,143–193` awaits the children in a cancelled coroutine scope. Cancellation exits before cache replacement. `GrimmoryCatalogSyncUploads.kt:67–75,124–140` rethrows it before the journal push.
- **Swift** — the existing helper in `DataGrimmory/GrimmoryJournalSyncSupport.swift:49–70,122–133` drains the group without checking parent cancellation. `GrimmoryCatalogSyncUploads.swift:64–76,112–125` proceeds to the push. The recording repository received **one cache replacement** and the API received **one rating update** with `Task.isCancelled == true`. The caller eventually got `CancellationError` at `GrimmoryCatalogSyncService.swift:126–127`.

Check cancellation after the history group drains and before replacing the cache. A check only in AppGrimmory after the pull would be too late for that write. The probe measured calls to the doubles, not a committed database transaction or a server-side change.

### P3 · Failover can turn a cancelled URL request into a successful connection

**Ran** `probeCancellation` and `sessionCancel` with a healthy backup and a live parent task. The primary returned `URLError(.cancelled)` with `URLError(.networkConnectionLost)` under `NSUnderlyingErrorKey`. A local `URLProtocol` also supplied this error through an ephemeral `URLSession` and the real `KtorGrimmoryApi`. The direct refresh error satisfied `isCancellation`.

- **Kotlin** — `GrimmoryRemoteSourceHealthCheck.kt:12–27` and `GrimmoryCatalogSyncService.kt:59–84` propagate ordinary cancellation through `data/repository/RemoteServerAddressFailover.kt:25–39`. Kotlin also inspects causes for I/O failures (`core/network/NetworkFailureClassification.kt:5–15`). This finding concerns the explicit iOS cancellation rule. A JVM cancellation wrapping an IOException can also retry.
- **Swift** — `GrimmoryRemoteSourceHealthCheck.swift:18–26` returned `.online` and saved the backup as active. `GrimmoryCatalogSyncService.swift:71–87` also returned a successful backup connection in the fake API test. Plain `.cancelled` propagated in both controls. The shared catch in `DataRepository/RemoteServerAddressFailover.swift:26–32` checks only task cancellation before `CoreNetwork/NetworkFailureClassification.swift:41–53` finds the retryable cause.

Give `isCancellation(error)` precedence over retry classification. The underlying error was injected. I did not establish how often the system transport produces this combination.

### P3 · The public remote source loses the caller’s progress isolation

**Ran** `progressIsolation` from `@MainActor` with one book, a saved session and the real sync service. Compared direct calls with `(any RemoteSource).executeSync` after `prepareRefresh`.

- **Kotlin** — `AppGrimmoryRemoteSource.kt:26–36` and `AppGrimmoryCoordinator.kt:133–144` keep the calling coroutine context. `GrimmoryCatalogSyncService.kt:25,106–116` relays steps there, so a main-thread caller receives them on main.
- **Swift** — direct calls delivered 9/9 full-sync and 7/7 refresh steps on main. Through the public source the counts on main were **0/9 and 0/7**. The async forwarding path in `AppCore/RemoteSource.swift:40–46`, `AppGrimmoryRemoteSource.swift:40–50` and `AppGrimmoryCoordinator.swift:137–145` has already left the actor when the service inherits its caller’s isolation at `GrimmoryCatalogSyncService.swift:107–127`.

The difference is visible to the callback. `AppCore/RemoteSourceConnectionController.swift:143–180` queues off-actor reports for main-actor delivery, so this test does not show a lost UI update.

### P3 · The connect test accepts an unexpected sync or refresh

**Ran** `connectFake`. I inserted a sync and a refresh on the test double before executing the normal connect case, then checked all its success assertions.

- **Kotlin** — `AppGrimmoryCoordinatorTest.kt:45–56,149–164` uses a connect-only fake. Sync throws `Not used in this test.` and the default refresh delegates to it in `GrimmoryCatalogSyncService.kt:40–43`.
- **Swift** — `AppGrimmoryCoordinatorTest.swift:49–72` uses the general fake from `GrimmoryTestSupport.swift:26–32,49–73`. Both calls returned empty successes and every connect assertion still passed with `syncCount == 1` and `refreshCount == 1`.

Use a connect-only fake or check that both counts stay zero. The current coordinator did not itself issue the extra calls.

## Test parity

| Kotlin cases | Faithful, including necessary adaptations | Weakened | Missing |
|---|---:|---:|---:|
| Catalog sync | 24 | 0 | 0 |
| Progress sync | 11 | 0 | 0 |
| Document read cache | 5 | 0 | 0 |
| Coordinator | 3 | 1 | 0 |
| EPUB upload | 4 | 0 | 0 |
| Credential store | 2 | 0 | 0 |
| App startup health check | 1 | 0 | 0 |
| **Total** | **50** | **1** | **0** |

Compared all 50 module cases, `GrimmoryTestSupport.kt` and the app probe at `RemoteSourceConnectivityStartupCoordinatorTest.kt:252–271,338–367`. All 51 display names matched. The 50 faithful cases include 17 platform adaptations. Swift cancellation has no exception message. The two encryption-specific assertions in `GrimmoryCredentialStoreTest.kt:36–38` belong to the Android cipher. The Swift tests exercise persistence through the secure-storage interface and recovery after a failed read. The 25 Swift additions are separate.

## Scope and verification

Compared the 23 non-wiring Kotlin files with the 24 AppGrimmory Swift files, the shared `SourceDocumentReadCache` contract, package changes and ID parser visibility. Checked the line 45 table in `reviews/app-grimmory-swift.md` against `GrimmorySourceModule.kt`. The `wiring` scratch test constructed the bindings, checked the GRIMMORY registrations, magic-first store order, both stored addresses and clearing only the active address. I found no missing binding. The `atomicRead` probe checked a zero-byte cache entry, cancellation after a partial temporary write, cleanup, reachability, unsupported format and description cancellation.

Only `reviews/app-grimmory.md` was added by this review. The eight scratch tests asserted the observed outcomes and were deleted. `git diff --check HEAD -- .` produced no output. Filtered command and final lines before and after cleanup follow.

```text
scripts/kit-test.sh --disable-automatic-resolution --filter AppGrimmoryTests
✔ Suite Review41Scratch passed after 0.014 seconds.
✔ Test run with 84 tests in 10 suites passed after 0.014 seconds.

scripts/kit-test.sh --disable-automatic-resolution --filter AppGrimmoryTests
✔ Suite GrimmoryCatalogSyncServiceTest passed after 0.011 seconds.
✔ Test run with 76 tests in 9 suites passed after 0.011 seconds.
```

**Suggested plan update.** Keep slice 41 open for the reader and cancellation fixes. Record the callback difference and weakened connect test. Retain app assembly for line 45.

**Unchecked.** I did not run Android, the full kit suite, a simulator or a device. I did not use a live server or the system Keychain, verify actual app assembly, or exhaust malformed EPUB locators and filesystem failure modes.
