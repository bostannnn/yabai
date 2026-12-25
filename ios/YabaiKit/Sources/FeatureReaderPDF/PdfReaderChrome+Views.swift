import CoreModel
import FeatureReaderCore
import SwiftUI
import YabaiUI

struct PdfReaderChrome: View {
  let screen: PdfReaderScreenState
  let window: CGSize
  var body: some View {
    ReaderChromeFrame(panelOpen: false, onDismissPanel: {}) {
      ReaderTopBar(title: screen.item.title, subtitle: screen.item.bookMetadata?.primaryAuthor(), onBack: screen.lifecycle.close) {
        ReaderBarButton(.previous, onClick: screen.navigatePrevious,
          enabled: screen.pageCount > 0 && screen.currentPageIndex > 0)
        ReaderBarButton(.next, onClick: screen.navigateNext, enabled: screen.pageCount > 0)
      }
    } dock: {
      if screen.pageCount > 0, PdfReaderPhoneLayout.stripHeight(width: Float(window.width), height: Float(window.height)) != nil {
        ReaderDock(strip: { PdfPagePreviewStrip(screen: screen) }, row: { dockRow })
      } else { ReaderDock { dockRow } }
    } panels: { _ in }
  }
  var dockRow: ReaderDockProgress {
    ReaderDockProgress(progress: screen.progress, percentLabel: "\(Int((clamped(screen.progress, 0, 1) * 100).rounded()))%",
      positionLabel: screen.pageCount > 0 ? "\(screen.safePageIndex + 1) / \(screen.pageCount)" : "",
      page: screen.pageCount > 0 ? screen.safePageIndex + 1 : 0, pageCount: screen.pageCount,
      onPageTurn: { screen.navigateToPage(screen.safePageIndex + ($0 == .Next ? 1 : -1)) },
      onProgressSelected: { value in
        guard screen.pageCount > 0 else { return }
        screen.navigateToPage(Int((value * Float(screen.pageCount - 1)).rounded()))
      })
  }
}
private enum PdfPreviewLayout {
  static let height = CGFloat(PdfPreviewDefaults.thumbnailHeight)
  static let width = height * CGFloat(PdfPreviewDefaults.widthRatio)
  static let ring: CGFloat = 2
  static let labelHeight: CGFloat = 16
  static let labelStyle = DesignTokens.Typography.labelSmall.adjusted(size: 12, lineHeight: 16)
  static let totalHeight = height + AppLayout.countGap + labelHeight
}
struct PdfPagePreviewStrip: View {
  let screen: PdfReaderScreenState
  var body: some View {
    ScrollViewReader { proxy in
      ScrollView(.horizontal) {
        LazyHStack(alignment: .top, spacing: AppLayout.controlInset) {
          ForEach(0..<screen.pageCount, id: \.self) { index in PdfPagePreviewItem(screen: screen, index: index).id(index) }
        }.padding(.horizontal, AppLayout.controlInset)
      }.scrollIndicators(.hidden)
        .onChange(of: PreviewKey(revision: screen.documentRevision, index: screen.safePageIndex), initial: true) { _, key in
          proxy.scrollTo(max(0, key.index - 2), anchor: .leading)
        }
    }.frame(height: PdfPreviewLayout.totalHeight).accessibilityElement(children: .contain)
      .accessibilityIdentifier(PdfPreviewDefaults.stripTag)
  }
}
private struct PdfPagePreviewItem: View {
  let screen: PdfReaderScreenState
  let index: Int
  @State private var preview = PdfPreviewItemState()
  @Environment(\.loopColors) private var colors
  @Environment(\.appTheme) private var theme
  var body: some View {
    let tokens = readerOverlayTokens(theme: theme)
    let selected = screen.safePageIndex == index
    VStack(spacing: AppLayout.countGap) {
      AppReaderThumbnail(selected: selected, ring: PdfPreviewLayout.ring, accent: colors.action,
        action: { screen.navigateToPage(index) }) {
        ZStack {
          tokens.colors.fallbackPage.color
          if let page = preview.result.ready {
            Image(decorative: page.bitmap, scale: 1).resizable().interpolation(.high).scaledToFit().accessibilityLabel(page.contentDescription)
          } else if preview.result == .Loading { AppCircularProgress() }
          else { PdfPreviewFallback(pageIndex: index) }
        }
      }.frame(width: PdfPreviewLayout.width, height: PdfPreviewLayout.height)
      .accessibilityLabel("PDF page \(index + 1)")
      .accessibilityIdentifier("reader-page-preview-\(index + 1)")
      Text("\(index + 1)").appTextStyle(PdfPreviewLayout.labelStyle.adjusted(weight: selected ? AppWeight.strong : AppWeight.caption))
        .foregroundStyle(selected ? colors.action : tokens.colors.secondaryText.color).monospacedDigit()
    }.frame(width: PdfPreviewLayout.width)
      .task(id: PreviewKey(revision: screen.documentRevision, index: index)) { try? await preview.load(screen: screen, index: index) }
      .onDisappear { preview.clear() }
  }
}
struct PdfPreviewFallback: View {
  let pageIndex: Int
  @Environment(\.appTheme) private var theme
  var body: some View {
    Text("\(pageIndex + 1)").appTextStyle(DesignTokens.Typography.labelMedium)
      .foregroundStyle(readerOverlayTokens(theme: theme).colors.tertiaryText.color)
  }
}
