# Slice 49 review — reader-core and navigation screens

One P2 finding. No P1 finding established. The final offline suite passes, but Metal rendering and native iOS behavior remain unverified in this sandbox.

## Findings

### P2 — Reader panels ignore the reader's glass-off setting

- **Swift:** `YabaiKit/Sources/FeatureReaderCore/ReaderChrome.swift:245–252`. `ReaderPanel` does not read `readerGlassEnabled` or pass `glass` to `AppFloatingPanel`. The latter defaults to `true` at `YabaiKit/Sources/YabaiUI/AppFloatingPanel.swift:57` and selects the glass surface at lines 104–109. The setting is correctly provided by `ImmersiveReaderOverlay+Views.swift:80` and respected by the bars at `ReaderChrome.swift:258–265`.
- **Kotlin:** `../feature/reader-core/src/main/java/com/example/unifiedreader/feature/reader/core/ImmersiveReaderOverlay.kt:119–121` provides a null `LocalAppGlassState` when `glass=false`. `ReaderChrome.kt:309–320` delegates the panel to the kit; `../core/ui-components/src/main/java/com/example/unifiedreader/ui/components/AppGlass.kt:55–74` then paints the opaque container instead of applying glass.
- **Input:** an open Settings panel inside `ImmersiveReaderOverlay(glass: false)`, such as the non-glass reader configuration supported for content drawn by a native web view. Reproduction used the Paper theme, a 393×700 container, a 74-point top inset, and a 490-point sheet cap.
- **Kotlin result:** the panel uses the opaque fallback along with the bars.
- **Swift result:** the bars use the fallback, but the panel still uses glass.
- **Verification: ran a scratch test**, `Slice49ReviewScratch.panelIgnoresGlassOffSetting`. Rendering the actual `ReaderPanel` with `.environment(\.readerGlassEnabled, true)` and `false` produced identical image bytes. Rendering the corresponding kit panel with explicit `glass: false` produced different bytes. This is a programmatic rendering comparison, not a judgment of appearance. The Kotlin result was established by reading the provider and fallback branches; Android was not run.
- **Fix direction:** read the existing reader glass environment value in `ReaderPanel` and forward it to `AppFloatingPanel`. No source was changed during review.

## Kotlin test accounting

The source inventory contains **52 reader-core Kotlin tests** and **13 navigation Kotlin tests**.

| Scope | Faithful | Platform-adapted | Weakened | Missing |
|---|---:|---:|---:|---:|
| `ReaderChromeDefaultsTest` | 1 | 0 | 0 | 0 |
| `PageCurlDragSessionTest` | 5 | 0 | 0 | 0 |
| Shader gate from `PageCurlMathTest` | 0 | 1 | 0 | 0 |
| Other reader-core tests, carried forward unchanged | 45 | 0 | 0 | 0 |
| Navigation tests, carried forward unchanged | 13 | 0 | 0 | 0 |
| **Total** | **64** | **1** | **0** | **0** |

The six newly ported tests were compared assertion by assertion: all three thumbnail sizes; both slop vectors; delayed readiness with no early commit and a visible intermediate edge; held-drag catch-up and subsequent movement; cancellation restoring before ending and resetting the edge; failed preparation never committing. Their original display names and cases are retained. The Swift clock/scheduler mechanics differ appropriately.

The gate is the expressly requested adaptation from API 33 availability to Metal availability. It checks the cached renderer result against the public gate and rejects an explicitly nil device. It is no longer disabled. On this machine it exercises the unavailable-device branch; it cannot establish that the shader compiles. The separate GPU test does that when a device exists.

The 45 legacy reader and 13 legacy navigation tests are unchanged from the baseline. Their faithful counts above are carried forward from the earlier port, not a claim that this review re-audited every legacy assertion. No newly weakened or missing Kotlin test was found.

Final run: **945 registered tests, 941 executed, 4 skipped** across the package's separate test executables. Reader-core: 108 registered, 107 executed, one GPU test skipped. Navigation: 20 executed. YabaiUI: 125 executed, including `AppLayoutRuleTest`, `DesignSystemRuleTest`, and `FeatureMaterialImportRuleTest`. The other three skips are the opt-in 256 MiB network benchmark and two Kotlin syntax-scanner tests. No compiler warning was emitted.

## Review coverage and evidence

### Shader and surface

Compared `PageCurlShader.kt` with `Curl/PageCurlShader.swift` branch by branch: inclusive rectangle bounds; rectangle distance; alpha-preserving shading; mirrored back about `hingeX`; non-mirrored tint with 0.18 bleed-through; overhang falloff; near-zero direction protection; flat flap; upper and lower roll; and uncovered-page shadow. PI, 0.2/0.36 shadow strengths, highlight terms, exponents, clamps, and smoothstep arguments match. No mathematical discrepancy was found by inspection.

