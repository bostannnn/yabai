import CoreCommon
import CoreModel
import FeatureReaderCore
import Observation
import SwiftUI
import YabaiUI

@MainActor @Observable final class ComicsPagedSurfaceState {
  let pager: ComicPagerState
  private(set) var viewport: ComicPageViewportState?
  private(set) var touch: ComicReaderTouchController?
  private(set) var curl: ComicPageCurlController?
  private var viewportID: ComicSpreadContentKey?
  private struct TapKey: Equatable {
    let spreadID: ComicSpreadContentKey
    let container: ReaderIntSize
    let image: ReaderIntSize
    let direction: ComicReadingDirection
    let fit: ComicPageFitMode
  }
  @ObservationIgnored private var tapKey: TapKey?
  private let viewports = ComicPageViewportStore()
  private let screen: ComicsReaderScreenState
  private var spreads: [ComicPageSpread] = []
  private var size = ReaderIntSize.zero
  private var imageSize = ReaderIntSize.zero
  private var lastPrefetchedPageIndex: Int?
  private var canvas: ReaderColor?
  private var turnJobs: [UUID: Task<Void, any Error>] = [:]
  private let shaderSupported: Bool?
  init(screen: ComicsReaderScreenState, shaderSupported: Bool? = nil) {
    self.shaderSupported = shaderSupported
    self.screen = screen
    pager = ComicPagerState(pageCount: 1, clock: screen.clock)
    pager.onSettled = { [weak self] _ in self?.settled() }
  }
  func configure(spreads: [ComicPageSpread], size: ReaderIntSize, canvas: ReaderColor) throws {
    guard let r = screen.reader else { return }
    let anchor = r.pagedResumePage, segment = r.resumeSegment
    let current = pager.currentPage
    let matches = spreads.indices.contains(current) && spreads[current].matchesPosition(pageIndex: anchor, segment: segment)
    let target = matches ? current : spreads.indexOfPage(pageIndex: anchor, segment: segment)
    // A spring targets an index in the old layout. Even if the origin index
    // remains valid, its neighbour can change from a single page to a pair.
    let turning = pager.isDragging || pager.isSettling
    let reuseTurn = turning && target == pager.settledPage && self.size == size
      && pager.rightToLeft == (r.readingDirection == .rtl)
      && self.spreads.elementsEqual(spreads, by: { $0.contentKey == $1.contentKey })
    self.spreads = spreads; self.size = size
    pager.width = Float(size.width); pager.rightToLeft = r.readingDirection == .rtl
    if !reuseTurn {
      pager.syncPageCount(spreads.count, remappingTo: target)
      if pager.isDragging || pager.isSettling { pager.scrollToPage(target) }
    }
    let useCurl = shouldUseComicPageCurlPagerLayer(pageTurnStyle: r.pageTurnStyle, readerMode: r.readerMode, shaderSupported: shaderSupported)
    if !useCurl || self.canvas != canvas {
      curl?.dispose(); curl = nil
    }
    self.canvas = canvas
    if useCurl && curl == nil {
      curl = ComicPageCurlController(item: screen.item, source: screen.source, canvasColor: canvas,
        pager: pager, scope: screen.scope, clock: screen.clock, sleep: screen.sleep)
    }
    curl?.configure(spreads: spreads, size: size, reader: r, shaderSupported: shaderSupported)
    try bindTouch()
    settled()
  }
  private func bindTouch() throws {
    guard let r = screen.reader, spreads.indices.contains(pager.settledPage) else { return }
    let spread = spreads[pager.settledPage]
    let key = spread.contentKey
    if viewportID != key {
      if let viewportID, let viewport { viewports.save(pageID: viewportID, viewport: viewport) }
      viewport = try viewports.make(pageID: key, clock: screen.clock)
      viewportID = key
      imageSize = try comicSpreadCompositeImageSize(spread: spread)
    }
    guard let viewport else { return }
    screen.bindViewport(viewport, spread: key)
    viewport.reconcileLayout(containerSize: size, imageSize: imageSize, fitMode: r.pageFitMode)
    let nextTapKey = TapKey(spreadID: key, container: size, image: imageSize,
      direction: r.readingDirection, fit: r.pageFitMode)
    let gestures = ComicReaderGestureController(containerSize: size, imageSize: imageSize,
      viewportState: viewport, readingDirection: r.readingDirection, pageFitMode: r.pageFitMode,
      animationScope: screen.scope, onInteraction: {}, onToggleOverlay: { [screen] in screen.overlay.toggle() },
      onNavigatePrevious: { [weak self] in self?.navigate(.Previous) },
      onNavigateNext: { [weak self] in self?.navigate(.Next) })
    if let touch {
      touch.rebind(gestures: gestures, isZoomed: { viewport.isZoomed }, cancelPendingTap: tapKey != nextTapKey)
    } else {
      touch = ComicReaderTouchController(gestures: gestures, pager: pager, scope: screen.scope, sleep: screen.sleep,
        reservesSystemEdge: false, // ReaderTouchSource reserves the window edge, including landscape safe insets.
        isZoomed: { viewport.isZoomed }, onNavigatePastEnd: { [screen] in screen.navigatePastEnd() })
    }
    tapKey = nextTapKey
    if touch?.curl !== curl?.gestures {
      touch?.curl?.cancel()
      touch?.curl = curl?.gestures
    }
    zoomChanged()
  }
  func imageLoaded(_ size: ReaderIntSize) {
    guard imageSize != size else { return }
    imageSize = size
    do { try bindTouch() } catch { return }
  }
  func zoomChanged() {
    guard let r = screen.reader else { return }
    r.onCurrentPageZoomChanged(isZoomed: viewport?.isZoomed ?? false)
    curl?.configure(spreads: spreads, size: size, reader: r, shaderSupported: shaderSupported)
    pager.userScrollEnabled = !r.isCurrentPageZoomed && !(curl?.enabled ?? false)
  }
  private func settled() {
    guard let r = screen.reader, spreads.indices.contains(pager.settledPage) else { return }
    guard r.readerMode == .paged else { return }
    let position = spreads[pager.settledPage].settledReadingPosition(currentPage: r.currentPage, pageCount: screen.pages.count)
    do {
      try r.onPageSettled(pageIndex: position.pageIndex, resumeAnchorPage: position.resumeAnchorPage, segment: position.segment)
      if viewportID != spreads[pager.settledPage].contentKey { try bindTouch() }
    } catch { return }
  }
  private func navigate(_ target: PageCurlTarget) {
    if target == .Next && pager.currentPage >= spreads.count - 1 { screen.navigatePastEnd(); return }
    if target == .Previous && pager.currentPage <= 0 { return }
    let id = UUID()
    turnJobs[id] = screen.scope.launch { @MainActor [weak self] in
      guard let self else { return }
      defer { self.turnJobs[id] = nil }
      try await self.turn(target)
    }
  }
  private func turn(_ target: PageCurlTarget) async throws {
    if try await curl?.turner.turn(target: target) == true { return }
    try await pager.animateScrollToPage(pager.currentPage + (target == .Next ? 1 : -1))
  }
  func prefetch() async throws {
    guard let r = screen.reader, screen.currentPageLoaded, lastPrefetchedPageIndex != r.currentPage else { return }
    lastPrefetchedPageIndex = r.currentPage
    screen.source.prefetchAround(item: screen.item, settledPageIndex: r.currentPage, pageCount: screen.pages.count)
  }
  func dispose() {
    spreads = []
    screen.unbindViewport(viewport)
    touch?.cancel(); touch = nil; viewport?.stopAnimation(); curl?.dispose(); curl = nil
    let jobs = turnJobs.values; turnJobs = [:]
    jobs.forEach { $0.cancel() }
  }
}

