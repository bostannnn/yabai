import CoreModel
import FeatureReaderCore
import Observation
import SwiftUI
import YabaiUI

@MainActor @Observable public final class ComicsContinuousSurfaceState {
  public var scrollPosition = ScrollPosition(idType: Int.self)
  public private(set) var frames: [Int: CGRect] = [:]
  public private(set) var isScrolling = false
  public private(set) var isUserDragging = false
  public private(set) var isRestoring = false
  public private(set) var geometry = ComicScrollGeometry()
  public private(set) var settledPageIndexForPrefetch: Int?
  public let endNavigation = ContinuousComicEndNavigation()
  private let reporter = ContinuousPositionReporter()
  private var lastPrefetchedPageIndex: Int?
  private let reader: ComicsReaderState
  private let pageCount: Int
  private let clock: any ReaderFrameClock
  public init(reader: ComicsReaderState, pageCount: Int, clock: any ReaderFrameClock) {
    self.reader = reader; self.pageCount = pageCount; self.clock = clock
  }
  public var canScrollForward: Bool { geometry.offset < max(0, geometry.contentHeight - geometry.viewportHeight) - 0.5 }
  public var visiblePages: [ContinuousVisiblePage] {
    frames.filter { $0.value.maxY > 0 && $0.value.minY < geometry.viewportHeight }
      .sorted { $0.key < $1.key }.map { .init(index: $0.key, offset: Int($0.value.minY.rounded()), size: Int($0.value.height.rounded())) }
  }
  public var currentVisiblePosition: ContinuousVisiblePosition? {
    continuousReaderVisiblePosition(visiblePages: visiblePages, pageCount: pageCount, isScrolledToEnd: !canScrollForward)
  }
  public var activePageWindow: ClosedRange<Int> {
    let first = visiblePages.first?.index ?? clamped(reader.currentPage, 0, max(0, pageCount - 1))
    let last = visiblePages.last?.index ?? first
    return max(0, first - 1)...max(0, min(pageCount - 1, last + 1))
  }
  public func updateFrames(_ frames: [Int: CGRect]) throws { self.frames = frames; try report() }
  public func updateGeometry(_ geometry: ComicScrollGeometry, onNavigatePastEnd: () -> Void) throws {
    let previousOverscroll = max(0, self.geometry.offset - max(0, self.geometry.contentHeight - self.geometry.viewportHeight))
    self.geometry = geometry
    try report()
    let overscroll = max(0, geometry.offset - max(0, geometry.contentHeight - geometry.viewportHeight))
    endNavigation.onPostScroll(canScrollForward: canScrollForward, availableY: -Float(overscroll - previousOverscroll),
      userInput: isUserDragging && !isRestoring, onNavigatePastEnd: onNavigatePastEnd)
  }
  public func phase(scrolling: Bool, userDragging: Bool) throws {
    isScrolling = scrolling; isUserDragging = userDragging; try report()
  }
  private func report() throws {
    let position = currentVisiblePosition
    settledPageIndexForPrefetch = position?.pageIndex
    guard !isRestoring else { return }
    if let value = reporter.onFrame(isScrolling: isScrolling, position: position) {
      try reader.onContinuousPositionSettled(pageIndex: value.pageIndex, offsetRatio: value.offsetRatio)
    }
  }
  public func restore() async throws {
    guard !isScrolling, pageCount > 0 else { return }
    let target = clamped(reader.resumeAnchorPage, 0, pageCount - 1)
    let ratio = sanitizeComicResumeScrollOffsetRatio(ratio: reader.resumeScrollOffsetRatio) ?? 0
    if let current = currentVisiblePosition, current.pageIndex == target, abs(current.offsetRatio - ratio) < 0.02 { return }
    isRestoring = true
    defer { isRestoring = false }
    scrollPosition.scrollTo(id: target, anchor: .top)
    _ = try await clock.nextFrameNanos()
    if ratio > 0, let frame = frames[target], frame.height > 0 {
      // frame.minY + contentOffset is the item's measured content origin, not an estimated height sum.
      let absolute = geometry.offset + frame.minY + (frame.height * CGFloat(ratio)).rounded()
      scrollPosition.scrollTo(point: CGPoint(x: 0, y: absolute))
      _ = try await clock.nextFrameNanos()
    }
    try Task.checkCancellation()
    if target == pageCount - 1 && !canScrollForward {
      try reader.onContinuousRestoreLanded(pageIndex: target, offsetRatio: ContinuousStripEndOffsetRatio)
    }
  }
  public func prefetch(screen: ComicsReaderScreenState) {
    guard let page = settledPageIndexForPrefetch, screen.loadedVisiblePageIndexes.contains(page), lastPrefetchedPageIndex != page else { return }
    lastPrefetchedPageIndex = page
    screen.source.prefetchAround(item: screen.item, settledPageIndex: page, pageCount: pageCount, window: continuousReaderPrefetchWindow())
  }
}
public struct ComicScrollGeometry: Equatable, Sendable {
  public var offset: CGFloat = 0
  public var contentHeight: CGFloat = 0
  public var viewportHeight: CGFloat = 0
  public init(offset: CGFloat = 0, contentHeight: CGFloat = 0, viewportHeight: CGFloat = 0) {
    self.offset = offset; self.contentHeight = contentHeight; self.viewportHeight = viewportHeight
  }
}
private struct ComicPageFrames: PreferenceKey {
  static let defaultValue: [Int: CGRect] = [:]
  static func reduce(value: inout [Int: CGRect], nextValue: () -> [Int: CGRect]) { value.merge(nextValue()) { _, new in new } }
}
enum ComicsContinuousLayout {
  static let top = AppLayout.controlInset
  static let bottom: CGFloat = 88 // ComicsContinuousReaderSurface.kt content padding.
}
struct ComicsContinuousReaderSurface: View {
  let screen: ComicsReaderScreenState
  @State private var state: ComicsContinuousSurfaceState
  @Environment(\.appTheme) private var theme
  init(screen: ComicsReaderScreenState, reader: ComicsReaderState) {
    self.screen = screen
    _state = State(initialValue: ComicsContinuousSurfaceState(reader: reader, pageCount: screen.pages.count, clock: screen.clock))
  }
  var body: some View {
    GeometryReader { proxy in
      let width = continuousReaderPhoneContentWidth(maxWidth: Float(proxy.size.width), maxHeight: Float(proxy.size.height))
      ScrollView(.vertical) {
        LazyVStack(spacing: ReaderChromeDefaults.noGap) {
          ForEach(screen.pages, id: \.pageIndex) { page in
            ContinuousComicPageItem(screen: screen, page: page, shouldLoadImage: state.activePageWindow.contains(page.pageIndex),
              contentWidth: width, fallbackHeight: continuousReaderFallbackPlaceholderHeight(contentWidth: width, viewportHeight: Float(proxy.size.height)))
              .id(page.pageIndex)
              .background {
                GeometryReader { cell in
                  theme.comicReaderPageColors.page.color.opacity(0).preference(key: ComicPageFrames.self,
                    value: [page.pageIndex: cell.frame(in: .named("comics-scroll"))])
                }
              }
          }
        }.scrollTargetLayout().padding(.top, ComicsContinuousLayout.top).padding(.bottom, ComicsContinuousLayout.bottom)
      }.coordinateSpace(name: "comics-scroll").scrollPosition($state.scrollPosition)
        .background(theme.comicReaderPageColors.page.color)
        .onPreferenceChange(ComicPageFrames.self) { frames in try? state.updateFrames(frames) }
        .onScrollGeometryChange(for: ComicScrollGeometry.self) { geometry in
          .init(offset: geometry.contentOffset.y, contentHeight: geometry.contentSize.height, viewportHeight: geometry.containerSize.height)
        } action: { _, value in try? state.updateGeometry(value, onNavigatePastEnd: screen.navigatePastEnd) }
        .onScrollPhaseChange { _, phase in
          try? state.phase(scrolling: phase == .interacting || phase == .decelerating, userDragging: phase == .interacting)
        }
        .task(id: RestoreKey(page: screen.reader?.resumeAnchorPage ?? 0, ratio: screen.reader?.resumeScrollOffsetRatio, width: width)) { try? await state.restore() }
        .onChange(of: PrefetchKey(page: state.settledPageIndexForPrefetch, loaded: screen.loadedVisiblePageIndexes)) { _, _ in state.prefetch(screen: screen) }
    }
  }
  private struct RestoreKey: Hashable { let page: Int; let ratio: Float?; let width: Float }
  private struct PrefetchKey: Equatable { let page: Int?; let loaded: Set<Int> }
}
