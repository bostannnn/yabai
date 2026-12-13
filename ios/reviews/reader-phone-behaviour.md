# Slice 69 review — iPhone reader behaviour

The strip uses the reader's spreads. I could not reproduce a single portrait Auto tap going from 78 to 80. I did reproduce three other comic turn and position bugs already present in HEAD, plus a small gap in the new Back fallback. The first can save a book as finished.

## Findings

Page numbers below are one-based. Array indexes are zero-based. Swift source paths start at `YabaiKit/Sources/`. Kotlin comic references are under `feature/reader-comics/src/main/java/…/comics/`. I ran the Swift cases on macOS and read the Kotlin counterparts.

### P1 · Rotating to landscape can finish the book — ran, pre-existing

`FeatureReaderComics/ComicsPagedReaderSurface.swift:27–38,92–97`, `FeatureReaderCore/ReaderPagerState.swift:41–44,71–78`, `FeatureReaderComics/ComicsReaderScreenState.swift:152–166`.

Open page 150 of 202 in portrait Auto, load metadata, then rotate the same surface to landscape. Slide and Curl both jumped to page 202. The correct spread is index 75, pages 150–151. The actual spread was index 101, page 202 alone. Rotating back left it there. `finished` became true and the hydrated test progress store saved index 201 after the 250 ms debounce.

`configure` installs the new spreads, then shrinks the pager from 202 items to 102. Clamping index 149 fires `onSettled` synchronously, overwriting the resume anchor with 201 before line 34 reads it. Kotlin resolves the target from the resume position and skips an out-of-range settlement in `ComicsPagedReaderSurface.kt:37–63`. Both versions credit the last page when its spread settles (`ComicReaderCompletion.kt:9–26`).

**Fix.** Capture the logical position before changing the count. Apply the count and remapped target together, suppressing the intermediate settlement. Test the saved position and completion flag across rotation and switching from Single to Double late in a book.

### P1 · An in-flight tap curl lands on page 41 after rotation — ran, pre-existing

`FeatureReaderComics/ComicPageCurlPagerBox+Views.swift:40–52,57–78,82–92` and `ComicsPagedReaderSurface.swift:100–113`.

Start at 78–79 of 202 in landscape Auto. Tap the right zone and wait for the curl interaction to exist. Rotate to portrait before the animation finishes. Reconfiguration correctly placed the reader on 78. The tap then committed the old target index 40, which meant 80–81 in landscape and now means page 41. The new layout cancels drag jobs while the separate tap job survives. Kotlin also commits a captured spread index in `ComicPageCurlPagerBox.kt:87–92,121–135`. I did not establish Android's rotation lifecycle.

**Fix.** Invalidate pending tap preparation and animation when the spread mapping changes. Check the mapping again before committing, then either keep page 78 on cancellation or resolve the intended page in the new layout. Cover rotation while a tap is in flight separately from drags.

### P2 · Late metadata drops a right-zone tap — ran, pre-existing

`FeatureReaderComics/ComicsPagedReaderSurface.swift:48–50,68–69,138–148` and `ComicsReaderGestures+Views.swift:35–39,87–105`.

With page 78 visible in portrait Auto, tap at x = 400 of 440. Let planning metadata arrive 100 ms into the 300 ms tap delay, including a wide page 79. The configuration changed while all spread IDs, the current image size, fit and direction stayed the same. Rebinding cancelled the pending tap. Both Slide and Curl stayed on 78 after the delay with no pending work. Repeating the tap after metadata settled reached 79. Kotlin keys tap detection on the spread ID, container and image sizes, direction and fit (`ComicsReaderSpreadLayout.kt:194–206`, `ComicsReaderGestures.kt:39–60`).

**Fix.** Preserve the pending tap across metadata-only rebinds when those gesture inputs are unchanged. Keep cancelling it when the active page or gesture context changes.

### P3 · A short rightward edge swipe can fall between the two thresholds — ran the routing rules, read UIKit

`FeatureReaderCore/ReaderPopGestureGuard.swift:2–18,77–98` and `ReaderTouchSource.swift:46–52,120–124,145–150`. The iPhone rule is in `docs/design/system/project/layout.md:26`. Android delegates Back to the system.

Start at (12, 340) and release at (20, 346) after 50 ms. The 10 pt distance cancels the page stream even on release with no move. The displacement is predominantly rightward, but the fallback rejects it because x moved exactly 8 pt. With 9 pt across and 6 down it accepts. I confirmed cancellation in the router and both comic styles. If native Back declines, the first gesture has no app action. UIKit recognition itself was outside the test. HEAD checked movement only on move and had no fallback.

**Fix.** Use the same distance threshold for a predominantly rightward swipe in both decisions. Keep vertical movement distinct. Check short swipes on a phone, including a native transition that begins and is cancelled. The fallback waits for native failure, so an already recognized interactive pop that later cancels is a separate case.

## Other checks

