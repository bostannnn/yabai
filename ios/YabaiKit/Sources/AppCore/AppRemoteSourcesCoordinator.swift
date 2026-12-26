import CoreCommon
import CoreModel
import FeatureSettings

public enum RemoteSourceLookupError: Error { case missingController(SourceType) }

@MainActor public final class AppRemoteSourcesCoordinator {
  private let controllers: [SourceType: RemoteSourceConnectionController]
  private let order: [SourceType]

  // mapValues retains the injected map's order. Swift dictionaries cannot express it.
  public init(
    sources: KeyValuePairs<SourceType, any RemoteSource>,
    controllerFactory: RemoteSourceConnectionControllerFactory
  ) {
    var keyed: [SourceType: RemoteSourceConnectionController] = [:]
    for (key, source) in sources { keyed[key] = controllerFactory.create(source) }
    controllers = keyed
    order = Array(ModelOrderedSet(sources.map(\.key)))
  }

  private func controller(_ source: SourceType) throws -> RemoteSourceConnectionController {
    guard let controller = controllers[source] else { throw RemoteSourceLookupError.missingController(source) }
    return controller
  }

  public func initialize(updateState: AppUiStateUpdater) {
    for source in order { controllers[source]?.initialize(updateState: updateState) }
  }

  public func onServerDisplayNameChanged(
    source: SourceType, displayName: String, updateState: AppUiStateUpdater
  ) throws {
    try controller(source).form.onDisplayNameChanged(displayName: displayName, updateState: updateState)
  }

  public func onServerBaseUrlChanged(
    source: SourceType, baseUrl: String, updateState: AppUiStateUpdater
  ) throws {
    try controller(source).form.onBaseUrlChanged(baseUrl: baseUrl, updateState: updateState)
  }

  public func onServerBackupBaseUrlChanged(
    source: SourceType, backupBaseUrl: String, updateState: AppUiStateUpdater
  ) throws {
    try controller(source).form.onBackupBaseUrlChanged(backupBaseUrl: backupBaseUrl, updateState: updateState)
  }

  public func onServerUsernameChanged(
    source: SourceType, username: String, updateState: AppUiStateUpdater
  ) throws {
    try controller(source).form.onUsernameChanged(username: username, updateState: updateState)
  }

  public func onServerPasswordChanged(
    source: SourceType, password: String, updateState: AppUiStateUpdater
  ) throws {
    try controller(source).form.onPasswordChanged(password: password, updateState: updateState)
  }

  public func cancelConnect(source: SourceType, updateState: AppUiStateUpdater) throws {
    try controller(source).cancelConnect(updateState: updateState)
  }

  public func connectServer(
    source: SourceType, stateProvider: AppUiStateProvider, updateState: @escaping AppUiStateUpdater,
    scope: TaskScope, completion: @escaping SignInCompletion = { _ in }
  ) throws {
    try controller(source).connect(stateProvider: stateProvider, updateState: updateState, scope: scope,
      completion: completion)
  }

  public func refreshSelectedRemoteLibrary(
    stateProvider: AppUiStateProvider, updateState: @escaping AppUiStateUpdater, scope: TaskScope
  ) {
    controllers[stateProvider().selectedSource]?.refresh(
      stateProvider: stateProvider, updateState: updateState, scope: scope, inPlace: true)
  }

  public func observeStoredSessions(
    scope: TaskScope, stateProvider: @escaping AppUiStateProvider,
    updateState: @escaping AppUiStateUpdater
  ) async throws {
    try await beginStoredSessions(scope: scope, stateProvider: stateProvider, updateState: updateState)()
  }

  func beginStoredSessions(
    scope: TaskScope, stateProvider: @escaping AppUiStateProvider,
    updateState: @escaping AppUiStateUpdater
  ) throws -> @Sendable () async throws -> Void {
    let observations = try order.map {
      try StoredSessionObservation(controller($0)).begin(scope, stateProvider, updateState)
    }
    return { try await Self.collect(observations) }
  }

  private static func collect(_ observations: [@MainActor @Sendable () async throws -> Void]) async throws {
    try await withThrowingTaskGroup(of: Void.self) { group in
      for observe in observations { group.addTask { try await observe() } }
      // Each source collects independently in viewModelScope. A failed library read must
      // not stop other sources from receiving sign-ins and token renewals.
      var failure: (any Error)?
      while let result = await group.nextResult() {
        if case .failure(let error) = result, failure == nil { failure = error }
      }
      try Task.checkCancellation()
      if let failure { throw failure }
    }
    try Task.checkCancellation()
  }

  public func refreshServerLibrary(
    source: SourceType, stateProvider: AppUiStateProvider, updateState: @escaping AppUiStateUpdater,
    scope: TaskScope
  ) throws {
    try controller(source).refresh(stateProvider: stateProvider, updateState: updateState, scope: scope)
  }

  public func fastSyncServerLibrary(
    source: SourceType, stateProvider: AppUiStateProvider, updateState: @escaping AppUiStateUpdater,
    scope: TaskScope, preserveLibraryContext: Bool = false
  ) throws {
    try controller(source).fastRefresh(
      stateProvider: stateProvider, updateState: updateState, scope: scope,
      preserveLibraryContext: preserveLibraryContext)
  }
}
