# Slice 7 — DataRepository Swift port

Implemented the Android `data:repository` module in `DataRepository`. All 14 Kotlin source files (1,113 lines) have same-named Swift counterparts. All 31 Kotlin tests are represented, with 26 additional tests. The full `scripts/kit-test.sh --disable-automatic-resolution` run exited 0.

This is the coder's report, not an independent review. No code from Android `app` was ported; queue lines 22 and 23 remain open.

## 1. Files created or changed

Created in `YabaiKit/Sources/DataRepository/` (each maps to the `.kt` file with the same basename):

- `ApplyReadStatusChangeUseCase.swift`
- `FlushPendingSourceProgressUseCase.swift`
- `JournalEntrySaveUseCase.swift`
- `KeepUploadsOnDeviceUseCase.swift`
- `LibraryRepository.swift`
- `RemoteArtifactSync.swift`
- `RemoteCatalogRefreshPlan.swift`
- `RemoteCatalogSyncSupport.swift`
- `RemoteCatalogWriter.swift`
- `RemoteProgressSyncPolicy.swift`
- `SourceProgressSync.swift`
- `SourceProgressSyncRegistry.swift`
- `StumpPartialCatalogFetchSupport.swift`
- `SyncItemProgressUseCase.swift`

Created in `YabaiKit/Tests/DataRepositoryTests/`:

- Eight files matching the Kotlin test basenames, listed in the test table below.
- `RepositoryBehaviorTests.swift` (10 added tests).
- `RepositoryCatalogTests.swift` (9 added tests).
- `RepositoryConcurrencyTests.swift` (7 added tests).
- `TestSupport.swift` (thread-safe test fakes, confined to this test target).

Other changes:

- `YabaiKit/Package.swift`: exactly three added lines, for the library product, target, and test target. Target dependencies are exactly `CoreModel`, `CoreDatabase`, `DataStump`. Existing lines and indentation are unchanged.
- `YabaiKit/Sources/CoreModel/CoreModel.swift`: **only `textLess(_:_:)` made public**, with its implementation unchanged, for Kotlin UTF-16 library-ID sorting. This is the entire list of newly public existing declarations. No `CoreDatabase` or `DataStump` changes, and no existing tests changed.
- This report: `reviews/data-repository-swift.md`.

Nothing outside `ios/` was changed. No dependencies were fetched or added, and no commits, branches, signing changes, or pushes were made.

## 2. Kotlin coverage and ownership

Read `AGENTS.md`, the plan's Decisions and app split, `ARCHITECTURE_RULES.md`, the module's Gradle dependencies, all 14 production files and all eight test files before implementation. The two Kotlin packages become one Swift module. `RemoteArtifactSync.kt` retains its filename although its package is `data.repository`.

Every production file is covered; none is omitted. Shared server access, credentials, Keychain storage, and the catalog repositories from `app` are deliberately outside this slice.

Reused `ReadableItem`, `Library`, `ReadingProgress`, `SourceType`, `ProgressSyncStore`, `JournalRepository`, `JournalProgressInput`, `ModelFlow`, model copy helpers, ordered enum/string collections, UTF-16 helpers, database entities and `toEntity` mappers, and the existing `StumpApi`/DTO/error types. The Stump detail recovery uses the same bounded fetching helper as the generic series fetch: their concurrency, counts, fractions, and messages are identical in Kotlin; recovery-specific error handling remains in its Stump file.

## 3. Tests

| Kotlin test file → same-named Swift file | Kotlin tests | Swift ports | Skipped |
|---|---:|---:|---:|
| `ApplyReadStatusChangeUseCaseTest` | 4 | 4 | 0 |
| `FlushPendingRemoteArtifactsUseCaseTest` | 4 | 4 | 0 |
| `KeepUploadsOnDeviceUseCaseTest` | 1 | 1 | 0 |
| `RemoteCatalogRefreshTest` | 7 | 7 | 0 |
| `RemoteCatalogSyncSupportTest` | 5 | 5 | 0 |
| `RemoteProgressSyncPolicyTest` | 7 | 7 | 0 |
| `SourceProgressSyncRegistryTest` | 2 | 2 | 0 |
| `StumpPartialCatalogFetchSupportTest` | 1 | 1 | 0 |
| **Total** | **31** | **31** | **0** |

