# Loop local verification · 14 December 2026

[Comparison gallery](index.html) · [Acceptance log](../../STATUS.md) · [Changed files](files.txt)

## Build 8 and the following panel changes

The in-place installation ran first. `./ios/scripts/install.sh` returned `Last verified Yabai build 8. Profile expires 2026-12-19 20:03:52 MSK.` The physical device still has that version. Everything in this section after installation was checked locally. No account credentials or changes to signing settings were required.

### Scope

The Android and Swift files in [the change list](files.txt) include the previous Library corrections. The new pairs are DownloadsSheet, DownloadEntry, TransferProgress, LibraryFacetButtons, LibraryFilterRow, filter overview and section views, shared book rows, prominent sheet headings and LoopCatalogControls. Android's LoopFacetButton corresponds to the existing SwiftUI kit choices. The Kotlin shell consumes the new live button state in UnifiedReaderScaffold and SwiftUI in LibraryTopBar. The two Kotlin source adapters use a shared HttpStatement extension so Ktor retains the caller's progress callback. Swift already calls writeDocumentBody inside the task-local scope. No Kotlin module was ported or removed. There is no new external package, schema or preference key.

### Verification

- The Android debug and test APKs built. The API 33 run of LoopRecoveryTest, LoopCatalogTest, LoopShelvesTest, LoopAmbientTest and LoopBookHostTest ended with `OK (14 tests)`. Cases include selection, clearing, the active 33% stop control, Retry, Read and retaining files on clear. This run preceded the network callback change. The installed offline app provided the empty queue, live filter results and scale captures. The nonempty queue comes from the production Compose view mounted in a test activity.
- After the transport fix the Android rebuild, both APKs, static analysis and nine JVM suites ended with `BUILD SUCCESSFUL in 1m 53s`. Of 698 reported cases, 687 passed and 11 optional IosFixtureWriterTest exports were skipped (one network, five Kavita, five Grimmory). No test failed. The export directory was unset. All 66 Downloads tests ran. The three kit source-rule suites passed on Swift. The DownloadsSheet Android spacing baseline was reduced to remove obsolete exceptions.
- The wider Android pass then added one sizing case. The combined latest JVM results are 688 passed, 11 optional skips and no failures. The incremental rebuild ran `./gradlew --offline --max-workers=2 :app:assembleDebug :app:assembleDebugAndroidTest :feature:library:testDebugUnitTest :feature:library:detekt` and ended with `BUILD SUCCESSFUL in 17s`. All 228 Library tests ran. At 2560 × 1600 and 320 dpi the installed app restored the open dock. The before, intermediate, corrected and filtered captures are in [Android tablet](index.html#tablet-filters). At 1080 × 2340 and 440 dpi the final API 33 run of LoopShelves, Ambient, Recovery, Journal, Catalog, BookHost, ListEditor, Navigation, Import and SourceFlow ended with `OK (24 tests)`. The temporary emulator, iPhone simulator and loopback server have been shut down.
- Swift used the macOS SwiftUI mounting harness for the loaded queue and populated filter controls. The 46% capture comes from the same LiveTransfers and BodyProgress callbacks used during a download. This is separate from simulator evidence. A mounted render check detected a seven-point chip displacement. Restoring a centered divider in the original gap fixed it. The focused run including the loopback test passed 569 cases across five groups (9, 22, 409, 114, 15). The network group ended with `Test run with 15 tests in 2 suites passed`. Added matching Swift and Kotlin cases for run weighting and stale, unknown and committed samples, plus the paired loopback checks. The Swift render, XCTest and Android Compose cases exercise their own native hosts.
- A real response on 127.0.0.1 exposed a lost Kotlin coroutine listener. The partial file was present but there were no progress samples. Capturing the listener before entering Ktor's response context fixed the failure. Both URLSession and Ktor then rejected the connection closing halfway through the declared 65,536 bytes, overwrote the staging file correctly on retry, emitted intermediate progress, and preserved an unknown total without Content-Length. Persistent queue recovery and HTTP response handling are separate tests. This is not a full provider or remote account run.

- iPhone 17 simulator with iOS 27.2 and synthetic local documents. First launch, PDF and CBZ passed. The first EPUB showing an error and a premature Back during restore are recorded in the gallery and status. After the reader had restored, the rebuilt simulator app passed `test8ResumedReflowableBook` and `test9LocalPanels` with `TEST SUCCEEDED`. The latter exercised Downloads, shelf visibility, ordering, format selection and Clear all. Reinstalling only the disposable simulator app then passed `test1FirstLaunchAndLocalLibrary` and `test8ReflowableBook` with `TEST EXECUTE SUCCEEDED`. The tests use XCTest, XCUIScreen, simulated Files and UIDevice orientation. No new iOS-only production API was needed. The recommended port plan update is to record the new transfer, facet and scale controls, keep cold EPUB opening under observation and leave device acceptance open.

To repeat the transport check, run `python3 docs/design/loop-system/implementation/native/loop-fixes/transfer-fixture.py` from the repository root. In a separate shell set `YABAI_LOOPBACK_TEST_PORT` to the printed port and export it. The server binds to loopback only. Stop it with Control-C when done. The paired checks opt out if no fixture port is supplied.

```sh
./gradlew --offline --max-workers=1 :core:network:test --rerun :core:network:detekt
./gradlew --offline --max-workers=1 :app:assembleDebug :app:assembleDebugAndroidTest :feature:downloads:testDebugUnitTest :core:network:test :core:ui-components:testDebugUnitTest :feature:library:testDebugUnitTest :feature:journal:testDebugUnitTest :feature:settings:testDebugUnitTest :feature:reader-core:testDebugUnitTest detekt :data:kavita:test :data:grimmory:test
ios/scripts/kit-test.sh --jobs 2 --no-parallel --filter 'FeatureDownloadsTests|FeatureLibraryTests|StreamingDownloadSupportTest|LoopbackTransferTest|AppFrameTests|DesignSystemRuleTest|FeatureMaterialImportRuleTest|AppLayoutRuleTest'
```

### Earlier pass before the installation

## Scope and build

The reference is the Loop system in this checkout. The baseline is the local main commit ab43e50b. The native changes are uncommitted. The attached file list covers the two native trees, including new files. No third-party package was added. The downloads features use the existing core network modules for in-memory byte samples. No preferences, production databases or accounts were migrated.

The Kotlin and Swift changes address the same review findings in their existing modules. This is a UI correction pass in two working products. It does not port an additional Kotlin module or claim a one-to-one port of its tests. Android still has System Dynamic, its source drawer and update path. iOS still has its search destination, independent navigation stacks and existing active-book shelf order. SwiftUI uses the iOS navigation and tab bar visibility APIs and safe area insets. The iPad test also uses device orientation and the Files picker. The next iOS port plan entry should record the native review fixes, with runtime acceptance still open.

## Reproduction and results

- Android debug build with the installed JDK 21 and Gradle cache. The final assembly and analysis ended with `BUILD SUCCESSFUL`. The two lowered UI rule baselines remove three obsolete Settings file entries. The counts for remaining files did not increase.
- The seven selected JVM suites reported 533 cases. 532 passed. The only skip was the optional `IosFixtureWriterTest.sameOriginUrls` export, which requires an explicit output directory. Network had 5 passes, UI 36, downloads 65, Library 227, Journal 89, Settings 55 and reader core 55.
- API 33 Compose instrumentation ended with `OK (24 tests)` for LoopShelves, Ambient, Recovery, Journal, Catalog, BookHost, ListEditor, Navigation, Import and SourceFlow. The host captures use fixtures. A separate installed-app pass on the same disposable emulator caught an opaque LibraryRoute layer. The Android motion frames come from the rebuilt app after removing that layer and fixing system icon and Offline label contrast. The interaction suite predates those last two adjustments.
- The focused Swift run passed 323 tests across the selected groups including the former cached-cover failure. The System appearance test previously sampled an obsolete thumbnail. It now checks the rendered background under both appearances, fixed Paper and Graphite, and the system tile model. After the shared control cleanup, the three UI source-rule suites re-read disk and reported `Test run with 9 tests in 3 suites passed`. These counts cover separate runs.
- The unsigned simulator tests used YabaiUITests, Debug, parallel testing off. On iPhone the direct missing-file flow ended with `TEST SUCCEEDED`. The first attempt selected a same-named label behind Files. The test now specifically taps a file cell. The follow-up resume, audit and tab checks ended with `TEST EXECUTE SUCCEEDED`. They used a real four-page PDF from the simulator's local Files provider. The iPad first launch, PDF and wide filter tests passed with 0 failures before the rail adjustment. The rebuilt iPad test verified Add a server was available, opened and closed the panel and went to Lists and back to Local. It ended with `TEST SUCCEEDED`.
- The older browser evidence covers design examples only. The gallery distinguishes offline Android activity captures from the Compose test host. The remote provider flow, persistent recovery across a real network drop, speech output, device battery draw and the equivalent Android document pass remain unverified.

```sh
./gradlew --offline --max-workers=2 :app:assembleDebug :app:assembleDebugAndroidTest \
  :feature:downloads:testDebugUnitTest :core:network:test :core:ui-components:testDebugUnitTest \
  :feature:library:testDebugUnitTest :feature:journal:testDebugUnitTest \
  :feature:settings:testDebugUnitTest :feature:reader-core:testDebugUnitTest detekt --continue
ios/scripts/kit-test.sh --jobs 3 --no-parallel --filter 'LoopReadingTests|FeatureDownloadsTests|StreamingDownloadSupportTest|clearKavitaCovers|FeatureSettingsTests|FeatureLibraryShelvesTests'
ios/scripts/kit-test.sh --jobs 3 --no-parallel --skip-build --filter 'DesignSystemRuleTest|AppLayoutRuleTest|FeatureMaterialImportRuleTest'
```

The last iPhone simulator run covered the damaged archive with picker cancellation, CBR and CBZ thumbnails and selection of page 2, and EPUB rendering and chapter navigation. All four passed with `TEST EXECUTE SUCCEEDED`. The last EPUB screenshot also shows the finish sheet over the second chapter.

## Motion samples

The comparison uses the full-resolution first and later PNGs in the gallery, decoded to sRGB. Each rectangle is given as left, top, right, bottom in physical pixels with exclusive right and bottom bounds. A pixel counts as changed if any RGB channel changed. The samples exclude clocks. The result says nothing about every other pixel in the frame.

| Capture | Toolbar | Reading pane | Shelf |
|---|---|---|---|
| iPhone 1206 × 2622 | 370,185,842,310 · 57,834 changed | 80,420,710,960 · 308,020 changed | 148,1250,350,1450 · 0 changed |
| Android 1080 × 2340 | 65,220,580,315 · 48,925 changed | 40,400,600,805 · 204,727 changed | 90,1350,300,1500 · 0 changed |

Run `xcrun swift verify-motion.swift` from this folder on macOS to repeat the six checks. For this fixture the check requires more than one third of each light sample to change by more than four RGB levels and the shelf sample to be identical. This local regression check would reject the covered Android header. The measurements use the final iPhone rebuild, after its tab navigation and accessibility rerun passed.
