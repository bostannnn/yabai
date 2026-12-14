import CoreModel
import FeatureLibrary
import FeatureSettings

extension AppUiState {
  public func remoteConnection(_ sourceType: SourceType) -> RemoteSourceConnectionUiState? {
    sourceType == .LOCAL ? nil : connection(sourceType)
  }
  public func libraryRefreshTopBarState() -> LibraryRefreshTopBarState {
    guard let server = remoteConnection(selectedSource), server.hasStoredSession else {
      return .init()
    }
    return .init(
      isVisible: true, isEnabled: !server.isConnecting,
      isRefreshing: server.isConnecting && server.activeAction != nil
        && server.activeAction != .connect)
  }
}
