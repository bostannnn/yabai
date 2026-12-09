# Slice 14 — FeatureReaderComics logic

## 1. Files created or changed

Implemented the comics reader logic in 37 Swift source files under `YabaiKit/Sources/FeatureReaderComics/`. The declaration table below is the source-file inventory. Created 19 corresponding Kotlin-test ports, `AddedComicsParityTests.swift`, and `TestSupport.swift` under `YabaiKit/Tests/FeatureReaderComicsTests/`.

Changed `YabaiKit/Package.swift` in exactly three places: library product, target, test target. Dependencies are `CoreModel`, `CoreCommon`, `FeatureReaderPreferences`, `FeatureReaderCore`, and `DataRepository`. The last is needed only for the existing cancellation-aware `AsyncMutex` used to deduplicate composite loads. No direct `YabaiUI` dependency or third-party dependency was added.

Changed `FeatureReaderCore/ReaderSessionStore.swift` only by making `readerFloatOrNull` public. Its implementation is unchanged; the session codec reuses its Kotlin-compatible float parsing. No geometry additions or changes to `FeatureReaderPreferences` were necessary.

Created this report. No Android, design-system, plan, app-shell, signing, or branch changes.

## 2. Kotlin coverage and declaration destinations

Read all 41 main Kotlin files and all 19 test files before writing Swift. Read the required plan decisions, `parity/readers.md` section 2 and its final (a)/(b), slice 13's review, and architecture rules. No composable was ported in this slice.

In the table, filenames without a directory are in `YabaiKit/Sources/FeatureReaderComics/`. A type row includes its enum cases, constructor properties and member declarations; the following member table makes the larger types explicit. Folded private helpers and constants retain their calculations in the indicated Swift file. **Line 50** means deferred to the screen slice, not missing logic.

