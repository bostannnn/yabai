import CoreModel
import YabaiUI

internal func serverConnectionStatus(_ connectivity: SourceConnectivityState) -> SourceHubStatus {
  switch connectivity {
  case .Offline: SourceHubStatus(label: "Offline", tone: .neutral)
  case .Checking: SourceHubStatus(label: "Checking", tone: .neutral)
  default: SourceHubStatus(label: "Connected", tone: .good)
  }
}

internal func serverAccountLine(_ connection: RemoteSourceConnectionUiState) -> String? {
  let parts = [
    nonblank(connection.username),
    nonblank(connection.backupBaseUrl).map { "backup \(settingsHostLabel($0))" },
  ]
  let line = parts.compactMap { $0 }.joined(separator: " · ")
  return line.isEmpty ? nil : line
}