The original test names are retained as Swift Testing display names. Inputs and assertions were ported, including order, metadata, long descriptions, page counts, timestamp comparisons, `.single()` cardinality assertions, failure text, and the unread reset's 23–25 hour window. Three tests require one platform adaptation: Swift `CancellationError` carries no custom message, so the two registry cancellation tests and the journal cancellation test assert the thrown type instead of also asserting Kotlin's `"cancelled"` message. No cancellation case is skipped or converted into a returned failure.

There are no generated Kotlin fixtures in this slice, as specified by the brief. Kotlin/Gradle tests were not run: this is an Android library module and the Mac lacks the Android SDK. Evidence is the ported Swift tests and the added behavioral tests, not independently executed Kotlin output.

### Added tests (26)

`RepositoryConcurrencyTests`:

- `boundedFetchOrderAndLimit`: deterministic barriers force later inputs to finish before input 0; flattening retains input order; measured maximum in-flight count is exactly the configured 3.
- `exactProgressCounts`: serial threshold reports are exactly 0, 1, 3, 5, 7, 9, 10; fractions use the same `Float` arithmetic.
- `failureCancelsSiblings`: first ordinary child failure escapes and cancels both in-flight siblings; queued work does not start in this controlled case.
- `callerCancellation`: cancelling the caller cancels all in-flight operations and throws `CancellationError`.
- `stumpOrderAndLimit`: the Stump bound is exactly 6; results, first failure and first GraphQL message follow series input order despite reversed completion.
- `stumpFatalErrors`: both unauthorized and cancellation errors abort the Stump fetch, cancel siblings and prevent cache reads.
- `invalidArguments`: nonpositive permits and zero progress steps throw distinct errors rather than trap; Kotlin early-return order and negative-step behavior are retained.

`RepositoryBehaviorTests`:

- `registryDispatchAndFailures`: first supporting binding, default source matching, both pending-progress overloads, complete input forwarding, binding/failure order, returned vs thrown errors, success and no-binding paths, `SyncItemProgressUseCase`.
- `artifactOrderingAndCapabilities`: source first-seen order, requested artifact order, capability union across bindings, local filtering, and single/multiple-artifact failure tags.
- `artifactEarlyExits`: empty input, local-only input, empty artifacts, unsupported capabilities, and progress-only requests.
- `artifactThrownErrorsAndExistingTags`: preserve preexisting artifact tags, catch ordinary journal errors, propagate progress cancellation.
- `journalRegistryAndSave`: first journal binding, no binding, default supported artifacts, propagated cancellation, returned errors, and exact save forwarding without trimming or rating clamping.
- `readStatusUnsupportedAndErrors`: unsupported Stump action and journal errors after the local save for both read and unread.
- `keepUploadsOrderAndStates`: empty input, first-seen progress order, source enum order, DIRTY/FAILED only, retained values, and propagated cancellation.
- `progressPolicyBoundaries`: absent/equal timestamps, no local/remote, explicit reset override, tolerance for all sync states, full locator fields, all decision application branches.
- `sampleCatalogAndFlow`: exact initial catalog and independent subscriptions through both repository protocols.
- `stateFlowChangesAndCancellation`: current value first, equality deduplication, latest-value conflation, later subscriptions, and collection cancellation. Sample catalog has no public mutation operation in Kotlin or Swift; changes are tested on its internal state-flow implementation.

`RepositoryCatalogTests`:

- `refreshRowComparisonAndOrder`: full descriptions, case-sensitive rows, new/changed item order, removed ID insertion order, duplicate stored IDs using the last row, library reordering, and lexical sorting.
- `literalIdentityAndValueTypes`: one focused UTF-16 string-key guard, data-value equality/hash behavior, class-error identity, default collections and warnings, capabilities, result types.
- `finalizeFullOrdering`: deduplicated stale clearing before replacement, exact progress phases, sync groups, mapped rows, first-seen format count order, session and push failures.
- `finalizeDeltaOrderingAndRefinement`: removal after delta write, forwarded local refinement predicate, and nil-store early returns.
- `writerDefaults`: protocol default reads, overridden sync-group reads, and default-argument replacement overload dispatch.
- `finalizeFailures`: cancellation from stored-row lookup and dirty-progress push escapes.
- `stumpEmptyAndComplete`: library request order, missing remote ID, empty messages/fractions, no unnecessary cache reads, and preserved complete-series reset flags.
- `stumpPreservationAndWarnings`: fetched-ID exclusion, unrelated/nil-series exclusion, cache order, absent error messages, incomplete result without GraphQL errors, and preserved progress/reset defaults.
- `stumpOuterErrors`: series-list and cache-read errors propagate rather than being treated as recoverable series-detail failures.

### Public API coverage

Each row includes construction of the listed concrete types. Protocol requirements are exercised through conforming fakes and/or the provided implementation. Generated property accessors and conditional conformances are grouped with their value type.

| Public type / function | Tests |
|---|---|
| `ReadStatusChangeResult`, `ApplyReadStatusChangeUseCase.init`, `callAsFunction` | All four `ApplyReadStatusChangeUseCaseTest` tests; `readStatusUnsupportedAndErrors` |
| `FlushPendingSourceProgressUseCase.init`, `callAsFunction` | All four `FlushPendingRemoteArtifactsUseCaseTest` tests; `artifactOrderingAndCapabilities`, `artifactEarlyExits` |
| `SyncItemProgressUseCase.init`, `hasSyncFor`, `callAsFunction` | `registryDispatchAndFailures` |
| `SourceProgressSync.sourceType`, `supports`, `syncItem`, `pushPendingProgress` | Both `SourceProgressSyncRegistryTest` tests; `registryDispatchAndFailures` (including default `supports`) |
| `SourceProgressSyncFailure` | Artifact tests; `registryDispatchAndFailures`, `literalIdentityAndValueTypes` |
| `SourceProgressSyncRegistry.init`, `syncFor`, `syncItem`, both `pushPendingProgress` overloads | Both original registry tests; `registryDispatchAndFailures` |
| `KeepUploadsOnDeviceUseCase.init`, `callAsFunction` | Original keep-uploads test; `keepUploadsOrderAndStates` |
| `RemoteSyncArtifact`, `RemoteSyncCapability.init`, `supports` | All artifact tests; `artifactOrderingAndCapabilities`, `literalIdentityAndValueTypes` |
| `RemoteArtifactFlushRequest`, `SourceRemoteArtifactSupport` properties | All artifact tests; `artifactOrderingAndCapabilities`, `artifactEarlyExits` |
| `FlushPendingRemoteArtifactsUseCase.init`, `callAsFunction` | All four original artifact tests; three added `artifact…` tests |
| `RemoteJournalPusher.pushPendingJournalEntries` | Original artifact tests; `journalRegistryAndSave` |
| `SourceRemoteJournalPusher` properties/default `supportedArtifacts`, `pushPendingJournalEntries` | `journalRegistryAndSave`, `artifactOrderingAndCapabilities` |
| `RemoteJournalPusherRegistry.init`, `pushPendingJournalEntries` | `journalRegistryAndSave` |
| `JournalEntrySaveUseCase.init`, `callAsFunction` | `journalRegistryAndSave` |
| `LibraryRepository.getLibraries`, `observeLibraries`; `ReadableItemRepository.getItems`, `observeItems` | `sampleCatalogAndFlow` |
| `SampleCatalogRepository.init`, all four repository functions | `sampleCatalogAndFlow`, `stateFlowChangesAndCancellation` (internal flow changes) |
| `RemoteCatalogSyncGroup.init`, equality/hash | `writerDefaults`, `literalIdentityAndValueTypes` |
| `RemoteCatalogDelta`, `StoredRemoteCatalog` | All seven refresh tests; `refreshRowComparisonAndOrder`, `literalIdentityAndValueTypes`, `finalizeDeltaOrderingAndRefinement` |
| `RemoteCatalogWriter.getItemsForSourceType`, `getStoredSourceCatalog`, `getCatalogSyncGroups`, both `replaceSourceCatalog` signatures, `applySourceCatalogDelta` | Original refresh/finalize tests; `writerDefaults`, `finalizeFullOrdering`, `finalizeDeltaOrderingAndRefinement` |
| `planRemoteCatalogRefresh` | All three original plan tests; `refreshRowComparisonAndOrder`, `literalIdentityAndValueTypes` |
| `RemoteProgressSyncDecision`, `PENDING_LOCAL_PROGRESS_CLOCK_TOLERANCE_MILLIS`, `decideRemoteProgressSync` | All seven policy tests; `progressPolicyBoundaries` |
| `applyRemoteProgressSyncDecision`, `ReadingProgress.toProgressSyncLocator` | Original policy/finalize tests; `progressPolicyBoundaries` |
| `RemoteCatalogFetch`, `RemoteCatalogProgressPushResult`, `RemoteCatalogSyncOutcome` | Original finalize/refresh tests; `finalizeFullOrdering`, `literalIdentityAndValueTypes` |
| `finalizeRemoteCatalogSync` | Original finalize/refresh tests; `finalizeFullOrdering`, `finalizeDeltaOrderingAndRefinement`, `finalizeFailures` |
| `fetchSeriesEntriesWithProgress` | Two original fetch tests; `boundedFetchOrderAndLimit`, `exactProgressCounts`, `failureCancelsSiblings`, `callerCancellation`, `invalidArguments` |
| `shouldReportSeriesProgress` | Original first/threshold/final test; `exactProgressCounts`, `invalidArguments` |
| `RemoteSeriesConcurrencyError`, `RemoteProgressStepsError` | `invalidArguments` |
| `applyRemoteCatalogProgress` | Both original finalize tests; `finalizeDeltaOrderingAndRefinement` |
| `clearRemoteCatalogProgressItems` | `finalizeDeltaOrderingAndRefinement` (store and nil-store paths) |
| `StumpPartialCatalogFetchResult`, `StumpPartialCatalogWarning.init`, `affectedSeriesCount`, equality/hash | Original Stump test; `stumpOrderAndLimit`, `stumpPreservationAndWarnings`, `literalIdentityAndValueTypes` |
| `fetchStumpCatalogWithPartialSeriesRecovery` | Original Stump test; `stumpOrderAndLimit`, `stumpFatalErrors`, `stumpEmptyAndComplete`, `stumpPreservationAndWarnings`, `stumpOuterErrors` |

