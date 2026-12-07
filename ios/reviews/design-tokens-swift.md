# Slice 9 — generated design tokens (coder report)

Implemented the token foundation in `YabaiUI`. The source is the complete
`docs/design/system/project/tokens.json`, synced there on 2026-11-04. The iPhone
remains Compact; no screen or kit component is implemented in this slice.

## 1. Files created or changed

- Changed `YabaiKit/Package.swift`: the `YabaiUI` library and target, and `YabaiUITests`.
- Added `scripts/gen-tokens.py`: Python 3 standard library generator, script-relative paths,
  deterministic UTF-8 output, read-only `--check`, strict format/schema/alias/theme validation.
- Added `scripts/test-gen-tokens.py`: 15 generator regression tests.
- Added `YabaiKit/Sources/YabaiUI/Generated/DesignTokens.swift`: generated constants, IDs,
  colour accessors and ordered lists. This file must only be regenerated.
- Added `YabaiKit/Sources/YabaiUI/AppRGBA.swift`: immutable sRGB data.
- Added `YabaiKit/Sources/YabaiUI/AppRGBA+SwiftUI.swift`: explicit sRGB `Color` conversion.
- Added `YabaiKit/Sources/YabaiUI/TokenValues.swift`: small plain-data types.
- Added `YabaiKit/Tests/YabaiUITests/TokenSource.swift`: independent JSONDecoder model and
  source path, four parents above the test directory to the repository root.
- Added `YabaiKit/Tests/YabaiUITests/DesignTokensTests.swift`: independent value/order checks,
  source provenance check and spot values.
- Added this report, `reviews/design-tokens-swift.md`.

The JSON has **34 colour-section entries: 33 colours and one ground pattern**.
Each of the eight themes has all 33 resolved colours and its separately typed pattern.
`DesignTokens.colorTokenNames` retains all 34 source names in order;
`AppColors.all` and `AppColorToken.allCases` contain only colours. Also generated:
20 spacing constants, 6 radii, 16 text styles in the two groups, both CSS font families,
and the one Manrope face with its file, style and 200...800 weight range.
The internal source digest is provenance, not an additional design token; it catches
prose, metadata and schema changes as well as value changes.

## 2. Kotlin coverage and exclusions

Read the three requested files in full:

- `core/ui-theme/src/main/java/com/example/unifiedreader/ui/theme/UnifiedReaderThemeTokens.kt`.
- `app/src/main/java/com/example/unifiedreader/ui/theme/UnifiedReaderDesignTokens.kt`.
- `app/src/main/java/com/example/unifiedreader/ui/theme/UnifiedReaderTheme.kt`.

Read `AppCoverColorsTest.kt` and `CardStepColorTest.kt` to count the deferred tests.
For the parity note, additionally read `CardStepColor.kt`, `UnifiedReaderThemeCharacter.kt`,
`ThemeCharacterTest.kt`, `AppLayout.kt`, `AppScreenTitle.kt`, `AppSectionHeading.kt`, and
traced the relevant badge and shelf call sites. None was ported or changed.

`AppCoverColors`, `CardStepColor`, `ReaderPageColors`, `AppMotion`,
`UnifiedReaderThemeCharacter` logic, kit components, screens and font resources remain
out of scope. No Android, Gradle, design-system, signing or external Markdown file was changed.
No dependencies were added; no commit, branch or push was made.

## 3. Tests

`core:ui-theme` has **2 Kotlin test classes, containing 9 test methods**:
7 in `AppCoverColorsTest`, 2 in `CardStepColorTest`. **0 ported, all 9 deferred**
as explicitly requested: they exercise cover/card kit logic, not token generation.
No in-scope Kotlin test was dropped or weakened.

Added **5 Swift Testing tests**:

1. Source SHA-256 matches, including usage prose and schema changes.
2. All themes, colour names, values, aliases, alpha multipliers and pattern fields match
   the independently decoded JSON, in order; checks typed colour lookup too.
3. All 20 spacing and 6 radius names and values match, in order.
4. Both families, the font face and every text style/group/weight/tracking value match.
5. Spot values: Graphite background, Paper selection alias, Blueprint bar alpha and grid,
   Detective grain, pill radius, display tracking, absent body tracking and Compact gutter.

Added **15 Python regression tests** covering deterministic output, RGBA and 8-digit hex,
chained global aliases with multiplicative alpha, missing/extra themes, unknown/cyclic aliases,
pattern-as-colour rejection, unknown/out-of-range colours and patterns, unknown units/kinds/families/
font weights/fields, duplicate names/JSON keys, and current/stale/missing `--check` without writes.

Deliberately changed the generated `gutter` from 24 to 25 while leaving its source digest intact:
the independent value test failed with the regeneration instruction. Restored the exact original
bytes in `finally`, checked regeneration and ran the full suite again. No mutation remains.

