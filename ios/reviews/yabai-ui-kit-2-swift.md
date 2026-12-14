# Slice 48 — YabaiUI kit, part 2

The 21 requested Kotlin files have Swift counterparts. The Mac build and tests pass; the simulator build and native interaction review remain with Claude. The reported part-1 spine failure **did not reproduce**, including before any implementation changes. No cause or fix is claimed for it, and its original assertion is unchanged.

## 1. Files created or changed

Paths in the table below are relative to `YabaiKit/Sources/YabaiUI/`. All rows except `AppTabPill.swift` are new files; `AppTabPill.swift` retains the existing `appCount` and adds the view.

Also created:

- `YabaiKit/Sources/YabaiUI/KitGalleryPartTwo.swift`: interactive controls and a static snapshot form, with both reader panel orientations.
- Six test files in `YabaiKit/Tests/YabaiUITests/`: `AppAnchoredCardPlacementTest.swift`, `AppFloatingPanelLayoutTest.swift`, `AppReorderTest.swift`, `AppCoverColorsTest.swift`, `PartTwoBehaviorTest.swift`, `PartTwoRenderTest.swift`.
- This report.

Other changes within YabaiUI:

- `AppStatusPill.swift`: optional colour override on `AppStatusDot`, so the selected settings row's Good dot uses its selected foreground. The default is unchanged.
- `AppSegmented.swift`: an optional custom icon view slot, used by `AppChoiceRow` to retain Kotlin's arbitrary composable icon slot.
- `AppTabBar.swift`: `usesNativeSearchField` (default `true`). A caller using the kit's bottom search field sets it to `false` to avoid two fields.
- `KitGallery.swift`: includes the interactive part-2 gallery. Part 1's snapshot form remains unchanged; part 2 has its own snapshots.
- `YabaiKit/Package.swift`: **only** the YabaiUI target gains a dependency on the existing `CoreModel` target. This reuses `trimmed`, `textKey`, `textEquals`, `textLess`, `caseInsensitiveCompare`, and `ModelStringSet` rather than copying Kotlin string compatibility helpers.

No Android, design-system, generated source, other target source/test, dependency pin, signing, or plan change. No dependency resolution/fetch, simulator build, commit, push, or branch operation. The temporary spine probe was deleted. Test logs and generated images are under `YabaiKit/.build/`.

## 2. Kotlin coverage and phone treatment

Kotlin components are under `core/ui-components/src/main/java/com/example/unifiedreader/ui/components/`. `AppCoverColors.kt` is under `core/ui-theme/src/main/java/com/example/unifiedreader/ui/theme/`.

