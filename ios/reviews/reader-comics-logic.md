# Slice 14 review — FeatureReaderComics logic

Reviewed against the current Kotlin sources on 2026-12-09. **One P2 finding and two P3 test-parity findings; no P1 finding.** The unmodified Swift suite passes, but the claim that all 130 Kotlin tests are faithful is too strong: **123 faithful, 7 weakened, 0 missing** under a strict assertion-and-timing comparison.

Paths below use these roots:

- **K**: `../feature/reader-comics/src/main/java/com/example/unifiedreader/feature/reader/comics/`, relative to `ios/`.
- **KT**: `../feature/reader-comics/src/test/java/com/example/unifiedreader/feature/reader/comics/`.
- **S**: `YabaiKit/Sources/FeatureReaderComics/`.
- **ST**: `YabaiKit/Tests/FeatureReaderComicsTests/`.

Kotlin results below are derived from the cited source and existing assertions. Kotlin/Android was not executed. Every finding was checked with an executed Swift scratch test; those tests were subsequently deleted.

## Findings

### P2 — Completed load-accounting entries survive pruning and clear

- **Swift:** `S/ComicPageCurlCompositeCache.swift:42`, `:110–111`, `:48–55`, `:185–188`.
- **Kotlin:** `K/ComicPageCurlCompositeCache.kt:26–30`, `:35–42`, `:222–229`.
- **Input:** One cache, a 40-page comic in single-page mode, 120 × 180 canvas, FitPage, successful 24 × 36 page images. Await `prewarm` at each settled spread from 0 through 39, then call `clear()` after all loads finish.
- **Kotlin result:** Old composite keys and unlocked load mutexes are removed by `retainOnly`; `clear()` removes the remaining composites and every unlocked load mutex. There is no separate retained history of completed requests.
- **Swift result:** The image cache remains within five entries and becomes empty after `clear()`. The `loads` dictionary also becomes empty, but `activeLoads` still contains **40 keys with zero counts**. The deferred decrement never removes an entry, and neither pruning nor clearing touches that dictionary. Each key retains its spread ID, page IDs, canvas size and fit mode. Storage therefore grows with every distinct requested key for the cache's lifetime, even after clearing.
- **Verification: ran.** Scratch `retainedLoadAccounting` used the actual cache and page source, checked the five-image bound during navigation, and inspected the private accounting dictionaries with `Mirror` after clearing. Output: `composites=0, locks=0, retained activeLoads keys=40`.
- **Required correction:** Remove a counter entry once its last active/queued caller exits, while preserving the existing protection for genuinely active callers. This is a bookkeeping-retention defect, not evidence that decoded images remain resident or that a 40-page book exhausts memory.

### P3 — Five tests lose Kotlin's exactly-one-result assertion

Kotlin's `single()` rejects both empty and multi-element results. The corresponding Swift tests select the first element without checking the count.

| Test | Kotlin location | Swift location |
|---|---|---|
| `layout uses segment crop window for fit page sizing` | `KT/ComicSpreadRasterizerTest.kt:32` | `ST/ComicSpreadRasterizerTest.swift:23` |
| `layout keeps fit width overflow centered inside page bounds` | `KT/ComicSpreadRasterizerTest.kt:54` | `ST/ComicSpreadRasterizerTest.swift:39` |
| `layout uses fit height sizing inside page bounds` | `KT/ComicSpreadRasterizerTest.kt:76` | `ST/ComicSpreadRasterizerTest.swift:55` |
| `on demand turn shares in flight prewarm instead of rasterizing twice` | `KT/ComicPageCurlCompositeCacheTest.kt:102` | `ST/ComicPageCurlCompositeCacheTest.swift:54` |
| `clearing during a load prevents stale images returning to cache` | `KT/ComicPageCurlCompositeCacheTest.kt:120` | `ST/ComicPageCurlCompositeCacheTest.swift:77` |

