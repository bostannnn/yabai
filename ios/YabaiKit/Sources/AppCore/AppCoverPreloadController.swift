import CoreCommon
import CoreModel
import FeatureLibrary
import FeatureSettings
import Foundation

public typealias AppUiStateProvider = @MainActor @Sendable () -> AppUiState
public typealias AppUiStateUpdater = @MainActor @Sendable ((AppUiState) -> AppUiState) -> Void

@MainActor public final class AppCoverPreloadController {
  private struct Job {
    let id: UUID
    let task: Task<Void, any Error>
    var isActive: Bool { !task.isCancelled }
  }
  private let preloader: RemoteCoverPreloader
  private let controller: RemoteCoverController
  private var activeJobs: [SourceType: Job] = [:]
  private var clearJobs: [SourceType: Job] = [:]
  private var activeProgress: [SourceType: RemoteCoverPreloadProgress] = [:]
  private var failedTargets: [SourceType: [RemoteCoverPreloadTarget]] = [:]
  private var cancellingSources = Set<SourceType>()

  public init(remoteCoverPreloader: RemoteCoverPreloader, remoteCoverController: RemoteCoverController) {
    preloader = remoteCoverPreloader
    controller = remoteCoverController
  }

  public func preloadCovers(
    sourceType: SourceType, stateProvider: AppUiStateProvider, updateState: @escaping AppUiStateUpdater,
    scope: TaskScope
  ) throws {
    guard activeJobs[sourceType]?.isActive != true else { return }
    let state = stateProvider()
    let targets = try buildLibraryCoverPreloadTargets(
      libraries: state.libraries, items: state.items, sourceType: sourceType)
    guard !targets.isEmpty else {
      updatePreloadState(updateState, sourceType, .init(message: "No remote covers to preload."))
      return
    }
    startPreload(sourceType, items: targets, retryTargets: nil, updateState: updateState, scope: scope)
  }

  public func retryFailedCovers(
    sourceType: SourceType, stateProvider: AppUiStateProvider, updateState: @escaping AppUiStateUpdater,
    scope: TaskScope
  ) {
    guard let targets = failedTargets[sourceType], !targets.isEmpty else { return }
    startPreload(sourceType, items: [], retryTargets: targets, updateState: updateState, scope: scope)
  }

  public func cancelPreload(sourceType: SourceType, updateState: AppUiStateUpdater) {
    guard let job = activeJobs[sourceType], job.isActive else { return }
    cancellingSources.insert(sourceType)
    job.task.cancel()
    let progress = activeProgress[sourceType]
    let message = progress.map { "Cancelling cover preload at \($0.processedCount) of \($0.totalCount) covers." }
      ?? "Cancelling cover preload..."
    updatePreloadState(updateState, sourceType, .init(
      isRunning: true, progressFraction: progress.map { clamped($0.fraction, 0, 1) },
      message: message, failedItems: pending(sourceType)))
  }

  public func clearCachedCovers(
    sourceType: SourceType, updateState: @escaping AppUiStateUpdater, scope: TaskScope
  ) {
    guard activeJobs[sourceType]?.isActive != true, clearJobs[sourceType]?.isActive != true else { return }
    updatePreloadState(updateState, sourceType, .init(isClearingCache: true, message: "Removing cover cache."))
    guard let reset = controller.beginResetSource(sourceType: sourceType) else {
      didClear(sourceType, updateState)
      return
    }
    let id = UUID()
    let task = scope.launch { @MainActor [self] in
      defer { if clearJobs[sourceType]?.id == id { clearJobs[sourceType] = nil } }
      do {
        try await reset()
        try Task.checkCancellation()
        didClear(sourceType, updateState)
      } catch is CancellationError {
        throw CancellationError()
      } catch {
        try Task.checkCancellation()
        updatePreloadState(updateState, sourceType, .init(
          message: "Unable to remove cover cache: \(error.userFacingMessage())", isError: true,
          failedItems: pending(sourceType)))
      }
    }
    clearJobs[sourceType] = Job(id: id, task: task)
  }

  private func didClear(_ source: SourceType, _ update: AppUiStateUpdater) {
    failedTargets[source] = nil
    updatePreloadState(update, source, .init(message: "Cover cache removed."))
  }

