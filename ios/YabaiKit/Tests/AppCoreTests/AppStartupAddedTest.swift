import AppCore
import CoreCommon
import CoreDatabase
import CoreModel
import DataLocal
import DataRepository
import FeatureDownloads
import Foundation
import GRDB
import Synchronization
import Testing

private final class StartupScheduler: DownloadWorkScheduler {
  let scheduled = Mutex<[String]>([])
  func scheduleEntry(entryId: String) { scheduled.withLock { $0.append(entryId) } }
  func cancelEntry(entryId: String) { Issue.record("Unexpected cancellation") }
}

private struct StartupDownloads {
  let store: DatabaseDownloadQueueStore
  let scheduler = StartupScheduler()
  let policy = RemoteSourceConnectivityPolicy()
  let startup: AppStartupInitializer

  init() throws {
    store = DatabaseDownloadQueueStore(
      downloadQueueDao: DownloadQueueDao(database: try UnifiedReaderDatabaseFactory.inMemory()))
    startup = AppStartupInitializer(
      remoteDownloadQueueController: RemoteDownloadQueueController(
        store: store, scheduler: scheduler, remoteDownloadDataSources: []),
      remoteSourceConnectivityPolicy: policy)
  }

  func enqueue(_ source: SourceType) async throws {
    let id = source.rawValue
    try await store.putEntry(entry: DownloadEntry(
      id: id, selectedItemId: id, selectedItemTitle: "Akira", sourceType: source,
      actionItems: [], trackedItemIds: [id], completedItemIds: [], status: .Queued,
      createdAtEpochMillis: 10, updatedAtEpochMillis: 10))
  }
}

private struct Hydration: RemoteCatalogHydrator, LocalDocumentHydrator, ReaderSessionHydrator {
  let work: @Sendable () async throws -> Void
  func hydrate() async throws { try await work() }
}

struct AppStartupAddedTest {
  @Test func addedStartupTasksRunOnceUnderConcurrentCallers() async throws {
    let f = try StartupDownloads()
    try await f.enqueue(.KAVITA)
    f.policy.markReachable(.KAVITA)
    try await withThrowingTaskGroup(of: Void.self) { group in
      for _ in 0..<32 { group.addTask { try await f.startup.initialize() } }
      try await group.waitForAll()
    }
    try await f.startup.initialize()
    #expect(f.scheduler.scheduled.withLock { $0 } == ["KAVITA"])
  }

  @Test func addedDownloadRecoveryAsksPolicyForEachSource() async throws {
    let f = try StartupDownloads()
    try await f.enqueue(.KAVITA)
    try await f.enqueue(.GRIMMORY)
    f.policy.markUnavailable(.KAVITA)
    f.policy.markReachable(.GRIMMORY)
    try await f.startup.initialize()
    #expect(f.scheduler.scheduled.withLock { $0 } == ["GRIMMORY"])
    #expect(try await f.store.getEntry(entryId: "KAVITA")?.status == .PausedConnectivity)
    #expect(try await f.store.getEntry(entryId: "GRIMMORY")?.status == .Queued)
  }

  @MainActor @Test func addedStartupPrecedesThreeConcurrentHydrationsAndWaitsForAll() async throws {
    let startup = ReaderTestStartup()
    let started = Mutex<Set<String>>([])
    let finished = Mutex<[String]>([])
    let remote = ReaderTestGate(), local = ReaderTestGate(), reader = ReaderTestGate()
    func step(_ name: String, _ gate: ReaderTestGate) -> Hydration {
      Hydration {
        #expect(startup.calls.withLock { $0 } == 1)
        started.withLock { _ = $0.insert(name) }
        try await gate.wait()
        finished.withLock { $0.append(name) }
      }
    }
    let hydrator = AppStateHydrator(
      appStartupTasks: startup, remoteCatalogHydrator: step("remote", remote),
      localDocumentHydrator: step("local", local), readerSessionHydrator: step("reader", reader))
    let task = Task {
      try await hydrator.hydrate()
      finished.withLock { $0.append("returned") }
    }
    defer { task.cancel() }
    try await libraryWait { started.withLock { $0.count } == 3 }
    reader.open()
    try await libraryWait { finished.withLock { $0.contains("reader") } }
    remote.open()
    try await libraryWait { finished.withLock { $0.contains("remote") } }
    #expect(finished.withLock { $0 } == ["reader", "remote"])
    local.open()
    try await task.value
    #expect(finished.withLock { $0 } == ["reader", "remote", "local", "returned"])
  }

  @Test func addedLaterHydrationFailureCancelsEarlierAndLaterSiblings() async throws {
    let started = ReaderTestGate()
    let cancelled = Mutex(0)
    let blocked = Hydration {
      started.open()
      defer { if Task.isCancelled { cancelled.withLock { $0 += 1 } } }
      try await Task.sleep(for: .seconds(5))
    }
    let hydrator = AppStateHydrator(
      appStartupTasks: ReaderTestStartup(), remoteCatalogHydrator: blocked,
      localDocumentHydrator: Hydration {
        try await started.wait()
        throw PersistenceTestError.expected
      }, readerSessionHydrator: blocked)
    await #expect(throws: PersistenceTestError.expected) { try await hydrator.hydrate() }
    #expect(cancelled.withLock { $0 } == 2)
  }