### What is not tested

- No Kotlin execution, real server, app integration, Keychain, UI, simulator, or device testing belongs to this slice.
- No separate fault injection at every await: failure of the catalog replacement/delta write itself, failure of stale-item lookup in finalization, and failures of individual journal state writes are not separately tested. They have no catches in the port; the report does not claim exhaustive error-site coverage.
- The compare-and-replace rejection race in `KeepUploadsOnDeviceUseCase` is not forced. The returned Boolean is ignored exactly as Kotlin ignores it; the fake covers successful replacement.
- The `NSError.userInfo[NSLocalizedDescriptionKey]` warning-message fallback is not separately exercised; `LocalizedError` and absent-message branches are covered.
- The generic fetching helper's default limit of 6 is exercised by Stump. Tests do not enumerate every concurrent interleaving of independent atomic counter operations, or promise monotonic callback delivery that Kotlin itself does not guarantee.
- State-flow changes use the internal helper because the sample repository exposes no mutator. Arbitrarily racing subscribe/unsubscribe/set operations are not stress-tested.
- Explicit mutation through error-array/error-value setters and every synthesized value-property setter are not separately tested. Value construction, reads, copies, equality and hashing have focused coverage rather than every possible field combination.

## 4. Platform mappings, deviations, and questions

- Protocols replace interfaces; plain initializers replace injection. Binding arrays preserve the supplied iteration order and first-match semantics. `ModelOrderedMap`/`ModelOrderedSet` preserve enum-key and artifact order; `ModelStringMap`/`ModelStringSet` preserve literal UTF-16 identity and first insertion. Native sets are used only for membership checks where order never escapes.
- `ModelFlow` is the existing AsyncSequence contract. The private mutex-backed state flow registers observers with the current value, suppresses equal assignments and buffers the latest update. It starts no tasks and does not finish until collection is cancelled.
- Structured task groups use a rolling window, 6 by default, rather than one suspended task per input. Results are indexed and reassembled before flattening. A failure cancels and joins siblings. Sequentially consistent atomics retain Kotlin's separate completed increment, reported read, and reported store; callbacks run in child completion contexts, not sorted input order. Exact serial counts and concurrent final reports are tested.
- Default interface bodies remain protocol requirements with genuine implementations (`nil`, empty groups, default artifact/source matching). Default parameters use an overload that forwards to the requirement. There is no shadow empty implementation of required catalog writes.
- Ordinary error results remain `Result<Void, Error>` or error arrays where Kotlin returns them; only cancellation is rethrown from the corresponding catches. Stump unauthorized remains the distinct existing `StumpUnauthorizedException`. Invalid concurrency and integer division by zero map to distinct throwing Swift errors, never traps.
- **Cancellation message limitation:** standard `CancellationError` has no message payload. Three test message assertions therefore have no Swift equivalent, as documented above.
- **Throwable equality mapping:** class errors retain reference identity. Swift value errors have no reference identity, so each stored occurrence gets a private identity box; copies retain that box. Distinct insertions of a value error do not compare equal merely because messages match. Error values/types themselves are exposed and rethrown intact. Generic result structs conditionally conform to `Equatable`/`Hashable` when their generic payload does.
- Failure warning text uses `LocalizedError.errorDescription`, then explicit `NSError` localized-description metadata; an error with no message remains nil. Native network error wording is platform-specific.
- No intentional changes to catalog, progress, journal, or artifact behavior.

