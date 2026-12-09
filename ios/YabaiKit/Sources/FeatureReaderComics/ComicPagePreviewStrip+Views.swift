import CoreModel
import FeatureReaderCore
import Observation
import SwiftUI
import YabaiUI

enum ComicPreviewLayout {
  static let selectedEdge: CGFloat = 2 // PreviewSelectedEdge in Kotlin.
  static let spreadGap = AppLayout.smallGap
  static let thumbnailHeight: CGFloat = 70
  static let labelHeight: CGFloat = 16
  static let labelStyle = DesignTokens.Typography.labelSmall.adjusted(size: 12, lineHeight: 16)
  static let totalHeight = thumbnailHeight + AppLayout.countGap + labelHeight
}
@MainActor @Observable public final class ComicPreviewState {
  public private(set) var version: Int64 = 0
  public private(set) var results: ModelStringMap<ComicPagePreviewResult> = [:]
  private let sleep: ComicReaderSleep
  public init(sleep: @escaping ComicReaderSleep = comicReaderSleep) { self.sleep = sleep }
  public func observe(item: ReadableItem, spread: ComicPageSpread, source: any ComicPageSource) async throws {
    for try await value in source.observePagePreviewVersion(item: item, pages: spread.pages.map(\.spec), options: PreviewOptions) {
      try Task.checkCancellation(); version = value
    }
  }
  public func load(item: ReadableItem, spread: ComicPageSpread, source: any ComicPageSource,
                   enabled: Bool, retryUnavailable: Bool, coordinator: ReaderWorkCoordinator? = nil) async throws {
    guard enabled else { results = [:]; return }
    try await coordinator?.awaitReaderBestEffortWorkAllowed()
    let loaded = try await loadSpreadPreviewPages(item: item, spread: spread, pageSource: source, readerWorkCoordinator: coordinator)
    try Task.checkCancellation()
    results = ModelStringMap(loaded.map { ($0.pageId, $0.result) })
    if retryUnavailable && loaded.contains(where: { $0.result == .unavailable }) {
      try await sleep(PreviewUnavailableRetryDelayMillis)
      try await coordinator?.awaitReaderBestEffortWorkAllowed()
      let retried = try await loadSpreadPreviewPages(item: item, spread: spread, pageSource: source, readerWorkCoordinator: coordinator)
      try Task.checkCancellation(); results = ModelStringMap(retried.map { ($0.pageId, $0.result) })
    }
  }
}
struct PreviewLoadStateKey: Hashable { let version: Int64; let enabled: Bool; let spread: ComicPageSpread }

