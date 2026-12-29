import AppCore
import CoreModel
import DataGrimmory
import DataRepository
import FeatureReaderCore

public protocol GrimmoryApiFactory: Sendable {
  func create(baseUrl: String) -> any GrimmoryApi
}

public struct ClosureGrimmoryApiFactory: GrimmoryApiFactory {
  private let factory: @Sendable (String) -> any GrimmoryApi
  public init(_ factory: @escaping @Sendable (String) -> any GrimmoryApi) { self.factory = factory }
  public func create(baseUrl: String) -> any GrimmoryApi { factory(baseUrl) }
}

public protocol GrimmoryCatalogSyncer: Sendable {
  func connect(request: GrimmoryCatalogSyncRequest) async throws -> GrimmoryCatalogConnectionResult
  nonisolated(nonsending) func sync(
    request: GrimmoryCatalogSyncRequest, onProgress: (GrimmorySyncProgress) -> Void
  ) async throws -> GrimmoryCatalogSyncResult
  nonisolated(nonsending) func refresh(
    request: GrimmoryCatalogSyncRequest, onProgress: (GrimmorySyncProgress) -> Void
  ) async throws -> GrimmoryCatalogSyncResult
}

extension GrimmoryCatalogSyncer {
  @discardableResult
  public nonisolated(nonsending) func sync(request: GrimmoryCatalogSyncRequest) async throws
    -> GrimmoryCatalogSyncResult
  {
    try await sync(request: request, onProgress: { _ in })
  }

  @discardableResult
  public nonisolated(nonsending) func refresh(request: GrimmoryCatalogSyncRequest) async throws
    -> GrimmoryCatalogSyncResult
  {
    try await refresh(request: request, onProgress: { _ in })
  }

  public nonisolated(nonsending) func refresh(
    request: GrimmoryCatalogSyncRequest, onProgress: (GrimmorySyncProgress) -> Void
  ) async throws -> GrimmoryCatalogSyncResult {
    try await sync(request: request, onProgress: onProgress)
  }
}

public final class GrimmoryCatalogSyncService: GrimmoryCatalogSyncer {
  private let factory: any GrimmoryApiFactory
  private let writer: any RemoteCatalogWriter
  private let nowEpochMillis: @Sendable () -> Int64
  private let progressSyncStore: ReaderSessionProgressStoreAdapter?
  private let syncUploads: GrimmoryCatalogSyncUploads

  public init(
    grimmoryApiFactory: any GrimmoryApiFactory, remoteCatalogWriter: any RemoteCatalogWriter,
    readerSessionStore: (any ReaderSessionStore)? = nil,
    journalRepository: (any JournalRepository)? = nil,
    nowEpochMillis: @escaping @Sendable () -> Int64 = currentEpochMillis
  ) {
    factory = grimmoryApiFactory
    writer = remoteCatalogWriter
    self.nowEpochMillis = nowEpochMillis
    progressSyncStore = readerSessionStore.map(ReaderSessionProgressStoreAdapter.init)
    syncUploads = GrimmoryCatalogSyncUploads(
      grimmoryApiFactory: grimmoryApiFactory,
      readerSessionStore: readerSessionStore, journalRepository: journalRepository)
  }

  public func connect(request: GrimmoryCatalogSyncRequest) async throws
    -> GrimmoryCatalogConnectionResult
  {
    let result = try await runWithServerAddressFailover(
      baseUrl: request.baseUrl, backupBaseUrl: request.backupBaseUrl,
      activeBaseUrl: request.activeBaseUrl
    ) { selected in
      let api = factory.create(baseUrl: selected)
      let tokens = try await signIn(
        api, request, missing: "A Grimmory connection requires a password or saved access token.")
      let libraries = try await api.runWithTokenRefresh(
        initialAccessToken: tokens.accessToken, initialRefreshToken: tokens.refreshToken
      ) { try await api.getLibraries(accessToken: $0) }
      return GrimmoryCatalogConnectionResult(
        libraryCount: libraries.value.count, session: tokens.after(libraries).session)
    }
    return result.value.copy { $0.activeBaseUrl = result.activeBaseUrl }
  }

  private func signIn(
    _ api: any GrimmoryApi, _ request: GrimmoryCatalogSyncRequest, missing: String
  )
    async throws -> GrimmorySyncTokens
  {
    var session: GrimmorySession?
    if let password = nonblank(request.password) {
      session = try await api.login(username: request.username, password: password)
    }
    guard let token = session?.accessToken ?? request.accessToken else {
      throw GrimmoryError(missing)
    }
    return GrimmorySyncTokens(
      accessToken: token, refreshToken: session?.refreshToken ?? request.refreshToken,
      session: session)
  }

  public nonisolated(nonsending) func sync(
    request: GrimmoryCatalogSyncRequest, onProgress: (GrimmorySyncProgress) -> Void
  ) async throws -> GrimmoryCatalogSyncResult {
    try await offCallerThread(request, refresh: false, onProgress: onProgress)
  }