Final suite: **195 tests reported across the three targets; 192 executed and 3 existing skips**.
The skips are the CoreNetwork opt-in 256 MiB benchmark and the two CoreModel Kotlin scanner tests.
All five new Swift tests execute. These were macOS package tests, not an iPhone/simulator run.

## 4. Parity note and questions

The generated values follow JSON exactly. Comparisons below are by source inspection and
arithmetic, not a Kotlin/Android runtime run. The script-assisted comparison of all **200
base palette colours (25 × 8 themes)** found no differences. The active semantic aliases in
`UnifiedReaderTheme.kt:622–628` match the JSON aliases. The seven Material text roles explicitly
identified in JSON usage (`row-title`, body large/medium/small, button, label medium/small —
seven roles in total) have matching sizes, line heights and weights in
`UnifiedReaderDesignTokens.kt:86–134`.

For concise source references below:

- **Core** = `core/ui-theme/src/main/java/com/example/unifiedreader/ui/theme/UnifiedReaderThemeTokens.kt`.
- **Theme** = `app/src/main/java/com/example/unifiedreader/ui/theme/UnifiedReaderTheme.kt`.

### Exact differences in represented values

| JSON token / role | Theme/context | JSON value | Kotlin value | Kotlin file:line |
|---|---|---|---|---|
| `surface-raised` | Paper-like composition-local fallback only | `{surface-container}` = `#f7ebde` | `surfaceRaised = #fff3e7` | Core:79 |
| `on-surface-selected` | Paper-like composition-local fallback only | `{on-primary-container}` = `#09232d` | `onSurfaceSelected = #0d3642` | Core:83 |
| `ground-pattern` colour alpha | Blueprint | `#9be7ff` at **0.08** | ARGB `0x149BE7FF`: **20/255 ≈ 0.078431372549** | Theme:603 |
| `bar-edge` alpha | Blueprint | `rgba(155,231,255,0.35)` = **0.35** | ARGB `0x599BE7FF`: **89/255 ≈ 0.349019607843** | Theme:605 |
| `ground-pattern` colour alpha | Detective File | `#5c3e14` at **0.13** | ARGB `0x215C3E14`: **33/255 ≈ 0.129411764706** | Theme:610 |
| `inset` (horizontal padding inside a shelf book row) | All themes | **20** | `shelfCardHorizontalPadding = 14.dp` | Core:67 |
| `inset` (vertical padding inside a shelf book row) | All themes | **20** | `shelfCardVerticalPadding = 12.dp` | Core:68 |
| `grid-gap` (between shelf placeholder cover tiles) | All themes | **16** | `shelfItemSpacing = 12.dp` | Core:69 |

The last three compare the JSON's documented roles with actual consumers, not similar names:
`feature/library-shelves/.../LibraryShelvesCards.kt:126–137` applies the 14/12 padding to
`ShelfBookRow`; its compact branch further reduces vertical padding to **10**, versus JSON's
unqualified `inset` **20**. `feature/library-shelves/.../LibraryShelvesPlaceholders.kt:46`
applies the 12 gap between bare cover tiles. The full paths are
`feature/library-shelves/src/main/java/com/example/unifiedreader/feature/library/shelves/LibraryShelvesCards.kt`
and `LibraryShelvesPlaceholders.kt` in the same directory.

### Additional fallback roles mapped by the active semantic conversion

These are not extra JSON tokens and were not generated. They are additional stale fallback
values when comparing the roles that `Theme:633–642` maps to existing JSON tokens.

| JSON token / semantic consumer | Theme/context | JSON role value | Kotlin fallback value | Kotlin file:line |
|---|---|---|---|---|
| `scrim` / light `readerCanvas` | Paper-like fallback | `#1b1c1f` | `#0a0d11` | Core:87; mapping Theme:633 |
| `primary` / `readerAccent` | Paper-like fallback | `#405f6b` | `#9dbbff` | Core:88; mapping Theme:634 |
| `on-primary` / `onReaderAccent` | Paper-like fallback | `#ffffff` | `#092052` | Core:89; mapping Theme:635 |
| `tertiary` / `sourceAccent` | Paper-like fallback | `#86504e` | `#405f6b` | Core:96; mapping Theme:642 |

Questions for the reviewer/user: retain exact design-system alphas (implemented), and reconcile
these stale fallback and shelf dimensions in a future Android/design-system task if desired.
Nothing on either source side was corrected here. The normal theme provider supplies the active
semantic values, so fallback discrepancies do not imply that the active Paper scheme is wrong.

### Comparisons that are not mismatches, and limits

