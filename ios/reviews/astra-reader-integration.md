# iOS reader review and fixes

14 December 2026. Three GPT-6.3 Astra sessions and a shared integration pass, using the build 3 checkout with ios-port at `6491472e`. No changes to the phone, signing settings or Android. Build 3 is still installed.

- [PDF](astra-pdf.md) covers finished progress, cancelled drags, layout changes, stale file and zoom requests, and limits on concurrent PDFKit drawing.
- [Comics](astra-comics.md) covers spreads in both directions, slide and curl interruption, slow image loads, partial failures, row costs and temporary storage for large CBZ/CBR entries.
- [Shared reader](astra-reader-stability.md) covers the accessibility group clipping landscape controls and the previous W12 opening stall. The download recovery risk identified there was addressed in the integration pass below.

## Opening and recovery

**Downloaded PDF or EPUB.** Android `AppReaderCoordinator.kt` lines 111–127 intends a two-second progress pull before opening a local copy. Swift awaited the entire task group after the first result, so even after timeout the reader could wait for an uncooperative transport to finish cancelling. Both new cases failed before the fix. `AppCore/AppReaderOpening.swift` now opens the selected item inside the group after the first result, while still cancelling and joining the other child. Closing, selecting another destination, and late responses cannot trigger a second open. The timer protects downloaded books. It cannot explain the earlier stall with local imports.

**Download again.** The previous layer waited to observe a downloaded flag change from true to false and back, as in `ReaderOpeningLayer.kt` lines 89–103 and 137–144. Removal failure, transfer failure, cancellation or a very fast replacement could strand the reader. Changes in `AppCore/{AppOwnerBooks,AppViewModel,AppRemoteDownloadController}.swift`, `FeatureDownloads/RemoteDownloadQueueController.swift`, `YabaiApp/ReaderDestination.swift` and `FeatureReaderCore/{ReaderOpening,ReaderOpeningLayer}.swift` now check the queue and the actual stored document. The application owns the replacement job. The view owns the wait. Back remains available while fetching, failed attempts return to the error screen, and only a present file triggers a retry. The tests use a temporary queue database and simulated files and transport.

## Verification

The 21 new Swift Testing methods include 27 cases with parameters. Nine cover PDF, eleven comics, one shared layout, two cancelled pulls, and four replacement outcomes. App regressions are in `AppReaderCoordinatorAddedTest.swift` and `AppRemoteDownloadControllerAddedTest.swift`. No Kotlin tests were removed or weakened.

```sh
ios/scripts/kit-test.sh -j 5 --disable-automatic-resolution --no-parallel --filter '.*'
ios/scripts/kit-test.sh -j 5 --disable-automatic-resolution --skip-build --no-parallel --filter '.*'
xcodebuild -project ios/Yabai.xcodeproj -scheme YabaiUITests -configuration Release -destination 'generic/platform=iOS' -derivedDataPath "$d/dd" -clonedSourcePackagesDirPath "$d/packages" -disableAutomaticPackageResolution -skipPackageUpdates -jobs 4 CODE_SIGNING_ALLOWED=NO CURRENT_PROJECT_VERSION=4 build
git diff --check
```

Two full macOS package runs passed all reader tests. Each run included 3,709 tests across 28 bundles. There were 3,671 clean passes, three theme tests with nine previously marked known issues, 34 skips and one unexpected failure. The only failure was `LibraryPreferencesAdditionsTest.swift:86` in CoreCommonTests. The isolated test also failed. The implementation and the test match ios-port. This is the environment issue documented in `ios/AGENTS.md`. A standalone Foundation probe outside the app with three fresh temporary suites reproduced a false `UserDefaults.synchronize()` result on writes with successful in-process readback. This does not establish durable storage. The assertion remains intact.

Last lines of the second full run

```text
✔ Test run with 564 tests in 93 suites passed after 3.066 seconds.
Note: Some test targets reported failures:
  - CoreCommonTests (Swift Testing)
```

A later focused run exposed an intermittent failure in `fixRound1SettlingPreservesSecondHeldCurl`. Its frame loop also advanced the five-second image preparation deadline while real composition ran asynchronously. The isolated test passed 780 iterations without a delay. A temporary 20 ms delay for the final image reproduced the same two page assertions in seven of eight trials, each after 5,008 ms of simulated time. With the production sleep for image preparation and simulated frames for animation, all eight delayed trials passed. Removed the delay and repetition harness, retained both assertions and the clock correction. This experiment demonstrated a test timing problem and did not establish a dropped gesture on hardware.

The final focused run passed with 691 passes, ten existing skips and zero failures across five bundles.

```sh
ios/scripts/kit-test.sh -j 5 --disable-automatic-resolution --no-parallel --filter 'FeatureReaderComicsTests|FeatureReaderCoreTests|FeatureReaderPDFTests|FeatureReaderEPUBTests|AppReaderCoordinatorAddedTest|AppRemoteDownloadControllerAddedTest'
```

```text
✔ Test addedCancelledScopeDoesNotEnqueueOrReport() passed after 0.006 seconds.
✔ Suite AppRemoteDownloadControllerAddedTest passed after 0.221 seconds.
✔ Test run with 27 tests in 2 suites passed after 0.481 seconds.
```

The unsigned iPhone Release build succeeded with the production changes. Only test and report changes followed that build. The project version override is local to the command. No signing or installation was requested for this pass.

## Open verification

1. Run `W12ReaderFixesTests` and `W12ReaderSheetsTests` on a seeded simulator. Tests now check button centers, actual hit testing, PDF turns in both orientations, and EPUB and comic controls on return to portrait. These test sources passed syntax parsing only. The unsigned Release action compiled the app. No simulator, physical taps or VoiceOver were exercised here.
2. The intermittent local opening stall remains unconfirmed. The earlier W12 runs under load had three stalls in seven runs without a stack sample. A change to remote sync is insufficient evidence for closing this issue. W12 now logs elapsed time around the cover tap, viewport and opening dismissal. For a live run with the chosen simulator UDID, pipe the unfiltered W12 command's combined output into `python3 ios/scripts/watch-reader-open.py "$UDID" "$TRACE_DIR"` with shell pipefail enabled. The optional helper schedules a three-second sample after a 12-second delay if the viewport log has not arrived. It checks the simulator app and executable first. Test doubles verified timer cancellation, log passthrough and process matching. Live sampling still needs a simulator run. A delay includes automation overhead and hardware load.
3. On phone, turn, zoom and rotate a large PDF. Retry a replaced document and recheck completion after reopening. Repeat with photo-heavy CBZ and CBR files, LTR/RTL, double pages, slide and curl. Compare sharpness and memory pressure, and test low temporary storage. The existing RAR fixture does not establish real-image performance.
4. Keep landscape verification and the local stall in the port plan until the relevant runtime evidence is available.
