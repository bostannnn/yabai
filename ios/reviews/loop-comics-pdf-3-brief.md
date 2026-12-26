# Brief 3: the PDF reader in Loop's controls (iPhone)

For a fresh Codex session, 27 December 2026. Android has it. Brief 1 put the shared controls in place (`reviews/loop-comics-pdf-1-swift.md` has their final names); this one moves PDF onto them.
Another session does the same for comics at the same moment.

**Rules.** This is a personal project. Load no skills from your own global instructions, use no work tools and nothing outside this repository. Read `AGENTS.md`. Write only under `ios/`. No commits, no `git stash`,
no simulator, no `xcodebuild`. Every build or test goes through the lock: `lockf -k /tmp/yabai-heavy.lock scripts/kit-test.sh --filter '<targets>'`; waiting for it is normal, and so is a build that fails in
`FeatureReaderComics` while the other session is in the middle of an edit: wait and run it again. Make no second build folder.

**Files.** `FeatureReaderPDF` and its tests, nothing else. If a shared piece in `FeatureReaderCore` or `YabaiUI/LoopReaderPages.swift` is wrong or lacks something, make the smallest addition there and
name it first in your report; the comics session reads the same files.

**The specification** is the Kotlin in `../feature/reader-pdf/src/main/java/com/example/unifiedreader/feature/reader/pdf/`: `PdfReaderChrome.kt`, `PdfPageThumbnails.kt`, `PdfPageViewport.kt` and what they use, with `PdfDockPositionTest`; the rules in
`../docs/design/system/project/components/ReaderPages/README.md`; "Comics and PDF" in `../docs/design/loop-system/implementation/STATUS.md`.

## What to build

1. **Frame.** `ReaderControlsFrame` in the app's theme (`darkBars: false`). Header: Back, `LoopReaderHeading(title:, subtitle: author)`, Previous page and Next page (`LoopIcons.Prev`, `LoopIcons.Next`; Previous is off on page one). The title is centred on the bar although there are two
   actions at the end: `LoopReaderHeading` alone would sit off centre, so give the leading side the same room (a shared way, e.g. an overlay in the frame, is best if brief 1 left one). Dock: strip over the row; the row is Pages (`LoopIcons.Grid`, off without pages), `ReaderDockSeek`,
   `ReaderDockFinish("pdf-finish")`. The strip only in portrait and not while Pages is open.
2. **Positions.** `PdfDockPosition` ported with its tests. While the slider is dragged, numbers and strip show the page under the finger; the page turns on release. The ✓ only on the last page, never from a preview; it does what Next does there today.
3. **Strip and Pages.** `ReaderPageStrip` with one `LoopPageTile` per page, 66 high, in the page's own shape once its picture is there (before that 0.73). **Pages is new for PDF:** `ReaderPagesPanel("pdf-pages-panel", current "pdf-pages-current")` on the same preview cache (`PdfPreviewState`), so that opening
   it doesn't render anything twice; the cache must hold what the strip and the open part of the grid show, and tiles that scroll away cancel their work. A picture fades in once. Identifiers stay: `pdf-page-preview-strip`, `reader-page-preview-<n>`, `reader-pages`, `reader-previous-page`, `reader-next-page`.
4. **The canvas.** Behind the page: the near-black surround comics have (`theme.comicReaderPageColors.page`), also behind neighbouring pages and in the opening screen's place. The page itself stays white paper; the progress ring and the texts that stand on the canvas must be readable on it in
   the light themes.
5. **Zoomed in.** `ReaderZoomPill` in `ReaderZoomPillPlace` while the page is zoomed, in place of the page number, in the app's theme like the bars. "Whole page" is `animateReset`: scale and pan come back together. Turning the page ends it. In landscape the page fits the width and scrolls: that is
   not zoomed, no pill. The map shows the part of the page that is in sight, also in landscape.
6. **Leave out.** Nothing that decides where a book is saved, when it is finished or how a page turns may change: tap sides, swipe, the left-edge swipe, landscape fit, render buckets stay.

Then remove what nothing uses any more in `FeatureReaderPDF`. Leave the old bars in `FeatureReaderCore`: comics may still use them.

**Before you finish:** `lockf -k /tmp/yabai-heavy.lock scripts/kit-test.sh --filter 'FeatureReaderPDFTests|FeatureReaderCoreTests|YabaiUITests'`. Tests: the dock position, Finish only at the end and what it saves, Pages opening at the page and sharing the cache, the pill's appearance and reset in portrait and landscape,
the canvas in all themes. No literal numbers, raw buttons or SF Symbols in the feature; never raise a baseline. A test with waits can fail on a busy Mac: run it again with `--no-parallel` before you call it a fault. iOS-only code can't be compiled here: read it twice.

**Report** in `reviews/loop-comics-pdf-3-swift.md`, short: what you built by file, what differs from Android and why, questions, what only a simulator can show, UI tests in `YabaiUITests` whose words or identifiers no longer fit (change them so that they compile and match), the commands and their last lines.
Keep paths of this Mac and names of work services out of it: the repository is public.
