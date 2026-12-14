# Slice 32 review — navigation, preferences and tag sorting

**Keep line 32 open.** I reproduced out-of-order saves and a preference callback running after cancellation. I found no active-route mismatch on the inputs checked.

Kotlin paths below are relative to `app/src/{main,test,sharedTest}/java/com/example/unifiedreader/`. Swift paths are relative to `ios/YabaiKit/Sources/AppCore/` or `ios/YabaiKit/Tests/AppCoreTests/` unless qualified. I ran Swift scratch tests and derived the Android results from the current Kotlin sources. I did not run Android.

## Findings

### P1 — Consecutive selections can persist the earlier choice

**Ran** `pairs`, `realWrites` and `tagPairs`. I made two successive calls on the main actor, waited for the caller's write scope to drain, then read the result. The Swift controllers start an independent task per call. The lock in `CoreCommon/TaskScope.swift:15–28` orders registration only. The second task can reach the store first.

On Android the callers pass `viewModelScope` (`AppViewModel.kt:172–202,307–355,707–714`). Its main-immediate launches enter the stores in selection order. The Kotlin test stores update their state before any suspension (`AppViewModelTestSupport.kt:687–697,1290–1360`). The Swift equivalents sometimes finished with the first choice even with these simple stores.

| Kotlin / Swift locations | Two calls, in order | Kotlin result with immediate stores | Swift result observed |
|---|---|---|---|
| `AppSettingsController.kt:25–32` / `AppSettingsController.swift:20–27` | Paper, Graphite | Graphite | UI Graphite, stored Paper |
| `AppNavigationController.kt:23–31,40–47` / `AppNavigationController.swift:19–37` | Move Local up, then down from the default order | Kavita, Grimmory, Local | UI back to default, stored Kavita, Local, Grimmory |
| `AppComicReaderModeController.kt:76–105` / `AppComicReaderModeController.swift:50–64` | VerticalScroll, Paged | Library Paged. For a series inheriting Paged, no override | Library VerticalScroll or a leftover VerticalScroll override |
| `AppComicReadingDirectionController.kt:76–105` / `AppComicReadingDirectionController.swift:50–64` | RTL, LTR | Library LTR. For a series inheriting LTR, no override | Library RTL or a leftover RTL override |
| `AppLibraryTags.kt:63–69` / `AppLibraryTags.swift:25–33` | Sort the local tag Tokyo as PLACE, then THEME | THEME with a synchronous store | Optimistic THEME, stored PLACE |

With the actual UserDefaults-backed feature stores, I read fresh DataStore snapshots from isolated suites after each pair. In one 100-pair run the stale counts were 19 for theme, 1 for order, 6 for library mode, 2 for library direction, 74 for series mode and 10 for series direction. The library was Akira's comics library and the series was Tower of God in a separate library with default inheritance. Counts varied across runs. With test parallelism disabled, the in-memory GRDB tag store retained PLACE once in 100 pairs and the immediate tag double did so 17 times. Android's Room tag store also dispatches I/O (`feature/library/.../LibraryTagChoiceStore.kt:36–40`). The Android comparison for tags establishes call order with an immediate store only.

Preserve submission order for edits to the same preference or tag in the caller's scope. A regression test should issue both calls before waiting, then compare the stored value with the final selection.

### P2 — A cancelled comic observer can still overwrite app state

**Ran** `cancelPendingPublication`. Start with LTR visible, emit RTL while the main actor is busy for 30 ms, and cancel the observation on that actor before releasing it. The Swift updater ran with `Task.isCancelled == true` and changed the state to RTL before the observation returned. It did terminate on join.

In `AppComicReadingDirectionController.kt:33–41` and `AppComicReaderModeController.kt:33–41`, collection and the synchronous state update run in the same scope (`AppViewModel.kt:884–892`). Cancellation before the queued main-thread collection resumes leaves LTR visible. In `AppComicPreferenceObservation.swift:19–23` the cancellation check precedes the hop to the main actor. Both controllers then apply the transform unconditionally (`AppComicReadingDirectionController.swift:26–32`, `AppComicReaderModeController.swift:26–32`). Check cancellation again on the main actor immediately before updating state. I exercised direction directly and checked the shared path for mode by inspection.

