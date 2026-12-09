# Slice 47 — YabaiUI foundation and tab bar frame

## 1. Files created or changed

Implementation is in `YabaiKit/Sources/YabaiUI/`. The Kotlin → Swift table below lists the 33 source-file counterparts (including only `appCount` from AppTabPill). Also added:

- `AppTabBar.swift`: the new iPhone navigation frame.
- `SVGPathParser.swift` and `Generated/AppIconPaths.swift`: SVG parsing and generated vector data.
- `KitGallery.swift`: an interactive gallery, a non-scrolling snapshot form, and the shared Graphite/Paper preview harness. Component files have previews using that harness.
- `Resources/Manrope.ttf`: byte-for-byte copy of the Android font.
- `scripts/gen-icons.py`, `scripts/test-gen-icons.py`: standard-library generation, stale-output checking and eight Python tests.
- Eleven files in `YabaiKit/Tests/YabaiUITests/`: `AppSkeletonTest`, `AppTopBarCentredRowTest`, `CardStepColorTest`, `AppLayoutRuleTest`, `DesignSystemRuleTest`, `FeatureMaterialImportRuleTest`, `UISourceRules`, `SourceRuleDetectionTest`, `TypographyAndCountTest`, `IconParserTest`, `ComponentRenderTest` (all `.swift`).
- This report.

Changed `Package.swift` only to declare YabaiUI's `Resources`. Changed the obsolete font-metadata comment in `TokenValues.swift`. No dependency, signing, Android, other-target, other-test or fixture change. `Generated/DesignTokens.swift` and `scripts/gen-tokens.py` are unchanged. No commit, push or branch operation.

`../IOS_PORT_PLAN.md` was already modified when this session started; it was not written by this session.

## 2. Kotlin coverage and phone mapping

Kotlin components below are under `core/ui-components/src/main/java/com/example/unifiedreader/ui/components/`; theme files are under `core/ui-theme/src/main/java/com/example/unifiedreader/ui/theme/`. Swift files are under `ios/YabaiKit/Sources/YabaiUI/` unless stated otherwise.

