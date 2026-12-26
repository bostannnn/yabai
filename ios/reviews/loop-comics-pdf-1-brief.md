# Brief 1: one set of reader controls for EPUB, comics and PDF (iPhone)

For a fresh Codex session, 27 December 2026. Android has it. This is the first of three jobs: it settles the shared controls and moves EPUB onto
them with its look unchanged. Comics (brief 2) and PDF (brief 3) then run side by side on top of it, so **the names and signatures below are a contract**.

**Rules.** This is a personal project. Load no skills from your own global instructions, use no work tools and nothing outside this repository.
Read `AGENTS.md`. Write only under `ios/`. No commits, no `git stash`, no simulator, no `xcodebuild`. Every build or test goes through the lock:
`lockf -k /tmp/yabai-heavy.lock scripts/kit-test.sh --filter '<targets>'`; waiting for it is normal. The first build takes some minutes. There are
about 20 GB free on this disk: make no second build folder.

**Files.** You may change `FeatureReaderCore`, `FeatureReaderEPUB` and their tests. In `YabaiUI` **add new files only**; another session owns the rest of
it, `FeatureLibrary` and `YabaiApp`. Don't touch `FeatureReaderComics` or `FeatureReaderPDF`: they must still compile and pass, so the old
`ReaderTopBar`, `ReaderDock`, `ReaderDockProgress`, `ReaderBarButton`, `ReaderChromeFrame` and `AppReaderThumbnail` stay until brief 2 and 3 have left them.

**The specification** is the Kotlin in `../feature/reader-core/src/main/java/com/example/unifiedreader/feature/reader/core/`: `ReaderBars.kt`, `ReaderSlider.kt`,
`ReaderControlsFrame.kt`, `ReaderPageTile.kt`, `ReaderPageStrip.kt`, `ReaderPagesPanel.kt`, `ReaderSettingsPanel.kt`, `ReaderSettingsPreview.kt`, `ReaderPreviewTransform.kt`,
`ReaderZoomPill.kt`, `ReaderZoomWindow.kt`, `ReaderBarsOverDark.kt`, with `ReaderPreviewTransformTest` and `ReaderZoomWindowTest`; the measures in
`../core/ui-components/src/main/java/com/example/unifiedreader/ui/components/LoopPageDefaults.kt`; the rules in `../docs/design/system/project/components/ReaderPages/README.md`; and
"Comics and PDF" in `../docs/design/loop-system/implementation/STATUS.md`. One Swift file per Kotlin file, the same names. Where the iPhone differs it says so here.

What the iPhone already has and you must reuse: `LoopReaderBar`, `LoopReaderAction`, `LoopReaderHeading`, `LoopReaderProgress`, `LoopReaderMaterial`, `LoopReaderLayout`
(`YabaiUI/LoopReaderControls.swift`), `loopReaderTabs()`, `LoopViewTab`, `ReaderPanel`, `ReaderPanelSlot`, `AppPanelHeader`, `ReaderZoomViewportState`, `ImmersiveReaderOverlay`.

## 1. `YabaiUI/LoopReaderPages.swift` (new)

- `package enum LoopPageLayout`: `LoopPageDefaults` in Swift. Tile padding 4, tile corner 9, picture corner 5, ring 2, label gap 3, strip gap 8, strip padding 6 at the
  sides and 9 on top, end fade 22, `thumbHeight` 66 (phones only), spread gap 1, picker gap 10, picker padding 18 / 4 on top / 18 below, picker columns 3, picture aspect 2:3,
  map height 30, map aspect 0.4…2, preview margin 8. The number is 12 on 16, weight 690, tabular.
- `package struct LoopPageTile<Picture: View>`: `init(_ label: String, selected: Bool, action:, @ViewBuilder picture:)`. Picture over number in one button, at least 44 × 44, all of
  it takes the tap. Selected: ring and wash in `colors.action` around both, faded in and out with `AppMotion.effects` (nothing with Reduce Motion); the picture never changes size.
  `.isSelected` trait. The caller sets label and identifier for VoiceOver.
- `package extension View { func loopEdgeFade(_ edges: Edge.Set, length: CGFloat) -> some View }`: a mask, only on the edges given. Horizontal and bottom are needed. It must not
  rebuild the content when an edge comes or goes.
- `package struct LoopReaderZoomMap` and `package struct LoopReaderZoomPillBody`: see 5.
- `package extension AppTheme { var overDarkPages: AppTheme }`: what `ReaderBarsOverDark` does. A dark theme returns itself. A light one returns a theme from its own inverse colours, so
  that everything that reads `loopColors`, `readerBarTokens` or `appTheme` becomes dark. `loopColors` looks its palette up by `appTheme.id`, so find the way that gives the inverse
  colours without editing `LoopColors.swift` (for example an `id` whose palette is dark but **only** if the result equals the values Kotlin's `inverted()` gives; if that can't be done
  without editing an existing YabaiUI file, make the smallest edit there, one line if possible, and say so first thing in your report).
  Test: in each of the 11 themes the bar's ground is dark, ink ≥ 7:1, second ink ≥ 4.5:1, accent ≥ 4.5:1 (as `ReaderBarsOverDarkTests` does for the old tokens).