| Kotlin file | Swift file | Phone treatment |
|---|---|---|
| AppSettingsList.kt | AppSettingsList.swift | Group, group label/count, row and inset divider. Optional leading/trailing/supporting slots; selected/disabled/error/status states. Minimum 64; explicit `sheetValue` gives 52. Leading handles retain the 8-point overhang. |
| AppFormRows.kt | AppFormRows.swift | Form, choice, slider and stepper rows. Controls stack below an inner width of 360 or when requested; minimum row height 64. Wide layouts mirror with SwiftUI. Reuses segmented controls and slider. |
| AppCheckRow.kt | AppCheckRow.swift | Checkbox, label/count, checked state, indent and share bar. Filter values use the phone's 52-point sheet value row instead of Kotlin's 44/40. |
| AppListRow.kt | AppListRow.swift | Cover/name/line, all non-overlapping case-insensitive highlights, optional progress, pin/update marks, selection and pressed colours, divider and segment shape. Native context-menu content slot. |
| AppBookRow.kt | AppBookRow.swift | Cover is constrained to 40 × 60; title 15/20 SemiBold; supporting line 13/18, one line by default. Number, content padding, leading/trailing/supporting slots and click action. |
| AppListCover.kt | AppListCover.swift | 2:3 rounded art: empty ground, first cover for 1–3, four-cell mosaic at 4+. Fixed cell bounds and two-point gaps. |
| AppCoverStack.kt | AppCoverStack.swift | One to three covers, original offsets/rotations, front shadow/selected ring, name and line. Fans toward the logical end in RTL as well. |
| AppCoverColors.kt | AppCoverColors.swift | Plain swatch/colour/HSL values, Float HSL arithmetic, Int32 ARGB, truncation, contrast/fallback/container rules, theme-darkness helper and cover-accent environment. Stable content identity when colours change. |
| AppTileGrid.kt | AppTileGrid.swift | Original column rule, selected and More styling, callbacks and counts. Rows share their tallest tile's height. As in Kotlin, the caller chooses which tiles to supply; the kit does not truncate to six itself. |
| AppLetterGrid.kt | AppLetterGrid.swift | Nine keys, separate available alphabets, disabled/35% keys, labels and callbacks. Original Cyrillic and Latin lists. Literal string membership uses CoreModel. |
| AppLetterStrip.kt | AppLetterStrip.swift | Compact 15-point letter height, current/missing states, nearest present letter looking down first, drag/tap bubble, named accessibility actions and alphabet helpers. The bubble stays inside the content edge in RTL. |
| AppTimeline.kt | AppTimeline.swift | Original order, first/last rail endpoints, selected/period dots, count and period italics. Toggle callback and selected accessibility state. |
| AppAnchoredCard.kt | AppAnchoredCard.swift | Original pure placement, 380 maximum width, gutters, no scrim, optional outside-tap pass-through, escape dismissal and fade/scale transition. Uses physical anchor coordinates even in RTL; constraints clamp the card. |
| AppRangeSlider.kt | AppRangeSlider.swift | Two slim handles and filled interval, steps, drag/release callback, independent accessibility adjustments, Mac keyboard controls, disabled state, square-root histogram and scale labels. RTL is applied once. |
| AppReorder.kt | AppReorder.swift | Original adjacent-swap logic and offset correction, stable-ID row positioning and explicit drag handles. Caller-owned state and synchronous `onMove`; named Move up/down accessibility actions. |
| AppEmptyState.kt | AppEmptyState.swift | Original three-book Canvas drawing, heading, body, drawing override and action slots; system spacing/type. |
| AppTabPill.kt | AppTabPill.swift | View added alongside unchanged `appCount`; selected background, counts, press feedback, effect animation and selection trait. |
| AppSearchPanel.kt | AppSearchPanel.swift | Full-screen results with footer as the last results row and the field at the bottom above the keyboard. `AppSearchPanelFieldRow` is separately reusable. Close restores the entry query; state dismissal invokes the caller. |
| AppFloatingPanel.kt | AppFloatingPanel.swift | Original placement resolver retained for parity tests. Phone resolver uses container orientation: portrait full-width content-sized panel capped at 70%; landscape physical right edge, 360 wide, below the supplied reader top-bar inset. Reuses panel header and glass. Content scrolls when necessary; no swipe-down-to-close gesture. |
| AppToast.kt | AppToast.swift | Plain Sendable message contract, icon/duration rules, replacement/dismiss/action identity, latest-host routing, bottom obstruction, held timer, swipe dismissal, announcement and named dismissal action. Host-owned cancellable SwiftUI task; no detached work. |
| AppSnackbar.kt | AppSnackbar.swift | Plain Sendable message contract and content/action view, shape/colour overrides. No timer, matching Kotlin. Action variants require an explicit action colour because `inversePrimary` is absent from the system. |

Decided exclusions remain excluded: `AppNavigationRail.kt`, `AppDrawerItem.kt`, `AppWindowSize.kt`, `AppWindowInsets.kt`, `AppLaunchSplashHold.kt`. The small `AppFloatingPanelWindowWidth` enum is a compatibility input to the tested placement function, not an iPhone window classifier or a port of AppWindowSize.

`Cover/README.md` does not exist in this checkout; its `preview.html` was read. All other requested component README files were read.

## 3. Tests

### Kotlin tests

All **20** tests in the four requested Kotlin classes are ported with the original case names, inputs and assertions. None weakened, missing or skipped.

| Kotlin class | Kotlin cases | Faithful Swift cases | Additional Swift cases in that file |
|---|---:|---:|---:|
| AppAnchoredCardPlacementTest | 4 | 4 | 1 |
| AppFloatingPanelLayoutTest | 5 | 5 | 1 |
| AppReorderTest | 4 | 4 | 2 |
| AppCoverColorsTest | 7 | 7 | 1 |
| Total | 20 | 20 | 5 |

No new JVM fixture writer was provided or run. This UI-target slice uses the Kotlin test inputs directly, plus real SwiftUI rasters and state tests. No Android file was changed to obtain fixtures.

### Added Swift coverage

