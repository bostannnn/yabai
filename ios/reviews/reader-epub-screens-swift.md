# Slice 53 — EPUB reader screens

## 1. Files created or changed

Implemented the three layers in the existing FeatureReaderEPUB target: a MainActor navigator protocol and native Readium adapter, observable screen/effect owners, and SwiftUI views built on the reader frame and YabaiUI. The prior nine never-built files were treated as drafts and corrected against Kotlin and the shared Swift APIs.

- New EPUB production files: EpubNavigatorDriving; EpubNavigatorConfiguration and +Readium; EpubNavigatorSurface+Readium; EpubReaderScreenState; EpubReaderScreenEffects; EpubPageCurlHost; EpubSelectionFollower; EpubReaderFactory; ReadiumEpubNavigatorHost; EpubReaderPreferencesSheet; and +Views files for EpubChapterPagesLeft, EpubFootnoteSheet, EpubFootnotes, EpubNoteReturn, EpubPageCurlLayer, EpubPageFrame, EpubPageNumbers, EpubReaderChrome, EpubReaderEntry, EpubReaderPreferencesControls, EpubReaderPreferencesPane and EpubTableOfContentsSheet.
- EpubNavigatorSurface.swift adds the WebKit text-scaling script. Existing slice 52 logic and missing-file lifecycle test are retained.
- YabaiUI/AppReaderTextControls.swift adds reader choice rows, colour swatches, book-font fallbacks and the scroll-first bottom card. YabaiUI/AppFloatingPanel.swift adds opt-in handle dragging to full height, leaving default sizing unchanged.
- Package.swift adds only YabaiUI to the EPUB test target. No new package, resources, copied fonts, Android edits, signing changes, branch, commit or push.
- Five new EPUB test files: EpubScreenTestSupport, EpubReaderEdgeTapSmokeTest, EpubScreensAddedTests, EpubSelectionScreensAddedTests and EpubScreensRenderAddedTests. Three formerly deferred tests are enabled in EpubFootnotesTest, EpubSpreadMarginsTest and EpubReaderSessionCodecTest. EpubNavigatorFragmentRestoreTest keeps its disabled reason, without the obsolete line-53 deferral. YabaiUITests/EpubPanelExpansionAddedTest covers the optional expanded frame.
- **No existing lower-target member was made public.** New public YabaiUI APIs: AppReaderChoiceRow, AppReaderColorSwatch, AppReaderFont, AppReaderBottomCard, appFloatingPanelExpandsToFullHeight and appFloatingPanelExpanded; appFloatingPanelFrame gains a default-false expanded argument. The reader frame/core behavior is unchanged.

## 2. Kotlin declarations covered

Paths in the destination column are under YabaiKit/Sources/FeatureReaderEPUB unless qualified. This table includes every declaration marked “line 53” in the slice 52 report, including both intentionally omitted fragment helpers.

