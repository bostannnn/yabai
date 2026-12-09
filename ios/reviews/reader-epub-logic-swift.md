# Slice 52 — EPUB reader logic

## 1. Files created or changed

Implemented the Mac-testable EPUB logic and an iOS-only Readium Swift 3.11.1 adapter. No screen or navigator host is implemented. The iOS adapter has been checked against the resolved toolkit source, **not compiled or executed**; simulator validation remains with the reviewer.

- Changed `YabaiKit/Package.swift`: added `FeatureTranslation` and `YabaiUI` to the existing EPUB target and added `FeatureReaderEPUBTests` with the three Readium products conditional on iOS. The existing product, exact package version and conditional target dependencies were retained.
- `FeatureTranslation` supplies `TranslationSession`, `TranslationState` and `ReaderTextSelection`. `YabaiUI` supplies the existing `ReaderPageColor` palette and plain `AppRGBA` values for selection compositing and Readium RGB conversion. No views are added.
- Removed the supplied `YabaiKit/Sources/FeatureReaderEPUB/ReadiumProbe.swift`.
- Created the 31 production Swift files below, 24 test Swift files, and this report.
- **No lower-target member was made public; no lower-target behavior or test was changed.**
- `Package.resolved` was already modified at entry and was not edited. The EPUB package/product/target portions of `Package.swift` were also present at entry; they are not new work from this slice. No Android, design-system, plan, signing, branch or commit changes.

Production files, all under `YabaiKit/Sources/FeatureReaderEPUB/`:

- `EpubChapterPagesLeft.swift`
- `EpubFootnoteSheet.swift`
- `EpubFootnotes.swift`
- `EpubNavigatorSurface.swift`
- `EpubNoteReturn.swift`
- `EpubPageColors.swift`
- `EpubPageCurlGeometry.swift`
- `EpubPageCurlLayer.swift`
- `EpubPageFrame.swift`
- `EpubPageNumbers.swift`
- `EpubProgressLabels.swift`
- `EpubPublicationOpener.swift`
- `EpubPublicationState.swift`
- `EpubReaderChrome.swift`
- `EpubReaderEntry.swift`
- `EpubReaderPreferencesControls.swift`
- `EpubReaderPreferencesModel.swift`
- `EpubReaderPreferencesPane.swift`
- `EpubReaderProgressFlush.swift`
- `EpubReaderSessionCodec.swift`
- `EpubReadiumModel.swift`
- `EpubRestoredLocator.swift`
- `EpubSameFileLinks.swift`
- `EpubSelectionHighlight.swift`
- `EpubSelectionMenu.swift`
- `EpubSpreadMargins.swift`
- `EpubTableOfContentsModel.swift`
- `EpubTableOfContentsSheet.swift`
- `EpubTapAction.swift`
- `ImportedEpubFile.swift`
- `ReadiumEpubAdapter.swift`

Tests are under `YabaiKit/Tests/FeatureReaderEPUBTests/`: one file for each of the 21 Kotlin test files, plus `EpubAddedParityTests.swift`, `ImportedEpubFileAddedTest.swift`, and `ReadiumAdapterTests.swift`. The original opener/missing-file filenames point to their cases in the guarded adapter test file, as requested.

## 2. Kotlin coverage and declaration map

Read all 33 production files and all 21 unit-test files before implementation. Also read the requested plan decisions, Readium open question, architecture rules, design-system entry point and `parity/readers.md` EPUB and closing (a)/(b) sections. Reused the established reader contracts, cancellation mapping, geometry and translation session; this slice introduces no alternative flow/store/mutex implementation.

The table lists every top-level declaration, including private helpers and constants. A type row includes its properties, enum cases, constructors and member methods; the member details after the table make those mappings explicit. Local variables/functions inside a deferred screen or host remain with that entire declaration on line 53. Kotlin locations below are relative to `feature/reader-epub/src/main/java/com/example/unifiedreader/feature/reader/epub/`; Swift filenames are relative to the target directory above.

