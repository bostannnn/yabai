# Slice 64 · App integration tests, part 2 · Fix round 1

All four findings addressed. Three consecutive runs passed all 107 tests in six suites. The target emitted no warnings. All temporary controls were removed before those runs.

## Changes and controls

Swift paths below are relative to `YabaiKit/Tests/AppIntegrationTests/`. Kotlin lines refer to the Android app tests in `app/src/test/java/com/example/unifiedreader/`. I read the Kotlin expectations and ran the controls in Swift.

1. **Back after a completed selection** — `AppViewModelTest.kt:2090–2108,2166–2189` and `AppViewModelLibraryTest.swift:318–345,362–379`. Both cases let the first catalog replay and its availability refresh settle before tapping. This keeps startup from replacing the selection's recompute. The existing `performAndWait` tracks the tap and its inherited work through completion. The very next checks after Back require the single root series container in the grouping case and the original root key in the scroll case. Both saved positions are checked as before.

   **Control ran.** I kept the original quick issue list and changed-key entry waits and removed the waits after Back. Both tests failed immediately. The grid contained chapter-1 and chapter-2, and the key still began with `kavita:series:` instead of `kavita:root:`. Both passed with the completed tap. Back while computation is pending remains a separate production question.

2. **Stored Kavita library cache** — `AppViewModelTest.kt:2766–2908`, `AppViewModelLibraryTest.swift:14,669–726`, `ServerFakes.swift:300–307` and `AppViewModelTestSupport.swift:85–88,204–206`. The three cases supply the owner scope through a defaulted factory parameter. The fake records the actual first result, distinguishing an empty answer from a read that has yet to start. After catalog replay and registration of the virtual progress timer, the helper waits for the scope to return to its idle count. The lookup stays registered through the owner's update, including the early return for an empty list. A nonempty answer also requires publication even if the test seeded nothing.

   **Control ran.** I seeded Comics for `previous` only and routed only the first lookup to that account. The empty UI assertion failed with Comics visible. The test's direct read for `reader` still returned an empty list and passed. Both seeded sibling cases passed with the ordinary fake.

   **Maintenance note.** This graph has 17 persistent tasks with the test clock stopped. The count includes 12 startup observers, two stored-session listeners, two upstream collectors and the pending progress timer. Recheck that count if startup observers change. Other factory calls still create a fresh scope.

3. **Failed startup availability refresh** — `AppStartupLibraryStateTest.kt:160–214` and `AppStartupLibraryStateTest.swift:1,79–94`. The test captures the initial item-list identity and requires a different identity, a recorded scan failure and an idle refresh together. The catalog merge replaces the identity even for identical books and starts its refresh in the same main-actor turn. No scan count is assumed.

   **Control ran.** I held the second cache load until the download-triggered failure had settled. The old condition was true while the new one was false. I released the catalog and held its scan. The identity changed, refreshing was true and the new condition remained false. Releasing that scan let it fail and settle. All four stale-state checks then passed.

4. **First Grimmory Grid cover** — `AppViewModelTest.kt:3167–3177` and `AppViewModelLibraryTest.swift:867–877`. The first URL equality calls the getter once. The second follows completion of `ensureCoverCached`. The fake has the URI at construction, so no startup wait is needed.

   **Control ran.** I returned nil on the first cache read and the submitted file on later reads. Only the first equality failed, reporting nil for `file:///tmp/grimmory-cover-immediate.png`. The second equality passed.

## Scope and verification

The four Swift files above and the factual updates to `reviews/app-integration-2-swift.md` are the only edits alongside this new report. The review, production sources, Android, plan and earlier test cases are unchanged. No iOS-only API was added.

The original mapping remains 52 in scope out of 111 Kotlin tests. This round touched six of 46 owner cases and one of four startup cases. The single cases from `ReadableAccessResolverTest.kt` and `RemoteSourceConnectivityStartupCoordinatorTest.kt` needed no changes. The other 59 remain outside slice 64 as detailed in the coder's report. No tests added, skipped, renamed or disabled.

All commands used `scripts/kit-test.sh --disable-automatic-resolution --filter` from `ios/`. The focused controls used the following filters. The first and last commands intentionally exposed the regressions.

| Filter | Result |
|---|---|
| `AppIntegrationTests.*(groupAndOpenSeries\|seriesScroll\|visiblePrefetch)` | 3 failed with 4 issues, including the single-element requirement |
| `AppIntegrationTests.*(failedRefresh\|groupAndOpenSeries\|seriesScroll\|visiblePrefetch)` | 4 passed, including the delayed replay and scan |
| `AppIntegrationTests.*(ignoreLegacySnapshot\|restoreCachedLibraries\|keepCachedLibraries)` | 3 passed while measuring the idle scope |
| `AppIntegrationTests.*(ignoreLegacySnapshot\|groupAndOpenSeries\|seriesScroll)` | 1 failed with Comics visible, both Back cases passed |

A Python comparison against the pre-round files verified the same 107 Swift functions and display names and matched the names in each run. Both earlier suites (40 + 15) were byte-identical. `git diff --check HEAD -- .` passed silently. The first clean run printed the existing ZIPFoundation watchOS v4 manifest deprecation. No target warnings, skips or known issues appeared in the three runs.

```text
$ scripts/kit-test.sh --disable-automatic-resolution --filter AppIntegrationTests
✔ Test "stored kavita session keeps cached libraries without observed live fetch" passed after 1.655 seconds.
✔ Suite AppViewModelLibraryTest passed after 1.656 seconds.
✔ Test run with 107 tests in 6 suites passed after 1.657 seconds.

$ scripts/kit-test.sh --disable-automatic-resolution --filter AppIntegrationTests
✔ Test "stored kavita session keeps cached libraries without observed live fetch" passed after 2.586 seconds.
✔ Suite AppViewModelLibraryTest passed after 2.588 seconds.
✔ Test run with 107 tests in 6 suites passed after 2.588 seconds.

$ scripts/kit-test.sh --disable-automatic-resolution --filter AppIntegrationTests
✔ Test "stored kavita session keeps cached libraries without observed live fetch" passed after 2.125 seconds.
✔ Suite AppViewModelLibraryTest passed after 2.126 seconds.
✔ Test run with 107 tests in 6 suites passed after 2.126 seconds.

```

I did not run Android, the simulator or the full Swift package.

## Suggested IOS_PORT_PLAN.md update

Mark line 64 complete for the 52 additions and record the three passing 107-test runs. Track the pending-recompute Back race separately from the saved-series startup question. Android production behavior for early Back remains unverified. Keep slice 43's existing handling unchanged.