- `chipCornerRadius = 12` (Core:66) is consumed by the **status badge** at
  `core/ui-components/src/main/java/com/example/unifiedreader/ui/components/AppPanel.kt:141`.
  JSON explicitly excludes status from `radius-pill`; comparing 12 to 999 would be misleading.
- `displaySmall` / `titleLarge` in the Material base typography are not `display-title` /
  `section-heading`. The actual components override size/weight/tracking and match JSON's wide
  values and phone prose (`AppScreenTitle.kt:28–31`, `AppSectionHeading.kt:36–38`).
- `surface-card` is a runtime `cardStepColor(...)` expression at Theme:625, not a literal scheme
  entry. JSON's eight supplied card colours are emitted and independently checked against JSON.
  The Compose interpolation/contrast algorithm was read but **not executed or ported**; exact
  numeric parity of those computed Android results is not established by this slice.
- Legacy `DarkUnifiedReaderColorScheme` is the pre-Android-12 System Dynamic fallback
  (Theme:560), not Graphite (Theme:563). Its older dark palette is not falsely compared to
  Graphite. Terminal 95, Crimson Court and VHS Night have no theme entries in this JSON;
  values mentioned only in usage prose do not create themes or tokens.
- Material-only roles, reader-only semantics, presentation sizes with no JSON counterpart and
  component typography without a declaration in the three requested files are not invented as
  extra JSON tokens. No whole-kit or whole-screen parity is claimed.

## 5. Commands and final output

From `ios/`:

```text
python3 -I scripts/gen-tokens.py
Generated YabaiKit/Sources/YabaiUI/Generated/DesignTokens.swift

python3 -I scripts/test-gen-tokens.py
...............
----------------------------------------------------------------------
Ran 15 tests in 0.051s

OK
```

A second generator invocation used its absolute script path with `cwd=YabaiKit`.
The generated bytes matched exactly:

```text
Second generation: byte-identical; SHA-256 8194e1b8efbe11b3b0639945eedb2ad04218251b932edf0f73034d1142771f2d

python3 -I scripts/gen-tokens.py --check
DesignTokens.swift is up to date.
```

Mutation probe, then restored:

```text
Mutation probe: gutter 24 -> 25 rejected by independent JSON value check (exit 1).
↳ Token source differs: run python3 -I ios/scripts/gen-tokens.py
✘ Test spacingAndRadiusMatchSourceInOrder() failed after 0.003 seconds with 1 issue.
Restored the original generated bytes.
DesignTokens.swift is up to date.
```

Final `scripts/kit-test.sh` exited **0**. Its per-target summaries:

```text
✔ Test run with 5 tests in 1 suite passed after 0.017 seconds.
✔ Test run with 41 tests in 8 suites passed after 0.059 seconds.
✔ Test run with 149 tests in 48 suites passed after 6.556 seconds.
```

Its last lines:

```text
✔ Test kotlinFixtures() passed after 3.475 seconds.
✔ Suite ListRulesFixtureTest passed after 3.477 seconds.
✔ Test kotlinFixtures() passed after 5.526 seconds.
✔ Suite LibraryFiltersFixtureTest passed after 5.527 seconds.
✔ Test kotlinFixtures() passed after 6.555 seconds.
✔ Suite JournalModelsFixtureTest passed after 6.556 seconds.
✔ Test run with 149 tests in 48 suites passed after 6.556 seconds.
```

`git diff --check` exited 0 with no output. Validation logs are local build artifacts in
`YabaiKit/.build/slice9-final-tests.log` and `slice9-mutation.log`.

## 6. Suggested IOS_PORT_PLAN.md update (not applied)

Mark queue slice 9 implemented, pending the independent review: `YabaiUI` now exposes generated
plain design-token values; deterministic regeneration, `--check`, five JSON-based Swift tests,
15 Python generator tests and the whole package suite pass. Link this report. Carry forward
the parity questions above and the unexecuted computed-card comparison; do not mark UI parity
as phone-verified. Slice 10 can build on these values and must implement the Compact typography
choices below. Lane B's next queued implementation is slice 4, subject to its own GRDB decision.

## 7. Phone-only sizes for the kit slice

These are prose in `usage`, not numeric JSON token fields, so **no extra constants were generated**:

| Style | Generated JSON size / line height | Phone prose for the kit |
|---|---|---|
| `display-title` | 40 / 44 | **32 / 36** |
| `period-title` | 30 / 36 | **26** size; prose does not specify another line height |
| `section-heading` | 20 / 26 | **18 / 24** |

Other usage-only contextual adjustments also remain prose: a book-row title at 15; counts beside
section headings at 14–15 (the inspected component uses 14 Compact / 15 wide); a value row in a
sheet at 52. They are not additional generated tokens. All 20 spacing values, including the
wide gutter, are retained as requested; the iPhone kit chooses `gutterCompact = 16`.