There are **28 additional tests**: the five above, six in `PartTwoBehaviorTest`, and seventeen in `PartTwoRenderTest`. YabaiUI now has **118 tests**, up from 70.

The added tests cover:

- Integer half rounding, cramped anchored placement and odd dimensions; phone orientation, 70% cap and top-bar inset.
- Drag position across unequal-height rows and multiple swaps before layout updates; exact neighbour-centre boundaries and invalid move indices.
- HSL truncation, negative/wrapped hue and packed alpha; UTF-16 value identity; literal non-overlapping highlights and tile columns; alphabet mapping and nearest available groups.
- Toast 4,000/6,000 ms values for every icon, empty/nonempty action labels and error messages; snackbar's absent timeout; swipe thresholds; replacement/action/stale-dismiss callbacks exactly once; latest-host obstruction ownership.
- Actual 64/52 row rasters; the 40-point cover column and the exact book title/supporting glyph rasters at 15 SemiBold and 13.
- Range handles, interval fill, histogram slot reversal and scale labels in RTL; compact A–Z strip height, active bubble side, reorder icon geometry and leading overhang.
- Wide form control mirroring, phone stacking, equal tile row heights, cover mosaic and cover fan direction.
- Reader panels' portrait/landscape positions and long-content cap, physical anchored-card placement in RTL, pill/search/notice heights.
- Separate Paper and Graphite part-2 gallery PNGs.

The RTL bubble and wide-form tests initially failed. Diagnostics showed that SwiftUI already mirrors `offset` and `Layout` placement; manual sign/position reversal was applying it twice. The final implementation leaves logical offsets to SwiftUI and explicitly sets physical-coordinate layout containers to LTR where needed (slider/anchored card/reader panel), restoring the content's direction inside them. Cover-fan and slider-scale regression tests exercise the same boundary.

The three existing source rules pass unchanged with zero allowances: `AppLayoutRuleTest`, `DesignSystemRuleTest`, `FeatureMaterialImportRuleTest`.

Images (ignored build artifacts):

- `YabaiKit/.build/ui-kit-renders/gallery-part2-paper.png`
- `YabaiKit/.build/ui-kit-renders/gallery-part2-graphite.png`

Both themes were visually inspected. As already established in part 1, ImageRenderer shows placeholders for native text fields/switches and cannot prove native scrolling, typing, focus, menu presentation, gesture arbitration or VoiceOver interaction. Geometry and kit-drawn pixels are tested; native interaction still needs the simulator/phone.

## 4. Deviations, questions and the spine investigation

### Reported failing test

`FixRoundOneRenderTest.coverShadingIsNeutralAndThemeIndependent` passed **before any source changes**, first alone, then with YabaiUITests, then in the full package run. A temporary diagnostic printed base and spine pixels for Paper, Sepia and Graphite: the base was `[128,128,128,255]` in all three, and the sampled spine pixels matched. The unchanged assertion also compared the complete buffers successfully.

A second temporary probe invoked the original test 20 times under Aqua and 20 under Dark Aqua using AppKit's `performAsCurrentDrawingAppearance`: all 40 passed. The probe was removed. It passed again in the final full suite.

**Cause: not established. Fix: none applied.** Neither `AppBookType.swift` nor `FixRoundOneRenderTest.swift` was changed. The original byte-equality assertion was neither deleted nor relaxed. The reported deterministic failure cannot be declared fixed from these results. If the reviewer still reproduces it, retain the failing raster buffers and toolchain/appearance details for comparison. This run used Apple Swift 6.4.2 (`swiftlang-6.4.2.1.9`), target `arm64-apple-macosx26.0`.

### Phone/platform mappings