| Kotlin declaration | Swift destination / adaptation |
|---|---|
| `EpubChapterPagesLeft.kt:88` — `BoxScope.EpubChapterPagesLeft` | EpubChapterPagesLeft+Views.swift — EpubChapterPagesLeft |
| `EpubFootnoteSheet.kt:79` — `rememberEpubFootnoteType` | EpubFootnoteSheet+Views.swift — epubFootnoteType, EpubFootnoteCard, EpubFootnoteCardBody; YabaiUI/AppReaderTextControls.swift — scroll-first card |
| `EpubFootnoteSheet.kt:102` — `BoxScope.EpubFootnoteCard` | EpubFootnoteSheet+Views.swift — epubFootnoteType, EpubFootnoteCard, EpubFootnoteCardBody; YabaiUI/AppReaderTextControls.swift — scroll-first card |
| `EpubFootnoteSheet.kt:145` — `EpubFootnoteCardBody` | EpubFootnoteSheet+Views.swift — epubFootnoteType, EpubFootnoteCard, EpubFootnoteCardBody; YabaiUI/AppReaderTextControls.swift — scroll-first card |
| `EpubFootnotes.kt:143` — `Context.openEpubExternalLink` | EpubFootnotes+Views.swift — injected URL opener and UIApplication adapter |
| `EpubNavigatorConfiguration.kt:14` — `epubNavigatorFragmentConfiguration` | EpubNavigatorConfiguration.swift and +Readium.swift — plain font/configuration table and CSSFontFamilyDeclaration mapping |
| `EpubNavigatorConfiguration.kt:41` — `SelectionBackgroundProperty` | EpubNavigatorConfiguration.swift and +Readium.swift — plain font/configuration table and CSSFontFamilyDeclaration mapping |
| `EpubNavigatorConfiguration.kt:44` — `EpubNavigatorFragment.Configuration.addBundledReaderFontDeclarations` | EpubNavigatorConfiguration.swift and +Readium.swift — plain font/configuration table and CSSFontFamilyDeclaration mapping |
| `EpubNavigatorConfiguration.kt:107` — `EpubNavigatorFragment.Configuration.addVariableReaderFont` | EpubNavigatorConfiguration.swift and +Readium.swift — plain font/configuration table and CSSFontFamilyDeclaration mapping |
| `EpubNavigatorFragmentRestore.kt:14` — `FragmentActivity.installEpubNavigatorRestoreFactory` | Not ported: Android FragmentActivity restoration has no iOS counterpart; original named test remains disabled |
| `EpubNavigatorFragmentRestore.kt:23` — `FragmentActivity.discardRestoredEpubNavigators` | Not ported: Android FragmentActivity restoration has no iOS counterpart; original named test remains disabled |
| `EpubNavigatorSurface.kt:23` — `epubNavigatorContainerLayoutParams` | EpubNavigatorSurface+Readium.swift — controller containment, insets, scripts; EpubReaderEntry+Views.swift — strip taps; EpubReaderScreenEffects.swift — touches |
| `EpubNavigatorSurface.kt:37` — `FrameLayout.updateEpubNavigatorContainer` | EpubNavigatorSurface+Readium.swift — controller containment, insets, scripts; EpubReaderEntry+Views.swift — strip taps; EpubReaderScreenEffects.swift — touches |
| `EpubNavigatorSurface.kt:51` — `FrameLayout.LayoutParams.margins` | EpubNavigatorSurface+Readium.swift — controller containment, insets, scripts; EpubReaderEntry+Views.swift — strip taps; EpubReaderScreenEffects.swift — touches |
| `EpubNavigatorSurface.kt:57` — `FrameLayout.updateEpubStripTapListener` | EpubNavigatorSurface+Readium.swift — controller containment, insets, scripts; EpubReaderEntry+Views.swift — strip taps; EpubReaderScreenEffects.swift — touches |
| `EpubNavigatorSurface.kt:93` — `Modifier.onEveryTouchDown` | EpubNavigatorSurface+Readium.swift — controller containment, insets, scripts; EpubReaderEntry+Views.swift — strip taps; EpubReaderScreenEffects.swift — touches |
| `EpubNoteReturn.kt:47` — `EpubNoteReturnEffects` | EpubNoteReturn+Views.swift — note-return effects; EpubNavigatorSurface+Readium.swift — Readium decorations |
| `EpubNoteReturn.kt:87` — `EpubNavigatorFragment.markEpubNote` | EpubNoteReturn+Views.swift — note-return effects; EpubNavigatorSurface+Readium.swift — Readium decorations |
| `EpubPageCurlLayer.kt:62` — `EpubPageCurlHost {` | EpubPageCurlHost.swift — host/session, capture preparation and restoration; EpubPageCurlLayer+Views.swift — shared curl surface; EpubNavigatorSurface+Readium.swift — whole-view snapshot |
| `EpubPageCurlLayer.kt:153` — `EpubPageCurlSession` | EpubPageCurlHost.swift — host/session, capture preparation and restoration; EpubPageCurlLayer+Views.swift — shared curl surface; EpubNavigatorSurface+Readium.swift — whole-view snapshot |
| `EpubPageCurlLayer.kt:176` — `EpubPageCurlLayer` | EpubPageCurlHost.swift — host/session, capture preparation and restoration; EpubPageCurlLayer+Views.swift — shared curl surface; EpubNavigatorSurface+Readium.swift — whole-view snapshot |
| `EpubPageCurlLayer.kt:304` — `View.findPageWebView` | EpubPageCurlHost.swift — host/session, capture preparation and restoration; EpubPageCurlLayer+Views.swift — shared curl surface; EpubNavigatorSurface+Readium.swift — whole-view snapshot |
| `EpubPageCurlLayer.kt:316` — `View.captureForPageCurl` | EpubPageCurlHost.swift — host/session, capture preparation and restoration; EpubPageCurlLayer+Views.swift — shared curl surface; EpubNavigatorSurface+Readium.swift — whole-view snapshot |
| `EpubPageCurlLayer.kt:337` — `View.invalidateTree` | EpubPageCurlHost.swift — host/session, capture preparation and restoration; EpubPageCurlLayer+Views.swift — shared curl surface; EpubNavigatorSurface+Readium.swift — whole-view snapshot |
| `EpubPageFrame.kt:49` — `currentEpubViewportSpacing` | EpubPageFrame+Views.swift — heads/frame labels; EpubNavigatorConfiguration.swift — Compact safe insets |
| `EpubPageFrame.kt:73` — `BoxScope.EpubPageHeads` | EpubPageFrame+Views.swift — heads/frame labels; EpubNavigatorConfiguration.swift — Compact safe insets |
| `EpubPageFrame.kt:125` — `BoxScope.EpubPageFrameLabels` | EpubPageFrame+Views.swift — heads/frame labels; EpubNavigatorConfiguration.swift — Compact safe insets |
| `EpubPageNumbers.kt:128` — `BoxScope.EpubPageNumbers` | EpubPageNumbers+Views.swift — shared ReaderPageNumbers |
| `EpubReaderChrome.kt:21` — `EpubReaderChrome` | EpubReaderChrome+Views.swift — ReaderChromeFrame, top bar/dock/panel slots |
| `EpubReaderEntry.kt:63` — `EpubReaderScreen` | EpubReaderEntry+Views.swift; EpubReaderScreenState.swift; EpubReaderScreenEffects.swift — screen, observable owner and lifecycle |
| `EpubReaderFactory.kt:14` — `epubReaderFactory` | EpubReaderFactory.swift — immersive FormatReaderFactory conforming to ReaderScreenFactory |
| `EpubReaderPreferencesControls.kt:37` — `EpubFontPicker` | EpubReaderPreferencesControls+Views.swift — font picker, Core Text preview, summaries; YabaiUI/AppReaderTextControls.swift — choice rows; AppSheetLabel/AppFormRow for labels and summaries |
| `EpubReaderPreferencesControls.kt:64` — `rememberEpubFontPreviewFamily` | EpubReaderPreferencesControls+Views.swift — font picker, Core Text preview, summaries; YabaiUI/AppReaderTextControls.swift — choice rows; AppSheetLabel/AppFormRow for labels and summaries |
| `EpubReaderPreferencesControls.kt:84` — `EpubPublisherTypographySummary` | EpubReaderPreferencesControls+Views.swift — font picker, Core Text preview, summaries; YabaiUI/AppReaderTextControls.swift — choice rows; AppSheetLabel/AppFormRow for labels and summaries |
| `EpubReaderPreferencesControls.kt:94` — `EpubPublisherSpacingSummary` | EpubReaderPreferencesControls+Views.swift — font picker, Core Text preview, summaries; YabaiUI/AppReaderTextControls.swift — choice rows; AppSheetLabel/AppFormRow for labels and summaries |
| `EpubReaderPreferencesControls.kt:103` — `EpubSelectableRowGroup` | EpubReaderPreferencesControls+Views.swift — font picker, Core Text preview, summaries; YabaiUI/AppReaderTextControls.swift — choice rows; AppSheetLabel/AppFormRow for labels and summaries |
| `EpubReaderPreferencesControls.kt:119` — `EpubSelectableRow` | EpubReaderPreferencesControls+Views.swift — font picker, Core Text preview, summaries; YabaiUI/AppReaderTextControls.swift — choice rows; AppSheetLabel/AppFormRow for labels and summaries |
| `EpubReaderPreferencesControls.kt:192` — `EpubSummaryRow` | EpubReaderPreferencesControls+Views.swift — font picker, Core Text preview, summaries; YabaiUI/AppReaderTextControls.swift — choice rows; AppSheetLabel/AppFormRow for labels and summaries |
| `EpubReaderPreferencesControls.kt:219` — `EpubSectionLabel` | EpubReaderPreferencesControls+Views.swift — font picker, Core Text preview, summaries; YabaiUI/AppReaderTextControls.swift — choice rows; AppSheetLabel/AppFormRow for labels and summaries |
| `EpubReaderPreferencesPane.kt:65` — `ColumnScope.EpubPreferencesPaneContent` | EpubReaderPreferencesPane+Views.swift — phone tabs, font page, Text/Page/Layout sections; YabaiUI/AppReaderTextControls.swift — swatches |
| `EpubReaderPreferencesPane.kt:229` — `EpubTextSection` | EpubReaderPreferencesPane+Views.swift — phone tabs, font page, Text/Page/Layout sections; YabaiUI/AppReaderTextControls.swift — swatches |
| `EpubReaderPreferencesPane.kt:285` — `EpubLayoutSection` | EpubReaderPreferencesPane+Views.swift — phone tabs, font page, Text/Page/Layout sections; YabaiUI/AppReaderTextControls.swift — swatches |
| `EpubReaderPreferencesPane.kt:334` — `EpubStepRow` | EpubReaderPreferencesPane+Views.swift — phone tabs, font page, Text/Page/Layout sections; YabaiUI/AppReaderTextControls.swift — swatches |
| `EpubReaderPreferencesPane.kt:352` — `EpubFontRow` | EpubReaderPreferencesPane+Views.swift — phone tabs, font page, Text/Page/Layout sections; YabaiUI/AppReaderTextControls.swift — swatches |
| `EpubReaderPreferencesPane.kt:390` — `EpubPageColorSwatches` | EpubReaderPreferencesPane+Views.swift — phone tabs, font page, Text/Page/Layout sections; YabaiUI/AppReaderTextControls.swift — swatches |
| `EpubReaderPreferencesPane.kt:415` — `EpubPageColorSwatch` | EpubReaderPreferencesPane+Views.swift — phone tabs, font page, Text/Page/Layout sections; YabaiUI/AppReaderTextControls.swift — swatches |
| `EpubReaderPreferencesPane.kt:467` — `EpubSettingsSectionLabel` | EpubReaderPreferencesPane+Views.swift — phone tabs, font page, Text/Page/Layout sections; YabaiUI/AppReaderTextControls.swift — swatches |
| `EpubReaderPreferencesSheet.kt:19` — `EpubPreferencesSheet` | EpubReaderPreferencesSheet.swift — panel state and shared ReaderPanel |
| `EpubSelectionMenu.kt:70` — `EpubSelectionActionModeCallback` | EpubSelectionFollower.swift — selection actions/follower/copy; EpubNavigatorConfiguration+Readium.swift and EpubNavigatorSurface+Readium.swift — editing actions, responder chain and clipboard |
| `EpubSelectionMenu.kt:119` — `EpubSelectionFollower` | EpubSelectionFollower.swift — selection actions/follower/copy; EpubNavigatorConfiguration+Readium.swift and EpubNavigatorSurface+Readium.swift — editing actions, responder chain and clipboard |
| `EpubSelectionMenu.kt:199` — `CoroutineScope.withCurrentSelection` | EpubSelectionFollower.swift — selection actions/follower/copy; EpubNavigatorConfiguration+Readium.swift and EpubNavigatorSurface+Readium.swift — editing actions, responder chain and clipboard |
| `EpubSelectionMenu.kt:229` — `Context.copyToClipboard` | EpubSelectionFollower.swift — selection actions/follower/copy; EpubNavigatorConfiguration+Readium.swift and EpubNavigatorSurface+Readium.swift — editing actions, responder chain and clipboard |
| `EpubSelectionMenu.kt:238` — `Modifier.observeEpubPageTouches` | EpubSelectionFollower.swift — selection actions/follower/copy; EpubNavigatorConfiguration+Readium.swift and EpubNavigatorSurface+Readium.swift — editing actions, responder chain and clipboard |
| `EpubSpreadMargins.kt:38` — `Publication.epubSpreadSideStrip` | EpubReaderScreenState.sideStrip and EpubStripTapSurface — original 1088-point threshold and margin calculation |
| `EpubTableOfContentsSheet.kt:51` — `EpubTableOfContentsSheet` | EpubTableOfContentsSheet+Views.swift — contents, rows, scroll-to-current and footer |
| `EpubTableOfContentsSheet.kt:139` — `EpubTableOfContentsRow` | EpubTableOfContentsSheet+Views.swift — contents, rows, scroll-to-current and footer |
| `ReadiumEpubNavigatorHost.kt:56` — `ReadiumEpubNavigatorHost` | ReadiumEpubNavigatorHost.swift and EpubNavigatorSurface+Readium.swift — representable, location stream and tap/link delegates |
| `ReadiumEpubNavigatorHost.kt:471` — `EpubPageTaps {` | ReadiumEpubNavigatorHost.swift and EpubNavigatorSurface+Readium.swift — representable, location stream and tap/link delegates |

