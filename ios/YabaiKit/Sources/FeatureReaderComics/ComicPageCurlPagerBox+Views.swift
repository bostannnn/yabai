import CoreCommon
import CoreModel
import FeatureReaderCore
import Observation
import SwiftUI

@MainActor @Observable public final class ComicPageCurlController {
  public let cache: ComicPageCurlCompositeCache
  public let state: PageCurlState
  public let turner = PageCurlTapTurner()
  public private(set) var interaction: ComicPageCurlInteraction?
  public private(set) var enabled = false
  public var spreads: [ComicPageSpread] = []
  public var size = ReaderIntSize.zero
  public var fit = ComicPageFitMode.FitPage
  public var direction = ComicReadingDirection.ltr
  private var layoutGeneration = 0
  private let item: ReadableItem
  private let source: any ComicPageSource
  private let pager: ComicPagerState
  private let scope: TaskScope
  private let sleep: ComicReaderSleep
  @ObservationIgnored public lazy var driver = PageCurlDragController(state: state, gestureScope: scope,
    turner: turner, startTurn: { [weak self] target, point in try await self?.start(target, down: point) },
    onTurnSettled: { [weak self] drag, committed in
      if committed, let drag = drag as? ComicPageCurlInteraction { self?.pager.scrollToPage(drag.targetSpreadIndex) }
    }, onTurnEnded: { [weak self] _ in self?.interaction = nil })
  @ObservationIgnored public lazy var gestures = PageCurlDragGestureMachine(
    isBusy: { [weak self] in self?.turner.isBusy ?? false },
    canStartTurn: { [weak self] target in self?.targetIndex(target) != nil },
    onRequest: { [weak self] request in self?.driver.submit(request) },
    onCancelRequest: { [weak self] in self?.driver.cancelCurrent() })
  public init(item: ReadableItem, source: any ComicPageSource, canvasColor: ReaderColor,
              pager: ComicPagerState, scope: TaskScope, clock: any ReaderFrameClock,
              sleep: @escaping ComicReaderSleep = comicReaderSleep) {
    self.item = item; self.source = source; self.pager = pager; self.scope = scope; self.sleep = sleep
    cache = ComicPageCurlCompositeCache(canvasColor: canvasColor)
    state = PageCurlState(frameClock: clock)
    turner.turnHandler = { [weak self] target in try await self?.tap(target) ?? false }
  }
  public func configure(spreads: [ComicPageSpread], size: ReaderIntSize, reader: ComicsReaderState,
                        shaderSupported: Bool? = nil) {
    let changed = !self.spreads.elementsEqual(spreads, by: { $0.contentKey == $1.contentKey })
      || self.size != size || fit != reader.pageFitMode || direction != reader.readingDirection
    self.spreads = spreads; self.size = size; fit = reader.pageFitMode; direction = reader.readingDirection
    let available = resolveComicPageCurlAvailability(pageTurnStyle: reader.pageTurnStyle,
      readerMode: reader.readerMode, shaderSupported: shaderSupported, isCurrentPageZoomed: reader.isCurrentPageZoomed,
      hasCurrentComposite: true, hasAdjacentComposite: true, containerSize: size).isAvailable
    if changed || enabled != available {
      layoutGeneration &+= 1
      gestures.cancel(); driver.dispose()
      interaction = nil; state.reset()
    }
    enabled = available
    gestures.enabled = available; gestures.rightToLeft = direction == .rtl
    if !available { cache.clear(); interaction = nil; state.reset() }
  }
  private func targetIndex(_ target: PageCurlTarget) -> Int? {
    resolveComicPageCurlTargetSpreadIndex(currentSpreadIndex: pager.currentPage, spreadCount: spreads.count, target: target)
  }
  public func start(_ target: PageCurlTarget, down: ReaderOffset?) async throws -> ComicPageCurlInteraction? {
    guard enabled, let next = targetIndex(target), spreads.indices.contains(pager.currentPage) else { return nil }
    let generation = layoutGeneration
    let current = pager.currentPage
    let currentSpread = spreads[current], nextSpread = spreads[next]
    let prepared = try await withThrowingTaskGroup(of: Prepared?.self) { group in
      group.addTask { [cache, item, source, size, fit] in
        async let a = cache.getOrLoad(item: item, spread: currentSpread, pageSource: source,
          canvasSize: size, pageFitMode: fit, stitchedSpreadOverlapPx: Int(ComicStitchedSpreadOverlap), priority: .Visible)
        async let b = cache.getOrLoad(item: item, spread: nextSpread, pageSource: source,
          canvasSize: size, pageFitMode: fit, stitchedSpreadOverlapPx: Int(ComicStitchedSpreadOverlap), priority: .Visible)
        return try await Prepared(current: a, adjacent: b)
      }
      group.addTask { [sleep] in try await sleep(ComicPageCurlPreparationTimeoutMillis); return nil }
      let first = try await group.next() ?? nil
      group.cancelAll()
      return first
    }
    try Task.checkCancellation()
    guard enabled, layoutGeneration == generation, pager.currentPage == current, let prepared else { return nil }
    interaction = try startComicPageCurlInteraction(target: target, currentSpreadIndex: current,
      spreadCount: spreads.count, readingDirection: direction, currentComposite: prepared.current,
      adjacentComposite: prepared.adjacent, downPosition: down)
    return interaction
  }
  private struct Prepared: Sendable { let current: ComicPageCurlComposite?; let adjacent: ComicPageCurlComposite? }
  private func tap(_ target: PageCurlTarget) async throws -> Bool {
    guard enabled else { return false }
    let generation = layoutGeneration, origin = pager.currentPage
    guard let interaction = try await start(target, down: nil) else { return true }
    defer { self.interaction = nil; state.reset() }
    let turn = interaction.turn
    state.snapTo(turn.restingEdge(grab: interaction.grab))
    try await state.animateAlong(durationMillis: PageCurlTapTurnDurationMillis) {
      turn.automaticTurnEdge(grab: interaction.grab, fraction: $0)
    }
    // A tap animation runs outside the drag driver. Its target index may now
    // represent another page after rotation, a jump or late spread planning.
    guard enabled, layoutGeneration == generation, pager.currentPage == origin else { return true }
    pager.scrollToPage(interaction.targetSpreadIndex)
    return true
  }
  public func prewarm(loaded: Set<Int>) async throws {
    guard enabled else { cache.clear(); interaction = nil; state.reset(); return }
    let index = pager.settledPage
    guard spreads.indices.contains(index) else { return }
    guard spreads[index].pageIndexes.allSatisfy(loaded.contains) || interaction != nil else { return }
    try await cache.prewarm(item: item, spreads: spreads,
      settledSpreadIndex: interaction?.targetSpreadIndex ?? index, pageSource: source,
      canvasSize: size, pageFitMode: fit, stitchedSpreadOverlapPx: Int(ComicStitchedSpreadOverlap))
  }
  public func dispose() {
    layoutGeneration &+= 1
    enabled = false; gestures.enabled = false; gestures.cancel(); driver.dispose()
    turner.turnHandler = nil; cache.clear(); interaction = nil; state.reset()
  }
}

struct ComicPageCurlPagerBox<Content: View>: View {
  let controller: ComicPageCurlController
  let content: Content
  init(controller: ComicPageCurlController, @ViewBuilder content: () -> Content) {
    self.controller = controller; self.content = content()
  }
  var body: some View {
    ZStack {
      content
      if let interaction = controller.interaction {
        PageCurlSurface(turn: interaction.turn, grab: interaction.grab,
          frames: interaction.frames, state: controller.state).allowsHitTesting(false)
      }
    }
  }
}
