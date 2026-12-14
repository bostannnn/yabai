import CoreModel
import DataKavita
import Synchronization

@testable import AppKavita

typealias FakeKavitaCredentialStore = FakeStore

final class FakeKavitaCatalogSyncer: KavitaCatalogSyncer {
  private let connectionResult: KavitaCatalogConnectionResult
  private let result: KavitaCatalogSyncResult
  private let failure: (any Error)?
  private let renewedSession: KavitaSession?
  private let steps: [KavitaSyncProgress]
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
    failure: (any Error)? = nil, renewedSession: KavitaSession? = nil,
    steps: [KavitaSyncProgress] = []
  ) {
    self.connectionResult = connectionResult
    self.result = result
    self.failure = failure
    self.renewedSession = renewedSession
    self.steps = steps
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
    steps.forEach(onProgress)
    try await finish(onSessionRenewed)
    return result
  }

  nonisolated(nonsending) func fastSync(
    request: KavitaCatalogSyncRequest, onProgress: (KavitaSyncProgress) -> Void,
    onSessionRenewed: @escaping @Sendable (KavitaSession) async throws -> Void
  ) async throws -> KavitaCatalogSyncResult {
    fastRequest.withLock { $0 = request }
    steps.forEach(onProgress)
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

func savedKavitaSession() -> KavitaStoredSession {
  KavitaStoredSession(
    displayName: "Kavita", baseUrl: "https://kavita.example", username: "reader",
    accessToken: "saved-access-token", refreshToken: "saved-refresh-token", apiKey: "saved-api-key")
}
