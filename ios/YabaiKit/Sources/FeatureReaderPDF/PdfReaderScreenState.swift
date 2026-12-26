import CoreModel
import FeatureReaderCore
import FeatureReaderPreferences
import Foundation
import Observation

public typealias PdfReaderSleep = @Sendable (Int64) async throws -> Void
public func pdfReaderSleep(_ millis: Int64) async throws { try await Task.sleep(for: .milliseconds(millis)) }
public typealias PdfPageRenderer = @Sendable (URL, Int, Int) async throws -> PdfPageRenderState
public typealias PdfDocumentInspector = @Sendable (ReadableItem, URL) async throws -> PdfDocumentInfoState

@MainActor @Observable public final class PdfReaderScreenState {
  public let item: ReadableItem
  public let scope: ReaderTaskScope
  public let clock: any ReaderFrameClock
  public let overlay = ReaderOverlayState(initialVisibility: true)
  public private(set) var document: ReaderDocumentState = .Loading
  public private(set) var info: PdfDocumentInfoState = .Loading
  public private(set) var page: PdfPageRenderState = .Loading
  public private(set) var currentPageIndex = 0
  public private(set) var renderLongEdgePx = PdfRenderDefaults.longEdge
  public private(set) var initialRestoreCompleted = false
  public private(set) var userNavigated = false
  public private(set) var firstPageShown = false
  public private(set) var openAttempt = 0
  public private(set) var pageNumbersVisible: Bool
  public private(set) var previews = PdfPreviewState()
  var pagesOpen = false
  public let viewport: ReaderZoomViewportState?
  public let pager: ReaderPagerState
  public private(set) var zoomLayout = ReaderZoomLayout.Empty
  public private(set) var landscape = false
  public private(set) var displayScale: Float = 1
  private let store: (any ReaderSessionStore)?
  private let pageNumbers: any ReaderPageNumberPreferencesStore
  private let openMode: ReaderOpenMode
  let sleep: PdfReaderSleep
  private let renderer: PdfPageRenderer
  private let inspector: PdfDocumentInspector
  private let uri: URL?
  private let provider: (@Sendable (ReadableItem) async throws -> URL?)?
  private let tracker: ReaderActiveSessionTracker?
  private let onBack: () -> Void
  private let completion: () -> Void
  private var viewportPage: Int?
  private var completed = false
  // SwiftUI can coalesce Loading → Ready(same URL) into a single update.
  private(set) var documentRevision = 0
  // Geometry can arrive before inspection or rendering. An empty fit has no
  // viewport, so it must never be the source of the next measurement.
  private var viewportSize = ReaderIntSize.zero
  @ObservationIgnored public lazy var lifecycle = ReaderSessionLifecycle(
    onStart: { [weak self] in self?.start() }, onLeave: { [weak self] _ in self?.leave() },
    onBack: { [weak self] in self?.onBack() })
  @ObservationIgnored public lazy var touch = PdfReaderTouchController(screen: self)