| Kotlin declaration (file:line) | Destination | Treatment |
|---|---|---|
| `EpubChapterPagesLeft.kt:26` — `List<EpubTocEntry>.epubChapterEndPosition` | `EpubChapterPagesLeft.swift` | Logic/value; behavior retained. |
| `EpubChapterPagesLeft.kt:44` — `epubChapterPagesLeft` | `EpubChapterPagesLeft.swift` | Logic/value; behavior retained. |
| `EpubChapterPagesLeft.kt:66` — `List<EpubResourcePositions>.epubResourceAt` | `EpubChapterPagesLeft.swift` | Logic/value; behavior retained. |
| `EpubChapterPagesLeft.kt:70` — `epubChapterPagesLeftLabel` | `EpubChapterPagesLeft.swift` | Logic/value; behavior retained. |
| `EpubChapterPagesLeft.kt:77` — `epubChapterPagesLeftDescription` | `EpubChapterPagesLeft.swift` | Logic/value; behavior retained. |
| `EpubChapterPagesLeft.kt:88` — `BoxScope.EpubChapterPagesLeft` | **line 53** | Compose screen/component. |
| `EpubChapterPagesLeft.kt:114` — `EpubChapterPagesLeftTag` | `EpubChapterPagesLeft.swift` | Logic/value; behavior retained. |
| `EpubFootnoteSheet.kt:65` — `EpubFootnoteContent` | `EpubFootnoteSheet.swift` | Logic/value; behavior retained. |
| `EpubFootnoteSheet.kt:71` — `EpubFootnoteType` | `EpubFootnoteSheet.swift` | Plain font choice replaces Compose FontFamily; native font resolution is line 53. |
| `EpubFootnoteSheet.kt:79` — `rememberEpubFootnoteType` | **line 53** | Compose screen/component. |
| `EpubFootnoteSheet.kt:102` — `BoxScope.EpubFootnoteCard` | **line 53** | Compose screen/component. |
| `EpubFootnoteSheet.kt:145` — `EpubFootnoteCardBody` | **line 53** | Compose screen/component. |
| `EpubFootnoteSheet.kt:238` — `EpubBaseTextSize` | `EpubFootnoteSheet.swift` | Logic/value; behavior retained. |
| `EpubFootnoteSheet.kt:239` — `EpubFootnoteMaxHeightFraction` | `EpubFootnoteSheet.swift` | Logic/value; behavior retained. |
| `EpubFootnoteSheet.kt:240` — `EpubFootnoteScrimAlpha` | `EpubFootnoteSheet.swift` | Logic/value; behavior retained. |
| `EpubFootnoteSheet.kt:241` — `EpubFootnoteDismissVelocity` | `EpubFootnoteSheet.swift` | Logic/value; behavior retained. |
| `EpubFootnoteSheet.kt:242` — `EpubFootnoteMaxWidth` | `EpubFootnoteSheet.swift` | Logic/value; behavior retained. |
| `EpubFootnoteSheet.kt:243` — `EpubFootnoteDismissDistance` | `EpubFootnoteSheet.swift` | Logic/value; behavior retained. |
| `EpubFootnoteSheet.kt:245` — `EpubFootnoteSheetTag` | `EpubFootnoteSheet.swift` | Logic/value; behavior retained. |
| `EpubFootnotes.kt:21` — `EpubNoteTextMarkerPattern` | `EpubFootnotes.swift` | Logic/value; behavior retained. |
| `EpubFootnotes.kt:24` — `EpubNumberedNoteIdPattern` | `EpubFootnotes.swift` | Logic/value; behavior retained. |
| `EpubFootnotes.kt:28` — `EpubNoteTypes` | `EpubFootnotes.swift` | Logic/value; behavior retained. |
| `EpubFootnotes.kt:29` — `EpubNoteRoles` | `EpubFootnotes.swift` | Logic/value; behavior retained. |
| `EpubFootnotes.kt:30` — `EpubNoteClasses` | `EpubFootnotes.swift` | Logic/value; behavior retained. |
| `EpubFootnotes.kt:31` — `EpubNoteBlockTags` | `EpubFootnotes.swift` | Logic/value; behavior retained. |
| `EpubFootnotes.kt:32` — `EpubContainerTags` | `EpubFootnotes.swift` | Logic/value; behavior retained. |
| `EpubFootnotes.kt:35` — `EpubUnmarkedNoteMaxLength` | `EpubFootnotes.swift` | Logic/value; behavior retained. |
| `EpubFootnotes.kt:37` — `Publication.extractEpubFootnoteOrNull` | **adapter** — `ReadiumEpubAdapter.swift` | Toolkit conversion/resource IO; decisions use the plain model/pure helpers. |
| `EpubFootnotes.kt:50` — `EpubFootnoteHeading` | `EpubFootnotes.swift` | Logic/value; behavior retained. |
| `EpubFootnotes.kt:55` — `epubFootnoteHeading` | `EpubFootnotes.swift` | Logic/value; behavior retained. |
| `EpubFootnotes.kt:64` — `isSameEpubResource` | `EpubFootnotes.swift` | Logic/value; behavior retained. |
| `EpubFootnotes.kt:76` — `extractEpubNoteText` | `EpubFootnotes.swift` | Logic/value; behavior retained. |
| `EpubFootnotes.kt:88` — `extractNoteTextFromDocument` | `EpubFootnotes.swift` | Logic/value; behavior retained. |
| `EpubFootnotes.kt:120` — `extractUnmarkedNoteHtml` | `EpubFootnotes.swift` | Logic/value; behavior retained. |
| `EpubFootnotes.kt:135` — `htmlFootnoteToPlainText` | `EpubFootnotes.swift` | Logic/value; behavior retained. |
| `EpubFootnotes.kt:143` — `Context.openEpubExternalLink` | **line 53** | Android navigator, view, fragment, selection/touch or external-app plumbing. |
| `EpubFootnotes.kt:149` — `Element.isMarkedEpubNote` | `EpubFootnotes.swift` | Logic/value; behavior retained. |
| `EpubFootnotes.kt:159` — `String.tokens` | `EpubFootnotes.swift` | Local tokens helper on EpubNoteElement; Java whitespace and root case mapping. |
| `EpubFootnotes.kt:161` — `Element.normalizedText` | `EpubFootnotes.swift` | Logic/value; behavior retained. |
| `EpubFootnotes.kt:166` — `Element.ancestorsOrSelf` | `EpubFootnotes.swift` | Logic/value; behavior retained. |
| `EpubFootnotes.kt:170` — `Element.findElementById` | `EpubFootnotes.swift` | Logic/value; behavior retained. |
| `EpubFootnotes.kt:183` — `secureDocumentBuilderFactory` | `EpubFootnotes.swift` — `epubParseDocument` | Foundation XMLParser policy replaces JVM factory/feature switches. |
| `EpubFootnotes.kt:193` — `DocumentBuilderFactory.hardenedForBookPages` | `EpubFootnotes.swift` — `epubParseDocument` | Foundation XMLParser policy replaces JVM factory/feature switches. |
| `EpubNavigatorConfiguration.kt:14` — `epubNavigatorFragmentConfiguration` | **line 53** | Android navigator, view, fragment, selection/touch or external-app plumbing. |
| `EpubNavigatorConfiguration.kt:41` — `SelectionBackgroundProperty` | **line 53** | Android navigator, view, fragment, selection/touch or external-app plumbing. |
| `EpubNavigatorConfiguration.kt:44` — `EpubNavigatorFragment.Configuration.addBundledReaderFontDeclarations` | **line 53** | Android navigator, view, fragment, selection/touch or external-app plumbing. |
| `EpubNavigatorConfiguration.kt:107` — `EpubNavigatorFragment.Configuration.addVariableReaderFont` | **line 53** | Android navigator, view, fragment, selection/touch or external-app plumbing. |
| `EpubNavigatorFragmentRestore.kt:14` — `FragmentActivity.installEpubNavigatorRestoreFactory` | **line 53** | Android navigator, view, fragment, selection/touch or external-app plumbing. |
| `EpubNavigatorFragmentRestore.kt:23` — `FragmentActivity.discardRestoredEpubNavigators` | **line 53** | Android navigator, view, fragment, selection/touch or external-app plumbing. |
| `EpubNavigatorSurface.kt:23` — `epubNavigatorContainerLayoutParams` | **line 53** | Android navigator, view, fragment, selection/touch or external-app plumbing. |
| `EpubNavigatorSurface.kt:37` — `FrameLayout.updateEpubNavigatorContainer` | **line 53** | Android navigator, view, fragment, selection/touch or external-app plumbing. |
| `EpubNavigatorSurface.kt:51` — `FrameLayout.LayoutParams.margins` | **line 53** | Android navigator, view, fragment, selection/touch or external-app plumbing. |
| `EpubNavigatorSurface.kt:57` — `FrameLayout.updateEpubStripTapListener` | **line 53** | Android navigator, view, fragment, selection/touch or external-app plumbing. |
| `EpubNavigatorSurface.kt:93` — `Modifier.onEveryTouchDown` | **line 53** | Android navigator, view, fragment, selection/touch or external-app plumbing. |
| `EpubNavigatorSurface.kt:106` — `applyEpubViewportPadding` | `EpubNavigatorSurface.swift` | Pure fixed-layout decision returns an optional script; evaluation is line 53. |
| `EpubNavigatorSurface.kt:116` — `buildEpubViewportPaddingScript` | `EpubNavigatorSurface.swift` | Logic/value; behavior retained. |
| `EpubNavigatorSurface.kt:142` — `EpubLineLengthRem` | `EpubNavigatorSurface.swift` | Logic/value; behavior retained. |
| `EpubNavigatorSurface.kt:148` — `EpubNavigatorResumePoint {` | `EpubNavigatorSurface.swift` | Logic/value; behavior retained. |
| `EpubNavigatorSurface.kt:165` — `isEpubBookEnd` | `EpubNavigatorSurface.swift` | Logic/value; behavior retained. |
| `EpubNavigatorSurface.kt:177` — `EpubScrolledToResourceEndScript` | `EpubNavigatorSurface.swift` | Logic/value; behavior retained. |
| `EpubNoteReturn.kt:22` — `EpubNoteReturn` | `EpubNoteReturn.swift` | Logic/value; behavior retained. |
| `EpubNoteReturn.kt:30` — `EpubNoteNavigationRequest` | `EpubNoteReturn.swift` | Logic/value; behavior retained. |
| `EpubNoteReturn.kt:36` — `EpubLocatorNavigationRequest` | `EpubNoteReturn.swift` | Logic/value; behavior retained. |
| `EpubNoteReturn.kt:47` — `EpubNoteReturnEffects` | **line 53** | Compose screen/component. |
| `EpubNoteReturn.kt:84` — `epubNoteReturnLabel` | `EpubNoteReturn.swift` | Logic/value; behavior retained. |
| `EpubNoteReturn.kt:87` — `EpubNavigatorFragment.markEpubNote` | **line 53** | Android navigator, view, fragment, selection/touch or external-app plumbing. |
| `EpubNoteReturn.kt:103` — `EpubNoteMarkGroup` | `EpubNoteReturn.swift` | Logic/value; behavior retained. |
| `EpubNoteReturn.kt:104` — `EpubNoteMarkDelayMillis` | `EpubNoteReturn.swift` | Logic/value; behavior retained. |
| `EpubNoteReturn.kt:105` — `EpubNoteMarkMillis` | `EpubNoteReturn.swift` | Logic/value; behavior retained. |
| `EpubPageColors.kt:7` — `EpubResolvedPageColor` | `EpubPageColors.swift` | Logic/value; behavior retained. |
| `EpubPageColors.kt:13` — `readerPageColorOrNull` | `EpubPageColors.swift` | Logic/value; behavior retained. |
| `EpubPageColors.kt:23` — `defaultEpubPageColor` | `EpubPageColors.swift` | Logic/value; behavior retained. |
| `EpubPageColors.kt:33` — `resolveRestoredPageColor` | `EpubPageColors.swift` | Logic/value; behavior retained. |
| `EpubPageColors.kt:48` — `ReaderPageColor.curlBack` | `EpubPageColors.swift` | Logic/value; behavior retained. |
| `EpubPageCurlGeometry.kt:15` — `resolveEpubPageCurlTurn` | `EpubPageCurlGeometry.swift` | Logic/value; behavior retained. |
| `EpubPageCurlLayer.kt:62` — `EpubPageCurlHost {` | **line 53** | Android navigator, view, fragment, selection/touch or external-app plumbing. |
| `EpubPageCurlLayer.kt:153` — `EpubPageCurlSession` | **line 53** | Android navigator, view, fragment, selection/touch or external-app plumbing. |
| `EpubPageCurlLayer.kt:176` — `EpubPageCurlLayer` | **line 53** | Compose screen/component. |
| `EpubPageCurlLayer.kt:304` — `View.findPageWebView` | **line 53** | Android navigator, view, fragment, selection/touch or external-app plumbing. |
| `EpubPageCurlLayer.kt:316` — `View.captureForPageCurl` | **line 53** | Android navigator, view, fragment, selection/touch or external-app plumbing. |
| `EpubPageCurlLayer.kt:337` — `View.invalidateTree` | **line 53** | Android navigator, view, fragment, selection/touch or external-app plumbing. |
| `EpubPageCurlLayer.kt:348` — `EpubPageChangeTimeoutMillis` | `EpubPageCurlLayer.swift` | Logic/value; behavior retained. |
| `EpubPageCurlLayer.kt:349` — `EpubPageCurlSurfaceTag` | `EpubPageCurlLayer.swift` | Logic/value; behavior retained. |
| `EpubPageCurlLayer.kt:351` — `EpubColumnCountScript` | `EpubPageCurlLayer.swift` | Logic/value; behavior retained. |
| `EpubPageFrame.kt:34` — `EpubViewportSpacing` | `EpubPageFrame.swift` | Logic/value; behavior retained. |
| `EpubPageFrame.kt:40` — `epubViewportSpacing` | `EpubPageFrame.swift` | Logic/value; behavior retained. |
| `EpubPageFrame.kt:49` — `currentEpubViewportSpacing` | **line 53** | Compose screen/component. |
| `EpubPageFrame.kt:60` — `buildEpubPageHeads` | `EpubPageFrame.swift` | Logic/value; behavior retained. |
| `EpubPageFrame.kt:73` — `BoxScope.EpubPageHeads` | **line 53** | Compose screen/component. |
| `EpubPageFrame.kt:111` — `EpubFrameLocation` | `EpubPageFrame.swift` | Logic/value; behavior retained. |
| `EpubPageFrame.kt:125` — `BoxScope.EpubPageFrameLabels` | **line 53** | Compose screen/component. |
| `EpubPageFrame.kt:188` — `EpubPageHeadSideInset` | `EpubPageFrame.swift` | Logic/value; behavior retained. |
| `EpubPageFrame.kt:190` — `EpubPageHeadsTag` | `EpubPageFrame.swift` | Logic/value; behavior retained. |
| `EpubPageNumbers.kt:24` — `EpubResourcePositions` | `EpubPageNumbers.swift` | Logic/value; behavior retained. |
| `EpubPageNumbers.kt:29` — `List<List<Locator>>.toEpubResourcePositions` | `EpubPageNumbers.swift` | Logic/value; behavior retained. |
| `EpubPageNumbers.kt:41` — `EpubResourcePage` | `EpubPageNumbers.swift` | Logic/value; behavior retained. |
| `EpubPageNumbers.kt:53` — `epubSecondSpreadPage` | `EpubPageNumbers.swift` | Logic/value; behavior retained. |
| `EpubPageNumbers.kt:72` — `Publication.buildEpubPageNumbers` | `EpubPageNumbers.swift` | Logic/value; behavior retained. |
| `EpubPageNumbers.kt:86` — `Publication.isEpubReflowableSpread` | `EpubPageNumbers.swift` | Logic/value; behavior retained. |
| `EpubPageNumbers.kt:90` — `Publication.epubSecondSpreadPage` | `EpubPageNumbers.swift` | Logic/value; behavior retained. |
| `EpubPageNumbers.kt:105` — `buildEpubPageNumbers` | `EpubPageNumbers.swift` | Logic/value; behavior retained. |
| `EpubPageNumbers.kt:124` — `epubPageNumberLabel` | `EpubPageNumbers.swift` | Logic/value; behavior retained. |
| `EpubPageNumbers.kt:128` — `BoxScope.EpubPageNumbers` | **line 53** | Compose screen/component. |
| `EpubPageNumbers.kt:148` — `LeftPageCenter` | `EpubPageNumbers.swift` | Logic/value; behavior retained. |
| `EpubPageNumbers.kt:149` — `RightPageCenter` | `EpubPageNumbers.swift` | Logic/value; behavior retained. |
| `EpubPageNumbers.kt:151` — `EpubPageNumbersTag` | `EpubPageNumbers.swift` | Logic/value; behavior retained. |
| `EpubPageNumbers.kt:154` — `EpubSecondColumnBlankScript` | `EpubPageNumbers.swift` | Logic/value; behavior retained. |
| `EpubProgressLabels.kt:5` — `buildEpubPercentLabel` | `EpubProgressLabels.swift` | Logic/value; behavior retained. |
| `EpubProgressLabels.kt:14` — `epubDockProgress` | `EpubProgressLabels.swift` | Logic/value; behavior retained. |
| `EpubProgressLabels.kt:25` — `BeforeLastPageMaxProgress` | `EpubProgressLabels.swift` | Logic/value; behavior retained. |
| `EpubProgressLabels.kt:28` — `buildEpubDockPositionLabel` | `EpubProgressLabels.swift` | Logic/value; behavior retained. |
| `EpubPublicationOpener.kt:18` — `EpubPublicationState {` | `EpubPublicationState.swift` | Logic/value; behavior retained. |
| `EpubPublicationOpener.kt:34` — `openEpubPublication` | **adapter** — `EpubPublicationOpener.swift` | Toolkit opening; parser API deviation explained below. |
| `EpubReaderChrome.kt:21` — `EpubReaderChrome` | **line 53** | Compose screen/component. |
| `EpubReaderChrome.kt:84` — `epubReaderSubtitle` | `EpubReaderChrome.swift` | Logic/value; behavior retained. |
| `EpubReaderEntry.kt:63` — `EpubReaderScreen` | **line 53** | Compose screen/component. |
| `EpubReaderEntry.kt:706` — `Publication.readingOrderPositionFor` | `EpubReaderEntry.swift` | Logic/value; behavior retained. |
| `EpubReaderEntry.kt:710` — `Publication.readingOrderIndexOf` | `EpubReaderEntry.swift` | Logic/value; behavior retained. |
| `EpubReaderEntry.kt:719` — `EpubReaderSurfaceTag` | `EpubReaderEntry.swift` | Logic/value; behavior retained. |
| `EpubReaderEntry.kt:720` — `EpubReaderOverlayTag` | `EpubReaderEntry.swift` | Logic/value; behavior retained. |
| `EpubReaderEntry.kt:721` — `EpubReaderViewportTag` | `EpubReaderEntry.swift` | Logic/value; behavior retained. |
| `EpubReaderEntry.kt:723` — `EpubLabeledOption {` | `EpubReaderEntry.swift` | Logic/value; behavior retained. |
| `EpubReaderEntry.kt:727` — `EpubInitialLocatorState {` | `EpubReaderEntry.swift` | Logic/value; behavior retained. |
| `EpubReaderEntry.kt:735` — `ReaderProgressSnapshot?.needsEpubProgressionLocator` | `EpubReaderEntry.swift` | Logic/value; behavior retained. |
| `EpubReaderEntry.kt:741` — `buildCurrentReaderLocator` | `EpubReaderEntry.swift` | Logic/value; behavior retained. |
| `EpubReaderEntry.kt:756` — `EpubNavigationRequest {` | `EpubReaderEntry.swift` | Logic/value; behavior retained. |
| `EpubReaderEntry.kt:760` — `EpubProgressSeekRequest` | `EpubReaderEntry.swift` | Logic/value; behavior retained. |
| `EpubReaderEntry.kt:765` — `EpubTocNavigationRequest` | `EpubReaderEntry.swift` | Logic/value; behavior retained. |
| `EpubReaderEntry.kt:770` — `defaultEpubLayoutMode` | `EpubReaderEntry.swift` | Logic/value; behavior retained. |
| `EpubReaderFactory.kt:14` — `epubReaderFactory` | **line 53** | Android navigator, view, fragment, selection/touch or external-app plumbing. |
| `EpubReaderPreferencesControls.kt:37` — `EpubFontPicker` | **line 53** | Compose screen/component. |
| `EpubReaderPreferencesControls.kt:64` — `rememberEpubFontPreviewFamily` | **line 53** | Compose screen/component. |
| `EpubReaderPreferencesControls.kt:84` — `EpubPublisherTypographySummary` | **line 53** | Compose screen/component. |
| `EpubReaderPreferencesControls.kt:94` — `EpubPublisherSpacingSummary` | **line 53** | Compose screen/component. |
| `EpubReaderPreferencesControls.kt:103` — `EpubSelectableRowGroup` | **line 53** | Compose screen/component. |
| `EpubReaderPreferencesControls.kt:119` — `EpubSelectableRow` | **line 53** | Compose screen/component. |
| `EpubReaderPreferencesControls.kt:192` — `EpubSummaryRow` | **line 53** | Compose screen/component. |
| `EpubReaderPreferencesControls.kt:219` — `EpubSectionLabel` | **line 53** | Compose screen/component. |
| `EpubReaderPreferencesControls.kt:228` — `formatEpubFontSizeValue` | `EpubReaderPreferencesControls.swift` | Logic/value; behavior retained. |
| `EpubReaderPreferencesModel.kt:8` — `EpubPagesChoice` | `EpubReaderPreferencesModel.swift` | Logic/value; behavior retained. |
| `EpubReaderPreferencesModel.kt:18` — `epubPagesChoice` | `EpubReaderPreferencesModel.swift` | Logic/value; behavior retained. |
| `EpubReaderPreferencesModel.kt:28` — `epubTypographyModeLabel` | `EpubReaderPreferencesModel.swift` | Logic/value; behavior retained. |
| `EpubReaderPreferencesModel.kt:34` — `epubTextAlignLabel` | `EpubReaderPreferencesModel.swift` | Logic/value; behavior retained. |
| `EpubReaderPreferencesModel.kt:40` — `EpubFontSizeMin` | `EpubReaderPreferencesModel.swift` | Logic/value; behavior retained. |
| `EpubReaderPreferencesModel.kt:41` — `EpubFontSizeMax` | `EpubReaderPreferencesModel.swift` | Logic/value; behavior retained. |
| `EpubReaderPreferencesModel.kt:42` — `EpubFontSizeStep` | `EpubReaderPreferencesModel.swift` | Logic/value; behavior retained. |
| `EpubReaderPreferencesModel.kt:45` — `stepEpubFontSize` | `EpubReaderPreferencesModel.swift` | Logic/value; behavior retained. |
| `EpubReaderPreferencesModel.kt:50` — `canStepEpubFontSize` | `EpubReaderPreferencesModel.swift` | Logic/value; behavior retained. |
| `EpubReaderPreferencesModel.kt:54` — `EpubStep` | `EpubReaderPreferencesModel.swift` | Logic/value; behavior retained. |
| `EpubReaderPreferencesModel.kt:60` — `List<EpubStep>.nearest` | `EpubReaderPreferencesModel.swift` | Logic/value; behavior retained. |
| `EpubReaderPreferencesModel.kt:63` — `EpubMarginSteps` | `EpubReaderPreferencesModel.swift` | Logic/value; behavior retained. |
| `EpubReaderPreferencesModel.kt:66` — `EpubParagraphSpacingSteps` | `EpubReaderPreferencesModel.swift` | Logic/value; behavior retained. |
| `EpubReaderPreferencesModel.kt:74` — `EpubParagraphIndentSteps` | `EpubReaderPreferencesModel.swift` | Logic/value; behavior retained. |
| `EpubReaderPreferencesModel.kt:81` — `EpubLineHeightMin` | `EpubReaderPreferencesModel.swift` | Logic/value; behavior retained. |
| `EpubReaderPreferencesModel.kt:82` — `EpubLineHeightMax` | `EpubReaderPreferencesModel.swift` | Logic/value; behavior retained. |
| `EpubReaderPreferencesModel.kt:85` — `snapEpubLineHeight` | `EpubReaderPreferencesModel.swift` | Logic/value; behavior retained. |
| `EpubReaderPreferencesModel.kt:89` — `formatEpubLineHeight` | `EpubReaderPreferencesModel.swift` | Logic/value; behavior retained. |
| `EpubReaderPreferencesPane.kt:65` — `ColumnScope.EpubPreferencesPaneContent` | **line 53** | Compose screen/component. |
| `EpubReaderPreferencesPane.kt:229` — `EpubTextSection` | **line 53** | Compose screen/component. |
| `EpubReaderPreferencesPane.kt:285` — `EpubLayoutSection` | **line 53** | Compose screen/component. |
| `EpubReaderPreferencesPane.kt:334` — `EpubStepRow` | **line 53** | Compose screen/component. |
| `EpubReaderPreferencesPane.kt:352` — `EpubFontRow` | **line 53** | Compose screen/component. |
| `EpubReaderPreferencesPane.kt:390` — `EpubPageColorSwatches` | **line 53** | Compose screen/component. |
| `EpubReaderPreferencesPane.kt:415` — `EpubPageColorSwatch` | **line 53** | Compose screen/component. |
| `EpubReaderPreferencesPane.kt:467` — `EpubSettingsSectionLabel` | **line 53** | Compose screen/component. |
| `EpubReaderPreferencesPane.kt:478` — `EpubPreferencesSheetTag` | `EpubReaderPreferencesPane.swift` | Logic/value; behavior retained. |
| `EpubReaderPreferencesPane.kt:480` — `EpubPreferencesTab` | `EpubReaderPreferencesPane.swift` | Logic/value; behavior retained. |
| `EpubReaderPreferencesSheet.kt:19` — `EpubPreferencesSheet` | **line 53** | Compose screen/component. |
| `EpubReaderProgressFlush.kt:9` — `shouldFlushEpubReaderProgress` | `EpubReaderProgressFlush.swift` | Logic/value; behavior retained. |
| `EpubReaderSessionCodec.kt:24` — `EpubTypographyModeKey` | `EpubReaderSessionCodec.swift` | Logic/value; behavior retained. |
| `EpubReaderSessionCodec.kt:25` — `EpubFontFamilyKey` | `EpubReaderSessionCodec.swift` | Logic/value; behavior retained. |
| `EpubReaderSessionCodec.kt:26` — `EpubFontSizeKey` | `EpubReaderSessionCodec.swift` | Logic/value; behavior retained. |
| `EpubReaderSessionCodec.kt:27` — `EpubLineHeightKey` | `EpubReaderSessionCodec.swift` | Logic/value; behavior retained. |
| `EpubReaderSessionCodec.kt:28` — `EpubPageMarginsKey` | `EpubReaderSessionCodec.swift` | Logic/value; behavior retained. |
| `EpubReaderSessionCodec.kt:29` — `EpubParagraphSpacingKey` | `EpubReaderSessionCodec.swift` | Logic/value; behavior retained. |
| `EpubReaderSessionCodec.kt:30` — `EpubParagraphIndentKey` | `EpubReaderSessionCodec.swift` | Logic/value; behavior retained. |
| `EpubReaderSessionCodec.kt:31` — `EpubTextAlignKey` | `EpubReaderSessionCodec.swift` | Logic/value; behavior retained. |
| `EpubReaderSessionCodec.kt:32` — `EpubThemeKey` | `EpubReaderSessionCodec.swift` | Logic/value; behavior retained. |
| `EpubReaderSessionCodec.kt:33` — `EpubThemeOverrideKey` | `EpubReaderSessionCodec.swift` | Logic/value; behavior retained. |
| `EpubReaderSessionCodec.kt:34` — `EpubLayoutModeKey` | `EpubReaderSessionCodec.swift` | Logic/value; behavior retained. |
| `EpubReaderSessionCodec.kt:35` — `EpubLayoutOverrideKey` | `EpubReaderSessionCodec.swift` | Logic/value; behavior retained. |
| `EpubReaderSessionCodec.kt:36` — `EpubPageTurnStyleKey` | `EpubReaderSessionCodec.swift` | Logic/value; behavior retained. |
| `EpubReaderSessionCodec.kt:38` — `EpubReaderPreferences` | `EpubReaderSessionCodec.swift` | Logic/value; behavior retained. |
| `EpubReaderSessionCodec.kt:55` — `restoreEpubPreferences` | `EpubReaderSessionCodec.swift` | Logic/value; behavior retained. |
| `EpubReaderSessionCodec.kt:108` — `buildEpubPreferencesMap` | `EpubReaderSessionCodec.swift` | Logic/value; behavior retained. |
| `EpubReaderSessionCodec.kt:126` — `EpubReaderPreferences.toNavigatorPreferences` | **adapter** — `ReadiumEpubAdapter.swift` | Toolkit conversion/resource IO; decisions use the plain model/pure helpers. |
| `EpubReaderSessionCodec.kt:157` — `ReaderProgressSnapshot.toReadiumLocator` | `EpubReaderSessionCodec.swift` | Logic/value; behavior retained. |
| `EpubReaderSessionCodec.kt:163` — `buildReaderLocator` | `EpubReaderSessionCodec.swift` | Logic/value; behavior retained. |
| `EpubReaderSessionCodec.kt:173` — `deserializeLocator` | `EpubReaderSessionCodec.swift` | Logic/value; behavior retained. |
| `EpubReaderSessionCodec.kt:181` — `ReadingOrderIndexKey` | `EpubReaderSessionCodec.swift` | Logic/value; behavior retained. |
| `EpubReaderSessionCodec.kt:183` — `Locator.withReadingOrderIndex` | `EpubReaderSessionCodec.swift` | Logic/value; behavior retained. |
| `EpubReaderSessionCodec.kt:195` — `epubReadingOrderIndexOf` | `EpubReaderSessionCodec.swift` | Logic/value; behavior retained. |
| `EpubReaderSessionCodec.kt:206` — `EpubTypographyMode` | `EpubReaderSessionCodec.swift` | Logic/value; behavior retained. |
| `EpubReaderSessionCodec.kt:213` — `EpubReaderFontFamily` | `EpubReaderSessionCodec.swift` | Logic/value; behavior retained. |
| `EpubReaderSessionCodec.kt:254` — `EpubReaderFontFamily.toReadiumFontFamily` | **adapter** — `ReadiumEpubAdapter.swift` | Toolkit conversion/resource IO; decisions use the plain model/pure helpers. |
| `EpubReaderSessionCodec.kt:256` — `EpubReaderFontCategory` | `EpubReaderSessionCodec.swift` | Logic/value; behavior retained. |
| `EpubReaderSessionCodec.kt:264` — `EpubReaderTextAlign` | `EpubReaderSessionCodec.swift` | Logic/value; behavior retained. |
| `EpubReaderSessionCodec.kt:272` — `EpubReaderTextAlign.toReadiumTextAlign` | **adapter** — `ReadiumEpubAdapter.swift` | Toolkit conversion/resource IO; decisions use the plain model/pure helpers. |
| `EpubReaderSessionCodec.kt:278` — `EpubReaderLayoutMode` | `EpubReaderSessionCodec.swift` | Logic/value; behavior retained. |
| `EpubRestoredLocator.kt:21` — `Publication.resolveEpubRestoredLocator` | `EpubRestoredLocator.swift` | Logic/value; behavior retained. |
| `EpubRestoredLocator.kt:36` — `List<Link>.epubResourceFor` | `EpubRestoredLocator.swift` | Logic/value; behavior retained. |
| `EpubRestoredLocator.kt:47` — `Url.epubResourcePath` | `EpubReadiumModel.swift` | Plain-string URL boundary helper. |
| `EpubRestoredLocator.kt:55` — `ReaderProgressSnapshot.toReadingOrderStartLocator` | `EpubRestoredLocator.swift` | Logic/value; behavior retained. |
| `EpubRestoredLocator.kt:63` — `ReaderProgressSnapshot.toProgressionFallbackLocator` | `EpubRestoredLocator.swift` | Logic/value; behavior retained. |
| `EpubSameFileLinks.kt:15` — `EpubSameFileLinkBridgeName` | `EpubSameFileLinks.swift` | Logic/value; behavior retained. |
| `EpubSameFileLinks.kt:18` — `EpubSameFileLinksScript` | `EpubSameFileLinks.swift` | Logic/value; behavior retained. |
| `EpubSameFileLinks.kt:40` — `EpubSameFileLinkBridge` | `EpubSameFileLinks.swift` | Logic/value; behavior retained. |
| `EpubSameFileLinks.kt:51` — `epubSameFileLink` | `EpubSameFileLinks.swift` | Logic/value; behavior retained. |
| `EpubSelectionHighlight.kt:12` — `EpubSelectionHighlight {` | `EpubSelectionHighlight.swift` | Logic/value; behavior retained. |
| `EpubSelectionMenu.kt:33` — `EpubSelectionTranslation` | `EpubSelectionMenu.swift` | Logic/value; behavior retained. |
| `EpubSelectionMenu.kt:42` — `epubSelectionTranslation` | `EpubSelectionMenu.swift` | Logic/value; behavior retained. |
| `EpubSelectionMenu.kt:70` — `EpubSelectionActionModeCallback` | **line 53** | Android navigator, view, fragment, selection/touch or external-app plumbing. |
| `EpubSelectionMenu.kt:119` — `EpubSelectionFollower` | **line 53** | Android navigator, view, fragment, selection/touch or external-app plumbing. |
| `EpubSelectionMenu.kt:199` — `CoroutineScope.withCurrentSelection` | **line 53** | Android navigator, view, fragment, selection/touch or external-app plumbing. |
| `EpubSelectionMenu.kt:229` — `Context.copyToClipboard` | **line 53** | Android navigator, view, fragment, selection/touch or external-app plumbing. |
| `EpubSelectionMenu.kt:238` — `Modifier.observeEpubPageTouches` | **line 53** | Android navigator, view, fragment, selection/touch or external-app plumbing. |
| `EpubSpreadMargins.kt:17` — `usesEpubSpreadMargins` | `EpubSpreadMargins.swift` | Logic/value; behavior retained. |
| `EpubSpreadMargins.kt:27` — `epubSpreadSideStrip` | `EpubSpreadMargins.swift` | Logic/value; behavior retained. |
| `EpubSpreadMargins.kt:38` — `Publication.epubSpreadSideStrip` | **line 53** | Compose screen/component. |
| `EpubSpreadMargins.kt:48` — `EpubSpreadPageGutterPx` | `EpubSpreadMargins.swift` | Logic/value; behavior retained. |
| `EpubSpreadMargins.kt:50` — `EpubSpreadMaxPageMargins` | `EpubSpreadMargins.swift` | Logic/value; behavior retained. |
| `EpubSpreadMargins.kt:53` — `EpubSpreadMarginsMinWindowWidthDp` | `EpubSpreadMargins.swift` | Logic/value; behavior retained. |
| `EpubTableOfContentsModel.kt:8` — `Publication.buildEpubBookProgress` | `EpubTableOfContentsModel.swift` | Logic/value; behavior retained. |
| `EpubTableOfContentsModel.kt:42` — `Publication.buildEpubTocEntries` | `EpubTableOfContentsModel.swift` | Logic/value; behavior retained. |
| `EpubTableOfContentsModel.kt:53` — `Publication.buildEpubTocEntries` | `EpubTableOfContentsModel.swift` | Logic/value; behavior retained. |
| `EpubTableOfContentsModel.kt:85` — `Link.flattenEpubTocLinks` | `EpubTableOfContentsModel.swift` | Logic/value; behavior retained. |
| `EpubTableOfContentsModel.kt:88` — `List<Double>.toChapterMarks` | `EpubTableOfContentsModel.swift` | Logic/value; behavior retained. |
| `EpubTableOfContentsModel.kt:95` — `List<EpubTocEntry>.currentEpubChapterTitle` | `EpubTableOfContentsModel.swift` | Logic/value; behavior retained. |
| `EpubTableOfContentsModel.kt:100` — `List<EpubTocEntry>.activeEpubTocEntry` | `EpubTableOfContentsModel.swift` | Logic/value; behavior retained. |
| `EpubTableOfContentsModel.kt:116` — `EpubTocChapterPosition` | `EpubTableOfContentsModel.swift` | Logic/value; behavior retained. |
| `EpubTableOfContentsModel.kt:126` — `List<EpubTocEntry>.epubTocChapterPosition` | `EpubTableOfContentsModel.swift` | Logic/value; behavior retained. |
| `EpubTableOfContentsModel.kt:142` — `List<EpubTocEntry>.epubReaderChapterPosition` | `EpubTableOfContentsModel.swift` | Logic/value; behavior retained. |
| `EpubTableOfContentsModel.kt:163` — `List<EpubTocEntry>.epubTocChapterEntry` | `EpubTableOfContentsModel.swift` | Logic/value; behavior retained. |
| `EpubTableOfContentsModel.kt:177` — `List<EpubTocEntry>.epubTocEntryFraction` | `EpubTableOfContentsModel.swift` | Logic/value; behavior retained. |
| `EpubTableOfContentsModel.kt:200` — `List<EpubTocEntry>.epubTocChapterIndices` | `EpubTableOfContentsModel.swift` | Logic/value; behavior retained. |
| `EpubTableOfContentsModel.kt:218` — `List<EpubTocEntry>.epubTocSubtreeEnd` | `EpubTableOfContentsModel.swift` | Logic/value; behavior retained. |
| `EpubTableOfContentsModel.kt:224` — `EpubTocEntry.isEpubTocEntryFinished` | `EpubTableOfContentsModel.swift` | Logic/value; behavior retained. |
| `EpubTableOfContentsModel.kt:230` — `EpubBookProgress` | `EpubTableOfContentsModel.swift` | Logic/value; behavior retained. |
| `EpubTableOfContentsModel.kt:237` — `EpubTocEntry` | `EpubTableOfContentsModel.swift` | Logic/value; behavior retained. |
| `EpubTableOfContentsModel.kt:247` — `EpubTocPositionMetadata` | `EpubTableOfContentsModel.swift` | Logic/value; behavior retained. |
| `EpubTableOfContentsModel.kt:252` — `EpubTocProgressEpsilon` | `EpubTableOfContentsModel.swift` | Logic/value; behavior retained. |
| `EpubTableOfContentsSheet.kt:51` — `EpubTableOfContentsSheet` | **line 53** | Compose screen/component. |
| `EpubTableOfContentsSheet.kt:139` — `EpubTableOfContentsRow` | **line 53** | Compose screen/component. |
| `EpubTableOfContentsSheet.kt:212` — `epubTocSubtitle` | `EpubTableOfContentsSheet.swift` | Logic/value; behavior retained. |
| `EpubTableOfContentsSheet.kt:222` — `epubTocThroughLabel` | `EpubTableOfContentsSheet.swift` | Logic/value; behavior retained. |
| `EpubTableOfContentsSheet.kt:224` — `tocRowIndent` | `EpubTableOfContentsSheet.swift` | Logic/value; behavior retained. |
| `EpubTableOfContentsSheet.kt:226` — `EpubTocRowHeight` | `EpubTableOfContentsSheet.swift` | Logic/value; behavior retained. |
| `EpubTableOfContentsSheet.kt:229` — `EpubTocRowsAboveActive` | `EpubTableOfContentsSheet.swift` | Logic/value; behavior retained. |
| `EpubTableOfContentsSheet.kt:231` — `EpubTocSheetTag` | `EpubTableOfContentsSheet.swift` | Logic/value; behavior retained. |
| `EpubTapAction.kt:6` — `EpubTapAction {` | `EpubTapAction.swift` | Logic/value; behavior retained. |
| `EpubTapAction.kt:13` — `resolveEpubTapAction` | `EpubTapAction.swift` | Logic/value; behavior retained. |
| `ImportedEpubFile.kt:12` — `prepareImportedEpubFile` | `ImportedEpubFile.swift` | URL/FileHandle copy on @concurrent executor; cache root is injected. |
| `ReadiumEpubNavigatorHost.kt:56` — `ReadiumEpubNavigatorHost` | **line 53** | Compose screen/component. |
| `ReadiumEpubNavigatorHost.kt:471` — `EpubPageTaps {` | **line 53** | Android navigator, view, fragment, selection/touch or external-app plumbing. |