- Compact phone rules override the Android check-row heights and floating search/window-width panel presentation. The wider-window resolver remains tested but does not choose the iPhone's form.
- SwiftUI bindings, closures and typed view slots replace Compose modifier/scope types. Reorder callers install `.appReorderContainer(state:)` on the parent and keep row IDs stable; the state accepts updated `onMove` closures and starts no work itself.
- Rows offer native context-menu content. A legacy `onLongClick` callback is exposed as a named menu/accessibility action; actual menu entries should use the context-menu builder. Covers can use the native menu modifier at their owning screen.
- Search hosted by the native searchable tab uses `showsField: false`. A screen using the kit field uses `AppTabBar(usesNativeSearchField: false)`. This is explicit so there is one field, not two. Native search-role activation/cancellation must be checked when a real screen is wired.
- Reader panels use an in-tree body with the shared header/glass rather than the modal `AppSheet` host: the latter cannot represent a 360-point landscape edge panel. The portrait handle is drawn by the reader panel. SwiftUI uses its own navigation Back behavior; no Android predictive-back event collector is introduced.
- Android has `calculateRecommendedTimeoutMillis`; iOS has no direct equivalent. The toast host accepts a recommended-timeout adapter and otherwise keeps a toast indefinitely while VoiceOver is enabled. Normal durations remain exact. Holding a toast cancels its timer; releasing starts a fresh full duration, as Kotlin does.
- Cover-accent reader values are accessible through the `appCoverColors` environment; existing primary/selected palette roles are overridden without reconstructing the view tree. No missing generated reader roles were invented.

### Design-system follow-up

**Snackbar action colour:** the generated palette has inverse surface and inverse foreground, but no `inversePrimary`, which Android's `SnackbarDefaults.actionContentColor` uses. Using the ordinary primary gave visibly low contrast on both inverse surfaces. The action-bearing initializers therefore require an explicit `actionContentColor`; the gallery passes inverse foreground. A text-only snackbar needs no action colour. Add and verify an inverse-primary token in the system before introducing a default. No generated file or source design token was edited.

Other part-1 questions (missing theme roles/themes and font licence) remain unchanged.

### iOS-only APIs

No new iOS-only API was introduced. New layout, gestures, Canvas, accessibility announcements, geometry observation, safe-area inset and environment code use cross-platform SwiftUI APIs. Mac-only Escape and directional-key handlers are behind `#if os(macOS)`.

Reused part-1 iOS paths remain guarded there: `AppGlass`'s `glassEffect` and `AppTabBar`'s `tabBarMinimizeBehavior(.onScrollDown)`. No simulator build was attempted. Claude must build YabaiUI for the iOS 26 simulator and check keyboard/Close restoration, native menus, drag-handle gesture arbitration, timer hold/action behavior, and rotation with real reader top-bar insets.

## 5. Commands and final output

All Swift invocations used `scripts/kit-test.sh` and `--disable-automatic-resolution`. No bare `swift test`, resolve, fetch or simulator command was run.

- Baseline: the spine test alone, `--filter YabaiUITests`, then the full package suite — passed without modifying the original implementation/assertion.
- During implementation: filtered YabaiUI and PartTwo runs, including failing RTL regression runs followed by passing fixes. Logs are retained under `YabaiKit/.build/slice48-logs/`.
- Temporary appearance probe: `scripts/kit-test.sh --disable-automatic-resolution --filter 'Slice48SpineProbe|PartTwo'` — `Test run with 24 tests in 3 suites passed`; the probe internally ran the spine assertion 40 times, then was deleted.
- `git diff --check` — exit 0, no output.
- Source inventory — `21 requested Swift counterparts present; prohibited constructs absent from them.`

Final command:

```sh
scripts/kit-test.sh --disable-automatic-resolution
```

Exit **0**. Swift Testing reported **663 tests** across eight test products, including **118 YabaiUI tests**. No compiler warnings appeared in the final build log. The three pre-existing skips remain: CoreNetwork’s opt-in 256 MiB benchmark and CoreModel’s two Kotlin syntax-scanner tests; none belong to this slice or YabaiUI. Product summaries:

```text
✔ Test run with 118 tests in 18 suites passed after 0.595 seconds.
✔ Test run with 33 tests in 5 suites passed after 0.321 seconds.
✔ Test run with 62 tests in 12 suites passed after 0.004 seconds.
✔ Test run with 100 tests in 10 suites passed after 1.229 seconds.
✔ Test run with 99 tests in 10 suites passed after 0.200 seconds.
✔ Test run with 41 tests in 8 suites passed after 0.026 seconds.
✔ Test run with 149 tests in 48 suites passed after 4.067 seconds.
✔ Test run with 61 tests in 10 suites passed after 0.399 seconds.
```

Actual final eight lines:

```text
✔ Test "replaceSourceCatalog persists rail sort keys matching the core derivation" passed after 0.039 seconds.
✔ Suite RemoteCatalogGridRootsTest passed after 0.056 seconds.
✔ Test "iOS v1 matches every statement, column, primary key and index in Room v37" passed after 0.056 seconds.
✔ Suite SchemaParityTests passed after 0.056 seconds.
✔ Test "observations emit initially, after commit, and for equal results without deduplication" passed after 0.056 seconds.
✔ Test "large and empty IN lists bind safely and catalog deltas cross 900-item chunks" passed after 0.399 seconds.
✔ Suite SQLiteParityTests passed after 0.399 seconds.
✔ Test run with 61 tests in 10 suites passed after 0.399 seconds.
```

Full log: `YabaiKit/.build/slice48-logs/full-suite-final.log`.

## 6. What IOS_PORT_PLAN.md should now say

Record slice 48 as implemented on macOS and awaiting the designated independent review/iOS build. List all 21 Kotlin counterparts, the expanded interactive/snapshot gallery, the 20 faithfully ported Kotlin tests and 28 added Swift tests (118 YabaiUI tests total). Note the YabaiUI → CoreModel dependency for shared Kotlin string semantics.

Keep the original spine-failure item as **not reproduced in this worktree/toolchain, not root-caused or declared fixed**. Record the missing inverse-primary token and the explicit snackbar action-colour input as a design-system follow-up. Preserve the decided exclusions and do not mark simulator/device interaction checks complete. This report does not edit the plan.

## Fix round 1

Fixed all seven findings from `yabai-ui-kit-2.md`. The full package command passed with **670 tests**, including **125 YabaiUI tests**, and no compiler warnings. All seven new regressions were observed failing before the fixes (`YabaiKit/.build/slice48-fix1-red.log`: seven failed tests, fourteen assertions). The entrance probe was subsequently strengthened to observe actual animated geometry in a Mac window; it also failed against the original card implementation before passing with the fix (`slice48-fix1-card-red.log`). The original independent review and the plan were not edited.

### Findings, changes and regression evidence

Paths prefixed `S/` below are under `YabaiKit/Sources/YabaiUI/`; `T/` means `YabaiKit/Tests/YabaiUITests/`. Kotlin `K/` is `../core/ui-components/src/main/java/com/example/unifiedreader/ui/components/`.

1. **P2 — List-row long press.** The fallback wrapped `onLongClick` in an additional native menu item. `S/AppListRow.swift:80–91` now installs a high-priority `LongPressGesture` only when there is a callback and no caller menu. Its recognized gesture invokes the callback directly. The caller-builder branch still uses native `contextMenu`, and both branches retain the named accessibility action. This follows `K/AppListRow.kt:94–98`, with the explicitly retained phone menu-builder API. **Regression: `T/PartTwoFixRoundOneTest.swift:40`, `longPressInvokesCallbackWithoutAnIntermediateMenu`, failed first.** It locates and invokes the installed gesture's ended callback (not the stored callback or the menu/accessibility action), asserting one invocation. It also hosts the caller-menu variant in an `NSHostingView`/`NSWindow`, requests the native context menu from the hit view, and verifies its sole item is **Open**, with no fallback callback invocation. This is gesture-callback and Mac menu evidence, not a simulated iPhone long touch.

2. **P2 — Outgoing toast action.** The action method discarded a captured toast if it was no longer current. `S/AppToast.swift:42–45,92–93` now passes the captured `AppShownToast` to the action method: dismissal remains ID-guarded, then that toast's action executes. This matches the two statements in `K/AppToast.kt:201–203`. **Regression: `T/PartTwoFixRoundOneTest.swift:68`, `outgoingToastActionRunsWithoutDismissingItsReplacement`, failed first:** A's saved action now runs once after B replaces A; B remains current and A's replacement dismissal is not repeated. `T/PartTwoBehaviorTest.swift:54` removes the extra invocation/assertion that had imposed suppression of a repeated callback. No new action-deduplication contract is claimed; Kotlin invokes the action on each delivered callback.

3. **P3 — Intrinsic tile rows.** Infinite-height cell frames were consuming the parent's vertical proposal. `S/AppTileGrid.swift:39` fixes only the grid's vertical ideal size, retaining full width and equal-height cells within each row, as `K/AppTileGrid.kt:59–72` does with `IntrinsicSize.Min`. **Regression: `T/PartTwoFixRoundOneTest.swift:82`, `tileRowsKeepTheirIntrinsicHeightUnderTallProposals`, failed first:** the Books/Comics/More row now measures 56 with unspecified, 100 and 300 height proposals. The existing wrapped-label/equal-cell raster test also passes.

