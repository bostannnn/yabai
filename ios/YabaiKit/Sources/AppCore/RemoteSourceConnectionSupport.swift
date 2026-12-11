import CoreModel
import DataRepository
import FeatureSettings
import Foundation

extension RemoteSourceConnectionUiState {
  /// Session renewals must preserve the message and error status of an earlier sync.
  public func withStoredSession(session: (any StoredSourceSession)?) -> Self {
    var result = self
    if let session {
      result.displayName = session.displayName
      result.baseUrl = session.baseUrl
      result.backupBaseUrl = session.backupBaseUrl ?? ""
      result.username = session.username
      result.password = ""
    }
    result.availableLibraries = []
    result.hasStoredSession = session != nil
    result.isSessionKnown = true
    result.activeAction = nil
    result.syncProgressFraction = nil
    result.syncProgressLabel = nil
    return result
  }
}
