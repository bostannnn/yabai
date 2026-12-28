import CoreCommon
import CoreModel
import DataRepository
import FeatureDownloads
import FeatureReaderCore
import Observation
import OSLog

public typealias ReaderProgressRefresh = @MainActor @Sendable () -> Void

/// Resolving a stored URI can build or wait for a directory index.
package protocol IndexedReaderStorage: RemoteItemDownloadDataSource {}

/// Only a failed remote open is retained. A downloaded book with a failed
/// background progress pull still opens and uses the existing sync notice.
package struct RemoteReaderIssue: Identifiable, Sendable {
  package let id: Int32
  package let item: ReadableItem
  package let failure: ReaderOpenFailure
  let retained: ReadableItem?
  let mode: ReaderOpenMode
}

@MainActor @Observable final class AppReaderOpening {
  var issue: RemoteReaderIssue?
  @ObservationIgnored weak var downloads: AppRemoteDownloadController?
  private let sync: SyncItemProgressUseCase
  private let access: ReadableAccessResolver
  private let connectivity: RemoteSourceConnectivityPolicy
  private let preparer: RemoteReaderContentPreparer
  private let work: ReaderWorkCoordinator
  private let pending: AppPendingProgressFlushCoordinator
  private let sleep: @Sendable (Int64) async throws -> Void
  private let logger = Logger(subsystem: "com.example.unifiedreader", category: "UnifiedReader")
  @ObservationIgnored private var selection: Int32 = 0

  init(
    sync: SyncItemProgressUseCase, access: ReadableAccessResolver,
    connectivity: RemoteSourceConnectivityPolicy, preparer: RemoteReaderContentPreparer,
    work: ReaderWorkCoordinator, pending: AppPendingProgressFlushCoordinator,
    sleep: @escaping @Sendable (Int64) async throws -> Void
  ) {
    self.sync = sync
    self.access = access
    self.connectivity = connectivity
    self.preparer = preparer
    self.work = work
    self.pending = pending
    self.sleep = sleep
  }

  func invalidateSelection() {
    selection &+= 1
    issue = nil
  }

  func select(
    _ item: ReadableItem, updateState: @escaping AppUiStateUpdater, scope: TaskScope,
    refresh: @escaping ReaderProgressRefresh, report: @escaping PendingSyncFailureReporter,
    retained: ReadableItem?, mode: ReaderOpenMode, skipSync: Bool
  ) -> Task<Void, Error>? {
    invalidateSelection()
    let request = selection
    if item.isSeriesContainer() {
      updateState {
        var state = $0
        state.selectedSeriesKeys = item.remoteId.map { [item.sourceType: $0] } ?? [:]
        state.selectedItemId = nil
        state.activeReader = nil
        state.selectedReaderOpenMode = .Default
        state.selectedReaderItem = nil
        state.readerCompletionState = nil
        return state
      }
      refresh()
      return nil
    }
    let indexed = preparer.usesIndexedStorage(item)
    // Keep an ordinary non-indexed open synchronous, even when another book is being removed.
    if indexed || downloads?.removals.values.contains(where: { $0.contains(item.id) }) == true {
      return scope.launch { @MainActor [self] in
        try Task.checkCancellation()
        if let downloads, !downloads.removals.isEmpty {
          try await downloads.waitForRemovals([item])
          guard selection == request else { return }
        }
        let decision = indexed ? await Self.resolve(access, item) : access.resolve(item: item)
        try Task.checkCancellation()
        guard selection == request else { return }
        try await proceed(decision, item, request, updateState, scope, refresh, report, retained, mode, skipSync)?.value
      }
    }
    return proceed(access.resolve(item: item), item, request, updateState, scope, refresh, report, retained, mode, skipSync)
  }

  @concurrent private static func resolve(_ access: ReadableAccessResolver, _ item: ReadableItem) async
    -> ReadableAccessDecision
  {
    access.resolve(item: item)
  }

