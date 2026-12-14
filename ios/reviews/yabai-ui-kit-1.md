# Slice 47 review — YabaiUI kit, part 1

Changes requested. The clean macOS package suite passes, but the scratch checks below reproduce layout, colour and test-coverage defects. No implementation was changed.

Paths below are relative to the repository root:

- **S** = `ios/YabaiKit/Sources/YabaiUI`
- **T** = `ios/YabaiKit/Tests/YabaiUITests`
- **K** = `core/ui-components/src/main/java/com/example/unifiedreader/ui/components`
- **KT** = `core/ui-components/src/test/java/com/example/unifiedreader/ui/components`
- **D** = `docs/design/system/project`

“Ran” means a disposable Swift Testing test in `YabaiUITests`, executed with `scripts/kit-test.sh --disable-automatic-resolution`; Kotlin/source expectations were read, not executed on Android. Every scratch source and directory was deleted.

## Findings, most severe first

### 1. P1 — Text styles do not implement the specified line heights

**Swift:** `S/UnifiedReaderThemeTokens.swift:19`, `:52`; consumers include `S/AppScreenTitle.swift:9` and `S/AppPanelHeader.swift:17`.

**Source:** `D/tokens.json:526` specifies phone display 32/36; `:547` specifies panel-title 20/26; `:609` specifies body-medium 14/20. `K/AppScreenTitle.kt:29` and `K/AppPanelHeader.kt:67` set explicit line heights; `K/AppDialog.kt:366` sets body 14/20.

**Case and results:** render `Text("Ag")` and `Text("Ag\nAg")` with the bundled Manrope and each kit style, at scale 1. The increment from one line to two is **25 instead of 20** for body-medium, **48 instead of 36** for the phone display title, and **33 instead of 26** for panel-title. Total heights were 19/44, 44/92 and 27/60 respectively. `lineHeight - size` is added to the font's natural line height; font point size is not its natural line height. This affects wrapped content throughout the kit, not just a metadata getter.

**Verification:** **Ran** `typography`; all three line-height expectations failed. Existing `T/TypographyAndCountTest.swift:13` checks the same subtraction, so it passes despite the wrong rendered spacing.

**Fix:** implement the token's actual line height using font metrics/paragraph layout, and test rendered baseline spacing rather than `lineHeight - size`.

### 2. P2 — Multiple children in a centred-row slot break all placement

**Swift:** `S/AppTopBarCentredRow.swift:21`, `:43`.

**Source:** `K/AppTopBarCentredRow.kt:28`, `:30`, `:35`, `:48`, `:56` measure and place all children of each of the three slots; `D/components/AppTopBar/README.md:9` explicitly describes two trailing controls.

**Case and results:** a 380-point row with one Back icon, centre text, and `trailing: { AppIcon(.Download); AppIcon(.MoreHoriz) }`. Kotlin groups the trailing children and places them at the end. Swift flattens the builder into four layout subviews, fails `subviews.count == 3`, and performs no placements: the children overlap in the centre. In the raster, both outer regions (x=0..<60 and x=300..<380) contain **zero** opaque pixels; with one trailing icon they contain 235 and 48 respectively.

**Verification:** **Ran** `multipleToolbarSlots`, comparing the one- and two-action renders. This concerns the retained in-content row, not the settled native iPhone toolbar.

**Fix:** wrap/identify the three slots as stable layout children and lay out each slot's children, including empty slots and multiple actions.

### 3. P2 — The slider handle is mirrored twice in RTL

**Swift:** `S/AppControls.swift:58`, `:62`, `:64`.

**Source:** `K/AppControls.kt:99` reads layout direction; `:131` places the active fill at `size.width - fillWidth` in RTL, with the Material Slider owning the RTL thumb. Its track/handle dimensions are at `:142`.

**Case and results:** width 300, range 0...1, value 0.25, right-to-left layout. The thumb should be three quarters of the way from the physical left (approximately x=222...225 for this custom 4-point handle), adjacent to the fill coming from the right. The rendered Swift handle is **x=74...77 in both LTR and RTL**. At the symmetrical value 0.5 this defect is hidden. Manual direction reversal is combined with SwiftUI's direction-aware placement.

**Verification:** **Ran** `rtlSlider`, sampling the handle above the track at y=8; the 0.25 RTL assertion failed and the LTR control passed. Pointer dragging was not exercised.

**Fix:** use one consistent physical or logical coordinate system for the thumb and fill, and verify 0.25/0.75 in both directions.

