# Slice 70 review — reader accessibility and synthetic books

I found three P2 slider defects and one P3 seed failure case. No P1 findings. I compared the working tree, including untracked files, with `HEAD`. Swift source paths below start in `YabaiKit/Sources/`. Kotlin references use the corresponding Android reader module.

## Findings

### P2 — Adjusting past a comic boundary can clear completion

**Ran a scratch test.** `FeatureReaderComics/ComicsReaderChrome+Views.swift:58–61` passes an out-of-range index to `ComicsReaderScreenState.swift:185–189`. Clamping selects the same page again. In vertical scrolling mode that also resets its offset to zero.

On page 40 of 40 at the end of the strip, increment followed by closing the reader saved index 39 with `isFinished = false`. Before the adjustment the same page had offset 1 and was saved as finished. On page 1, decrement at offset 0.4 reset it to 0. The test exercised the callback and immediate save on leave. A subsequent scroll layout can correct the end offset on a short last page.

Kotlin `ComicsReaderState.kt:620–635` and Swift `ComicsReaderState.swift:454–463` both require the full end offset for completion. Kotlin `ComicsReaderEntry.kt:485–492` resets the offset for an explicit page selection. An adjustment with no adjacent page should return before calling `selectPage`. Test both ends with nonzero offsets and assert the stored completion flag.

### P2 — Going back one comic spread saves its second page

**Ran a scratch test in LTR and RTL.** `FeatureReaderComics/ComicsReaderChrome+Views.swift:60–61` selects the minimum visible index minus one on decrement. In Double, starting on page 12 of 40, increment and decrement correctly showed 12–13 → 14–15 → 12–13. After the pager settled, closing saved **page 13** (index 12) with resume anchor 11. The ordinary pager returned to **page 12** (index 11) with the same anchor. The slider also changed its value from page 12 to 13 on the same spread.

Kotlin `ComicsPagedReaderSurface.kt:53–63` and `ComicReaderCompletion.kt:9–26` settle the destination using the page being left. Swift `ComicsPagedReaderSurface.swift:102–106` and `ComicReaderCompletion.swift:19–28` follow that rule, but the slider has already set the current page to the second page of the destination. Settlement preserves it. Resolve the adjacent spread in `layout.spreads` and use its settled position with the original current page, preserving the last-spread completion rule. Check the persisted page and anchor in both directions.

### P2 — The slider omits the second visible page in Double

**Ran scratch tests on the constructed SwiftUI values.** `FeatureReaderCore/ReaderDockProgress+Views.swift:42–44,68–72` takes one positive page as the entire accessibility value. Both format callers discard available spread information.

- `FeatureReaderComics/ComicsReaderChrome+Views.swift:55–57` displayed `12–13 / 40` but attached `Page 12 of 40` in both directions. Kotlin `ComicsReaderChrome.kt:118` and `ComicPagesPanel.kt:195–212` use the sorted visible range. Swift already has `comicPagesPositionLabel` in `ComicPagesPanel.swift:15–20`.
- `FeatureReaderEPUB/EpubReaderChrome+Views.swift:24–27` attached `Page 1 of 10` in a reflowable RTL Double layout where the frame model supplied `1 / 10` and `2 / 10`. See Kotlin `EpubPageNumbers.kt:72–87,105–124` and Swift `EpubPageNumbers.swift:21–39`. The Android dock itself has no adjustable action.

Pass a format-specific spoken value to the shared track. Use the existing comic range helper and the EPUB frame's actual second position when distinct and visible, in reading order. Keep the singular for a single page or blank column. Keep the visible dock text unchanged.

### P3 — An interrupted seed can leave W10 without either book

**Ran a cancellation and relaunch scratch test.** `YabaiApp/SyntheticLibrarySeeder.swift:22–31` commits the remote catalog before `SyntheticReaderBooks.swift:16–32` generates files, imports them and writes progress. I cancelled the seeder as soon as the nine remote rows became visible, then relaunched with the same count. Startup succeeded with nine remote items and zero imports. The nonempty guard correctly refused a second seed. W10 then has no matching shelf card at `YabaiUITests/W10SimulatorReaderTests.swift:20–23`.

Keep the guard intact. Generate the archives before committing the catalog where practical, and have the measurement harness detect an incomplete fixture and report that it needs a clean simulator. Never fill in missing books on an arbitrary nonempty installation. This is an iOS test fixture with no Android equivalent.

## Tests added and existing coverage

