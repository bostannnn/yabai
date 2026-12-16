# Appearance in Loop

[Try the palettes](../index.html#themes) · [Tokens](tokens.json) · [Measured pairs](../checks/contrast.csv)

## Recommended contract

Keep the existing 11 fixed app themes, System and five EPUB papers. Start the visual review in Graphite. Preserve the native start preference and any saved choice when the redesign lands. Keep appearance independent of book progress, library source and reading preferences.

A theme decides canvas, ink, muted text, surfaces, primary pairs, selection, status, focus and separators. Spacing, typography scale, touch targets, navigation and reading order stay stable across themes. The distinctive palettes in the apps can retain their existing theme character where it does not compromise legibility. Implement only documented differences, such as a stronger selected outline in High Contrast.

## Preference mapping

| Stored value | Android ThemeMode | Swift design ID | Preview |
| --- | --- | --- | --- |
| system | SystemDynamic | graphite or paper | [Follow device](../screens/Yabai.html?view=themes&mode=system) |
| graphite | Graphite | graphite | [Graphite](../screens/Yabai.html?view=book&mode=graphite) |
| oled_reader | OledReader | oled | [OLED Reader](../screens/Yabai.html?view=book&mode=oled_reader) |
| high_contrast | HighContrast | high-contrast | [High Contrast](../screens/Yabai.html?view=book&mode=high_contrast) |
| crimson_court | CrimsonCourt | crimson-court | [Crimson Court](../screens/Yabai.html?view=book&mode=crimson_court) |
| terminal_95 | Terminal95 | terminal-95 | [Terminal 95](../screens/Yabai.html?view=book&mode=terminal_95) |
| vhs_night | VhsNight | vhs-night | [VHS Night](../screens/Yabai.html?view=book&mode=vhs_night) |
| blueprint | Blueprint | blueprint | [Blueprint](../screens/Yabai.html?view=book&mode=blueprint) |
| paper | Paper | paper | [Paper](../screens/Yabai.html?view=book&mode=paper) |
| sepia_reading | SepiaReading | sepia | [Sepia Reading](../screens/Yabai.html?view=book&mode=sepia_reading) |
| panel_pop | PanelPop | panel-pop | [Panel Pop](../screens/Yabai.html?view=book&mode=panel_pop) |
| detective_file | DetectiveFile | detective | [Detective File](../screens/Yabai.html?view=book&mode=detective_file) |
| light, dark | Light, Dark | paper, graphite | Accept on read. Offer Paper and Graphite on selection. |

Use the storage key for new links and app preferences. The numeric order supports older prototype URLs only. The internal Paper palette still carries the historic study identifier Light. The explicit key and iosID fields are authoritative. Unknown persisted values should fall back to System, and invalid preview URLs open Graphite.

## Resolve once at the app boundary

1. Read the stored key before the first frame and normalize legacy aliases in memory. Keep the System preference itself when appearance changes. Decode a fixed selection independently of system brightness.
2. On Android retain System Dynamic on supported devices, using the existing dynamic light or dark ColorScheme and corresponding on-colours. Derive Loop roles from those pairs. The current non-dynamic System fallback uses LightUnifiedReaderColorScheme or DarkUnifiedReaderColorScheme. Preserve it for initial migration. On iOS keep the existing System resolution to Paper or Graphite from the enclosing appearance. The browser approximates System with this iOS pair.
3. For fixed selections map the key to one palette, then resolve named roles. Supply immutable roles from the shared kit. A screen reads roles from its environment. A view never chooses a colour by checking theme names. Run role changes through the existing scene, sheet, status bar and splash boundaries. Avoid a one-frame flash. Preserve focus, sheet position, navigation and reading locator.
4. Save only an explicit selection. Turning System off fixes its current light or dark fallback in the prototype. For Android dynamic colour, recommend Paper or Graphite according to current brightness when turning System off. Validate that interaction in the native selector.
5. The app preview supports [Graphite over Sepia](../screens/Yabai.html?view=text&mode=graphite&paper=Sepia) and [Paper over Black](../screens/Yabai.html?view=text&mode=paper&paper=Black). A page choice belongs to the reader. Both native ReaderPageColors definitions agree on all five page and ink pairs. The migrated samples adopt those values, including pure black. Preserve native number and raised-note colours. Keep chapter labels and notes legible against page ink. Never recolour PDF artwork, comic panels or actual jackets.

## Roles and deliberate exceptions

| Role | Used for | Resolution |
| --- | --- | --- |
| background, onBackground | App canvas and content | Fixed pair or OS pair |
| raised, muted | Sheet elevation and supporting text | 6% and 64% foreground mixes on canvas, then explicit overrides |
| primary, onPrimary | Existing library accent and its foreground | Preserve the palette’s pair |
| action, onAction | Primary buttons, choices and active source | Default to primary pair. Graphite uses lilac #C9B6FF and #211636 alongside its steel blue #B7C7D9 primary |
| positive, highlight, alert, danger | Offline readiness, peak, intervention and destructive intent | Dark or light roles with palette corrections. Always combine colour with labels or symbols |
| hair, wash, edgeY | Dividers, selection tint and border | 11% foreground, 13% action and 34% action over the current surface. Stronger outlines in High Contrast |

[resolve.cjs](resolve.cjs) computes these shared colours. [components/controls.css](../components/controls.css) applies transparent layers. Graphite has bespoke raised and muted colours. Paper and Sepia use deeper supporting text. Detective File has a separate dark status set on manila. These are proposed contrast corrections to the prior study. High Contrast uses text ink for statuses with explicit state indicators.

Keep the cover-derived field local to Continue reading. Fall back to the palette when art is absent. Never sample controls or warnings from jackets. Aurora’s charts keep the accepted period colours and numeric labels. Static contrast checks do not certify overlaid text, images or gradients. In native High Contrast, prefer opaque label backgrounds, a clear focus boundary and direct values on charts. Test colour filters and transparency reduction separately.

## Native integration points

- Android starts at [ThemeMode](../../../../feature/settings/src/main/java/com/example/unifiedreader/feature/settings/ThemeMode.kt), [UnifiedReaderTheme](../../../../app/src/main/java/com/example/unifiedreader/ui/theme/UnifiedReaderTheme.kt) and [core/ui-theme](../../../../core/ui-theme/). Resolve at the existing theme provider and expose Loop roles through a typed CompositionLocal. Keep Material mapping inside the kit. Use AppCompat night mode and the splash resolver consistently.
- In the [iOS app](../../../../ios/) inspect FeatureSettings/UnifiedReaderTheme.swift, FeatureSettings/ThemeMode.swift and YabaiUI. Existing scripts/gen-tokens.py reads the older system schema. Keep that generator and its output intact while adding an additive, locally testable Loop role adapter. Expose it through SwiftUI environment values alongside AppTheme. Avoid hand edits to Generated/DesignTokens.swift or any runtime dependency on this folder.
- For both, produce a small fixture of fully resolved values with `node -e "console.log(JSON.stringify(require('./foundations/resolve.cjs').resolve(require('./foundations/tokens.json')).palettes))"` from the system root. Use it for parity tests and build-time generation. Review the diff before adopting a replacement generator. Do not fetch design assets or parse the website at app launch.

## Acceptance

Test a clean install, upgrade from light and dark, a stored custom theme, System day/night change with a modal open, rotation and relaunch. Check that a fixed mode ignores OS changes. Verify the app selector and theme previews reflect the same choice. Exercise all fixed palettes on the reference book, a coverless book, an active filter and a failed download. Inspect light paper under dark chrome and the converse. Confirm Dynamic Type or font scaling, screen readers, focus, reduced motion and system bars on hardware. Browser measurements cover solid reference colours only.
