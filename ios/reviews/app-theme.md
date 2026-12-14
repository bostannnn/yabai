# Slice 44 review — App theme

## Findings

### 1. Medium — The membership test misses a character accent on a quiet theme

**Ran a scratch mutation test.** In a copy of the Swift test, I changed only Paper's label from
on-surface (`#1B1C1F`) to primary (`#405F6B`). The theme stayed quiet, with no pattern and no
accent selection.

- **Kotlin** — `app/src/test/java/com/example/unifiedreader/ui/theme/ThemeCharacterTest.kt:32–37`
  compares the whole character with `UnifiedReaderQuietCharacter`. Giving Paper that explicit label
  makes the objects unequal, so the test fails. See `core/ui-theme/src/main/java/com/example/unifiedreader/ui/theme/UnifiedReaderThemeCharacter.kt:34–42`.
- **Swift** — `YabaiKit/Tests/FeatureSettingsTests/ThemeCharacterTest.swift:24–29` checks only
  selection and pattern. The test passed even though the label changed. The same predicate ignores
  the bar edge. Both colours are already available in `YabaiKit/Sources/YabaiUI/UnifiedReaderThemeCharacter.swift:9–13`.

Check the quiet defaults too. In the generated representation these are on-surface for the label
and outline-variant with alpha 0.28 for the edge. All six current quiet themes have those values.

### 2. Low — Two contrast tests can round a failure up to 4.5

**Ran scratch comparisons and a copy of both tests with substitute foregrounds.** The backgrounds
are current colours. The foregrounds below are test inputs, not shipped colours.

| Input | Kotlin calculation | Swift test |
|---|---:|---:|
| Detective File label `#734476` on ground `#E2C68A` | 4.49999997884423, fails | 4.5, passes |
| Graphite on-surface text `#A08838` on calculated card `#222427` | 4.49999985923172, fails | 4.5, passes |

- **Kotlin** — `app/src/test/java/com/example/unifiedreader/ui/theme/ThemeCharacterTest.kt:58–90`
  converts each [Compose luminance](https://github.com/androidx/androidx/blob/androidx-main/compose/ui/ui-graphics/src/commonMain/kotlin/androidx/compose/ui/graphics/Color.kt#L600-L612)
  to `Double` before adding 0.05 and dividing. The reference calculation used the packed colour's
  `Float` channels and [sRGB transfer parameters](https://github.com/androidx/androidx/blob/androidx-main/compose/ui/ui-graphics/src/commonMain/kotlin/androidx/compose/ui/graphics/colorspace/ColorSpaces.kt#L28-L29).
- **Swift** — `YabaiKit/Tests/FeatureSettingsTests/ThemeCharacterTest.swift:49–69` calls
  `YabaiKit/Sources/YabaiUI/CardStepColor.swift:5–13`. That helper starts from `Double` channels
  and divides in `Float`. The card test also reuses the ratio that selected the step, losing
  Kotlin's independent check.

Keep the production helper and restore the test-local calculation. On the 28 current label, card
and text pairs, both calculations passed. For example, Detective File's actual label on the ground
gave 5.2980997654 in the reference calculation and 5.2981004715 in Swift.

## Test accounting

Of the five Kotlin `ThemeCharacterTest` cases, **2 faithful, 3 weakened, 0 missing**. Chroma and
distance matched, including the Float channel conversion, OKLab coefficients, 0.04 and 0.045
thresholds and all 14 directed comparisons. The findings cover membership, label contrast and
card contrast. The permitted filter leaves eight pickable palettes and two character themes.
The slice adds 11 tests. Seven Android splash tests are outside scope.

## Production checks

No additional production discrepancy found. The tracked diff was empty. I reviewed the six
untracked Swift files and `reviews/app-theme-swift.md`.

- **Resolver** — I extracted the 25 shared roles per scheme from `UnifiedReaderTheme.kt:25–479`,
  resolving named colours from `UnifiedReaderDesignTokens.kt:137–151`. All 200 unique base
  colours matched. The scratch check covered all 14 modes in both appearances against
  `UnifiedReaderTheme.kt:547–573` and `ThemeMode.kt`, including darkness, legacy aliases,
  System's Paper/Graphite decision and the three agreed Graphite fallbacks.
- **Semantics** — All eight reader roles matched `UnifiedReaderTheme.kt:618–637`. Translucent
  scratch inputs confirmed alpha replacement. Canvas uses the lowest container in dark and the
  original scrim in light. All seven surface roles followed the tokens. I reproduced the four
  reported card differences against the kit's step function and the three character alpha differences.
  Paper's token card measures 1.1981543 against its ground. The coder's design-system question remains open.
- **Root** — `YabaiKit/Sources/FeatureSettings/UnifiedReaderTheme.swift:38–54` reads the enclosing
  scheme outside the content override in `YabaiKit/Sources/YabaiUI/UnifiedReaderThemeTokens.swift:14–16`.
  System sends a nil presentation preference, so it leaves the phone free to change the scheme.
  Fixed modes request their own scheme independently of the enclosing value. Only the ground
  ignores safe areas. A Mac ImageRenderer probe matched ground, accent and content scheme in all
  28 combinations. Status-bar and safe-area behaviour were checked by reading SwiftUI.
- **Type and shape** — Scratch comparisons with `UnifiedReaderDesignTokens.kt:18–135` matched all
  15 Manrope styles and five radii. Seven styles use token metrics, including row-title and button,
  and eight use Kotlin's table. The radii use the generated cover, control and container values.

## Verification and limits

Only `reviews/app-theme.md` remains from this review. I deleted both scratch files before the
target runs. Final lines from `scripts/kit-test.sh --disable-automatic-resolution` with each filter follow.

```text
--filter 'review44|Review44'
✔ Test run with 2 tests in 1 suite passed after 0.001 seconds.
✔ Test run with 10 tests in 2 suites passed after 0.015 seconds.

--filter FeatureSettingsTests
✔ Test addedRootRendersWindowGroundAndOverridesOnlyTheContentAppearance() passed after 0.013 seconds.
✔ Suite UnifiedReaderThemeAddedTests passed after 0.016 seconds.
✔ Test run with 87 tests in 18 suites passed after 0.016 seconds.

--filter YabaiUITests
✔ Test nativeNavigationFrame() passed after 0.007 seconds.
✔ Suite ComponentRenderTest passed after 0.816 seconds.
━ Test run with 136 tests in 23 suites passed after 0.816 seconds with 7 known issues.
```

I did not run Android, the full kit suite, a simulator or a device. Kotlin results above come from
source comparison and a Swift reproduction of the contrast arithmetic. Live appearance transitions,
status-bar rendering, physical safe areas and launch handoff remain unverified. Android dynamic colour,
`AndroidThemeMode.kt`, `AppLaunchSplashTheme.kt` and the deferred sync/source families were excluded as agreed.

**Suggested plan update** — Mark line 44 implemented with two test findings open. Keep the existing
palette and role gaps, Paper card contrast question and line 46 root integration pending.
