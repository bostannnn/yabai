# Slice 70, first half — reader accessibility and simulator measurements

The three readers expose their bar controls in SwiftUI. The guarded seed adds two readable local files. W10 compares idle CPU and exit time with and without panel visits. The seven filtered Mac targets passed. Phone accessibility, Readium rendering and the four simulator measurements still need verification. Finding 6 remains open.

## 1. Files

Paths below are relative to `ios/`. Sources and kit tests are under `YabaiKit/Sources/` and `YabaiKit/Tests/` respectively.

- `FeatureReaderCore/{ReaderChrome,ReaderDockProgress+Views,ReaderSessionLifecycle,ReaderOpeningLayer}.swift` groups the bars and their ancestors with SwiftUI's contain behavior, pairs the icons with their Android descriptions and stable IDs, and makes the track a single adjustable element. The existing lifecycle escape action stays in place. Ancestor identifiers and actions now have their own containers.
- `FeatureReaderEPUB/{EpubReaderChrome+Views,EpubReaderEntry+Views}.swift`, `FeatureReaderComics/{ComicsReaderChrome+Views,ComicsReaderEntry+Views,ComicPagePreviewStrip+Views}.swift` and `FeatureReaderPDF/PdfReaderChrome+Views.swift` supply the format controls, page actions, preview labels and viewport boundaries.
- `YabaiUI/{AppReaderProgressTrack,AppFloatingPanel,AppPanelHeader}.swift` removes the percentage adjustment from the drawing primitive and gives each tagged floating panel's existing header Close button a distinct ID. `FeatureLibraryShelves/LibraryShelvesSections+Views.swift` identifies each strip card separately from the grid and reading card.
- `YabaiApp/{SyntheticLibrarySeeder,YabaiAppConfiguration,YabaiAppGraph,YabaiRoot}.swift` and new `YabaiApp/SyntheticReaderBooks.swift` generate and import the books before observation starts. `YabaiKit/Package.swift` links the existing pinned ReadiumZIPFoundation product to YabaiApp and declares the loader dependencies of YabaiAppTests. No new package or binary asset.
- Updated `FeatureReaderCoreTests/ReaderCoreScreensRenderTest.swift` and `YabaiAppTests/SyntheticLibrarySeederTests.swift`. Added `FeatureReaderCoreTests/ReaderAccessibilityTests.swift`, `FeatureReaderComicsTests/ComicsSliderTests.swift`, `FeatureReaderEPUBTests/EpubSliderTests.swift` and `FeatureReaderPDFTests/PdfSliderTests.swift`.
- Updated `YabaiUITests/{WalkSupport,W3ReaderTests,W9SimulatorMeasureTests}.swift`. Added `YabaiUITests/W10SimulatorReaderTests.swift` and this report. W5 and W6 are unchanged and still have their historical coordinate taps.
- No edits to FeatureLibrary, AppCore, the project, signing, Android, the plan, the design system or files outside iOS.

## 2. Kotlin coverage

The reference files are `reader-core/ReaderChrome.kt` (Back at line 92), `ReaderDockProgress.kt` and `ImmersiveReaderOverlay.kt`, `reader-epub/EpubReaderChrome.kt` (55, 65), `reader-comics/ComicsReaderChrome.kt` (85, 111), `ComicPagePreviewStrip.kt` (316), `RemoteComicPageSource.kt` (96), `reader-pdf/PdfReaderChrome.kt` (88, 94, 246) and `PdfReaderEntry.kt` (736). The Android dock canvas has no spoken label or adjustable action. I kept the kit's English label and used the page as its value. No Kotlin module or additional Kotlin logic was assigned for porting. Reader rendering, gestures, timing and the Android app remain unchanged.

## 3. Tests

The existing Kotlin reader unit tests number 52 core, 133 comics, 110 EPUB and 3 PDF. There are also 30 comics and 6 EPUB Android instrumentation tests. Zero new Kotlin tests were assigned, ported or skipped in this iOS-only change. The three existing `ReaderDockProgressTest.kt` cases for direction and selection remain in the Mac suite.

Seven new Mac tests cover the constructed button labels and IDs, the track's spoken value, RTL adjustment versus percentage seeking, all three formats' actual page callbacks, and the two local books. The existing relaunch test now runs for both initial sources and flips the requested source and count on the second launch. Guard tests check that existing remote or local content prevents imports. The graph test checks shelf order, IDs, file paths, all forty image decodes, EPUB metadata, manifest, spine, navigation links, eight chapter bodies, and chapter-three restoration.

