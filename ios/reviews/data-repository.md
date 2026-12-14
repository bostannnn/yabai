# Slice 7 review — DataRepository

Reviewed 2026-12-08 against all 14 Kotlin production files and all eight Kotlin test files. Read `AGENTS.md`, the plan's Decisions including the 2026-12-06 tolerance, the architecture rules, and `data-repository-swift.md`. Review used realistic catalog data; no exotic-input search. **One P2 cancellation defect and one P3 test-port gap. Acceptance should wait for the cancellation fix.**

## Findings

### P2 — Parent cancellation can return a successful catalog when the last detail requests complete normally

- **Swift:** `YabaiKit/Sources/DataRepository/RemoteCatalogSyncSupport.swift:170–195`, particularly the return at line 195. Cancellation is checked only before each child's transform (175 and 186); no check occurs when successful child results are consumed or returned. `StumpPartialCatalogFetchSupport.swift:60–89` uses this helper and returns the resulting catalog.
- **Kotlin:** `../data/repository/src/main/kotlin/com/example/unifiedreader/RemoteCatalogSyncSupport.kt:123–147`; `StumpPartialCatalogFetchSupport.kt:77–105`. Both detail fetchers execute inside `coroutineScope` and await their children with `awaitAll`. Parent cancellation cancels that scope; it cannot complete successfully even when its children finish normally.
- **Input:** Two series, `one` and `two`, concurrency 2 (default concurrency for the Stump variant). Wait until both detail operations have started, cancel the parent task, then let both operations return their successful results. The operations use continuations to model requests that finish their decoding/cache work without another cancellation-aware suspension. There is no queued third request whose initial cancellation check could mask the defect.
- **Kotlin result, derived from source and coroutine cancellation semantics:** cancellation escapes; no successful list/catalog is returned.
- **Swift result, executed:** the generic fetch returned `["one", "two"]`. The Stump fetch returned both `stump:item:one` and `stump:item:two` with `warning == nil`. Both `#expect(throws: CancellationError.self)` assertions failed. This allows a cancelled fetch to be consumed as a completed catalog.
- **Verification:** Temporary `ReviewScratchTests.cancelledParentWithSuccessfulChildren` and `cancelledStumpWithSuccessfulChildren`, run through the prescribed script. Both failed deterministically in the controlled interleaving. The existing `callerCancellation` test passes because its children suspend in `Task.sleep`, which itself throws on cancellation; it does not cover successful completion after cancellation.
- **Required correction:** enforce parent cancellation at the successful completion boundary of the bounded fetch, and retain a regression case in which the final in-flight operations return normally after cancellation. Explicitly thrown `CancellationError` is already rethrown correctly by the catches inspected here.

Reproduction sequence used in each scratch test:

```swift
// Each detail operation awaits a gate, then returns a normal successful result.
while await gate.started < 2 { await Task.yield() }
task.cancel()
await gate.release()
await #expect(throws: CancellationError.self) { try await task.value }
```

### P3 — The ported Stump partial-recovery test weakens the library-ID fixture

- **Swift:** `YabaiKit/Tests/DataRepositoryTests/StumpPartialCatalogFetchSupportTest.swift:14–17`. The `series` closure ignores its library ID and returns all three series for every argument.
- **Kotlin:** `../data/repository/src/test/kotlin/com/example/unifiedreader/StumpPartialCatalogFetchSupportTest.kt:48–55, 192–195`. The fixture is keyed by `"library-1"`; other IDs return an empty list.
- **Input:** Call the fixture with the local qualified ID `"stump:library:library-1"` instead of the remote ID `"library-1"`, as would happen if the production caller accidentally forwarded `library.id` instead of `library.remoteId`.
- **Kotlin fixture result:** `[]`, so the original test's expected four catalog item IDs would fail.
- **Swift fixture result:** all three configured series are returned, allowing the partial-recovery assertions to pass despite that wrong argument.
- **Verification:** Temporary `ReviewScratchTests.originalStumpFakeLookupWasWeakened` executed both the current Swift fixture behavior and a translation of the Kotlin keyed lookup. Correct IDs returned the same three series; the qualified ID returned three versus zero. The scratch test passed. Kotlin itself was not executed.
- **Scope:** This is a fidelity gap in one of the 31 ported tests, not a demonstrated production forwarding bug. The additional `RepositoryCatalogTests.stumpEmptyAndComplete` checks actual library arguments (`["2", "1"]`) and provides separate coverage, hence P3. Restore the original keyed lookup or assert the expected library ID in the original test's closure.

