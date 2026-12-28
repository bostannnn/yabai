import CoreModel
import DataGrimmory
import DataRepository
import FeatureReaderCore

struct GrimmorySyncTokens: Hashable, Sendable {
  let accessToken: String
  let refreshToken: String?
  let session: GrimmorySession?

  func after<T>(_ result: GrimmoryTokenRefreshResult<T>) -> Self {
    Self(
      accessToken: result.accessToken, refreshToken: result.refreshToken,
      session: result.refreshedSession ?? session)
  }

  static func == (lhs: Self, rhs: Self) -> Bool {
    textEquals(lhs.accessToken, rhs.accessToken)
      && lhs.refreshToken.map(textKey) == rhs.refreshToken.map(textKey)
      && lhs.session == rhs.session
  }
  func hash(into hasher: inout Hasher) {
    hasher.combine(textKey(accessToken))
    hasher.combine(refreshToken.map(textKey))
    hasher.combine(session)
  }
}

struct GrimmorySyncUploadsResult: Hashable, Sendable {
  let tokens: GrimmorySyncTokens
  private let result: RemoteServerAddressResult<RemoteCatalogProgressPushResult<GrimmorySession>>
  var activeBaseUrl: String { result.activeBaseUrl }
  var failures: [any Error] { result.value.failures }

  init(tokens: GrimmorySyncTokens, activeBaseUrl: String, failures: [any Error]) {
    self.tokens = tokens
    result = .init(value: .init(session: nil, failures: failures), activeBaseUrl: activeBaseUrl)
  }
}

struct GrimmoryCatalogSyncUploads: Sendable {
  let grimmoryApiFactory: any GrimmoryApiFactory
  let readerSessionStore: (any ReaderSessionStore)?
  let journalRepository: (any JournalRepository)?

  func run(
    request: GrimmoryCatalogSyncRequest, api: any GrimmoryApi, activeBaseUrl: String,
    tokens: GrimmorySyncTokens, entries: [GrimmoryBookCatalogEntry], refresh: Bool, known: ModelStringSet,
    onProgress: @Sendable (GrimmorySyncProgress) -> Void
  ) async throws -> GrimmorySyncUploadsResult {
    // Carry a renewal across stages and across retries on a different address.
    var latest = tokens
    let items = entries.map(\.item)
    do {
      let uploads = try await runWithServerAddressFailover(
        baseUrl: request.baseUrl, backupBaseUrl: request.backupBaseUrl, activeBaseUrl: activeBaseUrl
      ) { selected in
        let server =
          textEquals(selected, activeBaseUrl) ? api : grimmoryApiFactory.create(baseUrl: selected)
        onProgress(GrimmorySyncSteps.uploadingProgress)
        let progress = try await pushDirtyProgress(server, latest, items)
        latest = latest.after(progress)
        onProgress(GrimmorySyncSteps.readingHistory(loaded: 0, total: 0))
        if let pull = try await pullJournal(
          server, latest, entries, changedBooksOnly: refresh, known: known, onProgress: onProgress)
        {
          latest = latest.after(pull)
        }
        onProgress(GrimmorySyncSteps.uploadingJournal)
        let push = try await server.catalogRenewal.run(
          accessToken: latest.accessToken, refreshToken: latest.refreshToken
        ) { token in
          try await pushDirtyGrimmoryJournalEntries(
            api: server, accessToken: token, entries: items,
            journalRepository: journalRepository, itemsAreWholeCatalog: true)
        }
        latest = latest.after(push)
        return progress.value + push.value
      }
      return GrimmorySyncUploadsResult(
        tokens: latest, activeBaseUrl: uploads.activeBaseUrl, failures: uploads.value)
    } catch {
      if isCancellation(error) { throw CancellationError() }
      try Task.checkCancellation()
      return GrimmorySyncUploadsResult(
        tokens: latest, activeBaseUrl: activeBaseUrl, failures: [error])
    }
  }

  private func pushDirtyProgress(
    _ api: any GrimmoryApi, _ tokens: GrimmorySyncTokens, _ items: [ReadableItem]
  )
    async throws -> GrimmoryTokenRefreshResult<[any Error]>
  {
    guard let readerSessionStore else {
      return .init(
        value: [], accessToken: tokens.accessToken, refreshToken: tokens.refreshToken,
        refreshedSession: nil)
    }
    return try await progressTokenRenewal.withValue(api.catalogRenewal) {
      try await pushDirtyGrimmoryProgress(
        api: api, initialAccessToken: tokens.accessToken,
        initialRefreshToken: tokens.refreshToken, items: items, readerSessionStore: readerSessionStore
      )
    }
  }

  private func pullJournal(
    _ api: any GrimmoryApi, _ tokens: GrimmorySyncTokens,
    _ entries: [GrimmoryBookCatalogEntry], changedBooksOnly: Bool, known: ModelStringSet,
    onProgress: @Sendable (GrimmorySyncProgress) -> Void
  ) async throws -> GrimmoryTokenRefreshResult<Void>? {
    do {
      return try await api.catalogRenewal.run(
        accessToken: tokens.accessToken, refreshToken: tokens.refreshToken
      ) { token in
        try await pullGrimmoryJournalCache(
          api: api, accessToken: token, entries: entries,
          journalRepository: journalRepository, changedBooksOnly: changedBooksOnly, knownAtStart: known
        ) { loaded, total in
          onProgress(GrimmorySyncSteps.readingHistory(loaded: loaded, total: total))
        }
      }
    } catch {
      if isCancellation(error) { throw CancellationError() }
      try Task.checkCancellation()
      return nil
    }
  }
}