### 4. P2 — Buttons and panel headers lose required caller colours

**Swift:** `S/AppPress.swift:25`, `S/AppButtons.swift:11`, `:21`, `:58`, `:66`, and `S/AppPanelHeader.swift:22`.

**Source:** `K/AppButtons.kt:82`, `:93`, `:104`, `:119` expose container/content overrides; `K/AppPanelHeader.kt:52` and `:86` leave the icons in the provided content colour. `D/components/Icons/README.md:3` says icons take surrounding text colour, and `D/components/AppPanelHeader/README.md:7` requires the book-page header to use the cover tint's content colour. Actual callers include `feature/library/src/main/java/com/example/unifiedreader/feature/library/LibraryBookPage.kt:281` (header), `:346` and `:494` (filled/tonal cover actions), and `LibraryTopBarControls.kt:176` (selection action).

**Case and results:** on Paper, `AppIconButton(.Stop, label: "Stop") {}.foregroundStyle(theme.colors[.error].color)` should use the supplied **#BA1A1A**. Its centre pixel is **#1B1C1F**, `on-surface`. A nil `AppPress.foreground` forces `on-surface` instead of inheriting; the header also forces it. Filled/tonal/text button initializers have no equivalent of the Kotlin colour slots, so the cover and selection-bar actions cannot express their existing colours through the public kit API.

**Verification:** **Ran** `inheritedIconColour`, which failed with RGBA `[27,28,31,255]` instead of `[186,26,26,255]`. Missing parameter contracts and the header's override were **read**, not compiled as future feature screens.

**Fix:** preserve inherited foreground when no override is supplied and expose kit colour overrides through named semantic/cover roles for the existing button and header use cases.

### 5. P2 — All three source rules omit the app target

**Swift:** `T/UISourceRules.swift:6`, `:9` scan only `ios/YabaiKit/Sources`.

**Source:** `KT/AppLayoutRuleTest.kt:31`, `KT/DesignSystemRuleTest.kt:115`, and `KT/FeatureMaterialImportRuleTest.kt:54` scan both feature and app sources. `ios/AGENTS.md` places screen wiring in `ios/Yabai/` and applies the kit/design rules there too.

**Case and results:** plant, separately, `AppLayout.contentTop + 4`, `.padding(20)`, and `Image(systemName: "star")` in a temporary `ios/Yabai/Probe.swift`. Expected: the respective scan rejects each violation, just as it does in a feature target. Actual: **zero violations for all three**. There is no app directory in this checkout yet; the scratch test created and removed it, demonstrating the gap at the documented future app location.

**Verification:** **Ran** `ruleScopeIncludesAppShell`. Separately ran the actual three suites with the same violations in `Sources/FeatureReviewProbe/Probe.swift`: each exited 1 as required. Thus detection works inside the selected tree, but the app tree is missing.

**Fix:** scan both the package feature sources and `ios/Yabai`, keeping the kit/logic exclusions and path-based title allowlist explicit.

### 6. P2 — A progress ring can exceed its host

**Swift:** `S/AppProgress.swift:65`, `:67`, `:68` always use the requested diameter.

**Source:** `K/AppProgress.kt:158` clamps the diameter to `size.minDimension` before subtracting stroke width; `:159` centres it within the host.

**Case and results:** a 24×24 icon-sized host with `appProgressRing(progress: 1)` and its default 40 diameter. Kotlin produces a ring with a **24-point outer diameter**. Swift draws **40 points**, extending 8 points outside every side. A scratch render padded by 20 has opaque x=12...51, where the expected span is x=20...43.

**Verification:** **Ran** `ringClampsToContent`; the bounds assertion failed. The existing render case uses a 40-point padded icon, where both versions agree.

**Fix:** measure the host and clamp the ring's outer diameter to `min(requestedDiameter, host.width, host.height)`.

### 7. P3 — Cover shading uses a coloured dialog scrim instead of neutral black/white

**Swift:** `S/AppBookType.swift:28`, `:29`, `:44`, `:59`.

**Source:** `K/AppBookType.kt:85` shades the pile with black, and `:95` defines black/white spine stops. `D/tokens.json:408` defines scrim values: Paper is **#1B1C1F**, Sepia and Detective **#1D160F**. Contrary to the Swift comment, these are not all black.

**Case and results:** white comic-cover art on Paper, far pile layer at 55%. Kotlin uses neutral black at 55%; Swift uses #1B1C1F at 55%. The interior far-layer raster pixel was **[130,130,132,255]**, not neutral. Likewise the spine's highlight is the inverse of the scrim (**#E4E3E0 on Paper**), instead of white. The art therefore changes tint when the surrounding app theme changes.

