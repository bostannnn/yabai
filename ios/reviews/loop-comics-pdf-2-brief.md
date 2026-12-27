# Brief 2: the comic reader in Loop's controls (iPhone)

For a fresh Codex session, 27 December 2026. Android has it. Brief 1 put the shared controls in place (`reviews/loop-comics-pdf-1-swift.md` has their final names); this one moves comics onto them.
Another session does the same for PDF at the same moment.

**Rules.** This is a personal project. Load no skills from your own global instructions, use no work tools and nothing outside this repository. Read `AGENTS.md`. Write only under `ios/`. No commits, no `git stash`,
no simulator, no `xcodebuild`. Every build or test goes through the lock: `lockf -k /tmp/yabai-heavy.lock scripts/kit-test.sh --filter '<targets>'`; waiting for it is normal, and so is a build that fails in
`FeatureReaderPDF` while the other session is in the middle of an edit: wait and run it again. Make no second build folder.

**Files.** `FeatureReaderComics` and its tests, nothing else. If a shared piece in `FeatureReaderCore` or `YabaiUI/LoopReaderPages.swift` is wrong or lacks something, make the smallest addition there and
name it first in your report; the PDF session reads the same files.

**The specification** is the Kotlin in `../feature/reader-comics/src/main/java/com/example/unifiedreader/feature/reader/comics/`: `ComicsReaderChrome.kt`, `ComicDockPosition.kt`, `ComicPagePreviewStrip.kt`, `ComicPagesPanel.kt`,
`ComicsReaderPreferencesSheet.kt`, `ComicZoomPill.kt`, `ComicsReaderOverlay.kt`, `ComicReaderDisplayTitle.kt`, `ComicsReaderScreen`'s use of the settings preview, with the tests `ComicsReaderControlsTest`, `ComicReaderDisplayTitleTest` and the
others that name these files; the rules in `../docs/design/system/project/components/ReaderPages/README.md`; "Comics and PDF" in `../docs/design/loop-system/implementation/STATUS.md`.

## What to build

1. **Frame.** `ReaderControlsFrame(darkBars: true)`. Header: Back, `LoopReaderHeading(title:subtitle:)`, the settings glyph of Android (`LoopIcons.RefineY`, in the accent). Dock: strip over the row; the row is Pages (`LoopIcons.Grid`), `ReaderDockSeek`,
   `ReaderDockFinish("comic-finish")`. The strip only in portrait and not while Pages is open. The second line of the title also in landscape: the bar has the room now.
2. **Titles.** `comicReaderTitles` as the Kotlin has it now: under the title the issue's own title, else the volume, else the writers; never "series · issue N". Port the changed tests.
3. **Positions.** `ComicDockPosition` ported with its tests. Slider, percentage and count come from the last page in sight. `comicProgressBarDirection` turns the slider in right-to-left comics. While the slider is dragged, the numbers and the strip show
   the spread under the finger; the page turns on release. VoiceOver's steps turn one spread, as `adjustPage` does now.
4. **Finish.** The ✓ only on the last page (`atEnd`), and it does what turning past the end does today (`navigatePastEnd`), so progress and the next issue work as before. A drag that only previews the last page never shows it.
5. **Strip and Pages.** `ReaderPageStrip` with one `LoopPageTile` per spread, pages in their own shapes, 66 high, 1 apart, the label "2–3". `ReaderPagesPanel` with every page by itself, all pages in sight ringed, right to left turned. The loading of previews
   (`ComicPreviewState`, the prefetch window, the retry, `awaitReaderBestEffortWorkAllowed`) stays as it is; a picture that arrives fades in once (`AppMotion.effects`), a tile never jumps when it does more than its width needs. Identifiers stay:
   `comic-page-preview-strip`, `reader-page-preview-<n>`, `comic-pages-panel`, `comic-pages-panel-close`, `comic-pages-current`.
6. **Settings.** `ReaderPanel` at 61 % of the height with `ReaderSettingsHeader`, `ReaderSettingsTabs` (Reading, Display). Reading: Layout (Paged, Scroll), Direction, Pages (the three pictures of `LoopPageLayoutChoices`, or `ReaderDiagramOption` if that is nearer to
   Android). Display: Fit, Page turn (`ReaderIconOption`), Hide page numbers as a switch row like EPUB's. In Scroll, Pages, Fit and Page turn are gone, with the Kotlin's two hints in their places; Direction stays. Identifier `comics-preferences-sheet`, its × or Done
   `comics-preferences-sheet-close`. Words exactly as on Android.
7. **The live copy.** While the settings are open the page becomes a small live copy above the sheet (portrait) or beside the panel (landscape): `readerSettingsPreview` around the reading surface, with `page` = the size the page or spread really has on the screen
   (paged: from its image and Fit; Scroll: the window), so that every choice shows at once and the copy glides to its new size. The surface isn't laid out anew, no position is saved by it, and page numbers hide meanwhile. Closing brings it back.
8. **Zoomed in.** `ReaderZoomPill` in `ReaderZoomPillPlace` while the page in sight is zoomed, dark like the bars, in place of the page number. The viewport now lives inside the page's view: bring what the pill needs (window, reset) up to
   `ComicsReaderScreenState` for the settled page only, without making the reader redraw on every frame of a pan or pinch. "Whole page" is `animateReset`: scale and pan come back together. Turning the page or changing the mode ends it. Not in Scroll, unless
   Scroll can be zoomed on the iPhone today: then follow what the zoom there does.
9. **Leave out.** Nothing that decides where a book is saved, what is preferred or how a page turns may change. The left-edge swipe still leaves the book. Status bar, safe areas and the Dynamic Island as today.

Then remove what nothing uses any more in `FeatureReaderComics` (the old thumbnail items, layout enums, label helpers that only tests keep alive). Leave the old bars in `FeatureReaderCore`: brief 3 may still use them.

**Before you finish:** `lockf -k /tmp/yabai-heavy.lock scripts/kit-test.sh --filter 'FeatureReaderComicsTests|FeatureReaderCoreTests|YabaiUITests'`. Tests: the dock position in both directions and for spreads, titles, the settings in Paged and Scroll, the picker's ringed pages,
the pill's appearance and its reset, Finish only at the end. No literal numbers, raw buttons or SF Symbols in the feature; never raise a baseline. A test with waits can fail on a busy Mac: run it again with `--no-parallel` before you call it a fault. iOS-only code can't
be compiled here: read it twice.

**Report** in `reviews/loop-comics-pdf-2-swift.md`, short: what you built by file, what differs from Android and why, questions, what only a simulator can show, UI tests in `YabaiUITests` whose words or identifiers no longer fit (change them so that they compile and
match), the commands and their last lines. Keep paths of this Mac and names of work services out of it: the repository is public.