  private func proceed(
    _ decision: ReadableAccessDecision, _ item: ReadableItem, _ request: Int32,
    _ updateState: @escaping AppUiStateUpdater, _ scope: TaskScope,
    _ refresh: @escaping ReaderProgressRefresh, _ report: @escaping PendingSyncFailureReporter,
    _ retained: ReadableItem?, _ mode: ReaderOpenMode, _ skipSync: Bool
  ) -> Task<Void, Error>? {
    let hasSync = !skipSync && sync.hasSyncFor(item: item)
    if let retained { pending.retainProgressItem(item: retained) }
    refresh()
    let open: @MainActor @Sendable () -> Void = { [work] in
      work.notifyReaderOpening(itemId: item.id)
      updateState {
        var state = $0
        state.selectedItemId = item.id
        state.activeReader = item.format
        state.selectedReaderOpenMode = mode
        state.selectedReaderItem = retained
        state.readerCompletionState = nil
        return state
      }
    }
    switch decision {
    case .LocalFile: open()
    case .BlockedRemoteUnavailable(let source):
      issue = RemoteReaderIssue(
        id: request, item: item, failure: .ServerUnreachable(source), retained: retained, mode: mode)
    case .DownloadedRemoteFile:
      guard hasSync, connectivity.canAttemptDownloadedProgressSync(item.sourceType) else {
        open()
        return nil
      }
      let pullFirst = item.format == .EPUB || item.format == .PDF
      if !pullFirst { open() }
      guard !scope.isCancelled else { return nil }
      if sync.completesSyncImmediately(item: item) {
        connectivity.recordProgressSyncSuccess(item.sourceType)
        if selection == request { refresh() }
        if pullFirst && selection == request { open() }
        return nil
      }
      return scope.launch { @MainActor [self] in
        try await pullDownloaded(item, request, refresh, report, openAfterPull: pullFirst ? open : nil)
      }
    case .PrepareRemoteFile, .RemoteStream:
      let prepare = decision == .PrepareRemoteFile
      let reportOpen: PendingSyncFailureReporter = { [weak self] failures in
        guard let self, self.selection == request else { return }
        guard let error = failures.first?.throwable,
          let problem = remoteOpenFailure(error, source: item.sourceType)
        else { report(failures); return }
        self.issue = RemoteReaderIssue(
          id: request, item: item, failure: problem, retained: retained, mode: mode)
      }
      if hasSync && scope.isCancelled { return nil }
      if hasSync && sync.completesSyncImmediately(item: item) {
        connectivity.recordProgressSyncSuccess(item.sourceType)
        guard selection == request else { return nil }
        report([])
        refresh()
      } else if hasSync {
        return scope.launch { @MainActor [self] in
          let failures = try await syncBeforeOpen(item)
          for failure in failures {
            logger.warning(
              "Unable to sync progress before opening \(item.id, privacy: .public). \(String(describing: failure.throwable))"
            )
          }
          guard selection == request else { return }
          if let failure = failures.first(where: { isRemoteServerAddressRetryableFailure($0.throwable) }) {
            reportOpen([failure])
            refresh()
            return
          }
          // The file request may still succeed when progress is unavailable.
          // A final authentication failure belongs to the book recovery screen.
          if !prepare || !failures.contains(where: { $0.throwable is RemoteAuthorizationFailure }) {
            report(failures)
          }
          refresh()
          guard prepare else {
            open()
            return
          }
          if let data = beginPreparation(item, request, refresh, reportOpen, open) {
            let result = try await preparer.prepare(item, using: data)
            try Task.checkCancellation()
            finishPreparation(result, request, refresh, reportOpen, open)
          }
        }
      }
      guard prepare else {
        open()
        return nil
      }
      guard !scope.isCancelled, let data = beginPreparation(item, request, refresh, reportOpen, open)
      else { return nil }
      return scope.launch { @MainActor [self] in
        let result = try await preparer.prepare(item, using: data)
        try Task.checkCancellation()
        finishPreparation(result, request, refresh, reportOpen, open)
      }
    }
    return nil
  }

  private func unavailable(_ source: SourceType) -> SourceProgressSyncFailure {
    .init(sourceType: source, throwable: RemoteSourceUnavailableException(sourceType: source))
  }

  // Check again after refresh. A stored, unsupported or blocked file completes on this turn.
  private func beginPreparation(
    _ item: ReadableItem, _ request: Int32, _ refresh: ReaderProgressRefresh,
    _ report: PendingSyncFailureReporter, _ open: () -> Void
  ) -> (any RemoteItemDownloadDataSource)? {
    guard connectivity.canAttemptReaderContent(item.sourceType) else {
      report([unavailable(item.sourceType)])
      return nil
    }
    switch preparer.begin(item) {
    case .finished(let result):
      finishPreparation(result, request, refresh, report, open)
      return nil
    case .pending(let data): return data
    }
  }

  private func finishPreparation(
    _ result: RemoteReaderContentPreparationResult, _ request: Int32, _ refresh: ReaderProgressRefresh,
    _ report: PendingSyncFailureReporter, _ open: () -> Void
  ) {
    switch result {
    case .Ready:
      refresh()
      if selection == request { open() }
    case .Failure(let failure):
      if selection == request { report([failure]) }
    }
  }

  private func pullDownloaded(
    _ item: ReadableItem, _ request: Int32, _ refresh: ReaderProgressRefresh,
    _ report: PendingSyncFailureReporter, openAfterPull: (@MainActor @Sendable () -> Void)?
  ) async throws {
    // Exiting the task group waits for the cancelled child. Open inside the group so
    // a slow transport cleanup cannot extend the two-second wait for a local copy.
    try await withThrowingTaskGroup(of: [SourceProgressSyncFailure]?.self) { group in
      group.addTask { [self] in try await syncBeforeOpen(item) }
      group.addTask { [sleep] in
        try await sleep(2_000)
        return nil
      }
      guard let result = try await group.next() else { return }
      group.cancelAll()
      try Task.checkCancellation()
      guard selection == request else { return }
      if let result {
        if let failure = result.first {
          if !isRemoteServerAddressRetryableFailure(failure.throwable) { report([failure]) }
        } else {
          refresh()
        }
      }
      try Task.checkCancellation()
      if selection == request { openAfterPull?() }
    }
  }

  private func syncBeforeOpen(_ item: ReadableItem) async throws -> [SourceProgressSyncFailure] {
    try Task.checkCancellation()
    let result = try await sync(item: item)
    try Task.checkCancellation()
    switch result {
    case .success:
      connectivity.recordProgressSyncSuccess(item.sourceType)
      return []
    case .failure(let error):
      if isCancellation(error) { throw CancellationError() }
      if isRemoteServerAddressRetryableFailure(error) {
        logger.warning(
          "Unable to reach \(item.sourceType.rawValue, privacy: .public) before opening \(item.id, privacy: .public). \(String(describing: error))"
        )
      }
      connectivity.recordProgressSyncFailure(item.sourceType, throwable: error)
      return [.init(sourceType: item.sourceType, throwable: error)]
    }
  }
}

func remoteOpenFailure(_ error: any Error, source: SourceType) -> ReaderOpenFailure? {
  guard source != .LOCAL, !isCancellation(error) else { return nil }
  if error is RemoteAuthorizationFailure { return .ServerNotConnected(source) }
  if error is RemoteSourceUnavailableException || isRemoteServerAddressRetryableFailure(error) {
    return .ServerUnreachable(source)
  }
  return nil
}
