# Slice 49 — reader frame, curl surface and navigation screens

Implemented the shared reader UI in `FeatureReaderCore`, the phone navigation UI in `FeatureNavigation`, and the required reader primitives in `YabaiUI`. The four requested offline test commands pass. Native iOS branches have not been built for a simulator, as instructed. The Metal pixel test is present but skipped here because the sandbox exposes no Metal device; runtime shader compilation and GPU output therefore still require verification outside the sandbox.

## 1. Files created or changed

All paths below are relative to `ios/`. No Android, external Markdown, generated tokens/icons, app signing, branches or dependencies were changed.

- `YabaiKit/Package.swift`: added `YabaiUI` to the two feature targets and their test targets only. Metal is a Swift string compiled at runtime; no resource rule is needed.
- `YabaiKit/Sources/FeatureReaderCore/`: added `ReaderChrome.swift`, `ReaderOverlayTokens.swift`, `ReaderPanelFooter.swift`, `ReaderFactorySupport.swift`, `ReaderSessionLifecycle.swift`, `ReaderZoomGestures.swift`, `ReaderOpeningLayer.swift`, `ReaderTouchSource.swift`, `ReaderDisplayLinkFrameClock.swift`, and the six view halves `ReaderOpening+Views.swift`, `ReaderPageNumbers+Views.swift`, `ReaderDockProgress+Views.swift`, `ReaderHost+Views.swift`, `ImmersiveReaderOverlay+Views.swift`, `ReaderDocument+Views.swift`.
- `YabaiKit/Sources/FeatureReaderCore/Curl/`: added `PageCurlShader.swift`, `PageCurlSurface.swift`, `PageCurlDragGesture.swift`, `PageCurlDragSession.swift`.
- Existing `ReaderOpening.swift`: added observable `colors`. Existing `ReaderZoomViewportState.swift`: extracted the existing Bezier calculation into `readerCubicBezier`; its original easing delegates with the same control points and arithmetic. No existing logic member needed wider visibility and no existing state behavior was intentionally changed.
- `YabaiKit/Sources/FeatureNavigation/`: added `SourceNavigationFrame.swift`, `SourceNavigationMenu.swift`, `SourceOrderSettingsGroup.swift`.
- `YabaiKit/Sources/YabaiUI/`: added `ReaderPageColors.swift`, `AppReaderProgressTrack.swift` (also contains `AppMovingLine`). Changed `AppBookType.swift` to make the existing `coverShadow` modifier public. Changed `AppFloatingPanel.swift` to accept optional `windowHeight` and default-true `showsScrim`; defaults preserve its existing callers.
- `YabaiKit/Tests/FeatureReaderCoreTests/`: added `ReaderChromeDefaultsTest.swift`, `PageCurlDragSessionTest.swift`, `ReaderZoomGesturesTest.swift`, `PageCurlDragGestureTest.swift`, `ReaderSessionLifecycleTest.swift`, `PageCurlMetalTest.swift`, `ReaderCoreScreensRenderTest.swift`. Changed the disabled platform gate in `PageCurlMathTest.swift` into an active Metal-gate test.
- `YabaiKit/Tests/FeatureNavigationTests/SourceNavigationScreensTest.swift`: added navigation UI-model tests.
- This report: `reviews/reader-core-screens-swift.md`.

## 2. Kotlin coverage and declaration map

Read every main file and every test in both Kotlin modules before implementation, including the already ported logic. The table inventories every declaration in the UI/mixed files. Rows for a type include its constructor, fields, cases, methods and private implementation helpers unless explicitly split out. Paths in the Swift column are relative to the owning target's `Sources` directory.

### FeatureReaderCore