### P3 — The hidden-item test can pass without an empty-catalog reconciliation

**Ran** `noEmptyEmission`. In `AppComicReadingDirectionControllerTest.kt:102–125` the test drains scheduled work after switching to RTL while the catalog is empty. It asserts the hidden Akira override is still RTL, emits Akira, then expects an empty override. In `AppComicReadingDirectionControllerTest.swift:49–60` the first wait observes only the independent publication child (`AppComicPreferenceObservation.swift:19–40`). I withheld the catalog's first emission entirely until after the first assertion, then delivered only the populated catalog. Both Swift assertions passed. This proves the wait can succeed before the reconciliation child has any catalog input.

Keep both assertions and wait for an observable effect of the first RTL plan before hydrating. The added test in `AppComicPreferenceAddedTest.swift:18–48` demonstrates this with a redundant series override, using default LTR for its empty-catalog phase.

## Test fidelity

**Six dedicated tests reviewed. Five faithful including adaptations, one weakened, zero missing.** All original result assertions survive.

| Kotlin tests | Swift coverage |
|---|---|
| `AppActiveRouteStoreTest.kt` × 3 | All faithful. Fresh UUID suites replace Robolectric cleanup. The direct key read, blank-value seed and reread after switching, and key-absence check use `selected_series_key_KAVITA`. Reopen and repeated-clear checks remain. Current Kotlin has no literal Stump assertion. |
| `AppComicReaderModeControllerTest.kt` × 1 | Faithful. Tower of God, VerticalScroll, empty series map and empty session string. |
| `AppComicReadingDirectionControllerTest.kt` × 2 | One faithful. Akira, RTL, empty series map and empty session string. The second retains both values but weakens the timing check described above. The comic ports use flow doubles, the GRDB session harness and bounded waits. |

`AppConnectionStateTest.kt:53–55` test 4 has both requested assertions in `AppConnectionStateTest.swift:43–45`, including order against reversed insertion. Test 5 (`.kt:65–75`) has no session or visible-server assertion in this checkout. Swift lines 51–55 keep ordered lookup and add session keys, two nil values and visible-server fallback. **Two of two in-scope Kotlin assertions faithful.** Smart lists, connected list servers and test 6 remain for line 37.

I checked the 16 added AppCore cases (8 route, 3 comic, 3 navigation/settings, 2 tags) and the new CoreCommon apply case. They check values, callbacks, writes or bounded observable outcomes. Single changes, no-ops and joining cancelled observers do not establish ordering across pending writes or exclude the callback in finding 2.

## Coverage and boundaries

