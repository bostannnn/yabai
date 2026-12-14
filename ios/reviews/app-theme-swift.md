# Slice 44 — App theme

## 1. Files

All seven files are new under `ios/`.

- `YabaiKit/Sources/YabaiUI/UnifiedReaderSemanticColors.swift`
- `YabaiKit/Sources/YabaiUI/UnifiedReaderDesignTokens.swift`
- `YabaiKit/Sources/FeatureSettings/UnifiedReaderTheme.swift`
- `YabaiKit/Tests/FeatureSettingsTests/ThemeCharacterTest.swift`
- `YabaiKit/Tests/FeatureSettingsTests/UnifiedReaderThemeAddedTests.swift`
- `YabaiKit/Tests/YabaiUITests/AppThemeAddedTests.swift`
- `reviews/app-theme-swift.md`

The existing dependency from FeatureSettings to YabaiUI covers the slice. No changes to the manifest, generated tokens, `UnifiedReaderThemeTokens.swift`, other targets, Android, design system, plan or parity checklist. No new public helpers in existing files.

## 2. Kotlin coverage

### app §35, UnifiedReaderTheme.kt

The twelve declarations below have the Kotlin suffix `UnifiedReaderColorScheme`. The table gives the generated palette for each, including aliases. The single switch in `ThemeMode.designSystemID(systemIsDark:)` uses design IDs independently of stored settings. `appTheme(systemIsDark:)` looks up each ID through `AppThemeID(rawValue:)` and `DesignTokens.themes`.

| Scheme prefix | Swift mode | Design ID and result |
|---|---|---|
| Light | paper, light, system in light | `paper` |
| Dark | Android System Dynamic in dark without dynamic colour | No separate Swift palette. System in dark uses `graphite` by decision |
| Graphite | graphite, dark | `graphite` |
| HighContrast | highContrast | `high-contrast` |
| OledReader | oledReader | `oled` |
| SepiaReading | sepiaReading | `sepia` |
| Terminal95 | terminal95 | `terminal-95` missing, Graphite today |
| CrimsonCourt | crimsonCourt | `crimson-court` missing, Graphite today |
| PanelPop | panelPop | `panel-pop` |
| Blueprint | blueprint | `blueprint` |
| VhsNight | vhsNight | `vhs-night` missing, Graphite today |
| DetectiveFile | detectiveFile | `detective` |

| Kotlin declaration | Swift implementation |
|---|---|
| `UnifiedReaderResolvedTheme(colorScheme, semanticColors, isDark)` | Existing `AppTheme`, new `AppTheme.semanticColors` and `ThemeMode.resolvedIsDark(systemIsDark:)`. No additional wrapper |
| `UnifiedReaderTheme` | `View.unifiedReaderTheme(_:)` and private `UnifiedReaderTheme` modifier in FeatureSettings. Read the enclosing colour scheme, draw the background across safe areas, apply `.appTheme` to the content and set `.preferredColorScheme` on the root |
| `resolveUnifiedReaderTheme`, `staticUnifiedReaderColorScheme` | `ThemeMode.appTheme(systemIsDark:)`, `resolvedIsDark(systemIsDark:)`. Missing palettes fall back by darkness. `unifiedReaderPreferredColorScheme(for:)` returns nil for System and an explicit light or dark preference otherwise |
| `unifiedReaderThemeCharacter` | Existing `AppTheme.character` uses generated pattern, label, bar edge and theme kind. Quiet means no pattern and no accent selection |
| `ColorScheme.toSemanticColors` | `UnifiedReaderSemanticColors.init(theme:)` and `AppTheme.semanticColors` in YabaiUI. Seven surface roles read tokens. Eight reader roles use the palette, `AppTheme.isDark` and existing `AppRGBA.replacingAlpha` |
| `Context.findActivity`, Android dynamic colour branch | Omitted. SwiftUI owns the presentation and iOS has no Android dynamic colour |

### app §35, UnifiedReaderDesignTokens.kt