| Kotlin declaration (file:line) | Swift destination / reason |
|---|---|
| `ComicPageCurlAvailability.kt:11` — `ComicPageCurlUnavailableReason` | `ComicPageCurlAvailability.swift` |
| `ComicPageCurlAvailability.kt:21` — `ComicPageCurlAvailability` | `ComicPageCurlAvailability.swift` |
| `ComicPageCurlAvailability.kt:26` — `resolveComicPageCurlAvailability` | `ComicPageCurlAvailability.swift` |
| `ComicPageCurlAvailability.kt:52` — `shouldUseComicPageCurlPagerLayer` | `ComicPageCurlAvailability.swift` |
| `ComicPageCurlAvailability.kt:60` — `resolveComicPageCurlTargetSpreadIndex` | `ComicPageCurlAvailability.swift` |
| `ComicPageCurlAvailability.kt:73` — `resolveComicPageCurlTargetSpreadIndex` | `ComicPageCurlAvailability.swift` |
| `ComicPageCurlCompositeCache.kt:22` — `ComicPageCurlCompositeCache` | `ComicPageCurlCompositeCache.swift` |
| `ComicPageCurlCompositeCache.kt:237` — `ComicPageCurlComposite` | `ComicPageCurlCompositeCache.swift` |
| `ComicPageCurlCompositeCache.kt:242` — `ComicPageCurlCompositeKey` | `ComicPageCurlCompositeCache.swift` |
| `ComicPageCurlCompositeCache.kt:249` — `ComicPageSpread.compositeKey` | `ComicPageCurlCompositeCache.swift` |
| `ComicPageCurlInteraction.kt:11` — `ComicPageCurlInteraction` | `ComicPageCurlInteraction.swift`: immutable `@MainActor` class with value equality/hash; existing `PageCurlDrag` requires `AnyObject`. |
| `ComicPageCurlInteraction.kt:18` — `buildComicPageCurlInteraction` | `ComicPageCurlInteraction.swift` |
| `ComicPageCurlPagerBox.kt:33` — `ComicPageCurlPagerBox` | **Line 50** — Compose screen/lifecycle or drawing-only helper/state; uses the plain logic port. |
| `ComicPageCurlPagerBox.kt:216` — `ComicPageCurlPreparationTimeoutMillis` | `ComicPageCurlPagerBox.swift` (same constant/property or inlined private constant). |
| `ComicPageCurlPagerGesture.kt:8` — `ComicPageCurlGestureStartPolicy` | `ComicPageCurlPagerGesture.swift` |
| `ComicPageCurlPagerGesture.kt:13` — `resolveComicPageCurlGestureStartPolicy` | `ComicPageCurlPagerGesture.swift` |
| `ComicPageCurlPagerGesture.kt:33` — `startComicPageCurlInteraction` | `ComicPageCurlPagerGesture.swift` |
| `ComicPageCurlSheetGeometry.kt:11` — `ComicPageCurlSheetSide` | `ComicPageCurlSheetGeometry.swift` |
| `ComicPageCurlSheetGeometry.kt:16` — `ComicPageCurlSheetBounds` | `ComicPageCurlSheetGeometry.swift` |
| `ComicPageCurlSheetGeometry.kt:21` — `ComicPageCurlTransitionPolicy` | `ComicPageCurlSheetGeometry.swift` |
| `ComicPageCurlSheetGeometry.kt:27` — `resolveComicPageCurlOutgoingSheetSide` | `ComicPageCurlSheetGeometry.swift` |
| `ComicPageCurlSheetGeometry.kt:42` — `resolveComicPageCurlSheetBounds` | `ComicPageCurlSheetGeometry.swift` |
| `ComicPageCurlSheetGeometry.kt:77` — `resolvePageCurlTurn` | `ComicPageCurlSheetGeometry.swift` |
| `ComicPageCurlSheetGeometry.kt:153` — `resolveComicPageCurlTransitionPolicy` | `ComicPageCurlSheetGeometry.swift` |
| `ComicPageCurlSheetGeometry.kt:186` — `ComicPageCurlLayoutKind` | `ComicPageCurlSheetGeometry.swift`: single/double/empty classification folded into transition selection. |
| `ComicPageCurlSheetGeometry.kt:191` — `ComicSpreadRasterLayout.comicPageCurlLayoutKind` | `ComicPageCurlSheetGeometry.swift`: count-based classification in transition selection. |
| `ComicPageCurlSheetGeometry.kt:197` — `ComicSpreadRasterLayout.canvasBounds` | `ComicPageCurlSheetGeometry.swift` |
| `ComicPageCurlSheetGeometry.kt:208` — `ComicSpreadRasterLayout.singlePagePaperBounds` | `ComicPageCurlSheetGeometry.swift` |
| `ComicPageCurlSheetGeometry.kt:219` — `ComicRasterRect.toIntRect` | `ComicPageCurlSheetGeometry.swift` |
| `ComicPageCurlSheetGeometry.kt:226` — `ComicRasterRect.spanningHeightOf` | `ComicPageCurlSheetGeometry.swift` |
| `ComicPageCurlSheetGeometry.kt:235` — `List<ComicRasterRect>.unionOrNull` | `ComicPageCurlSheetGeometry.swift` |
| `ComicPageCurlSheetGeometry.kt:250` — `ComicRasterRect.isCompatibleCurlPaperBounds` | `ComicPageCurlSheetGeometry.swift` |
| `ComicPageCurlSheetGeometry.kt:271` — `relativeDifference` | `ComicPageCurlSheetGeometry.swift`: folded into `isCompatibleCurlPaperBounds`. |
| `ComicPageCurlSheetGeometry.kt:276` — `ComicRasterRect.relativeAspectDifference` | `ComicPageCurlSheetGeometry.swift`: folded into `isCompatibleCurlPaperBounds`. |
| `ComicPageCurlSheetGeometry.kt:284` — `CurlBoundsMinimumTolerancePx` | `ComicPageCurlSheetGeometry.swift` (same constant/property or inlined private constant). |
| `ComicPageCurlSheetGeometry.kt:285` — `CurlBoundsPositionToleranceFraction` | `ComicPageCurlSheetGeometry.swift` (same constant/property or inlined private constant). |
| `ComicPageCurlSheetGeometry.kt:286` — `CurlBoundsSizeToleranceFraction` | `ComicPageCurlSheetGeometry.swift` (same constant/property or inlined private constant). |
| `ComicPageCurlSheetGeometry.kt:287` — `CurlBoundsAspectToleranceFraction` | `ComicPageCurlSheetGeometry.swift` (same constant/property or inlined private constant). |
| `ComicPageImageDecoders.kt:8` — `ComicPageImageDecodeOptions` | `ComicPageImageDecoders.swift` |
| `ComicPageImageDecoders.kt:18` — `ComicPageLoaderCacheSizing` | `ComicPageImageDecoders.swift` |
| `ComicPageImageDecoders.kt:63` — `comicPageBitmapCacheEntryBytes` | `ComicPageImageDecoders.swift` |
| `ComicPageImageDecoders.kt:69` — `comicPagePreviewCacheEntryBytes` | `ComicPageImageDecoders.swift` |
| `ComicPageImageDecoders.kt:75` — `decodeComicPageMetadata` | `ComicPageImageDecoders.swift` |
| `ComicPageImageDecoders.kt:94` — `decodeComicPagePreview` | `ComicPageImageDecoders.swift` |
| `ComicPageImageDecoders.kt:113` — `decodeComicPagePreviewBytes` | `ComicPageImageDecoders.swift` |
| `ComicPageImageDecoders.kt:136` — `decodeComicPageImage` | `ComicPageImageDecoders.swift` |
| `ComicPageImageDecoders.kt:154` — `comicPagePreviewSampleSize` | `ComicPageImageDecoders.swift` |
| `ComicPageImageDecoders.kt:167` — `comicPageBitmapSampleSize` | `ComicPageImageDecoders.swift` |
| `ComicPageImageDecoders.kt:182` — `sampledLongEdge` | `ComicPageImageDecoders.swift`: Double/ceil expressions in sample selection and thumbnail options. |
| `ComicPageImageDecoders.kt:191` — `sampledPixelCount` | `ComicPageImageDecoders.swift`: Double/ceil product capped at Int32.max in sample selection. |
| `ComicPageImageDecoders.kt:201` — `BITMAP_CACHE_MEMORY_DIVISOR` | `ComicPageImageDecoders.swift` (same constant/property or inlined private constant). |
| `ComicPageImageDecoders.kt:202` — `PAGE_BYTE_CACHE_MEMORY_DIVISOR` | `ComicPageImageDecoders.swift` (same constant/property or inlined private constant). |
| `ComicPageImageDecoders.kt:203` — `PREVIEW_CACHE_MEMORY_DIVISOR` | `ComicPageImageDecoders.swift` (same constant/property or inlined private constant). |
| `ComicPageImageDecoders.kt:204` — `PREVIEW_BYTE_CACHE_MEMORY_DIVISOR` | `ComicPageImageDecoders.swift` (same constant/property or inlined private constant). |
| `ComicPageImageDecoders.kt:205` — `MIN_BITMAP_CACHE_BYTES` | `ComicPageImageDecoders.swift` (same constant/property or inlined private constant). |
| `ComicPageImageDecoders.kt:206` — `MAX_BITMAP_CACHE_BYTES` | `ComicPageImageDecoders.swift` (same constant/property or inlined private constant). |
| `ComicPageImageDecoders.kt:207` — `MIN_PAGE_BYTE_CACHE_BYTES` | `ComicPageImageDecoders.swift` (same constant/property or inlined private constant). |
| `ComicPageImageDecoders.kt:208` — `MAX_PAGE_BYTE_CACHE_BYTES` | `ComicPageImageDecoders.swift` (same constant/property or inlined private constant). |
| `ComicPageImageDecoders.kt:209` — `MIN_PREVIEW_CACHE_BYTES` | `ComicPageImageDecoders.swift` (same constant/property or inlined private constant). |
| `ComicPageImageDecoders.kt:210` — `MAX_PREVIEW_CACHE_BYTES` | `ComicPageImageDecoders.swift` (same constant/property or inlined private constant). |
| `ComicPageImageDecoders.kt:211` — `MIN_PREVIEW_BYTE_CACHE_BYTES` | `ComicPageImageDecoders.swift` (same constant/property or inlined private constant). |
| `ComicPageImageDecoders.kt:212` — `MAX_PREVIEW_BYTE_CACHE_BYTES` | `ComicPageImageDecoders.swift` (same constant/property or inlined private constant). |
| `ComicPageImageDecoders.kt:213` — `BYTES_PER_ARGB_8888_PIXEL` | `ComicPageImageDecoders.swift` (same constant/property or inlined private constant). |
| `ComicPageImageDecoders.kt:214` — `PREVIEW_JPEG_QUALITY` | `ComicPageImageDecoders.swift` (same constant/property or inlined private constant). |
| `ComicPageNumbers.kt:11` — `ComicPageSpread.pageNumbers` | `ComicPageNumbers.swift` |
| `ComicPageNumbers.kt:36` — `comicPageNumberLabel` | `ComicPageNumbers.swift` |
| `ComicPagePrefetchWindow.kt:6` — `ComicPagePrefetchWindow` | `ComicPagePrefetchWindow.swift` |
| `ComicPagePrefetchWindow.kt:16` — `ComicPagePrefetchWindow.candidateIndexes` | `ComicPagePrefetchWindow.swift` |
| `ComicPagePrefetchWindow.kt:32` — `continuousReaderPrefetchWindow` | `ComicPagePrefetchWindow.swift` |
| `ComicPagePrefetchWindow.kt:37` — `continuousReaderContentWidth` | `ComicPagePrefetchWindow.swift` |
| `ComicPagePrefetchWindow.kt:46` — `continuousReaderPlaceholderHeight` | `ComicPagePrefetchWindow.swift` |
| `ComicPagePrefetchWindow.kt:53` — `continuousReaderFallbackPlaceholderHeight` | `ComicPagePrefetchWindow.swift` |
| `ComicPagePreviewStrip.kt:48` — `PreviewSelectedEdge` | **Line 50** — Compose screen/lifecycle or drawing-only helper/state; uses the plain logic port. |
| `ComicPagePreviewStrip.kt:49` — `SpreadPreviewGap` | `ComicPagePreviewStrip.swift` (same constant/property or inlined private constant). |
| `ComicPagePreviewStrip.kt:53` — `FallbackPageWidthRatio` | `ComicPagePreviewStrip.swift` (same constant/property or inlined private constant). |
| `ComicPagePreviewStrip.kt:54` — `MinPageWidthRatio` | `ComicPagePreviewStrip.swift` (same constant/property or inlined private constant). |
| `ComicPagePreviewStrip.kt:55` — `MaxPageWidthRatio` | `ComicPagePreviewStrip.swift` (same constant/property or inlined private constant). |
| `ComicPagePreviewStrip.kt:56` — `MaxWidePageWidthRatio` | `ComicPagePreviewStrip.swift` (same constant/property or inlined private constant). |
| `ComicPagePreviewStrip.kt:57` — `PreviewOptions` | `ComicPagePreviewStrip.swift` (same constant/property or inlined private constant). |
| `ComicPagePreviewStrip.kt:61` — `PreviewPrefetchRadius` | `ComicPagePreviewStrip.swift` (same constant/property or inlined private constant). |
| `ComicPagePreviewStrip.kt:62` — `PreviewUnavailableRetryDelayMillis` | `ComicPagePreviewStrip.swift` (same constant/property or inlined private constant). |
| `ComicPagePreviewStrip.kt:69` — `ComicPagePreviewStrip` | **Line 50** — Compose screen/lifecycle or drawing-only helper/state; uses the plain logic port. |
| `ComicPagePreviewStrip.kt:163` — `ComicSpreadPreviewItem` | **Line 50** — Compose screen/lifecycle or drawing-only helper/state; uses the plain logic port. |
| `ComicPagePreviewStrip.kt:280` — `loadSpreadPreviewPages` | `ComicPagePreviewStrip.swift` |
| `ComicPagePreviewStrip.kt:307` — `ComicPagePreviewImage` | **Line 50** — Compose screen/lifecycle or drawing-only helper/state; uses the plain logic port. |
| `ComicPagePreviewStrip.kt:337` — `previewItemWidth` | `ComicPagePreviewStrip.swift` |
| `ComicPagePreviewStrip.kt:349` — `previewPageWidth` | `ComicPagePreviewStrip.swift` |
| `ComicPagePreviewStrip.kt:371` — `Iterable<ComicSpreadPage>.sumOfDp` | `ComicPagePreviewStrip.swift`: ordered Float `reduce` inside `previewItemWidth`. |
| `ComicPagePreviewStrip.kt:379` — `ComicPageSpread.previewLabel` | `ComicPagePreviewStrip.swift` |
| `ComicPagePreviewStrip.kt:388` — `LoadedPreviewPage` | `ComicPagePreviewStrip.swift` |
| `ComicPagePreviewStrip.kt:393` — `PreviewLoadStateKey` | **Line 50** — Compose screen/lifecycle or drawing-only helper/state; uses the plain logic port. |
| `ComicPagePreviewStrip.kt:400` — `comicSpreadPreviewStateKey` | `ComicPagePreviewStrip.swift` |
| `ComicPagePreviewStrip.kt:404` — `comicSpreadPageSignature` | `ComicPagePreviewStrip.swift` |
| `ComicPagePreviewStrip.kt:410` — `List<ComicPageSpec>.previewPrefetchWindow` | `ComicPagePreviewStrip.swift` |
| `ComicPagePreviewStrip.kt:420` — `ComicPagePreviewStripTag` | `ComicPagePreviewStrip.swift` (same constant/property or inlined private constant). |
| `ComicPageViewportState.kt:16` — `MinimumZoomScale` | `ComicPageViewportState.swift` (same constant/property or inlined private constant). |
| `ComicPageViewportState.kt:17` — `MaximumZoomScale` | `ComicPageViewportState.swift` (same constant/property or inlined private constant). |
| `ComicPageViewportState.kt:20` — `ComicPageViewportState` | `ComicPageViewportState.swift` |
| `ComicPageViewportState.kt:245` — `rememberComicPageViewportState` | **Line 50** — Compose screen/lifecycle or drawing-only helper/state; uses the plain logic port. |
| `ComicPagesPanel.kt:55` — `ComicPagesPanel` | **Line 50** — Compose screen/lifecycle or drawing-only helper/state; uses the plain logic port. |
| `ComicPagesPanel.kt:118` — `ComicPagesGridItem` | **Line 50** — Compose screen/lifecycle or drawing-only helper/state; uses the plain logic port. |
| `ComicPagesPanel.kt:190` — `comicPagesSubtitle` | `ComicPagesPanel.swift` |
| `ComicPagesPanel.kt:196` — `comicPagesPositionLabel` | `ComicPagesPanel.swift` |
| `ComicPagesPanel.kt:206` — `comicDockPositionLabel` | `ComicPagesPanel.swift` |
| `ComicPagesPanel.kt:215` — `comicPercentLabel` | `ComicPagesPanel.swift` |
| `ComicPagesPanel.kt:217` — `PagesGridColumns` | `ComicPagesPanel.swift` (same constant/property or inlined private constant). |
| `ComicPagesPanel.kt:218` — `PagesSelectedRing` | **Line 50** — Compose screen/lifecycle or drawing-only helper/state; uses the plain logic port. |
| `ComicPagesPanel.kt:220` — `ComicPagesPanelTag` | `ComicPagesPanel.swift` (same constant/property or inlined private constant). |
| `ComicPagesPanel.kt:221` — `ComicPagesCurrentTag` | `ComicPagesPanel.swift` (same constant/property or inlined private constant). |
| `ComicPagesState.kt:18` — `rememberObservedComicPages` | **Line 50** — Compose screen/lifecycle or drawing-only helper/state; uses the plain logic port. |
| `ComicPagesState.kt:34` — `rememberComicPagesUnavailableDiagnostic` | **Line 50** — Compose screen/lifecycle or drawing-only helper/state; uses the plain logic port. |
| `ComicPagesState.kt:50` — `ComicPagesUnavailableDiagnostic.openStatus` | `ComicPagesState.swift` |
| `ComicPagesState.kt:66` — `comicReaderPageColors` | **Line 50** — Compose screen/lifecycle or drawing-only helper/state; uses the plain logic port. |
| `ComicPagesState.kt:78` — `ComicReaderText` | **Line 50** — Compose screen/lifecycle or drawing-only helper/state; uses the plain logic port. |
| `ComicReaderCompletion.kt:3` — `ComicSettledReadingPosition` | `ComicReaderCompletion.swift` |
| `ComicReaderCompletion.kt:9` — `ComicPageSpread.settledReadingPosition` | `ComicReaderCompletion.swift` |
| `ComicReaderCompletion.kt:29` — `completedComicPageIndex` | `ComicReaderCompletion.swift` |
| `ComicReaderDisplayTitle.kt:11` — `ComicReaderTitles` | `ComicReaderDisplayTitle.swift` |
| `ComicReaderDisplayTitle.kt:21` — `comicReaderTitles` | `ComicReaderDisplayTitle.swift` |
| `ComicReaderDisplayTitle.kt:47` — `formatComicVolumeLabel` | `ComicReaderDisplayTitle.swift` |
| `ComicReaderDisplayTitle.kt:56` — `ComicSeriesYear` | `ComicReaderDisplayTitle.swift` (same constant/property or inlined private constant). |
| `ComicReaderDisplayTitle.kt:59` — `GeneratedChapterTitle` | `ComicReaderDisplayTitle.swift` (same constant/property or inlined private constant). |
| `ComicReaderLaunchPolicy.kt:5` — `ComicReaderInitialPosition` | `ComicReaderLaunchPolicy.swift` |
| `ComicReaderLaunchPolicy.kt:12` — `resolveComicReaderInitialPosition` | `ComicReaderLaunchPolicy.swift` |
| `ComicReaderLaunchPolicy.kt:35` — `shouldRestoreComicReaderPosition` | `ComicReaderLaunchPolicy.swift` |
| `ComicReaderProgressOrientation.kt:6` — `comicProgressBarDirection` | `ComicReaderProgressOrientation.swift` |
| `ComicReaderRestoreStatePolicy.kt:7` — `savedComicReaderPage` | `ComicReaderRestoreStatePolicy.swift` |
| `ComicReaderRestoreStatePolicy.kt:13` — `effectiveComicReaderPreferences` | `ComicReaderRestoreStatePolicy.swift` |
| `ComicReaderRestoreStatePolicy.kt:30` — `ComicReaderPreferencesSnapshot.resumePositionBelongsTo` | `ComicReaderRestoreStatePolicy.swift`: folded into `effectiveComicReaderPreferences`. |
| `ComicReaderRestoreStatePolicy.kt:38` — `hasRestorableComicReaderPosition` | `ComicReaderRestoreStatePolicy.swift` |
| `ComicReaderRestoreStatePolicy.kt:45` — `ComicReaderPreferencesSnapshot.withClearedResumePosition` | `ComicReaderRestoreStatePolicy.swift`: ordered field clearing in `effectiveComicReaderPreferences`. |
| `ComicReaderTrace.kt:5` — `traceComicReaderSection` | `ComicReaderTrace.swift`: `OSSignposter` intervals; `StaticString` section names (see adaptations). |
| `ComicReadingDirectionAlias.kt:3` — `ComicReadingDirection` | `ComicReadingDirectionAlias.swift` |
| `ComicSpreadPlanState.kt:16` — `SpreadPlanningMaxMetadataRetries` | `ComicSpreadPlanState.swift` (same constant/property or inlined private constant). |
| `ComicSpreadPlanState.kt:17` — `SpreadPlanningRetryDelayMillis` | `ComicSpreadPlanState.swift` (same constant/property or inlined private constant). |
| `ComicSpreadPlanState.kt:19` — `ComicSpreadPlanState` | `ComicSpreadPlanState.swift` |
| `ComicSpreadPlanState.kt:24` — `rememberComicSpreadPlanState` | **Line 50** — Compose screen/lifecycle or drawing-only helper/state; uses the plain logic port. |
| `ComicSpreadPlanning.kt:7` — `ComicSpreadPlanningUpdate` | `ComicSpreadPlanning.swift` |
| `ComicSpreadPlanning.kt:14` — `requiredMetadataIndexes` | `ComicSpreadPlanning.swift` |
| `ComicSpreadPlanning.kt:32` — `backgroundMetadataIndexes` | `ComicSpreadPlanning.swift` |
| `ComicSpreadPlanning.kt:58` — `applySpreadPlanningResults` | `ComicSpreadPlanning.swift` |
| `ComicSpreadPlanning.kt:108` — `loadSpreadPlanningMetadata` | `ComicSpreadPlanning.swift` |
| `ComicSpreadPlanning.kt:143` — `windowedPageIndexes` | `ComicSpreadPlanning.swift` |
| `ComicSpreadRasterizer.kt:16` — `FallbackCompositePageDimension` | `ComicSpreadRasterizer.swift` (same constant/property or inlined private constant). |
| `ComicSpreadRasterizer.kt:17` — `MinimumSpreadPageAspectRatio` | `ComicSpreadRasterizer.swift` (same constant/property or inlined private constant). |
| `ComicSpreadRasterizer.kt:19` — `ComicSpreadRasterizer` | `ComicSpreadRasterizer.swift` |
| `ComicSpreadRasterizer.kt:155` — `ComicSpreadRasterLayout` | `ComicSpreadRasterizer.swift` |
| `ComicSpreadRasterizer.kt:160` — `ComicSpreadRasterPagePlacement` | `ComicSpreadRasterizer.swift` |
| `ComicSpreadRasterizer.kt:168` — `ComicRasterRect` | `ComicSpreadRasterizer.swift` |
| `ComicSpreadRasterizer.kt:204` — `comicSpreadCompositeImageSize` | `ComicSpreadRasterizer.swift` |
| `ComicSpreadRasterizer.kt:223` — `equalHeightCompositeImageSize` | `ComicSpreadRasterizer.swift` |
| `ComicSpreadRasterizer.kt:253` — `ComicSpreadPage.layoutWeightForSourceSize` | `ComicSpreadRasterizer.swift` |
| `ComicSpreadRasterizer.kt:258` — `fitSpreadBounds` | `ComicSpreadRasterizer.swift` |
| `ComicSpreadRasterizer.kt:295` — `weightedPageBounds` | `ComicSpreadRasterizer.swift` |
| `ComicSpreadRasterizer.kt:319` — `fittedDestinationBounds` | `ComicSpreadRasterizer.swift` |
| `ComicSpreadRasterizer.kt:341` — `ComicSpreadPage.adjustedAspectRatio` | `ComicSpreadRasterizer.swift`: folded into `layoutWeightForSourceSize`. |
| `ComicSpreadRasterizer.kt:348` — `ComicSpreadPage.compositeSourceSize` | `ComicSpreadRasterizer.swift` |
| `ComicSpreadRasterizer.kt:364` — `IntSize?.safeAspectRatio` | `ComicSpreadRasterizer.swift`: positive-size check in `layoutWeightForSourceSize`. |
| `ComicSpreadRasterizer.kt:368` — `ComicPageSourceWindow.toAndroidRect` | `ComicSpreadRasterizer.swift`: clamped source `CGRect` before CGImage cropping. |
| `ComicStitchedSpreadDetection.kt:10` — `ComicStitchedSpreadOverlap` | `ComicStitchedSpreadDetection.swift` (same constant/property or inlined private constant). |
| `ComicStitchedSpreadDetection.kt:12` — `StitchedSpreadMaxDimensionDeltaFraction` | `ComicStitchedSpreadDetection.swift` (same constant/property or inlined private constant). |
| `ComicStitchedSpreadDetection.kt:13` — `StitchedSpreadSampleCount` | `ComicStitchedSpreadDetection.swift` (same constant/property or inlined private constant). |
| `ComicStitchedSpreadDetection.kt:14` — `StitchedSpreadMaxAverageEdgeDistance` | `ComicStitchedSpreadDetection.swift` (same constant/property or inlined private constant). |
| `ComicStitchedSpreadDetection.kt:16` — `ComicPageSpread.isLikelyStitchedSpread` | `ComicStitchedSpreadDetection.swift` |
| `ComicStitchedSpreadDetection.kt:53` — `Color.distanceTo` | `ComicStitchedSpreadDetection.swift` |
| `ComicTerminalSwipeNavigation.kt:13` — `TerminalSwipeHorizontalDominanceRatio` | `ComicTerminalSwipeNavigation.swift` (same constant/property or inlined private constant). |
| `ComicTerminalSwipeNavigation.kt:14` — `TerminalSwipeMinDistance` | `ComicTerminalSwipeNavigation.swift` (same constant/property or inlined private constant). |
| `ComicTerminalSwipeNavigation.kt:16` — `Modifier.comicTerminalSwipeNavigation` | **Line 50** — Compose pointer-input binding; `ComicTerminalSwipeGesture` and `isTerminalForwardSwipe` are already ported. |
| `ComicTerminalSwipeNavigation.kt:53` — `ComicTerminalSwipeGesture` | `ComicTerminalSwipeNavigation.swift` |
| `ComicTerminalSwipeNavigation.kt:76` — `isTerminalForwardSwipe` | `ComicTerminalSwipeNavigation.swift` |
| `ComicsContinuousReaderSurface.kt:28` — `ComicsContinuousReaderSurface` | **Line 50** — Compose screen/lifecycle or drawing-only helper/state; uses the plain logic port. |
| `ComicsContinuousReaderSurface.kt:179` — `ContinuousVisiblePosition` | `ComicsContinuousReaderSurface.swift` |
| `ComicsContinuousReaderSurface.kt:184` — `ContinuousVisiblePage` | `ComicsContinuousReaderSurface.swift` |
| `ComicsContinuousReaderSurface.kt:190` — `androidx.compose.foundation.lazy.LazyListState.currentVisiblePosition` | **Line 50** — LazyListState adapter; extracts input for the ported `continuousReaderVisiblePosition`. |
| `ComicsContinuousReaderSurface.kt:201` — `ContinuousStripEndOffsetRatio` | `ComicsContinuousReaderSurface.swift` (same constant/property or inlined private constant). |
| `ComicsContinuousReaderSurface.kt:206` — `continuousReaderVisiblePosition` | `ComicsContinuousReaderSurface.swift` |
| `ComicsContinuousReaderSurface.kt:233` — `ContinuousPositionReporter` | `ComicsContinuousReaderSurface.swift` |
| `ComicsPagedReaderSurface.kt:20` — `ComicsPagedReaderSurface` | **Line 50** — Compose screen/lifecycle or drawing-only helper/state; uses the plain logic port. |
| `ComicsReaderChrome.kt:24` — `ComicsReaderPanel` | `ComicsReaderChrome.swift` |
| `ComicsReaderChrome.kt:33` — `ComicsReaderChrome` | **Line 50** — Compose screen/lifecycle or drawing-only helper/state; uses the plain logic port. |
| `ComicsReaderEntry.kt:43` — `ComicsReaderScreen` | **Line 50** — Compose screen/lifecycle or drawing-only helper/state; uses the plain logic port. |
| `ComicsReaderEntry.kt:529` — `InitialPreviewLoadingDelayMillis` | `ComicsReaderEntry.swift` (same constant/property or inlined private constant). |
| `ComicsReaderEntry.kt:530` — `ComicOpeningTimeoutMillis` | `ComicsReaderEntry.swift` (same constant/property or inlined private constant). |
| `ComicsReaderEntry.kt:532` — `ReaderLeave.comicsTraceName` | `ComicsReaderEntry.swift` |
| `ComicsReaderFactory.kt:13` — `comicsReaderFactory` | **Line 50** — Factory constructs the screen; app/screen wiring. |
| `ComicsReaderGestures.kt:23` — `Modifier.comicGestureModifier` | `ComicsReaderGestures.swift`: `ComicReaderGestureController` carries tap, double-tap, zoom and accessibility callbacks and the shared pointer machine. Modifier/pointer-input/semantics/graphics-layer/nested-scroll bindings remain **line 50**. |
| `ComicsReaderGestures.kt:165` — `IntSize.center` | Reuses `ReaderIntSize.center` from `FeatureReaderCore` in `ComicsReaderGestures.swift`. |
| `ComicsReaderGestures.kt:168` — `ReaderZoomNestedScrollConnection` | **Line 50** — Compose screen/lifecycle or drawing-only helper/state; uses the plain logic port. |
| `ComicsReaderPreferencesSheet.kt:26` — `ComicsReaderPreferencesSheet` | **Line 50** — Compose screen/lifecycle or drawing-only helper/state; uses the plain logic port. |
| `ComicsReaderPreferencesSheet.kt:110` — `comicReadingDirectionLabel` | `ComicsReaderPreferencesSheet.swift` |
| `ComicsReaderPreferencesSheet.kt:113` — `comicPageFitLabel` | `ComicsReaderPreferencesSheet.swift` |
| `ComicsReaderPreferencesSheet.kt:119` — `ComicsPreferencesSheetTag` | `ComicsReaderPreferencesSheet.swift` (same constant/property or inlined private constant). |
| `ComicsReaderSessionAdapter.kt:29` — `ComicsReaderSessionAdapter` | `ComicsReaderSessionAdapter.swift` |
| `ComicsReaderSessionAdapter.kt:317` — `com.example.unifiedreader.feature.reader.core.ReaderSessionSnapshot?.toResolvedComicReaderPreferences` | `ComicsReaderSessionAdapter.swift`: `resolved`. |
| `ComicsReaderSessionAdapter.kt:352` — `Map<K, V>.mapNotNullValues` | `ComicsReaderSessionAdapter.swift`: ordered `compactMap` into `ModelStringMap`. |
| `ComicsReaderSessionCodec.kt:9` — `ComicsReaderModeKey` | `ComicsReaderSessionCodec.swift` (same constant/property or inlined private constant). |
| `ComicsReaderSessionCodec.kt:10` — `ComicsReadingDirectionKey` | `ComicsReaderSessionCodec.swift` (same constant/property or inlined private constant). |
| `ComicsReaderSessionCodec.kt:11` — `ComicsPageFitModeKey` | `ComicsReaderSessionCodec.swift` (same constant/property or inlined private constant). |
| `ComicsReaderSessionCodec.kt:12` — `ComicsSpreadModeKey` | `ComicsReaderSessionCodec.swift` (same constant/property or inlined private constant). |
| `ComicsReaderSessionCodec.kt:13` — `ComicsPageTurnStyleKey` | `ComicsReaderSessionCodec.swift` (same constant/property or inlined private constant). |
| `ComicsReaderSessionCodec.kt:14` — `ComicsSplitWidePagesKey` | `ComicsReaderSessionCodec.swift` (same constant/property or inlined private constant). |
| `ComicsReaderSessionCodec.kt:15` — `ComicsResumeAnchorPageKey` | `ComicsReaderSessionCodec.swift` (same constant/property or inlined private constant). |
| `ComicsReaderSessionCodec.kt:16` — `ComicsResumeSegmentKey` | `ComicsReaderSessionCodec.swift` (same constant/property or inlined private constant). |
| `ComicsReaderSessionCodec.kt:17` — `ComicsResumeScrollOffsetRatioKey` | `ComicsReaderSessionCodec.swift` (same constant/property or inlined private constant). |
| `ComicsReaderSessionCodec.kt:18` — `ComicsResumeProgressPageKey` | `ComicsReaderSessionCodec.swift` (same constant/property or inlined private constant). |
| `ComicsReaderSessionCodec.kt:20` — `restoreComicReaderPreferences` | `ComicsReaderSessionCodec.swift` |
| `ComicsReaderSessionCodec.kt:26` — `restoreComicReaderPreferences` | `ComicsReaderSessionCodec.swift` |
| `ComicsReaderSessionCodec.kt:70` — `restoreComicReadingDirectionOverride` | `ComicsReaderSessionCodec.swift` |
| `ComicsReaderSessionCodec.kt:74` — `restoreComicReadingDirectionOverride` | `ComicsReaderSessionCodec.swift` |
| `ComicsReaderSessionCodec.kt:80` — `restoreComicReaderModeOverride` | `ComicsReaderSessionCodec.swift` |
| `ComicsReaderSessionCodec.kt:84` — `restoreComicReaderModeOverride` | `ComicsReaderSessionCodec.swift` |
| `ComicsReaderSessionCodec.kt:90` — `buildComicReaderPreferencesMap` | `ComicsReaderSessionCodec.swift` |
| `ComicsReaderSessionCodec.kt:105` — `buildComicReaderPreferencesPatch` | `ComicsReaderSessionCodec.swift` |
| `ComicsReaderSessionCodec.kt:131` — `clearComicReaderPosition` | `ComicsReaderSessionCodec.swift` |
| `ComicsReaderSpreadLayout.kt:53` — `SpreadModeAutoMinWidthDp` | `ComicsReaderSpreadLayout.swift` (same constant/property or inlined private constant). |
| `ComicsReaderSpreadLayout.kt:56` — `ComicSpreadPager` | **Line 50** — Compose screen/lifecycle or drawing-only helper/state; uses the plain logic port. |
| `ComicsReaderSpreadLayout.kt:114` — `ComicSpreadSurface` | **Line 50** — Compose screen/lifecycle or drawing-only helper/state; uses the plain logic port. |
| `ComicsReaderSpreadLayout.kt:220` — `SpreadContent` | **Line 50** — Compose screen/lifecycle or drawing-only helper/state; uses the plain logic port. |
| `ComicsReaderSpreadLayout.kt:285` — `FitSpreadContent` | **Line 50** — Compose screen/lifecycle or drawing-only helper/state; uses the plain logic port. |
| `ComicsReaderSpreadLayout.kt:364` — `PageResultContent` | **Line 50** — Compose screen/lifecycle or drawing-only helper/state; uses the plain logic port. |
| `ComicsReaderSpreadLayout.kt:382` — `ComicPageBitmap` | **Line 50** — Compose screen/lifecycle or drawing-only helper/state; uses the plain logic port. |
| `ComicsReaderSpreadLayout.kt:423` — `ReaderPageMessage` | **Line 50** — Compose screen/lifecycle or drawing-only helper/state; uses the plain logic port. |
| `ComicsReaderSpreadLayout.kt:451` — `ComicPageFitMode.contentScale` | `ComicsReaderSpreadLayout.swift` |
| `ComicsReaderSpreadLayout.kt:457` — `shouldUseDoublePageSpreads` | `ComicsReaderSpreadLayout.swift` |
| `ComicsReaderSpreadLayout.kt:471` — `buildComicPageSpreads` | `ComicsReaderSpreadLayout.swift` |
| `ComicsReaderSpreadLayout.kt:492` — `buildSinglePageSpreads` | `ComicsReaderSpreadLayout.swift`: single-page branch of `buildComicPageSpreads`. |
| `ComicsReaderSpreadLayout.kt:516` — `buildDoublePageSpreads` | `ComicsReaderSpreadLayout.swift`: double-page branch of `buildComicPageSpreads`. |
| `ComicsReaderSpreadLayout.kt:573` — `soloComicPageSpread` | `ComicsReaderSpreadLayout.swift`: local `solo` builder. |
| `ComicsReaderSpreadLayout.kt:591` — `pairedComicPageSpread` | `ComicsReaderSpreadLayout.swift`: pair construction in `buildComicPageSpreads`. |
| `ComicsReaderSpreadLayout.kt:616` — `List<ComicPageSpread>.indexOfPage` | `ComicsReaderSpreadLayout.swift` |
| `ComicsReaderSpreadLayout.kt:630` — `ComicPageSpread.isSoloCover` | **Line 50** — Compose screen/lifecycle or drawing-only helper/state; uses the plain logic port. |
| `ComicsReaderSpreadLayout.kt:633` — `Map<String, ComicPageLoadResult?>.successImageSizesByPageId` | **Line 50** — Compose screen/lifecycle or drawing-only helper/state; uses the plain logic port. |
| `ComicsReaderSpreadLayout.kt:639` — `Map<String, ImageBitmap?>.imageSizesByPageId` | **Line 50** — Compose screen/lifecycle or drawing-only helper/state; uses the plain logic port. |
| `ComicsReaderSpreadLayout.kt:645` — `ComicPageSegment` | `ComicsReaderSpreadLayout.swift` |
| `ComicsReaderSpreadLayout.kt:684` — `ComicPageSourceWindow` | `ComicsReaderSpreadLayout.swift` |
| `ComicsReaderSpreadLayout.kt:690` — `ComicSpreadPage` | `ComicsReaderSpreadLayout.swift` |
| `ComicsReaderSpreadLayout.kt:706` — `ComicPageSpread` | `ComicsReaderSpreadLayout.swift` |
| `ComicsReaderSpreadLayout.kt:724` — `comicGestureSurfaceTag` | `ComicsReaderSpreadLayout.swift` |
| `ComicsReaderState.kt:20` — `ComicPageSpec` | `ComicsReaderState.swift` |
| `ComicsReaderState.kt:26` — `ComicPageMetadata` | `ComicsReaderState.swift` |
| `ComicsReaderState.kt:42` — `ComicPagePreviewOptions` | `ComicsReaderState.swift` |
| `ComicsReaderState.kt:52` — `ComicPageLoadResult` | `ComicsReaderState.swift` |
| `ComicsReaderState.kt:62` — `ComicPagePreviewResult` | `ComicsReaderState.swift` |
| `ComicsReaderState.kt:70` — `ComicReaderPreferencesSnapshot` | `ComicsReaderState.swift` |
| `ComicsReaderState.kt:84` — `ComicPageLoadPriority` | `ComicsReaderState.swift` |
| `ComicsReaderState.kt:89` — `ComicReaderProgressStore` | `ComicsReaderState.swift` |
| `ComicsReaderState.kt:108` — `ComicReaderPreferencesStore` | `ComicsReaderState.swift` |
| `ComicsReaderState.kt:202` — `ComicPageSource` | `ComicsReaderState.swift` |
| `ComicsReaderState.kt:283` — `ComicPagesUnavailableKind` | `ComicsReaderState.swift` |
| `ComicsReaderState.kt:293` — `ComicPagesUnavailableDiagnostic` | `ComicsReaderState.swift` |
| `ComicsReaderState.kt:300` — `ComicsReaderState` | `ComicsReaderState.swift` |
| `ComicsReaderState.kt:620` — `isComicProgressFinished` | `ComicsReaderState.swift` |
| `ComicsReaderState.kt:643` — `sanitizeComicResumeSegment` | `ComicsReaderState.swift` |
| `ComicsReaderState.kt:647` — `sanitizeComicResumeScrollOffsetRatio` | `ComicsReaderState.swift` |
| `ComicsReaderState.kt:651` — `ComicPageFitMode` | `ComicsReaderState.swift` |
| `ComicsReaderState.kt:659` — `ComicSpreadMode` | `ComicsReaderState.swift` |
| `ContinuousComicEndNavigation.kt:11` — `ContinuousReaderEndNavigationThresholdPx` | `ContinuousComicEndNavigation.swift` (same constant/property or inlined private constant). |
| `ContinuousComicEndNavigation.kt:13` — `shouldNavigatePastContinuousEnd` | `ContinuousComicEndNavigation.swift` |
| `ContinuousComicEndNavigation.kt:25` — `rememberContinuousEndNavigationModifier` | **Line 50** — Compose screen/lifecycle or drawing-only helper/state; uses the plain logic port. |
| `ContinuousComicPageItem.kt:22` — `ContinuousComicPageItem` | **Line 50** — Compose screen/lifecycle or drawing-only helper/state; uses the plain logic port. |
| `PersistentComicPagePreviewStore.kt:11` — `PersistentComicPagePreviewStore` | `PersistentComicPagePreviewStore.swift` |
| `PersistentComicPagePreviewStore.kt:70` — `MAX_PREVIEW_STORE_BYTES` | `PersistentComicPagePreviewStore.swift` (same constant/property or inlined private constant). |
| `ReaderTapAction.kt:6` — `ReaderTapAction` | `ReaderTapAction.swift` |
| `ReaderTapAction.kt:12` — `resolveReaderTapAction` | `ReaderTapAction.swift` |
| `RememberComicsReaderState.kt:11` — `rememberComicsReaderState` | **Line 50** — Compose screen/lifecycle or drawing-only helper/state; uses the plain logic port. |