**Verification:** **Ran** `coverArtShadingIsNeutral`, sampling the far layer away from its outline; the neutral-colour expectation failed. Spine stops were **read**.

**Fix:** use named neutral cover-shadow/highlight tokens matching Kotlin; if those tokens are missing, request the design-system addition rather than deriving them from dialog scrim.

### 8. P3 — Dialog actions use Medium instead of SemiBold

**Swift:** `S/AppDialog.swift:41`, `:46` delegate to `S/AppButtons.swift:30` without a dialog-specific text style.

**Source:** `K/AppDialog.kt:106`, `:124`, `:369` apply `buttonTextStyle` with **FontWeight.SemiBold (600)**. `D/tokens.json:626` gives the general button token **500**, which is what Swift uses. The dialog guideline does not override this Kotlin-specific action weight.

**Case and results:** “Continue” in a dialog confirm/dismiss action is 14-point **500** in Swift rather than **600**. At scale 1 the confirm button renders 102 points wide; the same button with the source's SemiBold label renders 103, with different glyph pixels.

**Verification:** **Ran** `dialogButtonsKeepSemibold`; comparison with the otherwise identical 600-weight label failed. Both action implementations were read.

**Fix:** give dialog actions their own named SemiBold text style while retaining the general button's 500 weight.

### 9. P3 — Compact SVG arc flags fail to parse

**Swift:** `S/SVGPathParser.swift:78`, `:105`; parse failures are silently rendered as empty paths by `S/AppIcons.swift:10`.

**Source/contract:** the review brief explicitly requests relative arcs with unseparated flags; Kotlin delegates drawable parsing at `K/AppIcons.kt:77`. The current Android XML paths are retained verbatim by `ios/scripts/gen-icons.py:62`. **No current drawable contains an `a` or `A` command**, so there is no affected current XML line to cite and this is not a claim that an existing bundled icon disappears.

**Case and results:** `M10 0 a10 10 0 01-10 10` should produce the same quarter circle as `M10 0 a10 10 0 0 1 -10 10`, from (10,0) to (0,10), bounds 0...10 in both axes. The separated form parses; the compact form throws **missingArguments**. The number lexer consumes `01` as a single number rather than two one-character flags.

**Verification:** **Ran** `compactArcFlags`; failed with the thrown error. Existing separated-flag arc tests all pass.

**Fix:** parse arc flags contextually as individual 0/1 characters and add a compact-flag regression case without changing the source path strings.

## Kotlin tests and strength of the added tests

The two Kotlin modules contain 45 tests. The three behavioral suites explicitly named in this review contain **9: 9 faithful, 0 weakened, 0 missing**. Inputs, tolerances and assertions match:

| Suite | Faithful | Weakened | Missing |
|---|---:|---:|---:|
| AppSkeletonTest | 4 | 0 | 0 |
| AppTopBarCentredRowTest | 3 | 0 | 0 |
| CardStepColorTest | 2 | 0 | 0 |

The three source-rule suites account for another 8 Kotlin tests:

- **1 faithful scanner unit case:** multiline literal counting.
- **5 weakened source scans:** content-top, title ownership, literal padding, literal radii, raw components. Each loses app-target coverage (finding 5), even though package-feature detection works.
- **2 iPhone-policy adaptations:** Compact gutter and the shared sheet-width assertion. Desktop width-class cases are intentionally excluded; the 400-point alias check does not prove a system bottom-sheet width and should not be presented as doing so.
- **0 absent counterparts.** These categories are separate from the 9 behavioral tests above; the 17 cases should not all be described as unchanged faithful ports.

The other 28 Kotlin tests are outside this slice: 8 deliberately excluded (AppWindowSizeTest 3, AppLaunchSplashHoldTest 5) and 20 deferred (AppFloatingPanelLayoutTest 5, AppReorderTest 4, AppAnchoredCardPlacementTest 4, AppCoverColorsTest 7).

YabaiUI has **60 Swift tests**, including 5 pre-existing token tests and 38 additions beyond the 17 counterparts. No retained tests were added in this review.

Useful additions include count edge cases, real font registration/variable weight assertions, malformed-path rejection, known arc controls, source-rule mutation checks, and unforced render heights for controls. The following limits matter:

- `T/TypographyAndCountTest.swift:13` verifies a formula, not typographic line-height parity (finding 1).
- `T/ComponentRenderTest.swift:106` and `:107` apply `.frame(width: 380)` before asserting image width 380. **Ran** a scratch counterexample: an inner view 999 points wide under the same wrapper still passes that width assertion. These do not prove the dialog's own maximum width.
- The fixed viewport checks for ground, screen and navigation frames likewise prove the wrapper's dimensions, not native layout behaviour. The coder correctly labels the native frames as proposed viewports.
- State renders generally assert size, not selected/disabled/error colours or actions; they do not prove interaction parity. The 0.5 slider render misses RTL (finding 3), and one-child slots miss finding 2.
- Gallery PNG generation has no expected-image comparison. It is an output/smoke test, not a visual regression test.

## Icons

`python3 -I scripts/gen-icons.py --check` passes: **60 drawables, 61 names**, including Clear/Close aliasing. `python3 -I scripts/test-gen-icons.py` passes **8 tests**. All **7 existing IconParserTest cases** pass.

I also independently parsed the XML commands in Python and calculated true quadratic extrema using the derivative of each quadratic Bézier, reflecting controls for chained `t`/`T`. Those calculations were compared in a scratch Swift test with the parsed `CGPath.boundingBoxOfPath`, after group translation. All six agreed within 0.001:

| Icon | minX | minY | maxX | maxY |
|---|---:|---:|---:|---:|
| Add | 200 | 200 | 760 | 760 |
| Search | 120 | 120 | 823 | 823 |
| Settings | 99.2 | 80 | 860.8 | 880 |
| History | 120 | 120 | 840 | 840 |
| MenuBook | 40 | 160 | 920 | 779 |
| Star | 137.538462 | 143 | 822.461538 | 797.125 |

Actual XML command inventory: **H L M Q T Z h l m q t v**. Thus `q`, chained `t`/`T`, `h` and `v` have current-asset evidence; arc evidence is synthetic, including the failing compact form in finding 9.

## Scope and rule checks

Read `ios/AGENTS.md`, the coder's report, root `git status --short` and complete tracked `git diff HEAD`, all new Swift implementation/test/helper sources, generator scripts, resource provenance, selected Kotlin counterparts/tests, and the applicable design-system guidelines/tokens. The comparison covered:

| Area | Components and result |
|---|---|
| Layout, theme, type | AppLayout, UnifiedReaderThemeTokens/Character, AppMotion, CardStepColor, AppScreenTitle, AppSectionHeading, appCount; source values and Compact overrides checked, with finding 1. Spring constants match Kotlin. |
| Drawing | AppIcons, AppGround, AppGlass, AppPress, AppDivider, AppSkeleton, AppBookType; generated palette/patterns, pulse inputs and drawing values checked, with findings 4, 7 and 9. Native glass remains an accepted platform mapping. |
| Controls | AppButtons, AppControls, AppTextField, AppSearchField, AppChip, AppStatusPill, AppProgress, AppSegmented; public states/slots, dimensions and token assignments checked, with findings 3, 4 and 6. Runtime focus, editing and gestures are not certified by these renders. |
| Surfaces | AppPanel, AppPanelHeader, AppSheet, AppSheetSections, AppSideSheet, AppMenu, AppDialog; header/action/content contracts, insets, radii and height policies checked, with findings 4 and 8. |
| Navigation | AppTopBar, AppTopBarCentredRow, AppScreenHost, AppTabBar; native-toolbar/tab/sheet decisions preserved; slot placement has finding 2. iPhone interaction acceptance remains open. |

All three actual rule suites were run separately with disposable `Sources/FeatureReviewProbe/Probe.swift` files:

```text
AppLayoutRuleTest: AppLayout.contentTop + 4 — exit 1; 3 tests, 1 issue
DesignSystemRuleTest: Text("x").padding(20) — exit 1; 5 tests, 1 issue
FeatureMaterialImportRuleTest: Image(systemName: "star") — exit 1; 1 test, 1 issue
```

The scan of component bodies found no nonzero literal layout sizes, corner radii or font sizes introduced at call sites; named layout/typography constants carry values specified by component prose or Kotlin. Zero stack spacing and geometric/animation coefficients were not treated as unexplained design tokens. This does not resolve the incorrect semantic colour choice in finding 7.

`Generated/DesignTokens.swift` and `scripts/gen-tokens.py` have no diff against HEAD. `Package.swift` changes only YabaiUI's `.process("Resources")`. Manrope matches the Android resource byte for byte, SHA-256 `3ae11c49db0455a3cc33e37d380f20fdb8c7f8b41dc07625c177e3d87a9d6ae6`.

