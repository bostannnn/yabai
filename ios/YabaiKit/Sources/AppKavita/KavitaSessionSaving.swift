import AppCore
import CoreModel
import DataKavita
import DataRepository
import Synchronization

extension KavitaStoredSession: MutableActiveAddress {}

typealias KavitaSyncReady = SourceSyncPreparation<KavitaCatalogSyncRequest, KavitaStoredSession>
  .Ready

extension SourceSessionStore where Session == KavitaStoredSession {
  func saveRenewedTokens(renewed: KavitaSession, runSession: KavitaStoredSession) async throws {
    let expected = storedSnapshot(for: runSession)
    try await commit(expected.withTokens(renewed), replacing: expected, rotated: true)
  }
}

extension KavitaCredentialStore {
  func renewedTokensSaver(preparation: KavitaSyncReady)
    -> @Sendable (KavitaSession) async throws -> Void
  {
    guard preparation.request.password == nil, let saved = preparation.fallbackSession else {
      return { _ in }
    }
    let expected = Mutex(saved)
    return { renewed in
      let previous = expected.withLock { $0 }
      let next = previous.withTokens(renewed)
      if let saved = try await self.commit(next, replacing: previous, rotated: true) {
        expected.withLock { $0 = saved }
      }
    }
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
      let expected = afterRenewal(saved)
      try await commit(expected.copy {
        $0.displayName = request.displayName
        $0.baseUrl = request.baseUrl
        $0.backupBaseUrl = request.backupBaseUrl
        if expected.activeBaseUrl.map(textKey) == saved.activeBaseUrl.map(textKey) {
          $0.activeBaseUrl = active
        }
        $0.username = request.username
      }, replacing: expected)
    }
  }
}
