import CoreModel
import FeatureSettings

extension AppUiState {
  public func connection(_ source: SourceType) -> RemoteSourceConnectionUiState {
    connections[source] ?? RemoteSourceConnectionUiState(source: source)
  }

  public func withConnection(_ source: SourceType, _ connection: RemoteSourceConnectionUiState) -> Self {
    guard source != .LOCAL else { return self }
    var result = self
    result.connections[source] = connection
    return result
  }

  public func orderedRemoteConnections() -> [RemoteSourceConnectionUiState] {
    SourceType.allCases.filter { $0 != .LOCAL }.map(connection)
  }
}