| Kotlin file | Kotlin declarations | Swift destination / adaptation |
|---|---|---|
| `ReaderChrome.kt` | `ReaderTopBar`, `ReaderDock`, `ReaderBarButton` | `ReaderChrome.swift`, same public views, kit buttons and icons. |
| | `ReaderPanelSlot`, `ReaderChromeFrame`, `ReaderPanel` | Same file; safe-area geometry and dock reach are explicit. `ReaderPanel` delegates to `AppFloatingPanel`'s phone resolver. |
| | `ReaderChromeDefaults`, all dimensions, `barShape`, `stripThumbnailHeight` | Same file; named defaults and rounded glass shape. Phone uses Compact branches, including landscape. |
| | `Modifier.readerChromeSurface` | Same file, private glass modifier using the kit's glass support and overlay theme. |
| `ReaderOverlayTokens.kt` | `ReaderOverlayColors`, `ReaderOverlayShapes`, `ReaderOverlayTokens`, `readerOverlayTokens` | `ReaderOverlayTokens.swift`, values from `AppTheme` and generated shape tokens. |
| `ReaderPanelFooter.kt` | `ReaderPanelFooter` | `ReaderPanelFooter.swift`, kit divider and token typography/spacing. |
| `ReaderFactorySupport.kt` | `formatReaderFactory`, anonymous implementation's `supports`, `chrome`, `Content` | `ReaderFactorySupport.swift`, `FormatReaderFactory` and forwarding function. |
| `ReaderSessionLifecycle.kt` | `rememberReaderActiveSessionTracker` | `ReaderSessionLifecycle.swift`, tracker factory; caller retains observable state and supplies `TaskScope`. |
| | `rememberReaderSessionLifecycle`, remembered close callback, lifecycle observer and Back handler | `ReaderSessionLifecycle`, `ReaderSessionLifecycleEffect`; `scenePhase`, explicit close, disappear fallback. Close action preference joins the host's opening/error/standard Back to the same lifecycle. |
| `ReaderZoomGestures.kt` | `ReaderPanAxis`, `detectReaderZoomGestures` | `ReaderZoomGestures.swift`: pure `ReaderZoomGestureMachine`; `ReaderTouchSource.swift`: view modifier and shared native input. |
| | `ReaderZoomGestureMode`, `isActive`, `Offset.isFinite`, `primaryAxis`, `primaryAxisDelta` | Same pure machine and geometry helpers; undecided, yielded, pan and transform transitions retained. |
| `ReaderOpeningLayer.kt` | `ReaderOpeningLayer` | `ReaderOpeningLayer.swift`, including download removal/reappearance before retry. |
| | `ReaderOpeningContent`, `ReaderOpeningLine`, `ReaderErrorContent` | Same file; `ReaderOpeningLayout` preserves weighted spacers; line animation uses kit `AppMovingLine`; error uses `AppEmptyState` and kit buttons. |
| | `appReaderPageColors` | Same file, public app-theme fallback. |
| | `ReaderOpeningWordsDelayMillis`, `ReaderOpeningLineSegment`, `ReaderOpeningLayerTag`, `ReaderErrorTag` | Same file, named defaults/identifiers; 600 ms and 0.34 preserved. |
| `ReaderOpening.kt` | `ReaderOpeningState.colors`, `LocalReaderOpening`, `ReportReaderOpening` | `ReaderOpening.swift` and `ReaderOpening+Views.swift`; `EnvironmentValues.readerOpening` and report view. |
| | `ReaderOpeningStep`, `ReaderOpenFailure`, `ReaderOpenStatus`, other state members, `readerOpeningWords`, `title`, `reason`, `ReaderErrorAction`, `readerErrorActions`, `ReaderDownloadAgain` | Existing slice-13 implementations retained. |
| `ReaderPageNumbers.kt` | `ReaderPageNumbers`, `ReaderPageNumberLabel`, `ReaderPageNumberPills`, `ReaderPageNumberChoiceRow` | `ReaderPageNumbers+Views.swift`; custom Layout calls existing clamping logic; kit choice controls. |
| | `ReaderPageNumberChoices`, `ReaderPageNumberPillContainer`, `ReaderPageNumberPillText` | Same view file; Show/Hide order and RGBA values retained. |
| | `ReaderPageNumber`, `ReaderPageNumberStyle`, `readerPageNumberLeft` | Existing `ReaderPageNumbers.swift` retained; view file adds `ReaderColor`/`AppRGBA` conversion. |
| `ReaderDockProgress.kt` | `RowScope.ReaderDockProgress`, `ReaderDockDefaults` | `ReaderDockProgress+Views.swift`; row/slider dimensions retained; custom drawing/input delegated to `AppReaderProgressTrack`. |
| | `orientReaderProgress`, `ReaderProgressFillRange`, `resolveReaderProgressFillRange`, `resolveReaderProgressSelection` | Existing logic retained and used by the view. |
| `ReaderHost.kt` | `ReaderScreenFactory`, `supports`, `chrome`, `Content` | `ReaderHost+Views.swift`, associated-View protocol with erasure for a heterogeneous factory list. |
| | `ReaderHost`, `ReaderWorkEffect`, `ReaderWindowEffect` | Same file; first supporting factory, opening environment, per-visit lease, standard safe-area top bar, iOS window and pop-gesture effects. |
| | `ReaderChrome`, `ReaderNavigationActions` | Existing logic retained. |
| `ImmersiveReaderOverlay.kt` | `ReaderOverlayState`, fields and `show`/`hide`/`toggle`, `ReaderOverlayStateSaver` | Existing logic and `ReaderOverlaySavedState` retained. |
| | `rememberReaderOverlayState` | Swift ownership is caller `@State` of the existing state class, with its saved-state initializer; no Compose remember runtime. |
| | `ImmersiveReaderOverlay`, `LocalReaderDockReach`, `ReaderToastGap`, `ReaderToastPageClearance` | `ImmersiveReaderOverlay+Views.swift`; keyed cancellation-aware auto-hide task, environment reach, pure toast placement, 12/44-point gaps. |
| `ReaderDocument.kt` | `rememberReaderDocument` | `ReaderDocument+Views.swift`, `ReaderDocumentLoader`, `.task(id:)` keyed by item, URI, provider identity and attempt, using the existing producer. |
| | `ReaderDocumentState`, `cacheKey`, `readerFileMissingFailure`, `readerOpenFailureOf`, `openingStep` | Existing logic retained. |
| `curl/PageCurlShader.kt` | `PageCurlAgsl`, all shader functions/constants | `Curl/PageCurlShader.swift`, `PageCurlMetalSource`: MSL pixel-space translation with the same branches, math and constants. Runtime library cached once. |
| `curl/PageCurlSurface.kt` | `PageCurlFrames`, `pageCurlFrames` | `Curl/PageCurlSurface.swift`; four `CGImage`s, identity equality and cached GPU textures. |
| | `PageCurlState`, `edge`, `snapTo`, `animateTo`, `animateAlong`, `reset` | Same file; optional edge represents Unspecified; injected `ReaderFrameClock`, Kotlin durations and shared Bezier implementation. |
| | `DefaultPageCurlBackTint`, `PageCurlSurface`, `isPageCurlShaderSupported` | Same file; tint channels 0.965/0.955/0.94; device plus successful library/pipeline gate; unavailable renderer draws outside unchanged. |
| | `PageCurlShaderSurfaceApi33` | `PageCurlMetalRenderer`, coordinator and iOS/macOS `MTKView` representables in the same file. |
| | `rememberPageCurlBitmapShader`, `RuntimeShader.setRectUniform` | Texture cache with clamp-to-edge pixel sampling and `SRGB: false`; pure `pageCurlUniforms`/`PageCurlUniforms` replaces Canvas uniform setters. |
| `curl/PageCurlDragGesture.kt` | `PageCurlDrag`, `turn`, `grab`, `awaitReady` | `Curl/PageCurlDragGesture.swift`, same protocol and forwarding default ready implementation. |
| | `Modifier.pageCurlDragGesture` | Pure `PageCurlDragGestureMachine`, caller-scope `PageCurlDragController`, shared `ReaderTouchSource` modifier. |
| | `PageCurlTapTurner`, `turnHandler`, `isBusy`, `turn`, `withTurn` | Same file; cancellation-aware FIFO serialization replaces coroutine mutex. |
| `curl/PageCurlDragSession.kt` | `PageCurlDragSample`, `PageCurlDragRequest`, `sample`, `pageCurlDragStart`, `drivePageCurlDrag` | `Curl/PageCurlDragSession.swift`; `CurrentValueFlow`, readiness/sample race and ordered settlement/cleanup. |
| `AndroidContextExt.kt` | `Context.findContextAncestor` | Not ported: Android Context traversal. Native navigation controller discovery is inside the iOS host guard. |
| Existing logic-only files | Active tracker, open mode, session codec/store, tap side, work coordinator, zoom viewport, curl math/turn/style | Retained. Zoom easing helper extracted without changing its input/output behavior. |

