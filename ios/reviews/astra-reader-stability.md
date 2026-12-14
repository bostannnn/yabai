# Shared reader stability

## Landscape controls

The prior W12 run recorded a 956 × 440 window with a chrome accessibility parent spanning x = 70…494. Back at x = 77 was inside. Settings at x = 837 was outside. The 42 pt actions and the 8 pt outer and 7 pt inner insets put the two buttons exactly where the 832 pt safe width predicts. The 424 pt parent width corresponds to the old 440 pt portrait proposal. That identifies the mismatch. The previous run did not independently record both SwiftUI geometry proxies.

In `FeatureReaderCore/ReaderChrome.swift:212–244`, the shared top bar and dock now have a contained accessibility group sized to the current safe proposal. A change to the usable bar width replaces the group so its accessibility bounds are calculated again. Scrim and panels are siblings. The view identities of the book, session, navigator and open panels stay unchanged. The dock can restart its thumbnail tasks when its width changes. No change to sort priority, title grouping, tab selection, page hit regions or reader gestures. No new iOS-only API.

The layout follows `ReaderChrome.kt:75–136,207–266` and `ImmersiveReaderOverlay.kt:119–150` in the Android reader core and the iPhone section of `docs/design/system/project/layout.md`. This is a SwiftUI accessibility repair. No Android changes or new Kotlin ports. The module has 52 Kotlin unit tests. I checked the relevant frame and opening paths, without re-auditing historical test ports or the unrelated curl and zoom code. No existing test was removed, skipped or weakened.

## Reader opening

I found no direct wait on the shared work coordinator in the seeded local EPUB or PDF opening path. `ReaderHost+Views.swift` holds a visit lease. The coordinator's background waits gate cover backfill, and visible-page waits gate comic prefetch and previews. Neither path establishes the cause of the intermittent main-thread stall in the earlier full W12 runs. A process sample from an affected run is still needed.

**Download recovery before integration, found by inspection.** For a damaged downloaded remote book, `ReaderOpeningLayer.swift:48–87` enters Fetching immediately on Download again. It retries only after observing the file disappear and reappear. This matches `ReaderOpeningLayer.kt:89–103,137–144`. If unlink fails, `AppRemoteDownloadController.deleteRemoteLocalFile` can report removal failure and return with the old file still marked downloaded. If a replacement job fails, the file can remain absent. In either case `ReaderDestination.swift:54–56` supplies only a Boolean and a start action, so this layer cannot tell the operation ended. A terminal result for that specific retry should return the user to the error screen with Back available. Fixed and tested in the [integration pass](astra-reader-integration.md). This path requires a remote download and cannot explain the local seed failures.

## Checks and plan

Added `FeatureReaderCoreTests/ReaderCoreScreensRenderTest.swift:28`, one Swift test named `rotatedBars`. A single renderer draws the shared overlay at 440 × 860, 832 × 419, then 440 × 860. It checks the painted action center at each size with glass disabled. The Mac render test cannot check UIKit accessibility hit testing.

Local checks from the assigned worktree passed with no diagnostics.

```sh
swiftc -frontend -parse ios/YabaiKit/Sources/FeatureReaderCore/ReaderChrome.swift ios/YabaiKit/Tests/FeatureReaderCoreTests/ReaderCoreScreensRenderTest.swift
git diff --check ios-port -- ios/YabaiKit/Sources/FeatureReaderCore ios/YabaiKit/Tests/FeatureReaderCoreTests
```

The [integration report](astra-reader-integration.md) records the SwiftPM and Xcode results. Run `ios/scripts/kit-test.sh --filter FeatureReaderCoreTests` and W12 before signing off queue line 77. Verify Back and Settings in EPUB and comics, Back and Next/Previous in PDF, then repeat in portrait. Check that the actual controls are hittable and the trailing action center is inside the accessibility parent. I did not run the simulator, a phone or VoiceOver. Keep the intermittent opening stall as a separate question pending evidence.