### Type members

Constructor fields, cases, default protocol implementations, accessors and saver entries are retained unless an adaptation below states otherwise. Private composition helpers may be folded into their caller.

| Kotlin type | Members / constructor fields | Destination |
|---|---|---|
| `ComicPageCurlAvailability.kt` / `ComicPageCurlAvailability` | `isAvailable`, `reason` | `ComicPageCurlAvailability.swift` |
| `ComicPageCurlCompositeCache.kt` / `ComicPageCurlCompositeCache` | `canvasColor`, `ioDispatcher`, `composites`, `loads`, `generation`, `retainedKeys`, `cacheCapacity`, `cachedCompositeCount`, `clear`, `compositeFor`, `prewarm`, `getOrLoad`, `loadComposite`, `retainOnly`, `MaximumCachedCurlComposites`, `MaximumCacheBytes` | `ComicPageCurlCompositeCache.swift` |
| `ComicPageCurlCompositeCache.kt` / `ComicPageCurlComposite` | `image`, `layout` | `ComicPageCurlCompositeCache.swift` |
| `ComicPageCurlCompositeCache.kt` / `ComicPageCurlCompositeKey` | `spreadId`, `pageIds`, `canvasSize`, `pageFitMode` | `ComicPageCurlCompositeCache.swift` |
| `ComicPageCurlInteraction.kt` / `ComicPageCurlInteraction` | `turn`, `targetSpreadIndex`, `grab`, `frames` | `ComicPageCurlInteraction.swift` |
| `ComicPageCurlSheetGeometry.kt` / `ComicPageCurlSheetBounds` | `bounds`, `side` | `ComicPageCurlSheetGeometry.swift` |
| `ComicPageImageDecoders.kt` / `ComicPageImageDecodeOptions` | `maxLongEdge`, `maxPixelCount` | `ComicPageImageDecoders.swift` |
| `ComicPageImageDecoders.kt` / `ComicPageLoaderCacheSizing` | `METADATA_CACHE_ENTRIES`, `VISIBLE_LOAD_CONCURRENCY`, `METADATA_LOAD_CONCURRENCY`, `PREFETCH_LOAD_CONCURRENCY`, `PREVIEW_LOAD_CONCURRENCY`, `PREVIEW_PREFETCH_CONCURRENCY`, `bitmapCacheBytes`, `previewCacheBytes`, `previewByteCacheBytes`, `pageByteCacheBytes` | `ComicPageImageDecoders.swift` |
| `ComicPagePrefetchWindow.kt` / `ComicPagePrefetchWindow` | `forwardCount`, `backwardCount` | `ComicPagePrefetchWindow.swift` |
| `ComicPagePreviewStrip.kt` / `LoadedPreviewPage` | `pageId`, `result` | `ComicPagePreviewStrip.swift` |
| `ComicPageViewportState.kt` / `ComicPageViewportState` | `viewport`, `scale`, `offset`, `isZoomed`, `onGesture`, `onPan`, `canPan`, `canConsumePan`, `zoomTo`, `animateZoomToggle`, `animateZoomBy`, `animateReset`, `launchFling`, `stopAnimation`, `reconcileLayout`, `reset`, `updateLayout`, `renderedImageSize`, `Saver` | `ComicPageViewportState.swift` |
| `ComicReaderCompletion.kt` / `ComicSettledReadingPosition` | `pageIndex`, `resumeAnchorPage`, `segment` | `ComicReaderCompletion.swift` |
| `ComicReaderDisplayTitle.kt` / `ComicReaderTitles` | `title`, `subtitle` | `ComicReaderDisplayTitle.swift` |
| `ComicReaderLaunchPolicy.kt` / `ComicReaderInitialPosition` | `page`, `resumeAnchorPage`, `resumeSegment`, `resumeScrollOffsetRatio` | `ComicReaderLaunchPolicy.swift` |
| `ComicSpreadPlanState.kt` / `ComicSpreadPlanState` | `metadataByPageId` | `ComicSpreadPlanState.swift` |
| `ComicSpreadPlanning.kt` / `ComicSpreadPlanningUpdate` | `metadataByPageId`, `failureCountsByPageId`, `degradedPageIds`, `shouldRetry` | `ComicSpreadPlanning.swift` |
| `ComicSpreadRasterizer.kt` / `ComicSpreadRasterizer` | `rasterize`, `layout` | `ComicSpreadRasterizer.swift` |
| `ComicSpreadRasterizer.kt` / `ComicSpreadRasterLayout` | `canvasSize`, `pages` | `ComicSpreadRasterizer.swift` |
| `ComicSpreadRasterizer.kt` / `ComicSpreadRasterPagePlacement` | `page`, `pageBounds`, `clipBounds`, `sourceWindow`, `destinationBounds` | `ComicSpreadRasterizer.swift` |
| `ComicSpreadRasterizer.kt` / `ComicRasterRect` | `left`, `top`, `width`, `height`, `right`, `bottom`, `hasArea`, `intersect`, `toAndroidRect` | `ComicSpreadRasterizer.swift` |
| `ComicTerminalSwipeNavigation.kt` / `ComicTerminalSwipeGesture` | `readingDirection`, `minDistance`, `horizontalDrag`, `verticalDrag`, `sawMultiplePointers`, `onPointerEvent`, `isForwardSwipeOnRelease` | `ComicTerminalSwipeNavigation.swift` |
| `ComicsContinuousReaderSurface.kt` / `ContinuousVisiblePosition` | `pageIndex`, `offsetRatio` | `ComicsContinuousReaderSurface.swift` |
| `ComicsContinuousReaderSurface.kt` / `ContinuousVisiblePage` | `index`, `offset`, `size` | `ComicsContinuousReaderSurface.swift` |
| `ComicsContinuousReaderSurface.kt` / `ContinuousPositionReporter` | `scrolledSinceReport`, `lastReported`, `onFrame` | `ComicsContinuousReaderSurface.swift` |
| `ComicsReaderSessionAdapter.kt` / `ComicsReaderSessionAdapter` | `sessionStore`, `directionPreferencesStore`, `readerModePreferencesStore`, `scope`, `isHydratedFlow`, `savedPagesFlow`, `savedPreferencesFlow`, `loadPage`, `savePage`, `flushPendingWrites`, `requestFlushPendingWrites`, `loadReadingDirection`, `loadReaderMode`, `observePreferences`, `saveReadingDirection`, `saveReaderMode`, `loadPageFitMode`, `savePageFitMode`, `loadSpreadMode`, `saveSpreadMode`, `loadPageTurnStyle`, `savePageTurnStyle`, `loadSplitWidePages`, `saveSplitWidePages`, `loadResumeAnchorPage`, `saveResumeAnchorPage`, `loadResumeSegment`, `saveResumeSegment`, `loadResumeScrollOffsetRatio`, `saveResumeScrollOffsetRatio` | `ComicsReaderSessionAdapter.swift` |
| `ComicsReaderSpreadLayout.kt` / `ComicPageSegment` | `idSuffix`, `widthFraction`, `sourceWindow`, `rightHalfWidth` | `ComicsReaderSpreadLayout.swift` |
| `ComicsReaderSpreadLayout.kt` / `ComicPageSourceWindow` | `offsetX`, `width`, `height` | `ComicsReaderSpreadLayout.swift` |
| `ComicsReaderSpreadLayout.kt` / `ComicSpreadPage` | `spec`, `segment`, `metadata`, `pageIndex`, `contentDescription` | `ComicsReaderSpreadLayout.swift` |
| `ComicsReaderSpreadLayout.kt` / `ComicPageSpread` | `id`, `pages`, `pageIndexes`, `resumePageIndex`, `progressLabel`, `resumeSegment`, `matchesPosition` | `ComicsReaderSpreadLayout.swift` |
| `ComicsReaderState.kt` / `ComicPageSpec` | `id`, `pageIndex`, `contentDescription` | `ComicsReaderState.swift` |
| `ComicsReaderState.kt` / `ComicPageMetadata` | `width`, `height`, `aspectRatio`, `isWide`, `DefaultWidePageAspectRatioThreshold` | `ComicsReaderState.swift` |
| `ComicsReaderState.kt` / `ComicPagePreviewOptions` | `targetLongEdge`, `maxPixelCount` | `ComicsReaderState.swift` |
| `ComicsReaderState.kt` / `ComicPageLoadResult` | `Success`, `Failure` | `ComicsReaderState.swift` |
| `ComicsReaderState.kt` / `ComicPagePreviewResult` | `Success`, `Unavailable` | `ComicsReaderState.swift` |
| `ComicsReaderState.kt` / `ComicReaderPreferencesSnapshot` | `readerMode`, `readingDirection`, `pageFitMode`, `spreadMode`, `pageTurnStyle`, `splitWidePages`, `resumeAnchorPage`, `resumeSegment`, `resumeScrollOffsetRatio`, `resumeProgressPage` | `ComicsReaderState.swift` |
| `ComicsReaderState.kt` / `ComicReaderProgressStore` | `isHydratedFlow`, `savedPagesFlow`, `loadPage`, `savePage`, `flushPendingWrites`, `requestFlushPendingWrites` | `ComicsReaderState.swift` |
| `ComicsReaderState.kt` / `ComicReaderPreferencesStore` | `isHydratedFlow`, `savedPreferencesFlow`, `observePreferences`, `loadReadingDirection`, `saveReadingDirection`, `loadReaderMode`, `saveReaderMode`, `loadPageFitMode`, `savePageFitMode`, `loadSpreadMode`, `saveSpreadMode`, `loadPageTurnStyle`, `savePageTurnStyle`, `loadSplitWidePages`, `saveSplitWidePages`, `loadResumeAnchorPage`, `saveResumeAnchorPage`, `loadResumeSegment`, `saveResumeSegment`, `loadResumeScrollOffsetRatio`, `saveResumeScrollOffsetRatio` | `ComicsReaderState.swift` |
| `ComicsReaderState.kt` / `ComicPageSource` | `getPages`, `observePages`, `pagesUnavailableDiagnostic`, `observePagesUnavailableDiagnostic`, `observePagePreviewVersion`, `loadPageMetadata`, `loadPageImage`, `loadPagePreview`, `loadPagePreviewMetadata`, `loadCachedPagePreviewMetadata`, `prefetchPagePreviews`, `prefetchAround` | `ComicsReaderState.swift` |
| `ComicsReaderState.kt` / `ComicPagesUnavailableDiagnostic` | `title`, `detail`, `kind` | `ComicsReaderState.swift` |
| `ComicsReaderState.kt` / `ComicsReaderState` | `pageCount`, `currentPage`, `isCurrentPageZoomed`, `readerMode`, `readingDirection`, `pageFitMode`, `spreadMode`, `pageTurnStyle`, `splitWidePages`, `resumeAnchorPage`, `resumeSegment`, `resumeScrollOffsetRatio`, `hasUserNavigated`, `hasExplicitReaderMode`, `hasExplicitReadingDirection`, `hasExplicitPageFitMode`, `hasExplicitSpreadMode`, `hasExplicitPageTurnStyle`, `hasExplicitSplitWidePages`, `hasRestoredResumeAnchor`, `hasRestoredResumeSegment`, `hasRestoredResumeScrollOffsetRatio`, `progressLabel`, `onPageSettled`, `onCurrentPageZoomChanged`, `onReadingDirectionChanged`, `onReaderModeChanged`, `onPageFitModeChanged`, `onSpreadModeChanged`, `onPageTurnStyleChanged`, `onSplitWidePagesChanged`, `onContinuousPositionSettled`, `onContinuousRestoreLanded`, `restorePageIfUnchanged`, `restoreReadingDirectionIfUnchanged`, `restoreReaderModeIfUnchanged`, `restorePageFitModeIfUnchanged`, `restoreSpreadModeIfUnchanged`, `restorePageTurnStyleIfUnchanged`, `restoreSplitWidePagesIfUnchanged`, `restoreResumeAnchorIfUnchanged`, `restoreResumeSegmentIfUnchanged`, `restoreResumeScrollOffsetRatioIfUnchanged`, `syncPageCount`, `saver` | `ComicsReaderState.swift` |
| `ComicsReaderState.kt` / `ComicPageFitMode` | `label` | `ComicsReaderState.swift` |
| `ComicsReaderState.kt` / `ComicSpreadMode` | `label` | `ComicsReaderState.swift` |
| `PersistentComicPagePreviewStore.kt` / `PersistentComicPagePreviewStore` | `rootDirectory`, `ioDispatcher`, `readBytes`, `writeBytes`, `clear`, `previewFile`, `trimToMaxBytes` | `PersistentComicPagePreviewStore.swift` |

