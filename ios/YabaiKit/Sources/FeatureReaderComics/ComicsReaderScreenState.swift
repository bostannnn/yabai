import CoreCommon
import CoreModel
import FeatureReaderCore
import FeatureReaderPreferences
import Observation

/// Owns the Compose effects of ComicsReaderScreen. Methods are driven by the view's keyed tasks;
/// the injected scope is only for gesture animation and journal work that may outlive the view.
@MainActor @Observable public final class ComicsReaderScreenState {
  public var item: ReadableItem { observed.item }
  public let observed: ObservedComicPages
  public private(set) var reader: ComicsReaderState?
  public private(set) var loadedVisiblePageIndexes: Set<Int> = []
  public private(set) var firstPageShown = false
  public private(set) var previewLoadingArmed = false
  public private(set) var progressRestoreCompleted = false
  public private(set) var preferencesRestoreCompleted = false
  public let overlay = ReaderOverlayState(initialVisibility: true)
  var panel = ReaderPanelKind.none
  private var activeViewport: ComicPageViewportState?
  private var activeSpread: ComicSpreadContentKey?

  func bindViewport(_ viewport: ComicPageViewportState, spread: ComicSpreadContentKey) {
    if activeViewport !== viewport {
      activeViewport = viewport
      activeSpread = spread
    }
  }

  func unbindViewport(_ viewport: ComicPageViewportState?) {
    guard let viewport, activeViewport === viewport else { return }
    activeViewport = nil
    activeSpread = nil
    reader?.onCurrentPageZoomChanged(isZoomed: false)
  }

  func zoomPill(for spread: ComicPageSpread?) -> ComicPageViewportState? {
    guard panel == .none, reader?.readerMode == .paged, reader?.isCurrentPageZoomed == true,
      activeSpread == spread?.contentKey else { return nil }
    return activeViewport
  }

  func showWholePage() {
    activeViewport?.animateReset(coroutineScope: scope)
  }

  func previewSize(in surface: ReaderSize, spread: ComicPageSpread?) -> ReaderSize {
    guard reader?.readerMode == .paged, reader?.isCurrentPageZoomed == false,
      activeSpread == spread?.contentKey, let fitted = activeViewport?.fittedSize,
      fitted.width > 0, fitted.height > 0 else { return surface }
    return .init(width: min(surface.width, fitted.width), height: min(surface.height, fitted.height))
  }

  public let plan: ComicSpreadPlanController
  public let scope: TaskScope
  public let clock: any ReaderFrameClock
  public let source: any ComicPageSource
  public let pageNumbers: any ReaderPageNumberPreferencesStore
  public private(set) var pageNumbersVisible: Bool
  public let coordinator: ReaderWorkCoordinator?
  private let progress: any ComicReaderProgressStore
  private let preferences: any ComicReaderPreferencesStore
  private let openMode: ReaderOpenMode
  let sleep: ComicReaderSleep
  private var tracker: ReaderActiveSessionTracker?
  private let recorder: (any JournalReadingSessionRecorder)?
  private let onBack: () -> Void
  private let onCompletion: () -> Void
  @ObservationIgnored private var installedPages: [ComicPageSpec] = []
  @ObservationIgnored private var restoredPreferences: ComicReaderPreferencesSnapshot?
  @ObservationIgnored private var progressHydrated = false
  @ObservationIgnored private var preferencesHydrated = false
  @ObservationIgnored private var savedPage: Int?
  @ObservationIgnored public lazy var lifecycle = ReaderSessionLifecycle(
    onStart: { [weak self] in self?.start() }, onLeave: { [weak self] in self?.leave($0) },
    onBack: { [weak self] in self?.onBack() })

