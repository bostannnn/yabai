# Library slice 2 on iPhone

The kit and debug gallery are ready for a simulator check. The production Library still uses its existing header.

## Files and parity

- In YabaiUI, `LoopCoverTones.swift` and `LoopCoverField.swift` port the matching Kotlin files. All 421 fixture covers match exactly, with zero differing channels. `Package.swift` bundles the supplied `YabaiUITests/Fixtures/LoopCoverTones.json`.
- `AppCoverPilePose.swift`, `AppCoverPileTurns.swift`, `AppCoverPileState.swift` and `AppCoverPile.swift` port the four matching Kotlin files. `AppMotion.swift` adds the spring. `AppHorizontalScrub.swift` forwards release velocity while preserving its existing callers. The pile owns the current list bounds. Pass the count alongside the state and read scroll progress in the gathered closure.
- `AppBookType.swift` ports the two comic steps and optional real issues. `KitGallery.swift` and `ComponentRenderTest.swift` show both pile positions and six stacks in Graphite, Paper and High Contrast.
- `YabaiApp/LoopPileGallery.swift` and `YabaiRoot.swift` provide the debug launch path without bootstrap. `FeatureLibrary/LibraryCoverPalette.swift` exposes the existing swatch function within the package. The gallery uses the 24 Android entries and the phone layout only.

## Checks and differences

All 12 Kotlin unit tests are covered in `AppCoverPilePoseTest.swift` (8) and `LoopCoverTonesTest.swift` (4 including the fixture). Added negative ties and wraparound, ink in every theme, manual clock checks in `AppCoverPileStateTest.swift`, a hosted body and placement counter in `AppCoverPileWindowTest.swift`, and pixel comparisons in `LoopCoverPileRenderTest.swift`, including the previous default comic stack. The two Android instrumentation tests are split between those Mac checks and the two simulator tests in `YabaiUITests/LoopCoverPileTests.swift`.

Reduce Motion uses a 90 ms fade out and 210 ms fade in instead of Android's instant change. The field blends across the entire fade. SwiftUI uses a cached image for both casts and a timer on macOS. The prototype's accent fallback and late colour change give way to the Kotlin leading hue, neutral slate and full swipe blend as specified.

Simulator checks remain for the iOS display link (`CADisplayLink`, `CACurrentMediaTime`, `CAFrameRateRange`, common modes and target timestamp), UIKit pan velocity and scroll handoff, the safe area, real JPEG swatches and the captures. Use a Loop QA simulator with `LOOP_PILE_COVERS` pointing to the pictures. XCTest has no general VoiceOver increment gesture for a custom adjustable element. Check the spoken value and end stops manually. The pure step test covers the bounds. Actual refresh rate needs a device.

## Verification

The locked parallel run stalled in document import. The sandboxed serial retry hit repeated 30-second waits in the same import setup. I stopped the blocked helpers and repeated the group with macOS file services available. All 869 tests passed, with nine existing theme issues. No import code or timeouts changed.

```text
lockf -k /tmp/yabai-heavy.lock scripts/kit-test.sh --filter 'YabaiUITests|FeatureLibraryTests|YabaiAppTests'
Note: Some test targets reported failures:
  - YabaiAppTests (Swift Testing)

lockf -k /tmp/yabai-heavy.lock scripts/kit-test.sh --filter 'YabaiUITests|FeatureLibraryTests|YabaiAppTests' --no-parallel
LoopCoverTones: 0 of 421 covers differ, 0 channels
━ Test run with 252 tests in 44 suites passed after 4.613 seconds with 9 known issues.
✔ Test run with 133 tests in 23 suites passed after 18.179 seconds.
✔ Test queryReusesRowsButInvalidatesOnMeaningfulInputs() passed after 0.008 seconds.
✔ Suite QueryProjectionTests passed after 0.008 seconds.
✔ Test run with 484 tests in 91 suites passed after 34.200 seconds.
```

`git diff --check -- .` and the byte comparison of the two fixture files exited cleanly. The hosted check showed changing pictures with unchanged body and placement counts. The RTL pixel check caught a double reversal, now fixed. SwiftUI mirrors the pile offset itself. The default comic stack matches the old drawing pixel for pixel in both directions. I inspected the three kit renders. The phone gallery uses the kit's existing spine, jacket and caption weight, so compare those details with Android on the simulator.

**Port plan update.** Record Library slice 2 as implemented in the iPhone kit, with Mac checks complete and simulator captures, gestures and VoiceOver still pending. No production screen change or version bump. No open design questions.