- **Spread inputs and selection — ran and read.** `ComicsReaderEntry+Views.swift:50–74,101–112` builds one array from reader geometry, direction, mode, pages and metadata. `ComicsReaderChrome+Views.swift:17–22,33–38` passes it through. All 24 combinations of two orientations, two directions, two reader modes and Single/Double/Auto agreed, including cover and wide-page isolation. Continuous forces Single. The strip is omitted in landscape. `ComicPagePreviewStrip+Views.swift:47–59,68–70,90–91` reverses display order for RTL, selects by membership and taps the resume anchor. Kotlin uses the same membership and anchor, with local constraints and reverse layout (`ComicPagePreviewStrip.kt:100–156`, `ComicsReaderEntry.kt:385–415,494–505`, `ComicsReaderSpreadLayout.kt:457–517,592–613`). The phone decision intentionally replaces the strip's constraints.
- **Turn — ran.** From zero size through landscape with a positively detected stitched pair, then loaded metadata and portrait, both styles went 78 → 79 in a 202-page book. Stitched overlap changed from 1 to 0. Detection needs a pre-existing pair (`ComicStitchedSpreadDetection.swift:10–14`). It does not create one.
- **Dock work — read only.** HEAD rebuilt spreads inside the strip's geometry closure. That pass is gone. RTL reversal and reading the current page now occur directly in the strip body. Enumeration, target search, preview observation, loading and prefetch keys are unchanged. Portrait Auto now enumerates more individual items. I found no new timer or per-frame subscription. I did not measure SwiftUI invalidations.
- **Edge — ran and read.** The app's comic and EPUB routes use one inclusive 0–20 pt window rule. The live comic controller disables its local reservation (`ComicsPagedReaderSurface.swift:71–73`). An optional PDF-only local check still has a literal 20, disabled by default (`FeatureReaderPDF/PdfReaderTouchController.swift:31,49`). A drag from x = 40 turned back in Slide and Curl, including from the page's left half. A zoomed edge drag yielded without turning. EPUB selection stayed active with no curl request or move. Continuous comics use a vertical scroll view and taps toggle chrome, matching `ContinuousComicPageItem.kt:94` and `ContinuousComicPageItem.swift:33`. The guard orders native Back, fallback and scroll pans by failure requirements. These tests prove page routing only.
- **System overlays — ran state tests, read presentation.** `ReaderHost+Views.swift:105–123,141–154` requests both status bar and home indicator hidden for an open reader with hidden bars, visible with chrome, opening or failure. Standard supplies the host top bar. Immersive leaves chrome to the format. All three live factories already choose Immersive. The default preference now preserves a hidden report (`ImmersiveReaderOverlay+Views.swift:22–26,70–82`). EPUB settings and contents showed chrome, footnote and translation hid it (`EpubReaderScreenEffects.swift:78–82,137,176`). Comic panels live inside visible chrome. Panel opening removes the dock without changing the bar preference (`ReaderChrome.swift:197–216`). Android's immersive and leaving policy is in `feature/reader-core/…/ReaderHost.kt:134–160`. The original phone screenshot remains unexplained by the immersive flag alone.

## Tests and changes

Seven new Swift tests across `ComicPhoneTurnTest.swift` (2), `ReaderPhoneBehaviourTest.swift` (3) and `EpubPhoneEdgeTest.swift` (2). The gesture tests exercise the page controllers, predicates and a fake EPUB navigator. They never drive the UIKit pop recognizer or assert that the destination closed.

`FixRound1ComicsScreensTest.swift:163–187` replaces one Swift-only test that required the erroneous short-strip pairing. It keeps explicit expected arrays, labels, selected membership, resume anchor, selection and continuous Single, now for both orientations. No weakened or dropped test found. The test computes membership itself and does not inspect a rendered selection ring.

Kotlin inventory by `@Test` count is 133 unit + 30 instrumentation in comics, 52 core and 110 + 6 EPUB. No new Kotlin cases to port, none newly skipped. The direct Auto decision test checked was faithful (1 faithful, 0 weakened, 0 missing, all three inputs in `ComicsReaderInteractionTest.kt:354–378` and `ComicsReaderInteractionTest.swift:261–273`). I did not re-audit the historic ports of the other cases.

I compared `git diff HEAD`, the untracked slice files and `git show HEAD:…`. My only retained change is this report. I removed the three scratch files. The scratch tests asserted the observations above. Filtered runs with them passed with 297 comics, 119 core and 159 EPUB tests. After removal, all three commands exited 0.

```text
scripts/kit-test.sh --disable-automatic-resolution --filter FeatureReaderCoreTests
✔ Test run with 117 tests in 22 suites passed after 1.592 seconds.
scripts/kit-test.sh --disable-automatic-resolution --filter FeatureReaderEPUBTests
✔ Test run with 158 tests in 28 suites passed after 0.503 seconds.
scripts/kit-test.sh --disable-automatic-resolution --filter FeatureReaderComicsTests
✔ Test run with 291 tests in 42 suites passed after 0.614 seconds.
git diff HEAD --check
(no output)
```

## What I did not check

No full suite, simulator, device, real Goodbye, Eri archive, Android runtime, rendered thumbnails, Metal pixels or performance trace. Verify actual dismissal and cancellation with Readium pagination, selection handles, continuous scroll and zoom, including landscape safe areas. Verify clock, battery and home indicator with the reader bars, presented sheets and return to the library. macOS cannot establish UIKit gesture winners or final system appearance.

**Suggested plan update.** Keep line 69 pending phone verification. Record the shared strip fix and unconfirmed 78 → 80 skip separately from the reproduced rotation and late-metadata bugs. Track the short-swipe threshold gap and keep dock profiling on line 70.