Questions / Kotlin quirks deliberately retained:

1. `decideRemoteProgressSync` defaults `remoteClearOverridesLocal` to **true**, whereas `finalizeRemoteCatalogSync` defaults its per-entry predicate to **false**. These are separate defaults, preserved.
2. A refresh delta does not include the supplied sync groups; only full replacement passes them. A refresh that finds no catalog changes still applies remote progress and pushes dirty progress.
3. Capability union considers all journal bindings for a source, while `RemoteJournalPusherRegistry` invokes only the first matching binding. The two rules are preserved.
4. Progress callbacks are not guaranteed monotonic under concurrent completion because Kotlin uses separate atomic operations. Also `0.2f + 0.65f * completed / total` can finish just below `0.85f`; the port preserves Float evaluation instead of rounding it.
5. A plain series-list failure aborts a Stump fetch; only ordinary detail failures are recovered. Cached entries for affected series preserve input cache order and are appended after all fetched entries.

## 5. Commands and verified output

Read-only inspection used `cat`, `sed`, `find`, `grep`, and Python within the specified module/target paths. `rg` was unavailable, so those tools were used as fallback. No Gradle or network command was run.

Implementation checks:

- `scripts/kit-test.sh --disable-automatic-resolution --filter DataRepositoryTests` — used while implementing. Initial compiler errors (argument labels, a generic Mutex closure, and an overly complex test macro expression) were fixed. A test's assumption that the last Float was exactly `0.85` was corrected to the Kotlin expression; production arithmetic was not changed.
- `xcrun swift-format format --in-place YabaiKit/Sources/DataRepository/*.swift YabaiKit/Tests/DataRepositoryTests/*.swift` — exit 0; only new files formatted. `Package.swift` was edited by hand and not formatted.
- Source/test audit: 14 Kotlin source files, 1,113 lines; all 14 Swift counterparts exist. All 31 original display names match. Last audit line: `All source counterparts: True`.
- `git diff --check` — exit 0, no output.
- Source scan for `try!`, `fatalError`, `precondition`, `@unchecked`, detached tasks, and forbidden target imports — no matches.

