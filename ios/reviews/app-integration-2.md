# Slice 64 · App integration tests, part 2

**Request changes.** All 107 submitted tests passed. Five of the 52 new cases lose coverage through timing. Two of them mask the same reproducible AppCore bug when leaving a series.

I ran each finding in a temporary `YabaiKit/Tests/AppIntegrationTests/Review64.swift` and deleted it. Kotlin results below are the assertions and code paths I read. I did not run Android. Swift test paths are relative to `YabaiKit/Tests/AppIntegrationTests/`, production paths to `YabaiKit/Sources/`. Kotlin files are under `app/src/{test,sharedTest,main}/java/com/example/unifiedreader/`.

## Findings

### 1. High · Two Back checks can pass on a later catalog update

**Ran both sequences with fresh and settled owners.** In `AppViewModelTest.kt:2090–2108,2166–2189`, open Akira chapters 1 and 2 as a series, then press Back. The scroll case also saves positions (9, 24) at the root and (1, 12) inside the series. Kotlin immediately expects one series container and the original root context key. In `AppViewModelLibraryTest.swift:327–336,359–372`, the entry waits already succeed on the quick issue list. The waits after Back at 333 and 369 allow another catalog publication to supply the expected result.

On the original inputs, immediately after Back the selection was empty but Swift still showed `[chapter-1, chapter-2]` and a `kavita:series:` key in both cases. The root returned when the startup catalog replaced the item list. With the same inputs and the initial catalog already published before tapping, both stayed wrong after the selection and Back tasks finished and after another progress refresh. A separate ten-second wait for **either** one row **or** the original key timed out. Letting the selection finish fully before Back restored both immediately in a control.

**Swift production bug.** `AppCore/AppReaderOpening.swift:45–57` opens the series and `AppCore/AppReaderCoordinator.swift:96–116` clears the key. `AppCore/AppLibraryStateRecomputeCoordinator.swift:74–82,112–119` can still have the root as its last fully computed state while displaying the quick series result. Returning to the root then cancels the pending computation and preserves the issue list. `AppCore/AppCatalogSnapshotMerge.swift:42–45` and `AppCore/AppUiState.swift:32–35` give a later catalog a new identity, forcing another computation. Keep the immediate Back checks and track this separately from the saved-series startup question. Waiting for the first tap to finish would remove the failing sequence.

Kotlin also preserves the current presentation when signatures match (`AppLibraryStateRecomputeCoordinator.kt:125–145,340–343`). Its test graph uses unconfined dispatchers (`AppViewModelTestSupport.kt:135–138`, `AppLibraryPendingRecompute.kt:56–75`). Whether Android production can exhibit the same race remains open.

### 2. Medium · The empty Kavita cache check can miss a wrong library

**Ran a wrong-account control.** `AppViewModelTest.kt:2813–2847` idles the main looper before checking that the UI and the reader's cache are both empty. `AppViewModelLibraryTest.swift:662–675,688–696` proceeds on `didRead` alone when unseeded. `ServerFakes.swift:301–305` sets it as the getter returns. The owner still has to process the result, including a possible main-actor update (`AppCore/StoredSessionObservation.swift:80–96`, Kotlin `RemoteSourceConnectionController.kt:88–101`).

I seeded Comics only for a previous reader and routed only the first lookup to that account, leaving the test's own read on the empty current account. In **44 of 50** runs both submitted checks passed. By the time the second read returned, the UI showed Comics in all 50. The ordinary empty fake returns the right data. This control demonstrates a false pass if the wrong list reaches the owner. Synchronize on completion of the owner's lookup handling before taking the UI snapshot, including the empty path.

### 3. Medium · The failed startup scan can pass between two refreshes

**Ran with the catalog replay delayed.** `AppStartupLibraryStateTest.kt:160–169,185–214` uses eager Main so startup refreshes settle before checking that the cached local book remains visible, known, idle and outside pending availability. `AppStartupLibraryStateTest.swift:80–89,107–115` accepts any failure followed by an idle state. Both the download snapshot and the catalog start scans (`AppCore/AppOwnerStartup.swift:86–90`, `AppCore/AppStatePublication.swift:66–74`, `AppCore/AppCatalogStateCoordinator.swift:95–106`, Kotlin `AppViewModel.kt:945–967` and `AppCatalogStateCoordinator.kt:154–159`).

With the same cached book and failing scan, I held the second cache load until the submitted predicate succeeded. All four checks passed after one failure. Releasing the catalog started scan two and `isRemoteItemLocalStateRefreshing` became true again. The same failure then settled correctly. I saw no early pass in 90 ungated iterations. The controlled order shows the test can clear the owner before the catalog refresh runs. Require the initial observed catalog to have been applied and its refresh to have settled. A fixed count of scans would be fragile because a newer job can cancel an older one.

### 4. Medium · Polling the cover getter skips the first result

**Ran a first-miss control.** `AppViewModelTest.kt:3167–3177` idles, checks the first Grid URL for Grimmory book 2, calls ensure, then checks again. `AppViewModelLibraryTest.swift:858–861` repeatedly calls the getter before the first assertion. This getter starts warmup and can promote a cached URI into the visible registry (`AppCore/RemoteCoverController.swift:68–85`, `RemoteCoverController.kt:68–87`).

