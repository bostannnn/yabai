# Slice 75 review — Reader sheets and library sort

## P2 — The Filters chip disappears with a filtered count and “Number of issues”

**Reproduced on macOS.** In `FeatureLibrary/LibraryFilterRow.swift:34–39,64–71`, the heading and sort both demand their ideal widths. At `LibraryScreen.swift:125–128` nothing reserves space for Filters. With one tag applied, “Comics 1,234 of 2,190” and “Number of issues”, the fixed parts need 368 pt. The 375 and 393 pt screens offer 343 and 361 pt after gutters. The enabled chip’s 124 pt document had a **0 × 36 pt viewport** on both. I confirmed this in the standalone row and the full `LibraryScreen`. At 440 pt it had 40 pt with US formatting and 42 pt in the mounted screen’s locale. A click opened Filters in the standalone row. The applied tag below retains its own action.

`LibraryFilterRow.kt:83–117` gives Filters the remaining width and measures the selector within the row’s remaining constraints. Android may also run out of space here. I didn’t run it. The iPhone rule keeps Filters on this row (`LibraryHome/README.md:28`). **Suggested fix** — When the row cannot leave a usable Filters target, let `AppSectionHeading` put the count below the title. Keep one accessibility header and the full sort label. Document this narrow-width fallback in the design system. Add a mounted filtered-count case that checks the viewport and opens Filters.

## Checks with no other defect found

- **Readers.** I mounted the production views and measured their scroll frames and rendered heights. At 393 × 852, comic settings reached the 596 pt cap. Pages measured 340 pt for two pages and 596 for 202. EPUB Text, Page, Layout and Font measured 528, 338, 596 and 596 pt. Empty Contents measured 197 pt. One and 44 chapters both measured 596, as intended by `EpubTableOfContentsSheet.kt:105–108` and the existing ideal height in `EpubTableOfContentsSheet+Views.swift:36`. A short nonempty list keeps its footer at the bottom. The 375 × 667 probe respected a smaller 350 pt slot cap.
- **Landscape and scrolling.** At 852 × 393 the sheet was 360 × 329 below a 64 pt inset. Scroll frames started at x = 492 and spanned 360 pt, or the full screen width in portrait. I moved the long documents inside their viewports. Headers and EPUB tabs sit outside those scrollers. The untitled branch has no outer scrolling fallback. Pinning comic settings intentionally differs from `ComicsReaderPreferencesSheet.kt:55–59`.
- **Gestures and Close.** Dragging the mounted Contents handle up and back changed the chapter viewport from 451 to 707 to 451 pt. Clicking Font Back cleared `fontPickerOpen` and left preferences open. Each reader branch has one `AppPanelHeader`. I traced its Close through `AppPanelHeader.swift:26–29` to the four values in `YabaiUITests/WalkSupport.swift:16,18` — `comics-preferences-sheet-close`, `comic-pages-panel-close`, `epub-preferences-sheet-close` (also Font) and `epub-toc-sheet-close`.
- **Other callers.** Translation, both gallery calls, the three `PartTwoRenderTest` panels, the titled `ReaderCoreScreensRenderTest` and the new titled test retain the kit header and scrolling fallback. Only the four reader panels and the synthetic reader test omit the title. All supply a header.
- **Library.** Recreating the old 440 pt row measured Last read at 118 pt before the count and 95 after. That supports the sizing explanation. The new row reserves the ideal heading and sort widths, with the 12 pt gap. Only Filters scrolls. It measured 36 pt tall. The heading matched the reference vertically and retains its combined `.isHeader` trait. Clicks reached enabled Filters in the nonzero viewports I sampled. `LibraryScreenState.swift:189–201` returns nil only for nil `catalogKind`. Home, filtered results, library search and list modes retain the heading and use trailing alignment. Series omits it and uses leading alignment. Shelf See all and Lists have their own views. The only custom actions slot is a test probe, which passed.
- **Boundaries.** No diff in reader bars, pagers, navigator, accessibility ordering, labels, grid tracking or measurement, marquee or `AppTextMeasurement`. All three UI rule suites passed.

## Tests and limits

Of the 10 related Kotlin tests, 5 panel layout cases are faithful, 5 selector cases have weaker UI coverage (state calls replace Compose clicks and semantics), and 0 are missing. Those ports predate this change. Slice 75 adds four Swift tests and changes no existing tests.

`LibraryHeadingRenderAddedTests.swift:14–58` compares 18 mounted rows against ideal pixels, all with the same unfiltered heading. `ReaderPanelHeaderAddedTests.swift:7–56` compares real pixels for a synthetic reader and a titled panel. Lines 59–74 check source strings only. Moving the comic header back inside its scroller would still pass. A mounted production-sheet scroll test is feasible with the existing Mac harnesses.

I ran `scripts/kit-test.sh --disable-automatic-resolution --filter <target>` for each requested target. Parallel runs missed an anchored-card animation frame and hit reader test timeouts. The same targets passed with `--skip-build --no-parallel`, excluding scratch tests. Passing final lines by target follow.

```text
YabaiUITests
━ Test run with 143 tests in 26 suites passed after 43.566 seconds with 9 known issues.
FeatureLibraryTests
✔ Test run with 384 tests in 74 suites passed after 34.729 seconds.
FeatureReaderCoreTests
✔ Test run with 125 tests in 24 suites passed after 9.025 seconds.
FeatureReaderComicsTests
✔ Test run with 296 tests in 43 suites passed after 9.272 seconds.
FeatureReaderEPUBTests
✔ Test run with 160 tests in 28 suites passed after 6.337 seconds.
```

The nine known issues are theme comparisons. `git diff --check` passed. I removed the scratch tests and wrote only `reviews/reader-sheets-and-sort-chip.md`. The concurrent `W12ReaderSheetsTests.swift` was left untouched. I didn’t run the full suite, simulator, device or VoiceOver. Close identifiers and accessibility grouping were verified by reading. **Plan** — Record the reader fix and the original Last read case as verified on Mac. Keep slice 75 open for filtered-row overflow and phone verification.
