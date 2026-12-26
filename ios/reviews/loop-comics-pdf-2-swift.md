# Loop comic reader on iPhone

No shared edits needed for comics. The PDF work in the same checkout is separate.

- `ComicsReaderChrome+Views`, new `ComicDockPosition` and `ComicReaderDisplayTitle` follow the Kotlin chrome, dock and title files. Dark bars keep the subtitle in both orientations. Scrubbing moves the labels and strip. VoiceOver steps a spread. Only the settled last page offers Finish, through `navigatePastEnd`. Removed the old panel enum in `ComicsReaderChrome.swift`.
- `ComicPagePreviewStrip` and `ComicPagesPanel` (logic and views) cover their Kotlin counterparts plus `ComicPreviewPicture` and `ComicPreviewLoading`. One tile per spread, one picker cell per page, both pages marked. Kept the prefetch, retry and work gates. Removed the old thumbnail layout and redundant subtitle.
- `ComicsReaderPreferencesSheet+Views` follows the Kotlin sheet. Scroll keeps Direction and Hide page numbers, with the two hints. `ComicsReaderEntry+Views` and `ComicsReaderScreenState` cover the entry, overlay and zoom pill. Settings transform the existing surface using its visible fitted size. `ComicsPagedReaderSurface`, `ComicsReaderSpreadLayout+Views` and `ComicPageViewportState` supply the settled viewport. The map observes pan directly.
- Phone choices follow ReaderPages and Loop over the older compact rules. The strip uses 66 pt pictures with a 1 pt gap, Pages opens at 73%, settings at 61% or in the 360 pt side panel. Whole page uses the existing iPhone reset animation for scale and pan. Scroll has no zoom. No new iOS-only API. No open design question.

## Verification

Android has 178 tests in reader-comics (148 local and 30 instrumentation). The 8 ComicReaderDisplayTitleTest, 3 ComicsReaderChromeLabelsTest and 10 ComicPageViewportStateTest cases are covered, including the new writer, repeated title, spread position and map cases. Adapted all 5 ComicsReaderControlsTest cases to Swift Testing. No scoped skips. Added a live preview geometry and identity test, and checked that pan and reset frames leave screen observation alone. Updated ComicSettingsHeaderTests, ComicsSliderTests, AddedComicsParityTests, AddedComicsScreensTest and FixRound1ComicsScreensTest. Other Kotlin files and tests were outside this controls change. The nine existing comics skips cover six Android URI cache cases, an app-level progress summary, a live Metal capture and an activity stop.

`YabaiUITests/LoopFormatTests.swift` now taps Done in comic settings and checks the picker, Whole page and Finish identifiers. No simulator run. Verify actual touches between controls, slider release, sheet motion, safe areas and rotation, VoiceOver steps, zoom and left-edge Back on iPhone.

**Port plan**

Record brief 2 as the comic reader's migration to the shared controls. Leave iPhone walkthrough and visual approval pending.

## Commands

The first two runs used the comics filter. The first stopped at Swift's diagnostic for the optional Finish callback. After an explicit guard, the second found integer division in the expected slider fraction in both directions. The combined run passed after making the expectation a Float. It reported nine known UI issues and the existing ZIPFoundation watchOS warning. No baseline changes.

```text
lockf -k /tmp/yabai-heavy.lock scripts/kit-test.sh --filter 'FeatureReaderComicsTests'
error: Build failed
error: fatalError

lockf -k /tmp/yabai-heavy.lock scripts/kit-test.sh --filter 'FeatureReaderComicsTests'
✘ Test run with 321 tests in 48 suites failed after 0.525 seconds with 2 issues.
  - FeatureReaderComicsTests (Swift Testing)

lockf -k /tmp/yabai-heavy.lock scripts/kit-test.sh --filter 'FeatureReaderComicsTests|FeatureReaderCoreTests|YabaiUITests'
━ Test run with 252 tests in 44 suites passed after 2.784 seconds with 9 known issues.
✔ Test run with 153 tests in 30 suites passed after 0.522 seconds.
✔ Test run with 321 tests in 48 suites passed after 0.458 seconds.
```

Scoped `git diff --check` passed without output.
