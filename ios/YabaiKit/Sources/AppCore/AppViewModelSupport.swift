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

extension Error {
  public func userFacingMessage() -> String {
    let message =
      (self as? any LocalizedError)?.errorDescription
      ?? (self as NSError).userInfo[NSLocalizedDescriptionKey] as? String
    if let message = nonblank(message) { return message }
    let name = String(describing: type(of: self))
    return name.isEmpty ? "unknown error" : name
  }
}

extension Sequence {
  public func associateNotNull<R: Hashable & Sendable>(
    transform: (Element) -> (String, R)?
  ) -> ModelStringMap<R> {
    var result = ModelStringMap<R>()
    for element in self {
      guard let (key, value) = transform(element) else { continue }
      result[key] = value
    }
    return result
  }
}