Type-member coverage:

| Owner | Members and mapping |
|---|---|
| `EpubPagesChoice`, `EpubTypographyMode`, `EpubReaderTextAlign`, `EpubReaderLayoutMode`, `EpubPreferencesTab`, `EpubTapAction`, `EpubReaderFontCategory` | All original cases and labels retained; layout/category values retained. |
| `EpubReaderFontFamily` | All 13 cases, `label`, `readiumName`, `category`, `previewAssetPath` retained. Toolkit construction is in the adapter. |
| `EpubReaderPreferences`, `EpubStep`, `EpubResolvedPageColor` | All stored settings/fields/defaults retained. |
| `EpubSelectionHighlight` | `color`, `css`, `over` retained using kit RGBA values and Float compositing. |
| `EpubSameFileLinkBridge` | `resource`, callback, initializer and `onLink` retained as a plain class; JavaScript-interface annotation has no Mac equivalent. |
| `EpubNavigatorResumePoint` | Removed-locator storage, `startLocator`, `onNavigatorRemoved` retained, with main-actor observable ownership. |
| `EpubFootnoteContent`, `EpubFootnoteType`, `EpubFootnoteHeading` | Body/endnote link, font/size/height, title/text fields retained; native font handle replaced by the font-choice enum. |
| `EpubNoteReturn`, navigation request structs | Locator/page/progress/note href and request ids/links/progress retained. `EpubNavigationRequest.id` is a protocol requirement. |
| `EpubLabeledOption` | `label` protocol requirement; enums retain value identity. |
| `EpubInitialLocatorState` | `Loading`, `Ready(locator?)` retained. |
| `EpubPublicationState` | `Loading`, `Ready(publication)`, `Error(failure)` retained; generic payload avoids importing Readium on Mac. |
| `EpubViewportSpacing`, `EpubFrameLocation`, `EpubResourcePositions`, `EpubResourcePage` | All source fields/defaults retained; dp values become Float points pending screen conversion. |
| `EpubTocChapterPosition`, `EpubBookProgress`, `EpubTocEntry`, `EpubTocPositionMetadata` | All fields/defaults retained; `isEpubTocEntryFinished` is a method. Both `buildEpubTocEntries` overloads retained. |
| `EpubSelectionTranslation` | `openOnSelect`, `isOpen`, `onTranslate`, `onFollow`, `onCleared` retained. Callbacks run on the main actor and call the existing TranslationSession. |
| Deferred classes `EpubPageCurlHost`, `EpubPageCurlSession`, `EpubSelectionActionModeCallback`, `EpubSelectionFollower`, `EpubPageTaps` | Entire classes, including constructors, fields, nested helpers, lifecycle/capture/selection/touch methods and overrides, remain line 53. |