  public nonisolated(nonsending) func refresh(
    request: GrimmoryCatalogSyncRequest, onProgress: (GrimmorySyncProgress) -> Void
  ) async throws -> GrimmoryCatalogSyncResult {
    try await offCallerThread(request, refresh: true, onProgress: onProgress)
  }

  // The caller drains the steps before observing success or failure.
  private nonisolated(nonsending) func offCallerThread(
    _ request: GrimmoryCatalogSyncRequest, refresh: Bool, onProgress: (GrimmorySyncProgress) -> Void
  ) async throws -> GrimmoryCatalogSyncResult {
    let (steps, sink) = AsyncStream<GrimmorySyncProgress>.makeStream()
    async let work = syncCatalog(request, refresh: refresh, sink: sink)
    for await step in steps { onProgress(step) }
    let result = try await work
    try Task.checkCancellation()
    return result
  }

  @concurrent
  private func syncCatalog(
    _ request: GrimmoryCatalogSyncRequest, refresh: Bool,
    sink: AsyncStream<GrimmorySyncProgress>.Continuation
  ) async throws -> GrimmoryCatalogSyncResult {
    defer { sink.finish() }
    try Task.checkCancellation()
    let pull = progressSyncStore?.forRemotePull()
    let report: @Sendable (GrimmorySyncProgress) -> Void = { sink.yield($0) }
    let known = try await syncUploads.journalRepository.itemIdsAtStart(of: .GRIMMORY)
    let fetched = try await runWithServerAddressFailover(
      baseUrl: request.baseUrl, backupBaseUrl: request.backupBaseUrl,
      activeBaseUrl: request.activeBaseUrl
    ) { selected in
      let api = factory.create(baseUrl: selected)
      let tokens = try await signIn(
        api, request, missing: "A Grimmory sync requires a password or saved access token.")
      let fetch = try await api.catalogRenewal.run(
        accessToken: tokens.accessToken, refreshToken: tokens.refreshToken
      ) { token in
        report(GrimmorySyncSteps.connecting)
        let libraries = try await api.getLibraries(accessToken: token)
        report(GrimmorySyncSteps.bookList)
        let entries = try await enrichGrimmoryJournalCatalogMetadata(
          api: api, accessToken: token, entries: api.getAllBookEntries(accessToken: token))
        return RemoteCatalogFetch(libraries: libraries, entries: entries)
      }
      return GrimmoryFetchedCatalog(api: api, fetch: fetch.value, tokens: tokens.after(fetch))
    }
    try Task.checkCancellation()
    // The catalog is committed once. Upload retries below only repeat post-save work.
    let outcome = try await finalizeRemoteCatalogSync(
      sourceType: .GRIMMORY, fetch: fetched.value.fetch, remoteCatalogWriter: writer,
      progressSyncStore: pull, nowEpochMillis: nowEpochMillis(),
      onProgress: { _, fraction in report(GrimmorySyncSteps.saving(fraction)) },
      savingMessage: GrimmorySyncSteps.saving(0).message,
      applyingProgressMessage: GrimmorySyncSteps.saving(1).message,
      itemOf: \.item, progressOf: \.progress, missingRemoteClearsLocal: \.isExplicitUnreadReset,
      remoteClearOverridesLocal: { _ in false }, writeOnlyChanges: true
    ) { _ in RemoteCatalogProgressPushResult<GrimmorySession>(session: nil, failures: []) }
    let uploads = try await syncUploads.run(
      request: request, api: fetched.value.api, activeBaseUrl: fetched.activeBaseUrl,
      tokens: fetched.value.tokens, entries: fetched.value.fetch.entries, refresh: refresh,
      known: known, onProgress: report)
    return GrimmoryCatalogSyncResult(
      libraryCount: outcome.libraryCount, itemCount: outcome.itemCount,
      supportedFormatCounts: outcome.supportedFormatCounts,
      session: uploads.tokens.session, activeBaseUrl: uploads.activeBaseUrl,
      progressPushFailures: uploads.failures,
      hasCatalogChanges: outcome.hasCatalogChanges)
  }
}

// Scope the saved sign-in to this sync, including its child task and address retries.
struct GrimmoryCatalogSession: Sendable {
  @TaskLocal static var current: GrimmoryCatalogSession?
  let store: any GrimmoryCredentialStore
  let initial: GrimmoryStoredSession
}

extension GrimmoryApi {
  var catalogRenewal: TokenRenewal<GrimmorySession> {
    guard let run = GrimmoryCatalogSession.current else { return tokenRenewal }
    return TokenRenewal(
      isUnauthorized: tokenRenewal.isUnauthorized,
      refreshSession: { refresh in
        let saved = try await run.store.update(for: run.initial) { current in
          guard textEquals(current.requiredRefreshToken, refresh) else { return nil }
          return try await current.withTokens(self.refreshSession(refreshToken: refresh))
        }
        guard let saved else { throw GrimmoryUnauthorizedException() }
        return GrimmorySession(accessToken: saved.accessToken, refreshToken: saved.requiredRefreshToken)
      }, tokensOf: tokenRenewal.tokensOf)
  }
}

