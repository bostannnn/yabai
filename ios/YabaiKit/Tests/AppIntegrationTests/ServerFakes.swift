import AppCore
import AppGrimmory
import AppKavita
import CoreModel
import DataGrimmory
import DataKavita
import DataRepository
import FeatureLibrary
import Foundation
import Synchronization
import Testing

final class FakeKavitaCatalogSyncer: KavitaCatalogSyncer {
  private let connectionResult: KavitaCatalogConnectionResult
  private let result: KavitaCatalogSyncResult
  private let failure: (any Error)?
  private let renewedSession: KavitaSession?
  private let connectRequest = Mutex<KavitaCatalogSyncRequest?>(nil)
  private let syncRequest = Mutex<KavitaCatalogSyncRequest?>(nil)
  private let fastRequest = Mutex<KavitaCatalogSyncRequest?>(nil)
  var lastConnectRequest: KavitaCatalogSyncRequest? { connectRequest.withLock { $0 } }
  var lastSyncRequest: KavitaCatalogSyncRequest? { syncRequest.withLock { $0 } }
  var lastFastSyncRequest: KavitaCatalogSyncRequest? { fastRequest.withLock { $0 } }

  init(
    connectionResult: KavitaCatalogConnectionResult = .init(libraryCount: 0),
    result: KavitaCatalogSyncResult = .init(
      libraryCount: 0, itemCount: 0, supportedFormatCounts: [:]),
    failure: (any Error)? = nil, renewedSession: KavitaSession? = nil
  ) {
    self.connectionResult = connectionResult
    self.result = result
    self.failure = failure
    self.renewedSession = renewedSession
  }

  private func finish(_ onSessionRenewed: @Sendable (KavitaSession) async throws -> Void)
    async throws
  {
    if let renewedSession { try await onSessionRenewed(renewedSession) }
    if let failure { throw failure }
  }

  func connect(
    request: KavitaCatalogSyncRequest,
    onSessionRenewed: @escaping @Sendable (KavitaSession) async throws -> Void
  ) async throws -> KavitaCatalogConnectionResult {
    connectRequest.withLock { $0 = request }
    try await finish(onSessionRenewed)
    return connectionResult
  }

  nonisolated(nonsending) func sync(
    request: KavitaCatalogSyncRequest, onProgress: (KavitaSyncProgress) -> Void,
    onSessionRenewed: @escaping @Sendable (KavitaSession) async throws -> Void
  ) async throws -> KavitaCatalogSyncResult {
    syncRequest.withLock { $0 = request }
    try await finish(onSessionRenewed)
    return result
  }

  nonisolated(nonsending) func fastSync(
    request: KavitaCatalogSyncRequest, onProgress: (KavitaSyncProgress) -> Void,
    onSessionRenewed: @escaping @Sendable (KavitaSession) async throws -> Void
  ) async throws -> KavitaCatalogSyncResult {
    fastRequest.withLock { $0 = request }
    try await finish(onSessionRenewed)
    return result
  }
}

func sampleItem(
  id: String = "sample-item", title: String = "Sample Item", format: FormatType,
  description: String? = nil, isLocalImport: Bool = false
) -> ReadableItem {
  ReadableItem(
    id: id, sourceType: isLocalImport ? .LOCAL : .KAVITA,
    libraryId: isLocalImport ? "local-imports" : SourceType.KAVITA.remoteLibraryId("k-comics"),
    remoteId: isLocalImport ? nil : id, isLocalImport: isLocalImport, title: title, format: format,
    description: description)
}

final class FakeGrimmoryCatalogSyncer: GrimmoryCatalogSyncer {
  private let connectionResult: GrimmoryCatalogConnectionResult
  private let result: GrimmoryCatalogSyncResult
  private let failure: (any Error)?
  private let syncGate: (@Sendable () async throws -> Void)?
  private let connectRequest = Mutex<GrimmoryCatalogSyncRequest?>(nil)
  private let syncRequest = Mutex<GrimmoryCatalogSyncRequest?>(nil)
  private let calls = Mutex((last: GrimmoryCatalogSyncRequest?.none, sync: 0, refresh: 0))
  var lastRequest: GrimmoryCatalogSyncRequest? { calls.withLock { $0.last } }
  var syncCount: Int { calls.withLock { $0.sync } }
  var refreshCount: Int { calls.withLock { $0.refresh } }
  var lastConnectRequest: GrimmoryCatalogSyncRequest? { connectRequest.withLock { $0 } }
  var lastSyncRequest: GrimmoryCatalogSyncRequest? { syncRequest.withLock { $0 } }