4. **P3 — Settings-row disabled colours.** Opacity was applied outside the selection background and all slots. `S/AppSettingsList.swift:56–102` now replaces alpha on each owned title, value, icon, chevron and supporting foreground only. The selected background and caller slots retain their colours. Disabling the row removes its own click action without imposing a disabled environment on independent slot controls. `S/AppStatusPill.swift:24` lets the neutral hollow dot honour the same explicit colour override as filled dots. The shared colour helper is `S/AppRGBA+SwiftUI.swift:9–16`. This preserves `Color.copy(alpha = contentAlpha)` in `K/AppSettingsList.kt:122–223`, including replacement rather than multiplication of any existing alpha. **Regression: `T/PartTwoFixRoundOneTest.swift:91`, `disabledSettingsRowPreservesSurfaceAndCallerSlots`, failed first:** selection-background pixels stay identical, the red trailing slot stays `[255,0,0,255]`, and the owned text still changes.

5. **P3 — Form-row inherited content colour.** Blanket control opacity multiplied both supporting text's alpha and independently disabled controls. `S/AppFormRows.swift:3–17,49–67` introduces the kit's colour-valued `appContentColor` environment/modifier (the counterpart of `LocalContentColor`), replaces its alpha with 0.42 when disabled, and supplies supporting text with alpha 0.7 independently. `S/AppPanel.swift:14,28` forwards the panel/background's content colour through this environment. Both use `S/AppRGBA+SwiftUI.swift:9–16` for alpha replacement. Explicitly styled child controls keep their own colours and disabled treatment. **Regression: `T/PartTwoFixRoundOneTest.swift:103`, `disabledFormReplacesInheritedAlphaWithoutFadingOwnedControls`, failed first:** the opaque control stays opaque; supporting-line rasters match enabled versus disabled; inherited red at alpha 0.2 becomes alpha 0.42, not 0.084; and the disabled choice control's whole raster matches the standalone disabled segmented control. This follows `K/AppFormRows.kt:41–46,94–99`.

   SwiftUI exposes its general foreground style as an opaque brush, not a publicly readable colour. Callers supplying the equivalent of Compose's `LocalContentColor` use `.appContentColor(color)`; the modifier supplies both the readable environment value and the SwiftUI foreground style. A raw `.foregroundStyle(...)` alone is not that colour-valued override. The kit's panel/background providers now bridge it automatically; no private SwiftUI environment API is used in production.

6. **P3 — Anchored-card entrance.** A transition declaration did not start an entrance on ordinary insertion. `S/AppAnchoredCard.swift:35,47–57` owns the false-to-true appearance state and animates the card itself: scale 0.96→1 with `AppMotion.spatial`, opacity 0→1 with `AppMotion.effects`. Reduce Motion renders the settled card. Placement, outside-tap handling and dismissal callbacks remain in place. **Regression: `T/PartTwoFixRoundOneTest.swift:125`, `anchoredCardStartsItsOwnEntrance`, failed first.** The final probe mounts the production card in a Mac window without caller animation, observes an initial width of 96 for its 100-point content, intermediate widths, then approximately 100. Source-contract assertions pin the two animation choices. The original implementation fails the strengthened geometry probe too. `T/PartTwoRenderTest.swift:18–19,191` sets the SDK's writable Reduce Motion backing key **in tests only** so static ImageRenderer snapshots depict settled cards; all existing geometry/pixel assertions remain. The live entrance test runs with normal motion. Kotlin source: `K/AppAnchoredCard.kt:56,74–77`.

7. **P3 — Floating-panel travel and fade.** The old `.move` was on the full-host layout, and fade inherited the spatial spring. `S/AppFloatingPanel.swift:67–75,133–147` now attaches a combined transition to the panel inside its placement layout. Its geometry effect receives the panel's own size: bottom translation is integer height/3; edge translation is 28. Movement uses `AppMotion.spatial`, opacity uses `AppMotion.effects`; the scrim uses effects as well. **Regression: `T/PartTwoFixRoundOneTest.swift:149`, `panelTransitionUsesPanelSizedOffsetsAndSeparateSprings`, failed first.** The final test executes the production geometry effect at progress 0, 0.5 and 1, checking 93 for a 280-point bottom panel and 28 for the edge panel, and pins the transition's separate spring wiring. The existing production-frame/raster tests still verify portrait bottom placement, the 70% cap, and landscape `(492,64,360,329)` under a 64-point top bar, including RTL. Motion constants follow `K/AppFloatingPanel.kt:320–338`. Panel animation frames were not sampled over time; this evidence is the executed transform, placement rasters and transition wiring.