An offscreen NSHostingView exposed an empty AX tree in the command-line runner. The Mac tests inspect the constructed SwiftUI values and modifiers with a bounded dump and invoke the same adjustment handler installed on the track. That check depends on SwiftUI's debug representation. It cannot certify VoiceOver focus, accessibility grouping or hit testing on iOS. The kit's Readium opener is iOS-only. The Mac success path uses `prepareImportedEpubFile`, DataLocal's ZIP, XML and metadata readers, and the EPUB model's locator and contents resolution. `EpubNavigatorDriving.swift` returns `.NotReadable` after the copy on the Mac, so no successful native Readium open is claimed.

## 4. Behavior, assumptions and questions

### Controls

| Reader | Control | Spoken label | Identifier |
| --- | --- | --- | --- |
| All three | Back | Back to library | `reader-back` |
| EPUB | Aa | Reader preferences | `reader-settings` |
| EPUB | Contents | Table of contents | `reader-contents` |
| Comics | Settings | Reading settings | `reader-settings` |
| Comics | Pages | Pages | `reader-pages` |
| PDF | Previous | Previous page | `reader-previous-page` |
| PDF | Next | Next page | `reader-next-page` |
| All three | Adjustable slider | Reading position, value such as “Page 12 of 40” | `reader-page-slider` |
| Comics | Preview | Each page's content description, e.g. “Signal Flags page 12”, joined in display order for a spread | `reader-page-preview-N` |
| PDF | Preview | PDF page N | `reader-page-preview-N` |

N is one-based, using the resume page for a comic spread. Existing strip IDs are `comic-page-preview-strip` and `pdf-page-preview-strip`. The PDF has no settings or contents panel. A comic adjustment moves beyond the currently visible spread, including in RTL. PDF adjustments clamp at the ends without invoking the Next button's completion action. EPUB calls the navigator's forward and backward methods in reading order. Its value uses the same publication position as the dock. Touch selection still uses the original percentage calculation.

### Books and home

Use `-YabaiSeedSyntheticLibrary 20000` on a clean installation. The existing database transaction checks both readable items and local imports under the writer lock. Only its successful caller generates files, imports through `LocalDocumentRepository.import(url:)` from a unique temporary directory and saves clean progress. The two catalogs still contain 20,000 items together. The two imports are additional. Files are copied into the configured Documents directory with the usual relative names, covers and records. Temporary inputs are removed. A failure after the catalog commit could leave an incomplete seed because Files imports have their own writes. The guard deliberately refuses to overwrite a partial library on relaunch.

| File | Content | Initial position |
| --- | --- | --- |
| Signal Flags.cbz | 40 generated 800 × 1200 portrait PNGs, 01 through 40, large centered numerals | Page 12, stored index 11, 30%, most recent |
| Harbour Lights.epub | EPUB 3, uncompressed mimetype first, eight XHTML chapters of 24 paragraphs each, linked navigation document | Start of chapter 3, href `chapter3.xhtml`, reading order index 2, 25% |

The text targets roughly sixty phone pages. Exact pagination depends on Readium, device and typography. Local is the default seeded home so Continue opens the comic. W9 adds `-YabaiSeedStartOnKavita` to retain its remote grid and long-title measurements. This choice applies only on a successful first seed. Use separate clean installations for W9 and W10. Existing installs, including old W9 seeds, keep their current route and data.

### Simulator handoff