### State, flows and work ownership

`ComicsReaderState`, `ComicPageViewportState`, and `ComicPageCurlCompositeCache` are `@MainActor @Observable`. `ComicsReaderSavedState` preserves the ordered saver slots, including the legacy missing page-turn-style entries. `ComicPageViewportSavedState` preserves version 2's normalized offsets and accepts the legacy three-float form. Both are Codable/Sendable and tested through JSON save/restore. Kotlin has no saver for the composite cache, so none was invented.

The adapter receives the caller's `TaskScope`; eager StateFlow projections seed synchronously before initialization returns, then collect source changes. The cold preference flow emits its initial resolved snapshot before starting its collectors, suppresses equal values, and cancels its collection task on termination. No callback takes the emission mutex from `onTermination`. Default interface members remain protocol requirements with default implementations; reduced-argument overloads forward to the requirements.

Cache loads use the existing `AsyncMutex`, per-key in-flight deduplication, generation checks, input-order reassembly, and explicit post-group cancellation checks. Raster/IO work runs in `@concurrent` functions off the main actor. No detached tasks are created. The cache's immutable `CGImage` frame is shared by identity.

## 3. Tests

The checkout contains **130 `@Test` declarations in 19 files**, not the brief's 135. All 130 are ported with the source display names and cases; none are disabled, skipped or intentionally weakened. The following counts are from the files read for this slice.