## 2. `FeatureReaderCore/ReaderControlsFrame+Views.swift`

```swift
package enum ReaderPanelKind: Sendable { case none, pages, settings }

package struct ReaderControlsFrame<Header: View, Dock: View, Panels: View>: View {
  package init(panel: ReaderPanelKind, landscape: Bool, safeArea: ReaderFrameInsets, darkBars: Bool = false,
               @ViewBuilder header: () -> Header, @ViewBuilder dock: () -> Dock,
               @ViewBuilder panels: @escaping (ReaderPanelSlot) -> Panels)
}
```

It is `EpubReaderChrome.body` made general, and EPUB must look and behave exactly as now through it:

- Header at `landscape ? 14 : max(47, safe.top - 15)`, dock at `max(22, safe.bottom - 15)`, 14 from the sides inside the horizontal safe area. EPUB's `dockBottom` moves to a shared function.
- `header` and `dock` are the *contents* of a `LoopReaderBar`; the frame draws the bars. The dock may be higher than one row, and `readerDockReach` follows its real height.
- Settings open: both bars go. Pages or contents open: the bars stay underneath, hidden from VoiceOver, taking no touches. (That is what EPUB does today.)
- `darkBars` puts `overDarkPages` and the dark colour scheme on the two bars only. Panels keep the app's theme.
- **A tap between a bar's buttons stays on the bar.** The pages below are UIKit touch views. Make sure of it in the shared place and say how; a UIKit hit test in a hosted window on the
  Mac or a reasoned note, whichever is possible.
- The old frame refreshed its accessibility bounds after a rotation with `.id(width)` (read the comment in `ReaderChromeFrame`). Keep that quality.

## 3. The dock

