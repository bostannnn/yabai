# Slice 75 — Reader sheets and library sort, fix round 1

## 1. Files changed

Filters is tappable in all 27 mounted library cases. The count moves below the title before Filters starts scrolling. The smallest measured viewport is 48 pt, up from 0 pt.

Paths are relative to `ios/YabaiKit/`.

- `Sources/YabaiUI/AppSectionHeading.swift` adds `countBelow`. The default stays inline. Both forms share the same single-line labels and combined accessibility header.
- `Sources/FeatureLibrary/LibraryFilterRow.swift` measures the ideal actions and offers the rest, less 12 pt, to `ViewThatFits`. One set of actions stays centered beside the heading. No geometry state or change to series alignment.
- Extended `Tests/FeatureLibraryTests/LibraryHeadingRenderAddedTests.swift` and removed the source check from `Tests/FeatureReaderCoreTests/ReaderPanelHeaderAddedTests.swift`.
- Added `Tests/YabaiUITests/AppSectionHeadingRenderTests.swift`, `Tests/FeatureReaderComicsTests/ComicSettingsHeaderTests.swift` and `Tests/FeatureReaderEPUBTests/EpubSettingsHeaderTests.swift`.
- Added this report at `ios/reviews/reader-sheets-and-sort-chip-swift-round-1.md`. No reader production code or excluded paths changed this round.

## 2. Kotlin coverage

Checked `AppSectionHeading.kt`, `LibraryFilterRow.kt`, `ComicsReaderPreferencesSheet.kt`, `EpubReaderPreferencesSheet.kt` and `EpubReaderPreferencesPane.kt`. No new module or omitted in-scope port.

## 3. Tests

All 10 related Kotlin tests were already ported. Five panel layout cases are faithful. Five selector cases exercise state with less UI coverage than Compose. No new Kotlin cases or skips.

Swift adds inline and stacked pixel comparisons, retains 18 mounted library cases, adds nine filtered cases and tests the exact Last read fit boundary and one point below it. The tests compare the count, chip faces and gaps with ideal controls, measure the native viewport and click Filters.

The production comic settings sheet in portrait and EPUB Layout tab in landscape scroll more than one header height. Both tests compare the title and Close with a reference before and after scrolling, then click Close. The five Close declarations are checked on constructed views in their owning test targets.

## 4. Differences and questions

The iPhone stacks the count under the title and pins comic settings. Android keeps the count inline and scrolls that header. The filtered case uses the review’s production label “Comics 1,234 of 2,190” with one tag. Count and sort stayed whole throughout.

| Heading and sort | 375 pt | 393 pt | 440 pt |
|---|---|---|---|
| All books 2,190 · Last read | Stacked, full | Stacked, full | Inline, full |
| All books 2,190 · Date added | Stacked, full | Stacked, full | Inline, full |
| All books 2,190 · Number of issues | Stacked, 74 | Stacked, 92 | Stacked, full |
| Comics · Last read | Stacked, 102 | Stacked, 120 | Stacked, full |
| Comics · Date added | Stacked, 87 | Stacked, 105 | Stacked, full |
| Comics · Number of issues | Stacked, 48 | Stacked, 66 | Stacked, 113 |

Numbers are the visible width in points when Filters scrolls. Its ideal width is 98 pt or 124 pt with the badge. No new iOS-only API. Simulator, phone and VoiceOver verification remain pending. The Mac host cannot verify accessibility lookup. No open design question.

## 5. Commands and final lines

Ran `scripts/kit-test.sh --disable-automatic-resolution --filter <target> --no-parallel` one target at a time. `git diff --check` passed silently. No full suite or package fetch.

```text
YabaiUITests
━ Test run with 145 tests in 27 suites passed after 7.437 seconds with 9 known issues.
FeatureLibraryTests
✔ Test run with 385 tests in 74 suites passed after 28.236 seconds.
FeatureReaderCoreTests
✔ Test run with 124 tests in 24 suites passed after 2.024 seconds.
FeatureReaderComicsTests
✔ Test run with 298 tests in 44 suites passed after 6.490 seconds.
FeatureReaderEPUBTests
✔ Test run with 162 tests in 29 suites passed after 0.789 seconds.
```

No warnings in changed targets. ZIPFoundation warned about watchOS 4. The nine known issues are existing theme comparisons. The first EPUB comparison included rounded panel corners. I restricted it to the title and Close and reran the target successfully.

## 6. Suggested IOS_PORT_PLAN.md update

Record lane C slice 75’s narrow-row fallback and pinned Reading settings checks as verified on Mac. Keep phone parity unchecked until device verification.
