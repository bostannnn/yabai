import CoreModel
import FeatureReaderCore
import SwiftUI
import YabaiUI

struct PdfReaderChrome: View {
  let screen: PdfReaderScreenState
  let window: CGSize
  let safeArea: ReaderFrameInsets

  var body: some View {
    let ids = Array(0..<max(0, screen.pageCount))
    let open = screen.pagesOpen
    ReaderControlsFrame(panel: open ? .pages : .none, landscape: window.width > window.height,
                        safeArea: safeArea, darkBars: false) {
      // Balance the extra trailing arrow and its inter-button gap.
      LoopReaderAction("left", "Back to library", "reader-back",
                       action: open ? screen.dismissPages : screen.lifecycle.close)
        .padding(.trailing, AppLayout.minimumTouch + AppLayout.countGap)
      LoopReaderHeading(title: screen.item.title, subtitle: screen.item.bookMetadata?.primaryAuthor())
        .accessibilityIdentifier("reader-title")
      LoopReaderAction("prev", "Previous page", "reader-previous-page", action: screen.navigatePrevious)
        .disabled(screen.safePageIndex == 0)
      LoopReaderAction("next", "Next page", "reader-next-page", action: screen.navigateNext)
        .disabled(ids.isEmpty)
    } dock: {
      PdfDock(screen: screen, ids: ids, portrait: window.width <= window.height)
    } panels: { slot in
      if !ids.isEmpty {
        ReaderPagesPanel(isOpen: open, ids: ids, selectedPages: screen.selectedPages, rightToLeft: false,
                         slot: slot, footer: screen.position.footer, identifier: "pdf-pages-panel",
                         currentIdentifier: "pdf-pages-current", onDismiss: screen.dismissPages,
                         onSelect: screen.navigateToPage) { index in
          PdfPageThumbnail(screen: screen, index: index)
        }
      }
    }
  }
}

/// Scrubbing changes the strip and the two labels. The picker, arrows,
/// Finish and the saved position continue to use the committed page.
struct PdfDock: View {
  let screen: PdfReaderScreenState
  let ids: [Int]
  let portrait: Bool
  @State private var preview: Float?

  var stripVisible: Bool { portrait && !ids.isEmpty && !screen.pagesOpen }

  func shown(at fraction: Float?) -> PdfDockPosition {
    PdfDockPosition(screen.safePageIndex, ids.count, preview: fraction)
  }

  var body: some View {
    let position = shown(at: preview)
    ReaderLoopDock(stripVisible: stripVisible) {
      ReaderPageStrip(ids: ids, selectedIndex: position.index, reversed: false,
                      identifier: PdfPreviewDefaults.stripTag) { index, selected in
        LoopPageTile(String(index + 1), selected: selected, action: { screen.navigateToPage(index) }) {
          PdfPageThumbnail(screen: screen, index: index)
            .frame(height: LoopPageLayout.thumbHeight)
        }
        .accessibilityLabel("PDF page \(index + 1)")
        .accessibilityIdentifier("reader-page-preview-\(index + 1)")
      }
    } row: {
      LoopReaderAction("grid", "Pages", "reader-pages", action: screen.togglePages)
        .disabled(ids.isEmpty)
        .accessibilityAddTraits(screen.pagesOpen ? .isSelected : [])
      ReaderDockSeek(position: preview ?? position.fraction, percent: position.percentLabel, label: position.label,
                     reversed: false, accessibilityValue: position.accessibilityValue,
                     onPreview: { preview = $0 }, onSeek: screen.seek, onStep: screen.adjust)
        .disabled(ids.count < 2)
      ReaderDockFinish(identifier: "pdf-finish", action: screen.finishAction)
    }
  }
}

/// The strip proposes a height only. The picker proposes a fixed cell, so
/// centre the same page shape inside it without stretching wide or tall pages.
struct PdfPageThumbnail: View {
  let screen: PdfReaderScreenState
  let index: Int
  @State private var preview = PdfPreviewItemState()
  @State private var revealed = false
  @Environment(\.loopColors) private var colors
  @Environment(\.accessibilityReduceMotion) private var reduced

  var body: some View {
    let image = preview.result.ready?.bitmap
    let aspect = pdfThumbnailAspect(width: image?.width ?? 0, height: image?.height ?? 0)
    let shape = RoundedRectangle(cornerRadius: LoopPageLayout.pictureCorner, style: .circular)
    shape.fill(colors.wash)
      .aspectRatio(CGFloat(aspect), contentMode: .fit)
      .overlay {
        if let image {
          Image(decorative: image, scale: 1).resizable().interpolation(.high).scaledToFit()
            .opacity(revealed || !preview.shouldFade ? 1 : 0)
            .animation(reduced ? nil : AppMotion.effects, value: revealed)
            .onAppear { revealed = true }
        }
      }
      .clipShape(shape)
      .overlay { shape.strokeBorder(colors.hair, lineWidth: AppLayout.hairline) }
      .task(latest: PreviewKey(revision: screen.documentRevision, index: index)) {
        try? await preview.load(screen: screen, index: index)
      }
      .onDisappear { preview.clear() }
  }
}
