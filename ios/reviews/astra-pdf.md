# PDF reliability review

Reviewed the integrated iOS reader against Android `PdfReaderEntry.kt`, `PdfReaderChrome.kt`, `PdfReaderFactory.kt`, `PdfZoomLayoutTest.kt`, the iPhone layout decisions and the reader parity checklist. All changes are in `FeatureReaderPDF`, `FeatureReaderPDFTests` and this report. The existing portrait measurement and accessibility changes were retained.

## Fixes

1. **Finished books could reopen at the end.** On a three-page PDF, Next from page three saved a finished snapshot. Background, close or disposal could immediately save the same page as unfinished. Android `PdfReaderEntry.kt` lines 248–266, 283–286 and 310–324 have the same ordering in source. Swift `PdfReaderScreenState.swift` lines 176–211 now preserves the explicit finish until the user actually changes pages. This deliberately departs from the Android exit write and follows the parity requirement that a finished PDF reopens at page one. Moving back to page two starts saving normally again.

2. **Interrupted page turns could leave the pager between pages.** Touching the page again before the scheduled release ran cancelled the task with a drag still active. Swift `PdfReaderTouchController.swift` lines 35–49 and 109–124 now return an interrupted turn to its settled page synchronously. Resizing discards a live drag and delayed tap in obsolete coordinates. An already released turn can settle once at the new width. A quick forward and back in landscape reuses the visible bitmap at the page top, even if SwiftUI coalesces both changes. Android keys input by viewport size in `PdfReaderEntry.kt` lines 424–442. Landscape scrolling and swipe navigation are iPhone additions.

3. **Retry could mix two versions of the same file.** The URL, page count, page index and requested resolution can all repeat after replacing a file. The previous image could also suppress the new first-page error. `PdfReaderScreenState.swift` lines 82–117, `PdfReaderEntry+Views.swift` lines 40–41, 111–115 and `PdfReaderChrome+Views.swift` lines 50 and 81 now key inspection, raster and thumbnail work by a document revision. The screen clears old image and opening state on replacement. Compare Android `PdfReaderEntry.kt` lines 118–130 and 167–203.

4. **Rapid turns could overlap expensive draws.** Cancellation cannot interrupt a Quartz draw after it starts. `PdfReaderEntry.swift` lines 80–140 puts synchronous PDFKit work on two actors, one for full pages and one for previews, with a cancellation check before each queued draw. Each call retains its own PDF objects inside an autorelease pool. Requests exceeding 4096 pixels fail before opening the file. The largest square RGBA output is 64 MiB per full raster, excluding PDF decoding, retained images and framework overhead. `PdfReaderScreenState.swift` lines 230–238 drops outdated zoom requests. `PdfReaderChrome.swift` lines 60–69 and both preview views clear disappearing cells so their state need not retain images evicted from the 64-entry cache. Android references are `PdfReaderEntry.kt` lines 409–417, 598–644 and 798–801 and `PdfReaderChrome.kt` lines 146–152 and 203–211.

## Evidence and limits

The three Android unit tests remain faithfully ported with zero omissions or weakened cases. `PdfReliabilityTests.swift` adds nine tests covering both completion paths, live and released swipes across rotation, immediate interruption, rapid landscape return, same-URL retry, obsolete zoom requests and raster admission. The last case checks worker identity, skipped draws on cancellation and the size ceiling. This measures a concurrency bound. There is no measured device memory or speed result. The existing `PdfPortraitOpenTests` covers geometry before the first bitmap, page taps and a rendered pixel.

Local checks from the assigned worktree passed with no diagnostics.

```sh
swiftc -frontend -parse ios/YabaiKit/Sources/FeatureReaderPDF/*.swift ios/YabaiKit/Tests/FeatureReaderPDFTests/*.swift
git diff --check -- ios/YabaiKit/Sources/FeatureReaderPDF ios/YabaiKit/Tests/FeatureReaderPDFTests
```

SwiftPM and Xcode testing run centrally. No new iOS-only API. No Android execution, simulator, device, memory profiling or live server sync in this review. The port plan should record the intentional completion difference and retain phone verification for portrait, rotation and sustained page turns on an image-heavy file. Check peak memory and the foreground delay while scrolling the thumbnail strip, then finish, close and reopen a disposable book.
