import AppCore
import DataKavita
import DataRepository

typealias KavitaSyncReady = SourceSyncPreparation<KavitaCatalogSyncRequest, KavitaStoredSession>
  .Ready

extension SourceSessionStore where Session == KavitaStoredSession {
  func saveRenewedTokens(renewed: KavitaSession, runSession: KavitaStoredSession) async throws {
    guard let current = sessionFlow.value,
      current.matchesServerIdentity(
        baseUrl: runSession.baseUrl, backupBaseUrl: runSession.backupBaseUrl,
        username: runSession.username)
    else { return }
    try await save(session: current.withTokens(renewed))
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
    try await persistRemoteSession(
      sessionStore: self, session: request.password == nil ? nil : session,
      fallbackSession: preparation.fallbackSession, displayName: request.displayName,
      baseUrl: request.baseUrl, backupBaseUrl: request.backupBaseUrl,
      activeBaseUrl: activeBaseUrl ?? request.activeBaseUrl, username: request.username,
      toStoredSession: { session, name, url, backup, active, username in
        session.toStoredSession(
          displayName: name, baseUrl: url, backupBaseUrl: backup, activeBaseUrl: active,
          username: username)
      },
      restoreFallbackSession: { saved, name, url, backup, active, username in
        saved.copy {
          $0.displayName = name
          $0.baseUrl = url
          $0.backupBaseUrl = backup
          $0.activeBaseUrl = active
          $0.username = username
        }
      })
  }
}
