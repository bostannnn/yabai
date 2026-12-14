# Slice 30 review — AppCore app state

## Findings

No P1, P2 or P3 findings. I found no concrete Kotlin/Swift result difference within the requested scope on ordinary data or the reachable edge cases checked.

## Test fidelity

The three Kotlin files contain 12 tests. The requested scope includes 9 complete tests and the `orderedRemoteConnections()` assertions of 2 more.

| Kotlin file | Faithfully ported within scope | Weakened | Missing within scope |
| --- | ---: | ---: | ---: |
| `RemoteItemScopeIdsTest.kt` | 2 | 0 | 0 |
| `AppToastsTest.kt` | 4 | 0 | 0 |
| `AppConnectionStateTest.kt` | 3 complete + 2 scoped subsets | 0 | 0 |
| Total | 11 | 0 | 0 |

Connection reference-identity assertions become value equality for the approved struct representation. Scope-set identity assertions use cache-entry identity and computation counts for the approved content-equality cache. The Kotlin scope tests' sample items match the shared Kotlin helper. The toast replacement test exercises the existing `AppToastState`, including its dismissal callback.

The remaining assertions in connection tests 4 and 5, and all of test 6 (`new list destinations retain order and wording regardless of input order`), are deliberately deferred by the brief; they are not missing tests for this slice.

The slice adds 20 tests: 8 state/selection, 7 scope/refresh/cache, 3 pending-sync, and 2 toast tests. I checked their assertions against the Kotlin implementation. The equal-array cache-hit assertion checks the explicitly approved Swift adaptation. Total contributed by this slice: 31 tests.

Three additional reviewer scratch tests passed, then were deleted:

- Refresh truth table: 24 combinations of global knowledge, matching/nonmatching item and availability scopes, and empty/full/partial library knowledge. Matching sets used reversed insertion order; the full resulting state was compared, including preserved fields.
- Explicit empty scope arguments remain empty rather than triggering defaults.
- All five download outcomes with both `isError` values: message, icon, action label, callback presence and invocation; separate Undo and dismissal callbacks for removal.

These expectations were derived from the Kotlin source; I did not execute Kotlin.

## Coverage and boundaries

| Kotlin source | Reviewed Swift counterparts and behavior |
| --- | --- |
| `AppUiState.kt`, full | `AppUiState.swift`, `AppUiStateSelection.swift`, `AppCatalogSnapshot.swift`, `AppReaderState.swift`, `AppRemoteItemLocalState.swift`, `RemoteItemScopeIds.swift`: all declarations, 51 state fields/defaults/assignments/equality, selection and shelf getters, both series-title forms, both local-state updates, scope membership/order, lazy cache and eviction. |
| `AppConnectionState.kt`, full | `AppConnectionState.swift`: missing-entry defaults, one-source replacement, Local no-op, enum-order remote lookup. |
| `AppToasts.kt`, full | `AppToasts.swift`: all seven factories, texts, icons and callback/action conditions. |
| `AppProgressSyncNoticeController.kt:7–15` | `AppProgressSyncNotice.swift`: notice fields and defaults. |
| `AppPendingRemoteSync.kt:16–92` | `AppPendingRemoteSync.swift`: all five value types, defaults, seven-part stored sort key, group/summary counts, `hasPending`, ordered deduplicated gone IDs. |

The pending-item sort-key inputs are immutable in Swift; constructing a replacement recomputes the key. No stale-key result was found. Other approved adaptations include mutable value structs, the content-equality cache, the caseless toast namespace, public catalog snapshot and four dependency additions. `.system` is the existing Swift counterpart of Kotlin's `SystemDynamic`.

`git status --porcelain` and `git diff HEAD` showed implementation changes only in `Sources/AppCore`, `Tests/AppCoreTests` and the AppCore dependency line of `YabaiKit/Package.swift`. The supplied `reviews/app-state-swift.md` was also already untracked. No Android, signing, app-shell or other target source changes were present. No Stump-specific code, new third-party dependencies, server-specific AppCore implementation, detached work or forbidden trapping/concurrency constructs were added.

The source-neutral helpers reuse CoreModel's literal string and ordered collection implementations. I checked the relevant imported helpers rather than treating their names as evidence of parity.

## Commands and results

`scripts/kit-test.sh --filter AppCoreTests` exited 0:

```text
✔ Test "clear item wins when it lands during session merge" passed after 0.046 seconds.
✔ Suite RoomReaderSessionStoreTest passed after 0.046 seconds.
✔ Test "Added: startup seeding deduplicates IDs and uses 900-bind chunks" passed after 0.049 seconds.
✔ Suite ReaderPersistenceAddedTest passed after 0.050 seconds.
✔ Test run with 134 tests in 18 suites passed after 0.050 seconds.
```

`scripts/kit-test.sh --filter AppStateReviewScratchTest` exited 0:

```text
✔ Test toastOutcomeAndCallbackTable() passed after 0.001 seconds.
✔ Test explicitEmptyScopesRemainEmpty() passed after 0.001 seconds.
✔ Test refreshTruthTableAndSetOrder() passed after 0.004 seconds.
✔ Suite AppStateReviewScratchTest passed after 0.004 seconds.
✔ Test run with 3 tests in 1 suite passed after 0.004 seconds.
```

Both builds printed the existing ZIPFoundation manifest warning about deprecated `.watchOS(.v4)`.

A read-only field audit printed `51 Kotlin state fields matched in Swift declaration order, assignments and equality`. The five Swift test files contained 9, 6, 5, 8 and 3 tests respectively. `git diff --check` exited 0 with no output.

## Not checked

- Kotlin execution and generated JSON parity fixtures; this review compares source and Swift runtime results.
- Pending-summary construction/update functions and the progress-notice controller, intentionally assigned to later slices.
- Deferred connection/list-adapter assertions described above.
- Full package tests, simulator/device behavior, UI rendering and production integration. This slice introduces no iOS-only API.
- Exotic-input searches or performance benchmarking of the approved content-equality cache.

## Files changed and port-plan recommendation

This review created only `ios/reviews/app-state.md`. The temporary `AppStateReviewScratchTest.swift` was removed; implementation files were not edited.

`../IOS_PORT_PLAN.md` can mark queue line 30 reviewed with no findings, recording 11 scoped Kotlin tests ported (9 complete and 2 subsets), 20 added tests and 134 AppCore tests passing on macOS. Include `AppConnectionState.kt` in the post-refactor scope and the approved dependency additions. Keep the pending-sync functions and notice controller deferred and device parity unchecked. I did not edit the plan. No open behavior questions were identified.