| Kotlin file | Swift file | Phone/platform treatment |
|---|---|---|
| AppLayout.kt | AppLayout.swift | Always Compact; generated gutter/insets/radii plus named component-prose constants. No width-class branch. |
| AppIcons.kt | AppIcons.swift; Generated/AppIconPaths.swift | 60 drawables, 61 names (Clear aliases Close), same Kotlin names. Cached paths and template images; no SF Symbols. |
| AppGround.kt | AppGround.swift | Generated patterns only. Small, deterministic, cached tiles; screen-size changes reuse them. |
| AppGlass.kt | AppGlass.swift | Native iOS glassEffect; macOS material. No Haze state or source registration. |
| AppPress.kt | AppPress.swift | ButtonStyle, scale 0.96, pill-to-square radius 14 and the same fast spring. Reduce Motion disables animation. |
| AppDivider.kt | AppDivider.swift | Token colour and named hairline thickness; sheet divider alpha 0.6. |
| AppSkeleton.kt | AppSkeleton.swift | Same clock-period calculation and cubic easing; TimelineView follows view lifetime. No launch-splash hold. |
| AppScreenTitle.kt | AppScreenTitle.swift | Compact 32/36, two lines, heading accessibility. Content titles only. |
| AppSectionHeading.kt | AppSectionHeading.swift | Compact 18/24; system count styling, generated label accent, heading accessibility. |
| AppButtons.kt | AppButtons.swift | Filled/tonal/text/outlined/destructive variants, icon variants and inherited-colour spinner. Native button actions; required icon labels. |
| AppControls.kt | AppControls.swift | Checkbox, native switch, custom 18-point-track slider, round check. Slider supports RTL, steps, accessibility adjustment and macOS directional keys. |
| AppTextField.kt | AppTextField.swift | Native text editing/secure editing with kit outline, floating label, supporting/error/read-only/disabled/multiline states. |
| AppSearchField.kt | AppSearchField.swift | Editable and door modes, clear, autofocus, trailing slot and submit. The phone's top-level search lives in AppTabBar instead. |
| AppChip.kt | AppChip.swift | Selected/unselected, disabled, count, icons, exclusive long-press versus tap, press feedback and named accessibility action. |
| AppStatusPill.kt | AppStatusPill.swift | Filled good/problem dots and neutral ring, with the original meanings and system sizes. |
| AppProgress.kt | AppProgress.swift | Determinate/indeterminate bars and circles, progress fill and ring. System default bar height wins. Reduced-motion loops pause. |
| AppBookType.kt | AppBookType.swift | System serif for books, app face for comics; original weight selection, asymmetric cover shape, spine gradient and two-layer comic pile. |
| AppPanel.kt | AppPanel.swift | Token-backed flat panels, clickable panels, background and badge. No Material tonal-elevation mechanism. |
| AppPanelHeader.kt | AppPanelHeader.swift | Back/title/subtitle/actions/Close slots, consistent system insets and 64 minimum height. |
| AppSheet.kt | AppSheet.swift | `.sheet`, native drag indicator, four height policies, header and pinned full-width primary action. |
| AppSheetSections.kt | AppSheetSections.swift | Sheet labels, optional current value, inset divider and 16-point section end. |
| AppSideSheet.kt | AppSideSheet.swift | Same system bottom-sheet path on both build platforms; no side-docked window or predictive-back implementation. |
| AppTopBar.kt | AppTopBar.swift | Toolbar modifier: leading controls and grouped trailing actions; inline name for pushed pages, system Back. Optional solid background supports selection chrome. |
| AppTopBarCentredRow.kt | AppTopBarCentredRow.swift | Same pure placement function and tests; RTL-aware custom Layout retained for in-content bars, not phone top-level search. |
| AppScreenHost.kt | AppScreenHost.swift | Scroll/content frame with system safe areas, 8 top and 24 bottom content margins. Native NavigationStack owns transitions and interactive Back. |
| AppSegmented.kt | AppSegmented.swift | Equal-width 36-point segments, 4-point track inset, generated control/inner radii. |
| AppMenu.kt | AppMenu.swift | Anchored kit popover with custom rows; 44/56 heights. Switch rows can remain open. System template icons are also available separately. |
| AppDialog.kt | AppDialog.swift | Kit cards in a native modal host; confirm/dismiss actions, optional leading image/subtitle, short content or scrolling fallback, searchable list-card composition. |
| AppTabPill.kt (function only) | AppTabPill.swift | `appCount(Int32)` with ASCII US grouping; no tab-pill view. |
| AppMotion.kt | AppMotion.swift | Original spring stiffness/damping ratio translated using mass 1 and damping `2ζ√k`; original motion constants retained. |
| CardStepColor.kt | CardStepColor.swift | Float stepping, Oklab interpolation, sRGB quantization and WCAG contrast. Generated palette values remain authoritative for actual themes. |
| UnifiedReaderThemeCharacter.kt | UnifiedReaderThemeCharacter.swift | Derived from generated AppTheme kind/pattern/colour tokens; no additional theme catalog. |
| UnifiedReaderThemeTokens.kt (non-generated part) | UnifiedReaderThemeTokens.swift | Environment and modifier, font/text-style APIs, phone typography, presentation aliases and scrim-opacity policy. No copy of the stale literal fallback palette. |
| No Kotlin counterpart | AppTabBar.swift | Native tabs and search role; independent NavigationStacks; scroll-down minimization; no accessory. |

Read `ThemedTopBarContainer` in `app/.../UnifiedReaderTopBars.kt`: its surface visibility, optional solid container and content delegation are represented by the toolbar slots and optional container token. On iPhone, the OS owns toolbar glass appearance; `surfaceVisible` is retained as a migration argument, not used to draw an Android-style glass slab. The native Back button is not replaced, preserving the edge swipe.

### Tab contract

Initialize the caller's selection with `AppTab.initial` (`.library`). Tab order is Library, Lists, Journal, Settings, then the search-role tab. Icons:

- Library: `CollectionsBookmark` (Kavita's drawer icon, also the system's AppTabBar drawing).
- Lists: `Checklist`.
- Journal: `History`.
- Settings: `Settings`.
- Search: `Search`.

The latter three destination icons were checked in `feature/navigation/.../SourceNavigationDrawer.kt`; sources remain the Library toolbar's responsibility. The generic search builder receives the tab that invoked search. Its caller owns the current source/series/list search scope; Journal and Settings should map to the current source's library. Query and selection are bindings. Selection changes through the tab binding capture search origin before switching content.