  public init(item: ReadableItem, scope: ReaderTaskScope, documentUri: URL? = nil,
    documentUriProvider: (@Sendable (ReadableItem) async throws -> URL?)? = nil,
    sessionStore: (any ReaderSessionStore)? = nil,
    journalReadingSessionRecorder: (any JournalReadingSessionRecorder)? = nil,
    pageNumberPreferences: any ReaderPageNumberPreferencesStore = InMemoryReaderPageNumberPreferencesStore(),
    openMode: ReaderOpenMode = .Default, clock: any ReaderFrameClock = readerUIFrameClock(),
    sleep: @escaping PdfReaderSleep = pdfReaderSleep,
    renderer: @escaping PdfPageRenderer = { try await renderPdfPage(documentUri: $0, pageIndex: $1, targetLongEdgePx: $2) },
    inspector: @escaping PdfDocumentInspector = { try await inspectPdfDocument(item: $0, documentUri: $1) },
    onBack: @escaping () -> Void = {}, onCompletionRequested: @escaping () -> Void = {}) {
    self.item = item; self.scope = scope; self.clock = clock; self.sleep = sleep
    self.renderer = renderer; self.inspector = inspector; uri = documentUri; provider = documentUriProvider
    store = sessionStore; pageNumbers = pageNumberPreferences; self.openMode = openMode
    pageNumbersVisible = pageNumberPreferences.isVisibleFlow.value
    self.onBack = onBack; completion = onCompletionRequested
    tracker = rememberReaderActiveSessionTracker(item: item, recorder: journalReadingSessionRecorder, scope: scope)
    // Fixed valid bounds; a future invalid configuration remains unavailable instead of trapping.
    viewport = try? ReaderZoomViewportState(maximumScale: 5, frameClock: clock)
    pager = ReaderPagerState(pageCount: 1, clock: clock)
    // Programmatic pager settles are display synchronization, not navigation.
    // The touch owner commits navigation only after a user's drag settles.
  }
  public var pageCount: Int { if case .Ready(let count) = info { return count }; return 0 }
  public var safePageIndex: Int { clamped(currentPageIndex, 0, max(0, pageCount - 1)) }
  public var progress: Float { pageCount > 0 ? Float(safePageIndex + 1) / Float(pageCount) : 0 }
  public var openingStatus: ReaderOpenStatus { pdfOpenStatus(info: info, document: document, page: page, firstPageShown: firstPageShown, item: item) }
  public var renderKey: PdfRenderKey { .init(document: document, revision: documentRevision, page: currentPageIndex, count: pageCount, edge: renderLongEdgePx) }
  public func retry() {
    openAttempt += 1
    setDocument(.Loading)
  }
  public func loadDocument() async throws {
    try Task.checkCancellation()
    let attempt = openAttempt
    if previews.isClosed { previews = PdfPreviewState() }
    setDocument(uri.map(ReaderDocumentState.Ready) ?? .Loading)
    let result = try await readerDocument(item: item, documentUri: uri, documentUriProvider: provider)
    try Task.checkCancellation()
    if attempt == openAttempt { setDocument(result) }
  }
  public func setDocument(_ value: ReaderDocumentState) {
    guard document != value else { return }
    touch.cancel()
    dismissPages()
    documentRevision &+= 1
    document = value; info = .Loading; page = .Loading
    firstPageShown = false; completed = false
    zoomLayout = .Empty; viewport?.updateLayout(newLayout: .Empty)
    currentPageIndex = 0; renderLongEdgePx = PdfRenderDefaults.longEdge
    initialRestoreCompleted = false; userNavigated = false
    previews.close(); previews = PdfPreviewState()
    viewportPage = nil; viewport?.reset(); pager.scrollToPage(0)
  }
  public func inspect() async throws {
    let key = document, revision = documentRevision
    let result: PdfDocumentInfoState
    switch key {
    case .Loading: result = .Loading
    case .Failed(let failure): result = .Error(failure)
    case .Ready(let url): result = try await inspector(item, url)
    }
    try Task.checkCancellation()
    guard documentRevision == revision else { return }
    installInfo(result)
  }
  public func installInfo(_ value: PdfDocumentInfoState) {
    let previousCount = pageCount
    let restoreWasCompleted = initialRestoreCompleted
    info = value
    if pageCount == 0 { dismissPages() }
    if pageCount != previousCount { touch.cancel() }
    pager.syncPageCount(pageCount)
    restoreIfReady(persistAfterRestore: false)
    if pageCount != previousCount { pager.scrollToPage(safePageIndex) }
    // Both pageCount and restore completion key Kotlin's guarded save effect.
    if pageCount != previousCount || (!restoreWasCompleted && initialRestoreCompleted) { persist() }
  }
  public func restoreIfReady() { restoreIfReady(persistAfterRestore: true) }
  private func restoreIfReady(persistAfterRestore: Bool) {
    guard !initialRestoreCompleted, store?.isHydratedFlow.value ?? true, pageCount > 0 else { return }
    if !userNavigated {
      let saved = store?.progressByItemIdFlow.value[item.id] ?? store?.getProgress(item: item)
      let restored = initialPdfPageIndex(savedProgress: saved, pageCount: pageCount, openMode: openMode)
      if restored != currentPageIndex { touch.cancel() }
      currentPageIndex = restored
      renderLongEdgePx = PdfRenderDefaults.longEdge
      pager.scrollToPage(currentPageIndex)
    }
    initialRestoreCompleted = true
    start()
    if persistAfterRestore { persist() }
  }
  public func observeStores() async throws {
    restoreIfReady()
    try await withThrowingTaskGroup(of: Void.self) { group in
      group.addTask { for try await visible in self.pageNumbers.isVisibleFlow { await self.setPageNumbers(visible) } }
      if let store {
        group.addTask { for try await _ in store.isHydratedFlow { await self.restoreIfReady() } }
        group.addTask { for try await _ in store.progressByItemIdFlow { await self.restoreIfReady() } }
      }
      try await group.waitForAll()
    }
    try Task.checkCancellation()
  }
  private func setPageNumbers(_ value: Bool) { pageNumbersVisible = value }
  public func render() async throws {
    let key = renderKey
    let result: PdfPageRenderState
    if case .Ready(let url) = key.document, key.count > 0 {
      result = try await renderer(url, clamped(key.page, 0, key.count - 1), key.edge)
    } else { result = .Empty }
    try Task.checkCancellation()
    guard renderKey == key else { return }
    acceptRender(result, targetPage: key.page)
  }
  public func acceptRender(_ result: PdfPageRenderState, targetPage: Int) {
    guard targetPage == currentPageIndex else { return }
    if case .Error = result, page.ready?.pageIndex == safePageIndex { return }
    page = result
    if result.ready != nil { firstPageShown = true }
    configureViewport(size: viewportSize, landscape: landscape, displayScale: displayScale)
  }
  public func navigateToPage(_ index: Int) {
    guard pageCount > 0 else { return }
    let target = clamped(index, 0, pageCount - 1)
    guard target != currentPageIndex else { return }
    touch.cancel()
    completed = false
    userNavigated = true; currentPageIndex = target; renderLongEdgePx = PdfRenderDefaults.longEdge
    viewportPage = nil; viewport?.reset()
    if pager.settledPage != target { pager.scrollToPage(target) }
    // A quick return may reuse the displayed raster before a new render task starts.
    configureViewport(size: viewportSize, landscape: landscape, displayScale: displayScale)
    persist()
  }
  public func navigatePrevious() { navigateToPage(currentPageIndex - 1) }
  public func navigateNext() {
    if pageCount > 0 && currentPageIndex >= pageCount - 1 {
      touch.cancel()
      userNavigated = true; completed = true
      store?.savePdfProgress(item: item, pageIndex: currentPageIndex, pageCount: pageCount, isFinished: true)
      store?.requestFlushPendingWrites(); flushTracker(); completion()
    } else { navigateToPage(currentPageIndex + 1) }
  }
  public func persist() {
    // Next already flushed a finished snapshot. Leave/dispose must not replace it.
    guard !completed, shouldPersistPdfProgress(pageCount: pageCount, initialRestoreCompleted: initialRestoreCompleted, userNavigated: userNavigated) else { return }
    store?.savePdfProgress(item: item, pageIndex: currentPageIndex, pageCount: pageCount)
  }
  public func start() {
    guard pageCount > 0, initialRestoreCompleted else { return }
    tracker?.start(page: currentPageIndex + 1, percent: Double(currentPageIndex + 1) / Double(pageCount))
  }
  private func flushTracker() {
    guard pageCount > 0 else { return }
    tracker?.flushAndReset(page: currentPageIndex + 1, percent: Double(currentPageIndex + 1) / Double(pageCount), pageCount: pageCount)
  }
  public func leave() { touch.cancel(); flushTracker(); persist(); store?.requestFlushPendingWrites() }
  public func configureViewport(size: ReaderIntSize, landscape: Bool, displayScale: Float) {
    if size != viewportSize || landscape != self.landscape { touch.viewportChanged() }
    viewportSize = size
    let enteringLandscape = landscape && !self.landscape && !(viewport?.isZoomed ?? false)
    self.landscape = landscape; self.displayScale = displayScale; pager.width = Float(size.width)
    let image = page.ready?.pageIndex == safePageIndex ? page.ready?.bitmap : nil
    var layout = pdfPhonePageZoomLayout(viewportSize: size,
      imageSize: .init(width: image?.width ?? 0, height: image?.height ?? 0), landscape: landscape)
    // Geometry can arrive before the first bitmap. Keep it for acceptRender even when the layout is empty.
    layout.viewportSize = size
    zoomLayout = layout
    let panLayout = pdfPhonePanLayout(pageLayout: layout, landscape: landscape)
    viewport?.updateLayout(newLayout: panLayout)
    if layout.isReady, viewportPage != safePageIndex || enteringLandscape {
      viewport?.reset()
      // Offset is measured from the centered page; positive maximum puts its top at the viewport top.
      viewport?.onPan(panChange: .init(x: 0, y: panLayout.maxOffsets(scale: 1).y))
      viewportPage = safePageIndex
    }
  }
  public func requestRender() async throws {
    guard let ready = page.ready, ready.pageIndex == safePageIndex, zoomLayout.isReady else { return }
    let key = renderKey, layout = zoomLayout, zoom = viewport?.scale ?? 1, scale = displayScale
    try await sleep(PdfRenderDefaults.requestDebounceMillis); try Task.checkCancellation()
    guard key == renderKey, layout == zoomLayout, zoom == (viewport?.scale ?? 1), scale == displayScale else { return }
    let bucket = pdfRequiredRenderBucket(layout: layout, zoom: zoom, displayScale: scale)
    if bucket > renderLongEdgePx { renderLongEdgePx = bucket }
  }
  public func loadPreview(_ index: Int) async throws -> PdfPageRenderState {
    guard case .Ready(let url) = document else { return .Empty }
    return try await previews.load(document: url, page: index, renderer: renderer)
  }
  public func tap(_ point: ReaderOffset) {
    switch pdfTapSide(point: point, width: Float(viewportSize.width), zoomed: viewport?.isZoomed ?? false) {
    case .Left: navigatePrevious()
    case .Right: navigateNext()
    case .Middle: overlay.toggle()
    }
  }
  public func dispose() { touch.cancel(); viewport?.stopAnimation(); previews.close() }
}
public struct PdfRenderKey: Hashable { let document: ReaderDocumentState; let revision: Int; let page: Int; let count: Int; let edge: Int }
public func pdfTapSide(point: ReaderOffset, width: Float, zoomed: Bool) -> ReaderTapSide {
  zoomed ? .Middle : readerTapSide(tapX: point.x, width: width)
}