- Use the synchronized YabaiUITests folder, bundle `com.example.unifiedreader`, a portrait iPhone with default Library preferences and the Library tab active. Run only `YabaiUITests/W10SimulatorReaderTests` without parallel execution on the same Release simulator for each comparison. The four tests are `testComicAfterPanels`, `testComicWithoutPanels`, `testEpubAfterPanels` and `testEpubWithoutPanels`.
- Both books stay on the In progress strip, even when the reading card changes. W10 assumes the centers of the two visible shelf cards open the books. The IDs are `library-shelf-card-comic-bceb809c` and `library-shelf-card-document-f60b1a8c`, derived from the imported filenames. W10 waits for `comic-reader-viewport` or `epub-reader-viewport`, for `reader-opening` to disappear and for the system tab bar to go away. The native tab bar is observed by element type. All app elements in W10 are queried by identifier, independent of XCUI element type and localized labels.
- Bars currently start visible and have no auto-hide delay. Both comparisons hide them if needed and tap the middle to show them. Closing a panel normally leaves the bars up. The helpers check Back before toggling. The middle page tap is the only coordinate tap in W10. W3 also keeps its page-turn zones. The existing EPUB overlay ID is `epub-reader-overlay`.
- The four Close buttons use the floating panel tag plus `-close`. EPUB uses `epub-preferences-sheet-close` and `epub-toc-sheet-close`. Comics uses `comics-preferences-sheet-close` and `comic-pages-panel-close`. W10 waits for each Close button to disappear, then checks that Back and the slider disappear before measuring.
- Read the app-process CPU samples in the XCTest result bundle. Each test requests three eight-second iterations plus XCTest's possible warm-up. Exit timing starts immediately before Back's tap and ends when the system tab bar exists. The `MEASURE` line includes format, panel condition, elapsed milliseconds and success. A false tabBar means timeout. XCTest synchronization can contribute to wall time. Compare CPU and exit latency separately.
- No new UIKit or iOS-only production API. Existing iOS paths relied on are SwiftUI glassEffect, statusBarHidden, persistentSystemOverlays, navigation and tab toolbar visibility, Readium's EPUBParser, EPUBNavigatorViewController and its WebKit tap forwarding and goForward/goBackward. The seed uses cross-platform Core Graphics, Core Text, ImageIO, UTType and the pinned archive writer. The simulator-only test uses targetEnvironment(simulator), XCUIApplication launch arguments and launch, XCUIElementQuery matching by ID, firstMatch, tabBars, exists, isHittable, waits, taps, normalized XCUICoordinate, XCTMeasureOptions.iterationCount, measure and XCTCPUMetric(application:). No simulator build, XCUITest, VoiceOver session or performance result was possible here.

### Finding 6 — hypotheses from source only

1. **Shared panel and dock transitions.** `FeatureReaderCore/ReaderChrome.swift:209–231` removes and reinserts the dock, measures its height and publishes dock reach while animating the panel change. `YabaiUI/AppFloatingPanel.swift:78–88,155–167` also transitions the panel with separate geometry and opacity animations. Check for repeated geometry changes or an unfinished animation transaction, especially if exit is slow with little CPU. `FeatureReaderCore/ImmersiveReaderOverlay+Views.swift:71–94` removes the overlay when hidden. The zero delay makes the timer return immediately.
2. **Comic preview work.** `FeatureReaderComics/ComicPagePreviewStrip+Views.swift:20–38,58–66,104–108` scrolls on insertion, starts prefetch, observes preview versions and reloads on change, with one unavailable retry. `ComicPagesPanel+Views.swift:25–28,60–61` adds per-cell observers and loads. `LocalComicPageLoader.swift:226–250,257–305` publishes versions after writes and launches bounded prefetch in the application scope. A job can finish after the panel disappears. Check for repeated writes and remounts. Waiting on a stream alone is not evidence of CPU usage. EPUB has no preview strip.
3. **Timelines and other tasks.** `YabaiUI/AppReaderProgressTrack.swift:40–100` draws a gesture-driven canvas. The animation timeline at line 118 belongs to AppMovingLine, used by `FeatureReaderCore/ReaderOpeningLayer.swift:52–76,124`. Check whether it survives the opening transition. The loading spinner at `FeatureReaderComics/ComicsReaderSpreadLayout+Views.swift:96–102` uses `YabaiUI/AppProgress.swift:39–45`. The EPUB contents footer passes a determinate fraction (`FeatureReaderEPUB/EpubTableOfContentsSheet+Views.swift:31–39`), so its timeline should pause at `AppProgress.swift:11`. Its scroll task has an open guard. EPUB location changes can launch WebKit pagination work at `FeatureReaderEPUB/EpubNavigatorSurface+Readium.swift:98–121`. Check callback frequency if only EPUB stays busy. No unconditional slider animation or confirmed leak was found.

## 5. Commands and final output

Ran `scripts/kit-test.sh --disable-automatic-resolution --filter <target>` separately for the seven targets below, plus focused checks of ReaderAccessibilityTests, SyntheticLibrarySeederTests and the slider tests. No full-suite invocation. No warnings in changed files. SwiftPM emits the existing ZIPFoundation Package.swift:24 watchOS v4 deprecation. The nine known issues are the pre-existing AppThemeAddedTests surface and alpha expectations.

