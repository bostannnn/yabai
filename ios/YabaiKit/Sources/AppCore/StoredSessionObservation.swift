import CoreCommon
import CoreModel
import DataRepository

extension RemoteSourceConnectionController {
  public func observeStoredSession(
    scope: TaskScope, stateProvider: @escaping AppUiStateProvider,
    updateState: @escaping AppUiStateUpdater
  ) async throws {
    let observation = try StoredSessionObservation(self).begin(scope, stateProvider, updateState)
    try await observation()
  }
}

@MainActor struct StoredSessionObservation {
  private let controller: RemoteSourceConnectionController

  init(_ controller: RemoteSourceConnectionController) { self.controller = controller }

  /// Apply the current value for each controller before suspending for any cache read.
  func begin(
    _ scope: TaskScope, _ stateProvider: @escaping AppUiStateProvider,
    _ updateState: @escaping AppUiStateUpdater
  ) throws -> @MainActor @Sendable () async throws -> Void {
    try Task.checkCancellation()
    guard !scope.isCancelled else { throw CancellationError() }
    let initial = controller.sessionFlow.value
    applySession(initial, stateProvider, updateState)
    return { [self] in
      try await collectSessions(initial, scope, stateProvider, updateState)
    }
  }

  private func applySession(
    _ session: (any StoredSourceSession)?, _ stateProvider: AppUiStateProvider,
    _ updateState: AppUiStateUpdater
  ) {
    guard !controller.form.connection(stateProvider()).isConnecting else { return }
    controller.form.update(updateState) {
      $0 = controller.remoteSource.refreshedConnectionState(
        connection: $0.withStoredSession(session: session))
    }
  }

  private func collectSessions(
    _ initial: (any StoredSourceSession)?, _ scope: TaskScope,
    _ stateProvider: @escaping AppUiStateProvider, _ updateState: @escaping AppUiStateUpdater
  ) async throws {
    let changes = AsyncThrowingStream<RemoteSourceSessionFlow.Element, Error>.makeStream(
      bufferingPolicy: .bufferingNewest(1))
    let listener = scope.launch { [sessionFlow = controller.sessionFlow] in
      defer { changes.continuation.finish() }
      do {
        for try await session in sessionFlow {
          try Task.checkCancellation()
          changes.continuation.yield(session)
        }
      } catch {
        changes.continuation.finish(throwing: error)
      }
    }
    var lookup: Task<Void, Error>?
    var first = true
    defer {
      listener.cancel()
      lookup?.cancel()
    }
    do {
      for try await session in changes.stream {
        // collectLatest cancels and joins the old cache read before applying the new sign-in.
        lookup?.cancel()
        _ = await lookup?.result
        try Task.checkCancellation()
        guard !scope.isCancelled else { throw CancellationError() }
        if !first || !sameSession(initial, session) {
          applySession(session, stateProvider, updateState)
        }
        first = false
        guard let session, let lists = controller.libraryLists else { continue }
        lookup = scope.launch { [controller, source = controller.source, form = controller.form] in
          do {
            try Task.checkCancellation()
            let cached = try await lists.libraryCacheStore.getCachedLibraries(
              sourceType: source, baseUrl: session.baseUrl, username: session.username)
            try await MainActor.run {
              try Task.checkCancellation()
              guard !scope.isCancelled else { throw CancellationError() }
              controller.rememberSavedLibraries(cached)
              guard !cached.isEmpty else { return }
              form.update(updateState) {
                if $0.hasStoredSession && textEquals($0.baseUrl, session.baseUrl)
                  && textEquals($0.username, session.username)
                {
                  $0.availableLibraries = cached
                }
              }
            }
          } catch {
            try Task.checkCancellation()
            // A collectLatest action can cancel independently of its collector.
            if isCancellation(error) { throw CancellationError() }
            changes.continuation.finish(throwing: error)
            throw error
          }
        }
      }
      try Task.checkCancellation()
    } catch {
      listener.cancel()
      lookup?.cancel()
      _ = await lookup?.result
      _ = await listener.result
      throw error
    }
  }
}

private func sameSession(_ lhs: (any StoredSourceSession)?, _ rhs: (any StoredSourceSession)?) -> Bool {
  func matches<S: StoredSourceSession>(_ value: S) -> Bool { value == rhs as? S }
  guard let lhs else { return rhs == nil }
  return matches(lhs)
}