`ReaderDisplayLinkFrameClock.swift` is the platform implementation of slice 13's existing clock protocol. `readerUIFrameClock()` selects it on iOS and the existing sleeping clock elsewhere. The existing zoom state's default is unchanged; screen callers inject the UI clock.

### FeatureNavigation and reader theme

| Kotlin file | Kotlin declarations | Swift destination / adaptation |
|---|---|---|
| `SourceNavigationFrame.kt` | `SourceNavigationFrame` | `SourceNavigationFrame.swift`, `AppTabBar`: Library, Lists, Journal, Settings and Search. Destination mapping and last Library source live in `SourceNavigationTabState`. `.addSource` is not a tab. |
| `SourceNavigationDrawer.kt` | `SourceNavigationDestination` and all cases | Existing `SourceNavigationSources.swift` implementation retained. |
| | `SourceNavigationDrawer`, `SourceNavigationItem` | `SourceNavigationMenu.swift`: source button, ordered `AppMenuItem`s, selected check and optional final Add a server. Android drawer arrangement intentionally omitted. Public initializer supplies the source/order/selection/action; library placement belongs to slice 54. |
| | `SourceType.navigationIcon` | Same file, exact corresponding `AppIcons` cases. |
| `DrawerOrderSettingsGroup.kt` | `DrawerOrderSettingsGroup` | `SourceOrderSettingsGroup.swift`, local drag-order state and kit reorder group, callback on reorder. Phone-specific sentence below. |
| `SourceNavigationRail.kt` | `sourceNavigationUsesRail`, `SourceNavigationRail` | Intentionally not ported: phone tab bar replaces both rail and drawer. |
| Existing navigation logic | Preferences store, source list/normalization, state coordinator | Read and retained; existing tests remain passing. |
| `core/ui-theme/ReaderPageColors.kt` | `ReaderPageColors`, `isLight`, `readerPageColors`, all five palette branches | `YabaiUI/ReaderPageColors.swift`; exact sRGB channel values and luminance test. |