The MSL explicitly declares `sampler(coord::pixel, address::clamp_to_edge, filter::linear)`, so its samples take pixel coordinates directly. It does not accidentally feed AGSL coordinates to a normalized sampler. The renderer sets `pixelScale` from source-image dimensions to render-target dimensions. The loader uses `SRGB: false` and top-left origin. Reviewed the four texture bindings, full-screen triangle, uniform field order, cached runtime library/pipeline, and unavailable-device fallback. The full-screen outside pass is required by this brief, although the Android Canvas draw is clipped to the book rectangle.

Compared `pageCurlUniforms` with every Kotlin Canvas setter, including resting-edge fallback, paper/book bounds, axis, max radius, hinge, mirrored flag, and forced tint alpha 1. The existing hand-worked forward-turn test and 96-byte uniform stride assertion pass. Animation paths reuse the specified Beziers and injected frame clock; drag settlement/cleanup retains the Kotlin ordering.

**GPU availability was measured, not assumed:** scratch output was `SLICE49_REVIEW_METAL_DEVICE=false`. Added an offscreen scratch test with independent AGSL-worked expectations: paper `(20,10,90,90)`, book `(10,10,95,95)`, origin `(50,50)`, direction `(1,0)`, radius/maxRadius 10, and solid red/green/blue/yellow textures. Pixel centers at x=5.5, 25.5, 45.5, 55.5 and 65.5 cover outside, front, flat back, upper roll and uncovered shadow. For the upper roll, `t=.55`; for the uncovered shadow, height=20, width=14.5 and fade=`1−5.5/14.5`. The test also checks the mirrored-back branch. **It was skipped for lack of a Metal device**, as was the coder's GPU test. Runtime compilation and those pixel expectations were not executed.

### Gestures, frame and lifecycle

Compared both pure gesture machines with `ReaderZoomGestures.kt` and `curl/PageCurlDragGesture.kt`: slop boundaries, primary axis, pan remainder, mode promotion, yielded-mode persistence, pointer-count resets, centroid/zoom pairs, one-finger finish, long-press/selection/vertical yield, busy-turn queuing, consumed cancellation, and callback order. The 100 ms least-squares velocity strategy is the alternative expressly allowed by the brief; it is not claimed to reproduce Compose's tracker exactly.

Scratch sequences exercised vertical pan and its exact remainder, promotion from pan to two-pointer transform without a second start, return to one pointer and nil-axis transform end, RTL curl at the 8-point boundary and 500 ms long-press boundary, cancellation on a second pointer, and recognition of the next gesture. They passed. Existing gesture tests additionally cover the other modes, release velocity, minimum/cap and busy/cancel cases.

Compared `ReaderTouchSource.swift` with its pure-machine contracts and read the installed UIKit/SwiftUI interfaces. The native adapter reserves an edge-start drag after slop, retains edge taps for content, forwards multiple touches, and cancels on native cancellation. The SDK declares `interactiveContentPopGestureRecognizer` as available from iOS 26; the host saves/disables/restores that recognizer while leaving `interactivePopGestureRecognizer` alone. These are source checks, not native execution.

Checked Compact bar/dock insets, safe-area arithmetic in both orientations, dock removal while a panel is open, portrait 70% full-window cap, landscape 360-point panel and top-bar clearance, and toast gaps. Existing pure geometry tests pass. Checked host factory order, opening environment/report, document task keys and cancellation check, per-visit work lease, opening retry/download-removal flow, and status/nav/tab/home-indicator modifiers against the decided mapping.

Lifecycle tests and an additional scratch sequence pass: repeated appear/background/foreground notifications do not duplicate events, and disappearance produces `Start, Stop, Start, Close, Dispose` without `onBack`. Explicit Back's Close-before-onBack and subsequent Dispose are covered by the existing tests. No phone layout or animation-feel conclusion is drawn from these checks.

### Navigation, palettes and rules

Compared the source-to-tab mapping, remembered Library source, non-tab Add Source destination, menu ordering/current mark/icons, optional final “Add a server”, and local consecutive reorder behavior with the Kotlin and the phone mapping. Existing navigation screen tests pass. The order-group sentence is the explicitly authorized phone wording. Read the five `ReaderPageColors` palettes and luminance implementation against Kotlin; no palette discrepancy found.

The source-rule suites pass. Checked the changed feature sources for prohibited raw controls/SF Symbols, trapping constructs and unchecked sendability, and checked the native UIKit/display-link/representable branches are behind `#if os(iOS)`. No additional rule finding was established. Package dependency changes are limited to the requested `YabaiUI` edges; the shader uses no resource rule or new dependency.

