import CoreCommon
import CoreModel
import DataRepository
import FeatureDownloads
import FeatureReaderCore

public typealias PendingSummaryReporter = @MainActor @Sendable (AppPendingRemoteSyncSummary) -> Void

@MainActor public final class AppPendingProgressFlushCoordinator {
  private let store: any ReaderSessionStore
  private let catalog: any ReadableItemRepository
  private let journal: any JournalRepository
  private let flush: FlushPendingRemoteArtifactsUseCase
  private let availability: RemoteItemLocalAvailability
  private let connectivity: RemoteSourceConnectivityPolicy
  private let readiness: any RemoteCatalogReadiness
  private let policy: AppRemoteArtifactAutoFlushPolicy
  private let reader: ReaderWorkCoordinator
  private let now: @Sendable () -> Int64
  private let sleep: @Sendable (Int64) async throws -> Void
  private var retained = ModelStringMap<ReadableItem>()
  private var attempts = ModelOrderedMap<SourceType, AppRemoteSyncAttempt>()
  private var lastSummary = AppPendingRemoteSyncSummary()
  private var reporter: PendingSummaryReporter?

  // Internal test hook. Each settled observation decides once, before a pusher can block.
  var onAutomaticFlushDecision: ((Bool) -> Void)?

  public init(
    readerSessionStore: any ReaderSessionStore, readableItemRepository: any ReadableItemRepository,
    journalRepository: any JournalRepository,
    flushPendingRemoteArtifactsUseCase: FlushPendingRemoteArtifactsUseCase,
    remoteItemLocalAvailability: RemoteItemLocalAvailability,
    remoteSourceConnectivityPolicy: RemoteSourceConnectivityPolicy,
    remoteCatalogReadiness: any RemoteCatalogReadiness,
    autoFlushPolicy: AppRemoteArtifactAutoFlushPolicy = .init(),
    readerWorkCoordinator: ReaderWorkCoordinator = .init(),
    currentTimeMillis: @escaping @Sendable () -> Int64 = { currentEpochMillis() },
    sleep: @escaping @Sendable (Int64) async throws -> Void = {
      try await Task.sleep(for: .milliseconds($0))
    }
  ) {
    store = readerSessionStore
    catalog = readableItemRepository
    journal = journalRepository
    flush = flushPendingRemoteArtifactsUseCase
    availability = remoteItemLocalAvailability
    connectivity = remoteSourceConnectivityPolicy
    readiness = remoteCatalogReadiness
    policy = autoFlushPolicy
    reader = readerWorkCoordinator
    now = currentTimeMillis
    self.sleep = sleep
  }

  public func retainProgressItem(item: ReadableItem) { retained[item.id] = item }

  @discardableResult public func observeDirtyProgress(
    scope: TaskScope, catalogItemsProvider _: @escaping @MainActor @Sendable () -> [ReadableItem],
    stateProvider: @escaping AppUiStateProvider,
    onSyncFailures: @escaping PendingSyncFailureReporter,
    onPendingRemoteSyncSummaryChanged: @escaping PendingSummaryReporter = { _ in }
  ) -> Task<Void, Error> {
    reporter = onPendingRemoteSyncSummaryChanged
    let observer = PendingProgressObserver(
      progress: store.progressByItemIdFlow, journal: journal.observeWriteState(),
      catalog: catalog.observeItems(), reachability: connectivity.reachabilityFlow,
      hydrated: readiness.isHydratedFlow, openItems: reader.activeReaderItemIds, sleep: sleep)
    return scope.launch { [self] in
      try Task.checkCancellation()
      try await observer.run(scope: scope) { [self] observation in
        try await collect(
          observation, stateProvider, onSyncFailures, onPendingRemoteSyncSummaryChanged)
      }
    }
  }