### Intentionally not ported

Part 2: AppAnchoredCard, AppBookRow, AppCheckRow, AppCoverStack, AppEmptyState, AppFloatingPanel, AppFormRows, AppLetterGrid, AppLetterStrip, AppListCover, AppListRow, AppRangeSlider, AppReorder, AppSearchPanel, AppSettingsList, AppSnackbar, AppTabPill's view, AppTileGrid, AppTimeline, AppToast and AppCoverColors. ReaderPageColors remains with the reader frame.

Not ported at all: AppNavigationRail, AppDrawerItem, AppWindowSize, AppWindowInsets and AppLaunchSplashHold. The phone has tabs, is always Compact, uses system safe areas and has a static launch screen. DrawerMenuButton was read but not copied. No APK updater work.

## 3. Tests

The two Kotlin modules contain **45 tests**: 36 in ui-components and 9 in ui-theme. This slice covers 17:

| Kotlin suite | Kotlin cases | Swift treatment |
|---|---:|---|
| AppSkeletonTest | 4 | Faithful inputs/assertions. |
| AppTopBarCentredRowTest | 3 | Faithful inputs/assertions, including tablet widths for the pure function. |
| CardStepColorTest | 2 | Faithful inputs/assertions. |
| AppLayoutRuleTest | 3 | Swift counterparts. Medium/Expanded runtime assertions are replaced by the settled always-Compact policy; the wide token is still checked. |
| DesignSystemRuleTest | 4 | Swift title-owner rule and zero-literal rules; multiline argument-counting case retained in Swift form. No ratcheting baselines. |
| FeatureMaterialImportRuleTest | 1 | Swift primitive/presentation/SF Symbol counterpart. |

Thus **9 behavioral tests ported faithfully**, **8 platform/source-rule counterparts**. None of the 9 behavioral cases is weakened or missing.

Not ported: AppWindowSizeTest (3, no width classes) and AppLaunchSplashHoldTest (5, no runtime launch hold). Deferred: AppFloatingPanelLayoutTest (5), AppReorderTest (4), AppAnchoredCardPlacementTest (4), AppCoverColorsTest (7), all part 2.

Added **38 tests** beyond those 17, giving **60 YabaiUI tests including the existing 5 token tests**:

- One additional card-contrast case for Detective File's faint text.
- Seven icon-parser tests: every icon parses and lies within its translated viewport; hand-computed Add cross points/bounds; all command families, relative/absolute paths, implicit repeats, exponents, arcs, reflections and malformed inputs. The Add cross is bounded by 200...760 on both axes with 80-wide arms. Quarter-circle arc controls are checked against 5.522847498.
- Four typography/count tests: requested count inputs plus Int32.min; every generated text size/line-spacing value and the phone overrides; real font registration and variable weight-axis values; book/comic weight behavior.
- One extra colour/font source rule and two rule-detector tests, including temporary-file creation/removal and multiline variants.
- 23 render/regression tests covering component families and states, including Graphite/Paper gallery snapshots and the dialog initializer-slot regression.

ImageRenderer checks actual raster dimensions at scale 1, including row/header 64, custom bar 56, visible icon button 40, button 40, dialog action 42, chip 36, segment track 44, search 40, single-line field 56, status 28/dot 8, divider 1, progress 4, round check 22 and icon 24. Assertions carry their source number. The native toolbar/tab containers are checked at a proposed viewport, **not asserted to have a 56-point OS bar**.

Snapshots are test outputs at `YabaiKit/.build/ui-kit-renders/gallery-{graphite,paper}.png`; the static kit portions were visually inspected. **ImageRenderer does not rasterize AppKit text editors, switches or scroll/navigation content fully**: some produce unsupported-view placeholders or only the enclosing surface. Their raster tests establish layout/frame size, not successful native-control painting. This is recorded rather than hidden by a fake preview control. The non-scrolling gallery form permits inspection of the actual kit-drawn components. Native controls need the reviewer’s simulator check.

No Android/Gradle test or Kotlin fixture writer was run in this sandbox. The nine original behavioral tests, source rules and additional Swift checks are the evidence here; this is not a claim of captured Android pixel parity.

### Source-rule mapping and planted violations

Scan root: `YabaiKit/Sources/`. YabaiUI and explicitly listed non-drawing Core/Data/App logic targets are excluded. New targets are scanned unless explicitly excluded. Allowed count is zero.