private struct GrimmoryFetchedCatalog: Sendable {
  let api: any GrimmoryApi
  let fetch: RemoteCatalogFetch<GrimmoryBookCatalogEntry>
  let tokens: GrimmorySyncTokens
}

public struct GrimmoryCatalogSyncRequest: SourceSyncRequest, Hashable, ModelCopying {
  public var displayName: String
  public var baseUrl: String
  public var backupBaseUrl: String?
  public var activeBaseUrl: String?
  public var username: String
  public var password: String?
  public var accessToken: String?
  public var refreshToken: String?

  public init(
    displayName: String, baseUrl: String, backupBaseUrl: String? = nil,
    activeBaseUrl: String? = nil,
    username: String, password: String? = nil, accessToken: String? = nil,
    refreshToken: String? = nil
  ) {
    self.displayName = displayName
    self.baseUrl = baseUrl
    self.backupBaseUrl = backupBaseUrl
    self.activeBaseUrl = activeBaseUrl
    self.username = username
    self.password = password
    self.accessToken = accessToken
    self.refreshToken = refreshToken
  }

  private var fields: [[UInt16]?] {
    [
      displayName, baseUrl, backupBaseUrl, activeBaseUrl, username, password, accessToken,
      refreshToken,
    ]
    .map { $0.map(textKey) }
  }
  public static func == (lhs: Self, rhs: Self) -> Bool {
    lhs.fields == rhs.fields
  }
  public func hash(into hasher: inout Hasher) {
    hasher.combine(fields)
  }
}

public struct GrimmoryCatalogConnectionResult: Hashable, Sendable, ModelCopying {
  public var libraryCount: Int
  public var session: GrimmorySession?
  public var activeBaseUrl: String?

  public init(
    libraryCount: Int, session: GrimmorySession? = nil, activeBaseUrl: String? = nil
  ) {
    self.libraryCount = libraryCount
    self.session = session
    self.activeBaseUrl = activeBaseUrl
  }
  public static func == (lhs: Self, rhs: Self) -> Bool {
    lhs.libraryCount == rhs.libraryCount && lhs.session == rhs.session
      && lhs.activeBaseUrl.map(textKey) == rhs.activeBaseUrl.map(textKey)
  }
  public func hash(into hasher: inout Hasher) {
    hasher.combine(libraryCount)
    hasher.combine(session)
    hasher.combine(activeBaseUrl.map(textKey))
  }
}

public struct GrimmorySyncProgress: Hashable, Sendable, ModelCopying {
  public var message: String
  public var fraction: Float?
  public init(message: String, fraction: Float?) {
    self.message = message
    self.fraction = fraction
  }
  private var identity: SourceSyncProgress {
    SourceSyncProgress(message: message, fraction: fraction)
  }
  public static func == (lhs: Self, rhs: Self) -> Bool { lhs.identity == rhs.identity }
  public func hash(into hasher: inout Hasher) { hasher.combine(identity) }
}

public struct GrimmoryCatalogSyncResult: Hashable, Sendable, ModelCopying {
  public var libraryCount: Int
  public var itemCount: Int
  public var supportedFormatCounts: ModelOrderedMap<FormatType, Int>
  public var activeBaseUrl: String?
  // Retain the repository's error occurrence identity across copies.
  private var push: RemoteCatalogProgressPushResult<GrimmorySession>
  public var session: GrimmorySession? {
    get { push.session }
    set { push.session = newValue }
  }
  public var progressPushFailures: [any Error] {
    get { push.failures }
    set { push.failures = newValue }
  }

  public var hasCatalogChanges: Bool
  public init(
    libraryCount: Int, itemCount: Int, supportedFormatCounts: ModelOrderedMap<FormatType, Int>,
    session: GrimmorySession? = nil, activeBaseUrl: String? = nil,
    progressPushFailures: [any Error] = [], hasCatalogChanges: Bool = true
  ) {
    self.libraryCount = libraryCount
    self.itemCount = itemCount
    self.supportedFormatCounts = supportedFormatCounts
    self.activeBaseUrl = activeBaseUrl
    self.hasCatalogChanges = hasCatalogChanges
    self.push = RemoteCatalogProgressPushResult(session: session, failures: progressPushFailures)
  }
  public static func == (lhs: Self, rhs: Self) -> Bool {
    lhs.libraryCount == rhs.libraryCount && lhs.itemCount == rhs.itemCount
      && lhs.supportedFormatCounts == rhs.supportedFormatCounts && lhs.push == rhs.push
      && lhs.hasCatalogChanges == rhs.hasCatalogChanges
      && lhs.activeBaseUrl.map(textKey) == rhs.activeBaseUrl.map(textKey)
  }
  public func hash(into hasher: inout Hasher) {
    hasher.combine(libraryCount)
    hasher.combine(itemCount)
    hasher.combine(supportedFormatCounts)
    hasher.combine(activeBaseUrl.map(textKey))
    hasher.combine(push)
    hasher.combine(hasCatalogChanges)
  }
}