| Kotlin test file (same Swift basename) | Kotlin | Ported | Skipped |
|---|---:|---:|---:|
| `ComicPageCurlAvailabilityTest.kt` | 5 | 5 | 0 |
| `ComicPageCurlCompositeCacheTest.kt` | 5 | 5 | 0 |
| `ComicPageCurlPagerGestureTest.kt` | 6 | 6 | 0 |
| `ComicPageCurlSheetGeometryTest.kt` | 13 | 13 | 0 |
| `ComicPageImageDecodersTest.kt` | 7 | 7 | 0 |
| `ComicPageNumbersTest.kt` | 3 | 3 | 0 |
| `ComicPagePrefetchWindowTest.kt` | 4 | 4 | 0 |
| `ComicPageViewportStateTest.kt` | 9 | 9 | 0 |
| `ComicReaderDisplayTitleTest.kt` | 6 | 6 | 0 |
| `ComicReaderLaunchPolicyTest.kt` | 5 | 5 | 0 |
| `ComicReaderProgressOrientationTest.kt` | 2 | 2 | 0 |
| `ComicSpreadPreparationTest.kt` | 1 | 1 | 0 |
| `ComicSpreadRasterizerTest.kt` | 7 | 7 | 0 |
| `ComicsReaderChromeLabelsTest.kt` | 1 | 1 | 0 |
| `ComicsReaderInteractionTest.kt` | 24 | 24 | 0 |
| `ComicsReaderPreferencesLabelsTest.kt` | 3 | 3 | 0 |
| `ComicsReaderSessionAdapterTest.kt` | 10 | 10 | 0 |
| `ComicsReaderSessionCodecTest.kt` | 5 | 5 | 0 |
| `ComicsReaderStateTest.kt` | 14 | 14 | 0 |