- **Active route.** Compared all of `AppActiveRouteStore.kt` and `AppActiveRouteStateBridge.kt` with their Swift counterparts. Scratch tests `rawRoute` and `reader` passed. Checked the suite name, marker, destination, source, series keys, reader ID and format, and the fallback's 18 item, 7 book and 10 comic keys, explicit nulls and blank filtering. An empty reader ID and blank series values survive. Missing or unknown required enums invalidate the snapshot. An unknown reader format clears only the format. A missing or unknown item kind defaults by format. The latest in-memory snapshot keeps the original unfiltered item until reopen. The added tests cover duplicate saves and omitted metadata.
- **Two approved storage differences.** Each source uses `selected_series_key_<rawValue>` with removal on absence. The four obsolete Android keys were left untouched when seeded. No additional route schema change found. A cold selection survives a partial catalog. Once hydrated, another issue in the same series keeps the selection and an unrelated issue drops it. The matching fallback can still open after its series disappears. A catalog match with a different format prevents reopening even with a matching fallback. Only the resulting source's series survives.
- **Comic controllers.** Checked both controllers and the shared observation helper, including library and series normalization, effective values for containers, missing keys, catalog and session changes, and series-before-item writes. Scratch `failingWrite` threw on the first series cleanup. Item cleanup stopped, preference publication continued, and cancellation and join completed. The added failed-catalog case also passed.
- **Navigation and settings.** Checked both controllers and bridges. Scratch `sessions` confirmed unknown versus known-false sessions, last-connected fallback, a retained selection still in the order and startup-source fallback when absent. Existing cases check immediate state, moves, reorder, connected-source recording, theme restoration and unchanged fields.
- **Tags.** Checked the non-view portion of `AppLibraryTags.kt`. Scratch `tagDB` verified nil before load, default summary, a loaded count, immediate context edit, fresh database read, a subsequent independent stored change and the final summary. The existing tests also cover an absent owner, callbacks, empty changes and edits before loading. Store construction and Compose-equivalent host/page assembly remain for lines 45, 46 and 60.
- **Targets and visibility, read only.** `Package.swift:88` adds only the two used dependencies, FeatureNavigation and FeatureReaderPreferences. No named server in AppCore or new Stump-specific Swift. Two additional targets changed. `CoreCommon/StartupPreferences.swift:10–17,38–55` exposes ordered batch apply for the route store and keeps commit's flush. `FeatureLibrary/tags/LibraryTagSortingContext.swift:6,11` isolates the existing callback to the main actor and `FeatureLibrary/LibraryBookPage.swift:204` forwards it synchronously. The CoreCommon test change is additive. No other target changes found.
- **Public API question, read only.** The state owner and shell have clear uses for the route and session APIs. I found no external production caller for the four public conversion helpers in `AppNavigationStateBridge.swift:5,9` and `AppSettingsStateBridge.swift:4,6`. Their Kotlin counterparts are internal (`AppNavigationStateBridge.kt:7,12`, `AppSettingsStateBridge.kt:5,9`) and used only by the two same-module controllers. Likewise `retainedSeriesKeys` (`AppActiveRouteStateBridge.kt:68`, `.swift:40`) is used by the route bridge and Android's catalog coordinator (`AppCatalogStateCoordinator.kt:49,146`), both assigned to AppCore. Confirm a cross-target consumer or keep these internal with testable imports. No existing internal feature member was promoted.

## Commands and results

Inspected `git status --short`, `git diff HEAD`, untracked files and the coder's report. `git diff --check` was clean. The only warning came from the cached ZIPFoundation manifest's watchOS v4 declaration.

```text
scripts/kit-test.sh --disable-automatic-resolution --filter Slice32ReviewScratch --no-parallel
✘ Suite Slice32ReviewScratch failed after 1.573 seconds with 5 issues.
✘ Test run with 10 tests in 1 suite failed after 1.574 seconds with 5 issues.
```

Six probes passed. Four exposed findings 1 and 2, with two expectations in the real-store probe. I also ran the scratch filter with default parallelism. I deleted `YabaiKit/Tests/AppCoreTests/Slice32ReviewScratch.swift` before the following runs.

```text
scripts/kit-test.sh --disable-automatic-resolution --filter AppCoreTests
✔ Suite DownloadedPdfCoverRendererTest passed after 0.164 seconds.
✔ Test run with 214 tests in 33 suites passed after 0.164 seconds.

scripts/kit-test.sh --disable-automatic-resolution --filter FeatureLibraryTests
✔ Suite LibraryScreenTopContentTest passed after 2.268 seconds.
✔ Test run with 366 tests in 68 suites passed after 2.268 seconds.

scripts/kit-test.sh --disable-automatic-resolution --filter CoreCommonTests
✘ Suite LibraryPreferencesAdditionsTest failed after 0.139 seconds with 1 issue.
✘ Test run with 15 tests in 3 suites failed after 0.139 seconds with 1 issue.
Note: Some test targets reported failures:
  - CoreCommonTests (Swift Testing)
```

CoreCommon passed 14 of 15, including the new apply test. The existing `LibraryPreferencesAdditionsTest.swift:86` commit-result assertion hit the documented sandbox restriction on `UserDefaults.synchronize()`.

## Limits and handoff

I did not run the full suite, Android, the simulator or a device, test persistence across process death, or verify the future app wiring. The write counts demonstrate possible outcomes under repeated paired calls, not their frequency during normal use. Only `ios/reviews/app-navigation.md` remains from this review. Leave `IOS_PORT_PLAN.md` line 32 open for the ordering, cancellation and test fixes before line 38 integrates the controllers.