  public init(item: ReadableItem, pageSource: any ComicPageSource,
    progressStore: any ComicReaderProgressStore, preferencesStore: any ComicReaderPreferencesStore,
    scope: TaskScope, clock: any ReaderFrameClock = readerUIFrameClock(),
    sleep: @escaping ComicReaderSleep = comicReaderSleep,
    pageNumberPreferences: any ReaderPageNumberPreferencesStore = InMemoryReaderPageNumberPreferencesStore(),
    journalReadingSessionRecorder: (any JournalReadingSessionRecorder)? = nil,
    openMode: ReaderOpenMode = .Default, coordinator: ReaderWorkCoordinator? = nil,
    onBack: @escaping () -> Void, onCompletion: @escaping () -> Void = {}) {
    source = pageSource; progress = progressStore; preferences = preferencesStore
    self.scope = scope; self.clock = clock; self.sleep = sleep; self.openMode = openMode
    self.coordinator = coordinator; self.onBack = onBack; self.onCompletion = onCompletion
    pageNumbers = pageNumberPreferences; pageNumbersVisible = pageNumberPreferences.isVisibleFlow.value
    observed = ObservedComicPages(item: item, source: pageSource)
    plan = ComicSpreadPlanController(sleep: sleep)
    recorder = journalReadingSessionRecorder
  }
  public var pages: [ComicPageSpec] { observed.pages }
  public var progressFraction: Float { guard let reader, !pages.isEmpty else { return 0 }; return Float(reader.currentPage + 1) / Float(pages.count) }
  public var currentPageLoaded: Bool { reader.map { loadedVisiblePageIndexes.contains($0.currentPage) } ?? false }
  public var openingStatus: ReaderOpenStatus {
    pages.isEmpty ? observed.diagnostic.openStatus(item: item) : firstPageShown ? .Open : .Opening(.Opening)
  }
  public func installPages() throws {
    guard !pages.isEmpty else { return }
    if reader == nil {
      reader = try rememberComicsReaderState(item: item, pageCount: pages.count,
        progressStore: progress, preferencesStore: preferences, openMode: openMode)
      tracker = rememberReaderActiveSessionTracker(item: item, recorder: recorder, scope: scope)
    }
    reader?.syncPageCount(pageCount: pages.count)
    if installedPages != pages { installedPages = pages; loadedVisiblePageIndexes = []; plan.reset(pages: pages) }
    try restoreProgress()
    try restorePreferences()
  }
  public func visiblePagesLoaded(_ indexes: [Int]) {
    loadedVisiblePageIndexes.formUnion(indexes.filter { pages.indices.contains($0) })
    if currentPageLoaded { firstPageShown = true }
  }
  public func openingTimeout() async throws {
    try await sleep(ComicOpeningTimeoutMillis); try Task.checkCancellation(); firstPageShown = true
  }
  public func armPreviews() async throws {
    guard !previewLoadingArmed, currentPageLoaded else { return }
    try await sleep(InitialPreviewLoadingDelayMillis); try Task.checkCancellation(); previewLoadingArmed = true
  }
  public func observeStores() async throws {
    // Read hydration before launching collectors, as collectAsStateWithLifecycle does.
    progressHydrated = progress.isHydratedFlow.value
    preferencesHydrated = preferences.isHydratedFlow.value
    savedPage = progress.savedPagesFlow.value[item.id]
    try restoreProgress()
    try await withThrowingTaskGroup(of: Void.self) { group in
      group.addTask { try await self.collectProgressHydration() }
      group.addTask { try await self.collectPreferencesHydration() }
      group.addTask { try await self.collectPages() }
      group.addTask { try await self.collectPreferences() }
      group.addTask { try await self.collectPageNumbers() }
      try await group.waitForAll()
    }
    try Task.checkCancellation()
  }
  private func collectProgressHydration() async throws {
    for try await value in progress.isHydratedFlow { progressHydrated = value; try restoreProgress() }
  }
  private func collectPreferencesHydration() async throws {
    for try await value in preferences.isHydratedFlow {
      preferencesHydrated = value
      // The StateFlow snapshot can already be ahead of its scheduled collector.
      if let snapshot = preferences.savedPreferencesFlow.value[item.id] { restoredPreferences = snapshot }
      try restorePreferences()
    }
  }
  private func collectPages() async throws {
    for try await value in progress.savedPagesFlow { savedPage = value[item.id]; try restoreProgress() }
  }
  private func collectPreferences() async throws {
    for try await value in preferences.observePreferences(item: item) { restoredPreferences = value; try restorePreferences() }
  }
  private func collectPageNumbers() async throws {
    for try await value in pageNumbers.isVisibleFlow { pageNumbersVisible = value }
  }
  private func restoreProgress() throws {
    progressRestoreCompleted = false
    guard progressHydrated, let reader else { return }
    // Hydration and the saved-pages projection are collected independently. The
    // session store already holds the restored page when the first save is armed.
    if shouldRestoreComicReaderPosition(openMode: openMode), let page = progress.loadPage(item: item) ?? savedPage {
      try reader.restorePageIfUnchanged(pageIndex: clamped(page, 0, max(0, pages.count - 1)))
    }
    progressRestoreCompleted = true
  }
  private func restorePreferences() throws {
    preferencesRestoreCompleted = false
    guard preferencesHydrated, let reader else { return }
    if let p = restoredPreferences {
      reader.restoreReaderModeIfUnchanged(mode: p.readerMode)
      reader.restoreReadingDirectionIfUnchanged(direction: p.readingDirection)
      reader.restorePageFitModeIfUnchanged(fitMode: p.pageFitMode)
      reader.restoreSpreadModeIfUnchanged(spreadMode: p.spreadMode)
      reader.restorePageTurnStyleIfUnchanged(pageTurnStyle: p.pageTurnStyle)
      if shouldRestoreComicReaderPosition(openMode: openMode) {
        try reader.restoreResumeAnchorIfUnchanged(pageIndex: p.resumeAnchorPage)
        reader.restoreResumeSegmentIfUnchanged(segment: p.resumeSegment)
        reader.restoreResumeScrollOffsetRatioIfUnchanged(ratio: p.resumeScrollOffsetRatio)
      }
    }
    preferencesRestoreCompleted = true
  }
  public var canPersist: Bool { progressRestoreCompleted && preferencesRestoreCompleted }
  public func persistPosition() {
    guard canPersist, let reader, !pages.isEmpty else { return }
    savePosition(reader)
  }
  private func savePosition(_ reader: ComicsReaderState) {
    progress.savePage(item: item, pageIndex: reader.currentPage, pageCount: pages.count, isFinished: finished)
    preferences.saveResumeAnchorPage(item: item, pageIndex: reader.resumeAnchorPage, progressPage: reader.currentPage)
    preferences.saveResumeSegment(item: item, segment: sanitizeComicResumeSegment(segment: reader.resumeSegment))
    preferences.saveResumeScrollOffsetRatio(item: item, ratio: reader.savedScrollOffsetRatio)
  }
  public func saveDebounced() async throws {
    guard canPersist else { return }
    try await sleep(250); try Task.checkCancellation()
    persistPosition()
  }
  public func persistPreferences() {
    guard preferencesRestoreCompleted, let r = reader else { return }
    traceComicReaderSection(sectionName: "ComicsReader.persistPreferences") {
      preferences.saveReaderMode(item: item, mode: r.readerMode)
      preferences.saveReadingDirection(item: item, direction: r.readingDirection)
      preferences.savePageFitMode(item: item, fitMode: r.pageFitMode)
      preferences.saveSpreadMode(item: item, spreadMode: r.spreadMode)
      preferences.savePageTurnStyle(item: item, pageTurnStyle: r.pageTurnStyle)
    }
  }
  public var finished: Bool { reader?.isFinished(pageCount: pages.count) == true }