| Kotlin declaration | Swift implementation |
|---|---|
| `UnifiedReaderShapes` | `AppMaterialShapes` uses generated cover, control and container radii for the five sizes |
| `UnifiedReaderFontFamily`, `manropeFont` | Existing `AppFonts` registers bundled Manrope and sets its variable weight axis for `AppTextStyle.font` with `.sans` |
| `UnifiedReaderTypography` | `AppMaterialTypography` exposes all 15 styles with no tracking and group `material`. The five same-named body and label tokens supply their metrics. The generator also identifies `rowTitle` as titleMedium and `button` as labelLarge, so those two use token metrics too. Eight remaining styles use Kotlin's table |
| `UnifiedReaderPalette` | Generated `AppTheme.colors` owns the values. No second colour table or unused Dark palette constants |

The supporting core declarations are reused. `UnifiedReaderThemeTokens.colors` is available via the environment theme's `semanticColors`. Its `presentation` and `character` come from `UnifiedReaderPresentationTokens()` and `AppTheme.character`. The SwiftUI environment supplies the theme, with the kit's existing Graphite default outside the root. No separate Compose locals or fallback swatches. `ThemeMode.swift` and `CardStepColor.swift` remain unchanged.

Android-only §37 is outside this slice. `AndroidThemeMode.kt` (`applyAndroidThemeMode`, `toNightMode`) uses AppCompat. `AppLaunchSplashTheme.kt` (`AppLaunchSplash`, `launchSplash`, `ApplyLaunchSplashTheme`, `givenLaunchSplash`, `setLaunchSplash`) uses Android splash resources and the Activity lifecycle. None were ported.

## 3. Tests

Five Kotlin tests in scope, all five ported under their original names. **0 unchanged, 5 adapted, 0 skipped, 11 added** for 16 slice tests. No Android app fixtures.

- `ThemeCharacterTest` keeps the Kotlin assertions for membership, OKLab chroma (0.04), distance (0.045), label contrast (4.5), card separation (1.2) and both text contrasts (4.5). It resolves with `mode.isDark`, excludes System explicitly and filters missing IDs out of both sets. Today that leaves eight pickable palettes and two character themes. The other three enter automatically when generated. Swift labels are nonoptional, so the visibility check uses positive alpha. Card and contrast checks reuse YabaiUI.
- Four added FeatureSettings tests cover all 14 modes in both appearances, missing IDs and fallback, resolved darkness, preferred appearance and a SwiftUI rendering probe. The probe compares the window ground and the content's accent under System and forced appearances.
- Seven added YabaiUI tests cover every Paper and Graphite field, the seven aliases across all generated palettes, both generated characters, all 15 text styles and five shape sizes.

The full Android theme test folder also has seven out-of-scope tests. The four in `AppLaunchSplashThemeTest.kt` check Android XML styles, colours and handoff. The three in `AppLaunchSplashResourceTest.kt` check vector resources and animation keyframes. All seven depend on Android-only splash resources.

## 4. Differences and questions

The 2026-12-07 System decision replaces Android dynamic colour and its distinct dark fallback. Android's static System dark ground is `#111417`, Graphite is `#101214`. The hidden Dark preference already uses Graphite on Android. Terminal 95, Crimson Court and VHS Night currently receive Graphite's quiet character as well as its colours. Storage values and availability are unchanged.

The root uses a full-size SwiftUI background and a presentation preference. It does not write a window drawable, set transparent Android bars or change the launch splash. Screens can read the shared tables directly. No iOS-only API was added.

The design system lacks `secondary`, `on-secondary`, `on-tertiary`, `tertiary-container` and `on-tertiary-container`. Both sync and source families are omitted in full, including the three roles that do have base tokens. Other Kotlin scheme roles without generated equivalents are `surfaceDim`, `surfaceBright`, `surfaceVariant`, `onErrorContainer` and `inversePrimary`. None are synthesized. Reader alpha uses the specified decimal values directly in AppRGBA, replacing the source alpha without an intermediate packed Android colour.

### Token comparison

A read-only comparison resolved `UnifiedReaderPalette` references and compared the 25 shared base colours in each of the eight Kotlin schemes with generated sRGB channels. All 200 matched. The seven token-backed styles agree on size, line height and weight. Their generated metadata group is `Text`, exposed as `material` on this scale. Radii agree.