- Seven new kit tests cover the controls and IDs, page value, direction, three format callbacks and both local books. Four W10 simulator cases compare comic and EPUB visits with and without panels. W10 checks slider existence and dismissal. It does not adjust it or inspect the spoken value.
- `Tests/FeatureReaderComicsTests/ComicsSliderTests.swift:24–27` supplies page sets by hand and expects index 12 after returning to the original spread. That assertion preserves the second P2. Drive the real spread layout, settlement and save instead. The EPUB fake moves one position per call and cannot verify native pagination.
- **No existing assertion weakened.** `ReaderCoreScreensRenderTest.swift:15–23` keeps the height checks and uses the production GridView icon in place of MenuBook. `SyntheticLibrarySeederTests.swift:25–75,144–209` keeps the Kavita checks under the new option, exercises both routes on relaunch and strengthens the local-row guard. W3 retains the turns, swipes and exit timing. It now waits for hittable controls by ID and explicitly hides the bars before turns. W10 covers the initial hide/show cycle. W3 still ignores the final tab-bar wait result, as in `HEAD`.
- Android has 52 core, 133 comic, 110 EPUB and 3 PDF unit tests, plus 30 comic and 6 EPUB instrumentation tests. This slice adds no Kotlin test obligations. Of the three directly relevant `ReaderDockProgressTest.kt` cases, three are faithfully ported, zero weakened and zero missing. I did not audit every historical port.

## Other checks

**Read and ran targeted checks.** All seven icon control definitions in `FeatureReaderCore/ReaderChrome.swift:91–97` match `ReaderChrome.kt:92`, `EpubReaderChrome.kt:55,65`, `ComicsReaderChrome.kt:85,111` and `PdfReaderChrome.kt:88,94`. Each has a stable ID. Both settings buttons use `reader-settings` in separate readers. Comic previews use the page descriptions in display order and a one-based resume ID. PDF uses the one-based description from `PdfReaderEntry.kt:736`. The slider label is iOS-specific. Single-page EPUB with a fake RTL navigator and PDF both saved the correct positions after increment and decrement.

**Read only for accessibility grouping.** The new containers use `.contain`. Only the track ignores children. The glass adds no labelled control, the icon artwork is hidden, and the lifecycle escape action, viewport, page content and toast host remain in the hierarchy. Neither `HEAD` nor the working `ReaderOpeningLayer.swift:52–75,99–149,173–191` has a Cancel button during ordinary loading. Failure offers Back to library and recovery actions. I found no removed Cancel control.

**Ran a render comparison.** Scratch tests rendered the corresponding `git show HEAD:ios/…` implementations alongside the new views. Maximum channel difference was zero for a 377×56 top bar, 377×60 RTL dock with track, and tagged floating panels with Close headers at 393×852 and 852×393. Source comparison showed unchanged button sizes, content shapes, gestures, drag selection, transitions and animation parameters.

**Checked the seed.** The count still requires an explicit value in 1…100,000. The Kavita option alone seeded nothing in a scratch graph. `CoreDatabase/RemoteCatalogTransactions.swift:68–88` checks both persisted tables inside the writer transaction. The app tests verified refusal with either table occupied, both initial routes, relaunch, both Documents copies, 40 image decodes, saved index 11 and chapter-three restoration. The archives go through `LocalDocumentRepository.import(url:)`. Source inspection found only the app's temporary directory, caches, Documents and normal persistent stores. The new direct `YabaiApp` product reference in `Package.swift:52` is used only by the seed's archive writer. ZIPFoundation 3.0.2 was already pinned and linked elsewhere. W9 requests Kavita on first seed, W10 defaults to Local. Use separate clean installations because neither flag changes an existing library.

## Verification and limits

I removed all seven scratch tests from five temporary `Review70.swift` files. The only review file added is `reviews/reader-accessibility.md`. I ran `scripts/kit-test.sh --disable-automatic-resolution --filter <target>Tests` separately. Final lines after cleanup follow in Core, Comics, EPUB, PDF, YabaiApp, YabaiUI and FeatureLibraryShelves order. The nine known issues are in `AppThemeAddedTests`. `git diff --check HEAD` returned zero without output.

```text
✔ Test run with 121 tests in 23 suites passed after 0.374 seconds.
✔ Test run with 295 tests in 42 suites passed after 0.229 seconds.
✔ Test run with 159 tests in 28 suites passed after 0.195 seconds.
✔ Test run with 36 tests in 6 suites passed after 2.976 seconds.
✔ Test run with 94 tests in 16 suites passed after 4.320 seconds.
━ Test run with 143 tests in 26 suites passed after 0.840 seconds with 9 known issues.
✔ Test run with 72 tests in 15 suites passed after 0.389 seconds.
```

**Plan handoff.** Keep line 70 open for the slider fixes. Record the supplied W10 simulator result for walkthrough findings 10 and 6. The queried IDs were found and both readers went idle after panel visits. No idle fix is indicated by that run. Update the seed decision and line 68 handoff with the two extra local imports, Local default and W9's `-YabaiSeedStartOnKavita` option.

**Not checked live.** I did not run the full suite, Android, XCUITest, native Readium, or phone VoiceOver. I used the supplied simulator result. The Mac tests cannot establish focus order, duplicate speech, reachability through an overlay, live hit areas or animation timing. In particular, the PDF scratch view contained all three strings `30%`, `Page 12 of 40` and `12 / 40`. The two text siblings at `ReaderDockProgress+Views.swift:58,73` and preview captions at `ComicPagePreviewStrip+Views.swift:102` and `PdfReaderChrome+Views.swift:78` remain separate. Verify traversal on device before hiding redundant captions, retaining the percentage information. I did not trace filesystem writes on iOS.