  public func navigatePastEnd() {
    guard let reader, !pages.isEmpty else { return }
    do { try reader.finishBook() } catch { return }
    // Finish is an explicit action, even before the initial store observations arrive.
    savePosition(reader)
    onCompletion()
  }

  public func selectPage(_ index: Int, spreads: [ComicPageSpread]? = nil) throws {
    guard let reader, !pages.isEmpty else { return }
    let page = clamped(index, 0, pages.count - 1)
    if reader.readerMode == .verticalScroll {
      try reader.onContinuousPositionSettled(pageIndex: page, offsetRatio: 0)
      return
    }
    let displayed = spreads ?? buildComicPageSpreads(
      pages: pages, readingDirection: reader.readingDirection, useDoublePageSpreads: reader.spreadMode == .Double,
      pageMetadataById: plan.state.metadataByPageId)
    let index = displayed.indexOfPage(pageIndex: page)
    guard displayed.indices.contains(index) else { return }
    let position = displayed[index].settledReadingPosition(currentPage: page, pageCount: pages.count)
    try reader.onPageSettled(pageIndex: position.pageIndex, resumeAnchorPage: position.resumeAnchorPage,
                             segment: position.segment)
  }
  private func start() {
    guard let reader, !pages.isEmpty else { return }
    tracker?.start(page: reader.currentPage + 1, percent: Double(progressFraction))
  }
  public func leave(_ reason: ReaderLeave) {
    switch reason {
    case .Close: traceComicReaderSection(sectionName: "ComicsReader.close") { persistOnLeave() }
    case .Stop: traceComicReaderSection(sectionName: "ComicsReader.lifecycleStop") { persistOnLeave() }
    case .Dispose: traceComicReaderSection(sectionName: "ComicsReader.dispose") { persistOnLeave() }
    }
  }
  private func persistOnLeave() {
    guard reader != nil, !pages.isEmpty else { return }
    tracker?.flushAndReset(page: reader.map { $0.currentPage + 1 }, percent: Double(progressFraction), pageCount: pages.count)
    persistPosition(); persistPreferences()
    traceComicReaderSection(sectionName: "ComicsReader.schedulePendingWriteFlush") { progress.requestFlushPendingWrites() }
  }
}
