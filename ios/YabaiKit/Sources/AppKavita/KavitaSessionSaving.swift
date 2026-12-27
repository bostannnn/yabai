import AppCore
import DataKavita
import DataRepository

typealias KavitaSyncReady = SourceSyncPreparation<KavitaCatalogSyncRequest, KavitaStoredSession>
  .Ready

extension SourceSessionStore where Session == KavitaStoredSession {
  func saveRenewedTokens(renewed: KavitaSession, runSession: KavitaStoredSession) async throws {
    try await update(for: runSession) { $0.withTokens(renewed) }
  }
}

extension KavitaCredentialStore {
  func renewedTokensSaver(preparation: KavitaSyncReady)
    -> @Sendable (KavitaSession) async throws -> Void
  {
    guard preparation.request.password == nil, let saved = preparation.fallbackSession else {
      return { _ in }
    }
    return { try await self.saveRenewedTokens(renewed: $0, runSession: saved) }
  }

  // A reader or cover request may have replaced the stored pair since this run started.
  func saveAfterRun(preparation: KavitaSyncReady, session: KavitaSession?, activeBaseUrl: String?)
    async throws
  {
    let request = preparation.request
    let active = activeBaseUrl ?? request.activeBaseUrl
    if request.password != nil, let session {
      try await save(session: session.toStoredSession(
        displayName: request.displayName, baseUrl: request.baseUrl, backupBaseUrl: request.backupBaseUrl,
        activeBaseUrl: active, username: request.username))
    } else if let saved = preparation.fallbackSession {
      try await update(for: saved) { current in
        current.copy {
          $0.displayName = request.displayName
          $0.baseUrl = request.baseUrl
          $0.backupBaseUrl = request.backupBaseUrl
          $0.activeBaseUrl = active
          $0.username = request.username
        }
      }
    }
  }
}