The full Kotlin module, its 21 unit-test files and the instrumentation test/support files were read. No APK-updater code was ported. View-only helper declarations are folded into their owning Swift views or the named kit component rather than exported as empty wrappers.

## 3. Tests

Kotlin has 110 unit-test cases, plus the six EpubReaderEdgeTapSmokeTest instrumentation cases. Slice 52's 126 Mac registrations are retained. The three deferred external-link/configuration cases now execute; fragment restoration remains disabled. Its five iOS-only cases remain conditional and were not run here. The original missing-file lifecycle-only test is unchanged; the new test exercises EpubReaderScreenState.open through the real import/copy-failure path.

All six instrumentation cases retain their names and are adapted to the real owner, fake navigator and manual clock:

| Case | Mac coverage |
|---|---|
| heldCurlAppearsAndCancelledTurnRestoresLiveReadiumLocation | Shared drag machine holds a captured curl, cancels and restores href/progression, then commits the next swipe; all moves unanimated |
| topCenterTapOnLiveEpubSurfaceShowsOverlay | Same horizontal centre zone used by the top strip shows bars |
| bottomCenterTapOnLiveEpubSurfaceShowsOverlay | Same centre zone used by the bottom strip shows bars |
| pickingAPageColourKeepsItForTheBookAndForBooksNotSet | Book override, stored colour and default for a second book |
| autoLayoutClearsPersistedLayoutOverride | Auto clears the override and writes orientation layout |
| tableOfContentsButtonShowsBottomSheet | Contents action selects the panel state and preserves its accessibility tag |