```text
YabaiAppTests
✔ Suite AppListsHostsTests passed after 4.208 seconds.
✔ Test run with 94 tests in 16 suites passed after 4.208 seconds.
FeatureReaderCoreTests
✔ Suite ReaderPagerStateTest passed after 0.388 seconds.
✔ Test run with 121 tests in 23 suites passed after 0.389 seconds.
FeatureReaderComicsTests
✔ Suite FixRound1ComicsScreensTest passed after 0.250 seconds.
✔ Test run with 295 tests in 42 suites passed after 0.250 seconds.
FeatureReaderEPUBTests
✔ Suite EpubReaderEdgeTapSmokeTest passed after 0.190 seconds.
✔ Test run with 159 tests in 28 suites passed after 0.190 seconds.
FeatureReaderPDFTests
✔ Suite FixRound1PdfTest passed after 2.900 seconds.
✔ Test run with 36 tests in 6 suites passed after 2.900 seconds.
YabaiUITests
✔ Suite ComponentRenderTest passed after 0.846 seconds.
━ Test run with 143 tests in 26 suites passed after 0.846 seconds with 9 known issues.
FeatureLibraryShelvesTests
✔ Suite LibraryShelfItemsBrowserAddedTests passed after 0.369 seconds.
✔ Test run with 72 tests in 15 suites passed after 0.369 seconds.
```

`xcrun swiftc -typecheck -warnings-as-errors -swift-version 6` with the macOS XCTest framework and overlay passed without diagnostics for WalkSupport, W3 and temporary W9/W10 copies with the outer simulator guards removed. `git diff --check` returned zero with no output.

## 6. Proposed IOS_PORT_PLAN.md update

Keep line 70 open. Record the three readers' accessible bar controls, page-based adjustable slider, W3 migration, guarded local books and W10 comparison harness. Update the seed decision and line 68 handoff to mention Local as the initial source and W9's Kavita option. Verify the accessibility tree and both seeded positions on a fresh simulator, collect the four W10 results, then investigate and fix the measured idle issue in the second half. No design-system change is needed.

## Round 1

Fixed all four review findings. The supplied W10 run did not reproduce walkthrough finding 6. No idle, animation, gesture, drawing or layout changes were made. This section supersedes the earlier seed order and idle handoff.

### Findings and regressions

1. **P2 · Comic boundaries.** The slider passed an out-of-range index to `selectPage`. Clamping reselected the current page and reset the continuous offset, which cleared completion at the end of the strip. `FeatureReaderComics/ComicsReaderChrome+Views.swift` now returns before selection when there is no adjacent page or spread. `FeatureReaderComicsTests/ComicsSliderTests.swift` checks offsets 0.4 and 1 on pages 1 and 40, immediately saves on close and checks both the saved index and the stored completion flag. Valid inward turns still reset the offset. References are `ComicsReaderEntry.kt` 485–492 and `ComicsReaderState.kt` 620–635.
2. **P2 · Comic spread settlement.** Subtracting one from the first visible index selected the previous spread's second page. Settlement then preserved it. The same chrome now resolves the current spread by resume anchor and segment, steps through `layout.spreads` and calls `settledReadingPosition` with the page being left. It applies the resulting page, anchor and segment together, following `ComicsPagedReaderSurface.kt` 53–63 and `ComicReaderCompletion.kt` 9–26. The replacement test in `ComicsSliderTests.swift` compares slider turns with real pager turns, reconfigures the surface and saves in Single and Double, LTR and RTL. Returning to pages 12–13 saves index 11 and anchor 11. The last pair in a 17-page book saves index 16, anchor 15 and finished, including after another increment.
3. **P2 · Spoken ranges.** The shared track could describe only one page. `FeatureReaderCore/ReaderDockProgress+Views.swift` accepts a spoken value independently of the visible caption. Comics passes `comicPagesPositionLabel` for the sorted visible pages. `FeatureReaderEPUB/EpubReaderChrome+Views.swift` uses the frame's distinct second position in a reflowable Double spread, in reading order. References are `ComicsReaderChrome.kt` 118, `ComicPagesPanel.kt` 195–212 and `EpubPageNumbers.kt` 72–87 and 105–124. The comic test checks the range and caption in both directions. `FeatureReaderEPUBTests/EpubSliderTests.swift` drives location events in LTR and RTL, including positions 1 and 3, a blank column, repeated position, fixed layout and portrait. `FeatureReaderCoreTests/ReaderAccessibilityTests.swift` checks the attached range, caption and percentage. A temporary ImageRenderer test compared the 377 × 60 dock with single-page and spread speech in LTR and RTL. The pixel data matched exactly. The temporary test was removed.
4. **P3 · Interrupted seed.** The remote transaction previously committed before archive generation. `YabaiApp/SyntheticLibrarySeeder.swift` now uses the existing guard with an empty source list to skip generation on occupied installs. `YabaiApp/SyntheticReaderBooks.swift` finishes both temporary archives before invoking the catalog transaction, which rechecks both tables unchanged. Only a successful insert permits imports and progress writes. `YabaiAppTests/SyntheticLibrarySeederTests.swift` reads chapter 8 and PNG 40 at the transaction boundary, interrupts there, checks cleanup and empty tables, then retries and verifies nine remote items and two imports. The existing remote-only, local-only and relaunch guards still pass. Imports and progress remain separate writes, so termination after the commit can still leave an incomplete install. `YabaiUITests/W10SimulatorReaderTests.swift` checks both shelf IDs before opening either book and fails with “the seeded books are missing: erase the app on the simulator and launch again”. It never repairs an occupied library.

