import CoreCommon
import CoreModel
import DataRepository
import FeatureDownloads
import FeatureReaderCore

public typealias RemoteSyncAttemptRecorder = @MainActor @Sendable (
  ModelOrderedSet<SourceType>, [SourceProgressSyncFailure], [ReadableItem]
) async throws -> Void

@MainActor public final class AppProgressSyncStartupRetryCoordinator {
  private let catalog: any ReadableItemRepository
  private let store: any ReaderSessionStore
  private let journal: any JournalRepository
  private let readiness: any RemoteCatalogReadiness
  private let flush: FlushPendingRemoteArtifactsUseCase
  private let availability: RemoteItemLocalAvailability
  private let connectivity: RemoteSourceConnectivityPolicy
  private let policy: AppRemoteArtifactAutoFlushPolicy

  public init(
    readableItemRepository: any ReadableItemRepository, readerSessionStore: any ReaderSessionStore,
    journalRepository: any JournalRepository, remoteCatalogReadiness: any RemoteCatalogReadiness,
    flushPendingRemoteArtifactsUseCase: FlushPendingRemoteArtifactsUseCase,
    remoteItemLocalAvailability: RemoteItemLocalAvailability,
    remoteSourceConnectivityPolicy: RemoteSourceConnectivityPolicy,
    autoFlushPolicy: AppRemoteArtifactAutoFlushPolicy = .init()
  ) {
    catalog = readableItemRepository
    store = readerSessionStore
    journal = journalRepository
    readiness = remoteCatalogReadiness
    flush = flushPendingRemoteArtifactsUseCase
    availability = remoteItemLocalAvailability
    connectivity = remoteSourceConnectivityPolicy
    policy = autoFlushPolicy
  }

  @discardableResult public func retryAfterHydration(
    scope: TaskScope, onSyncFailures: @escaping PendingSyncFailureReporter,
    onSyncAttempt: @escaping RemoteSyncAttemptRecorder = { _, _, _ in }
  ) -> Task<Void, Error> {
    let sessions = store.isHydratedFlow
    let hydrated = readiness.isHydratedFlow
    let items = catalog.observeItems()
    return scope.launch { [self] in
      try Task.checkCancellation()
      let ready = try await StartupRetryInputs().firstReady(sessions, hydrated, items)
      try await retry(ready, onSyncFailures, onSyncAttempt)
    }
  }

  private func retry(
    _ items: [ReadableItem], _ onSyncFailures: PendingSyncFailureReporter,
    _ onSyncAttempt: RemoteSyncAttemptRecorder
  ) async throws {
    try Task.checkCancellation()
    let progress = store.progressByItemIdFlow.value
    let snapshot = try await journal.observeWriteState().firstJournalSnapshot()
    try Task.checkCancellation()
    let keys = pendingRemoteArtifactAutoFlushKeys(
      progressByItemId: progress, journalSnapshot: snapshot)
    let ids = ModelStringSet(keys.lazy.map(\.itemId))
    let pending = items.filter { ids.contains($0.id) }
    let progressItems = pending.filter {
      connectivity.canFlushStartupProgress(
        $0.sourceType, hasStoredDocument: availability.hasStoredDocument(item: $0))
    }
    let journalItems = pending.filter {
      $0.sourceType != .LOCAL && connectivity.canAttemptProgressSync($0.sourceType)
    }
    var seen = ModelStringSet()
    let startup = (progressItems + journalItems).filter { seen.insert($0.id) }
    let eligible = policy.eligibleItemsForAutomaticFlush(pendingKeys: keys, remoteItems: startup)
    policy.recordAutomaticFlushAttempt(pendingKeys: keys, attemptedItems: eligible, failures: [])
    let failures = eligible.isEmpty ? [] : try await flush(request: .init(items: eligible))
    try Task.checkCancellation()
    let sources = ModelOrderedSet(eligible.lazy.map(\.sourceType))
    connectivity.markFromSyncFailures(attemptedSourceTypes: sources, failures: failures)
    policy.recordAutomaticFlushAttempt(pendingKeys: keys, attemptedItems: eligible, failures: failures)
    try await onSyncAttempt(sources, failures, eligible)
    try Task.checkCancellation()
    failures.reportPendingFailures(
      items: eligible, availability: availability, startup: true, onSyncFailures: onSyncFailures)
  }
}

/// Capture the first complete, ready combination, even if a later input changes before the join.
private actor StartupRetryInputs {
  private var sessionsReady = false
  private var catalogReady = false
  private var catalog: [ReadableItem]?
  private var taken = false

  private func receive(sessions: Bool? = nil, hydrated: Bool? = nil, items: [ReadableItem]? = nil)
    -> [ReadableItem]?
  {
    if let sessions { sessionsReady = sessions }
    if let hydrated { catalogReady = hydrated }
    if let items { catalog = items }
    guard !taken, sessionsReady, catalogReady, let catalog else { return nil }
    taken = true
    return catalog
  }

  nonisolated func firstReady(
    _ sessions: CurrentValueFlow<Bool>, _ hydrated: RepositoryStateFlow<Bool>,
    _ items: ModelFlow<[ReadableItem]>
  ) async throws -> [ReadableItem] {
    let ready = try await withThrowingTaskGroup(of: [ReadableItem]?.self) { group in
      group.addTask {
        for try await value in sessions {
          if let ready = await self.receive(sessions: value) { return ready }
        }
        return nil
      }
      group.addTask {
        for try await value in hydrated {
          if let ready = await self.receive(hydrated: value) { return ready }
        }
        return nil
      }
      group.addTask {
        for try await value in items {
          if let ready = await self.receive(items: value) { return ready }
        }
        return nil
      }
      defer { group.cancelAll() }
      while let result = try await group.next() {
        if let result { return result }
      }
      try Task.checkCancellation()
      throw PendingSyncInputError.noReadyCatalog
    }
    try Task.checkCancellation()
    return ready
  }
}