The Robolectric classes run as native Mac tests: PNG test images use `CGImageDestination`, decoded/rasterized pixels are read through a known sRGB bitmap context, and asynchronous tests use Swift tasks. The composite identity assertion compares the underlying CGImage identity (the Swift composite is a value type) and the load count. Gated sources replace CompletableDeferred/awaitCancellation without changing the assertions.

Added **18** named tests in `AddedComicsParityTests.swift`:

- Raw JPEG bounds with EXIF orientation 6; sampled dimensions within one pixel; garbage input for all decoders; preview JPEG round-trip and four-byte cache accounting.
- All four default 512 MiB cache budgets and clamps.
- RTL double-spread background/left/right pixels; top/bottom image orientation; stitched-edge detection including segment rejection.
- Preview write/read/overwrite/empty write/mtime touch/tmp cleanup/clear; oldest-first trimming at the real 256 MiB limit using two sparse 150 MiB files, without changing production limits.
- Session-flow values before hydration and the first page/preference/hydration update.
- Reader and viewport saved-form JSON round trips.
- Percent half-up boundaries, en dash and middle-dot labels; preview labels and empty-spread error.
- Three-failure degradation and ignored late success.
- RTL gesture callbacks, overlay behavior while zoomed, zero-width taps and zoom accessibility description.
- Kotlin plain/scientific spelling for stored Float ratios, signed zero, infinity and NaN.