| Kotlin rule | Swift counterpart |
|---|---|
| Own `contentInset + N.dp` | Own content-inset/content-top arithmetic with numeric literals. |
| Literal padding/`PaddingValues` | Numeric literals inside balanced, multiline `.padding`, `.contentMargins`, `.safeAreaPadding`, `EdgeInsets` calls. |
| Literal `RoundedCornerShape` | Numeric literals in `.cornerRadius`, `RoundedRectangle`, `UnevenRoundedRectangle`; also literal `spacing:`. |
| AppScreenTitle owner allowlist | Swift LibraryHeader, UserListPage and SourceStartFlow paths only. |
| Raw Material imports/defaults/icons | Raw Button/Toggle/Slider/fields/Picker/ProgressView/Divider/Menu/GroupBox and raw sheet/popover/alert presentation; `Image(systemName:)`, `Label(systemImage:)`. |
| Theme/typography discipline | Literal Color constructors/named colours and `.font(.system...)`/`Font.system`. |

Comments and string contents are masked, so example text does not create violations. This is a lexical guard, not a Swift semantic analyzer.

Actual fail runs used a disposable `Sources/FeatureRuleProbe/Probe.swift` (not a package target). Each was run separately with `kit-test.sh --disable-automatic-resolution --filter <suite>`:

```text
AppLayoutRuleTest exit 1
Test run with 3 tests in 1 suite failed ... with 1 issue.
DesignSystemRuleTest exit 1
Test run with 5 tests in 1 suite failed ... with 1 issue.
FeatureMaterialImportRuleTest exit 1
Test run with 1 test in 1 suite failed ... with 1 issue.
```

Inputs respectively: `AppLayout.contentTop + 4`, `.padding(20)`, `Image(systemName: "star")`. The scratch file/directory were deleted. The final clean full test run passes all three suites.

## 4. Design-system precedence, deviations and questions

| Disagreement/platform mechanism | Followed |
|---|---|
| Android Compact drawer versus iPhone tabs | iPhone system TabView; no drawer/rail. |
| Android top-level search and single glass slab | Separate native toolbar controls; search-role tab at bottom. |
| Android manually padded 76-point bar frame plus content top | Native toolbar safe area plus 8-point scroll-content margin; no duplicate 76-point inset. |
| Android custom screen/predictive-back transitions | Native NavigationStack transitions and edge swipe. |
| Side-sheet docking / Compact always-full behavior | Four system bottom-sheet options: full, half-to-full, half, content. Primary action remains outside the scrolling body. |
| Haze blur/tint/explicit glass-source link | iOS glassEffect; macOS regularMaterial. |
| Runtime launch-splash hold in skeleton | Static launch screen; pulse remains, launch hold omitted. |
| Progress bar Kotlin 6 | System AppProgressBar README 4. |
| Chip count Kotlin 75% | System README/token prose 70%. |
| Header Kotlin trailing inset 20 without Close and no minimum | System trailing 8 and minimum 64 in all states. |
| Icon button default Material 48 layout slot | System drawing: 40 visible, 48 hit target. The hit shape expands without inflating the visible header. |
| General Material button padding / shape defaults | System pill/40 height, 24 horizontal inset; text 12; dialog actions retain their explicitly specified 42 height and 20 inset. |
| Phone period title size-only token prose | Preview CSS supplies 26/32; named phone override uses both. |
| Compact heading count Kotlin 14 | Component README/drawing count 15; heading itself stays 18/24. |
| Search Kotlin leading/trailing 14/2 and 20/18 icons | System drawing 12/16 and 24-point icons. Door and clear behavior retained; active source-accent edge/cursor uses generated tertiary, matching the active Kotlin semantic mapping. |
| Text-field Material/default shape and label presentation | System control radius and floating top-edge label, 56-point single-line field. |
| Presentation fallback shelf padding 14/12, gap 12 | System inset 20 and grid-gap 16. |
| Literal fallback semantic palette and rounded 8-bit character alphas | Generated theme palette and exact system alphas; no duplicate fallback palette. |

Dialogs use **kit cards** because the system requires a 380-point surface, 28 corners, 24 inset, arbitrary form/list content and pill actions. Native alerts cannot preserve that composition. The host is a native modal presentation (full-screen transparent host on iOS, system sheet host on macOS), with the kit scrim/card, dismiss semantics and modal accessibility. This is separate from task bottom sheets.