- **Input:** The existing tests' single-page inputs. To probe assertion strength, duplicate the returned placement/spread in a scratch-local copy, preserving its original first element. Production source was not modified.
- **Kotlin result:** The `single()` check rejects this two-element result before the remaining assertions.
- **Swift result:** All three raster tests' remaining placement assertions still pass against `.first!`; both cache tests' `[0]` setup accepts the duplicate spread list and selects the same spread. Thus these tests no longer detect an extra placement or spread.
- **Verification: ran.** Scratch `lostCardinality` executed all three original raster input/expected-result combinations, demonstrated that the remaining assertions accept duplicated output, and checked a throwing equivalent of Kotlin `single()`. It also demonstrated the two cache setup expressions accepting the duplicate output. This is a mutation probe of test strength, **not a claim that the current implementation returns duplicates**.
- **Required correction:** Retain the count-equals-one assertion before extracting each production result. The separate `samplePages(count: 1).single()` → `.first!` change in `ComicsReaderInteractionTest` only selects a fixed test fixture; it does not weaken an assertion on production output and is not included in this count.

### P3 — Two adapter tests replace immediate checks with eventual checks

| Test | Kotlin location | Swift location |
|---|---|---|
| `preferences hydration waits for session and inherited preference stores` | `KT/ComicsReaderSessionAdapterTest.kt:35–52` | `ST/ComicsReaderSessionAdapterTest.swift:13–31` |
| `async flush request uses adapter scope` | `KT/ComicsReaderSessionAdapterTest.kt:282–295` | `ST/ComicsReaderSessionAdapterTest.swift:224–238` |

- **Relevant implementation:** `K/ComicsReaderSessionAdapter.kt:35–45`, `:118–122`; `S/ComicsReaderSessionAdapter.swift:38–44`, `:86–88`. Swift's initial synchronous projection at `:24–27` is present; this finding concerns subsequent delivery and launch timing.
- **Input:** The existing hydration test starts with session/mode hydrated and direction unhydrated, calls `setHydrated(true)`, then reads the adapter. The flush test requests a flush on a fresh adapter, then reads the call count. Kotlin uses `Dispatchers.Unconfined` for both tests.
- **Kotlin result asserted:** Hydration is already `true` and the flush count is already `1` at the immediately following statement, with no suspension between mutation/request and assertion.
- **Swift result:** The port inserts `eventually` before each assertion. In a 20-iteration scratch run using those inputs, the immediate hydration read was still `false` **19/20** times and the immediate flush count was still `0` **20/20** times. All iterations subsequently reached the expected values. The polling helper permits up to five seconds.
- **Verification: ran.** Scratch `immediateTiming`; the observed frequencies describe this run, not a deterministic scheduling guarantee.
- **Required correction:** Explicitly account for these two tests as timing adaptations, or preserve/test the original timing contract if it is required. They are counted as weakened in this strict audit because the assertion point changed. This does **not** by itself establish a reader-visible bug or require replacing the decided `TaskScope` mapping. The coder report currently says no tests were weakened and should distinguish these adaptations.

## Test-by-test accounting

All 130 Kotlin `@Test` declarations have corresponding Swift tests with identical display names and ordering in the matching files. Inputs, expected values, branches exercised, helper assertions and tolerances were compared. The seven exceptions are individually named above; all other cases are counted as faithful. No test is disabled or missing.