  private func collect(
    _ observation: PendingProgressObservation, _ state: AppUiStateProvider,
    _ failures: PendingSyncFailureReporter, _ summary: @escaping PendingSummaryReporter
  ) async throws {
    try Task.checkCancellation()
    let keys = observation.pendingSyncKeys
    let ids = ModelStringSet(keys.lazy.map(\.itemId))
    retained = ModelStringMap(retained.compactMap { ids.contains($0.key) ? ($0.key, $0.value) : nil })
    let items = remoteItems(observation.catalogItems, state().selectedItem, keys)
    publishPendingRemoteSyncSummary(
      buildPendingRemoteSyncSummary(
        progressByItemId: observation.progressByItemId, journalSnapshot: observation.journalSnapshot,
        catalogItems: withPendingSyncItems(observation.catalogItems, state().selectedItem),
        reachabilityBySource: observation.reachabilityBySource, attemptsBySource: attempts,
        isCatalogComplete: observation.isCatalogComplete),
      to: summary)
    let pending = keys.toAutoFlushKeys()
    let eligible = policy.eligibleItemsForAutomaticFlush(
      pendingKeys: pending, remoteItems: items.withoutHeld(heldItemIds: observation.heldItemIds))
    onAutomaticFlushDecision?(!eligible.isEmpty)
    guard !eligible.isEmpty else { return }
    policy.recordAutomaticFlushAttempt(pendingKeys: pending, attemptedItems: eligible, failures: [])
    let result = try await flushPendingRemoteProgress(eligible, failures)
    policy.recordAutomaticFlushAttempt(pendingKeys: pending, attemptedItems: eligible, failures: result)
  }

  @discardableResult public func flushPendingProgress(
    catalogItems: [ReadableItem], selectedItem: ReadableItem?, scope: TaskScope,
    onSyncFailures: @escaping PendingSyncFailureReporter, isLeavingReader: Bool = false
  ) -> Task<Void, Error> {
    // Main.immediate reads progress before waiting for the journal's first emission.
    let progress = store.progressByItemIdFlow.value
    let writes = journal.observeWriteState()
    // Main.immediate also reaches the first policy record if first() doesn't suspend.
    let ready = scope.isCancelled ? nil : writes.currentValue.map { snapshot in
      prepareExplicit(progress, snapshot(), catalogItems, selectedItem, isLeavingReader)
    }
    return scope.launch { @MainActor [self] in
      try Task.checkCancellation()
      let attempt: ExplicitAttempt
      if let ready {
        attempt = ready
      } else {
        let snapshot = try await writes.firstJournalSnapshot()
        try Task.checkCancellation()
        attempt = prepareExplicit(progress, snapshot, catalogItems, selectedItem, isLeavingReader)
      }
      let result = try await flushPendingRemoteProgress(attempt.items, onSyncFailures)
      policy.recordExternalFlushAttempt(pendingKeys: attempt.keys, attemptedItems: attempt.items, failures: result)
    }
  }

  private typealias ExplicitAttempt = (keys: [AppRemoteArtifactAutoFlushKey], items: [ReadableItem])

  private func prepareExplicit(
    _ progress: ModelStringMap<ReaderProgressSnapshot>, _ snapshot: JournalSnapshot,
    _ items: [ReadableItem], _ selected: ReadableItem?, _ leaving: Bool
  ) -> ExplicitAttempt {
    let keys = pendingSyncKeys(progressByItemId: progress, journalSnapshot: snapshot)
    let held = leaving ? [] : progress.heldAtBookEnd(openItemIds: reader.activeReaderItemIds.value)
    let remote = remoteItems(items, selected, keys).withoutHeld(heldItemIds: held)
    let pending = keys.toAutoFlushKeys()
    policy.recordExternalFlushAttempt(pendingKeys: pending, attemptedItems: remote, failures: [])
    return (pending, remote)
  }