### Files and scope

Created `T/PartTwoFixRoundOneTest.swift` (seven regressions). Changed the seven component source files named above, plus `AppRGBA+SwiftUI.swift`, `AppStatusPill.swift` and `AppPanel.swift`; changed `PartTwoBehaviorTest.swift` and `PartTwoRenderTest.swift` as described above; appended this section to the coder's report. No other persistent task changes.

All seven cited Kotlin counterparts are covered by this fix round. The other fourteen slice-48 counterparts have no requested finding and were not changed. The original **20 Kotlin tests remain ported faithfully**, with none skipped, weakened or removed. Seven Swift regressions were added; no Kotlin/JVM fixture runner was invoked. The three existing package skips remain the opt-in CoreNetwork benchmark and the two CoreModel Kotlin scanner tests.

`Package.swift`, the existing YabaiUI → CoreModel edge, dependency pins, generated files, the three source-rule tests and `UISourceRules.swift` were not changed in this round. No other target, Android source, signing setting, plan, branch, commit or push was touched. No dependency resolution/fetch or simulator build was run. No new iOS-only API was introduced; the host-test AppKit APIs are guarded by `#if os(macOS)`.

### Commands and final output

- `scripts/kit-test.sh --disable-automatic-resolution --filter PartTwoFixRoundOneTest`: the initial regressions failed, seven tests/fourteen assertions (`slice48-fix1-red.log`). During refinement, the Mac host needed an actual window and hit view for lifecycle/menu delivery; an opaque child representable's transactions did not describe its ancestor's scale animation, so the final entrance probe measures geometry.
- Reinstated the original card implementation temporarily, ran `--filter PartTwoFixRoundOneTest/anchoredCardStartsItsOwnEntrance`, observed failure, and restored the fix (`slice48-fix1-card-red.log`).
- `scripts/kit-test.sh --disable-automatic-resolution --filter PartTwo`: **30 tests passed** (`slice48-fix1-parttwo.log`). The subsequent native menu probe also passed (`slice48-fix1-menu.log`).
- **Final:** `scripts/kit-test.sh --disable-automatic-resolution`: **exit 0; 670 tests, including 125 YabaiUI tests; no compiler warnings** (`YabaiKit/.build/slice48-fix1-full.log`). All seven regressions passed in this run.
- `git diff --check`: exit 0, no output. `git diff --exit-code` for the generated directory and the four protected rule files: exit 0, no output.

Final full-suite output lines:

```text
✔ Test "observations emit initially, after commit, and for equal results without deduplication" passed after 0.037 seconds.
✔ Test "iOS v1 matches every statement, column, primary key and index in Room v37" passed after 0.058 seconds.
✔ Suite SchemaParityTests passed after 0.059 seconds.
✔ Test "file opener uses WAL and migrates once across reopen" passed after 0.061 seconds.
✔ Suite MapperAndOpenTests passed after 0.062 seconds.
✔ Test "large and empty IN lists bind safely and catalog deltas cross 900-item chunks" passed after 0.361 seconds.
✔ Suite SQLiteParityTests passed after 0.376 seconds.
✔ Test run with 61 tests in 10 suites passed after 0.376 seconds.
```

### Questions and plan handoff

No additional intentional Kotlin behaviour deviation is introduced by this round. Preserve Kotlin's settings-row `copy(alpha:)` even though it overrides the earlier selected-secondary alpha; do not silently change it to multiplication. The inherited-colour Swift API mapping is documented above. The existing snackbar/reader-colour token gaps and all unrelated review limitations remain open.

`IOS_PORT_PLAN.md` should record **slice 48 fix round 1 complete on macOS, all seven review findings addressed with failing-before/passing-after regressions, 125 YabaiUI tests and 670 package tests passing without warnings**. Keep independent re-review and iOS/device checks pending, including real long-press/tap arbitration, VoiceOver actions and visual motion on the phone. Preserve the existing phone decisions, exclusions, token questions and CoreModel dependency rationale. The plan itself was not edited.