| Theme | Role | Token used | Kotlin |
|---|---|---|---|
| Blueprint | Grid colour alpha | 0.08 | 0x14 / 255 = 20/255 |
| Blueprint | Bar edge alpha | 0.35 | 0x59 / 255 = 89/255 |
| Detective File | Grain colour alpha | 0.13 | 0x21 / 255 = 33/255 |
| Paper | surface-card | `#EAE4DD` | `#E9E3DC` |
| High Contrast | surface-card | `#1A1A1A` | `#1B1B1B` |
| OLED Reader | surface-card | `#191A1B` | `#1A1B1C` |
| Sepia Reading | surface-card | `#E3D7C5` | `#E2D7C5` |

The card column for Kotlin is the result of the existing YabaiUI port of `cardStepColor` with Kotlin's three inputs. No Android runtime was used. Of 56 surface comparisons, 52 agree. Both character themes agree on pattern kind, RGB, label and selection. Detective File's bar edge agrees exactly. The seven known differences have scoped `withKnownIssue` checks and separate assertions for the token values. A new difference on another role or theme still fails the suite.

### Questions for the design system

- Paper's generated card against `#FFF8F0` measures **1.1982:1** using sRGB relative luminance. The calculated card measures **1.2094:1**. The first is just below the design system's strict 1.2:1 minimum. Should the system regenerate the four card colours using the same step calculation? This slice retains the tokens.
- Keep the two existing open questions about missing palettes and semantic families. The resolver and its tests pick up the three new IDs automatically. To generate and draw their actual patterns, `scripts/gen-tokens.py`, `AppGroundPattern` and `AppGround` will need dot grid and scanline support. The existing `DesignTokensTests.spotValues` also pins eight themes. Those changes belong with the design-system update.

## 5. Verification

Both requested filters ran offline from `ios/` with the populated SwiftPM cache. The first YabaiUI run identified the four card differences above. The rerun checks each exact pair. There were no warnings in the new files. The dependency manifest for ZIPFoundation warns about watchOS v4. The initial package build also warned about redundant try/await in existing DataGrimmory tests.

The three skips in FeatureSettings are the existing legacy migration test and two tablet layout tests. No slice test is disabled. The Mac probe exercises the modifier with ImageRenderer. The full suite, iOS simulator builds, actual device appearance changes, status bars, safe areas and launch handoff remain for external verification.

`scripts/kit-test.sh --disable-automatic-resolution --filter FeatureSettingsTests`

```text
✔ Test addedRootRendersWindowGroundAndOverridesOnlyTheContentAppearance() passed after 0.013 seconds.
✔ Suite UnifiedReaderThemeAddedTests passed after 0.014 seconds.
✔ Test run with 87 tests in 18 suites passed after 0.014 seconds.
```

`scripts/kit-test.sh --disable-automatic-resolution --filter YabaiUITests`

```text
✔ Test nativeNavigationFrame() passed after 0.011 seconds.
✔ Suite ComponentRenderTest passed after 1.306 seconds.
━ Test run with 136 tests in 23 suites passed after 1.306 seconds with 7 known issues.
```

## 6. Suggested plan and parity updates

Record line 44 as implemented in YabaiUI and FeatureSettings, pending reviewer checks. System follows Paper and Graphite. Eight palettes are available, three modes fall back, and sync and source roles remain open. Record the seven differences above. Line 46 should apply `.unifiedReaderTheme(mode)` at the app root. Lines 57 and 60 can use the Material role tables.

In `ios/parity/journal-lists-downloads-settings.md`, annotate these “Theme system” lines as partial. Leave checkboxes open until verified on the phone.

| Line | Progress and remaining work |
|---|---|
| 393–396 | All 14 modes resolve, including both legacy aliases. The picker, three missing palettes and device checks remain |
| 397 | Seven surface roles and eight reader roles available. Sync, source and the Paper card contrast question remain |
| 398 | Blueprint and Detective File use generated characters. The other three await tokens. Screen and navigation use remain to verify |
| 399–400 | Full Manrope Material type scale and five shapes available. Existing book serif unchanged. Screen verification remains |
| 404 | Root draws the theme ground and requests the system appearance. Line 46 owns hookup. Android launch splash and explicit transparent bar APIs are excluded |