  init(
    connectionResult: GrimmoryCatalogConnectionResult = .init(libraryCount: 0),
    result: GrimmoryCatalogSyncResult = .init(
      libraryCount: 0, itemCount: 0, supportedFormatCounts: [:]),
    failure: (any Error)? = nil, syncGate: (@Sendable () async throws -> Void)? = nil
  ) {
    self.connectionResult = connectionResult
    self.result = result
    self.failure = failure
    self.syncGate = syncGate
  }

  func connect(
    request: GrimmoryCatalogSyncRequest
  ) async throws -> GrimmoryCatalogConnectionResult {
    calls.withLock { $0.last = request }
    connectRequest.withLock { $0 = request }
    if let failure { throw failure }
    return connectionResult
  }

  nonisolated(nonsending) func sync(
    request: GrimmoryCatalogSyncRequest, onProgress: (GrimmorySyncProgress) -> Void
  ) async throws -> GrimmoryCatalogSyncResult {
    syncRequest.withLock { $0 = request }
    calls.withLock {
      $0.last = request
      $0.sync += 1
    }
    try await syncGate?()
    if let failure { throw failure }
    return result
  }

  nonisolated(nonsending) func refresh(
    request: GrimmoryCatalogSyncRequest, onProgress: (GrimmorySyncProgress) -> Void
  ) async throws -> GrimmoryCatalogSyncResult {
    calls.withLock {
      $0.last = request
      $0.refresh += 1
    }
    if let failure { throw failure }
    return result
  }
}

final class FakeGrimmoryCredentialStore: GrimmoryCredentialStore {
  let sessionFlow: CurrentValueFlow<GrimmoryStoredSession?>
  init(_ initial: GrimmoryStoredSession? = nil) { sessionFlow = CurrentValueFlow(initial) }
  func save(session: GrimmoryStoredSession) async throws { sessionFlow.set(session) }
  func clear() async throws { sessionFlow.set(nil) }
}

final class FakeKavitaCredentialStore: KavitaCredentialStore {
  let sessionFlow: CurrentValueFlow<KavitaStoredSession?>
  init(_ initial: KavitaStoredSession? = nil) { sessionFlow = CurrentValueFlow(initial) }
  func save(session: KavitaStoredSession) async throws { sessionFlow.set(session) }
  func clear() async throws { sessionFlow.set(nil) }
}

final class RecordingStartupKavitaApi: KavitaApi {
  func login(username: String, password: String) async throws -> KavitaSession {
    throw KavitaError("Not used")
  }
  func refreshSession(refreshToken: String, accessToken: String?, apiKey: String?) async throws
    -> KavitaSession
  {
    calls.withLock { $0.refreshes += 1 }
    return .init(accessToken: "new-access", refreshToken: "new-refresh", apiKey: "new-api-key")
  }
  private let calls = Mutex((libraries: 0, refreshes: 0))
  var getLibrariesCalls: Int { calls.withLock { $0.libraries } }
  var refreshSessionCalls: Int { calls.withLock { $0.refreshes } }
  func getLibraries(accessToken: String) async throws -> [Library] {
    calls.withLock { $0.libraries += 1 }
    return []
  }
  func getSeries(accessToken: String, apiKey: String?) async throws -> [KavitaSeriesEntry] { throw KavitaError("Not used") }
  func getSeriesDetail(accessToken: String, series: KavitaSeriesEntry) async throws
    -> [KavitaChapterCatalogEntry]
  { throw KavitaError("Not used") }
  func getProgress(accessToken: String, chapterId: String) async throws -> KavitaProgressDto {
    throw KavitaError("Not used")
  }
  func getChapterInfo(accessToken: String, chapterId: String, includeDimensions: Bool) async throws
    -> KavitaChapterInfoDto
  { throw KavitaError("Not used") }
  func updateProgress(accessToken: String, progress: KavitaProgressUpdate) async throws { throw KavitaError("Not used") }
  func downloadPageImage(accessToken: String, chapterId: String, pageIndex: Int, apiKey: String?)
    async throws -> Data
  { throw KavitaError("Not used") }
  func downloadPageThumbnail(
    accessToken: String, chapterId: String, pageNumber: Int, apiKey: String?
  ) async throws -> Data { throw KavitaError("Not used") }
  func downloadCover(accessToken: String, coverUrl: String, apiKey: String?) async throws -> Data {
    throw KavitaError("Not used")
  }
  func downloadChapter(accessToken: String, chapterId: String, apiKey: String?, destination: URL)
    async throws
  { throw KavitaError("Not used") }
}

