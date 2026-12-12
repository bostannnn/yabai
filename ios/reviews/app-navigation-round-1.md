# Slice 32, fix round 1 — navigation, preferences and tag sorting

All four findings addressed. AppCore passed 220 of 220 tests. CoreCommon passed 17 of 18, including all three writer tests. The documented sandbox failure was the only issue.

## 1. Files changed

Paths are relative to `ios/YabaiKit/` except for this report.

- Added `Sources/CoreCommon/SerialWriter.swift` and `Tests/CoreCommonTests/SerialWriterTests.swift`. Left `TaskScope.swift` unchanged.
- Updated `Sources/AppCore/` in `AppSettingsController.swift`, `AppNavigationController.swift`, `AppComicReaderModeController.swift`, `AppComicReadingDirectionController.swift`, `AppLibraryTags.swift` and `AppComicPreferenceObservation.swift`.
- Updated `AppNavigationStateBridge.swift`, `AppSettingsStateBridge.swift` and `AppActiveRouteStateBridge.swift` in the same folder.
- Updated `Tests/AppCoreTests/` in `AppNavigationSettingsAddedTest.swift`, `AppLibraryTagsAddedTest.swift`, `AppComicPreferenceAddedTest.swift`, `AppComicPreferenceTestSupport.swift`, `AppComicReadingDirectionControllerTest.swift` and `AppActiveRouteStoreTest.swift`.
- Added `ios/reviews/app-navigation-round-1.md`. Both earlier reports remain unchanged.

## 2. Kotlin coverage and fixes

The Android counterparts are under `app/src/main/java/com/example/unifiedreader/`.

### P1 — Write order

Each of the five owners has one package-scoped `SerialWriter` instance. It registers each write synchronously on the caller's `TaskScope` under a mutex. The task awaits its predecessor's result outside the lock and checks its own cancellation before entering the store. A failure or cancellation remains on the original task. Later writes can proceed. Both navigation entry points share a writer, as do library and series edits within each comic controller. Immediate state changes, normalization and observation-driven cleanup are unchanged.

Each test delays the first choice in the store double, issues both calls before waiting and checks the result after the scope drains. All five tests failed before the production fix and passed afterward.

| Kotlin file | Regression test | Expected final choice |
|---|---|---|
| `AppSettingsController.kt` | `p1ThemeWritesKeepLastSelection` | Paper then Graphite stores Graphite |
| `AppNavigationController.kt` | `p1MoveThenReorderPersistsLastOrder` | Move Local up, then reorder to Grimmory, Kavita, Local |
| `AppComicReaderModeController.kt` | `p1ModeWritesKeepLastLibraryAndSeriesChoices` | VerticalScroll then Paged stores Paged for the library and clears the series override in a separate library |
| `AppComicReadingDirectionController.kt` | `p1DirectionWritesKeepLastLibraryAndSeriesChoices` | RTL then LTR stores LTR for the library and clears the series override in a separate library |
| `AppLibraryTags.kt` | `p1TagWritesKeepLastSortChoice` | Berlin changes from PLACE to THEME. Both the write log and the resulting choice are checked |

`SerialWriterTests` adds `p1WritesWaitForCompletionAndContinueAfterFailure`, `p1CancellingOneWriteAllowsTheNextWrite` and `p1ScopeCancellationStopsRunningAndQueuedWrites`.

### P2 — Cancelled publication

The shared observation path for both comic controllers now checks cancellation again inside `MainActor.run`, immediately before invoking the synchronous state callback. `p2CancelPendingPublicationKeepsVisibleDirection` waits for visible LTR, emits RTL, holds the main actor for 30 ms, cancels there and joins. Before the fix the callback saw a cancelled task and the state changed to RTL. Afterward neither happened. Direction exercises the shared path for mode.

### P3 — Hidden item before hydration

`AppComicReadingDirectionControllerTest.kt` drains the empty-catalog work before showing Akira. The Swift port `libraryDirectionChangeReconcilesHiddenItemOverrideAfterItemsHydrate` now seeds an RTL override on another series in the same LTR library. It waits for both visible RTL and removal of that override by the first RTL plan. Akira keeps its RTL override while hidden and has an empty override after hydration.

With a temporary catalog that withheld the first emission, the old test passed and the strengthened test timed out before hydration. I removed the temporary double and restored the normal empty catalog. The strengthened test passed.

### Visibility

`AppNavigationStateBridge.kt`, `AppSettingsStateBridge.kt` and `AppActiveRouteStateBridge.kt` define the four conversion functions and `retainedSeriesKeys` as internal. The Swift counterparts now use default internal access. The two test files calling those helpers use `@testable import AppCore`. The external compile check below failed on all five public helpers before the change and passed afterward.

