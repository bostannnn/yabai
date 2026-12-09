# Slice 12 review — reader preferences, navigation, CoreCommon

**Result: one P2 finding; changes requested.** All **35 Kotlin tests are faithfully ported**, with no weakened or missing cases. After removing the review scratch tests, the full kit passes **803 tests**, exit 0. No warnings appeared in the final build/test log.

## Findings

### P2 — Cancel tasks outside the TaskScope mutex: a cancellation callback can crash cancellation

- **Swift:** `YabaiKit/Sources/CoreCommon/TaskScope.swift:32–35` holds `state` while calling each task's `cancel()`. `launch`, at `:19`, acquires the same mutex.
- **Kotlin contract:** `../core/common/src/main/kotlin/com/example/unifiedreader/core/common/ApplicationScope.kt:5–9` specifies a caller-owned CoroutineScope sharing its cancellation job. This file is a qualifier, not a bespoke scope implementation. The slice brief adds the Swift implementation and requires cancellation of running and later tasks. Kotlin's job cancellation permits a cancellation/completion callback to use the scope again; it does not introduce this non-recursive Swift mutex around callbacks.
- **Input:** a running task installs `withTaskCancellationHandler`; its cancellation callback calls `scope.launch {}` to schedule follow-up work. After the handler is installed, the caller invokes `scope.cancel()`.
- **Expected/Kotlin contract result:** cancellation completes; a launch on the cancelled scope is cancelled, without trapping the application.
- **Swift result:** `Task.cancel()` invokes the handler synchronously under `state.withLock`. The handler enters `launch`, which attempts to acquire that same non-recursive mutex. The scratch test terminates the test target before `cancel()` returns; `kit-test.sh` exits 1. This is a scope-lifecycle failure, not a failed preference assertion. It can affect a cancellation adapter or cleanup callback that re-enters the caller's scope.
- **Verification: RUN.** Added `Slice12ReviewScratch.cancellationHandlerCanReenterScope` temporarily to `CoreCommonTests`; reproduced both in the target run and in an isolated filtered run. No Kotlin/JVM execution was available; the Kotlin comparison above is to the scope contract. The original CoreCommon tests and the other scratch tests pass when this reproducer is excluded. Removed the scratch file after verification.
- **Fix direction:** mark the scope cancelled and copy the tracked task handles under the mutex, then cancel those handles after releasing it. Preserve registration versus cancellation ordering so subsequent launches still start cancelled. Add a regression for a cancellation handler re-entering the scope.

The scratch test used the existing test-folder `firstValue` timeout helper:

```swift
let scope = TaskScope()
let ready = CurrentValueFlow(false)
let returned = CurrentValueFlow(false)
let task = scope.launch {
  try await withTaskCancellationHandler {
    ready.set(true)
    try await Task.sleep(for: .seconds(30))
  } onCancel: {
    scope.launch {}
    returned.set(true)
  }
}
_ = try await firstValue(ready) { $0 }
scope.cancel()
#expect(returned.value)
_ = await task.result
```

The existing cancellation test (`YabaiKit/Tests/CoreCommonTests/CoreCommonTests.swift:8–29`) checks a sleeping task and a later launch's cancellation flag. It does not install a synchronous cancellation handler that re-enters the scope. This is missing additional Swift coverage, not a weakened Kotlin test.

No other P1/P2/P3 finding was established in the requested scope.

## Test fidelity

Compared the input construction, calls, wait predicates and assertions, not just test names. All 35 original display names are also present.

| Kotlin test file | Kotlin cases | Faithful | Weakened | Missing |
|---|---:|---:|---:|---:|
| ComicReaderModePreferencesStoreTest | 3 | 3 | 0 | 0 |
| ComicReaderModeResolverTest | 6 | 6 | 0 | 0 |
| ComicReadingDirectionNormalizationTest | 1 | 1 | 0 | 0 |
| ComicReadingDirectionPreferencesStoreTest | 3 | 3 | 0 | 0 |
| ComicReadingDirectionResolverTest | 5 | 5 | 0 | 0 |
| ReaderPageColorPreferencesStoreTest | 2 | 2 | 0 | 0 |
| ReaderPageNumberPreferencesStoreTest | 2 | 2 | 0 | 0 |
| SourceNavigationPreferencesStoreTest | 3 | 3 | 0 | 0 |
| SourceNavigationSourcesTest | 5 | 5 | 0 | 0 |
| SourceNavigationStateCoordinatorTest | 4 | 4 | 0 | 0 |
| SourceOrderReorderTest | 1 | 1 | 0 | 0 |
| **Total** | **35** | **35** | **0** | **0** |

