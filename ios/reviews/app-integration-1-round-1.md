# Slice 43 · App integration tests, part 1 · Fix round 1

All 55 tests passed three consecutive runs with no warnings in `AppIntegrationTests`. The control for the open series question reported both affected expectations as known issues. The failure and handoff controls failed at the intended checks. I restored all control inputs and removed the temporary test file before the three runs.

## Changes and controls

Swift paths below are relative to `YabaiKit/Tests/AppIntegrationTests/`. The Kotlin references are in `app/src/test` and `app/src/sharedTest` under `java/com/example/unifiedreader/`.

1. **Series restore** · `AppViewModelTest.swift:124–135` matches `AppViewModelTest.kt:304–314`. Chapter 1 and readiness are consecutive sends. The wait requires hydration and exactly the matching issue. Only the final key and visible-ID expectations use intermittent `withKnownIssue`, and only when the key is nil. A wrong grid with the key intact still fails normally. All earlier assertions and waits remain unconditional.

   **Control** · A scratch loop ran the revised case 80 times with fresh owners. All 80 passed without a loss. I then forced the adverse order once by sending readiness first, waiting for the hydrated partial catalog to lose the key, then delivering chapter 1. Swift Testing reported the nil key and the series container in place of `[chapter-1]` as two known issues. The test passed. This forced run verifies reporting, not the frequency of the race.

2. **Grimmory deletion** · Left `AppViewModelRemoteDownloadsTest.swift:258–274` unchanged. The adaptation at `reviews/app-integration-1-swift.md:117` explains why the refresh and action wait stands in for looper idle in `AppViewModelRemoteDownloadsTest.kt:588–607`. The user cannot reach Delete until the refresh finishes.

3. **Startup progress** · `AppViewModelTest.swift:550–565` covers `AppViewModelTest.kt:1117–1135`. The test first observes the startup push with virtual time frozen. It then advances the summary debounce by 2,000 ms and waits for the recorded attempt. If the attempt has an error, the test also waits for the notice before checking for nil and exactly one push.

   **Control** · I substituted `FailingPendingSourceProgressSync` for `BlockingSourceProgressSync` with the downloaded comic and dirty page 10 unchanged. The nil expectation at line 563 failed with “Couldn't send your progress to Kavita” and reason “Sync unavailable”. The one-push check passed. I restored the success fake.

4. **Offline then online** · `AppViewModelTest.swift:446–460` and `ServerFakes.swift:271–296` cover `AppViewModelTest.kt:915–930`. The optional monitor records the preceding value when the owner's iterator asks for its next event. The test waits for the initial online state and then for consumption of offline before sending the return. Other cases still use the original flow.

   **Control** · I temporarily made the monitor deliver only available network 0 followed by available network 2, the handoff seen by the review's delayed consumer. The new offline wait at line 458 failed at its ten-second deadline. I restored the offline event. The reconnect and separate handoff cases both passed in the final runs.

5. **Health checks** · `AppViewModelTestSupport.swift:72,124–125` now defaults to an empty list and passes it through unchanged, matching `AppViewModelTestSupport.kt:113,231–234`. All six cases needing probes already supply them explicitly.
6. **Reader tracking** · `AppViewModelTestSupport.swift:91,145–149,159,199` leaves the pending flush coordinator's fresh default tracker in place. The owner and reader still share theirs, as in `AppViewModelTestSupport.kt:335–350,367,445`.
7. **Read status** · `AppViewModelTestSupport.swift:185` supplies only the progress store to the read-status use case, matching `AppViewModelTestSupport.kt:315–319`. Other journal dependencies are unchanged.
8. **Shared collections** · `DownloadFakes.swift:157–223` accepts a shared `FakeDownloadStorage` for Grimmory and remote downloads. `CatalogFakes.swift:57–115` accepts `FakeLocalDocumentRepository.Storage` for items, counts and URIs. Each local repository retains its own published snapshot, as in `AppViewModelTestSupport.kt:966–1036,1115–1151`. A scratch check with two instances per fake confirmed true then false on deletion, download visibility across instances, and removal of the local item, count and URI through the second repository's getters. Its prior flow snapshot stayed unchanged.
9. **Comic page counts** · `ReaderFakes.swift:25–34` checks every count with a construction-time precondition and removes the zero clamp. Kotlin rejects a negative size when building the list in `AppViewModelTestSupport.kt:1154–1163`. Swift rejects it earlier as requested. I checked the guard by source and did not deliberately crash the test runner.

## Coverage and scope

The six Swift files cited above and `reviews/app-integration-1-swift.md` changed. This report is new. No production, manifest, Android, signing, design or plan changes in this round. No iOS-only APIs.

The Kotlin suites have 102 tests. The slice covers all 15 download tests and 40 of the 87 owner tests. Slice 38 covered one preferences case and line 64 retains the other 46. No cases added, skipped, disabled or renamed in this round. I checked both display and Swift function names against the pre-round lists and display names against Kotlin in order. The suites retain 44 and 161 expectations respectively. Android, the simulator and the full package suite were outside this round.

## Verification

The focused controls used `scripts/kit-test.sh --disable-automatic-resolution --filter` with the following filters. The combined run intentionally included the two negative controls.

```text
AppIntegrationTests.*(restoreSeriesBeforeCatalog|initialAvailability|startupPush)
✔ Test run with 3 tests in 1 suite passed after 0.116 seconds.

AppIntegrationTests.*(Round43Control|initialAvailability|startupPush)
✔ Test sharedCollections() passed after 0.105 seconds.
✔ Test recreate80() passed after 4.314 seconds.
✘ Test run with 4 tests in 2 suites failed after 10.106 seconds with 2 issues.

AppIntegrationTests.*restoreSeriesBeforeCatalog
━ Test run with 1 test in 1 suite passed after 0.030 seconds with 2 known issues.
```

The first final build emitted the existing ZIPFoundation manifest warning for watchOS v4. No target warnings or known issues appeared in the three final runs. `git diff --check HEAD -- .` passed silently. A separate whitespace check covered the untracked Swift files.

```text
$ scripts/kit-test.sh --disable-automatic-resolution --filter AppIntegrationTests
✔ Test "download again marks the item downloaded while its first download is still listed" passed after 0.569 seconds.
✔ Suite AppViewModelRemoteDownloadsTest passed after 0.569 seconds.
✔ Test run with 55 tests in 2 suites passed after 0.569 seconds.

$ scripts/kit-test.sh --disable-automatic-resolution --filter AppIntegrationTests
✔ Test "download again marks the item downloaded while its first download is still listed" passed after 0.428 seconds.
✔ Suite AppViewModelRemoteDownloadsTest passed after 0.429 seconds.
✔ Test run with 55 tests in 2 suites passed after 0.429 seconds.

$ scripts/kit-test.sh --disable-automatic-resolution --filter AppIntegrationTests
✔ Test "download again marks the item downloaded while its first download is still listed" passed after 0.540 seconds.
✔ Suite AppViewModelRemoteDownloadsTest passed after 0.540 seconds.
✔ Test run with 55 tests in 2 suites passed after 0.540 seconds.
```

## Suggested plan update

Mark line 43 complete for the shared Kavita and Grimmory graph and these 55 cases. Leave line 64 open for the remaining 46. Keep “Startup can drop the saved series selection” open pending the Android check. The test reports that loss and the production behavior is unchanged.
