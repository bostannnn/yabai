# Library fold trial

The choice for slice 3 was made from the recordings afterwards: see "The iPhone's trial" in `LIBRARY_BUILD.md`. This is a Debug trial only.

- `YabaiRoot.swift` checks the trial before the gallery and app startup. Use `-YabaiFoldTrial page` or `-YabaiFoldTrial behind`, optionally with `-YabaiFoldMarks` and `-YabaiPileGallery <folder>`. Defining `YABAI_FOLD_TRIAL` in Debug defaults to page.
- `LoopFoldTrial.swift` shares the 12-book pile, 500 cells, snap, controls and frame counter. The gallery's catalogue and pixel helper are private, so the trial repeats its 24 entries and sampling step. Each cell decodes its own thumbnail off the main actor, keyed by list index. Missing files get in-memory JPEGs drawn once. The cache holds about three screens.
- `LoopFoldTrialPage.swift` pins the first row with scroll-space visual effects. A clipped copy above the list becomes opaque at the bar in the same effect. The kit takes a closure for gathering, so only the neighbours use a geometry callback and may trail by a frame. The front cover, words, bar and marks use visual effects.
- `LoopFoldTrialBehind.swift` keeps the header outside the scroll view. Its modifiers read one observed offset. A fixed mask cuts the list at the bar. Both ways put magenta on the heading itself, cyan at the header's estimate of that edge and yellow at the front cover's centre.

`LibraryFoldMetrics.kt` and `LibraryFoldState.kt` at `b69f5853` supplied the motion and snap numbers. The trial fixes the open cover at 160 points and uses native scroll settling. No Kotlin module or tests were ported.

## What remains

Two new `LoopFoldTrialTests.swift` cases require a Loop QA iPhone simulator. Check the held-drag screenshot timer, the six pairs of throws per mode, the slow drag, half-release snap, safe areas, swipe handoff and first-book tap. The simulator tests and iOS-only counter were reviewed in source only. The counter compares successive `CADisplayLink` timestamps to 1.5 times the previous target interval in common modes, requesting up to 120 Hz via `CAFrameRateRange`. Measure actual pacing and strip separation frame by frame on the phone.

## Package checks

The sandbox run of `lockf -k /tmp/yabai-heavy.lock scripts/kit-test.sh --filter 'YabaiAppTests|YabaiUITests'` hit file-type lookup error −10813 in existing import tests and two assertions in the concurrent pile RTL work. Stopped the stalled import helper. Its last lines were

```text
Note: Some test targets reported failures:
  - YabaiUITests (Swift Testing)
  - YabaiAppTests (Swift Testing)
```

Serial rerun with macOS file services available, after the shared pile update. Both targets and all three source-rule suites passed. Three existing benchmark tests were skipped. All nine known issues are in `AppThemeAddedTests`.

```text
lockf -k /tmp/yabai-heavy.lock scripts/kit-test.sh --filter 'YabaiAppTests|YabaiUITests' --no-parallel
━ Test run with 252 tests in 44 suites passed after 4.633 seconds with 9 known issues.
✔ Test run with 133 tests in 23 suites passed after 17.969 seconds.
```