Manrope registration is lazy and process-once. Its actual PostScript name is read from the resource (`Manrope-ExtraLight`); Core Text's `wght` axis is explicitly set for each text style. Failed registration uses a system font. The font's embedded name record names SIL OFL 1.1 and links to openfontlicense.org, but **no complete Manrope licence text was found in the repository**. Other EPUB fonts' OFL files were not substituted; no invented licence file was added.

No haptics were added: none of the selected Kotlin files requests haptic feedback. Accessibility labels are required by the kit's icon-only controls; decorative icons are hidden. Counts use tabular figures.

Remaining review points:

- iOS-only branches were inspected against the installed SDK, not compiled or run for the simulator, per the brief. The reviewer must check native toolbar grouping, search activation, scroll minimization, sheet detents/content sizing, interactive Back and long-press-versus-scroll on device/simulator.
- The font licence text and the already-open three missing themes remain design-system/repository questions. Theme inventory exists only in generated AppThemeID/DesignTokens.
- The generated system palette does not include Android's `secondary`, `on-secondary`, `on-tertiary`, `tertiary-container` or `on-tertiary-container` roles. This slice does not recreate the unused reader/sync/source fallback palette from UnifiedReaderThemeTokens. Components use generated roles; missing roles needed by a future reader/sync slice must first be settled in the system. ReaderPageColors is explicitly later work.
- Generic Swift slots/closures and bindings replace Compose modifier/scope/keyboard types. This is not a binary or source-compatible Kotlin API. The kit has no app/server dependencies and creates no detached work.

## iOS API names checked in the SDK

SDK path was obtained with `xcrun --sdk iphonesimulator --show-sdk-path`:

```text
/Applications/Xcode.app/Contents/Developer/Platforms/iPhoneSimulator.platform/Developer/SDKs/iPhoneSimulator27.2.sdk
```

Read SwiftUI/SwiftUICore `.swiftinterface` declarations for the uncertain APIs. Relied on:

- `View.glassEffect(_:in:)`, `Glass.regular`, `Glass.tint(_:)` (iOS-only branch).
- `TabView(selection:)`, `Tab(value:content:label:)`, `Tab(value:role:content:label:)`, `TabRole.search`.
- `View.tabBarMinimizeBehavior(_:)`, `TabBarMinimizeBehavior.onScrollDown` (iOS-only branch).
- `ToolbarItemGroup`, `ToolbarItemPlacement.topBarLeading`, `.topBarTrailing`; macOS `.navigation`/`.primaryAction`.
- `navigationBarTitleDisplayMode(.inline)`, `toolbarBackground(_:for:)` and `.navigationBar` (iOS-only branch).
- `sheet`, `presentationDetents(_:selection:)`, `PresentationDetent.large`, `.medium`, `.height`, `presentationDragIndicator(.visible)`, `presentationBackground`, `presentationCornerRadius`.
- `searchable(text:prompt:)`, `NavigationStack`, `ImageRenderer.cgImage`, template-rendered `Image`.

The installed SDK is 27.2, but the package's unchanged minimum remains iOS/macOS 26. No simulator build was attempted.

## 5. Commands and final output

Required full run:

```text
scripts/kit-test.sh --disable-automatic-resolution
Build complete! (2,46 secs)
✔ Test run with 60 tests in 11 suites passed after 0.284 seconds.
✔ Test run with 100 tests in 10 suites passed after 1.236 seconds.
✔ Test run with 41 tests in 8 suites passed after 0.028 seconds.
✔ Test run with 149 tests in 48 suites passed after 2.992 seconds.
✔ Test run with 61 tests in 10 suites passed after 0.377 seconds.
```