| Kotlin / Swift test basename | Kotlin | Faithful | Weakened | Missing |
|---|---:|---:|---:|---:|
| ComicPageCurlAvailabilityTest | 5 | 5 | 0 | 0 |
| ComicPageCurlCompositeCacheTest | 5 | 3 | 2 | 0 |
| ComicPageCurlPagerGestureTest | 6 | 6 | 0 | 0 |
| ComicPageCurlSheetGeometryTest | 13 | 13 | 0 | 0 |
| ComicPageImageDecodersTest | 7 | 7 | 0 | 0 |
| ComicPageNumbersTest | 3 | 3 | 0 | 0 |
| ComicPagePrefetchWindowTest | 4 | 4 | 0 | 0 |
| ComicPageViewportStateTest | 9 | 9 | 0 | 0 |
| ComicReaderDisplayTitleTest | 6 | 6 | 0 | 0 |
| ComicReaderLaunchPolicyTest | 5 | 5 | 0 | 0 |
| ComicReaderProgressOrientationTest | 2 | 2 | 0 | 0 |
| ComicSpreadPreparationTest | 1 | 1 | 0 | 0 |
| ComicSpreadRasterizerTest | 7 | 4 | 3 | 0 |
| ComicsReaderChromeLabelsTest | 1 | 1 | 0 | 0 |
| ComicsReaderInteractionTest | 24 | 24 | 0 | 0 |
| ComicsReaderPreferencesLabelsTest | 3 | 3 | 0 | 0 |
| ComicsReaderSessionAdapterTest | 10 | 8 | 2 | 0 |
| ComicsReaderSessionCodecTest | 5 | 5 | 0 | 0 |
| ComicsReaderStateTest | 14 | 14 | 0 | 0 |
| **Total** | **130** | **123** | **7** | **0** |

The original coder brief's 135 is not the count in this checkout. The five Android instrumentation test files under `src/androidTest` are outside the requested 130-test `src/test` inventory.

Native image creation/pixel inspection and shader-supported booleans are the decided platform substitutions, not weakened tests. Comparing the cached `CGImage` by identity is appropriate for the decided Swift composite value type. The cancellation cache test adds an explicit cancellation-error assertion. The tests' shared assertion helpers perform actual Swift Testing assertions with the original Float tolerances.

All **18 added tests** are in `AddedComicsParityTests.swift`, and every display name starts with `added:`. They cover the requested EXIF bounds, sampled sizes, garbage decoding, preview JPEG, four cache budgets, RTL raster pixels, preview-store operations/trimming, adapter initial/update flows, saved forms and rounding/labels, plus image orientation, stitched edges, metadata degradation and gesture callbacks. They are not included among the 130 Kotlin ports. The added flow test's loop waiting for FitWidth is not proof of every intermediate emission being preserved.

## Coverage and remaining uncertainty

Compared the 37 Swift source files with the logic declarations across all 41 Kotlin files. No additional unaccounted non-composable logic declaration was identified. Checked the coder's destination table against the declarations: the four Kotlin files with no Swift file (`ComicsPagedReaderSurface`, `ComicsReaderFactory`, `ContinuousComicPageItem`, `RememberComicsReaderState`) are screen/factory/remember work explicitly left to line 50. The other deferred declarations are Compose bindings, drawing helpers or screen-owned lifecycle state. In particular, metadata retry calculations and constants are ported; the `LaunchedEffect` that schedules retries remains line 50 as documented.

The comparison covered spread construction/order/labels/lookup, metadata planning and fallback, curl geometry and start policy, terminal swipes and taps, gesture callbacks, viewport layout and saved offsets, reader state and saver slots, launch/restore/completion policies, titles and page numbers, prefetch ordering, session keys/parsing/writes, composite loading/pruning/cancellation, ImageIO sample selection, raster layout/clip/fill and preview persistence. No other concrete realistic-input mismatch was established.

Additional executed scratch probes passed for:

- A cancelled metadata request reporting `URLError(.cancelled)`: cancellation is rethrown, and image fallback is not called.
- Cancellation of a queued composite caller while its owner is loading: the waiter cancels, the owner succeeds, and the source is called once.
- The comics viewport's injected clock: zoom reaches 2× and fling requests the supplied clock. The shared core's documented first-frame fling behavior is retained; no attempt was made to change it.

The package remains in Swift 6 language mode. The production-source review found no force unwrap, `try!`, `fatalError`, precondition, unchecked Sendable conformance or detached task. Array accesses examined have preceding bounds/count checks or indices derived from the same collection. Ordered observable outputs use arrays or `ModelStringMap`/`ModelStringSet`; set uses for membership or immediately sorted labels do not lose an observable Kotlin insertion order. Geometry and zoom operations retain Float arithmetic; the Double calculations in sample sizing and equal-height composite sizing correspond to Kotlin's Double calculations.