### Plain-model seams and test inputs

All boundary types are together in `EpubReadiumModel.swift`; logic never imports Readium. Service answers are deliberately data, not a second implementation of Readium's navigation algorithms.

| Toolkit input/service | Plain model / adapter action | Test data and derivation |
|---|---|---|
| `Publication.readingOrder`, TOC links | `readingOrder`, `tableOfContents`; recursive `EpubLink` href/type/title/children conversion | Original restored-locator tests use the exact manifest href lists; original page-number tests use the single chapter link. TOC tests already construct entries directly. |
| Publication metadata | `EpubMetadata.readingProgression`, `layout`, `languages` | Original page-number cases explicitly specify fixed layout or RTL; absent values use LTR/no fixed layout, matching their manifest defaults. Languages are copied but no decision in this slice reads them. |
| `positionsByReadingOrder()` | `positionsByReadingOrder`; adapter awaits the toolkit service and converts each locator | Original page-number test explicitly constructs two positions, one position and an empty resource, yielding `(1,2)`, `(3,1)`, `(0,0)`. No original test here asks Readium to generate positions from a book. Added seam test supplies positions 1/2 for A and 3 for B, with totalProgression 0/0.5. |
| Kotlin `locatorFromLink` / Swift `Publication.locate(link)` | `linkLocators`, keyed by the complete plain link value | Adapter preloads reading-order and recursively flattened TOC links. Added seam test supplies A/B answers directly and leaves child missing to exercise href/position metadata fallback; these are synthetic service answers, not claimed toolkit output. No original fixture needs a computed link-service answer. |
| `locateProgression` / Swift `Publication.locate(progression:)` | `progressionLocators`; `loadProgression` caches the requested answer | Added test supplies a 0.75 total / 0.5 resource progression answer. Line 53 must await `loadProgression` before invoking progression fallback/seek with the resulting model snapshot. Arbitrary uncached progression requests return nil, not an invented locator. |
| Readium locator JSON | `EpubLocator`, `Locations`, `Text`, recursive `EpubJSONValue` | Original JSON strings are copied into tests. Ordered `jsonString()` is used for saved sessions, including slash escaping, integral number spelling and known-key order. Codable preserves unknown locations including nested values and Int64 integers. The added iOS test round-trips through actual `Locator(json:)`/`jsonData()`. |
| Link resource bytes | Adapter `Publication.get(link)` and `Resource.read()` | Adapter decodes UTF-8 then calls the Mac-tested parser. Original note tests provide the same XHTML strings directly; converter additions cover entities, br, blocks, whitespace and internal-DOCTYPE fallback. |
| Navigator preferences | `EpubNavigatorPreferencesModel` | The three original mapping cases assert the same choices/colors/omitted values on Mac. Added iOS test checks actual EPUBPreferences, font families, text alignment and units. Font size remains a multiplier (Swift editor default is 1.0). |

