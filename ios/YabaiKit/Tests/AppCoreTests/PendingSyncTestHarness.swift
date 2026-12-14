import CoreCommon
import CoreModel
import FeatureDownloads
import FeatureReaderCore
import Testing

@testable import AppCore
@testable import DataRepository

@MainActor final class PendingHarness {
  let item: ReadableItem
  let store = PendingStore()
  let catalog: LibraryTestCatalog
  let journal: PendingJournal
  let clock = PendingClock()
  let policy: AppRemoteArtifactAutoFlushPolicy
  let connectivity = RemoteSourceConnectivityPolicy()
  let reader: ReaderWorkCoordinator
  let scope = TaskScope()
  let sync: PendingPusher
  let journalPusher: PendingJournalPusher
  let coordinator: AppPendingProgressFlushCoordinator
  let startup: AppProgressSyncStartupRetryCoordinator
  var summaries: [AppPendingRemoteSyncSummary] = []
  var reports: [[SourceProgressSyncFailure]] = []
  var state = AppUiState()
  private var lastTimer = 0
  private var decisions: [Bool] = []

  init(
    _ item: ReadableItem = pendingComic, items: [ReadableItem]? = nil,
    connection: SourceConnectivityState = .Online, stored: Bool = false,
    locator: ReaderLocator = .init(locatorType: .PAGE, page: 4), finished: Bool = false,
    snapshot: JournalSnapshot = .init(), failure: (any Error)? = nil,
    blocksJournal: Bool = false, journalFailure: (any Error)? = nil, markFailed: Bool = false,
    isStartup: Bool = false, paused: Bool = false, separateStartupPolicy: Bool = false,
    delayedJournal: ModelFlow<JournalSnapshot>? = nil
  ) {
    self.item = item
    catalog = LibraryTestCatalog(items ?? [item])
    journal = PendingJournal(snapshot: .init(snapshot), delayed: delayedJournal)
    reader = ReaderWorkCoordinator(nowEpochMillis: clock.now, sleep: clock.sleep)
    policy = .init(currentTimeMillis: clock.now)
    switch connection {
    case .Online: connectivity.markReachable(item.sourceType)
    case .Offline: connectivity.markUnavailable(item.sourceType)
    case .Checking: connectivity.markChecking(item.sourceType)
    case .Unknown: break
    }
    store.saveProgress(
      item: item, locator: locator, isFinished: finished, syncState: .DIRTY,
      pageCount: item.pageCount, updatedAtEpochMillis: 123)
    let availability = RemoteItemLocalAvailability(
      remoteDownloadDataSources: stored ? [LibraryTestDownloads([item.id], source: item.sourceType)] : [])
    sync = PendingPusher(
      item.sourceType, failure: failure, blocking: blocksJournal, markFailed: markFailed ? store : nil)
    if !paused { sync.gate.open() }
    let pusher = PendingJournalPusher(journalFailure)
    journalPusher = pusher
    let support = SourceType.allCases.filter { $0 != .LOCAL }.map {
      PendingJournalSupport(sourceType: $0, pusher: pusher)
    }
    let useCase = FlushPendingRemoteArtifactsUseCase(
      flushPendingSourceProgressUseCase: .init(sourceProgressSyncRegistry: .init(syncs: [sync])),
      remoteJournalPusher: pusher, sourceJournalPushers: isStartup ? [] : support)
    coordinator = .init(
      readerSessionStore: store, readableItemRepository: catalog,
      journalRepository: journal, flushPendingRemoteArtifactsUseCase: useCase,
      remoteItemLocalAvailability: availability, remoteSourceConnectivityPolicy: connectivity,
      remoteCatalogReadiness: catalog, autoFlushPolicy: policy, readerWorkCoordinator: reader,
      currentTimeMillis: clock.now, sleep: clock.sleepForSync)
    startup = .init(
      readableItemRepository: catalog, readerSessionStore: store, journalRepository: journal,
      remoteCatalogReadiness: catalog, flushPendingRemoteArtifactsUseCase: useCase,
      remoteItemLocalAvailability: availability, remoteSourceConnectivityPolicy: connectivity,
      autoFlushPolicy: separateStartupPolicy ? .init(currentTimeMillis: clock.now) : policy)
  }

  func save(page: Int, at: Int64) {
    store.saveProgress(
      item: item, locator: .init(locatorType: .PAGE, page: page), syncState: .DIRTY,
      pageCount: item.pageCount, updatedAtEpochMillis: at)
  }

  @discardableResult func observe(
    catalogItemsProvider: (@MainActor @Sendable () -> [ReadableItem])? = nil
  ) -> Task<Void, Error> {
    coordinator.onAutomaticFlushDecision = { [weak self] in self?.decisions.append($0) }
    return coordinator.observeDirtyProgress(
      scope: scope, catalogItemsProvider: catalogItemsProvider ?? { [catalog] in catalog.getItems() },
      stateProvider: { [weak self] in self?.state ?? AppUiState() },
      onSyncFailures: { [weak self] in self?.reports.append($0) },
      onPendingRemoteSyncSummaryChanged: { [weak self] in self?.summaries.append($0) })
  }

  func explicit(leaving: Bool = false) -> Task<Void, Error> {
    coordinator.flushPendingProgress(
      catalogItems: catalog.getItems(), selectedItem: item, scope: scope,
      onSyncFailures: { [weak self] in self?.reports.append($0) }, isLeavingReader: leaving)
  }

  func retry() -> Task<Void, Error> {
    startup.retryAfterHydration(
      scope: scope, onSyncFailures: { [weak self] in self?.reports.append($0) })
  }

  func waitForWindow() async throws {
    try await pendingUntil { clock.registrations.value > lastTimer }
    lastTimer = clock.registrations.value
  }

  // The Kotlin scheduler fires at +1500 then returns from advanceTimeBy at +1600.
  func advance1600(push: Bool = false) async throws {
    try await waitForWindow()
    let generation = decisions.count
    let published = summaries.count
    let calls = sync.invocations.count
    let reported = reports.count
    clock.elapsed.update { $0 += 1_500 }
    // A summary comes before eligibility. Even when expecting no push, wait for
    // an unexpected push to enter the fake, which may then block on its gate.
    try await pendingUntil { decisions.count > generation && summaries.count > published }
    if decisions.last == true {
      try await pendingUntil { sync.invocations.count > calls }
    }
    if push { try await pendingUntil { reports.count > reported } }
    clock.elapsed.update { $0 += 100 }
  }

  func singleGroup() throws -> AppPendingRemoteSyncSourceGroup {
    try persistenceSingle(#require(summaries.last).groups)
  }
  func singleMessage() throws -> String {
    try persistenceSingle(persistenceSingle(reports)).throwable.userFacingMessage()
  }
}