## 3. Tests

Reader-core contains **52 Kotlin tests**: **51 now ported with the original cases and display names**, plus **1 explicitly adapted platform shader gate** (Android API level becomes Metal-device/library availability). This slice adds the deferred `ReaderChromeDefaultsTest` case and all five `PageCurlDragSessionTest` cases. No Kotlin test remains disabled and no Kotlin case was dropped. Navigation's **13 Kotlin tests** remain unchanged and passing.

New Swift-specific cases in this slice:

| Suite | Added cases | What they check |
|---|---:|---|
| `ReaderChromeDefaultsTest` | 3 | Portrait/landscape safe-area geometry, 70% full-window sheet cap, panel hides dock, toast gaps. |
| `PageCurlDragSessionTest` | 1 | Cancelled FIFO waiter does not block later turns. |
| `ReaderZoomGesturesTest` | 5 | Four modes, callback order, pointer-count resets, slop/remainder, last-100-ms least-squares velocity, minimum/cap and one-finger finish. |
| `PageCurlDragGestureTest` | 3 | Slop and release, vertical/selection/long-press/multi-pointer yield, busy/cancel behavior. |
| `ReaderSessionLifecycleTest` | 3 | Close then Back, implicit Close then Dispose without Back, Stop/Start. |
| `PageCurlMetalTest` | 2 | Kotlin-worked uniform values and stride; actual library compile/offscreen outside/front/roll pixels when a device exists. |
| `ReaderCoreScreensRenderTest` | 4 | Mac view render/layout, page labels, factory selection, page palettes and conversion. |
| `SourceNavigationScreensTest` | 3 | Destination/tab round trips, remembered Library source, ordered menu with/without Add, reorder callback. |

Reader: **108 registered, 107 executed, 1 skipped** (the added GPU test, no device). These comprise 51 original cases, 1 adapted gate, 35 prior added tests and 21 new added tests. Navigation: **20 executed** (13 original, 4 prior additions, 3 new). YabaiUI: **125 executed**, including all source-rule suites. Full package: **945 registered, 940 executed, 5 skipped**. The other four skips are pre-existing: real Keychain access, opt-in 256 MiB network check, and two Kotlin-source scanning checks.