## Kotlin test audit

All **31 test names and cases are present**. No entire test is missing or skipped. Classification: **27 faithful without assertion omissions, 3 faithful with the documented platform-only cancellation-message omission, 1 weakened fixture** (P3 above). Thus 30 behaviorally faithful ports, including the three platform adaptations; one weakened port; zero missing.

| Kotlin file → same-named Swift file | Kotlin tests | Faithful, unchanged assertions | Platform-adapted | Weakened | Missing |
|---|---:|---:|---:|---:|---:|
| ApplyReadStatusChangeUseCaseTest | 4 | 4 | 0 | 0 | 0 |
| FlushPendingRemoteArtifactsUseCaseTest | 4 | 3 | 1 | 0 | 0 |
| KeepUploadsOnDeviceUseCaseTest | 1 | 1 | 0 | 0 | 0 |
| RemoteCatalogRefreshTest | 7 | 7 | 0 | 0 | 0 |
| RemoteCatalogSyncSupportTest | 5 | 5 | 0 | 0 | 0 |
| RemoteProgressSyncPolicyTest | 7 | 7 | 0 | 0 | 0 |
| SourceProgressSyncRegistryTest | 2 | 0 | 2 | 0 | 0 |
| StumpPartialCatalogFetchSupportTest | 1 | 0 | 0 | 1 | 0 |
| **Total** | **31** | **27** | **3** | **1** | **0** |

The three adaptations are `sync item rethrows cancellation`, `push pending progress rethrows cancellation`, and `rethrows journal cancellation`. Kotlin constructs `CancellationException("cancelled")` and checks its message; Swift constructs `CancellationError()` and checks its thrown type. Standard Swift `CancellationError` has no message payload. These three message assertions are omitted, not silently counted as identical assertions. The cancellation cases themselves are retained and passed.

Per-case comparison of inputs and assertions:

- **ApplyReadStatusChangeUseCaseTest (4):** mark-as-read dirty progress, unread dirty reset, comic reader-position clearing, unread retry. Preserves `Dune`/`One Piece` item fields, initial timestamps and percent values, all four reader preferences, the exact remaining preference map, single journal-call cardinality, floating tolerance, and the 23–25 hour undo window.
- **FlushPendingRemoteArtifactsUseCaseTest (4):** data-specific progress failure still pushes journal artifacts; source-level failure blocks them; requested journal-artifact set is forwarded; journal cancellation escapes. Preserves both failure messages, single-failure cardinality, full invocation lists and artifact sets. Only the cancellation-message assertion is adapted.
- **KeepUploadsOnDeviceUseCaseTest (1):** gone book's uploads become local-only while unrelated uploads remain dirty. Same two progress snapshots, journal entries and reading sessions, retained `0.4` progress, and exact journal/session state maps.
- **RemoteCatalogRefreshTest (7):** identical rows return nil; new/changed books and removals; library-only change; no-change refresh writes nothing; new-book refresh writes only the new row; missing stored rows trigger replacement; explicit sync replaces without reading stored rows. Preserves reversed input order, all book metadata, the 60-repeat description, page count 300, timestamp differences, exact upsert order, removed IDs, `.single()` cardinality, push arguments and call counts.
- **RemoteCatalogSyncSupportTest (5):** stale cleanup/progress application/push; missing-remote clear rules; ordered series flattening; empty series; first/threshold/final progress reporting. Same catalog/progress inputs, saved page-count check, timestamp 200, source/session/format counts, message ordering, six flattened entries in order, and atomic counter assertions.
- **RemoteProgressSyncPolicyTest (7):** refined local position; pending-save clock tolerance; missing remote by default; requested clean-local clear; disabled dirty-local override; older remote; newer remote. All timestamps, states, pages, percentages, predicates, both branches of the refinement case, and the full final `ApplyRemote` decision are retained.
- **SourceProgressSyncRegistryTest (2):** both cancellation cases retain the same source/item and thrown-cancellation assertion, subject to the message adaptation above.
- **StumpPartialCatalogFetchSupportTest (1):** all four output IDs remain an ordered list; reset suppression, failed/incomplete/preserved counts, exact GraphQL path message, and nil preserved progress are checked. Series-detail and cached-item inputs match. The library lookup fixture is weakened as described in P3.