## 3. Test accounting

All six dedicated Kotlin tests remain ported, with none skipped. Three cover active routes, one covers mode and two cover direction. This round strengthened one existing port, added six Swift AppCore tests and three Swift CoreCommon tests, and checked visibility separately with the compiler. Existing connection assertions are unchanged.

## 4. Deviations and questions

No new Kotlin behavior deviations or open questions. `AppActiveRouteStore.kt` needed no fix. Its existing iOS key scheme and omission of obsolete Android cleanup are unchanged. No UI, iOS-only API, design-system, package or FeatureLibrary changes in this round. No Android, device, simulator or full-suite run. The reviewer handles the outside-sandbox CoreCommon rerun.

## 5. Commands and results

Ran from `ios/`. Inspected `git status --short` and `git diff HEAD`. `git diff --check` returned no output. The only build warning was the cached ZIPFoundation manifest's deprecated watchOS v4 declaration.

```text
scripts/kit-test.sh --disable-automatic-resolution --filter libraryDirectionChangeReconcilesHiddenItemOverrideAfterItemsHydrate
With the initial catalog withheld, original test
✔ Test run with 1 test in 1 suite passed after 0.009 seconds.
With the initial catalog withheld, strengthened test
✘ Test run with 1 test in 1 suite failed after 10.008 seconds with 1 issue.

scripts/kit-test.sh --disable-automatic-resolution --filter 'AppCoreTests.*(p1Theme|p1Move|p1Mode|p1Direction|p1Tag|p2CancelPending|libraryDirectionChangeReconcilesHidden)'
Normal catalog, before the production changes
✘ Test run with 7 tests in 4 suites failed after 0.071 seconds with 10 issues.
After the changes
✔ Test run with 7 tests in 4 suites passed after 0.073 seconds.

scripts/kit-test.sh --disable-automatic-resolution --filter AppCoreTests
✔ Test finding4RotatedCropIntersectsMediaAndTruncatesShortEdge() passed after 0.877 seconds.
✔ Suite DownloadedPdfCoverRendererTest passed after 0.883 seconds.
✔ Test run with 220 tests in 33 suites passed after 0.884 seconds.

scripts/kit-test.sh --disable-automatic-resolution --filter CoreCommonTests
✔ Suite SerialWriterTests passed after 0.098 seconds.
…
✘ Suite LibraryPreferencesAdditionsTest failed after 2.691 seconds with 1 issue.
✘ Test run with 18 tests in 4 suites failed after 2.691 seconds with 1 issue.
Note: Some test targets reported failures:
  - CoreCommonTests (Swift Testing)
```

`LibraryPreferencesAdditionsTest.swift:86` checks the startup batch's `commit` result. In this sandbox `UserDefaults.synchronize()` returns false. FeatureLibrary was untouched this round, so its filter was skipped.

The visibility regression check uses the debug module produced by the kit script. Before the fix Swift reported `expected error not produced` five times. After the fix the command exited 0 with no output. The verifier ignores declaration-site notes in the imported module.

```sh
cd YabaiKit/.build
swiftc -typecheck -module-cache-path module-cache -I debug -I checkouts/GRDB.swift/Sources/GRDBSQLite \
  -I checkouts/ZIPFoundation/Sources/CZLib -Xcc -fmodule-map-file=out/Intermediates.noindex/GeneratedModuleMaps/Cunrar.modulemap \
  -Xfrontend -verify -Xfrontend -verify-ignore-unrelated - <<'SWIFT'
import AppCore
func check(_ s: AppUiState) {
  _ = s.serverSessions
  _ = s.toActiveRouteSnapshot()
  _ = s.toSettingsState // expected-error {{'toSettingsState' is inaccessible}}
  _ = s.withSettingsState // expected-error {{'withSettingsState' is inaccessible}}
  _ = s.toSourceNavigationState // expected-error {{'toSourceNavigationState' is inaccessible}}
  _ = s.withSourceNavigationState // expected-error {{'withSourceNavigationState' is inaccessible}}
  _ = retainedSeriesKeys // expected-error {{cannot find 'retainedSeriesKeys' in scope}}
}
SWIFT
```

## 6. Suggested port-plan entry

Line 32 fix round complete, pending reviewer verification. Record ordered caller-scoped writes per owner, cancellation checked on the main actor, the verified empty-catalog RTL phase and five internal helpers. Line 38 can use the bridges within AppCore. Leave the existing wiring and UI handoffs in place. No plan or parity files edited.
