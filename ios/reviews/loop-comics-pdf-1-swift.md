# Shared reader controls on iPhone

**Two lines changed in `YabaiUI/LoopColors.swift`.** All 11 IDs already have fixed palettes. Paper's inverse ground alone differs from every dark palette. One lookup now respects the inverse palette, the other keeps the native accent pair from reverting to the light theme. `ReaderBarsOverDark.swift` adds `AppTheme.overDarkPages` with Kotlin's inverse pair and sRGB mixes. The frame scopes it to the bars.

## Handoff for comics and PDF

All entries are package-visible. Use the existing `ImmersiveReaderOverlay` and pass bar contents to the frame.

- `YabaiUI/LoopReaderPages.swift` adds `LoopPageLayout` (phone values from `LoopPageDefaults.kt`), `LoopPageTile(_:selected:action:picture:)`, `loopEdgeFade(_:length:)`, `LoopReaderZoomMap(window:)` and `LoopReaderZoomPillBody(position:map:onWholePage:)`. The tile and mask cover `ReaderPageTile.kt` and both edge fades.
- `FeatureReaderCore/ReaderControlsFrame+Views.swift` adds `ReaderPanelKind` (.none, .pages, .settings), `ReaderControlsFrame(panel:landscape:safeArea:darkBars:header:dock:panels:)`, `readerDockBottom(_:)` and `ReaderZoomPillPlace(barsVisible:safeArea:darkBars:pill:)`. Put the latter in the overlay's sheet slot. Both dark flags default to false. Width refreshes just the accessibility group. The measured dock sets toast and pill clearance.
- `ReaderDock+Views.swift` and `ReaderSlider.swift` cover `ReaderBars.kt` and `ReaderSlider.kt`. Use `ReaderLoopDock(stripVisible:strip:row:)`, `ReaderDockSeek(position:percent:label:reversed:accessibilityValue:onPreview:onSeek:onStep:)`, `ReaderDockFinish(identifier:action:)` (nil hides it), `readerSeekPage(_:_:)`, `readerPagePosition(_:_:)` and `readerPagePercent(_:_:)`. Pass the last visible zero-based index and count.
- `ReaderPageStrip+Views.swift` adds `ReaderPageStrip(ids:selectedIndex:reversed:identifier:item:)`. `ReaderPagesPanel+Views.swift` adds `ReaderPagesPanel(isOpen:ids:selectedPages:rightToLeft:slot:footer:identifier:currentIdentifier:onDismiss:onSelect:picture:)`. Selection runs when the dismissing content disappears. The phone sheet uses .contents (73%) and .start in portrait. The actual presenter puts .start on the left in landscape, so Pages uses .end there to meet the right-edge requirement.
- `ReaderSettingsPanel+Views.swift` adds `ReaderSettingsHeader(identifier:onDone:)` (pass the full close ID), `ReaderSettingsTabs(_:selected:onSelected:)`, `ReaderChoiceLabel(_:)`, `ReaderDiagramOption(label:drawing:selected:action:)`, `ReaderIconOption(label:icon:selected:action:)` and `ReaderPanelSlot.settings(for:)`.
- `ReaderPreviewTransform.swift` and `ReaderSettingsPreview.swift` add `readerPreviewTransform(window:safeArea:landscape:sheet:page:)` → `(scale: CGFloat, center: CGPoint)` and `readerSettingsPreview(_:transform:)`. Supply the full window, measured sheet height and fitted page size. Landscape reserves 360 points. The visual effect leaves layout intact.
- `ReaderZoomWindow.swift`, `ReaderZoomViewportState.swift` and `ReaderZoomPill+Views.swift` add `ReaderZoomWindow`, `state.window` and `ReaderZoomPill(position:window:onWholePage:)`. Pass `{ state.window }` so only the map observes panning. The generated collapse glyph matches Android.
- EPUB uses those controls in `EpubReaderChrome+Views.swift`, `EpubReaderScreenState.swift`, `EpubReaderPreferencesSheet.swift`, `EpubReaderPreferencesPane+Views.swift` and `EpubLayoutControls.swift`. It keeps its original conditional Finish and aliases the shared Done for the unchanged header test. The old controls remain available to comics and PDF.

## Checks and open work

The 12 specified Kotlin controls are covered above. Loop's 14-point gutter, 66-point thumbnails and 73% picker take precedence over older compact layout values. EPUB keeps its existing phone settings, safe-area offsets and VoiceOver actions. No new iOS-only API.

Android reader-core has 70 tests, 17 in the four relevant files. Ported all 3 navigation and 4 zoom cases, 4 slider cases and 2 compact preview cases. Compose range steps and its dedicated range test have no SwiftUI equivalent. Three Android preview cases for tablet clearance, density and width/height classes give way to phone geometry tests. The empty-window and letterbox assertions remain covered. The other 53 tests concern existing features.

`ReaderPageNavigationTest`, `ReaderSliderTest`, `ReaderPreviewTransformTest`, `ReaderZoomWindowTest`, `ReaderLoopControlsTests` and `ReaderBarsOverDarkTests` cover these ports plus VoiceOver metadata, sizing, safe areas, both directions, late thumbnail widths, picker placement and contrast across 11 themes.

**Device checks.** A clear rectangular tap target behind each padded bar takes gap taps without covering the controls or the page between bars. macOS cannot exercise the underlying UIKit touch views. Check those taps, VoiceOver after rotation, scrubbing and sheet motion, large text, Reduce Motion and actual pan redraws on iPhone. No simulator run or visual approval. No open design question.

**Port plan.** Record the shared controls and EPUB migration as brief 1. Leave comics and PDF integration and legacy removal open for the following briefs.

## Commands and results

The first Core-only and combined attempts stopped at a missing ZIPFoundation cache directory. SwiftPM then fetched the locked packages in the same build folder and the combined command passed. The final sandbox run reported 1,008 tests across the five targets, nine existing known theme issues and 12 skips (Android restoration, two Metal checks, nine comics platform or module exclusions). All 23 new tests and the existing dark-bar test passed separately. No baseline changes.

```text
lockf -k /tmp/yabai-heavy.lock scripts/kit-test.sh --filter 'ReaderLoopControlsTests|ReaderPageNavigationTest|ReaderPreviewTransformTest|ReaderZoomWindowTest|ReaderSliderTest|ReaderBarsOverDarkTests' --no-parallel
✔ Suite ReaderZoomWindowTest passed after 0.001 seconds.
✔ Test run with 24 tests in 6 suites passed after 0.717 seconds.

lockf -k /tmp/yabai-heavy.lock scripts/kit-test.sh --filter 'YabaiUITests|FeatureReaderCoreTests|FeatureReaderEPUBTests|FeatureReaderComicsTests|FeatureReaderPDFTests'
━ Test run with 252 tests in 44 suites passed after 3.064 seconds with 9 known issues.
✔ Test run with 47 tests in 8 suites passed after 2.990 seconds.
✔ Test run with 246 tests in 38 suites passed after 1.038 seconds.
✔ Test run with 153 tests in 30 suites passed after 0.784 seconds.
✔ Test run with 310 tests in 47 suites passed after 0.652 seconds.
```

`git diff --check` passed without output.