  public func recordRemoteSyncAttempt(
    attemptedSourceTypes: ModelOrderedSet<SourceType>, failures: [SourceProgressSyncFailure],
    attemptedItems: [ReadableItem] = []
  ) async throws {
    try Task.checkCancellation()
    guard !attemptedSourceTypes.isEmpty else { return }
    if failures.contains(where: { isCancellation($0.throwable) }) { throw CancellationError() }
    if !attemptedItems.isEmpty {
      let progress = store.progressByItemIdFlow.value
      let snapshot = try await journal.observeWriteState().firstJournalSnapshot()
      try Task.checkCancellation()
      let keys = pendingSyncKeys(progressByItemId: progress, journalSnapshot: snapshot)
      let pending = attemptedItems.withPendingSyncKeys(keys)
      if !pending.isEmpty {
        policy.recordExternalFlushAttempt(
          pendingKeys: keys.toAutoFlushKeys(), attemptedItems: pending, failures: failures)
      }
    }
    recordSyncAttempts(now(), attemptedSourceTypes, failures)
  }

  private func flushPendingRemoteProgress(
    _ items: [ReadableItem], _ onSyncFailures: PendingSyncFailureReporter
  ) async throws -> [SourceProgressSyncFailure] {
    guard !items.isEmpty else { return [] }
    let sources = ModelOrderedSet(items.lazy.map(\.sourceType))
    let attemptedAt = now()
    let failures = try await flush(request: RemoteArtifactFlushRequest(items: items))
    try Task.checkCancellation()
    connectivity.markFromSyncFailures(attemptedSourceTypes: sources, failures: failures)
    recordSyncAttempts(attemptedAt, sources, failures)
    failures.reportPendingFailures(
      items: items, availability: availability, startup: false, onSyncFailures: onSyncFailures)
    return failures
  }

  private func recordSyncAttempts(
    _ time: Int64, _ sources: ModelOrderedSet<SourceType>, _ failures: [SourceProgressSyncFailure]
  ) {
    for source in sources {
      let first = failures.first { $0.sourceType == source }
      attempts[source] = .init(
        attemptedAtEpochMillis: time, errorMessage: first?.throwable.userFacingMessage(),
        artifact: first?.artifact)
    }
    publishPendingRemoteSyncSummary(lastSummary.withAttempts(attempts), to: reporter)
  }

  private func publishPendingRemoteSyncSummary(
    _ value: AppPendingRemoteSyncSummary, to callback: PendingSummaryReporter?
  ) {
    lastSummary = value
    callback?(value)
  }

  private func withPendingSyncItems(_ items: [ReadableItem], _ selected: ReadableItem?) -> [ReadableItem] {
    var byID = ModelStringMap(items.lazy.map { ($0.id, $0) }, uniquingKeysWith: { first, _ in first })
    if let selected, byID[selected.id] == nil { byID[selected.id] = selected }
    for (id, item) in retained where byID[id] == nil { byID[id] = item }
    return byID.values
  }

  private func remoteItems(
    _ items: [ReadableItem], _ selected: ReadableItem?, _ keys: [PendingRemoteSyncKey]
  ) -> [ReadableItem] {
    withPendingSyncItems(items, selected).withPendingSyncKeys(keys)
      .filter { connectivity.canAttemptProgressSync($0.sourceType) }
  }
}

extension Array where Element == ReadableItem {
  fileprivate func withPendingSyncKeys(_ keys: [PendingRemoteSyncKey]) -> Self {
    guard !isEmpty, !keys.isEmpty else { return [] }
    let ids = ModelStringSet(keys.lazy.map(\.itemId))
    return filter { ids.contains($0.id) }
  }
}

enum PendingSyncInputError: Error { case emptyJournal, noReadyCatalog }

extension ModelFlow where Element == JournalSnapshot {
  func firstJournalSnapshot() async throws -> JournalSnapshot {
    try Task.checkCancellation()
    var iterator = makeAsyncIterator()
    let result = try await iterator.next()
    try Task.checkCancellation()
    guard let result else { throw PendingSyncInputError.emptyJournal }
    return result
  }
}