The adapter synchronously seeds its eager projections. Its continuation yield occurs under the `last` mutex, but its termination handler does not acquire that mutex; it cancels the scoped collection task. No prohibited reentrant lock acquisition was established. This was source inspection, not an exhaustive cancellation/deadlock stress proof.

`YabaiKit/Package.swift` adds only the requested product/target/test target, with `DataRepository` used for `AsyncMutex`. The only core change is `readerFloatOrNull` becoming public at `YabaiKit/Sources/FeatureReaderCore/ReaderSessionStore.swift:96`; its body is unchanged. The decided CGImage, ImageIO, 512 MiB, CoreGraphics, Observable/MainActor, TaskScope, AsyncMutex and OSSignposter mappings are present.

Not checked or not proven:

- No Kotlin runtime execution or independent JSON fixture oracle; Android SDK/Java setup was not attempted.
- No simulator/device build, physical gesture behavior, visual screen parity, Instruments memory profiling or signpost inspection. No new iOS-only API was introduced by this review.
- No exhaustive comparison of all Float-to-decimal outputs with Android/JVM. Stored keys and the provided ordinary formatting cases were checked; the coder's stated legacy formatting uncertainty remains.
- No broad file-permission/disk-failure matrix or exhaustive concurrent preview-writer test. Existing preview tests prove the normal write/read/overwrite/trim/clear paths.
- No full-package test run in this review; the requested filtered suite was run. Existing reader-core implementation was inspected where the wrapper delegates to it, but was not re-reviewed as a new slice.
- Composable bodies, effect scheduling, cache lifetime wiring and Android instrumentation behavior remain outside this logic review. The in-flight-sharing test on both platforms does not itself force the second caller to block before releasing the first; the extra queued-cancellation probe exercised that area without claiming an exhaustive interleaving proof.

## Commands and final output

Used `git status --short`, `git diff HEAD -- YabaiKit/Package.swift YabaiKit/Sources/FeatureReaderCore/ReaderSessionStore.swift`, scoped file reads/searches and a Python inventory comparing Kotlin test names with Swift display names. All 19 test files matched by name and count. `rg` is unavailable on this host; scoped Python/grep reads were used instead.

Ran the exact requested offline command three times: baseline, with six temporary review probes, and again after deleting the scratch file:

```text
scripts/kit-test.sh --disable-automatic-resolution --filter FeatureReaderComicsTests
```

Each run exited 0; no package fetch was allowed. Neither the baseline, scratch nor final log contains a compiler `warning:` or `error:`.

Scratch run:

```text
REVIEW cache after 40-page book and clear: composites=0, locks=0, retained activeLoads keys=40
REVIEW timing: immediate hydration still false 19/20; immediate flush still zero 20/20; all eventually reach Kotlin expected values
✔ Suite ReviewScratchTests passed after 0.203 seconds.
✔ Test run with 154 tests in 21 suites passed after 0.204 seconds.
```

Final run, with only the original tests present:

```text
✔ Suite ComicPageCurlCompositeCacheTest passed after 0.156 seconds.
✔ Test "added: adapter flows expose initial values before hydration and changes" passed after 0.157 seconds.
✔ Test "added: preview store writes reads overwrites touches removes tmp and clears" passed after 0.157 seconds.
✔ Suite AddedComicsParityTests passed after 0.158 seconds.
✔ Test run with 148 tests in 20 suites passed after 0.159 seconds.
```

SHA-256 comparison confirmed that sources, tests, package and coder report were unchanged after removing the scratch tests. The only permanent file created by this review is `reviews/reader-comics-logic.md`. No source, Android, signing, branch, plan or coder-report changes were made.

## Suggested IOS_PORT_PLAN.md status

Slice 14 logic reviewed; 148 Swift tests pass offline. Kotlin inventory is 130 tests: 123 faithful, five with lost cardinality checks and two with eventual rather than immediate assertions; none missing. Keep the slice awaiting the P2 cache-accounting cleanup and resolution/documentation of the seven test-parity differences. Line 50 screens and phone verification remain pending. The plan was not edited.