No Kotlin fixture runner was supplied in this brief, and the host has no Java runtime (`java -version` reports “Unable to locate a Java Runtime”). Android sources/build were not modified. This proves the supplied test expectations and the additional native cases; it is **not** an independently executed Kotlin JSON-fixture oracle for every public function. No device/simulator rendering, Instruments signpost inspection, or physical gesture test was run.

## 4. Adaptations, deviations and Questions

### Decided platform adaptations

- `ImageBitmap` → `CGImage`; result enums compare images by identity and failure messages by literal UTF-16 value. `ComicImage` supplies identity hashing for ordered image maps.
- ImageIO reads raw pixel properties without EXIF transformation. Sample size remains power-of-two with Double ceil and the Int32 pixel cap. Sample 1 decodes directly; larger samples use an always-created, untransformed thumbnail and immediate caching. Preview JPEG quality is 0.82. iOS previews do not emulate RGB_565; budget accounting is four bytes per pixel. Sampled dimensions may differ by one pixel, as allowed.
- Cache sizing defaults to 512 MiB. The injectable memory parameter and all clamps remain.
- Raster output is 8-bit premultiplied-alpha sRGB, using high interpolation and antialiasing. The canvas is flipped to top-left geometry, with image-local compensation for CoreGraphics image coordinates; clip, background fill and page order match Kotlin. There is no dithering counterpart.
- `ioDispatcher` parameters were dropped from `ComicPageCurlCompositeCache` and `PersistentComicPagePreviewStore`; their IO/raster work uses `@concurrent`. `CoroutineScope` becomes caller-owned `TaskScope`; Compose frame timing comes from `ReaderFrameClock`. The viewport's density argument is dropped, using the existing reader-core point-based fling mapping.
- Android `Build.VERSION` availability is the shared main-actor shader-support check. An optional support override permits the same unsupported/supported branches to be tested on Mac. `sdkInt=32/33` test inputs map to false/true.
- `ComicPageCurlInteraction` must be a class to conform to slice 13's existing `PageCurlDrag: AnyObject`; it remains immutable and has field-wise equality/hash. No core protocol behavior was changed.
- Kotlin illegal arguments/index and malformed saver inputs throw `ComicReaderError` or the existing `ReaderGeometryError`; native Foundation file errors propagate where Kotlin IO errors propagate. Cache failures become nil, with cancellation checked before fallback. There are no production force unwraps, `try!`, `fatalError`, preconditions or unchecked Sendable conformances.
- Persistent previews reuse CoreModel's `URL.moveReplacing(target:)` (POSIX rename replacement), not remove-then-move. Writes use `<sha256>.bin.tmp`, with deferred cleanup. Reads touch mtime and trimming retains the 256 MiB cap.
- Trace intervals use `OSSignposter` with subsystem `com.example.unifiedreader`, category `ComicReader`, and the same static section names. Its wrapper accepts `StaticString` because Apple's interval names are static. `ReaderLeave.comicsTraceName()` retains Kotlin's String values; line 50 must dispatch its three known names to static signpost calls rather than pass a dynamically computed name.
- Float geometry stays Float and `roundToInt` uses half-up rounding, saturating to Int32 and throwing on NaN. Stored Float strings normalize Java's plain/scientific notation thresholds, exponent spelling and special values. Shortest round-trip digits come from Swift; exact equivalence with every legacy JVM float-to-decimal edge case has not been exhaustively verified.
- Private implementation helpers were sometimes folded into their sole caller; their filenames and calculations are retained. The screen maps `ComicContentScale` to its drawing API. No phone-only layout behavior was introduced ahead of line 50.