String-only URL helpers preserve relative hrefs and percent escapes when removing a fragment/comparing a resource; restoration separately decodes the path and fragment as Kotlin does. No extra URL canonicalization is applied. Reading-order lookups and keyed maps use the existing CoreModel UTF-16 helpers/collections.

### Readium API inventory (iOS only)

Both adapter production files and `ReadiumAdapterTests.swift` are wrapped wholly in `#if canImport(ReadiumShared)`. Reviewed these signatures in `.build/checkouts/swift-toolkit`; never fetched or compiled the toolkit.

| Area | Exact APIs/properties used |
|---|---|
| Open | `DefaultHTTPClient()`, `AssetRetriever(httpClient:)`, `FileURL(url:)`, `AssetRetriever.retrieve(url:mediaType:)`, `MediaType.epub`, `EPUBParser()`, `PublicationOpener(parser:)`, `open(asset:allowUserInteraction:)` (other arguments default to nil/empty). |
| Publication | `readingOrder`, `manifest.tableOfContents`, `metadata.readingProgression.rawValue`, `metadata.layout?.rawValue`, `metadata.languages`, `positionsByReadingOrder()`, `locate(_ link:)`, `locate(progression:)`, `get(_ link:)`, `close()`. |
| Resource/result | `Resource.read()` and result `get()`; failed note reads become empty text after checking cancellation. |
| Link/URL/type | `Link.url().string`, `mediaType?.string`, `title`, `children`; `Link(href:mediaType:title:children:)`, `MediaType(_:)`. |
| Locator | `Locator.jsonData()`, `JSONValue(jsonString:)`, `Locator(json:warnings:)`. The resolved Swift version exposes jsonData/jsonObject/jsonValue, not Kotlin's `toJSON()` spelling. |
| Preferences | `EPUBPreferences(backgroundColor:columnCount:fontFamily:fontSize:lineHeight:pageMargins:paragraphIndent:paragraphSpacing:publisherStyles:scroll:spread:textAlign:textColor:theme:)`; `Color(rawValue:)`, `ColumnCount(rawValue:)`, `FontFamily(rawValue:)`, `Spread(rawValue:)`, `TextAlignment(rawValue:)`, `Theme(rawValue:)`. |
| Adapter-test assertions | Preferences properties above; `FontFamily.iaWriterDuospace`, `TextAlignment.justify/start`, `ColumnCount.two`, `Spread.always`, `Theme.light/dark`, `Color.rawValue`, `FontFamily.rawValue`. |