final class RecordingStartupGrimmoryApi: GrimmoryApi {
  func login(username: String, password: String) async throws -> GrimmorySession {
    throw GrimmoryError("Not used")
  }
  private let calls = Mutex((libraries: 0, refreshes: 0))
  var getLibrariesCalls: Int { calls.withLock { $0.libraries } }
  var refreshSessionCalls: Int { calls.withLock { $0.refreshes } }
  func getLibraries(accessToken: String) async throws -> [Library] {
    calls.withLock { $0.libraries += 1 }
    return []
  }
  func refreshSession(refreshToken: String) async throws -> GrimmorySession {
    calls.withLock { $0.refreshes += 1 }
    return .init(accessToken: "new-access", refreshToken: "new-refresh")
  }
  func getBookEntries(accessToken: String, libraryId: String) async throws
    -> [GrimmoryBookCatalogEntry]
  {
    throw GrimmoryError("Not used")
  }
  func getAllBookEntries(accessToken: String) async throws -> [GrimmoryBookCatalogEntry] {
    throw GrimmoryError("Not used")
  }
  func getBookEntry(accessToken: String, bookId: String) async throws -> GrimmoryBookCatalogEntry? {
    throw GrimmoryError("Not used")
  }
  func updateEpubProgress(accessToken: String, progress: GrimmoryEpubProgressUpdate) async throws {
    throw GrimmoryError("Not used")
  }
  func updateProgress(accessToken: String, progress: GrimmoryProgressUpdate) async throws {
    throw GrimmoryError("Not used")
  }
  func downloadBookContent(accessToken: String, bookId: String, destination: URL, bookType: String?)
    async throws
  {
    throw GrimmoryError("Not used")
  }
  func downloadBookCover(accessToken: String, bookId: String, coverUrl: String?) async throws
    -> Data
  {
    throw GrimmoryError("Not used")
  }
  func getBooks(accessToken: String, libraryId: String) async throws -> [ReadableItem] {
    throw GrimmoryError("Not used")
  }
  func bookContentUrl(bookId: String, bookType: String?) -> String {
    Issue.record("Not used")
    return ""
  }
  func bookCoverUrl(bookId: String) -> String {
    Issue.record("Not used")
    return ""
  }
}

private final class CoverState: Sendable {
  private let cover: Mutex<CachedRemoteCover?>
  private let clears = Mutex(0)
  init(_ uri: URL?, _ persistent: Bool) {
    cover = Mutex(uri.map { .init(uri: $0, isPersistent: persistent) })
  }
  var cached: CachedRemoteCover? { cover.withLock { $0 } }
  var clearCount: Int { clears.withLock { $0 } }
  func load() -> URL? {
    cover.withLock { value in
      if let uri = value?.uri { value = .init(uri: uri, isPersistent: true) }
      return value?.uri
    }
  }
  func clear() {
    clears.withLock { $0 += 1 }
    cover.withLock { $0 = nil }
  }
}

struct FakeKavitaCoverRepository: KavitaCoverDataSource {
  let sourceType = SourceType.KAVITA
  private let state: CoverState
  init(coverUri: URL? = nil, isPersistent: Bool = true) { state = CoverState(coverUri, isPersistent) }
  var clearCachedCoversCalls: Int { state.clearCount }
  func indexedCoverURL(item: ReadableItem, variant: LibraryCoverImageVariant) -> URL? { state.cached?.uri }
  func cachedCover(item: ReadableItem, variant: LibraryCoverImageVariant) -> CachedRemoteCover? { state.cached }
  func getCoverUri(item: ReadableItem, variant: LibraryCoverImageVariant) async throws -> URL? { state.load() }
  func clearCachedCovers() async throws { state.clear() }
}

