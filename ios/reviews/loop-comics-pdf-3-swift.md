# PDF reader on iPhone · Loop brief 3

**Shared change** — `FeatureReaderCore/ReaderZoomWindow.swift` makes the existing map calculation package-visible. PDF supplies the fitted paper size because its landscape pan bounds include two extra margins. No changes to the shared bars or kit.

## PDF files

- `PdfReaderChrome+Views.swift` and `PdfReaderChrome.swift` replace the old bars with the themed Loop frame, centred title and author, arrows, Pages, seek and Finish. Scrubbing moves the strip and labels. Release commits the page. Only the committed last page offers Finish, through the existing Next action.
- `PdfPageThumbnails.swift` shares a 64-page LRU and pending requests across the strip, grid and swipe neighbours. Each disappearing tile releases its request. Cached pictures skip the fade. The strip uses Loop's 66-point height and the page aspect once known.
- `PdfReaderEntry+Views.swift` and `PdfReaderScreenState.swift` handle panel visibility, the opening and page canvas, light status ink and the themed zoom pill. Whole page calls the same animated reset as VoiceOver. Turning ends zoom.

## Parity and checks

Covered `PdfReaderChrome.kt`, `PdfPageThumbnails.kt`, `PdfPageViewport.kt` and the overlay in `PdfReaderEntry.kt`. Kept the existing factory, session, position, PDFKit raster and bucket logic. The iPhone retains swipe turns, edge handling, padded fit and landscape fit-width scrolling at 1×. Two preview requests may run, with Quartz draws still serialized on the preview worker. The phone picker uses three columns. No new iOS-only API.

All 17 Android PDF cases are covered, none skipped. `PdfDockPositionTest`, `PdfPageThumbnailsTest`, `PdfReaderProgressTest` and `PdfZoomLayoutTest` include 14 new ports and three prior zoom tests. Additional checks cover Finish writes, the mounted picker, cancellation, portrait and landscape reset, and all 11 canvases in `PdfCanvasTest`. Updated `AddedPdfIntegrationTest`, `AddedPdfPhoneTest` and `PdfSliderTests` for the opaque surround, strip and adjustable action.

The PDF walks in `YabaiUITests` still use matching labels and IDs. Check real touches, VoiceOver after rotation, the picker transition, fades and pill clearance on the simulator. No simulator run or visual approval. No open design question.

**Port plan** — record the PDF Loop migration and retain the phone-specific navigation and landscape decisions. Device review remains open.

## Commands
- None run by the coder's last pass: the job was stopped while it waited for its turn. The five reader targets pass on the final code, 1,035 tests with the 9 known theme issues.