No direct UIKit API is called in these files. Readium itself links UIKit and is conditional on iOS. The live non-Sendable publication stays in an adapter whose async operations inherit caller isolation (`nonisolated(nonsending)`); the screen owns its lifetime and closes it. No detached tasks are created.

## 3. Tests

The checkout has **110 `@Test` cases in 21 files**, not the brief's 111. All 110 names are represented. Of these, 104 retain the Kotlin cases at the logic/API level (102 Mac, two iOS-only opener cases), two have platform adaptations described below, and four remain explicitly disabled. No source test name is absent.

| Kotlin test file | Kotlin count | Swift treatment |
|---|---:|---|
| `EpubBookEndTest.kt` | 2 | Same cases, Mac. |
| `EpubChapterPagesLeftTest.kt` | 7 | Same cases, Mac. |
| `EpubDockProgressTest.kt` | 4 | Same cases, Mac. |
| `EpubFootnoteSheetTest.kt` | 5 | Same cases, Mac. |
| `EpubFootnotesTest.kt` | 4 | 3 Mac; 1 disabled external-app launch (line 53). |
| `EpubNavigatorFragmentRestoreTest.kt` | 1 | 1 disabled: Android fragment restoration; line 53. |
| `EpubNavigatorResumePointTest.kt` | 2 | Same cases, Mac. |
| `EpubNoteParserTest.kt` | 1 | 1 Mac, XMLParser adaptation; JVM feature-switch refusal cannot be reproduced. |
| `EpubPageCurlGeometryTest.kt` | 4 | Same cases, Mac. |
| `EpubPageFrameTest.kt` | 3 | Same cases, Mac. |
| `EpubPageNumbersTest.kt` | 12 | Same cases, Mac. |
| `EpubPublicationOpenerTest.kt` | 2 | 2 iOS-only in ReadiumAdapterTests; not run here. |
| `EpubReaderMissingFileTest.kt` | 1 | 1 iOS-only, adapted lifecycle/flush test; not run here. |
| `EpubReaderPreferencesModelTest.kt` | 8 | Same cases, Mac. |
| `EpubReaderProgressFlushTest.kt` | 3 | Same cases, Mac. |
| `EpubReaderSessionCodecTest.kt` | 25 | 24 Mac; 1 disabled navigator configuration (line 53). Toolkit preference decisions assert plain values. |
| `EpubRestoredLocatorTest.kt` | 5 | Same cases, Mac. |
| `EpubSameFileLinksTest.kt` | 4 | Same cases, Mac. |
| `EpubSelectionHighlightTest.kt` | 2 | Same cases, Mac. |
| `EpubSpreadMarginsTest.kt` | 3 | 2 Mac; 1 disabled navigator CSS gutter configuration (line 53). |
| `EpubTableOfContentsModelTest.kt` | 12 | Same cases, Mac. |

