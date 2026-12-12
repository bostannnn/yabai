# Slice 31 review — AppCore covers

**Fix before accepting.** Seven findings. I ran temporary AppCoreTests for each one. Android results come from the current Kotlin and the platform contracts. I also ran the URI reconstruction with OpenJDK 21. I did not run Android.

Kotlin paths use `A/` for `../app/src/main/java/com/example/unifiedreader/` and `C/` for `../source/core/src/main/java/com/example/unifiedreader/`. Swift paths start in `YabaiKit/Sources/`, with `AppCore/` implied for the slice files. Test files use the corresponding test directories.

## Findings

### 1. P1 — Ordinary PDF covers have large unintended white margins

**Ran `pdf`.** A 600×800 pt first page filled edge to edge with red produced a 900×1200 PNG. The first nonwhite pixel on the middle row was at x=150. At x=90 it was white. The page stayed at its original width inside the enlarged bitmap.

- Kotlin `A/DownloadedRemoteCoverCacheBackfillSideEffect.kt:231–242` passes null clip and matrix to [PdfRenderer.Page.render](https://developer.android.com/reference/android/graphics/pdf/PdfRenderer.Page#render(android.graphics.Bitmap,android.graphics.Rect,android.graphics.Matrix,int)). The page fills the 900×1200 destination, including x=90.
- Swift `DownloadedRemoteCoverCacheBackfillSideEffect.swift:165–176` enlarges the canvas but relies on the drawing transform alone for enlargement. This affects pages smaller than 1200 pt on the long edge, including common print sizes.

Apply the pixel scale explicitly before the natural-size page transform. See the existing approach in `FeatureReaderPDF/PdfReaderEntry.swift:104–110`. Keep the cover-specific Float truncation. The added test at `DownloadedRemoteCoverCacheBackfillSideEffectTest.swift:173–200` checks the corner and center, which stay white and black even at the wrong scale. Sample inside the expected artwork near its edge.

### 2. P2 — Catalog refresh blocks the main actor while clearing previously seen covers

**Ran `refreshCost`.** I looked up one Grid variant for each of 250, 500 and 1,000 distinct remote chapter IDs on a source with an empty cache. I timed only `refreshSourceAfterCatalogSync`, with no downloads. In a Mac debug run with a test provider it occupied the main thread for **137 ms, 377 ms and 1.28 s** respectively. Generation advanced once in each case. These are local observations, not device estimates.

- Kotlin `A/RemoteCoverController.kt:229–234,256–273` clears the source and advances generation once. Its registry also scans entries per item in `VisibleLibraryCoverRegistry.kt:74–80`. Removing a source-map key uses a linked hash map. No Android timing was measured.
- Swift `RemoteCoverController.swift:26,183–185,192–211` synchronously removes one ID at a time. Each call rescans the registry order twice and repeatedly constructs the UTF-16 key (`FeatureLibraryCovers/VisibleLibraryCoverRegistry.swift:52–55`). Each source-map deletion also scans two ordered arrays (`CoreModel/ModelStringCollections.swift:28–29,100–102`). The cost grows quadratically. Reset and successful bulk preload use this path too.

Batch registry removal and filter the ordered maps once, preserving surviving order and the request identity checks.

### 3. P2 — Even a warmed cache reads file metadata on the main thread

**Ran `lookup`.** I warmed a real repository, resolver and store with one nonempty original, disabled network access, cleared the visible entry, truncated the file and restored it. The two display lookups returned the file and then nil. An ensure call promoted the restored file. The driver's synchronous naming callback recorded `Thread.isMainThread == true` on all three calls. There is no executor change between that callback and the file checks.

- Kotlin `A/RemoteCoverController.kt:80–84,131–141,348–355` and `C/SourceCoverRepository.kt:34–50` also consult the cache synchronously and return those same results.
- Swift `RemoteCoverController.swift:60–76,92–109` calls `SourceCoverRepository.swift:54–64` on the main actor. `FeatureLibraryCovers/RemoteCoverCacheResolver.swift:23–42` reaches `PersistentRemoteCoverStore.swift:17–24,42–69`, which calls `fileExists` and `attributesOfItem` even for indexed hits. The background permit only covers the later recheck.

This violates `../ARCHITECTURE_RULES.md:107–114`. Keep synchronous registry publication on the main actor and separate in-memory hits from off-main disk validation. The immediate cold-file contract needs an explicit decision if no index is ready.

### 4. P2 — Cropped PDF covers include content outside the displayed page

**Ran `pdf` again with a crop.** I verified a 400×400 CropBox at (100,200) on 600×800 media, green inside the crop and red outside.

- Kotlin `A/DownloadedRemoteCoverCacheBackfillSideEffect.kt:229–239` uses the displayed page dimensions. [PDFium intersects CropBox with MediaBox](https://pdfium.googlesource.com/pdfium/+/fbe978d91f39b39fd0e5b44b1aaedbe621a4c938/core/fpdfapi/page/cpdf_page.cpp). The expected cover is 1200×1200 and green throughout.
- Swift `DownloadedRemoteCoverCacheBackfillSideEffect.swift:158–176` uses the media box for both size and transform. The PNG was 900×1200, red at 25% of the middle row and green at its center. Fixing enlargement alone would still expose the discarded margins.

Use the effective crop for geometry and drawing, including rotation, as in `FeatureReaderPDF/PdfReaderEntry.swift:87–110`.

### 5. P2 — A clear can expose a stale URI or be dropped after an offline preload

**Ran `sameTurnClear` and `offlineThenClear`.** These are consecutive calls on the UI thread without yielding. The comparison uses the app's actual [main-immediate ViewModel scope](https://developer.android.com/reference/kotlin/androidx/lifecycle/ViewModel#viewModelScope()) from `A/AppViewModel.kt:83,824–830,849–855`.

- With a persistent Grid hit, fallback disabled and deletion gated, Kotlin `A/AppCoverPreloadController.kt:98–114` enters `A/RemoteCoverController.kt:210–221` before returning. Generation is 1 and lookup returns null. Swift `AppCoverPreloadController.swift:64–81` queues the entire reset via `CoreCommon/TaskScope.swift:15–25`. The UI already said “Removing cover cache.” but generation was 0 and lookup still returned the old file. Generation reached 2 after deletion.
- With one offline EPUB, Kotlin `A/RemoteCoverPreloader.kt:91–98` returns without suspending. `A/AppCoverPreloadController.kt:148–160,187–201,233–239` finishes with “Preloaded 0 covers.” and the following clear is accepted. Swift `AppCoverPreloadController.swift:67,98–107,128–140` still showed “Preloading covers.” and rejected the clear. After draining, the message was “Preloaded 0 covers.” and generation stayed 0 instead of reaching 2.

Run the synchronous first part of the transition before returning. Keep the actual storage operations asynchronous.

### 6. P3 — PDF open errors disappear as missing covers

**Ran `locked` and `invalidPdf`.** The first input was a generated, password-protected one-page PDF verified encrypted and locked. The second was a truncated PDF ending inside its catalog object.

- Kotlin `A/DownloadedRemoteCoverCacheBackfillSideEffect.kt:110–119,225–253` propagates [PdfRenderer constructor failures](https://developer.android.com/reference/android/graphics/pdf/PdfRenderer), including a password error or an I/O failure. The finally block only recycles the bitmap.
- Swift `DownloadedRemoteCoverCacheBackfillSideEffect.swift:95,156–159` returned nil for the locked file and the full backfiller returned false for the truncated one. Callers lose the distinction between an open failure and no cover. Throw for an unreadable or locked document and preserve the separate zero-page result.

### 7. P3 — Valid bracketed query parameters prevent fallback URL versioning

**Ran `version` and a Java URI probe.** After one catalog refresh, with fallback enabled and no cached file, the input was `https://img.example/cover?size[width]=256&size[height]=384#front`.

- Kotlin `A/RemoteCoverController.kt:357–380` reconstructs a URL ending in `#front&coverv=1`. The Java probe produced that exact suffix.
- Swift `RemoteCoverController.swift:240–246` returned the input unchanged. The reused parser in `DataRepository/ServerBaseUrlValidation.swift:62–72` rejects raw brackets everywhere outside the host. Distinguish query brackets from invalid path brackets. Both probes correctly preserved `https://img.example/a[x]` unchanged.

The parser restriction predates this slice. Both current Android server adapters disable display fallback, limiting this finding to the shared fallback contract.

## Test fidelity

**28 of 28 faithful in their assertions, 0 weakened, 0 missing.** I compared all five Kotlin suites against the corresponding Swift files. Five are direct value tests and 23 use adapted mechanisms, including one direct call to a delegated helper. The 19 additional tests all assert behavior.

| Suite | Faithful | Added | Assertion check |
|---|---:|---:|---|
| RemoteCoverControllerTest | 15 | 0 | URLs, keys, counts, scroll boundaries, stale completion and both reset phases survive the change to gates, file URLs and scope draining. |
| RemoteCoverPreloaderTest | 4 | 2 | Counts, requested variants, failure details and thrown cancellation survive. Added mapping and shelf deduplication check exact messages. |
| AppCoverPreloadControllerTest | 2 | 3 | Both grouped issue titles, variant summaries, reasons and counts match verbatim. Added tests cover ordering, caps, cancellation, clearing and retry. |
| DownloadedRemoteCoverCacheBackfillSideEffectTest | 3 | 6 | Real temporary archives and JPEGs, regular-file and size checks, requested PDF URI, completion before reader release and deferred file creation all survive. |
| RemoteCoverCacheFileNameTest | 4 | 0 | Three direct tests. Kotlin lines 60–74 and Swift lines 31–37 retain duplicate assertions. The two wrapper calls use the exact delegate arguments from `GrimmoryCacheHelpers.kt:10–13`. The wrapper itself awaits line 41. |
| SourceCoverRepositoryTest | — | 4 | Real store, original and thumbnail, legacy hit, missing session, source guard, primary/backup order, saved address, failed download and clear. |
| AddedCoverCoordinationTest | — | 4 | Both four-permit peaks, duplicate request count, progress sequence, offline fallback, versioning, removal and repeated errors. |

One added test leaves a branch uncovered. `DownloadedRemoteCoverCacheBackfillSideEffectTest.swift:93–99,219–227` supplies both access entries but only one download provider. The unsupported item stops before the access lookup. **Ran `noAccessAndLock`** with a valid download provider and no access entry. Both support checks were true, backfill returned false and the renderer was never called, matching Kotlin lines 54–64,98–102,208–209 and Swift lines 53–61,89–92. With access present, a competing file installed under the storage lock survived the final recheck.

## Other checks and questions

- **Ran** `staleThenReplacement`, `retryWarmAndErrors`, `offlineAndQueue` and `multipleKeys`. A late response after refresh could neither publish nor remove its replacement. A tracked lookup received the pending URI change on scroll end. Two cover identities and three variants, each requested twice, made six calls with four admitted before release. An offline nonmatching persistent hit displayed without warming or fetching. An exact hit appearing before the permit recheck avoided download. Failed warm-up retried, success suppressed repeated errors, and a failed clear still advanced generation twice and allowed warming again.
- **Ran `afterPreload` — shared behavior to resolve before screen wiring.** An observer of an initially empty Grid lookup saw no change after successful bulk preload and another ensure. Generation stayed 0. A fresh lookup returned the file. Swift `AppCoverPreloadController.swift:135–140`, `RemoteCoverController.swift:192–195,208–210` and `FeatureLibraryCovers/VisibleLibraryCoverRegistry.swift:4–12,52–55,66–75` discard the observed entry without changing its resolved URI. Kotlin `A/AppCoverPreloadController.kt:187–199`, `A/RemoteCoverController.kt:256–273` and `VisibleLibraryCoverRegistry.kt:13–20,74–89` also remove entries without a generation tick. Will the screen re-read covers on preload completion? No screen-level failure was established.
- **Read and ran the existing cancellation test.** Both implementations leave the running cancellation message visible. Kotlin `SuspendCatching.kt` rethrows before `A/AppCoverPreloadController.kt:202–218` and Swift rethrows at `AppCoverPreloadController.swift:141–146`. The job is removed. This behavior matches Android.
- **Read** all eight specified Kotlin files and the two state aliases. Variant mapping, source defaults, grouping, title and reason rules, task ownership, format preference, reader waits, lock and atomic-write order, stored-session failover, warm-up and clearing are present. Controller and registry mutations share the main actor. No unsafe cross-actor mutation was identified.
- **Boundary check by diff and source inspection.** `Package.swift:87–88` adds only the two used production edges and the pinned ZIP product used by test archives. `DataLocal/LocalDocumentArchiveParsing.swift` changes only visibility for the two functions, metadata type, cover-name getter and required equality/hash witnesses. **One other target changed.** `DataRepository/ServerBaseUrlValidation.swift:44–52,105` exposes `RemoteURI`, its initializer, scheme getter, mutable fragment and renderer. These access-only changes are used by the controller and anticipated by the URI rule in AGENTS.md. No cache-name implementation changed. No concrete server or Stump references in the new AppCore sources.

## Verification and limits

Only `reviews/app-covers.md` remains from this review. I deleted `Slice31Review.swift` and `Slice31URIReview.java` from `YabaiKit/Tests/AppCoreTests/`. No production or existing test edits. I inspected `git status --short` and `git diff HEAD`, including separate reads of untracked files. `git diff --check` exited 0 with no output.

I used the existing package cache, file-only Git transport and disabled the optional SQLiteCustom submodule update. The only warning observed was the pinned ZIPFoundation manifest's deprecated watchOS v4 declaration. I ran `scripts/kit-test.sh --disable-automatic-resolution --filter Slice31Review` and repeated it with `--filter Slice31Additional`. These scratch filters deliberately checked the differences above.

```text
✘ Test run with 11 tests in 1 suite failed after 2.006 seconds with 12 issues.
✘ Test run with 3 tests in 1 suite failed after 0.019 seconds with 1 issue.
```

`scripts/kit-test.sh --disable-automatic-resolution --filter AppCoreTests` passed before the probes and again after cleanup.

```text
✔ Test addedCbzFirstNaturalImageAndCbrFallbackToZip() passed after 0.121 seconds.
✔ Suite DownloadedRemoteCoverCacheBackfillSideEffectTest passed after 0.123 seconds.
✔ Test run with 181 tests in 25 suites passed after 0.123 seconds.
```

`scripts/kit-test.sh --disable-automatic-resolution --filter DataLocalTests` stalled and was interrupted. The same command with `--no-parallel` completed.

```text
✔ Test "comic archive title strips cbz and cbr suffixes case insensitively" passed after 0.001 seconds.
✔ Suite LocalDocumentComicWriterTest passed after 0.001 seconds.
✔ Test run with 54 tests in 7 suites passed after 1.560 seconds.
```

`scripts/kit-test.sh --disable-automatic-resolution --filter FeatureLibraryCoversTests`

```text
✔ Test "Added: small source keeps its size and sampled large source fits its proportions" passed after 0.114 seconds.
✔ Suite LibraryCoverThumbnailGeneratorTest passed after 0.115 seconds.
✔ Test run with 32 tests in 6 suites passed after 0.115 seconds.
```

I did not run the full suite, Android, a simulator, a device, live servers, Thread Sanitizer or release profiling. The CBR case uses a ZIP under a CBR label. I did not exercise a native RAR in the backfiller, real credential renewal, crash recovery during atomic replacement or all scheduling interleavings.

**Suggested plan entry** — Line 31 reviewed, fixes and regression tests pending. Retain the 28 ported and 19 added tests. Recheck PDF display geometry and open errors, main-actor work, same-turn preload and clear behavior, and fallback URL versioning before marking complete. Resolve the preload observation question in screen wiring. No design-system change.