These tests do not claim to execute live Readium or native gesture arbitration. No instrumentation case was dropped. Fifteen additional EPUB test declarations cover: hydration failure/cancellation and retry; waiting/nil progression seeks; restore progression loading; real missing file with background/close and unchanged saved progress; rotation/strips/Island insets; panel exclusivity and font Back; footnote dismissal; note highlight at 300 ms for 1600 ms, six-second action toast and original-page flush; curl timeout/restoration and rotation cancelling an in-flight tap animation; Copy/Translate gates and long selection; the follower feeding TranslationSession; font declaration data; and frame/card ImageRenderer smoke rendering (the frame case has LTR/RTL arguments). Together with six adapted instrumentation cases this adds 21 registrations/declarations to the previous Mac set, for 147 registered tests, one disabled. One new YabaiUI test covers expansion.

No Android fixture runner was supplied or executed. Assertions use the checked-in Kotlin cases and explicit brief examples, with synthetic navigation events; they are not represented as captured Kotlin renderer output.

## 4. Behavior, platform mappings and questions

- Opening waits for store/default-colour hydration. An opener hydration error becomes the retryable NotReadable state; cancellation is rethrown. Every percentage seek and restore fallback awaits loadProgression and reads the resulting model snapshot. Nil seeks leave the thumb value and do not navigate, as Kotlin does.
- Panels are exclusive; hiding bars closes them; font Back precedes panel close. Both use the shared phone resolver. Contents alone opts into full-height handle dragging. Footnotes/translation hide bars. Translation rendering remains the optional factory closure over TranslationSession for line 57.
- Auto follows the container orientation. Compact 40-point strips remain in the page colour and native content insets. The host already occupies the safe rectangle; the native adapter subtracts the safe area already consumed by SwiftUI to avoid applying the Island twice. The original 1088-point side-strip rule is retained.
- Progress writes use ReaderSessionStore, including its existing pending-write/debounce behavior; no competing writer was added. A note visit suppresses ordinary progress writes and flushes the origin on background/close. As required by this brief, explicit finish at the end of a note also does not replace the origin (Kotlin's explicit end-tap callback itself lacks that note guard).
- Curl captures the whole navigator UIView with UIGraphicsImageRenderer/drawHierarchy(afterScreenUpdates: true), not WKWebView.takeSnapshot. This includes both visible WebViews and their insets. Native navigation happens without animation; a location event plus frame precedes the second capture; the two-second location timeout cancels and restores. Shared PageCurlSurface, PageCurlDragGestureMachine, controller, clock and physical left-edge exclusion are reused. The back is page colour, or raised colour for dark pages.
- Readium Swift has no Android useReadiumCssFontSize switch. The plain configuration records false; the adapter removes only ReadiumCSS's --USER__fontSize rule and applies WebKit text-only scaling, preserving publisher CSS. Native typography and repagination still need device confirmation. Root-font and gutter tests have conditional native configuration assertions.
- The font directory is optional. Seven supplied families declare the same sixteen roman/italic/variable faces; no files are copied. The six toolkit built-ins remain available. Preview registration uses Core Text when a file exists, otherwise the kit text fallback.
- External http/https/mailto use the injected opener. Other schemes are ignored. Same-file anchors use the slice-52 bridge. Copy uses the native clipboard after Readium rights approval; Translate is gated in the delegate, responder action and menu-building path, including the toolkit's early custom-menu insertion window.
- Readium's scroll-view paging and the shared recognizer may compete at the start of a horizontal drag. The shared recognizer yields the physical 20-point left edge to the system; its native arbitration against Readium's web/scroll recognizers cannot be established on the Mac. The phone smoke run must check ordinary paging, selection handles, held Curl, cancel, rotation and the system Back swipe.

### iOS-only and Readium API inventory

All native binding is behind canImport(ReadiumNavigator), and UIApplication opening is behind os(iOS). No simulator build was run.

- ReadiumShared: Publication, positions/link/progression services through the existing ReadiumEpubAdapter; Publication.locate(Link), Publication.close, Publication.rights.copy(text:); Locator, Link, RelativeURL, ReadError; FileURL(url:), FontFamily(rawValue:).
- ReadiumNavigator: EPUBNavigatorViewController(publication:initialLocation:config:), Configuration(preferences:editingActions:contentInset:fontFamilyDeclarations:readiumCSSRSProperties:), EPUBPreferences via the existing mapping; CSSRSProperties.pageGutter/overrides, CSSPxLength, CSSFontFamilyDeclaration, CSSFontFace, CSSFontStyle.normal/italic, CSSFontWeight.standard/variable, CSSStandardFontWeight.normal/bold, eraseToAnyHTMLFontFamilyDeclaration.
- Navigator: currentLocation; go(to:options:), goForward(options:), goBackward(options:) with NavigatorGoOptions(animated:); submitPreferences; evaluateJavaScript; currentSelection (locator text/frame), clearSelection; apply(decorations:in:), Decoration and highlight(tint:).
- Delegates: EPUBNavigatorDelegate setupUserScripts; locationDidChange; didTapAt; shouldNavigateToLink; shouldNavigateToNoteAt; presentExternalURL; presentError; didFailToLoadResourceAt; navigatorContentInset; SelectableNavigatorDelegate shouldShowMenuForSelection/canPerformAction. EditingAction custom selectors.
- UIKit/WebKit/SwiftUI: UIViewControllerRepresentable, UIViewController child containment and layout, UIView.convert, UIEdgeInsets, UIGraphicsImageRenderer and UIView.drawHierarchy, UIColor, UIApplication.shared.open, UIPasteboard.general.string, UIMenuBuilder/replaceChildren, UIMenu.replacingChildren, UIAction, selectors; WKUserContentController/WKUserScript/WKScriptMessageHandler with a weak forwarding handler. ReaderTouchSource owns UIGestureRecognizerRepresentable and the edge policy unchanged.
- Core Text preview APIs are also available on macOS: CTFontManagerCreateFontDescriptorsFromURL, CTFontDescriptorCopyAttribute/kCTFontNameAttribute, CTFontManagerRegisterFontsForURL. SwiftUI ImageRenderer smoke tests ran on Mac.

Unverified on a phone: native compilation, typography parity, actual Readium pagination/spread blank-column and scroll-end answers, frame-inset geometry around the Island, selection/menu placement and dragging, safe rotation during a curl, painted-snapshot freshness, external-app handoff, the Contents handle and scroll-first footnote gesture feel. The implementation is not represented as installed or phone-validated.

## 5. Commands and final output

Results below are from completed offline runs. No automatic resolution or fetch was allowed. All writes are within ios or temporary build logs; the one stale generated AppCoreTests.cstemp signing temporary was removed after it prevented a test build. No signing setting was changed.

```text
$ scripts/kit-test.sh --disable-automatic-resolution --filter FeatureReaderEPUBTests
✔ Suite EpubReaderEdgeTapSmokeTest passed after 0.331 seconds.
✔ Test run with 147 tests in 26 suites passed after 0.331 seconds.

$ scripts/kit-test.sh --disable-automatic-resolution --filter YabaiUITests
✔ Suite ComponentRenderTest passed after 3.868 seconds.
✔ Test run with 126 tests in 20 suites passed after 3.869 seconds.

$ xcrun swiftc -frontend -parse YabaiKit/Sources/FeatureReaderEPUB/EpubNavigatorConfiguration+Readium.swift YabaiKit/Sources/FeatureReaderEPUB/EpubNavigatorSurface+Readium.swift
(no output; exit 0 — syntax only, not an iOS type check)

$ git diff --check
(no output; exit 0)
```

Final full-suite run:

```text
$ scripts/kit-test.sh --disable-automatic-resolution
✔ Test run with 126 tests in 20 suites passed after 3.227 seconds.  [YabaiUI]
✔ Test run with 147 tests in 26 suites passed after 0.206 seconds. [FeatureReaderEPUB]
✘ Test "Added: startup batch applies changes in order and preserves unrelated values" failed after 0.212 seconds with 1 issue.
✘ Suite LibraryPreferencesAdditionsTest failed after 0.283 seconds with 1 issue.
✘ Test run with 14 tests in 3 suites failed after 0.283 seconds with 1 issue.
...
✔ Suite SourceContractsAddedTest passed after 0.012 seconds.
✔ Test run with 44 tests in 3 suites passed after 0.012 seconds.
Note: Some test targets reported failures:
  - CoreCommonTests (Swift Testing)
```

The full command exits 1 solely for the **documented sandbox limitation** at CoreCommonTests/LibraryPreferencesAdditionsTest.swift:66 (`UserDefaults.synchronize()` cannot commit). All other targets pass, including the final changed sources. The reviewer must run the full suite outside the sandbox to obtain a fully green command. No failing assertion was weakened or disabled. Final logs are retained in ignored build output: `YabaiKit/.build/epub-screens-tests.log`, `epub-screens-ui-tests.log`, and `epub-screens-full-suite.log`. The only compiler warning in the final filtered logs is the existing ZIPFoundation manifest's deprecated watchOS `.v4`; none is emitted by the changed targets. One earlier full run transiently failed the unchanged `PartTwoFixRoundOneTest.anchoredCardStartsItsOwnEntrance` wall-clock animation assertions; the isolated YabaiUI run above passed without changing that test or AppAnchoredCard. The documented CoreCommon startup-commit sandbox failure is tracked separately.

## 6. Plan and design-system update for the reviewer

IOS_PORT_PLAN.md should record: slice 53 screen implementation and Mac owner/render tests added; slice 52 hydration/progression/missing-file duties covered; only Android fragment restoration remains disabled. Keep native simulator build and phone EPUB parity/gesture/rotation checks open; do not mark the reader delivered. The app wiring (line 45) supplies the fonts directory and existing stores/scope; line 57 supplies the optional translation overlay.

The design system already specifies the implemented iPhone EPUB contract. Its component inventory should name the opt-in full-height Contents handle and the reusable reader choice row, colour swatch and scroll-first footnote card. No behavioral design change is proposed. No plan, design-system or other Markdown file outside ios was edited.

## Fix round 1

Completed the eight requested corrections on 2026-12-10. This section supersedes the earlier claims that NotReadable is retryable and that explicit end-of-book taps at notes should be suppressed. Both policies now follow Kotlin deliberately. The reviewer’s two `ReadiumShared.Link` parameter qualifications remain intact at `EpubNavigatorSurface+Readium.swift:127` and `:130`.

### Findings, changes and regression evidence

Production paths below are relative to `YabaiKit/Sources/FeatureReaderEPUB/`; test paths are relative to `YabaiKit/Tests/FeatureReaderEPUBTests/`. `FixTests` means the new `EpubScreensFixRoundOneAddedTests.swift`.

Before changing the failing behavior, ran the nine new test declarations: **eight failed, one compatibility test passed, 41 assertion issues**. To compile those probes, first exposed the note-content argument (still ignored by the old implementation), effective-progression property (still unused by the tap decision), returned the existing `perform` task handle, and extracted the strip tap forwarding method. Thus the red run exercised the old behavior through the new testable boundaries, not missing-symbol/compiler failures. Log: `YabaiKit/.build/epub-fix-round-1-red.log`.

| Request | Change and Kotlin source | Test and observed pre-fix result |
|---|---|---|
| **P1: recognized notes** | `EpubNavigatorSurface+Readium.swift:130` passes supplied HTML to `EpubReaderScreenEffects.swift:118`. Recognized notes synchronously use the existing slice-52 `htmlFootnoteToPlainText`; Go to note is present only when the navigator has a current location in another file. No extraction, navigation or progress write occurs. Ordinary anchors retain extraction and navigation fallback. Matches `ReadiumEpubNavigatorHost.kt:245–265`. | `FixTests:10`, `addedRecognizedNoterefUsesSuppliedContent`: **failed before the fix**, with missing card, extractor calls, navigation and progress writes for the reviewer’s unmarked `reference-a` paragraph. Covers another file, same file and absent current location, including a navigator ahead of the accepted screen event. `FixTests:30`, `addedOrdinaryAnchorsKeepExtractor`, passed before and after: compatibility coverage, not a newly fixed bug. |
| **P2: navigation lifetime** | `EpubReaderScreenState.swift:62` stores screen-owned task handles. `EpubReaderScreenEffects.swift:177` registers/removes `perform` tasks; `:191` cancels them, invalidates the seek identity and clears pending navigation on dispose/retry. Link lookups check cancellation before both outcomes; note-return actions and native location work (`EpubNavigatorSurface+Readium.swift:102`) use the tracked path. The shared caller scope is not cancelled. Mirrors the host’s DisposableEffect and navigation LaunchedEffect (`ReadiumEpubNavigatorHost.kt:397–466`). | `FixTests:47`, `addedDisposeCancelsScreenLaunchedSeek`: **failed before the fix** for dispose and retry; the gated 50% seek moved after publication close and its task was not cancelled. Now also verifies application-scope work still runs and a retried owner can navigate. `FixTests:73`, `addedDisposeInvalidatesDirectSeek`: **failed before the fix**, proving the identity guard protects caller-owned seeks too. `FixTests:85`, `addedRetryCancelsLinkLookup`: **failed before the fix** because a cancelled nil-result lookup resumed navigation logic and marked the new reader touched. |
| **P2: curl deadline** | `EpubPageCurlHost.swift:65` races the complete location-plus-frame wait against one two-second timer. The already-arrived-location branch has the same deadline. A timeout produces false readiness, no adjacent snapshot, and restoration through the existing finish path. Matches `EpubPageCurlLayer.kt:131–147`. | `FixTests:104`, `addedCurlDeadlineIncludesFinalFrame`: **failed before the fix** for both immediate location and a location arriving after 1,990 ms. Separate manual time/frame sources withhold the final frame beyond 2,000 ms; the old code remained pending, then returned true and captured when the frame was released. The fixed test verifies false readiness, no captured frames and restored origin. |
| **P2: effective tap direction** | `EpubNavigatorDriving.swift:11` exposes `effectiveReadingProgression`; `EpubNavigatorSurface+Readium.swift:37` reads `controller.settings.readingProgression`; the fake sets it explicitly. `EpubReaderScreenEffects.swift:86` uses it for the shared page/strip decision, matching `ReadiumEpubNavigatorHost.kt:368`. Metadata-based frame and curl decisions are unchanged. | `FixTests:146`, `addedAutoDirectionUsesEffectiveNavigatorRTL`: **failed before the fix** through both page and strip entry points. Arabic/AUTO metadata with resolved RTL at page 5 moved left to page 4; now it moves to page 6. Also asserts curl still uses metadata. |
| **P3: fetching step** | `EpubReaderScreenState.swift:129–137` resets the document to Loading for an attempt and publishes `document.openingStep(item:)` while obtaining it, then publishes Opening before hydration. Uses the existing reader-core helper unchanged, as `EpubReaderEntry.kt:364–367` does. | `FixTests:161`, `addedRemoteDocumentReportsFetching`: **failed before the fix** with the reviewer’s gated Kavita provider; the old state was Opening while document state was Loading. Now it is Fetching until the provider returns. |
| **Explicit end tap at a note** | `EpubReaderScreenEffects.swift:68` removes the note guard from `finishBook`. The normal location callback’s note guard remains. Kotlin’s unguarded `onEndNavigationRequested` in `EpubReaderEntry.kt:553–556` intentionally saves finished DIRTY progress and invokes completion during a note visit. | `FixTests:177`, `addedExplicitEndTapAtNoteFinishes`: **failed before the fix**, with neither a finished write nor completion. The test first verifies an end-location event during the visit does not save/complete, then verifies the explicit end tap does both. |
| **Hydration failure policy clarification** | No production error-policy change. `EpubScreensAddedTests.swift:9–23` corrects `addedHydrationFailure`: its actual failure is passed to the same `readerErrorActions` resolver used by `ReaderOpeningLayer`, with retry available and no Download again. Expected actions are `[]`, matching `ReaderOpening.kt:137–155`. Cancellation assertions remain. | The strengthened assertion passes for existing Kotlin-compatible behavior. **No pre-fix failure is claimed:** the earlier brief’s Try again requirement was wrong. The direct `retry()` counter assertion was replaced, not treated as UI-action evidence. |
| **Three weakened instrumentation adaptations** | Top/bottom strips call `EpubStripTapSurface.tap(at:in:)` (`EpubReaderEntry+Views.swift:85–96`); the tests call that same method at `(196.5, 1)` and `(196.5, 851)`. `EpubReaderChrome+Views.swift:24–28` extracts the unchanged panel-slot content factory so the Contents adaptation can inspect and render the actual slot content. | `EpubReaderEdgeTapSmokeTest.swift:34`, `:40`, `:64` retain all original names. Contents checks the concrete `EpubTableOfContentsSheet`, owner, slot and visibility, with preferences hidden, and a nonempty ImageRenderer result. These are strengthened passing adaptations, **not claims of reproduced UI defects**. Native gesture hit testing, actual button delivery and the rendered “Contents” accessibility heading still require a mounted/live surface; Mac owner/render checks do not prove them. |

### Files, scope and test accounting

- Changed seven slice-53 production files: `EpubNavigatorDriving.swift`, `EpubNavigatorSurface+Readium.swift`, `EpubPageCurlHost.swift`, `EpubReaderChrome+Views.swift`, `EpubReaderEntry+Views.swift`, `EpubReaderScreenEffects.swift`, `EpubReaderScreenState.swift`.
- Added `EpubScreensFixRoundOneAddedTests.swift` (nine declarations, fourteen parameterized invocations). Changed `EpubScreenTestSupport.swift` for controllable direction, extractor/gates and completion callback; strengthened `EpubScreensAddedTests.swift` and `EpubReaderEdgeTapSmokeTest.swift`. Appended this report. All pre-existing slice files and the reviewer’s report were preserved.
- Kotlin behavior checked for this fix round: `ReadiumEpubNavigatorHost.kt`, `EpubPageCurlLayer.kt`, `EpubReaderEntry.kt`, `EpubNavigatorSurface.kt`, `EpubReaderEdgeTapSmokeTest.kt`, and reader-core `ReaderOpening.kt`; the existing footnote conversion port and reader-core opening helper/resolver were reused. Other module behavior was not changed or exhaustively re-reviewed in this fix round.
- Kotlin inventory remains **110 unit tests and six instrumentation tests**. Existing unit mappings are retained: 109 implemented cases including conditional platform adaptations, one Android FragmentActivity restoration case intentionally disabled because iOS has no counterpart. All six instrumentation names remain owner adaptations; three now have stronger input/view checks. No new skipped or weakened test. The five existing iOS-only cases were not executed here.
- New Mac total: **156 tests in 27 EPUB suites**, up from 147 in 26; the single Android-only disabled test remains. **YabaiUI: 126 tests in 20 suites**. No Android execution or new cross-platform fixture capture was performed.
- No changes to slice-49 reader-core policy or slice-52 logic; no dependency, resource, font, package, Android, signing, branch or commit changes in this round. No new UIKit API. The only newly consumed native API is Readium’s resolved `EPUBNavigatorViewController.settings.readingProgression`, inside the existing `#if canImport(ReadiumNavigator)` boundary. Native syntax parsing passed; this round did not rebuild the simulator or run the phone.

### Commands and final output

All package commands disabled automatic resolution. No fetch was performed. All completed with the expected exit status:

```text
$ scripts/kit-test.sh --disable-automatic-resolution --filter EpubScreensFixRoundOneAddedTests
✘ Suite EpubScreensFixRoundOneAddedTests failed after 0.792 seconds with 41 issues.
✘ Test run with 9 tests in 1 suite failed after 0.792 seconds with 41 issues.
Note: Some test targets reported failures:
  - FeatureReaderEPUBTests (Swift Testing)
[exit 1, before the behavior fixes]

$ scripts/kit-test.sh --disable-automatic-resolution --filter FeatureReaderEPUBTests
✔ Suite EpubScreensFixRoundOneAddedTests passed after 2.474 seconds.
✔ Test heldCurlAppearsAndCancelledTurnRestoresLiveReadiumLocation() passed after 2.486 seconds.
✔ Suite EpubReaderEdgeTapSmokeTest passed after 2.487 seconds.
✔ Test run with 156 tests in 27 suites passed after 2.488 seconds.
[exit 0]

$ scripts/kit-test.sh --disable-automatic-resolution --filter YabaiUITests
✔ Test nativeNavigationFrame() passed after 0.080 seconds.
✔ Suite ComponentRenderTest passed after 6.585 seconds.
✔ Test run with 126 tests in 20 suites passed after 6.587 seconds.
[exit 0]

$ xcrun swiftc -frontend -parse YabaiKit/Sources/FeatureReaderEPUB/EpubNavigatorSurface+Readium.swift
[no output; exit 0 — syntax only, not a simulator type check]

$ git diff --check
[no output; exit 0]
```

Final logs: `YabaiKit/.build/epub-fix-round-1-epub.log` and `epub-fix-round-1-ui.log`. **No warnings in changed targets.** Both logs contain only the existing ZIPFoundation manifest warning about deprecated watchOS `.v4`; that dependency was not edited. The previously intermittent YabaiUI entrance-animation test passed on this run. Also inspected `git diff HEAD`, all affected source differences against a pre-round snapshot, current status, Kotlin sources and the pinned Readium API implementation.

### What IOS_PORT_PLAN.md should now say

Slice 53 fix round 1 resolves the recognized-note, navigation-lifetime, full curl deadline, effective tap direction and fetching-step findings, plus the explicit note-end callback discrepancy. Hydration failure keeps Kotlin’s NotReadable/no-action policy; the incorrect Try again requirement is withdrawn. Eight added regressions were observed failing before the fixes; one additional ordinary-anchor compatibility test passed throughout. Required offline suites pass (EPUB 156, YabaiUI 126). Keep the reviewer’s simulator compilation status distinct from this round’s syntax-only native check, and retain live typography, gesture/hit-testing, rotation, note interaction and phone parity checks. No design-system change is needed for these fixes. The plan was not edited.
