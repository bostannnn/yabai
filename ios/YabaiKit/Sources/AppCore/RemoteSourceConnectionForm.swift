import CoreModel
import FeatureSettings

@MainActor public struct RemoteSourceConnectionForm {
  private let remoteSource: any RemoteSource
  private let source: SourceType

  public init(remoteSource: any RemoteSource) {
    self.remoteSource = remoteSource
    source = remoteSource.sourceType
  }

  public func onDisplayNameChanged(displayName: String, updateState: AppUiStateUpdater) {
    updateInput(updateState) { $0.displayName = displayName }
  }

  public func onBaseUrlChanged(baseUrl: String, updateState: AppUiStateUpdater) {
    updateInput(updateState) {
      $0.baseUrl = baseUrl
      $0.availableLibraries = []
    }
  }

  public func onBackupBaseUrlChanged(backupBaseUrl: String, updateState: AppUiStateUpdater) {
    updateInput(updateState) {
      $0.backupBaseUrl = backupBaseUrl
      $0.availableLibraries = []
    }
  }

  public func onUsernameChanged(username: String, updateState: AppUiStateUpdater) {
    updateInput(updateState) {
      $0.username = username
      $0.availableLibraries = []
    }
  }

  public func onPasswordChanged(password: String, updateState: AppUiStateUpdater) {
    update(updateState) {
      guard !$0.isConnecting || $0.activeAction != .connect else { return }
      $0.password = password
      $0.activeAction = nil
      $0.message = nil
      $0.isError = false
    }
  }

  public func connection(_ state: AppUiState) -> RemoteSourceConnectionUiState {
    state.connection(source)
  }

  public func update(
    _ updateState: AppUiStateUpdater, transform: @escaping (inout RemoteSourceConnectionUiState) -> Void
  ) {
    updateState { state in
      var edited = connection(state)
      transform(&edited)
      return state.withConnection(source, edited)
    }
  }

  private func updateInput(
    _ updateState: AppUiStateUpdater, transform: @escaping (inout RemoteSourceConnectionUiState) -> Void
  ) {
    update(updateState) {
      guard !$0.isConnecting || $0.activeAction != .connect else { return }
      transform(&$0)
      $0.activeAction = nil
      $0.message = nil
      $0.isError = false
      $0 = self.remoteSource.refreshedConnectionState(connection: $0)
    }
  }

  func afterSync(
    state: AppUiState, connection: RemoteSourceConnectionUiState, stayInPlace: Bool
  ) -> AppUiState {
    var next = state
    if !stayInPlace, state.topLevel == .Settings, state.activeReader == nil {
      next.topLevel = .Library
      next.selectedSource = source
      next.selectedItemId = nil
      next.activeReader = nil
      for key in remoteSource.seriesToCloseOnSync { next.selectedSeriesKeys[key] = nil }
    }
    return next.withConnection(source, connection)
  }
}