**Outside-ios boundary:** root status already showed a modified `IOS_PORT_PLAN.md` before this review. Its diff splits the queue into slices 47–60. The coder reports it was pre-existing; current Git state cannot independently establish authorship. Therefore the entire checkout is not clean outside `ios/`, but I found no evidence attributing that plan change to this slice. I left it untouched. The only other tracked changes are the resource declaration and TokenValues' font comment.

## Platform and unchecked work

The clean suite builds on macOS with Swift 6. No iOS simulator/device build was run, as requested. I inspected the installed iPhoneSimulator 27.2 SDK interfaces: `glassEffect` and `tabBarMinimizeBehavior` are available from iOS 26, `Tab`/search role from iOS 18, and the used search/presentation APIs predate 26. The Core Text header marks `CTFontManagerCopyAvailablePostScriptNames` available from iOS 10. The iOS-only toolbar/full-screen-cover branches and macOS-only key commands are guarded. No demonstrated iOS API-name or actor-isolation compile defect was found; inspection is not an iOS build.

Not checked:

- Native toolbar glass grouping, search-tab keyboard activation/origin restoration, tab minimization, pushed-page Back/swipe, and reader hiding.
- Actual sheet detents, content-height settling, pinned footer position under the keyboard, nested presentations, popover adaptation, or modal focus/escape on iPhone.
- Text editing, caret selection, autofocus, read-only selection, touch hit regions, long-press versus scroll, accessibility traversal, and gesture callbacks on device.
- Animation trajectories/timing, press-state raster output, reduced-motion system integration, or Android screenshots. State branches were read; static macOS renders are not interaction tests.
- The fallback-font path when the bundled font is unavailable, or registration in an installed iOS app. The bundled font registers and its weight axis is tested on macOS.
- Exact Android-generated numerical fixtures for CardStepColor, exhaustive pixel parity for every component/theme, or deferred part-2 components. All selected Kotlin files were read; excluded rail/drawer/window/insets/splash mechanisms and the APK updater were not reviewed as ports.

## Commands and final verification

Commands included root `git status --short`, `git diff HEAD`, `git diff --check`, the generator checks, font checksum comparison, local SDK-interface reads, targeted parser/scratch/rule runs and the required full package run. Scratch runs intentionally failed on the findings above; they were deleted before the final clean run.

```text
scripts/kit-test.sh --disable-automatic-resolution
Build complete! (2,27 secs)
✔ Test run with 60 tests in 11 suites passed after 0.316 seconds.
✔ Test run with 100 tests in 10 suites passed after 1.280 seconds.
✔ Test run with 41 tests in 8 suites passed after 0.028 seconds.
✔ Test run with 149 tests in 48 suites passed after 3.078 seconds.
✔ Test run with 61 tests in 10 suites passed after 0.369 seconds.
```

Exit **0**. 411 registered tests across the five test runs, with the same three pre-existing skips (the opt-in network benchmark and two Kotlin scanner tests). All 60 YabaiUI tests pass. Actual final lines:

```text
✔ Test "iOS v1 matches every statement, column, primary key and index in Room v37" passed after 0.046 seconds.
✔ Suite SchemaParityTests passed after 0.053 seconds.
✔ Test "large and empty IN lists bind safely and catalog deltas cross 900-item chunks" passed after 0.359 seconds.
✔ Suite SQLiteParityTests passed after 0.369 seconds.
✔ Test run with 61 tests in 10 suites passed after 0.369 seconds.
```

```text
python3 -I scripts/gen-icons.py --check
AppIconPaths.swift is up to date (60 drawables, 61 names).

python3 -I scripts/test-gen-icons.py
Ran 8 tests in 0.016s
OK

git diff --check
(no output; exit 0)
```

## Files changed and plan handoff

The only retained review change is **`ios/reviews/yabai-ui-kit-1.md`**. No production/test/generator source, dependency, signing setting, Android file, or outside-ios document was changed by this review. Scratch tests and planted feature/app sources were removed; no commit, push or branch operation was performed.

`IOS_PORT_PLAN.md` should keep slice 47 **open / review changes requested**, link this report, and record that the macOS suite and current icon generation pass. Acceptance still requires the findings above to be addressed and the designated iOS build/native interaction review. Do not mark the native iPhone behaviour verified. If neutral cover optical tokens are absent, carry that design-system addition forward explicitly. The plan was not edited.
