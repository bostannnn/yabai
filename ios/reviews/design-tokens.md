# Slice 9 — independent review of generated Swift design tokens

## Findings

**No actionable findings.** The current generated values match `docs/design/system/project/tokens.json`.
The requested failure cases, no-write checks and wrong-alias mutation probe behaved as required.
This is approval of the token-generation slice, not of rendered iPhone UI or whole-kit Kotlin parity.

Reviewed the uncommitted root `git status` / `git diff HEAD`, all new generator, YabaiUI and YabaiUITests
files, and `reviews/design-tokens-swift.md`. The specification for this slice is JSON, not Kotlin.

## Checked and found correct

### Complete value comparison — ran

A temporary independent Python test in `YabaiKit/Tests/YabaiUITests/review9_probe.py` read JSON directly,
recursively resolved aliases from **JSON values**, parsed the emitted Swift constants, and compared:

- **264/264 colours:** all 33 colour tokens in each of Graphite, Paper, High Contrast, OLED Reader,
  Sepia Reading, Blueprint, Panel Pop and Detective File.
- **20/20 spacing values, 6/6 radii and 16/16 text styles.** Typography comparisons included size,
  line height, weight, optional tracking, family and group.

It did not import the generator or call its parsing/resolution functions. The existing five Swift tests
also ran against the compiled constants and the actual JSON, checking theme metadata, ordered names,
typed colour lookup, all eight ground patterns, both font families and the font face. No mismatch was found.
The temporary test was deleted.

Representative forms, with RGB shown as bytes and alpha separately (the Swift RGB components are bytes / 255):

| Form | Theme / token | JSON input / expected | Generated actual |
|---|---|---|---|
| Plain hex | Graphite / background | `#101214`, alpha 1 | `(16,18,20)`, alpha 1 |
| Global alias | Paper / app-background | `{background}` → `#fff8f0`, alpha 1 | `(255,248,240)`, alpha 1 |
| Per-theme alias | Graphite / label-accent | `{on-surface}` → `#e7eaee`, alpha 1 | `(231,234,238)`, alpha 1 |
| `at N%` | Paper / bar-edge | `{outline-variant} at 28%` → `#d2c8bc`, alpha 0.28 | `(210,200,188)`, alpha 0.28 |
| `rgba(...)` | Blueprint / bar-edge | `rgba(155,231,255,0.35)` | `(155,231,255)`, alpha 0.35 |
| No pattern | Six quiet themes / ground-pattern | `none` | `.none` |
| Grid | Blueprint / ground-pattern | spacing 24, line width 1, `#9be7ff`, alpha 0.08 | Same geometry and colour, alpha 0.08 |
| Grain | Detective / ground-pattern | specks 0.5–0.8, tile 20, `#5c3e14`, alpha 0.13 | Same geometry and colour, alpha 0.13 |

The actual JSON has no multi-hop alias. On an isolated scratch copy, changed Graphite `background` to
`#10203080`, global `app-background` to `{background} at 50%`, and global `surface-raised` to
`{app-background} at 25%`. The CLI emitted `surfaceRaised` =
`(16/255, 32/255, 48/255, (128/255) × 0.5 × 0.25)` exactly; alpha was
`0.06274509803921569`. This verifies chained aliases and multiplicative opacity, including 8-digit hex.

Every spacing value below matched both the independent comparison and the compiled Swift test:

| Token | JSON and Swift value |
|---|---:|
| gutter | 24 |
| gutter-compact | 16 |
| bar-top | 12 |
| bar-height | 56 |
| bar-bottom | 8 |
| content-top | 8 |
| content-bottom | 24 |
| section-gap | 24 |
| heading-gap | 8 |
| grid-gap | 16 |
| inset | 20 |
| inset-dialog | 24 |
| inset-menu | 16 |
| row-height | 64 |
| icon | 24 |
| icon-gap | 16 |
| sheet-width | 400 |
| sheet-margin | 12 |
| list-pane-width | 320 |
| dialog-width | 380 |

Radii: `radius-cover=6`, `radius-control=12`, `radius-inner=8`, `radius-container=20`,
`radius-sheet=28`, `radius-pill=999`; all match.

| Text style | JSON and Swift size / line height / weight | Tracking |
|---|---|---|
| display-title | 40 / 44 / 600 | -0.02em |
| period-title | 30 / 36 / 600 | absent / nil |
| section-heading | 20 / 26 / 600 | absent / nil |
| panel-title | 20 / 26 / 600 | absent / nil |
| group-label | 15 / 20 / 600 | absent / nil |
| sheet-label | 13 / 18 / 600 | absent / nil |
| menu-heading | 12 / 16 / 600 | absent / nil |
| overline | 12 / 16 / 600 | absent / nil |
| row-title | 16 / 24 / 600 | absent / nil |
| body-large | 16 / 24 / 400 | absent / nil |
| body-medium | 14 / 20 / 400 | absent / nil |
| body-small | 12 / 16 / 400 | absent / nil |
| button | 14 / 20 / 500 | absent / nil |
| count | 12 / 16 / 400 | absent / nil |
| label-medium | 12 / 16 / 500 | absent / nil |
| label-small | 11 / 16 / 500 | absent / nil |