The 26 added tests (10 behavior, 9 catalog, 7 concurrency) were also read and run. They supplement the original cases; they do not erase the original-test fidelity gap. No permanent tests were added in this review. Three temporary scratch tests were created, run, and deleted.

## Production comparison and dependencies

All public functions and their branches in the 14 specified files were compared against Kotlin; none of those files was left out:

| Kotlin file / Swift counterpart | Checked |
|---|---|
| ApplyReadStatusChangeUseCase | Support gate, save-before-journal order, shared timestamp, dirty/reset flags, reader-position clear, 24-hour undo, journal failure propagation |
| RemoteProgressSyncPolicy | Refinement precedence, nil remote/local branches, missing timestamp, strict newer-than comparison, two-minute tolerance, all decision applications and locator fields |
| SourceProgressSync | Default source matching and required methods |
| SourceProgressSyncRegistry | First match, no-binding success, both overloads, binding/failure order, returned versus thrown failures, dependent-artifact block, cancellation rethrow |
| SyncItemProgressUseCase | Availability and registry delegation |
| FlushPendingSourceProgressUseCase | Complete input/result forwarding |
| RemoteArtifactSync | Local filtering, early exits, first-seen source order, progress-first calls, failure tagging/blocking, requested artifact order, capability union, per-source journal errors |
| KeepUploadsOnDeviceUseCase | Progress iteration order, DIRTY/FAILED filtering, compare-and-replace result ignored as in Kotlin, source enum order, journal-before-session calls and LOCAL_ONLY state |
| RemoteCatalogRefreshPlan | Last stored duplicate wins without moving its key, full row comparison excluding write time, incoming upsert order, stored removal order, library sorting, nil plan |
| RemoteCatalogWriter | Data fields/defaults, genuine default reads, required writes and default-argument forwarding |
| RemoteCatalogSyncSupport | Full versus delta branch, stale clearing order, sync-group forwarding, progress predicates, dirty push, first-seen format counts, fetch ordering/bound, progress counts and failure propagation; P2 above |
| StumpPartialCatalogFetchSupport | Library request order, nil remote IDs, empty path, complete/incomplete detail handling, ordinary failures, fatal unauthorized/cancellation, fetched-ID exclusion, cached-item order, warning selection; shared P2 above |
| data/repository/JournalEntrySaveUseCase | First matching journal pusher, default artifact, nil-binding result, exact save forwarding without trimming or rating changes |
| data/repository/LibraryRepository | Exact sample catalog, synchronous reads, independent current-value subscriptions and flow implementation |

Additional conclusions from source comparison and the executed tests:

- Bounded detail fetching returns input order after out-of-order completion. The tests force the first input to finish last and measure maxima of 3 for the generic helper and 6 for Stump. Flattening and first failure/GraphQL warning selection retain input order.
- Serial progress thresholds and Float expressions match Kotlin. Concurrent callbacks are not promised to be monotonic: Kotlin also separates counter increment, reported-count read/store and callback delivery. No new monotonicity requirement was imposed.
- An ordinary child failure cancels suspended siblings; explicit `CancellationError` and `StumpUnauthorizedException` escape. Ordinary Stump detail failures recover cached rows, GraphQL incomplete results suppress explicit unread resets, and series-list/cache-read failures abort. The uncovered distinction is parent cancellation without a child error (P2).
- Ordered model collections retain externally observable insertion order. Native sets/dictionaries in the production port are used for membership or indexed result reconstruction, not unordered result/call traversal. The subscriber dictionary's traversal does not define catalog ordering.
- `DataRepository` has exactly the three kit dependencies **CoreModel, CoreDatabase, DataStump**, matching the Kotlin module. Foundation and Synchronization imports are system modules. No dependency was fetched or added by this review.
- The pre-existing diff makes only `CoreModel.textLess` public; its implementation is unchanged. No CoreDatabase or DataStump declaration changes were present. The Package.swift diff adds only the DataRepository product, target and test target. No forbidden trapping constructs, unchecked Sendable declarations or detached tasks were found in the target.

## Verification commands and results

Read-only inspection used `cat`, `sed`, `grep`, `find`, scoped Python reads, and `git diff/status`; `rg` is unavailable. Test-name comparison found all 31 original display names in the eight matching Swift files. `git diff --check` completed without output.

Every test invocation used the requested command, with output redirected to a local log:

```sh
scripts/kit-test.sh --disable-automatic-resolution --filter DataRepositoryTests
```

1. Baseline, exit 0 (`/tmp/data-repository-review-baseline.log`):

```text
✔ Suite RepositoryConcurrencyTests passed after 0.004 seconds.
✔ Test run with 57 tests in 11 suites passed after 0.004 seconds.
```

2. With three scratch tests, exit 1 (`/tmp/data-repository-review-scratch.log`). The fixture probe passed; both cancellation probes failed as reported above:

```text
✘ Suite ReviewScratchTests failed after 0.003 seconds with 2 issues.
✘ Test run with 60 tests in 12 suites failed after 0.004 seconds with 2 issues.
Note: Some test targets reported failures:
  - DataRepositoryTests (Swift Testing)
```

3. After deleting the scratch file, exit 0 (`/tmp/data-repository-review-final.log`):

```text
✔ Test "caller cancellation cancels all in-flight fetches" passed after 0.001 seconds.
✔ Test "Stump unauthorized and cancellation fail the entire fetch and cancel siblings" passed after 0.001 seconds.
✔ Suite RepositoryConcurrencyTests passed after 0.003 seconds.
✔ Test run with 57 tests in 11 suites passed after 0.003 seconds.
```

The final green suite is the unchanged submitted suite; it does not resolve P2.

## Limits, changes, and handoff

- No Kotlin execution or Kotlin-generated fixtures: this is the Android library slice with no Android SDK available. Kotlin outcomes above are source-derived; scratch execution was Swift only.
- No live server, transport integration, app, simulator, device, signing, or Keychain work. Only DataRepository tests were run in this review; the coder's full-kit run was not repeated.
- Concurrency was checked through controlled interleavings and the existing tests, not exhaustive scheduler stress. No additional Unicode/calendar edge search. Individual dependency failure sites with no catches were read but not all independently fault-injected.
- **Only lasting project change by this review:** `ios/reviews/data-repository.md`. Temporary `YabaiKit/Tests/DataRepositoryTests/ReviewScratchTests.swift` was removed. Submitted sources, tests, coder report and pre-existing Package.swift/CoreModel changes were left intact. No commits, branches, pushes, Android edits or plan edits.
- **What IOS_PORT_PLAN.md should now say:** slice 7 implementation reviewed; 14 production files covered; 31 original tests present, comprising 27 exact ports, three documented cancellation-message adaptations and one weakened Stump fixture; 26 added tests; final submitted suite 57 passing. Acceptance pending the P2 parent-cancellation fix and regression tests; restore the P3 keyed fixture. Dependencies and visibility-only change verified. No Kotlin fixtures. Shared server access and catalog repositories from `app` remain outside this slice.
- No product decision is needed for either finding. No further Kotlin-behavior deviation was demonstrated within the reviewed scope.