struct ComicPagePreviewStrip: View {
  let screen: ComicsReaderScreenState
  let enabled: Bool
  var body: some View {
    GeometryReader { geometry in
      strip(spreads: spreads(in: geometry.size))
    }.frame(height: ComicPreviewLayout.totalHeight).accessibilityIdentifier(ComicPagePreviewStripTag)
  }
  func spreads(in size: CGSize) -> [ComicPageSpread] {
    let reader = screen.reader
    let double = shouldUseDoublePageSpreads(spreadMode: reader?.readerMode == .paged ? reader?.spreadMode ?? .Auto : .Single,
      maxWidthDp: Float(size.width), maxHeightDp: Float(size.height), pageCount: screen.pages.count)
    return buildComicPageSpreads(pages: screen.pages, readingDirection: reader?.readingDirection ?? .ltr,
      useDoublePageSpreads: double, pageMetadataById: screen.plan.state.metadataByPageId)
  }
  private func strip(spreads: [ComicPageSpread]) -> some View {
    let displaySpreads = screen.reader?.readingDirection == .rtl ? spreads.reversed() : spreads
    let current = clamped(screen.reader?.currentPage ?? 0, 0, max(0, screen.pages.count - 1))
    return ScrollViewReader { proxy in
      ScrollView(.horizontal) {
        LazyHStack(alignment: .top, spacing: AppLayout.controlInset) {
          ForEach(Array(displaySpreads.enumerated()), id: \.element.id) { _, spread in
            ComicSpreadPreviewItem(screen: screen, spread: spread, enabled: enabled,
              selected: spread.pageIndexes.contains(current))
              .id(textKey(spread.id))
          }
        }.padding(.horizontal, AppLayout.controlInset)
      }.scrollIndicators(.hidden)
        .onChange(of: targetID(spreads: spreads, current: current), initial: true) { _, id in if let id { proxy.scrollTo(id, anchor: screen.reader?.readingDirection == .rtl ? .trailing : .leading) } }
        .task(id: StripPrefetchKey(page: screen.reader?.currentPage ?? 0, pages: screen.pages, enabled: enabled)) {
          guard enabled else { return }
          do { try await screen.coordinator?.awaitReaderBestEffortWorkAllowed(); try Task.checkCancellation() } catch { return }
          let current = screen.reader?.currentPage ?? 0
          screen.source.prefetchPagePreviews(item: screen.item, pages: screen.pages.previewPrefetchWindow(currentPage: current), options: PreviewOptions, priorityPageIndex: current)
        }
    }
  }
  private func targetID(spreads: [ComicPageSpread], current: Int) -> [UInt16]? {
    let target = spreads.firstIndex { $0.pageIndexes.contains(current) } ?? current
    return spreads.isEmpty ? nil : textKey(spreads[max(0, target - 2)].id)
  }
  private struct StripPrefetchKey: Hashable { let page: Int; let pages: [ComicPageSpec]; let enabled: Bool }
}
private struct ComicSpreadPreviewItem: View {
  let screen: ComicsReaderScreenState
  let spread: ComicPageSpread
  let enabled: Bool
  let selected: Bool
  @State private var state: ComicPreviewState
  @Environment(\.appTheme) private var theme
  init(screen: ComicsReaderScreenState, spread: ComicPageSpread, enabled: Bool, selected: Bool) {
    self.screen = screen; self.spread = spread; self.enabled = enabled; self.selected = selected
    _state = State(initialValue: ComicPreviewState(sleep: screen.sleep))
  }
  var body: some View {
    let tokens = readerOverlayTokens(theme: theme)
    let height = ComicPreviewLayout.thumbnailHeight
    let innerHeight = selected ? height - ComicPreviewLayout.selectedEdge * 2 : height
    VStack(spacing: AppLayout.countGap) {
      AppReaderThumbnail(selected: selected, ring: ComicPreviewLayout.selectedEdge, accent: tokens.colors.accent.color,
        action: { try? screen.selectPage(spread.resumePageIndex) }) {
        HStack(spacing: ComicPreviewLayout.spreadGap) {
          ForEach(Array(spread.pages.enumerated()), id: \.offset) { _, page in
            ComicPagePreviewImage(page: page.spec, result: state.results[page.spec.id] ?? .unavailable)
              .frame(width: CGFloat(previewPageWidth(spreadPage: page, result: state.results[page.spec.id], previewHeight: Float(innerHeight))), height: innerHeight)
          }
        }
      }.frame(height: height)
      Text((try? spread.previewLabel()) ?? "").appTextStyle(ComicPreviewLayout.labelStyle.adjusted(weight: selected ? 600 : 500))
        .foregroundStyle((selected ? tokens.colors.primaryText : tokens.colors.secondaryText).color).monospacedDigit()
    }.frame(width: CGFloat(previewItemWidth(spread: spread, previewResults: state.results, previewHeight: Float(height))))
      .task(id: spread) { try? await state.observe(item: screen.item, spread: spread, source: screen.source) }
      .task(id: PreviewLoadStateKey(version: state.version, enabled: enabled, spread: spread)) {
        try? await state.load(item: screen.item, spread: spread, source: screen.source, enabled: enabled, retryUnavailable: true, coordinator: screen.coordinator)
      }
  }
}
struct ComicPagePreviewImage: View {
  let page: ComicPageSpec
  let result: ComicPagePreviewResult
  @Environment(\.appTheme) private var theme
  var body: some View {
    let tokens = readerOverlayTokens(theme: theme)
    if let image = result.image {
      Image(decorative: image, scale: 1).resizable().interpolation(.high).scaledToFit().accessibilityLabel(page.contentDescription)
    } else {
      Text("\(page.pageIndex + 1)").appTextStyle(DesignTokens.Typography.labelMedium)
        .foregroundStyle(tokens.colors.tertiaryText.color).frame(maxWidth: .infinity, maxHeight: .infinity)
        .background(tokens.colors.fallbackPage.color, in: RoundedRectangle(cornerRadius: tokens.shapes.previewItem))
    }
  }
}