These are direct ports and deterministic Swift input/output tests, not Kotlin-generated JSON fixtures. This UI brief supplies no Kotlin fixture execution route; no Android code was modified or Kotlin fixture-generation result claimed.

## 4. Adaptations, questions and platform limits

- Frame: window safe area plus Compact 8-point inset, including landscape leading/trailing insets. The panel uses `AppFloatingPanel`; its 70% cap uses full window height rather than the safe-area container height. Landscape keeps the kit's right-edge 360-point resolver under the top bar. The frame keeps its top bar while the dock slides away for a panel. The panel disables the kit scrim so it does not intercept that top bar.
- Touch samples use Float geometry and points as dp. Velocity is **linear least-squares fitting over the last 100 ms**, the explicit alternative permitted in the brief, not a claim to implement Compose's exact tracker. It applies the specified minimum 50 and maximum 8000. Native input forwards UIKit-delivered multi-touch snapshots; native event coalescing and gesture competition need device verification.
- The touch recognizer is attached to the content with `UIGestureRecognizerRepresentable`, avoiding a parent UIView recognizer that could observe sibling chrome controls. An edge-start drag yields after slop while an edge tap still reaches page input. The system edge recognizer takes precedence. The edge reservation is 20 points; real-system edge widths/behavior need phone confirmation.
- UIKit SDK inspection: the installed SDK is **iPhoneOS 27.2**, whose `UINavigationController.h` declares `interactiveContentPopGestureRecognizer` with `API_AVAILABLE(ios(26.0))`. The reader stores and disables only that recognizer's `isEnabled`, restoring it on disappearance/dismantling. It does not disable `interactivePopGestureRecognizer`. No SDK download was attempted.
- Lifecycle is explicit: Back calls Close then onBack; disappearance without prior Close calls Close then Dispose, without onBack; background calls Stop, foreground Start. A session close preference lets the host's standard/opening/error Back use the same close callback. Factory screens must install `ReaderSessionLifecycleEffect` with their session lifecycle.
- `ReaderScreenFactory.id` defaults to its type name. A caller constructing multiple configurations of the same factory type for one item should supply stable distinct IDs when a new visit is intended. `ReaderDocumentLoader` similarly accepts explicit provider identity because Swift closures have no reference identity suitable for task keys.
- Curl uses runtime Metal library compilation, four cached non-sRGB textures, clamp-to-edge sampling and a full-screen triangle. No device/compiler support falls back to outside. Cancellation cleanup uses a bounded, immediately awaited main-actor task to finish Kotlin's non-cancellable restoration; long-running reader work otherwise takes the caller's `TaskScope`.
- **Question — intentional phone wording:** the order group now says **“The source menu lists your sources in this order.”** as the brief requires. The Kotlin drawer wording is not used on the phone.
- No settings updater badge, navigation rail, drawer layout or APK updater was ported, per the brief.
- Previous slice-13 questions about first-frame fling stopping and tracker scheduling remain unchanged; this slice does not repair Kotlin behavior.

### iOS-only APIs used (all behind `#if os(iOS)`)

| File | APIs for simulator review |
|---|---|
| `ReaderDisplayLinkFrameClock.swift` | `CADisplayLink`, target/selector callback, `timestamp`, `add(to:forMode:)`, `invalidate`; main RunLoop/common mode. |
| `ReaderHost+Views.swift` | `statusBarHidden`, `persistentSystemOverlays(.hidden)`, `toolbar(.hidden, for: .navigationBar, .tabBar)`; `UIViewControllerRepresentable`, `UIViewController` parent/appearance callbacks; `UINavigationController.interactiveContentPopGestureRecognizer`, `UIGestureRecognizer.isEnabled`. |
| `ReaderTouchSource.swift` | `UIGestureRecognizerRepresentable`, its context coordinate converter, SwiftUI gesture attachment; `UIGestureRecognizer` touch overrides/state/delegate; `UIScreenEdgePanGestureRecognizer`; `UITouch` identity, phase, timestamp, window, location; `UIEvent`. |
| `Curl/PageCurlSurface.swift` | `UIViewRepresentable` wrapping `MTKView` on iOS. macOS uses `NSViewRepresentable`; Metal/MetalKit, `CGImage` and renderer logic build on both. |