411 registered tests total; the three pre-existing skips remain (network's opt-in 256 MiB benchmark and two CoreModel Kotlin scanner tests). No new skips and no YabaiUI compiler warnings. Actual last lines:

```text
✔ Test "title paging orders by sort key and the alphabet buckets give per-letter offsets" passed after 0.054 seconds.
✔ Suite RemoteCatalogGridPagingTest passed after 0.055 seconds.
✔ Test "large and empty IN lists bind safely and catalog deltas cross 900-item chunks" passed after 0.367 seconds.
✔ Suite SQLiteParityTests passed after 0.377 seconds.
✔ Test run with 61 tests in 10 suites passed after 0.377 seconds.
```

```text
python3 -I scripts/test-gen-icons.py
Ran 8 tests in 0.026s
OK

python3 -I scripts/gen-icons.py --check
AppIconPaths.swift is up to date (60 drawables, 61 names).

git diff --check
(no output; exit 0)
```

Targeted render/typography/parser/rule runs and the intentional failing runs are described above. An initial compile error in a custom accessibility-action call, a one-point single-line field excess, and the dialog-slot ambiguity were corrected before the final run. ImageRenderer-only placeholder behavior remains explicitly documented, not treated as an app rendering result.

## 6. Suggested IOS_PORT_PLAN.md update (reviewer applies)

Record slice 47 as implemented on macOS and awaiting the designated iOS simulator build/review. YabaiUI now has its foundation/control kit, generated Material Symbols paths/parser, process-registered Manrope, generated-theme environment, phone typography, native toolbar/sheet adapters, and generic four-tab/search frame. 60 YabaiUI tests pass, 411 package tests registered with only the three existing skips; icon generator's eight tests and stale check pass. All three source rules were verified to fail on planted violations and pass after cleanup.

Preserve the part-2 and reader-frame exclusions. Carry forward the missing three themes and missing Manrope licence text, plus the need to settle any absent semantic palette roles before a later slice uses them. Do not mark the iOS simulator build, native interaction checks or device visual acceptance as completed by this session.


## Fix round 1

All nine findings in `yabai-ui-kit-1.md` are fixed, and the dialog-width check no longer sets the width it asserts. The final macOS package run passes with **70 YabaiUI tests**, **421 registered package tests**, the same three pre-existing skips, and **no compiler warnings**. No iOS simulator build or device interaction check was performed.

Paths in this section: **S** = `YabaiKit/Sources/YabaiUI`, **T** = `YabaiKit/Tests/YabaiUITests` (relative to `ios/`).

### Findings, changes and regression evidence

| Finding | Changed file and line | Regression test |
|---|---|---|
| 1. P1, line heights | `S/UnifiedReaderThemeTokens.swift:18`: `.lineHeight(.exact(points: style.lineHeight))` replaces the point-size subtraction; removed the misleading `lineSpacing` property. | `T/TypographyAndCountTest.swift:12`, `everyTextStyleRendersItsTokenLineHeight`: renders one and two identical lines for all 16 generated styles and all seven named kit styles. The height increment must equal the token within 1 point, including body-medium 20, panel-title 26 and phone display 36. Replaces the old formula-only test. |
| 2. Centred-row slots | `S/AppTopBarCentredRow.swift:42`: each edge slot is one zero-spacing HStack and the centre one ZStack, even when empty. `:27` lets SwiftUI mirror logical placement once. | `T/FixRoundOneRenderTest.swift:37`, `centredRowKeepsMultipleAndEmptySlots`: two trailing actions, leading action and centre, with physical pixel positions checked in LTR and RTL; also empty leading, centre and trailing slots. |
| 3. RTL slider | `S/AppControls.swift:65`: fix the drawing subtree to physical LTR coordinates; apply the caller's direction once to the thumb, fill and pointer conversion. Keyboard/accessibility direction handling is retained. | `T/FixRoundOneRenderTest.swift:62`, `sliderThumbAndFillShareDirection`: 0.25 and 0.75 in both directions; checks the four thumb columns above the track plus the active/inactive track colours. |
| 4. Caller colours | `S/AppPress.swift:28` and `:44`: a nil override leaves the foreground style inherited. `S/AppButtons.swift:12`, `:43`, `:55`, `:68`, `:85`: `Color?` container/content overrides on filled, tonal, text, outlined and icon buttons, including string and custom-label overloads. `S/AppPanelHeader.swift:10`, `:25`, `:30`: optional container/content colours, inherited content when nil. Defaults still use palette tokens; the subtitle retains Kotlin's explicit on-surface-variant. | `T/FixRoundOneRenderTest.swift:76`, `pressAndHeaderInheritCallerForeground`, checks Paper error-colour pixels in an icon and header action. `:90`, `buttonsAndHeaderAcceptComputedColourOverrides`, renders arbitrary computed colours through every button wrapper, AppPress and the header, checking both background and ink. |
| 5. Rule scope | `T/UISourceRules.swift:9`: scan package drawing targets and sibling `ios/Yabai/`; skip the latter if absent. Logic/kit exclusions apply only to package targets; the title-owner allowlist remains explicit. | `T/SourceRuleDetectionTest.swift:23`, `allRulesScanTheAppAlongsidePackageFeatures`, creates a temporary iOS tree, verifies the absent-app case, then plants/removes violations for all three rules. The actual three suites also each failed with a probe in the real `ios/Yabai/` directory; see commands below. |
| 6. Progress ring | `S/AppProgress.swift:65`: measure the host, clamp the outer diameter to its smaller side and the requested diameter, and centre it. | `T/FixRoundOneRenderTest.swift:121`, `progressRingClampsAndCentresInHost`: opaque bounds for 24×24, 60×24, 24×60 and 60×60 hosts with requested diameter 40. Padding exposes any overflow. |
| 7. Cover shading | `S/AppBookType.swift:4`, `:30`, `:46`: named neutral black shadow and white highlight constants, with a comment explaining that art shading is theme-independent. Removed inverse-scrim derivation. | `T/FixRoundOneRenderTest.swift:129`, `coverShadingIsNeutralAndThemeIndependent`: far-pile white art is neutral at 55% black, and spine rasters over fixed grey art agree across Paper, Sepia and Graphite. |
| 8. Dialog action weight | `S/UnifiedReaderThemeTokens.swift:80`: named `AppTypography.dialogAction`, weight 600. `S/AppDialog.swift:41`, `:46` pass it through the button text-style parameter; ordinary buttons retain weight 500. | `T/FixRoundOneRenderTest.swift:141`, `dialogActionsRenderSemibold`: confirm, dismiss and destructive actions match an explicit 600-weight label raster; the ordinary button matches 500. |
| 9. Compact arc flags | `S/SVGPathParser.swift:102`: track arc argument positions and consume each flag as exactly one `0`/`1` character, including implicit repeated arcs. General number lexing remains unchanged. | `T/IconParserTest.swift:60`, `compactArcFlagsAreSingleCharacters`: the requested `M10 0 a10 10 0 01-10 10`, all four flag combinations with an adjacent positive coordinate, repeated arcs, and malformed/non-single-character flags. |
| Weak dialog-width test | Removed the two forced-width assertions from `T/ComponentRenderTest.swift:103`; production maximum widths are unchanged. | `T/FixRoundOneRenderTest.swift:161`, `dialogsOwnTheirMaximumWidth`: propose width 900 to each bare card and assert its returned width is at most 380. Temporarily replacing both maximum-width constraints with infinity made both assertions fail; restored afterwards. |

Before editing typography, read the installed macOS and iPhoneSimulator 27.2 SDK SwiftUICore interfaces and CoreText's `AttributedString.LineHeight` interface. Both expose `View.lineHeight` and `.exact(points:)` with **iOS 26 / macOS 26 availability**. This handles line heights below Manrope's natural metrics without clamping a negative spacing adjustment. No new iOS-only API was introduced; the original report's iOS-only API list and guards remain applicable.

For failure evidence, temporarily restored the original ten implementation files and source-rule helper, ran the regression suites, then restored the fixed files in a `finally` block. All nine finding-specific tests failed on the original code (22 tests run, 57 issues). The new colour-override API test was excluded from that old-source run because those initializers did not exist; its runtime checks pass on the final API. All scratch files and temporary mutations were removed.

### Files and Kotlin coverage

Changed ten implementation files listed above. Changed existing test files `TypographyAndCountTest.swift`, `ComponentRenderTest.swift`, `IconParserTest.swift`, `SourceRuleDetectionTest.swift` and `UISourceRules.swift`; added `FixRoundOneRenderTest.swift`; appended this section to this report. No other task-owned changes.

Kotlin coverage for this round: `AppTopBarCentredRow.kt`, `AppControls.kt`, `AppButtons.kt`, `AppPress.kt`, `AppPanelHeader.kt`, `AppProgress.kt`, `AppBookType.kt`, `AppDialog.kt`, the typography/token contract, the icon-path parsing contract delegated by `AppIcons.kt`, and the three source-rule suites. The existing slice coverage and part-2 exclusions remain as listed above; no additional Kotlin component was ported.

The Kotlin modules still have **45 tests**. This slice retains **17 counterparts**: nine behavioral cases, six scanner/enforcement counterparts (including the multiline scanner case), and two settled iPhone-policy adaptations. The five source scans identified as weakened by missing app scope now include the app. No Kotlin case was removed or newly skipped. The remaining 28 are unchanged: eight intentionally excluded platform cases and 20 deferred to part 2. This round adds **10 Swift tests** (eight render tests, one parser test and one rule-scope test), replaces the formula test, and strengthens the dialog-width coverage: 60 → 70 YabaiUI tests.

No new unresolved behavior deviation. Computed `Color?` overrides and named neutral cover-shading constants follow the explicit fix-round instructions; neither requires editing generated tokens or the design system. The earlier font-license/theme-inventory questions and native interaction acceptance remain outside this round.

`Generated/DesignTokens.swift`, `scripts/gen-tokens.py`, `Package.swift`, and `reviews/yabai-ui-kit-1.md` match their starting SHA-256 values. The pre-existing outside-ios `IOS_PORT_PLAN.md` diff also matches its starting hash. A separate `ios/AGENTS.md` update appeared during the session; it was read and preserved, not edited by this task. No other target, Android source, signing setting, branch or commit was changed.

### Commands and final output

Required full run, exit 0:

```text
scripts/kit-test.sh --disable-automatic-resolution
Build complete! (2,29 secs)
✔ Test run with 70 tests in 12 suites passed after 0.357 seconds.
✔ Test run with 100 tests in 10 suites passed after 1.273 seconds.
✔ Test run with 41 tests in 8 suites passed after 0.027 seconds.
✔ Test run with 149 tests in 48 suites passed after 3.211 seconds.
✔ Test run with 61 tests in 10 suites passed after 0.406 seconds.
```

Actual final lines:

```text
✔ Suite RemoteCatalogGridPagingTest passed after 0.059 seconds.
✔ Test "observations emit initially, after commit, and for equal results without deduplication" passed after 0.044 seconds.
✔ Test "large and empty IN lists bind safely and catalog deltas cross 900-item chunks" passed after 0.390 seconds.
✔ Suite SQLiteParityTests passed after 0.406 seconds.
✔ Test run with 61 tests in 10 suites passed after 0.406 seconds.
```

The three existing skips are the opt-in CoreNetwork 256 MiB benchmark and the two Kotlin-source scanner cases in CoreModel. There are no new skips and no YabaiUI or test compiler warnings.

```text
python3 -I scripts/gen-icons.py --check
AppIconPaths.swift is up to date (60 drawables, 61 names).

python3 -I scripts/test-gen-icons.py
Ran 8 tests in 0.018s
OK

git diff --check
(no output; exit 0)
```

Actual planted violations, each in `ios/Yabai/FixRoundOneRuleProbe.swift`, run with `scripts/kit-test.sh --disable-automatic-resolution --filter <suite>`:

```text
AppLayoutRuleTest: AppLayout.contentTop + 4
exit 1; 3 tests, 1 issue
DesignSystemRuleTest: Text("x").padding(20)
exit 1; 5 tests, 1 issue
FeatureMaterialImportRuleTest: Image(systemName: "star")
exit 1; 1 test, 1 issue
```

The probe and newly created app directory were deleted. The final clean full suite includes all three rules. Additional focused runs used `--filter YabaiUITests`, `--filter FixRoundOneRenderTest`, and the original-code regression selection `--filter 'FixRoundOneRenderTest|TypographyAndCountTest|IconParserTest|SourceRuleDetectionTest'`. The dialog-width mutation used `--filter FixRoundOneRenderTest/dialogsOwnTheirMaximumWidth` and exited 1 with two issues, then was restored before the passing full run.

### Suggested IOS_PORT_PLAN.md update (reviewer applies)

Record slice 47 fix round 1 as implemented: all nine review findings addressed, 70 YabaiUI tests and 421 registered package tests passing with the three existing skips, both icon checks passing, all three rules verified against app-target probes. Link this section for independent re-review. Keep iOS simulator compilation and native interaction/visual acceptance pending for the designated reviewer; no new iOS-only APIs were introduced in this round. Preserve the existing part-2 scope and unrelated open questions. Do not edit the plan from this session.