  private func startPreload(
    _ source: SourceType, items: [ReadableItem], retryTargets: [RemoteCoverPreloadTarget]?,
    updateState: @escaping AppUiStateUpdater, scope: TaskScope
  ) {
    guard activeJobs[source]?.isActive != true else { return }
    cancellingSources.remove(source)
    updatePreloadState(updateState, source, .init(
      isRunning: true, progressFraction: 0, progressLabel: "Preparing cover preload...", message: "Preloading covers."))
    activeProgress[source] = nil
    let targets = retryTargets ?? preloader.buildTargets(sourceType: source, items: items)
    let preparation = preloader.prepare(sourceType: source, targets: targets)
    if case let .finished(initial, result) = preparation {
      showProgress(initial, source, updateState)
      didPreload(result, source, updateState)
      activeProgress[source] = nil
      return
    }
    let id = UUID()
    let task = scope.launch { [self] in
      try await run(source, id, preparation, updateState)
    }
    activeJobs[source] = Job(id: id, task: task)
  }

  private func run(
    _ source: SourceType, _ id: UUID, _ preparation: RemoteCoverPreloader.Preparation,
    _ update: @escaping AppUiStateUpdater
  ) async throws {
    defer {
      if activeJobs[source]?.id == id {
        activeJobs[source] = nil
        activeProgress[source] = nil
        cancellingSources.remove(source)
      }
    }
    let progress: @MainActor @Sendable (RemoteCoverPreloadProgress) -> Void = { [self] value in
      guard activeJobs[source]?.id == id, !Task.isCancelled else { return }
      showProgress(value, source, update)
    }
    do {
      let result = try await preloader.run(preparation, onProgress: progress)
      try Task.checkCancellation()
      didPreload(result, source, update)
    } catch is CancellationError {
      // Kotlin runSuspendCatching rethrows before Result.onFailure can see a cancellation.
      throw CancellationError()
    } catch {
      try Task.checkCancellation()
      handleFailure(error, source, update)
    }
  }

  private func showProgress(_ value: RemoteCoverPreloadProgress, _ source: SourceType, _ update: AppUiStateUpdater) {
    activeProgress[source] = value
    updatePreloadState(update, source, .init(
      isRunning: true, progressFraction: clamped(value.fraction, 0, 1),
      progressLabel: value.label, message: "Preloading covers."))
  }

  private func didPreload(_ result: RemoteCoverPreloadResult, _ source: SourceType, _ update: AppUiStateUpdater) {
    failedTargets[source] = result.failures.map { .init(item: $0.item, variant: $0.variant) }
    controller.clearSource(sourceType: source)
    updatePreloadState(update, source, .init(
      progressFraction: 1, message: result.message, isError: result.failedCount > 0,
      failedItems: result.failures.toFailureUiItems(),
      result: result.succeededCount > 0 || result.failedCount > 0 ? .init(
        loaded: result.succeededCount, total: result.totalCount,
        failedTitles: Set(result.failures.map { textKey($0.item.id) }).count) : nil))
  }

  private func handleFailure(_ error: any Error, _ source: SourceType, _ update: AppUiStateUpdater) {
    if error is CancellationError {
      let progress = activeProgress[source]
      let userCancelled = cancellingSources.contains(source)
      updatePreloadState(update, source, .init(
        progressFraction: progress.map { clamped($0.fraction, 0, 1) },
        message: cancellationMessage(progress, userCancelled), isError: !userCancelled,
        failedItems: pending(source)))
    } else {
      updatePreloadState(update, source, .init(
        message: "Unable to preload covers: \(error.userFacingMessage())", isError: true,
        failedItems: pending(source)))
    }
  }

  private func pending(_ source: SourceType) -> [CoverPreloadFailureUiItem] {
    (failedTargets[source] ?? []).toPendingFailureUiItems()
  }

  private func cancellationMessage(_ progress: RemoteCoverPreloadProgress?, _ userCancelled: Bool) -> String {
    let prefix = userCancelled ? "Cover preload cancelled" : "Cover preload stopped unexpectedly"
    guard let progress else { return prefix + "." }
    return "\(prefix) at \(progress.processedCount) of \(progress.totalCount) covers."
  }

  private func updatePreloadState(_ update: AppUiStateUpdater, _ source: SourceType, _ value: CoverPreloadUiState) {
    update { state in
      guard source != .LOCAL else { return state }
      var connection = state.connection(source)
      connection.coverPreload = value
      return state.withConnection(source, connection)
    }
  }
}