The requested platform substitutions are present: unique UserDefaults suites in place of Robolectric DataStore files, replaying fakes for controlled emissions/failures, caller-owned scopes cancelled at teardown, and bounded flow waits. The navigation retry fake still holds recovery until the test supplies a value, preserving the observable startup fallback. Both series-removal tests wait for the saved override before removing it and then wait for its absence, as Kotlin does.

The implementation adds 27 tests: 8 CoreCommon, 13 reader preferences, 4 navigation and 2 CoreModel flow tests. None of the 35 Kotlin cases is skipped. CoreCommon has no Kotlin tests to port. Review-only additions were six scratch tests: one reproducer above and five passing checks; all six were deleted.

## Coverage and successful checks

- Read the brief, coder report, AGENTS.md, architecture rules and the plan's app-split ownership rules. Checked package dependencies against the brief and Android module dependencies; no forbidden feature or higher-layer dependency was found.
- Covered `ApplicationScope.kt`, the explicitly excluded `AppDispatchers.kt`, and only the `AppStartupTasks` interface at `AppStartupInitializer.kt:11–13`.
- Covered every main and test Kotlin file in reader-preferences: the codec; both enums; both resolvers; both normalization plans; both comic stores; page color and page number stores, including their in-memory implementations and `ReaderDisplayPreferences`.
- Covered navigation's `SourceNavigationPreferencesStore.kt`, `SourceNavigationStateCoordinator.kt`, `SourceNavigationSources.kt`, all four test files, and `SourceNavigationDrawer.kt:37–51` for the destination enum.
- Verified the moved `CurrentValueFlow` class/comment body against `git show HEAD:ios/YabaiKit/Sources/DataRepository/SourceSessionContracts.swift`: exact match. The DataRepository diff contains only its removal. Ran both new CoreModel flow tests and the existing DataRepository tests.
- The five passing scratch tests exercised:
  1. Two live DataStore adapters sharing a suite, 100 concurrent read/modify/write revision increments, 100 other edits and concurrent new collectors. The established collector received all 201 snapshots including the initial value; revisions never decreased, every revision 0 through 100 appeared, and the final persisted revision was 100. New collectors' next snapshots were never older than their initial snapshots.
  2. StartupPreferences apply/commit visibility through separate instances, 50 concurrent distinct-key writes and preservation of the existing order key.
  3. All four reader stores before their first read, after loaded values, after an IO error, during a configured 200 ms retry delay, after recovery, and after a non-IO error. Fallbacks and hydration matched Kotlin; collection resumed only after the delay; a non-IO error retained the last value without retrying during the observation window.
  4. Real persisted series keys containing spaces, Cyrillic and Japanese titles, insertion order after decoding, invalid Base64 entries and removal of the middle override in both comic stores. Remaining key order was preserved.
  5. Navigation commits for each of two collected snapshots in order, initial startup-cache state, rereading the current cache on IO failure, the retry delay, recovery, non-IO termination and ordinal serialization of connected sources.
- The ported and added tests additionally exercise synchronous source-order commit after editing even when the data stream is silent; connected-source `apply` versus order `commit`; source normalization and duplicates; complete/unpadded Base64 versus partial/excess padding and illegal characters; normal TaskScope cancellation, later-task flags and removal of finished/failed tasks.
- `SourceType` order is KAVITA, STUMP, GRIMMORY, LOCAL on both sides. The new code uses the existing ordered maps/sets for Kotlin insertion-ordered collections. No `@unchecked Sendable` or new force-unwrap/trap primitive was found in the scoped sources; the runtime lock trap above still violates the no-trap requirement.

These are observed test results and source comparisons, not proof for every possible concurrent schedule.

## Not checked / exclusions

- No Android, Robolectric or JVM tests were executed. `java --version` reports that no Java runtime is installed. Base64 comparison uses the supplied Java encoder/decoder calls, the reviewed decoding rules and the Swift cases; it is not a live differential run against Java. No installation or dependency fetch was attempted.
- No simulator/device build, app UI, actual app startup wiring or process-kill/power-loss persistence check. UserDefaults tests exercise in-process collectors, separate instances and reopening suites; they do not prove cross-process notification or crash durability. IO failures are injected through `PreferencesDataStore` fakes.
- No navigation UI: SourceNavigationFrame, SourceNavigationRail and `sourceNavigationUsesRail`, DrawerOrderSettingsGroup, drawer composables and `navigationIcon()` are excluded by the brief. No other AppStartupInitializer behavior was reviewed.
- No review fixture JSON was required: the brief expressly waives Kotlin fixtures for this Android-only slice. No exotic Unicode/date search was performed; the existing codec tests were inspected and run.
- No general lifetime/leak instrumentation or exhaustive scheduler exploration. Normal completion and cancellation bookkeeping passed; the synchronous cancellation-handler case failed as reported.