All styles use `sans`; the first eight retain group `Titles`, the last eight `Text`.
Both CSS family strings match exactly, including the quotes around `Noto Serif`.
The face retains `Manrope`, `fonts/manrope.ttf`, weights `200...800` and style `normal`.

### Generator behaviour — ran

Copied the unmodified generator into a temporary repository-shaped directory under `YabaiKit/.build/`,
with a scratch `docs/design/system/project/tokens.json`. Invoked its real CLI in separate processes.
The original repository's JSON was never edited.

- Two normal invocations from different working directories produced identical bytes, also identical to
  the submitted Swift file: SHA-256 `8194e1b8efbe11b3b0639945eedb2ad04218251b932edf0f73034d1142771f2d`.
- `--check` returned 0 for current output, 1 for stale output and 1 for absent output. A snapshot of
  **every scratch file's bytes and modification time** stayed unchanged for each invocation;
  absent output stayed absent. The branch at `scripts/gen-tokens.py:360` only reads/compares output.
- Each malformed input below returned **1**, named the error, and preserved the sentinel output
  and all other scratch file bytes/mtimes. These exercised normal generation, not only `--check`.

| Malformed input | Observed diagnostic |
|---|---|
| Paper background = `hsl(0,0%,0%)` | `paper/background: Unknown colour value: 'hsl(0,0%,0%)'` |
| Paper background = `{missing-color}` | `paper/background: Unknown colour alias: missing-color` |
| Delete Paper entry from background map | `background: themes missing ['paper']; unknown []` |
| Paper background = `{app-background}` | `paper/background: Alias cycle: background -> app-background -> background` |
| Blueprint ground-pattern = `dots 24` | `Unknown ground pattern: 'dots 24'` |

All scratch copies were deleted. The existing **15 Python regression tests** also passed.

### Independence of the Swift test — ran a deliberate wrong-alias mutation

`YabaiKit/Tests/YabaiUITests/DesignTokensTests.swift:108` resolves source aliases by looking up the named
generated referent. This is a relational check, not a fully separate recursive resolver. It still anchors
every referent to JSON through the same all-token loop; the independent Python comparison above separately
avoids generated referents entirely.

To demonstrate that the Swift checks catch the requested failure class, temporarily changed only Paper's
generated `surfaceRaised` at `YabaiKit/Sources/YabaiUI/Generated/DesignTokens.swift:641` to the value of
`surface-container-low` (`#fff3e7`), instead of the JSON alias's correct `surface-container` (`#f7ebde`).
Recomputed and assigned `sourceSHA256` from the unchanged, authoritative JSON. Then ran
`scripts/kit-test.sh --filter YabaiUITests`:

```text
✔ Test sourceProvenanceMatchesIncludingUsageAndSchema() passed after 0.001 seconds.
↳ paper/surface-raised: Token source differs: run python3 -I ios/scripts/gen-tokens.py
✘ Test themesAndEveryColorMatchSourceInOrder() failed after 0.008 seconds with 3 issues.
✘ Test run with 5 tests in 1 suite failed after 0.008 seconds with 3 issues.
```

Exit was **1**; failures were the red, green and blue comparisons at test lines 100–102, not provenance.
Restored the original generated bytes and modification time in `finally`. The final suite below passed.

### AGENTS.md rules — read and built

- `YabaiKit/Package.swift` explicitly sets `swiftLanguageModes: [.v6]`; the macOS package build succeeds.
- All token value structs/enums carry `Sendable`; generic named-token values require `Sendable`.
  Namespace enums contain static constants. No detached work or dependency-wiring side effects were added.
- No force unwrap, `try!`, `fatalError`, precondition/assertion trap, unchecked array indexing, or
  `@unchecked Sendable` in the four production Swift files. Colour lookup is an exhaustive enum switch.
  Generated closed ranges have valid ordered endpoints, and the generator validates those endpoints.
- The generated file imports Foundation, not SwiftUI. The handwritten `AppRGBA+SwiftUI.swift` owns the
  explicit sRGB conversion.
- No added dependencies, signing changes, branches or commits. The initial root diff/status contained
  only the stated iOS changes. Review work stayed inside `ios/`; all ten pre-existing changed/untracked
  files were hashed to verify restoration. Only this review is retained as a new source-tree file.

### Two coder parity claims — source comparison ran; Kotlin runtime not run

**Exact differences row confirmed:** Paper-like composition-local fallback `surfaceRaised` is
`Color(0xFFFFF3E7)` in
`../core/ui-theme/src/main/java/com/example/unifiedreader/ui/theme/UnifiedReaderThemeTokens.kt:79`.
JSON `surface-raised = {surface-container}` resolves to `#f7ebde`, and generated Swift line 641 has that
value. The active conversion at
`../app/src/main/java/com/example/unifiedreader/ui/theme/UnifiedReaderTheme.kt:624` uses
`surfaceRaised = surfaceContainer`. Thus the reported difference is accurately limited to the fallback;
it is not a slice-9 defect or a mismatch in the active Paper palette.

