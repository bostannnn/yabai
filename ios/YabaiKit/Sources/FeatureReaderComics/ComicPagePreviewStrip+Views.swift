import CoreModel
import FeatureReaderCore
import Observation
import SwiftUI
import YabaiUI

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
  let spreads: [ComicPageSpread]
  let ids: [[UInt16]]
  let selectedIndex: Int
  let enabled: Bool

  var body: some View {
    let current = screen.reader?.currentPage ?? 0
    ReaderPageStrip(ids: ids,
      selectedIndex: selectedIndex, reversed: screen.reader?.readingDirection == .rtl,
      identifier: ComicPagePreviewStripTag) { index, selected in
        if spreads.indices.contains(index) {
          ComicSpreadTile(screen: screen, spread: spreads[index], enabled: enabled, selected: selected)
        }
      }
      .task(latest: StripPrefetchKey(page: current, pages: screen.pages, enabled: enabled)) {
        guard enabled else { return }
        do { try await screen.coordinator?.awaitReaderBestEffortWorkAllowed(); try Task.checkCancellation() } catch { return }
        screen.source.prefetchPagePreviews(item: screen.item, pages: screen.pages.previewPrefetchWindow(currentPage: current),
          options: PreviewOptions, priorityPageIndex: current)
      }
  }
  private struct StripPrefetchKey: Hashable { let page: Int; let pages: [ComicPageSpec]; let enabled: Bool }
}

struct ComicSpreadTile: View {
  let screen: ComicsReaderScreenState
  let spread: ComicPageSpread
  let enabled: Bool
  let selected: Bool
  @State private var state: ComicPreviewState

  init(screen: ComicsReaderScreenState, spread: ComicPageSpread, enabled: Bool, selected: Bool) {
    self.screen = screen; self.spread = spread; self.enabled = enabled; self.selected = selected
    _state = State(initialValue: ComicPreviewState(sleep: screen.sleep))
  }

  func select() { try? screen.selectPage(spread.resumePageIndex, spreads: [spread]) }

  var body: some View {
    let height = LoopPageLayout.thumbHeight
    LoopPageTile((try? spread.previewLabel()) ?? "", selected: selected, action: select) {
      // The spread plan has already ordered the two pictures for RTL.
      HStack(spacing: LoopPageLayout.spreadGap) {
        ForEach(spread.pages, id: \.pageIndex) { page in
          let result = state.results[page.spec.id]
          let width = previewPageWidth(spreadPage: page, result: result, previewHeight: Float(height))
          ComicPreviewPicture(page: page.spec, result: result)
            .frame(width: CGFloat(width), height: height)
        }
      }
    }
    .accessibilityLabel(spread.pages.map { $0.spec.contentDescription }.joined(separator: ", "))
    .accessibilityIdentifier("reader-page-preview-\(spread.resumePageIndex + 1)")
    .task(latest: spread) { try? await state.observe(item: screen.item, spread: spread, source: screen.source) }
    .task(latest: PreviewLoadStateKey(version: state.version, enabled: enabled, spread: spread)) {
      try? await state.load(item: screen.item, spread: spread, source: screen.source,
        enabled: enabled, retryUnavailable: true, coordinator: screen.coordinator)
    }
  }
}

/// Keep the plate mounted. Only the first successful load fades, even across a version change.
struct ComicPreviewPicture: View {
  let page: ComicPageSpec
  let result: ComicPagePreviewResult?
  @Environment(\.loopColors) private var colors
  @Environment(\.accessibilityReduceMotion) private var reduced
  @State private var revealed = false

  var body: some View {
    colors.wash.overlay {
      if let image = result?.image {
        Image(decorative: image, scale: 1).resizable().interpolation(.high).scaledToFit()
          .accessibilityLabel(page.contentDescription)
          .opacity(revealed ? 1 : 0)
          .animation(reduced ? nil : AppMotion.effects, value: revealed)
          .onAppear { revealed = true }
      }
    }
  }
}