Not checked without a phone/simulator: native-branch compilation; actual Dynamic Island/home indicator/status/nav/tab bar behavior; interactive Back including a cancelled transition; touch arbitration against scrolling/selection and chrome; pinch/drag feel; rotation, accessibility and reduced-motion behavior on device; 60/120 Hz animation pacing and GPU output/performance. Mac layout renders and pure geometry assertions do not establish those results.

### What the design system should now say

The reviewer owns changes outside `ios/`; none were made here.

- Add the reader's five page palettes and their text/page-number/raised roles to the kit contract (`ReaderPageColors`). These are page content colors, independent of the app chrome palette.
- Document `AppReaderProgressTrack`: reader track/ticks/knob, reverse direction, fill range, release-to-seek and accessibility adjustment. Document `AppMovingLine` for the opening layer's indeterminate line.
- Document the reader use of `AppFloatingPanel`: optional full-window cap basis and optional scrim when the owner already layers a retained interactive top bar. Existing defaults are unchanged.
- Expose the existing cover shadow as a shared modifier, now public; no duplicate feature shadow was introduced.
- Record `AppTheme.readerErrorTheme` as the page-colored error-state adaptation, reusing kit empty state and buttons rather than a feature control.

## 5. Commands and final output

Read/search: `cat`, `sed`, `find`, `grep` and small Python scripts scoped to the project. `rg` is unavailable. `xcrun swift-format` formatted new Swift files. `git diff --check` passes. Dependencies were resolved only from the existing package build state with `--disable-automatic-resolution`; nothing was fetched.

The four final commands all exit 0 with no compiler warnings:

```sh
scripts/kit-test.sh --disable-automatic-resolution --filter FeatureReaderCoreTests
scripts/kit-test.sh --disable-automatic-resolution --filter FeatureNavigationTests
scripts/kit-test.sh --disable-automatic-resolution --filter YabaiUITests
scripts/kit-test.sh --disable-automatic-resolution
```

`slice49-reader-final.log`:

```text
✔ Test run with 108 tests in 20 suites passed after 0.173 seconds.
```

`slice49-navigation-final.log`:

```text
✔ Test run with 20 tests in 5 suites passed after 0.018 seconds.
```

`slice49-ui-final.log`:

```text
✔ Test run with 125 tests in 19 suites passed after 0.697 seconds.
```

`slice49-full.log`:

```text
✔ Test "edits reach existing and new collectors, removed keys disappear, and suite instances share writes" passed after 0.015 seconds.
✔ Test "simultaneous edits on one suite are serialized without losing keys" passed after 0.018 seconds.
✔ Suite UserDefaultsPreferencesDataStoreTests passed after 0.018 seconds.
✔ Test run with 9 tests in 2 suites passed after 0.018 seconds.
```

Additional shader check: `xcrun --sdk macosx metal -c /tmp/slice49-curl.metal -o /tmp/slice49-curl.air` failed because the Metal Toolchain is not installed. No toolchain was downloaded. The authoritative runtime compilation/pixel test remains in `PageCurlMetalTest` and must execute on a Mac with a visible Metal device.

## 6. What `../IOS_PORT_PLAN.md` should now say

Mark line 49 implemented and ready for review, with the shared reader frame/opening/host/lifecycle, pointer machines and display-link clock, Metal surface, phone tab frame/source menu/reorder group, and kit additions above. Record 51 faithful reader Kotlin tests plus 1 platform-adapted gate, all 13 navigation Kotlin tests, and the final suite counts. Carry explicit pending checks for native iOS compilation/device gestures and GPU shader/pixels; do not mark phone parity verified. Slice 54 places the public source menu in the Library top bar. Later comics/PDF/EPUB factories use the host, lifecycle effect, opening reporter and inject the UI frame clock. The reviewer should update the shared-reader parity checklist and design-system contracts after review; this session leaves those files untouched.