struct FakeGrimmoryCoverRepository: GrimmoryCoverDataSource {
  let sourceType = SourceType.GRIMMORY
  private let state: CoverState
  init(coverUri: URL? = nil, isPersistent: Bool = true) { state = CoverState(coverUri, isPersistent) }
  var clearCachedCoversCalls: Int { state.clearCount }
  func indexedCoverURL(item: ReadableItem, variant: LibraryCoverImageVariant) -> URL? { state.cached?.uri }
  func cachedCover(item: ReadableItem, variant: LibraryCoverImageVariant) -> CachedRemoteCover? { state.cached }
  func getCoverUri(item: ReadableItem, variant: LibraryCoverImageVariant) async throws -> URL? { state.load() }
  func clearCachedCovers() async throws { state.clear() }
}

final class FakeRemoteLibraryCacheStore: RemoteLibraryCacheStore {
  private struct Key: Hashable {
    let source: SourceType
    let address: [UInt16]
    let user: [UInt16]
  }
  private let cache = Mutex<[Key: [Library]]>([:])
  // Distinguish an empty result from a lookup that has not run yet.
  let firstRead = CurrentValueFlow<[Library]?>(nil)
  func getCachedLibraries(sourceType: SourceType, baseUrl: String, username: String) async throws -> [Library] {
    let result = cache.withLock { $0[Key(source: sourceType, address: textKey(baseUrl), user: textKey(username))] ?? [] }
    firstRead.update { if $0 == nil { $0 = result } }
    return result
  }
  func replaceCachedLibraries(
    sourceType: SourceType, baseUrl: String, username: String, libraries: [Library]
  ) async throws {
    cache.withLock { $0[Key(source: sourceType, address: textKey(baseUrl), user: textKey(username))] = libraries }
  }
}

final class FakeAppNetworkConnectivityMonitor: AppNetworkConnectivityMonitor {
  private let nextNetworkId = Mutex<Int64>(1)
  private let state: CurrentValueFlow<AppNetworkState>
  private let processed: CurrentValueFlow<AppNetworkState?>?
  init(initialAvailable: Bool = false, processed: CurrentValueFlow<AppNetworkState?>? = nil) {
    self.processed = processed
    state = .init(.init(isAvailable: initialAvailable, defaultNetworkId: initialAvailable ? 0 : nil))
  }
  var networkStateFlow: ModelFlow<AppNetworkState> {
    guard let processed else { return state.flow }
    return ModelFlow { [state] in
      let events = NetworkEvents(state)
      return AsyncThrowingStream(unfolding: { try await events.next(processed) })
    }
  }

  // The owner asks for another event only after updating its previous network.
  private actor NetworkEvents {
    private var iterator: CurrentValueFlow<AppNetworkState>.AsyncIterator
    private var previous: AppNetworkState?
    init(_ state: CurrentValueFlow<AppNetworkState>) { iterator = state.makeAsyncIterator() }
    func next(_ processed: CurrentValueFlow<AppNetworkState?>) async throws -> AppNetworkState? {
      if let previous { processed.set(previous) }
      var events = iterator
      previous = try await events.next(isolation: self)
      iterator = events
      return previous
    }
  }

  private func next() -> Int64 { nextNetworkId.withLock { value in defer { value += 1 }; return value } }
  func setNetworkAvailable(_ available: Bool) {
    state.update { value in
      let id = available ? value.defaultNetworkId ?? next() : nil
      if !available { _ = next() }
      value = .init(isAvailable: available, defaultNetworkId: id)
    }
  }
  func switchNetwork() { state.set(.init(isAvailable: true, defaultNetworkId: next())) }
}

final class CountingOnlineHealthCheck: RemoteSourceHealthCheck {
  let sourceType: SourceType
  private let count = Mutex(0)
  init(_ sourceType: SourceType) { self.sourceType = sourceType }
  var callCount: Int { count.withLock { $0 } }
  func consumeStartupProbeBudget() -> Bool { false }
  func beginCheck() -> RemoteSourceProbe<RemoteSourceHealthCheckResult> {
    count.withLock { $0 += 1 }
    return .immediate(.online)
  }
}

typealias AlwaysOnlineRemoteSourceHealthCheck = CountingOnlineHealthCheck