`FeatureReaderCore/ReaderDock+Views.swift` (name the type so that it doesn't clash with the old `ReaderDock`):

```swift
package struct ReaderLoopDock<Strip: View, Row: View>: View {          // strip over the row, folds away
  package init(stripVisible: Bool, @ViewBuilder strip: () -> Strip, @ViewBuilder row: () -> Row)
}
package struct ReaderDockSeek: View {                                   // LoopReaderProgress with its VoiceOver
  package init(position: Float, percent: String, label: String, reversed: Bool, accessibilityValue: String,
               onPreview: @escaping (Float?) -> Void, onSeek: @escaping (Float) -> Void, onStep: @escaping (AccessibilityAdjustmentDirection) -> Void)
}
package struct ReaderDockFinish: View { package init(identifier: String, action: (() -> Void)?) }   // slides in; keeps its gap while away
package func readerSeekPage(_ fraction: Float, _ count: Int) -> Int
package func readerPagePosition(_ index: Int, _ count: Int) -> Float    // last page in sight / (count - 1)
package func readerPagePercent(_ index: Int, _ count: Int) -> Float     // (index + 1) / count
```

- The strip folds with `AppMotion.spatial` and fades with `AppMotion.effects`; at once with Reduce Motion. The row stays where it is.
- `ReaderDockSeek` keeps the identifier `reader-page-slider`, the label "Reading position", the custom content "Progress" and the adjustable action, as in `EpubReadingSlider`.
- While `ReaderDockFinish` is away, the count beside it keeps clear of the bar's round corner; when it comes, the slider doesn't jump.

## 4. The strip and the picker

`FeatureReaderCore/ReaderPageStrip+Views.swift`

```swift
package struct ReaderPageStrip<ID: Hashable, Item: View>: View {
  package init(ids: [ID], selectedIndex: Int, reversed: Bool, identifier: String, @ViewBuilder item: @escaping (_ index: Int, _ selected: Bool) -> Item)
}
```

- `reversed` lays the first page at the right end (right-to-left comics), numbers stay as they are. Lazy.
- It opens with the selected tile in the middle, without a jump that can be seen, and glides there (`AppMotion.spatial`) when the selection changes, also when the slider drags it
  quickly through many pages: a new target replaces the old one. Far targets (`readerStripNeedsJump`, ported with its test) go there at once. Tiles have different widths and load late: the
  current one must still end in the middle after its picture has arrived. `ScrollPosition` / `scrollTo(id, anchor: .center)` is fine if it does this.
- `loopEdgeFade` only on the ends that have more pages.
- The strip is as high as a tile plus 9. Text grows with the system's size up to the same limit as the slider (`xxxLarge`).

`FeatureReaderCore/ReaderPagesPanel+Views.swift`

```swift
package struct ReaderPagesPanel<ID: Hashable, Picture: View>: View {
  package init(isOpen: Bool, ids: [ID], selectedPages: Set<Int>, rightToLeft: Bool, slot: ReaderPanelSlot, footer: String, identifier: String,
               currentIdentifier: String, onDismiss: @escaping () -> Void, onSelect: @escaping (Int) -> Void, @ViewBuilder picture: @escaping (Int) -> Picture)
}
```

- `ReaderPanel` with `height: .contents` (73 %, from the start) and `placement: .start` as the EPUB contents use; at the right edge in landscape as the phone's sheets do. `AppPanelHeader("Pages",
  subtitle: "46 pages" / "1 page", onBack, onClose)` with `identifier + "-close"` on ×, as in `EpubTableOfContentsSheet`.
- Three columns; every cell a `LoopPageTile` with a 2:3 place for the picture; `rightToLeft` turns the grid's order, not the pictures or the numbers. Label for VoiceOver "Go to page 7"; the current
  ones carry `currentIdentifier`.
- It opens one row above the current page (`readerPickerStart`, `readerPickerTrim`, ported with tests), already there when the sheet comes in. The bottom edge fades while there is more. The footer is one
  muted line ("Page 2 of 10 · 20%"), in portrait only.
- A tap closes the sheet and then turns the page.

## 5. The settings panel, the live copy and the zoom pill

- `ReaderSettingsPanel+Views.swift`: move EPUB's header (`AppPanelHeader("Reading settings")` with `EpubSettingsDone`), its tab row (the `ViewThatFits` with `loopReaderTabs()` and the divider), its muted heading
  and `EpubDiagramOption` with its background here, as `ReaderSettingsHeader(identifier:onDone:)`, `ReaderSettingsTabs(_ labels: [(Tab, String)], selected:, onSelected:)` (generic over the tab), `ReaderChoiceLabel`,
  `ReaderDiagramOption` and `ReaderIconOption` (the Slide/Curl button of `EpubLayoutControls`), and use them in EPUB. Nothing there may look different. The sheet's height rule in `EpubPreferencesSheet`
  (`min(516, 61 %)`, 70 % above the Large text size) moves here too: `ReaderPanelSlot.settings(for: DynamicTypeSize)`.
- `ReaderPreviewTransform.swift`: `readerPreviewTransform(window: CGSize, safeArea: ReaderFrameInsets, landscape: Bool, sheet: CGFloat, page: CGSize) -> (scale: CGFloat, center: CGPoint)`. The phone's version: in portrait
  the page fits, whole, 8 from every edge, into what is left between the top safe area and the sheet (`sheet` = the height it really has); in landscape into what is left beside the 360 wide panel. Never larger than 1.
  Empty page or window: unchanged. Port the tests that apply and add the phone's.
- `ReaderSettingsPreview.swift`: `package extension View { func readerSettingsPreview(_ open: Bool, transform:) -> some View }`. The live page is moved and scaled as one layer (`scaleEffect` + `offset`/`position`, nothing laid out again),
  with `AppMotion.spatial`, at once with Reduce Motion. While it is open the page takes no touches.
- `ReaderZoomWindow.swift` as in Kotlin, built from `ReaderZoomViewportState` (`ReaderZoomViewportState.window`), with its tests.
- `ReaderZoomPill+Views.swift`: `package struct ReaderZoomPill: View { package init(position: String, window: @escaping @MainActor () -> ReaderZoomWindow, onWholePage: @escaping () -> Void) }`. The glass of the bars, at least 48 high,
  corner 26; the map (the page in `wash` with a `hair` edge, the part in sight in `action` at 35 % with an edge), "3 / 10" at 13 tabular, a 1 × 22 `hair`, then the button: collapse glyph and "Whole page" at weight 690 in `action`.
  16 at the sides of each half, so nothing touches the round corner. Map and number are one element for VoiceOver ("Page 3 of 10, zoomed in"), the button has the identifier `reader-whole-page`. Only the map may redraw while a finger pans.
  The collapse glyph: look in `Generated/LoopPaths.swift` for the one Android's `LoopIcons.Collapse` uses; if it isn't there, draw the same path the way `EpubLayoutControls` draws its diagrams.
- Where the pill stands (the frame's job, one place for comics and PDF): `package struct ReaderZoomPillPlace<Pill: View>`: centred, 14 above the dock while the bars are out, otherwise at the dock's own bottom inset. It moves with
  `AppMotion.spatial` when the bars come and go.

## 6. EPUB

`EpubReaderChrome`, `EpubPreferencesSheet`, `EpubReaderPreferencesPane`, `EpubLayoutControls` and `EpubReadingSlider` go through the shared pieces. Same identifiers, labels, order for VoiceOver, sizes and movement. Its render tests must not change. No other change to EPUB.

## Before you finish

`lockf -k /tmp/yabai-heavy.lock scripts/kit-test.sh --filter 'YabaiUITests|FeatureReaderCoreTests|FeatureReaderEPUBTests|FeatureReaderComicsTests|FeatureReaderPDFTests'`. No literal numbers, raw buttons or SF Symbols in the features
(`DesignSystemRuleTest` and its neighbours). Never raise a baseline. A test with waits can fail on a busy Mac: run it again with `--no-parallel` before you call it a fault. iOS-only code can't be compiled here: read it twice.

**Report** in `reviews/loop-comics-pdf-1-swift.md`, short: what you built by file with the final signatures, what differs from Android and why, questions, what only a simulator can show, the commands and their last lines. Keep paths of
this Mac and names of work services out of it: the repository is public.
