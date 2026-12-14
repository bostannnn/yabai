# Slice 75 — Reader sheets and library sort

## 1. Files changed

Implemented walkthrough 2 findings 3 and 4. All six offline test runs passed. Simulator and phone verification remain pending. Saved this report in `ios/reviews/reader-sheets-and-sort-chip-swift.md`. Code paths are relative to `ios/YabaiKit/`.

- `Sources/YabaiUI/AppFloatingPanel.swift` now builds the kit header and its `ViewThatFits` scrolling fallback only for a supplied title. Untitled panels put the content directly under the portrait handle or at the landscape panel top. This keeps the reader's header outside any outer scroll view, even for tall content. The Contents resize gesture and expansion modifier are unchanged.
- `Sources/FeatureLibrary/LibraryScreen.swift` changes only the heading `HStack` children. `Sources/FeatureLibrary/LibraryFilterRow.swift` now composes the intrinsic-width heading and count, a fixed 12 pt gap in place of the flexible spacer, and the existing action slot. Sort keeps its ideal width. Only Filters scrolls horizontally, aligned to the end when it fits with a heading and to the start without one.
- The four reader files below keep their own headers and now pass the existing tag plus `-close` to the Close button.

| ReaderPanel caller under Sources | Fixed header and scrolling content | Close identifier |
|---|---|---|
| `FeatureReaderComics/ComicsReaderPreferencesSheet+Views.swift` | Moved Reading settings above the six scrolling rows | `comics-preferences-sheet-close` |
| `FeatureReaderComics/ComicPagesPanel+Views.swift` | Pages and subtitle above the scrolling thumbnail grid, footer below | `comic-pages-panel-close` |
| `FeatureReaderEPUB/EpubReaderPreferencesSheet.swift` (unchanged) via `FeatureReaderEPUB/EpubReaderPreferencesPane+Views.swift` | Reading settings and tabs above scrolling rows. Font replaces them with Back and Close above its list | `epub-preferences-sheet-close` on both |
| `FeatureReaderEPUB/EpubTableOfContentsSheet+Views.swift` | Contents and subtitle above the scrolling chapters or empty state, footer below | `epub-toc-sheet-close` |

**Other call sites.** `ReaderChrome.swift` forwards the optional title to `AppFloatingPanel`. The four callers above omit it. `ReaderCoreScreensRenderTest.swift` passes Reading settings through `ReaderPanel` for one kit header. Direct titled calls keep one kit header in `ReaderTranslationOverlay.swift` (Translation), `KitGalleryPartTwo.swift` (Reading settings and Contents) and `PartTwoRenderTest.swift` (Settings in each orientation and tall Contents). The new reader test calls both components, with a content-owned Font header and a kit-owned Contents header respectively.

**Cause of truncation.** In a 440 pt Mac layout probe, the gutters left 408 pt. Adding the count increased the heading's width range from 77 to 119 pt, above the actions' 104 pt range. SwiftUI measured the less flexible actions first and offered them 204 pt. Filters and the gap left 98 pt for the 118 pt Last read chip. The spacer absorbed 80 pt after the heading settled. Before the count, the heading went first and the actions got 331 pt.

## 2. Kotlin coverage

Checked `AppFloatingPanel.kt`, `ReaderChrome.kt`, `ComicsReaderPreferencesSheet.kt`, `ComicPagesPanel.kt`, `EpubReaderPreferencesSheet.kt`, `EpubReaderPreferencesPane.kt`, `EpubTableOfContentsSheet.kt`, `LibraryFilterRow.kt` and the sort copy in `LibrarySupport.kt`. No new module or omitted in-scope port. Reader bars, page views, pagers, navigator, accessibility order, reader labels, grid tracking and measurement, shelf marquee and text measurement stayed untouched.

## 3. Tests added

No new Kotlin cases to port or skip for these defects. The five `AppFloatingPanelLayoutTest` cases and five `LibraryBrowseOptionsSelectorTest` cases were already ported.

- `Tests/FeatureReaderCoreTests/ReaderPanelHeaderAddedTests.swift` adds three tests covering one header across two rows of rendered pixels, both orientations with tall reader content, titled kit content with subtitle and Back, and the four identifiers across five header declarations. Identifier checks use source structure because the Mac host exposed no accessibility children.
- `Tests/FeatureLibraryTests/LibraryHeadingRenderAddedTests.swift` adds one parameterized test with 18 renders. It compares All books 2,190 and sort against unconstrained controls, checks both gaps and confirms visible Filters pixels at 440, 393 and 375 pt.
- `PartTwoFixRoundOneTest.swift` needed no edit. Its source assertions at line 161 cover transitions and springs, which did not change.

## 4. Differences and remaining checks

Kotlin scrolls the comic settings header with the rows. The brief pins it on iPhone. Applied filters retain their separate iPhone row. Swift and Kotlin both say “Number of issues.” The test covers that and the requested “Issues” without changing copy. No new iOS-only API. No design-system change requested.

- **Claude on simulator** — In portrait and landscape, scroll comic Reading settings and Pages, EPUB Reading settings, Font and Contents. Check one pinned Close by each identifier, Font Back, portrait Contents drag to full height and back, the 360 pt right sheet in landscape and one Translation header. At 440, 393 and 375 pt check Last read before and after the count loads, Date added, Title, Pages and Number of issues. Scroll Filters and open both controls.
- **Phone** — Recheck the live Grimmory count transition on the walkthrough device and physical drag and tap comfort, especially the narrow Filters viewport with Number of issues (24 pt in the 375 pt Mac probe).

## 5. Commands and final lines

Ran `scripts/kit-test.sh --disable-automatic-resolution --filter <target>` separately for each target. `git diff --check` passed with no output. No full suite, simulator build or dependency fetch.

~~~text
YabaiUITests
━ Test run with 143 tests in 26 suites passed after 11.543 seconds with 9 known issues.
FeatureLibraryTests
✔ Test run with 384 tests in 74 suites passed after 20.786 seconds.
FeatureReaderCoreTests
✔ Test run with 125 tests in 24 suites passed after 4.761 seconds.
FeatureReaderComicsTests
✔ Test run with 296 tests in 43 suites passed after 2.189 seconds.
FeatureReaderEPUBTests
✔ Test run with 160 tests in 28 suites passed after 2.933 seconds.
FeatureTranslationTests
✔ Test run with 92 tests in 12 suites passed after 4.135 seconds.
~~~

All three UI rule suites, the existing transition check and Contents expansion passed. No warnings in changed targets. The nine known issues are existing theme differences. The cold build warned in ZIPFoundation and DataGrimmoryTests. Existing skips were four Library benchmark/device cases, two ReaderCore Metal cases, nine Comics platform or ownership cases and one EPUB Android restoration case. No new skips.

## 6. Suggested IOS_PORT_PLAN.md update

Record lane C slice 75 as implemented for findings 3 and 4 with one pinned reader header, a flexible Filters slot and six passing Mac filters. Keep phone parity unchecked until device verification.
