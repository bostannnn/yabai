# Slice 34 review — pending progress and journal uploads

## Findings

### P2 · An explicit background flush can pick up a later reader exit and push twice

**Reproduced in Swift twice. Kotlin result by inspection.** This requires a journal that emits its first value synchronously and a direct call on the main-immediate scope. The Android test repositories supply exactly such flows in `AppPendingProgressFlushCoordinatorTest.kt:1120–1121,1140–1143` via `JournalModels.kt:327`. The Swift counterpart uses a current-value snapshot in `PendingSyncTestSupport.swift:88–90`.

Open an online Grimmory EPUB with dirty CFI `epubcfi(/6/18!/4/2:42)`, progress 0.995 and a pending reading session. Call the ordinary background flush, close the lease and call the leaving-reader flush in the same main-thread turn. The recording pushers leave both records pending.

- **Kotlin** — In `AppPendingProgressFlushCoordinator.kt:131–148`, `first()` on `flowOf(snapshot)` does not suspend. The background call sees the open lease, excludes the book and finishes. Only the exit call pushes. Expected one progress call and one journal call.
- **Swift** — `AppPendingProgressFlushCoordinator.swift:104–110,119–125,210–216` takes progress synchronously but starts journal collection in a new task. Both calls reach the main-actor hold check after the lease closes. Observed **two progress and two journal calls**. Explicit flushes bypass eligibility, so the first reservation cannot prevent the second push.

A second scratch test used an online Kavita comic at page 4 and a gated pusher. Immediately after the explicit call returned, the same key was still eligible in Swift. Kotlin records the attempt before reaching the blocked pusher at lines 146–147. Swift suppressed it after the job ran. The added test at `AppPendingSyncAddedTest.swift:187–195` only checks the progress sample.

Preserve the synchronous first pass when the journal has an immediately available value. Keep the hold check **after** the first journal value for genuinely suspending repositories. Android's Room implementation combines three DAO flows (`JournalStore.kt:60–70`). I did not establish a duplicate against Room or a live server.

### P2 · The test harness can declare a push absent while it is starting

**Reproduced with a negative control.** `AppProgressSyncStartupRetryCoordinatorTest.kt:62–87` drains runnable jobs with `runCurrent()` before checking that only the blocked startup push has started. In `AppProgressSyncStartupRetryCoordinatorTest.swift:14–21`, `PendingSyncTestHarness.swift:108–115` returns as soon as the summary arrives when `push` is false. The coordinator publishes that summary at `AppPendingProgressFlushCoordinator.swift:84–90`, before eligibility and the asynchronous push at lines 91–97. The pusher records the call at `PendingSyncTestSupport.swift:112–116`.

I kept the same online Kavita page-4 item, blocked startup pusher, clock and observer, deliberately giving startup a separate policy so the observer would duplicate the push. Kotlin's drained scheduler would show two invocations and fail the one-call assertion. Swift still showed one at the assertion in **45 of 50** trials. Waiting for the second call confirmed two in all 50. This demonstrates a false pass in the test. The actual shared-policy setup passed.

Use a completion signal for the observer's decision on each generation, including the no-push branch, or a scheduler that drains runnable work. Waiting for an initial summary or adding more yields cannot establish absence.

## Test accounting

All 34 Kotlin display names matched in order, and all 34 Swift tests ran. All expected values are represented. I count a negative assertion made without Kotlin's scheduling guarantee as weakened, even where a later positive assertion gives partial protection.

| Test file stem | Faithful including mechanism adaptations | Weakened | Missing |
|---|---:|---:|---:|
| AppPendingProgressFlushCoordinatorTest | 12 | 8 | 0 |
| AppPendingRemoteSyncTest | 4 | 0 | 0 |
| AppProgressSyncNoticeControllerTest | 4 | 0 | 0 |
| AppProgressSyncStartupRetryCoordinatorTest | 1 | 1 | 0 |
| AppRemoteArtifactAutoFlushPolicyTest | 4 | 0 | 0 |
| **Total** | **25** | **9** | **0** |

The eight coordinator checks below use the same early return as the startup test. I traced these callers by inspection and ran the shared helper with a push enabled by the inputs. In the last run it returned before the first invocation in 34 of 50 trials. I did not inject individual faults into each test.

| Negative checkpoint | Kotlin lines | Swift lines |
|---|---|---|
| Catalog unavailable | 74–76 | 15–16 |
| End still open | 121–124 | 31–32 |
| Unknown source | 254–260 | 66–69 |
| Offline source | 395–400 | 100–102 |
| Offline queue with three artifacts | 455–464 | 115–122 |
| Marked failed, no second automatic push | 631–639 | 158–163 |
| Changed page inside throttle | 693–696 | 173–174 |
| Reconnect inside failure backoff | 759–763 | 189–190 |

