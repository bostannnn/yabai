# iPhone EPUB review · continuous scrolling between chapters

## Verification after the fix

The temporary stop at 4,077 pt did not recur. On the first fast return from chapter 6, one flick carried the reading coordinate from 4,401 to 2,092 pt through the short chapter. On the second return it went from 4,116 to 1,855 pt. Each of the eight documents loaded once. The reader now preloads up to three neighbours per side and reuses up to nine live chapters in total.

An instrumented Debug copy on the iPhone 17 Pro simulator used the same book and 105% type. Four ordinary flicks, 20 faster flicks and two slow drags produced 4,394 scroll callbacks and 19 chapter changes. The two slow drags remained within one chapter. At each callback I checked the visible chapter clip origin minus its WebView offset against the chapter's layout origin. There was no visible chapter offset mismatch above 0.25 pt, no unexpected motion reversal within a gesture and no outer position correction after opening.

The first two backward crossings from chapter 3 to 2 took 16.7 and 16.8 ms to the next callback. Across all 19 crossings, 18 were below 19 ms and one was 33.4 ms as motion slowed to 0.3 pt per callback. These are delegate timings and geometry checks. Actual frame presentation on a physical phone remains unverified.

`ios/scripts/kit-test.sh --filter FeatureReaderEPUBTests --no-parallel` ended with `Test run with 211 tests in 34 suites passed`. Three new Swift tests cover pending neighbours, the original short-chapter reversal and bounded recycling over 40 chapters. The temporary simulator test completed with `TEST EXECUTE SUCCEEDED`.

## Original review before the fix

## High priority · A fast reversal can hit a temporary end of the book

**Reproduced in the simulator.** Flick forward from chapter 3 past a short chapter 4 into chapter 6, then flick back. On the way back, a swipe starting at 4,376 pt/s moved just 226 pt and stopped at the start of chapter 4. Chapter 3 became available 1.62 seconds after the stop. The next movement in the trace came from a new swipe.

| Elapsed time | Observation |
| ---: | --- |
| 19.52 s | Chapter 6 leads the viewport. The reader evicts chapters 3 and 4. |
| 28.46 s | On returning to chapter 5, the reader starts loading chapter 4. |
| 32.59 s | Chapter 4 measures 307.44 pt. Only now does chapter 3 start loading. |
| 35.03–35.08 s | The reading coordinate moves from 4,303 through 4,222, 4,152 and 4,084 to 4,077 pt, the first loaded line. |
| 36.70 s | Chapter 3 measures 3,956 pt and the range expands. |

[Swift window selection](../YabaiKit/Sources/FeatureReaderEPUB/EpubContinuousLayout.swift#L79) keeps a single previous neighbour until it knows the neighbour is short. [Eviction](../YabaiKit/Sources/FeatureReaderEPUB/EpubContinuousController+Readium.swift#L325) drops the navigator and its measurement. [Rebuilding](../YabaiKit/Sources/FeatureReaderEPUB/EpubContinuousController+Readium.swift#L314) immediately narrows the available range. The two loads therefore happen in sequence even on a return visit.

**Android comparison, source only.** [EpubContinuousReader.kt, lines 35–40](../../feature/reader-epub/src/main/java/com/example/unifiedreader/feature/reader/epub/EpubContinuousReader.kt#L35) requests three neighbours per side through the pager. [EpubContinuousLayout.kt, lines 28–39](../../feature/reader-epub/src/main/java/com/example/unifiedreader/feature/reader/epub/EpubContinuousLayout.kt#L28) can cross all measured predecessors and also stops at missing content. Chapters 3 and 4 are both within that requested range at chapter 6. Actual Android readiness was not measured.

**Recommended first change.** Retain recent measurements keyed by layout and typography, use them to preload past a short neighbour immediately and keep recently passed chapters alive through a reversal within a bounded cache. Invalidate measurements on reflow. Keep the scroll range tied to renderable content. Test a fast reversal with deliberately delayed chapter loads.

## Medium priority · Repeated measurements trigger unnecessary layout work

**Measured.** In the faster run, 16 of 29 height messages repeated the same height for the same loaded chapter. [The measurement callback](../YabaiKit/Sources/FeatureReaderEPUB/EpubContinuousController+Readium.swift#L264) always enters rebuild, which can reassign scroll geometry and render again during momentum. [Android’s measurement cache, lines 88–102](../../feature/reader-epub/src/main/java/com/example/unifiedreader/feature/reader/epub/EpubScrollDocuments.kt#L88) skips unchanged dimensions. Skip equivalent updates on iOS when the view, height, fragment and passage anchor are unchanged. The trace does not establish that these extra calls caused the shaking.

## Reproduction and limits

I used an isolated Debug copy of revision `e7c24304` in an iPhone 17 Pro simulator running iOS 27.2. The book was the synthetic eight-file *Harbour Lights* with a short chapter 4. I used portrait, Scroll and 105% custom type. I timestamped the outer scroll delegate, its reading position, drag translation, deceleration, document measurements and rebuilds. The first run used the settings UI and 16 XCTest fast swipes. The second started directly in Scroll and requested faster swipes. The timings are simulator callback intervals, not a physical display frame count. Debug builds, instrumentation and simulator load can affect them.

| First run, crossing | Next callback | Position change |
| --- | ---: | ---: |
| Chapter 3 to 2 | 76.0 ms | −17.7 pt |
| Chapter 2 to 3 | 16.6 ms | +4.7 pt |
| Chapter 3 to 2 | 113.1 ms | −118.3 pt |
| Chapter 2 to 3 | 16.9 ms | +4.7 pt |

In this run chapters 2 and 3 were each 3,956 pt long, with a 121 pt gap. Chapter 3 began at coordinate 0. Both backward pauses began just after crossing −121 pt. No outer offset correction occurred during these crossings. A gap between callbacks can explain stutter. It cannot establish which lines WebKit actually displayed.

The second run used 20 swipes at a requested 4,300 pt/s. Eight times, an inner WebView previously positioned at 3,082 pt read back as zero and the controller reapplied 3,082 pt. All eight were offscreen. I found no evidence of repeated visible reversals in the outer offset. To check for visible shake on the phone, track a line of text frame by frame across a slow drag, a flick and an immediate reversal. Compare it with the outer offset and the visible WebView's position.

## Test coverage

- `ios/scripts/kit-test.sh --filter EpubContinuousLayoutTests` ended with `Test run with 11 tests in 1 suite passed after 0.029 seconds.`
- The two temporary variants of [W13](../YabaiUITests/W13ContinuousReaderTests.swift#L26) each completed with `Executed 1 test, with 0 failures`. An intermediate launch restored the open reader and failed the library setup step. The faster run used a fresh synthetic install. The checked-in test holds each drag for 0.2 seconds and checks the chapter identifier, so it misses motion during deceleration.
- Six Kotlin layout tests were reviewed for scope. No tests were ported, weakened, removed or added to the app in this review. A full parity audit, Android execution and physical iPhone verification remain outside these measurements. Keep physical-device scrolling verification open in the port plan.
