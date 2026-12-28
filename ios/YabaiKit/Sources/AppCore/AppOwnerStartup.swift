import CoreCommon
import CoreModel
import DataRepository
import FeatureDownloads
import FeatureReaderCore

@MainActor struct AppOwnerStartup {
  let services: AppStateServices
  let state: AppStatePublication
  private var scope: TaskScope { state.scope }
  private var sync: AppOwnerSync { .init(services: services, state: state) }

  func start() throws {
    scope.launch(try services.checks.beginConfiguredChecks())
    services.sources.initialize(updateState: state.update)
    services.settings.restoreState(updateState: state.update)
    services.browse.restoreState(updateState: state.update)
    services.coldStart.restore(scope: scope, source: state.uiState.selectedSource, updateState: state.update)
    seedOnFirstProgress()
    try observeAppState()
    services.coldStart.startCapture(scope: scope, uiStates: state.states)
    let refresh: ReaderProgressRefresh = { [weak state, weak services] in
      guard let state, let services, !state.scope.isCancelled else { return }
      AppOwnerSync(services: services, state: state).refresh()
    }
    scope.launch { [states = state.states] in
      try await refreshAfterSyncs(states: states, refresh: refresh)
    }
    scope.launch { [initial = services.initial] in try await initial.hydrateAfterInitialState() }
    scope.launch { [pager = services.pager] in
      try Task.checkCancellation()
      try await pager.rebuildGridRootsIfEmpty()
    }
  }

  private func seedOnFirstProgress() {
    let progress = services.sessions.progressByItemIdFlow
    if !progress.value.isEmpty {
      seed()
      return
    }
    scope.launch { @MainActor [self] in
      for try await value in progress where !value.isEmpty {
        try Task.checkCancellation()
        seed()
        return
      }
    }
  }

  private func seed() {
    guard !state.uiState.isSelectedSourceHydrated else { return }
    services.initial.recompute.seedColdStartShelves(scope: scope, publishState: state.publish)
  }

  private func observeAppState() throws {
    let update = state.update
    let provider = state.provider
    let reader = services.reader
    let direction = services.direction.currentPreferences
    state.change { $0.comicReadingDirectionPreferences = direction }
    scope.launch { [controller = services.direction] in
      await controller.observePreferences(updateState: update, alreadyPublished: direction)
    }
    let mode = services.mode.currentPreferences
    state.change { $0.comicReaderModePreferences = mode }
    scope.launch { [controller = services.mode] in
      await controller.observePreferences(updateState: update, alreadyPublished: mode)
    }
    scope.launch(try services.sources.beginStoredSessions(
      scope: scope, stateProvider: provider, updateState: update))
    observe(services.policy.reachabilityFlow.flow, current: services.policy.reachabilityFlow.value) {
      [state, scope, downloads = services.downloads, policy = services.policy] connectivity in
      state.change { $0.sourceConnectivityBySource = connectivity }
      downloads.scheduleQueuedDownloads(scope: scope, canScheduleSource: policy.canScheduleDownload)
    }
    let errors = services.checks.sourceErrorsFlow
    observe(errors, current: errors.value) { errors in
      if !errors.isEmpty { update { $0.withStartupSourceErrors(errors) } }
    }
    reader.observeDirtyProgress(
      scope: scope, catalogItemsProvider: services.catalog.catalogItems, stateProvider: provider,
      onSyncFailures: sync.failures,
      onPendingRemoteSyncSummaryChanged: { [weak state] summary in
        state?.change { $0.pendingRemoteSyncSummary = summary }
      })
    let connections = services.network.beginObservation()
    scope.launch { [sync] in
      try await connections.run { await sync.onNewConnection() }
    }
    services.startupRetry.retryAfterHydration(
      scope: scope, onSyncFailures: sync.failures, onSyncAttempt: reader.recordRemoteSyncAttempt)
    services.catalog.observeCatalog(
      scope: scope, stateProvider: provider, recompute: services.initial.recompute, updateState: update)
    let entries = services.downloads.observeEntries()
    observe(entries, current: entries.currentValue?()) { [state, sync] snapshot in
      state.receive(snapshot, refresh: sync.refreshAvailability)
    }
    let journal = services.journal.observeWriteState()
    observe(journal, current: journal.currentValue?()) { [state] snapshot in
      state.change { $0.journalSnapshot = snapshot }
    }
  }

  // State-backed flows replay on subscription. Skip only a matching first emission,
  // so a change between the synchronous pass and registration is still delivered.
  private func observe<S: AsyncSequence & Sendable>(
    _ flow: S, current: S.Element?, receive: @escaping @MainActor @Sendable (S.Element) -> Void
  ) where S.Element: Equatable & Sendable {
    if let current { receive(current) }
    scope.launch { @MainActor in
      var first = true
      for try await value in flow {
        try Task.checkCancellation()
        if !first || current != value { receive(value) }
        first = false
      }
    }
  }
}
