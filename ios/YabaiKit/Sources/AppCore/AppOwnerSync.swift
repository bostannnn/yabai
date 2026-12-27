import CoreCommon
import CoreModel
import DataRepository

@MainActor struct AppOwnerSync {
  let services: AppStateServices
  let state: AppStatePublication

  var failures: PendingSyncFailureReporter {
    { [notices = services.notices, update = state.update] failures in
      notices.reportFailures(failures: failures, updateState: update)
    }
  }

  func refreshAvailability(_ items: [ReadableItem]) {
    services.catalog.refreshDownloadedRemoteItemIdsAsync(
      scope: state.scope, stateProvider: state.provider, updateState: state.update, items: items)
  }

  var refresh: ReaderProgressRefresh {
    { [self] in
      services.reader.refreshProgress(
        scope: state.scope, stateProvider: state.provider, updateState: state.update,
        refreshDownloadedRemoteItemIds: refreshAvailability)
    }
  }

  func flush() {
    services.reader.flushPendingProgress(
      catalogItems: services.catalog.catalogItems(), selectedItem: state.uiState.selectedItem,
      scope: state.scope, onSyncFailures: failures)
  }

  func retrySelected() {
    let source = state.uiState.selectedSource
    guard !state.scope.isCancelled, !Task.isCancelled, services.policy.canRunExplicitProbe(source),
          case .pending(let probe) = services.checks.beginRetry(source, askedByUser: true) else { return }
    state.scope.launch { _ = try await probe() }
  }

  func keepGone() {
    let ids = state.uiState.pendingRemoteSyncSummary.goneItemIds
    guard !ids.isEmpty else { return }
    state.scope.launch { [keep = services.keepUploads] in
      try Task.checkCancellation()
      try await keep(itemIds: ids)
    }
  }

  func onNewConnection() {
    guard !Task.isCancelled, !state.scope.isCancelled else { return }
    let unavailable = services.checks.sourcesOnNewConnection { [weak services, weak state, scope = state.scope] source in
      scope.launch { @MainActor in
        guard let services, let state else { return }
        AppOwnerSync(services: services, state: state).retry(extra: [source], includePending: false)
      }
    }
    if !unavailable.isEmpty { retry(extra: unavailable) }
  }

  func retry(extra: [SourceType] = [], flushAfterProbe: Bool = true, includePending: Bool = true) {
    let pending = state.uiState.pendingRemoteSyncSummary.groups.compactMap { group -> SourceType? in
      guard includePending else { return nil }
      // A network change already scheduled the follow-up for each running probe.
      if !extra.isEmpty, services.policy.reachabilityFor(group.sourceType) == .Checking { return nil }
      return group.sourceType
    }
    let sources = ModelOrderedSet((pending + extra).filter { $0 != .LOCAL })
    guard !sources.isEmpty, !state.scope.isCancelled, !Task.isCancelled else { return }
    // Skip unconfigured checks without suspending. Register only the first real probe
    // now, since Kotlin waits for each result before starting the next source.
    var remaining = sources.makeIterator()
    while let first = remaining.next() {
      guard case .pending(let probe) = services.checks.beginRetry(first) else { continue }
      let rest = Array(IteratorSequence(remaining))
      state.scope.launch { @MainActor [self] in
        var failed: [SourceProgressSyncFailure] = []
        for source in [first] + rest {
          let result = source == first
            ? try await probe() : try await services.checks.retrySource(sourceType: source)
          switch result {
          case .noHealthCheck, .notConfigured, .online: break
          case .offline(let error), .failed(let error):
            if isCancellation(error) { throw CancellationError() }
            failed.append(.init(sourceType: source, throwable: error))
          }
        }
        try Task.checkCancellation()
        if !failed.isEmpty {
          try await services.reader.recordRemoteSyncAttempt(
            attemptedSourceTypes: ModelOrderedSet(failed.map(\.sourceType)), failures: failed)
        }
        try Task.checkCancellation()
        if flushAfterProbe { flush() }
      }
      return
    }
    if flushAfterProbe { flush() }
  }
}

extension AppUiState {
  func withStartupSourceErrors(_ errors: RemoteSourceErrors) -> Self {
    var next = self
    for var connection in orderedRemoteConnections() {
      let source = connection.source
      guard let error = errors[source], !isCancellation(error) else { continue }
      connection.message = "Unable to check \(source.displayName()): \(error.userFacingMessage())"
      connection.unreachable = error.serverUnreachable
      connection.isError = true
      next = next.withConnection(source, connection)
    }
    return next
  }
}