### Scope and verification

The files above and this report are the only round edits. No new iOS-only API. W10 reuses XCUIElement queries and waits plus XCTest failure reporting. No changes to FeatureLibrary, AppCore, the Xcode project, Android, the design system or the plan. Kotlin test counts remain 52 core, 133 comics, 110 EPUB and 3 PDF unit tests, plus 30 comics and 6 EPUB instrumentation tests. This iOS-only round assigned, ported and skipped zero Kotlin tests. Four Swift tests were added and one was replaced. The three slider findings reproduced in the new tests before the fixes.

Ran `scripts/kit-test.sh --disable-automatic-resolution --filter <target>` separately. The final seven logs contain no warnings. Earlier dependency planning emitted the existing ZIPFoundation 3.0.2 manifest warning about watchOS v4. The nine known issues are all in AppThemeAddedTests. No full suite, simulator, native Readium or VoiceOver run in this round.

```text
FeatureReaderComicsTests
✔ Suite FixRound1ArchiveTests passed after 0.436 seconds.
✔ Test run with 296 tests in 43 suites passed after 0.436 seconds.
FeatureReaderEPUBTests
✔ Suite EpubReaderEdgeTapSmokeTest passed after 0.209 seconds.
✔ Test run with 160 tests in 28 suites passed after 0.210 seconds.
FeatureReaderCoreTests
✔ Suite ReaderPagerStateTest passed after 0.363 seconds.
✔ Test run with 122 tests in 23 suites passed after 0.363 seconds.
FeatureReaderPDFTests
✔ Suite FixRound1PdfTest passed after 2.928 seconds.
✔ Test run with 36 tests in 6 suites passed after 2.928 seconds.
YabaiAppTests
✔ Suite AppListsHostsTests passed after 5.038 seconds.
✔ Test run with 95 tests in 16 suites passed after 5.038 seconds.
YabaiUITests
✔ Suite ComponentRenderTest passed after 0.812 seconds.
━ Test run with 143 tests in 26 suites passed after 0.812 seconds with 9 known issues.
FeatureLibraryShelvesTests
✔ Suite LibraryShelfItemsBrowserAddedTests passed after 0.412 seconds.
✔ Test run with 72 tests in 15 suites passed after 0.412 seconds.
```

`xcrun swiftc -typecheck -warnings-as-errors -swift-version 6` passed without diagnostics against macOS XCTest for WalkSupport and a temporary copy of W10 with the outer simulator guard removed. `git diff --check HEAD` passed with no output.

### Proposed IOS_PORT_PLAN.md update

Record the four fixes on line 70 and the supplied W10 result for findings 10 and 6. Both readers went idle after panel visits on the simulator, so no idle fix was made. Keep phone VoiceOver traversal for device verification. Update the seed decision and line 68 with the two extra local imports, Local default, W9's `-YabaiSeedStartOnKavita` option and the clean-install requirement for incomplete seeds. No new Kotlin parity question or design-system change.
