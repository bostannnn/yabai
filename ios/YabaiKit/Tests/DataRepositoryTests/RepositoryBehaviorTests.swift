import CoreDatabase
import CoreModel
import Foundation
import Testing

@testable import DataRepository

struct RepositoryBehaviorTests {
  @Test("registry chooses first supporting binding and preserves binding and failure order")
  func registryDispatchAndFailures() async throws {
    let item = artifactItem()
    let first = RecordingSourceSync(
      sourceType: .KAVITA, syncError: TestError("sync"),
      pushError: TestError("push"), supported: { _ in true })
    let second = RecordingSourceSync(
      sourceType: .GRIMMORY,
      failures: [
        SourceProgressSyncFailure(
          sourceType: .GRIMMORY, throwable: TestError("returned"), artifact: .READING_SESSION)
      ])
    let registry = SourceProgressSyncRegistry(syncs: [first, second])
    #expect(registry.syncFor(item: item)?.sourceType == .KAVITA)
    let useCase = SyncItemProgressUseCase(sourceProgressSyncRegistry: registry)
    #expect(useCase.hasSyncFor(item: item))
    let result = try await useCase(item: item)
    if case .failure(let error) = result {
      #expect(error as? TestError == TestError("sync"))
    } else {
      Issue.record("Expected failure result")
    }
    #expect(first.synced.value == [item])
    #expect(second.synced.value.isEmpty)
    let failures = try await registry.pushPendingProgress(item: item)
    #expect(failures.map(\.sourceType) == [.KAVITA, .GRIMMORY])
    #expect(failures.map { ($0.throwable as? TestError)?.message } == ["push", "returned"])
    #expect(failures.map(\.blocksDependentArtifacts) == [true, false])
    #expect(failures.map(\.artifact) == [nil, .READING_SESSION])
    #expect(first.pushed.value == [[item]])
    #expect(second.pushed.value == [[item]])
    let empty = SyncItemProgressUseCase(
      sourceProgressSyncRegistry: SourceProgressSyncRegistry(syncs: []))
    #expect(!empty.hasSyncFor(item: item))
    try await empty(item: item).get()
    let successful = SyncItemProgressUseCase(
      sourceProgressSyncRegistry: SourceProgressSyncRegistry(syncs: [second]))
    try await successful(item: item).get()
    #expect(second.synced.value == [item])
    let defaultSync: any SourceProgressSync = DefaultSync(sourceType: .KAVITA)
    #expect(defaultSync.supports(item: artifactItem(.KAVITA)))
    #expect(!defaultSync.supports(item: item))
  }