  @Test func cancelledReaderHydrationWaitsForBothAkiraIssuesBeforePropagating() async throws {
    let database = try UnifiedReaderDatabaseFactory.inMemory()
    let repository = DatabaseRemoteCatalogRepository(remoteCatalogDao: RemoteCatalogDao(database: database))
    let issues = [libraryIssue("Akira", id: "akira-1"), libraryIssue("Akira", id: "akira-2")]
    try await repository.replaceSourceCatalog(
      sourceType: .KAVITA, libraries: [comicsLibrary.toEntity()],
      items: issues.map { $0.toEntity(updatedAtEpochMillis: 1) })
    #expect(repository.getItems().isEmpty)

    // No live DAO observations. Only hydrate() can fill the catalog.
    let queueHeld = ReaderTestGate()
    async let hold: Void = database.read { _ in
      queueHeld.open()
      Thread.sleep(forTimeInterval: 0.2)
    }
    try await queueHeld.wait()
    let hydrator = AppStateHydrator(
      appStartupTasks: ReaderTestStartup(), remoteCatalogHydrator: repository,
      localDocumentHydrator: Hydration {},
      readerSessionHydrator: Hydration {
        try await Task.sleep(for: .milliseconds(30))
        throw CancellationError()
      })
    await #expect(throws: CancellationError.self) { try await hydrator.hydrate() }
    #expect(!Task.isCancelled)
    #expect(repository.isHydratedFlow.value)
    #expect(repository.getItems().map(\.id).sorted() == ["akira-1", "akira-2"])
    try await hold
    try await repository.hydrate()
    #expect(repository.getItems().count == 2)
  }

  @MainActor @Test func addedOpenQuestionStartupCanDropTheSavedSeriesSelection() async throws {
    let repository = try RecordingLibraryGridPager().repository
    let issues = [libraryIssue("Akira", id: "akira-1"), libraryIssue("Akira", id: "akira-2")]
    let key = try #require(issues.first?.seriesGroupKey())
    try await repository.replaceSourceCatalog(
      sourceType: .KAVITA, libraries: [comicsLibrary.toEntity()],
      items: issues.map { $0.toEntity(updatedAtEpochMillis: 1) })
    let composite = CompositeCatalogRepository(
      sampleCatalogRepository: SampleCatalogRepository(), remoteCatalogRepository: repository)
    #expect(composite.getItems().isEmpty)
    let h = try LibraryCatalogHarness([])
    defer { h.scope.cancel(); h.reader.scope.cancel() }
    let documents = h.documents
    documents.isHydratedFlow.set(false)
    documents.importedItemsFlow.set([importedBook])
    let snapshots = ObserveAppCatalogSnapshotsUseCase(
      settingsPreferencesStore: h.catalog, libraryRepository: composite,
      readableItemRepository: composite, remoteCatalogReadiness: repository,
      localDocumentRepository: h.documents, readerSessionStore: h.reader.store,
      libraryStateAssembler: h.assembler)
    let coordinator = AppCatalogStateCoordinator(
      libraryRepository: composite, readableItemRepository: composite,
      localDocumentRepository: h.documents, libraryStateAssembler: h.assembler,
      observeAppCatalogSnapshotsUseCase: snapshots, readerSessionStore: h.reader.store,
      remoteCoverController: coverController(TestCoverSource(), h.scope))

    let suite = "startup-series-\(UUID().uuidString)"
    defer { UserDefaults(suiteName: suite)?.removePersistentDomain(forName: suite) }
    func routes() -> SharedPreferencesAppActiveRouteStore {
      .init(preferences: UserDefaultsStartupPreferences(suiteName: suite))
    }
    routes().save(snapshot: .init(
      topLevel: .Library, selectedSource: .KAVITA, selectedSeriesKeys: [.KAVITA: key]))
    let saved = try #require(routes().restore())
    let driver = try LibraryStateDriver(AppUiState().withActiveRouteSnapshot(saved), recompute: false)
    let observation = coordinator.observeCatalog(
      scope: h.scope, stateProvider: { driver.state }, updateState: driver.update)
    defer { observation.cancel() }
    try await libraryWait { driver.state.items == [importedBook] }
    #expect(driver.state.selectedSeriesKeys[.KAVITA] == key)
    try await AppStateHydrator(
      appStartupTasks: StartupDownloads().startup, remoteCatalogHydrator: repository,
      localDocumentHydrator: Hydration { documents.isHydratedFlow.set(true) },
      readerSessionHydrator: h.reader.store
    ).hydrate()
    try await libraryWait {
      driver.state.hydratedSources.contains(.KAVITA) && driver.state.items.count == 3
    }
    #expect(driver.state.items.filter { $0.belongsToSeries(key) }.count == 2)

    // Readiness and composite items race. Kotlin clears the key on a hydrated snapshot
    // without the series, and later matching items cannot select it again.
    var expected: String? = key
    var trace: [String] = []
    for state in driver.published {
      let ready = state.hydratedSources.contains(.KAVITA)
      if ready && !state.items.contains(where: { $0.belongsToSeries(key) }) { expected = nil }
      #expect(state.selectedSeriesKeys[.KAVITA] == expected)
      let step = "items=\(state.items.count), ready=\(ready), selected=\(state.selectedSeriesKeys[.KAVITA] != nil)"
      if trace.last != step { trace.append(step) }
    }
    #expect(driver.state.selectedSeriesKeys[.KAVITA] == expected)
    print("Akira composite startup — " + trace.joined(separator: " → "))
  }
}