The catalog case also passes a live catalog provider (`PendingSyncTestHarness.swift:85`) where Kotlin line 69 always returns an empty list. The implementation correctly ignores the provider. A scratch run with an empty provider and a populated repository still pushed.

The other adaptations preserve their assertions. Task joins cover explicit completion, a gate replaces the deferred, timeout and localized errors preserve classification and text, and enum order preserves the gone-artifact comparison. No test needed concrete server code or deferral to line 43.

All **13 additions** assert observable behavior. Their no-push checkpoints share the timing limitation above. The journal-only case checks an unlabelled two-capability failure, then explicitly supplies a journal label for the notice assertion (`AppPendingSyncAddedTest.swift:236–242`). It does not establish that the real failure carries that label.

## Other checks

- **Observation and policy.** Scratch tests covered the 1,499/1,500 ms reset, latest page and session, catalog metadata versus resolvable IDs, and a held EPUB alongside an eligible comic before hydration. Closing the lease released the EPUB and its session. Item keys contribute to a per-source fingerprint. A second item on that source waits until 15,000 ms, an unchanged success stays suppressed, and a failed source becomes eligible at 60,000 ms. No deadline alone triggers a push.
- **Summary and reporting.** Checked queued and failed totals, source order, first failure and artifact per source, summary before push and attempt before failure callback. Queued offline artifacts preserved an existing notice. An unreachable probe showed the source message without retry. A stale dismissal left the newer notice intact. Startup takes the first catalog with both hydration flags true, once per invocation. Rehydrating after completion produced no second callback.
- **Cancellation.** The two pending-push catches need the December 12 HTTP cancellation rule. Previously a thrown `URLError(.cancelled)` became a failure. The edits are confined to the requested paths. They go beyond the minimum catch change. At `SourceProgressSyncRegistry.kt:44–56` and `RemoteArtifactSync.kt:74–90`, Kotlin propagates thrown cancellation but accumulates returned failure lists. Swift at `SourceProgressSyncRegistry.swift:60–69` and `RemoteArtifactSync.swift:80–93` also checks task cancellation after return and promotes cancellation inside a result list to a throw. Scratch pushers returning that error stopped the next source in both paths. This changes previous repository behavior for cancellation values and is consistent with the brief's no-report requirement. A thrown ordinary timeout still blocked dependent artifacts. Automatic and startup journal cancellation left progress dirty, connectivity online and the pre-record in place, with no attempt or failure callback. No existing repository test changed or failed.
- **Scope and boundaries, inspected.** All seven requested Kotlin files were compared, including keys, summary builder, policy, observer split, coordinator, startup, notices and failure filtering. Clock and delay defaults are injectable. No real sleeps in the slice tests, mutex spanning an await, server-specific AppCore code, Stump addition, manifest edit or other target change found.

## Verification and limits

Only `reviews/app-pending-sync.md` remains from this review. Deleted both scratch files before the target runs. Kotlin results come from source inspection. I did not run Android, the full Swift suite, a simulator, production persistence or live networking. The cached ZIPFoundation manifest emitted its watchOS v4 warning. No changed-target warnings appeared.

```text
scripts/kit-test.sh --disable-automatic-resolution --filter Slice34Review
✔ Test run with 3 tests in 1 suite passed after 0.011 seconds.
✘ Test run with 10 tests in 1 suite failed after 0.110 seconds with 3 issues.

scripts/kit-test.sh --disable-automatic-resolution --filter AppCoreTests
✔ Test "progress changes do not rebuild catalog snapshots" passed after 0.512 seconds.
✔ Suite ObserveAppCatalogSnapshotsUseCaseTest passed after 0.516 seconds.
✔ Test run with 349 tests in 54 suites passed after 0.517 seconds.

scripts/kit-test.sh --disable-automatic-resolution --filter DataRepositoryTests
✔ Test "room remote catalog repository chunks large source catalog delta deletes" passed after 0.323 seconds.
✔ Suite RemoteCatalogRepositoriesTest passed after 0.325 seconds.
✔ Test run with 157 tests in 25 suites passed after 0.325 seconds.
```

The three scratch issues were the two duplicate call counts and the immediate eligibility check. `git diff --check` was clean.

**Suggested plan status** — Keep line 34 in review pending the immediate-journal ordering fix and deterministic no-push checks. No plan or design-system file was edited.
