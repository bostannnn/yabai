# Library fold · iPhone header and bar

**Port plan** — Slice 3, part 2. Only the debug gallery uses the new views. Part 3 can wire the page with one `LibraryFoldPage`, one `LibraryPileTouch` and the same `LibraryPileArt` for the layer and window. Supply the screen state to the window for grid actions. Measure from below the status bar to the bottom of the window, including any tab bar. Pass the top inset separately.

## Files

- `FeatureLibrary/LibraryPileLayer.swift` draws the full-window field, pile, press, focus ring, book-page source, loading shapes and shade. It includes the cover transform from `LibraryFoldState.kt`. A palette miss stays slate until the generation changes. Only missing artwork uses the drawn jacket's ink.
- `LibraryPileWords.swift` draws the nearby titles, byline, issue segments, facts and empty state. `LibraryPileWindow.swift` handles buttons, the menu, swipe, keyboard, VoiceOver and refresh tint. `LibraryFoldBar.swift` draws the small title and progress, fades the name and provides the count button.
- `LibraryFoldHeading.swift` takes the heading from `LibraryFoldList.kt` and the sheet edge from `LibraryFoldState.kt`. Use a full-width stack with the gutters inside the heading. The ground travels with the stack.
- `YabaiUI/LoopPileControls.swift` supplies Manrope styles, the transparent button, tap check, native preview menu and capsule glass. `YabaiApp/LoopPileGallery.swift` adds `-YabaiPileScene library` with all 14 `-YabaiFoldState` values.

## Platform choices

The five views follow the matching Kotlin files. The field stays full size behind the list. Pulling moves the covers and words down with the list. The bar reserves two tools because Search stays in the tabs. A long press opens the grid menu. The ellipsis opens details. The empty copy centers as a block so wrapped lines fit.

**Simulator and device checks** — The Mac cannot compile the iOS branches. Check the passive last-touch observer (`UIGestureRecognizerRepresentable`, `UIGestureRecognizer`, `UITouch`, `UIEvent`), scroll cancellation and context preview. Verify `UIViewRepresentable` finds the ancestor `UIScrollView` and changes only its `UIRefreshControl` tint using `UIColor`. Check VoiceOver actions, keyboard focus, sheet origin, safe areas, preset positions and motion on phone and tablet. No simulator or live screen changes in this part.

## Checks

Android's `LoopLibraryPileTest.kt` has 22 instrumentation tests. None was run or ported wholesale. They exercise a wired screen, dock and navigation. The Mac equivalents for this part are in `LoopPileHitTest.swift`, `LibraryFoldHeaderTest.swift` and `LoopLibraryGalleryTests.swift`. The renders use the gallery page and artwork with the native scroll view's children drawn directly. Large text uses the kit's phone preview scale.

Six Swift tests added. In the hosted window the layer, covers and titles had zero extra body calls during 30 fold frames and 30 swipe frames before the front changed. The 126 renders covered all states in Graphite, Paper and High Contrast at 393 pt and at accessibility2 on 320 and 393 pt. The small cover measured 34 pt wide at a 20 pt leading inset in both directions (geometry within 0.001 pt, raster tolerance 1 pt). Also checked missed palettes and generation changes, touch travel, row height and spacing.

The first run caught a literal padding expression. The half-fold test included the visible jacket in its text check and the cover check assumed exact pixel edges. Corrected the padding, isolated the text bands and measured at 4×. Two process samples showed existing import tests stalled at file metadata lookup in `LocalDocumentImportCopy.swift:81`. Stopped only that helper. No import changes.

```text
lockf -k /tmp/yabai-heavy.lock scripts/kit-test.sh --filter 'YabaiUITests|FeatureLibraryTests|YabaiAppTests'
Note: Some test targets reported failures:
  - YabaiUITests (Swift Testing)
  - YabaiAppTests (Swift Testing)
  - FeatureLibraryTests (Swift Testing)
```

The one serial retry with macOS file services available passed all three targets (918 tests, nine known issues in `AppThemeAddedTests`). `git diff --check` was silent. No open questions.

```text
lockf -k /tmp/yabai-heavy.lock scripts/kit-test.sh --filter 'YabaiUITests|FeatureLibraryTests|YabaiAppTests' --no-parallel
Build complete! (76,43 secs)
━ Test run with 267 tests in 46 suites passed after 4.728 seconds with 9 known issues.
✔ Test run with 134 tests in 24 suites passed after 19.612 seconds.
✔ Test queryReusesRowsButInvalidatesOnMeaningfulInputs() passed after 0.008 seconds.
✔ Suite QueryProjectionTests passed after 0.008 seconds.
✔ Test run with 517 tests in 97 suites passed after 34.556 seconds.
```