Final required command (after formatting):

```text
scripts/kit-test.sh --disable-automatic-resolution
```

Exit code **0**, no warnings/errors. Test-summary lines from the full run:

```text
Build complete! (3,95 secs)
✔ Test run with 5 tests in 1 suite passed after 0.008 seconds.
✔ Test run with 33 tests in 5 suites passed after 0.376 seconds.
✔ Test run with 57 tests in 11 suites passed after 0.003 seconds.
✔ Test run with 100 tests in 10 suites passed after 1.247 seconds.
✔ Test run with 99 tests in 10 suites passed after 0.210 seconds.
✔ Test run with 41 tests in 8 suites passed after 0.031 seconds.
✔ Test run with 149 tests in 48 suites passed after 3.493 seconds.
✔ Test run with 61 tests in 10 suites passed after 0.374 seconds.
```

The runner reports 545 tests across the eight targets. Three existing skips remain: CoreNetwork's opt-in 256 MiB benchmark, and CoreModel's two Kotlin syntax-scanner tests. No DataRepository tests are skipped.

Literal last lines of the command:

```text
✔ Test "paging refresh and append report Room offsets and counts" passed after 0.045 seconds.
✔ Test "a failed derived-table write rolls back the entire source replacement" passed after 0.045 seconds.
✔ Test "large and empty IN lists bind safely and catalog deltas cross 900-item chunks" passed after 0.365 seconds.
✔ Suite SQLiteParityTests passed after 0.374 seconds.
✔ Test run with 61 tests in 10 suites passed after 0.374 seconds.
```

## 6. Proposed IOS_PORT_PLAN.md update

The reviewer, after independent review, should record:

- Slice 7: all 14 `data:repository` files ported to `DataRepository`; dependencies exactly `CoreModel`, `CoreDatabase`, `DataStump`.
- 57 tests: 31 Kotlin ports (three cancellation message assertions mapped to type checks) and 26 added ordering, concurrency, cancellation, flow, dispatch, and branch tests. No Kotlin fixtures for this Android library slice.
- Full offline-resolution kit command passed: 5 + 33 + 57 + 100 + 99 + 41 + 149 + 61; three preexisting skips.
- Only `CoreModel.textLess` gained public visibility; no dependency behavior changed.
- Reference this report and the eventual independent review. Do not mark the independent review as completed based on this coder session.
- No work from `app` was included. Lines 22 (shared server access) and 23 (catalog repositories) stay separate and open. Next in lane A is line 22 after slice 7 is accepted.

`../IOS_PORT_PLAN.md` and parity Markdown were not edited.

## Fix round 1

Addressed both findings in `reviews/data-repository.md` on 2026-12-08.

### Changes and Kotlin coverage

- `YabaiKit/Sources/DataRepository/RemoteCatalogSyncSupport.swift`: `orderedBoundedMap` checks parent cancellation after the group drains and before returning its ordered results. This restores the cancellation completion behavior of Kotlin's `coroutineScope` / `awaitAll`, even when every in-flight child returns normally. The empty-series early return also checks cancellation because it bypasses the group.
- `YabaiKit/Sources/DataRepository/StumpPartialCatalogFetchSupport.swift`: checks cancellation immediately before returning the final catalog. Inspection found another await after the detail group: cached-entry recovery can finish normally after cancellation. Explicit cancellation and unauthorized errors already escape the detail catch; those branches are unchanged.
- `YabaiKit/Tests/DataRepositoryTests/StumpPartialCatalogFetchSupportTest.swift`: restored `seriesByLibraryId[libraryId] ?? []`, using `ModelStringMap`. Only `"library-1"` returns the three fixture series; the qualified local ID and every other key return an empty list, matching the Kotlin fake.
- Created `YabaiKit/Tests/DataRepositoryTests/RepositoryCancellationTests.swift` with five regression tests and a continuation gate.
- Appended this section to `reviews/data-repository-swift.md`.