I made the first cache read miss and subsequent reads return the submitted file. The first getter returned nil, which fails Kotlin's first equality. The Swift poll invoked it twice and both exact URL assertions passed. The ordinary fake has the file immediately. Wait on independent startup work if needed, then assert the first getter result directly.

## Coverage and shared support

| Kotlin suite | In file | In scope | Faithful | Weakened | Missing | Disabled | Extra |
|---|---:|---:|---:|---:|---:|---:|---:|
| AppViewModelTest | 87 | 46 | 42 | 4 | 0 | 0 | 0 |
| AppStartupLibraryStateTest | 4 | 4 | 3 | 1 | 0 | 0 | 0 |
| ReadableAccessResolverTest | 9 | 1 | 1 | 0 | 0 | 0 | 0 |
| RemoteSourceConnectivityStartupCoordinatorTest | 11 | 1 | 1 | 0 | 0 | 0 | 0 |
| **Total** | **111** | **52** | **47** | **5** | **0** | **0** | **0** |

I compared the inputs, actions and assertions case by case. A script confirmed the display names in order and the per-case assertion counts, 191 + 15 + 1 + 4 = 211. All five weaknesses concern when a check can pass. I found no dropped equality, count, negative assertion or split pair of adjacent Kotlin events. The other 59 Kotlin cases are outside the brief. The coder reported no disabled case or new production discrepancy.

- **Waits.** The poll fails after ten seconds (`ProgressFakes.swift:13–21`). The throwing completion marker still uses the same task-local lifetime at 36–48. In an immediate-read control, 15 of 18 owner cases passed without polling, including the simple filters and sorts. The two Back cases failed as above. Next initially still showed the first issue. Its bounded wait is justified by the asynchronous lookup in `AppCore/AppReaderCompletion.swift:15–38` versus the in-memory Kotlin lookup in `AppViewModelTestSupport.kt:270–271` and `AppReaderCoordinator.kt:333–359`. Selection and Next remain adjacent. I also repeated Next, deletion, fast sync, open-book refresh, automatic refresh and blocked duplicate sync 12 times each successfully.
- **Handoffs.** Removing the EPUB after the real Grimmory cache hit changed the decision from DownloadedRemoteFile to BlockedRemoteUnavailable for Grimmory. The real startup health checks left exactly zero Kavita library calls, zero Kavita refreshes, zero Grimmory refreshes and an empty state map (`RemoteSourceConnectivityStartupCoordinatorTest.kt:158–198`, `RemoteSourceConnectivityStartupIntegrationTest.swift:10–32`). Explicit retries produced one Kavita library call and one Grimmory refresh. The Kotlin zero-budget case has no fourth API counter assertion.
- **Recorder scope.** The new Kavita recorder implements only the default empty rejection set, as disclosed (`ServerFakes.swift:157–173`, `RemoteSourceConnectivityStartupCoordinatorTest.kt:298–324`). I ran the real check with `old-access` and saw one lookup and zero renewals. Kotlin's separately configured rejected-token case at 225–249 renews once. That configuration is unavailable here and belongs to the separate AppKavita suite. It does not weaken the requested zero-budget case.
- **Graph and cleanup.** The factory and 55 existing tests are unchanged. The former probe stubs have no remaining callers. All 50 new owner tests defer graph cleanup, including both owners in the delimiter case (`AppViewModelTestSupport.swift:29–39,205–209`). The two blocked startup scans release in defer. The resolver removes its unique temporary tree (`ReadableAccessResolverIntegrationTest.swift:17–25`). The graph uses in-memory stores and a nil sync-time suite. I found no new UserDefaults domain or iOS-only API.

## Verification and limits

I reviewed `git diff HEAD -- .`, all untracked files, the coder's report and the slice 43 reviews. `git diff --check HEAD -- .` passed silently. All runs used the filter below. The scratch runs included deliberate immediate-read failures and the ten-second Back timeout. The last control run passed 116 tests. After deleting the scratch file the submitted suite passed again. The only build warning I saw was ZIPFoundation's existing watchOS manifest deprecation.

```text
$ scripts/kit-test.sh --disable-automatic-resolution --filter AppIntegrationTests
✔ Test "download again marks the item downloaded while its first download is still listed" passed after 1.901 seconds.
✔ Suite AppViewModelRemoteDownloadsTest passed after 1.902 seconds.
✔ Test run with 107 tests in 6 suites passed after 1.902 seconds.
```

I did not run Robolectric, the full Swift package, a simulator or live servers. I did not measure race frequency on a device or re-review unchanged slice 43 cases individually. The wrong-account lookup and first cover miss were injected test controls. I observed neither failure in production.

**Plan recommendation.** Keep line 64 open for the five timing corrections. Track the stale series grid and scroll key separately in AppCore and verify the corresponding Android behavior. Leave the existing saved-series question open. Only `ios/reviews/app-integration-2.md` was added by this review.