## Files changed by this review

Only `reviews/reader-preferences-navigation.md` remains as a review-authored file. Temporary `Slice12ReviewScratch.swift` files in CoreCommonTests, FeatureReaderPreferencesTests and FeatureNavigationTests were removed. Production sources, permanent tests, the coder's report, Android, signing, generated files and the plan were not edited. No commit, push or branch operation was performed.

## Commands and results

- `git status --short`, `git diff --stat`, and scoped `git diff`: inspected the uncommitted slice.
- Python comparison of the moved class against HEAD: `CurrentValueFlow exact body match: True`.
- `scripts/kit-test.sh --disable-automatic-resolution --filter 'CoreCommonTests|FeatureReaderPreferencesTests|FeatureNavigationTests|CoreModelCurrentValueFlowTest'`: passed 8 + 35 + 17 + 2 = **62** tests before adding scratch files.
- `scripts/kit-test.sh --disable-automatic-resolution --filter CoreCommonTests` with the cancellation scratch: **exit 1**, reproduced. An isolated run with `--filter CoreCommonTests.Slice12ReviewScratch.cancellationHandlerCanReenterScope --verbose` reproduced the same target failure. Final diagnostic lines:

  ```text
  ◇ Suite Slice12ReviewScratch started.
  ◇ Test cancellationHandlerCanReenterScope() started.
  Note: Some test targets reported failures:
    - CoreCommonTests (Swift Testing)
  ```

- `scripts/kit-test.sh --disable-automatic-resolution --filter 'CoreCommonTests|FeatureReaderPreferencesTests|FeatureNavigationTests' --skip cancellationHandlerCanReenterScope`: **65 passed**, comprising 60 permanent tests plus the five positive scratch tests:

  ```text
  ✔ Test run with 37 tests in 10 suites passed after 0.486 seconds.
  ✔ Test run with 18 tests in 5 suites passed after 0.468 seconds.
  ✔ Test run with 10 tests in 3 suites passed after 0.145 seconds.
  ```

- After deleting all scratch tests, `scripts/kit-test.sh --disable-automatic-resolution`: **exit 0; 803 passed**, no warnings. Per-executable totals:

  ```text
  ✔ Test run with 125 tests in 19 suites passed after 0.891 seconds.
  ✔ Test run with 35 tests in 9 suites passed after 0.009 seconds.
  ✔ Test run with 17 tests in 4 suites passed after 0.009 seconds.
  ✔ Test run with 33 tests in 5 suites passed after 0.471 seconds.
  ✔ Test run with 133 tests in 23 suites passed after 0.019 seconds.
  ✔ Test run with 100 tests in 10 suites passed after 1.274 seconds.
  ✔ Test run with 99 tests in 10 suites passed after 0.271 seconds.
  ✔ Test run with 41 tests in 8 suites passed after 0.039 seconds.
  ✔ Test run with 151 tests in 49 suites passed after 5.309 seconds.
  ✔ Test run with 61 tests in 10 suites passed after 0.474 seconds.
  ✔ Test run with 8 tests in 2 suites passed after 0.018 seconds.
  ```

  Final lines:

  ```text
  ✔ Test "edits reach existing and new collectors, removed keys disappear, and suite instances share writes" passed after 0.015 seconds.
  ✔ Test "simultaneous edits on one suite are serialized without losing keys" passed after 0.018 seconds.
  ✔ Suite UserDefaultsPreferencesDataStoreTests passed after 0.018 seconds.
  ✔ Test run with 8 tests in 2 suites passed after 0.018 seconds.
  ```

- `git diff --check`: exit 0, no output.

## Suggested IOS_PORT_PLAN.md update

Mark slice 12 **reviewed, fix required**, not done:

> CoreCommon, all reader-preferences logic and navigation logic implemented. All 35 Kotlin tests faithfully ported, 27 additional permanent tests, full kit 803 passing. CurrentValueFlow moved unchanged to CoreModel. Review found one P2: TaskScope cancels children under its mutex, so a synchronous cancellation handler re-entering the scope terminates the test target. Fix cancellation outside the lock and add a regression before acceptance. Navigation UI remains for line 49. Review: ios/reviews/reader-preferences-navigation.md.

No other Kotlin behavior deviation or ownership question was established. The plan itself was not edited.