struct ComicsPagedReaderSurface: View {
  let screen: ComicsReaderScreenState
  let spreads: [ComicPageSpread]
  @State private var state: ComicsPagedSurfaceState
  @Environment(\.appTheme) private var theme
  init(screen: ComicsReaderScreenState, spreads: [ComicPageSpread]) {
    self.screen = screen; self.spreads = spreads
    _state = State(initialValue: ComicsPagedSurfaceState(screen: screen))
  }
  var body: some View {
    GeometryReader { proxy in
      let size = ReaderIntSize(width: Int(proxy.size.width), height: Int(proxy.size.height))
      let key = Configuration(spreads: spreads, size: size, anchor: screen.reader?.pagedResumePage ?? 0,
        fit: screen.reader?.pageFitMode ?? .FitPage, direction: screen.reader?.readingDirection ?? .ltr,
        style: screen.reader?.pageTurnStyle ?? .Slide, canvas: ReaderColor(theme.comicReaderPageColors.page))
      ZStack {
        if let curl = state.curl { ComicPageCurlPagerBox(controller: curl) { pagerContent } }
        else { pagerContent }
      }.frame(maxWidth: .infinity, maxHeight: .infinity).contentShape(Rectangle())
        .modifier(ComicTouchBinding(controller: state.touch))
        .onChange(of: key, initial: true) { _, value in
          do { try state.configure(spreads: value.spreads, size: value.size, canvas: value.canvas) } catch { return }
        }
        .task(latest: PrefetchKey(page: state.pager.settledPage, loaded: screen.loadedVisiblePageIndexes)) { try? await state.prefetch() }
        .task(latest: CurlKey(configuration: key, loaded: screen.loadedVisiblePageIndexes, zoomed: screen.reader?.isCurrentPageZoomed ?? false,
          target: state.curl?.interaction?.targetSpreadIndex)) { try? await state.curl?.prewarm(loaded: screen.loadedVisiblePageIndexes) }
    }.onDisappear { state.dispose() }
  }
  private var pagerContent: some View {
    ZStack {
      ForEach(state.pager.visiblePages, id: \.self) { index in
        if spreads.indices.contains(index) {
          ComicSpreadSurface(screen: screen, spread: spreads[index], fit: screen.reader?.pageFitMode ?? .FitPage,
            viewport: index == state.pager.settledPage ? state.viewport : nil,
            active: index == state.pager.settledPage, onImageSize: state.imageLoaded, onZoomChanged: state.zoomChanged)
            .id(spreads[index].contentKey)
            .offset(x: CGFloat(state.pager.translation(for: index)))
        }
      }
    }.clipped()
  }
  private struct Configuration: Hashable {
    let spreads: [ComicPageSpread]; let size: ReaderIntSize; let anchor: Int
    let fit: ComicPageFitMode; let direction: ComicReadingDirection; let style: PageTurnStyle; let canvas: ReaderColor
  }
  private struct PrefetchKey: Hashable { let page: Int; let loaded: Set<Int> }
  private struct CurlKey: Hashable { let configuration: Configuration; let loaded: Set<Int>; let zoomed: Bool; let target: Int? }
}
private struct ComicTouchBinding: ViewModifier {
  let controller: ComicReaderTouchController?
  @ViewBuilder func body(content: Content) -> some View {
    if let controller { content.comicGestureModifier(controller) } else { content }
  }
}