**200 base palette colours confirmed:** the independent scratch test compared all 25 base roles in all
eight themes, not just the requested sample. It parsed the matching `*UnifiedReaderColorScheme` bodies
in `UnifiedReaderTheme.kt`, resolving Paper's `UnifiedReaderPalette` references from
`../app/src/main/java/com/example/unifiedreader/ui/theme/UnifiedReaderDesignTokens.kt:137`.
All **200/200** matched JSON exactly. Twelve explicit samples:

| Theme | Token | JSON = Kotlin RGB | UnifiedReaderTheme.kt line |
|---|---|---|---:|
| Graphite | primary | `#b7c7d9` | 102 |
| Graphite | background | `#101214` | 118 |
| Graphite | surface | `#171a1d` | 120 |
| Paper | primary | `#405f6b` | 26 |
| Paper | background | `#fff8f0` | 42 |
| Paper | surface | `#fffbf7` | 44 |
| Blueprint | primary | `#9be7ff` | 368 |
| Blueprint | background | `#0b2a4d` | 384 |
| Blueprint | surface | `#0f3159` | 386 |
| Detective | primary | `#233d5a` | 444 |
| Detective | background | `#e2c68a` | 460 |
| Detective | surface | `#f3e2bc` | 462 |

## Test accounting and final commands

Read both `core:ui-theme` Kotlin test files: **9 test methods** (7 `AppCoverColorsTest`,
2 `CardStepColorTest`). **Faithfully ported: 0; weakened: 0; missing in this slice's scope: 0.**
All 9 cover/card algorithm tests are deferred outside this JSON-generation slice, not silently dropped.
The submission adds **5 Swift tests and 15 Python tests**. The reviewer added no permanent tests.

Commands run from `ios/`:

```text
python3 -I scripts/test-gen-tokens.py
Ran 15 tests in 0.049s
OK

python3 -I YabaiKit/Tests/YabaiUITests/review9_probe.py
Independent recursive JSON-to-Swift comparison: 264/264 colors match
Typography: all 16 styles match size/line height/weight/tracking/family/group
Mutation proved: Paper surface-raised #fff3e7 instead of #f7ebde rejected; recomputed correct source digest passed
Generated file restored byte-for-byte; scratch test driver deleted

scripts/kit-test.sh
✔ Test run with 5 tests in 1 suite passed after 0.007 seconds.
✔ Test run with 41 tests in 8 suites passed after 0.027 seconds.
✔ Test run with 149 tests in 48 suites passed after 3.016 seconds.

python3 -I scripts/gen-tokens.py --check
DesignTokens.swift is up to date.

git diff --check
(no output; exit 0)
```

Final full suite exited **0**: 195 tests reported, 192 executed, 3 existing skips (the opt-in
CoreNetwork 256 MiB benchmark and the two CoreModel Kotlin scanner tests). The full suite's last lines:

```text
✔ Test kotlinFixtures() passed after 1.231 seconds.
✔ Suite ListRulesFixtureTest passed after 1.232 seconds.
✔ Test kotlinFixtures() passed after 2.165 seconds.
✔ Suite LibraryFiltersFixtureTest passed after 2.464 seconds.
✔ Test kotlinFixtures() passed after 3.014 seconds.
✔ Suite JournalModelsFixtureTest passed after 3.016 seconds.
✔ Test run with 149 tests in 48 suites passed after 3.016 seconds.
```

## Not checked

- No Kotlin/Android runtime or Gradle tests were executed. The 200-colour and fallback comparisons are
  executable source comparisons; they do not prove Compose rendering or runtime computed-card parity.
- Did not audit every additional parity row in the coder report, shelf consumers, cover-colour algorithms,
  reader-only tokens, other Kotlin modules, or the seven Material text-role comparisons. They are outside
  the two requested claim checks and this token-only implementation.
- No iOS/simulator build, rendered screen inspection, font loading, typography rendering, colour-space
  rendering or pattern drawing was tested. Font resources and Compact overrides mentioned only in usage
  prose remain for the kit slice. This slice correctly retains the declared numeric JSON values.
- Malformed-input probes cover the named forms and existing regression tests, not exhaustive fuzzing of
  every possible future schema or identifier. No claim is made about prior writes outside the current
  worktree; the visible diff and this review's own writes stayed within `ios/`.

## Handoff

Created only `ios/reviews/design-tokens.md`; no implementation or specification change is requested.
No demonstrated deviation from JSON and no new blocking question. The sampled Kotlin fallback difference
is already accurately documented by the coder and does not change the specification for this slice.

Suggested `../IOS_PORT_PLAN.md` update (not applied): mark slice 9 independently reviewed with no findings;
record 264 JSON colour matches, 200 Kotlin base palette matches, the successful wrong-alias rejection,
15 Python tests and the passing full package suite / `--check`. Keep rendered UI, Compact typography and
runtime computed-card parity explicitly unverified; the generated token foundation is ready for its
dependent kit work.