  @Test("artifact flush preserves source and requested artifact order and merges capabilities")
  func artifactOrderingAndCapabilities() async throws {
    let progress = RecordingSourceSync(sourceType: .KAVITA)
    let journal = RecordingRemoteJournalPusher(failures: [TestError("one"), TestError("two")])
    let items = [
      artifactItem(.KAVITA), artifactItem(.LOCAL), artifactItem(.GRIMMORY),
      artifactItem(.KAVITA).copy { $0.id = "another" },
    ]
    let useCase = flushUseCase(
      progress, journal,
      [
        RecordingSourceJournalPusher(sourceType: .GRIMMORY, supportedArtifacts: [.JOURNAL_ENTRY]),
        RecordingSourceJournalPusher(sourceType: .KAVITA, supportedArtifacts: [.JOURNAL_ENTRY]),
        RecordingSourceJournalPusher(sourceType: .KAVITA, supportedArtifacts: [.READING_SESSION]),
      ])
    let failures = try await useCase(
      request: RemoteArtifactFlushRequest(
        items: items, artifacts: [.READING_SESSION, .PROGRESS, .JOURNAL_ENTRY]))
    #expect(progress.pushed.value == [[items[0], items[2], items[3]]])
    #expect(journal.calls.value.map(\.source) == [.KAVITA, .GRIMMORY])
    #expect(journal.calls.value.map(\.ids) == [[items[0].id, "another"], [items[2].id]])
    #expect(
      journal.calls.value.map { Array($0.artifacts) } == [
        [.READING_SESSION, .JOURNAL_ENTRY], [.JOURNAL_ENTRY],
      ])
    #expect(failures.map(\.artifact) == [nil, nil, .JOURNAL_ENTRY, .JOURNAL_ENTRY])
    #expect(failures.map { ($0.throwable as? TestError)?.message } == ["one", "two", "one", "two"])
    #expect(failures.allSatisfy { !$0.blocksDependentArtifacts })
  }

  @Test("artifact early exits and unsupported capabilities perform no journal writes")
  func artifactEarlyExits() async throws {
    let progress = RecordingSourceSync(sourceType: .GRIMMORY)
    let journal = RecordingRemoteJournalPusher()
    let useCase = flushUseCase(progress, journal, [])
    #expect(try await useCase(request: RemoteArtifactFlushRequest(items: [])).isEmpty)
    #expect(
      try await useCase(request: RemoteArtifactFlushRequest(items: [artifactItem(.LOCAL)])).isEmpty)
    #expect(
      try await useCase(request: RemoteArtifactFlushRequest(items: [artifactItem()], artifacts: []))
        .isEmpty)
    #expect(progress.pushed.value.isEmpty)
    #expect(
      try await useCase(
        request: RemoteArtifactFlushRequest(items: [artifactItem()], artifacts: [.JOURNAL_ENTRY])
      ).isEmpty)
    #expect(
      try await useCase(
        request: RemoteArtifactFlushRequest(items: [artifactItem()], artifacts: [.PROGRESS])
      ).isEmpty)
    #expect(progress.pushed.value.count == 1)
    #expect(journal.calls.value.isEmpty)
  }

  @Test("artifact failures preserve existing tags and catch only noncancellation errors")
  func artifactThrownErrorsAndExistingTags() async throws {
    let sync = RecordingSourceSync(
      sourceType: .GRIMMORY,
      failures: [
        SourceProgressSyncFailure(
          sourceType: .GRIMMORY, throwable: TestError("session"), artifact: .READING_SESSION,
          blocksDependentArtifacts: true)
      ])
    let journal = RecordingRemoteJournalPusher(error: TestError("journal"))
    let useCase = flushUseCase(sync, journal, [RecordingSourceJournalPusher(sourceType: .GRIMMORY)])
    let failures = try await useCase(
      request: RemoteArtifactFlushRequest(
        items: [artifactItem()], artifacts: [.PROGRESS, .JOURNAL_ENTRY]))
    #expect(failures.map(\.artifact) == [.READING_SESSION, .JOURNAL_ENTRY])
    #expect(failures.map { ($0.throwable as? TestError)?.message } == ["session", "journal"])
    let cancelled = flushUseCase(
      RecordingSourceSync(sourceType: .GRIMMORY, pushError: CancellationError()), journal,
      [RecordingSourceJournalPusher(sourceType: .GRIMMORY)])
    await #expect(throws: CancellationError.self) {
      try await cancelled(request: RemoteArtifactFlushRequest(items: [artifactItem()]))
    }
  }

  @Test("journal registry uses first source binding and forwards errors and save arguments")
  func journalRegistryAndSave() async throws {
    let first = RecordingSourceJournalPusher(
      sourceType: .GRIMMORY, failures: [TestError("returned")])
    let second = RecordingSourceJournalPusher(sourceType: .GRIMMORY)
    let registry: any RemoteJournalPusher = RemoteJournalPusherRegistry(sourcePushers: [
      first, second,
    ])
    let errors = try await registry.pushPendingJournalEntries(
      sourceType: .GRIMMORY, items: [book("1")], artifacts: [.READING_SESSION])
    #expect(errors.map { $0 as? TestError } == [TestError("returned")])
    #expect(
      first.calls.value == [
        JournalPushCall(source: .GRIMMORY, ids: [book("1").id], artifacts: [.READING_SESSION])
      ])
    #expect(second.calls.value.isEmpty)
    #expect(
      try await registry.pushPendingJournalEntries(sourceType: .KAVITA, items: [], artifacts: [])
        .isEmpty)
    let defaults: any SourceRemoteJournalPusher = DefaultJournalPusher()
    #expect(Array(defaults.supportedArtifacts) == [.JOURNAL_ENTRY])
    let throwing = RemoteJournalPusherRegistry(sourcePushers: [
      RecordingSourceJournalPusher(sourceType: .GRIMMORY, error: CancellationError())
    ])
    await #expect(throws: CancellationError.self) {
      try await throwing.pushPendingJournalEntries(sourceType: .GRIMMORY, items: [], artifacts: [])
    }
    let journal = RecordingJournal()
    let item = entry("id").toItemRef()
    try await JournalEntrySaveUseCase(journalRepository: journal)(
      item: item, rating: 12, reviewText: "  review  ")
    #expect(
      journal.state.value.saved == [
        RecordingJournal.Saved(item: item, rating: 12, review: "  review  ")
      ])
    await #expect(throws: CancellationError.self) {
      try await JournalEntrySaveUseCase(
        journalRepository: RecordingJournal(error: CancellationError()))(
          item: item, rating: nil, reviewText: "")
    }
  }

  @Test("unsupported read status does nothing and journal errors propagate after the local save")
  func readStatusUnsupportedAndErrors() async throws {
    let store = TestProgressSyncStore()
    let journal = RecordingJournal(error: TestError("journal unavailable"))
    let useCase = ApplyReadStatusChangeUseCase(progressSyncStore: store, journalRepository: journal)
    #expect(try await !useCase(item: artifactItem(.KAVITA).copy { $0.id = "kavita:series:library::series" }, markAsRead: true).applied)
    #expect(store.currentProgressByItemId().isEmpty)
    #expect(journal.state.value.recorded.isEmpty)
    for markAsRead in [true, false] {
      await #expect(throws: TestError("journal unavailable")) {
        try await useCase(item: book("1"), markAsRead: markAsRead)
      }
      #expect(store.getProgress(item: book("1"))?.isFinished == markAsRead)
      #expect(store.getProgress(item: book("1"))?.isExplicitUnreadReset == !markAsRead)
    }
  }

  @Test("keep on device preserves source and progress order and ignores nonpending states")
  func keepUploadsOrderAndStates() async throws {
    let initial = [
      progress("z", .DIRTY), progress("a", .FAILED), progress("b", .CLEAN), progress("c", .SYNCING),
      progress("d", .LOCAL_ONLY),
    ]
    let store = TestProgressSyncStore(initial: initial)
    let journal = RecordingJournal()
    let useCase = KeepUploadsOnDeviceUseCase(progressSyncStore: store, journalRepository: journal)
    try await useCase(itemIds: [])
    #expect(journal.state.value.sourceCalls.isEmpty)
    try await useCase(itemIds: ["a", "z", "b", "c", "d"])
    #expect(store.state.value.replacements == ["z", "a"])
    #expect(
      store.currentProgressByItemId().values
        == initial.map { value in
          value.copy {
            if $0.syncState == .DIRTY || $0.syncState == .FAILED { $0.syncState = .CLEAN }
          }
        })
    #expect(journal.state.value.sourceCalls == [.KAVITA, .GRIMMORY])
    await #expect(throws: CancellationError.self) {
      try await KeepUploadsOnDeviceUseCase(
        progressSyncStore: store,
        journalRepository: RecordingJournal(error: CancellationError()))(itemIds: ["z"])
    }
  }

  @Test("progress policy covers absent and equal timestamps, resets, tolerance and locator fields")
  func progressPolicyBoundaries() {
    let local = progress("id", .DIRTY)
    let remote = ReadingProgress(
      itemId: "id", locatorType: .CFI, page: 4, cfi: "position", percent: 0.6, isFinished: true)
    #expect(
      decideRemoteProgressSync(
        local: nil, remote: nil, nowEpochMillis: 77, missingRemoteClearsLocal: true) == .keepLocal)
    #expect(
      decideRemoteProgressSync(
        local: local, remote: nil, nowEpochMillis: 77, missingRemoteClearsLocal: true)
        == .clearLocal)
    #expect(
      decideRemoteProgressSync(local: local, remote: remote, nowEpochMillis: 77) == .keepLocal)
    #expect(
      decideRemoteProgressSync(local: nil, remote: remote, nowEpochMillis: 77)
        == .applyRemote(
          locator: ProgressSyncLocator(locatorType: .CFI, page: 4, cfi: "position", percent: 0.6),
          isFinished: true, updatedAtEpochMillis: 77))
    #expect(
      decideRemoteProgressSync(
        local: nil, remote: remote.copy { $0.updatedAtEpochMillis = 88 }, nowEpochMillis: 77)
        == .applyRemote(
          locator: remote.toProgressSyncLocator(), isFinished: true, updatedAtEpochMillis: 88))
    for state in SyncState.allCases {
      let local = local.copy { $0.syncState = state }
      let boundary =
        local.updatedAtEpochMillis
        + (state == .CLEAN ? 0 : PENDING_LOCAL_PROGRESS_CLOCK_TOLERANCE_MILLIS)
      #expect(
        decideRemoteProgressSync(
          local: local, remote: remote.copy { $0.updatedAtEpochMillis = boundary },
          nowEpochMillis: 0) == .keepLocal)
    }
    let store = TestProgressSyncStore(initial: [local])
    let item = book("1").copy { $0.id = "id" }
    applyRemoteProgressSyncDecision(store: store, item: item, pageCount: 400, decision: .keepLocal)
    #expect(store.getProgress(item: item) == local)
    applyRemoteProgressSyncDecision(
      store: store, item: item, pageCount: 400,
      decision: .applyRemote(
        locator: remote.toProgressSyncLocator(), isFinished: true, updatedAtEpochMillis: 88))
    #expect(
      store.getProgress(item: item)
        == ProgressSyncSnapshot(
          itemId: "id", locatorType: .CFI,
          page: 4, cfi: "position", percent: 0.6, isFinished: true, isExplicitUnreadReset: false,
          syncState: .CLEAN, updatedAtEpochMillis: 88))
    #expect(store.state.value.savedPageCounts["id"] == .some(400))
    applyRemoteProgressSyncDecision(store: store, item: item, pageCount: 400, decision: .clearLocal)
    #expect(store.getProgress(item: item) == nil)
    #expect(store.state.value.clears.isEmpty)  // clearProgress, not clearItem.
  }

  @Test("sample catalog returns exact initial values to every subscriber")
  func sampleCatalogAndFlow() async throws {
    let catalog = SampleCatalogRepository()
    let libraries: any LibraryRepository = catalog
    let items: any ReadableItemRepository = catalog
    let expected = [
      Library(
        id: "kavita:library:comics", sourceType: .KAVITA, title: "Comics", remoteId: "comics",
        contentType: .COMICS),
      Library(
        id: "kavita:library:magazines", sourceType: .KAVITA, title: "Magazines",
        remoteId: "magazines", contentType: .COMICS),
      Library(
        id: "grimmory:library:books", sourceType: .GRIMMORY, title: "Books", remoteId: "books",
        contentType: .BOOKS),
      Library(id: "local-imports", sourceType: .LOCAL, title: "Local imports"),
    ]
    #expect(libraries.getLibraries() == expected)
    #expect(items.getItems().isEmpty)
    let flow = libraries.observeLibraries()
    var first = flow.makeAsyncIterator()
    var second = flow.makeAsyncIterator()
    #expect(try await first.next() == expected)
    #expect(try await second.next() == expected)
    var itemIterator = items.observeItems().makeAsyncIterator()
    #expect(try await itemIterator.next() == [])
  }

  @Test(
    "state flow deduplicates, conflates and stays open until collection is cancelled",
    .timeLimit(.minutes(1)))
  func stateFlowChangesAndCancellation() async throws {
    let state = RepositoryStateFlow(1)
    var iterator = state.flow.makeAsyncIterator()
    #expect(try await iterator.next() == 1)
    state.set(1)
    state.set(2)
    state.set(3)
    #expect(try await iterator.next() == 3)
    var later = state.flow.makeAsyncIterator()
    #expect(try await later.next() == 3)
    let started = Recorder(false)
    let task = Task {
      var count = 0
      for try await _ in state.flow {
        count += 1
        started.update { $0 = true }
      }
      return count
    }
    // A cooperative yield only synchronizes the collector; no production task is started by the flow.
    while !started.value { await Task.yield() }
    task.cancel()
    #expect(try await task.value == 1)
    #expect(state.value == 3)
  }
}

private struct DefaultSync: SourceProgressSync {
  var sourceType: SourceType
  func syncItem(item: ReadableItem) async throws {}
  func pushPendingProgress(items: [ReadableItem]) async throws -> [SourceProgressSyncFailure] { [] }
}
private struct DefaultJournalPusher: SourceRemoteJournalPusher {
  var sourceType: SourceType { .GRIMMORY }
  func pushPendingJournalEntries(
    items: [ReadableItem], artifacts: ModelOrderedSet<RemoteSyncArtifact>
  ) async throws -> [any Error] { [] }
}