The Mac run registers 122 tests: 107 original cases (four disabled), plus 15 added cases; therefore 118 execute. Five more cases are iOS-only (three originals, two added), for 127 declarations overall.

The platform adaptations are deliberately not counted as proof of the original mechanisms:

- `EpubNoteParserTest` exercises the same namespace-aware document path. Foundation has no `DocumentBuilderFactory` setters that throw when unsupported, so the Android refusal mechanism itself is untested. External entities are always disabled, and internal-DOCTYPE fallback is separately tested.
- `EpubReaderMissingFileTest` uses the real shared `readerDocument`, `ReaderSessionLifecycle` and EPUB flush predicate with the same missing remote URI and stored progress. It checks zero writes/unchanged progress at background and disappearance, but **does not mount an EPUB screen**. Its original Compose/Fragment integration guarantee is weaker until line 53 supplies the screen. It is kept in the requested guarded adapter file.

Added tests (15 Mac + 2 iOS): original JSON strings/ordered output; unknown nested locations and Int64 preservation; UTF-16 identity; HTML inline tags/common/numeric entities, br, every requested block tag, whitespace/newline trimming; internal DOCTYPE DOM rejection/fallback; qualified `xml:id`/`epub:type`, descendant text and fallback limits; fragments/percent escapes/resource lookup; percentage/font/line-height rounding boundaries and error cases; explicit publication service seams; missing import, overwrite/truncation, cancellation; iOS locator JSON round-trip and preference mapping.

No Kotlin fixture runner was supplied for this slice, and Android files were not changed or executed. The expected cases come from the checked-in Kotlin tests and the brief's explicit service-seam model. The added seam data is synthetic and documented above; it is not misrepresented as captured Kotlin-toolkit output. No phone parity checkbox was marked.

## 4. Deviations and Questions

1. **Parser construction:** Readium Swift 3.11.1 `DefaultPublicationParser.init(httpClient:assetRetriever:pdfFactory:additionalParsers:)` requires a non-optional `PDFDocumentFactory`; Kotlin allows `pdfFactory = null`. To honor the explicit no-PDF requirement, this port passes the public `EPUBParser()` directly to `PublicationOpener`. It is the EPUB component used by DefaultPublicationParser. This differs from the requested constructor spelling and omits the default parser's non-EPUB fallbacks. No PDF factory/dependency was added. Review this API-driven choice during simulator validation.
2. **Foundation boundaries:** XMLParser/tree and the small COMPACT HTML converter replace DocumentBuilder/Html.fromHtml exactly as requested. The converter supports common note entities, not the entire Android HTML renderer/entity catalogue. Namespace attributes are retained; DOCTYPE stripping is intentionally the same shallow regex, with malformed/internal subsets reaching fallback.
3. **Publication boundary:** Model service answers are preloaded/cached. Opening currently hydrates the adapter's positions and link answers before returning Ready; a hydration error closes the publication and propagates (cancellation remains cancellation). Kotlin's opener returns a live publication before later screen code asks for positions. This changes where a service failure surfaces, and line 53 must handle the throwing adapter boundary and progression cache explicitly.
4. **Thread/platform mapping:** Context/content URI becomes a file URL plus caller-supplied cache directory. Kotlin `withContext(Dispatchers.IO)` is `@concurrent`; its dispatcher/context parameters are dropped. Native view/font handles become plain value choices. Script evaluation, font installation, note marks, Android Activity/Fragment and WebView plumbing are line 53.
5. **Throwing numerical edge cases:** Helpers that reach Kotlin `roundToInt(NaN)` or `minBy` on an empty list throw Swift errors instead of trapping. Ordinary settings and all source test cases preserve results. JSON session saving has an explicit ordered serializer; generic JSONEncoder key order is not used as a saved-text contract. Unknown location values survive, but the order of arbitrary unknown object keys is not promised by Decoder's allKeys API.
6. Constants originally in dp are retained as Float values for logic; their eventual view/token mapping belongs to line 53. No generated design token/icon file was edited. The UI rule scanner's false positive on the toolkit Color constructor was removed by type-inferred initialization of the same kit-derived RGB values, not by weakening the rule.

### Questions — existing Kotlin behavior retained

- The DOCTYPE-removal regex stops at the first `>` inside an internal subset. The remaining tail breaks DOM parsing and the numbered-note regex fallback may still recover a note. This is retained and tested.
- The regex fallback is attempted whenever the DOM path returns null, not only when XML parsing throws. A DOM-rejected numbered-id element can therefore still be considered by fallback. Retained.
- `epubDockProgress` reports 100% as soon as the position reaches pageCount, whereas `isEpubBookEnd` waits for the actual final viewport/scroll end. Both behaviors are retained; the screen must use the right signal.
- A restored PAGE progress snapshot is interpreted as a zero-based reading-order index by `toReadingOrderStartLocator`, while displayed page positions are otherwise one-based. Retained.
- The test-count discrepancy (110 vs 111 in the brief), parser constructor mismatch and weaker missing-file screen-integration coverage need reviewer awareness; no missing Kotlin test was invented to make the count match.

## 5. Commands and results

1. `scripts/kit-test.sh --disable-automatic-resolution --filter FeatureReaderEPUBTests` — exit 0. Final lines:

```text
✔ Test "Added: footnote converter compact block boundaries" passed after 0.009 seconds.
✔ Suite EpubAddedParityTests passed after 0.010 seconds.
✔ Test "Added: import copies bytes and replaces the previous EPUB without a stale tail" passed after 0.013 seconds.
✔ Suite ImportedEpubFileAddedTest passed after 0.013 seconds.
✔ Test run with 122 tests in 21 suites passed after 0.014 seconds.
```

2. `scripts/kit-test.sh --disable-automatic-resolution` — exit 1 **only because of the already-documented sandbox UserDefaults failure**, not a new target failure. Final lines:

```text
✔ Test addedSyncTimesUpdateInSourceTypeOrder() passed after 0.011 seconds.
✔ Suite SourceContractsAddedTest passed after 0.012 seconds.
✔ Test run with 44 tests in 3 suites passed after 0.012 seconds.
Note: Some test targets reported failures:
  - CoreCommonTests (Swift Testing)
```

The sole failing case is `CoreCommonTests / LibraryPreferencesAdditionsTest / Added: startup batch applies changes in order and preserves unrelated values`, at line 66: `startup.commit(...)` returns false because `UserDefaults.synchronize()` cannot persist in this sandbox. Per AGENTS.md this is reported as a sandbox failure, not a blocker; the reviewer must run the full suite outside it. All other targets, including EPUB and the design/source rules, passed. No out-of-sandbox execution was attempted.

The only build warning in the final logs is the existing resolved ZIPFoundation manifest's deprecated watchOS `.v4` declaration. **No warning comes from FeatureReaderEPUB or its tests.** Logs are in `YabaiKit/.build/epub-tests.log` and `YabaiKit/.build/epub-full-suite.log` (ignored build artifacts). No automatic resolution or fetch was allowed.

3. `git diff --check` — exit 0, no output.
4. Exact source-name inventory — `Kotlin names 110 Swift names 127 missing []`.


Additional checks: declaration/test-name inventory, resolved Readium API inspection, script byte comparison, `git status --short`, `git diff --check`. The four constant scripts matched Kotlin `trimIndent()` output (bridge name substituted): same-file links 962 bytes; column count 84; resource-end 164; blank-second-column 86. Initial build iterations exposed/fixed a conditional FoundationXML import, raw HTML string delimiters, a Swift type-checker timeout in test construction, and an added entity expectation; none remain in the final target run.

## 6. What IOS_PORT_PLAN.md should now say

Slice 52: EPUB logic and the plain Readium data boundary implemented in FeatureReaderEPUB, with 110 source test cases accounted for and 17 added tests. Mac EPUB suite passes; full-suite sandbox exception and exact final results are above. Readium 3.11.1 adapter and five iOS-only tests await simulator compile/run by the reviewer. Record the direct EPUBParser constructor deviation, the model's service-cache contract and the missing-file integration test limitation. Keep line 53 and all real-book/device EPUB parity items open. Do not mark the reader delivered to a phone or the iOS adapter compiled. No plan/design/parity file outside ios was edited.

## Fix round 1

Fixed both P2 findings from `reader-epub-logic.md` on 2026-12-09.

### Files and behavior

- Changed `YabaiKit/Sources/FeatureReaderEPUB/EpubFootnotes.swift`: the tag pattern consumes single- and double-quoted attribute values before considering a `>` to be the tag end. Its comment alternative and the set of tags that insert line breaks are unchanged. Named references now use the separate entity table; numeric decoding and unknown-name preservation are unchanged.
- Added `YabaiKit/Sources/FeatureReaderEPUB/EpubHtmlEntities.swift`: a static, case-sensitive, literal-keyed `ModelStringMap<String>` with all 252 HTML 4.01 names plus `apos` (253 entries). No dependency or native String-keyed dictionary was introduced. A local Python check compared every name/code point with the standard library's HTML 4 table plus `apos` and checked uniqueness/count. The [TagSoup schema](https://android.googlesource.com/platform/prebuilts/fullsdk/sources/+/refs/heads/androidx-constraintlayout-release/android-35/org/ccil/cowan/tagsoup/HTMLSchema.java) was opened for reference; an attempted direct Python download for an additional automated comparison was denied by sandbox networking, so no complete automated TagSoup comparison is claimed.
- Added `YabaiKit/Tests/FeatureReaderEPUBTests/EpubFootnotesFixRound1Tests.swift`: four regression tests, described below.
- Corrected this report's two declaration rows: `EpubPageCurlHost` remains deferred to line 53; `EpubPublicationState` lives in `EpubPublicationState.swift`.

The Kotlin behavior covered is `EpubFootnotes.kt:135–140`, its `Html.fromHtml(FROM_HTML_MODE_COMPACT)` conversion reached through `extractEpubNoteText`. Read the full owning Kotlin file and the footnote/parser tests. Other Kotlin functions and modules were outside this fix round. No Android execution, simulator build, iOS-only API, full-suite run, package fetch/resolution, or changes outside `ios/` were involved. Existing package-file changes were left intact.

### Regression tests and coverage

All four tests were written and executed **before either production fix**. Each failed on its expected-text assertion, while its DOM-rejection assertion passed. After the fixes, the same assertions all pass:

| Test | Input/result checked |
|---|---|
| `fixRound1ReviewNamedEntities` | Exact review input with `targetId = "fn1"`: `1. Fran&ccedil;ois, Espa&ntilde;a, &alpha;.` becomes `1. François, España, α.`. |
| `fixRound1SymbolsAndUnknownEntities` | `Omega`, `omega`, `le`, `frac12`, `deg` and `apos` decode; `zzz` and incorrectly cased `OMEGA` remain literal; decimal and both hexadecimal numeric prefixes still decode. |
| `fixRound1ReviewDoubleQuotedAttribute` | Exact review input with `title="x > 0"` and HTML `<br>` becomes `1. See the proof\nbelow.`. |
| `fixRound1SingleQuotedAttributeAndComment` | A single-quoted attribute containing `>` and double quotes is stripped completely; a comment containing `>`, a quote and `<br>` remains ignored; output is `1. See the proof\nbelow.`. |

Every case goes through `extractEpubNoteText` with `targetId = "fn1"`. The review's original 110 Kotlin test cases remain accounted for: 104 faithful at the logic boundary, two adapted, four deferred/disabled. No existing test was modified or skipped by this round. There are now 21 added tests overall (19 Mac, two iOS-only), 131 declarations total: 126 register on Mac, four remain disabled, 122 execute, and five are iOS-only. The previous limitations on the iOS adapter and full Android renderer remain; this round introduces no additional intentional deviation or open question.

### Commands and final output

1. `scripts/kit-test.sh --disable-automatic-resolution --filter EpubFootnotesFixRound1Tests` — exit 1 before production changes. Log: `YabaiKit/.build/epub-fix-round-1-red.log`. Final lines:

```text
✘ Test "Fix round 1: fallback keeps greater-than inside double-quoted attributes" failed after 0.004 seconds with 1 issue.
✘ Test "Fix round 1: fallback keeps greater-than inside single-quoted attributes and skips comments" failed after 0.004 seconds with 1 issue.
✘ Test "Fix round 1: fallback decodes symbols case-sensitively and preserves unknown and numeric entities" failed after 0.004 seconds with 1 issue.
✘ Test "Fix round 1: fallback decodes Latin-1 and Greek named entities" failed after 0.004 seconds with 1 issue.
✘ Suite EpubFootnotesFixRound1Tests failed after 0.004 seconds with 4 issues.
✘ Test run with 4 tests in 1 suite failed after 0.004 seconds with 4 issues.
Note: Some test targets reported failures:
  - FeatureReaderEPUBTests (Swift Testing)
```

2. `scripts/kit-test.sh --disable-automatic-resolution --filter FeatureReaderEPUBTests` — exit 0 after both fixes. Log: `YabaiKit/.build/epub-fix-round-1-green.log`. Final lines:

```text
✔ Test "Added: a cancelled import rethrows cancellation" passed after 0.004 seconds.
✔ Test "Added: missing EPUB source throws file-not-found on the Mac" passed after 0.005 seconds.
✔ Test "Added: import copies bytes and replaces the previous EPUB without a stale tail" passed after 0.013 seconds.
✔ Suite ImportedEpubFileAddedTest passed after 0.019 seconds.
✔ Test run with 126 tests in 22 suites passed after 0.020 seconds.
```

No warnings in `FeatureReaderEPUB` or `FeatureReaderEPUBTests`. Both logs contain only the existing ZIPFoundation manifest warning about deprecated watchOS `.v4`. Both commands disabled automatic resolution; no fetch occurred. The full suite remains with Claude outside the sandbox.

3. Local Python table audit — exit 0:

```text
Verified 253 unique literal entries: all 252 HTML 4.01 names/code points plus apos.
```

4. `git diff --check` — exit 0, no output. Also ran `git diff --no-index --check /dev/null <file>` for each of the four untracked files changed by this round: no whitespace diagnostics (exit 1 for the new-file differences). Inspected `git status --short` and `git diff HEAD`; the target and report files remain untracked as supplied.

### What IOS_PORT_PLAN.md should now say

Slice 52 fix round 1 resolves both P2 footnote-fallback findings with four tests demonstrated failing before the fixes and passing after them. The filtered Mac EPUB suite passes with 126 registered tests (four existing disabled), no target warnings, and no package fetch. Full-suite and iOS/simulator validation remain with the reviewer. Preserve the existing Readium/parser/service-cache limitations and all line 53 screen/device obligations. No plan or design-system file was edited.