### Apple-specific APIs relied on

| API | Use / availability |
|---|---|
| `CGImage`, width/height, identity, cropping | Decoded pages, previews and composite frames; macOS + iOS |
| `CGContext`, `CGColorSpace.sRGB`, explicit-space `CGColor`, `CGRect`, bitmap info/alpha flags | Premultiplied raster contexts, crop/clip/fill/draw, transforms, interpolation, antialiasing and pixel readback; macOS + iOS |
| `CGImageSourceCreateWithData`, `CGImageSourceCopyPropertiesAtIndex`, pixel-width/height keys | Raw image bounds; macOS + iOS |
| `CGImageSourceCreateImageAtIndex`, `CGImageSourceCreateThumbnailAtIndex`, thumbnail and immediate-cache keys | Full/sampled decoding with transforms disabled; macOS + iOS |
| `CGImageDestinationCreateWithData`, `CGImageDestinationAddImage`, `CGImageDestinationFinalize`, lossy-quality key; PNG/JPEG UTIs | Preview JPEG and PNG/JPEG test fixtures; macOS + iOS |
| CoreFoundation data/dictionary/string bridging; `NSMutableData` | ImageIO buffers and options; macOS + iOS |
| Foundation `FileManager`, URL, Data, Date and file attributes | Persistent previews and mtime-based trimming; macOS + iOS |
| Observation `@Observable`, `@ObservationIgnored` | Main-actor state/cache observation; macOS + iOS |
| `os.OSSignposter` begin/end intervals | Reader traces; macOS + iOS |
| Existing `isPageCurlShaderSupported()` | Reader-core's Apple shader availability decision, reused unchanged |

No new iOS-only API or UIKit dependency was used. UI modifiers, accessibility bindings and drawing remain line 50; Mac validation does not establish their eventual iOS behavior.

### Questions (Kotlin behaviors preserved)

1. `ComicPageCurlCompositeKey` omits item identity, overlap and metadata; an existing cache can return an earlier image when those change without a key change. Kotlin's screen owns the cache per reader configuration. Line 50 should preserve that ownership and clearing lifecycle.
2. A page degraded after the metadata retry limit ignores a later success. Required-page failures count toward degradation; background failures do not. Preserved, including the added regression test.
3. `splitWidePages` and legacy half-page segment fields remain persisted, while the current spread builder produces full pages and `sanitizeComicResumeSegment` clears legacy segments. Preserved.
4. A preferences map containing only `resumeProgressPage` is treated as no known comic preferences. It is not in the Kotlin presence-key list. Preserved.
5. Empty preview writes preserve the old file; a rename failure is swallowed and the temp file removed; per-key concurrent writers are not serialized. Preserved. Read touches mtime before attempting the bytes read.
6. An empty spread's preview label throws in Kotlin (`first()`); Swift now throws an invalid-argument error rather than trapping or returning a fabricated label.

## 5. Commands and final output

Both required commands completed with exit status 0, using the offline resolved checkout and compiler caches inside `.build`. Neither final log contains a compiler warning or error.


## Fix round 1 (Claude, 2026-12-09)

The review (`reader-comics-logic.md`) found one P2 and two P3. Fixed by Claude directly; no Codex fix round.

- **P2, load bookkeeping kept forever.** `ComicPageCurlCompositeCache.getOrLoad` decremented its per-key caller count
  but never removed a key at zero, so every distinct composite key stayed in `activeLoads` for the cache's
  lifetime, through pruning and `clear()`. The deferred decrement now removes the key when the count reaches zero;
  callers still running or queued keep their entry, so a retained lock is still never replaced under them.
  Regression test `added: finished loads leave no load bookkeeping after pruning and clear` (40 spreads, then
  `clear()`), over an internal `activeLoadKeyCount`; it failed on the old code and passes now.
- **P3, lost `single()`.** The three raster layout tests and the two cache tests now take their one element
  through `kotlinSingle` (in `ComicPageCurlCompositeCacheTest.swift`), which fails the test on zero or several,
  as Kotlin's `single()` does.
- **P3, eventual checks in two adapter tests** (`preferences hydration waits for session and inherited preference
  stores`, `async flush request uses adapter scope`): kept as a timing adaptation, not a behaviour change. The
  Kotlin tests check immediately only because they run the adapter on `Dispatchers.Unconfined`; in the app the
  adapter's scope is the application scope, where Kotlin also delivers the combined hydration and launches the
  flush later. The first value is still synchronous in Swift. Counted as adapted, not weakened.

Tests after the round: `FeatureReaderComicsTests` 149 (130 Kotlin ports, 19 added), all pass.