## What was not checked

- No Metal device was exposed: no runtime shader compilation, GPU pixel comparison, texture interpolation/color behavior on hardware, or GPU performance result.
- No simulator build or phone run, as instructed. Native multi-touch arbitration, gesture recognizer competition with selection/scrolling, edge-swipe cancellation/restoration, safe-area/status-bar behavior in a real navigation stack, background/foreground delivery, rotation, accessibility delivery and display-link pacing remain device checks.
- No evaluation of feel, animation timing on a device, or layout by eye.
- Android/Gradle and Kotlin fixture generation were not run. Kotlin outcomes were derived from the exact source and tests; no new dependency resolution or fetch was allowed.
- Legacy slice-13 logic and the unchanged navigation logic were not comprehensively re-reviewed. The existing tests were run in full.

## Files and Kotlin scope

The only retained review change is **`ios/reviews/reader-core-screens.md`**. One temporary test file, `YabaiKit/Tests/FeatureReaderCoreTests/Slice49ReviewScratch.swift`, was added, run and deleted. SHA-256 snapshots confirm all source and existing test files are unchanged after review. Logs are under ignored `YabaiKit/.build/`.

Kotlin UI files covered: `ReaderChrome.kt`, `ReaderOverlayTokens.kt`, `ReaderPanelFooter.kt`, `ReaderFactorySupport.kt`, `ReaderSessionLifecycle.kt`, `ReaderZoomGestures.kt`, `ReaderOpeningLayer.kt`, the UI portions of `ReaderOpening.kt`, `ReaderPageNumbers.kt`, `ReaderDockProgress.kt`, `ReaderHost.kt`, `ImmersiveReaderOverlay.kt`, `ReaderDocument.kt`, and `curl/PageCurlShader.kt`, `PageCurlSurface.kt`, `PageCurlDragGesture.kt`, `PageCurlDragSession.kt`; navigation's `SourceNavigationFrame.kt`, `SourceNavigationDrawer.kt`, `DrawerOrderSettingsGroup.kt`; and ui-theme's `ReaderPageColors.kt`.

`AndroidContextExt.kt`, the navigation rail and drawer-specific arrangement are intentionally omitted by the platform mapping. The updater/settings badge is intentionally excluded. No new behavior deviation was authorized by this review; the glass setting discrepancy above remains open.

## Commands and final output

Inspected `git status --short`, `git diff HEAD`, the project plan/design-system/parity sources, the coder reports, Kotlin/Swift sources and tests, and installed SDK interfaces. `rg` is unavailable; scoped `grep`, Python and direct reads were used. `git diff --check` passes.

Scratch command (final scratch run; exit 0):

```sh
scripts/kit-test.sh --disable-automatic-resolution --filter Slice49ReviewScratch
```

```text
SLICE49_REVIEW_METAL_DEVICE=false
SLICE49_PANEL_GLASS_OUTPUT_EQUAL=true
SLICE49_PANEL_MATCHES_OPAQUE_FALLBACK=false
➜ Test "Review: AGSL-worked mid-turn pixels" skipped: "No Metal device visible; hand-worked pixels cannot run in this sandbox"
✔ Suite Slice49ReviewScratch passed after 0.172 seconds.
✔ Test run with 6 tests in 1 suite passed after 0.172 seconds.
```

After deleting the scratch file, ran the required final command (exit 0; no warnings):

```sh
scripts/kit-test.sh --disable-automatic-resolution
```

Relevant executable summaries:

```text
✔ Test run with 125 tests in 19 suites passed after 1.489 seconds.
✔ Test run with 108 tests in 20 suites passed after 0.201 seconds.
✔ Test run with 20 tests in 5 suites passed after 0.009 seconds.
```

Literal last lines of `YabaiKit/.build/slice49-review-full.log`:

```text
✔ Test "edits reach existing and new collectors, removed keys disappear, and suite instances share writes" passed after 0.016 seconds.
✔ Test "simultaneous edits on one suite are serialized without losing keys" passed after 0.020 seconds.
✔ Suite UserDefaultsPreferencesDataStoreTests passed after 0.020 seconds.
✔ Test run with 9 tests in 2 suites passed after 0.020 seconds.
```

## What `../IOS_PORT_PLAN.md` should now say

Slice 49 reviewed: one P2 remains, forwarding the reader glass setting to panels. Full offline suite passes with 945 registered / 941 executed / 4 skipped. Keep native iOS compilation, phone behavior and Metal compilation/rendering as pending checks; do not mark phone parity verified. Retain the coder's intentional iPhone navigation/lifecycle mappings and the slice-54 source-menu placement handoff. This review does not modify the plan or design-system files.
