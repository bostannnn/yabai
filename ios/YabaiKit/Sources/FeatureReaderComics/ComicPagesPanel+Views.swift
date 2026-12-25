import CoreModel
import FeatureReaderCore
import SwiftUI
import YabaiUI

struct ComicPagesPanel: View {
  let screen: ComicsReaderScreenState
  let currentPageIndexes: Set<Int>
  let isOpen: Bool
  let slot: ReaderPanelSlot
  let onDismiss: () -> Void
  var body: some View {
    ReaderPanel(visible: isOpen, placement: .start, width: ReaderChromeDefaults.pagesWidth, slot: slot,
      onDismissRequest: onDismiss, testTag: ComicPagesPanelTag) {
      AppPanelHeader("Pages", subtitle: comicPagesSubtitle(issueLabel: comicReaderTitles(item: screen.item).title, pageCount: screen.pages.count),
        onClose: onDismiss, closeIdentifier: ComicPagesPanelTag + "-close")
      ScrollViewReader { proxy in
        ScrollView {
          LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: AppLayout.controlInset), count: PagesGridColumns), spacing: AppLayout.controlInset) {
            ForEach(screen.pages, id: \.pageIndex) { page in
              ComicPagesGridItem(screen: screen, page: page, selected: currentPageIndexes.contains(page.pageIndex)) {
                onDismiss(); try? screen.selectPage(page.pageIndex)
              }.id(page.pageIndex)
            }
          }.padding(.horizontal, AppLayout.gutter).padding(.top, AppLayout.smallGap).padding(.bottom, AppLayout.controlInset)
        }.appSheetScrollContent().onChange(of: isOpen, initial: true) { _, value in
          if value, let first = currentPageIndexes.min() { proxy.scrollTo(max(0, first - PagesGridColumns), anchor: .top) }
        }
      }
      ReaderPanelFooter(position: comicPagesPositionLabel(pageIndexes: currentPageIndexes, pageCount: screen.pages.count),
        percent: (try? comicPercentLabel(progress: screen.progressFraction)) ?? "")
    }
  }
}
private struct ComicPagesGridItem: View {
  static let selectedRing: CGFloat = 2.5
  let screen: ComicsReaderScreenState
  let page: ComicPageSpec
  let selected: Bool
  let onClick: () -> Void
  @State private var state: ComicPreviewState
  @Environment(\.loopColors) private var colors
  @Environment(\.appTheme) private var theme
  init(screen: ComicsReaderScreenState, page: ComicPageSpec, selected: Bool, onClick: @escaping () -> Void) {
    self.screen = screen; self.page = page; self.selected = selected; self.onClick = onClick
    _state = State(initialValue: ComicPreviewState(sleep: screen.sleep))
  }
  private var spread: ComicPageSpread {
    .init(id: page.id, pages: [.init(spec: page)], pageIndexes: [page.pageIndex], resumePageIndex: page.pageIndex, progressLabel: "")
  }
  var body: some View {
    let tokens = readerOverlayTokens(theme: theme)
    VStack(spacing: AppLayout.countGap) {
      AppReaderThumbnail(selected: selected, ring: Self.selectedRing, accent: colors.action, action: onClick) {
        ComicPagePreviewImage(page: page, result: state.results[page.id] ?? .unavailable)
          .frame(maxWidth: .infinity, maxHeight: .infinity)
      }.aspectRatio(2/3, contentMode: .fit)
        .accessibilityLabel("Go to page \(page.pageIndex + 1)")
      Text("\(page.pageIndex + 1)").appTextStyle(ComicPreviewLayout.labelStyle.adjusted(weight: selected ? AppWeight.strong : AppWeight.caption))
        .monospacedDigit().foregroundStyle(selected ? colors.action : tokens.colors.secondaryText.color)
        .accessibilityIdentifier(selected ? ComicPagesCurrentTag : "")
    }
    .task { try? await state.observe(item: screen.item, spread: spread, source: screen.source) }
    .task(id: state.version) { try? await state.load(item: screen.item, spread: spread, source: screen.source, enabled: true, retryUnavailable: false, coordinator: screen.coordinator) }
  }
}