Read all 14 Kotlin production files and all eight Kotlin test files. The changed counterparts are `RemoteCatalogSyncSupport.kt`, `StumpPartialCatalogFetchSupport.kt`, and `StumpPartialCatalogFetchSupportTest.kt`; the generic fetch tests were also checked against `RemoteCatalogSyncSupportTest.kt`. Other counterparts needed no changes for these findings. No Android, plan, dependency, signing, or unrelated existing-file changes; nothing fetched, committed, or pushed.

### Regression evidence and test accounting

All five new tests compiled and **failed on the unchanged production implementation**, each because a successful result was returned instead of `CancellationError`:

- `cancelledParentWithSuccessfulChildren`: both generic detail children reach the gate, the parent is cancelled, then both children return their normal entries.
- `cancelledStumpWithSuccessfulChildren`: the same interleaving through the public Stump fetch; both normal detail completions are verified, and no cache read occurs.
- `cancelledStumpDuringCacheRecovery`: detail recovery reaches the cache read, the parent is cancelled, then the cache returns its normal entry.
- `cancelledParentWithEmptySeries`: an already-cancelled parent takes the generic empty-series path.
- `cancelledStumpWithEmptySeries`: the parent is cancelled during library listing, which then returns an empty series list normally.

The gates use checked continuations for both arrival notification and release: no `Task.sleep`, polling, or timing assumptions. The two child-completion cases explicitly verify both children returned normally. All five pass with the fixes.

DataRepository now has **62 tests: 31 Kotlin ports and 31 added tests** (the previous 26 plus these five). No Kotlin test is missing or skipped. The restored fake resolves the one weakened fixture: 28 ports retain the Kotlin inputs/assertions without platform omissions, and three retain the previously documented cancellation-message adaptation. No new behavior deviation or product question is proposed; this round enforces the requested cancellation contract. Kotlin execution and generated fixtures remain outside this Android-library slice; the regression executions are Swift only.

### Commands and final output

`scripts/kit-test.sh --disable-automatic-resolution --filter RepositoryCancellationTests` before the production fixes — exit **1**, log `/tmp/data-repository-fix-round-1-red.log`:

```text
✘ Suite RepositoryCancellationTests failed after 0.002 seconds with 5 issues.
✘ Test run with 5 tests in 1 suite failed after 0.002 seconds with 5 issues.
Note: Some test targets reported failures:
  - DataRepositoryTests (Swift Testing)
```

`scripts/kit-test.sh --disable-automatic-resolution` after the fixes — exit **0**, log `/tmp/data-repository-fix-round-1-full.log`. No compiler warnings or errors. Target totals: **5 + 33 + 62 + 100 + 99 + 41 + 149 + 61 = 550**, with the same three pre-existing skips (CoreNetwork's opt-in benchmark and CoreModel's two Kotlin syntax-scanner tests); no DataRepository skips. The DataRepository summary was:

```text
✔ Test run with 62 tests in 12 suites passed after 0.003 seconds.
```

Literal last lines of the full run:

```text
✔ Test "iOS v1 matches every statement, column, primary key and index in Room v37" passed after 0.060 seconds.
✔ Suite SchemaParityTests passed after 0.060 seconds.
✔ Test "large and empty IN lists bind safely and catalog deltas cross 900-item chunks" passed after 0.368 seconds.
✔ Suite SQLiteParityTests passed after 0.380 seconds.
✔ Test run with 61 tests in 10 suites passed after 0.380 seconds.
```

Read-only inspection used `cat`, `sed`, `find`, `grep`, and `git status`; `rg` is unavailable. `git diff --check` exited **0** with no output.

### Proposed plan update

Record slice 7 fix round 1 as implemented: P2 parent cancellation fixed with deterministic regression evidence, including empty-series and late cache-read completion; P3 keyed fixture restored. Update DataRepository to 62 tests (31 ports, 31 added), full-kit total to 550 with the same three skips, and link this section for verification. Reviewer acceptance remains the next step; this coder run is not an independent re-review. Shared server access and catalog repositories from `app` remain outside this slice. `../IOS_PORT_PLAN.md` was not edited.
