import AppCore
import Foundation
import CoreModel
import DataKavita
import DataRepository
import FeatureSettings
import Synchronization
import Testing

@testable import AppKavita

struct AppKavitaCoordinatorTest {
  private let policy = RemoteSourceConnectivityPolicy()
  private let connection = RemoteSourceConnectionUiState(
    source: .KAVITA, displayName: "Kavita", baseUrl: "https://kavita.example",
    username: "reader", password: "secret")

  private func coordinator(
    _ syncer: FakeKavitaCatalogSyncer, _ store: FakeKavitaCredentialStore = FakeStore(nil)
  )
    -> AppKavitaCoordinator
  {
    AppKavitaCoordinator(
      kavitaCatalogSyncer: syncer, kavitaCredentialStore: store,
      remoteSourceConnectivityPolicy: policy)
  }

  private func ready(_ preparation: KavitaSyncPreparation) throws -> KavitaSyncReady {
    guard case .ready(let request, let state, let session, let success, let failure) = preparation
    else { throw KavitaError("Expected a ready preparation") }
    return KavitaSyncReady(
      request: request, activeConnection: state, fallbackSession: session,
      successConnectionMessage: success, failurePrefix: failure)
  }

  @Test func carriesTransportFailuresThroughSignInAndSync() async throws {
    for code in [URLError.Code.cannotFindHost, .cannotConnectToHost, .timedOut, .dnsLookupFailed,
                 .notConnectedToInternet, .networkConnectionLost, .secureConnectionFailed, .userAuthenticationRequired] {
      let failure = URLError(code, userInfo: [NSLocalizedDescriptionKey: "Ошибка"])
      let subject = coordinator(.init(failure: failure))
      let preparation = try ready(subject.prepareConnect(connection: connection))
      let transport = code != .secureConnectionFailed && code != .userAuthenticationRequired
      guard case .failure(_, let signIn) = try await subject.executeConnect(preparation: preparation),
            case .failure(_, let sync) = try await subject.executeSync(preparation: preparation, clearCoverState: {})
      else { Issue.record("Expected failure"); return }
      #expect(signIn.unreachable == transport && sync.unreachable == transport)
    }
  }

  @Test("execute sync non-network failure does not mark source unavailable")
  func executeSyncNonNetworkFailureDoesNotMarkSourceUnavailable() async throws {
    let subject = coordinator(.init(failure: KavitaError("Sync rejected")))
    let result = try await subject.executeSync(
      preparation: ready(subject.prepareConnect(connection: connection)), clearCoverState: {})
    guard case .failure(let message, _) = result else {
      Issue.record("Expected failure")
      return
    }
    #expect(message == "Unable to connect to Kavita: Sync rejected")
    #expect(policy.reachabilityFor(.KAVITA) == .Online)
  }

  @Test(arguments: [false, true])
  func reconnectSavesEdits(renew: Bool) async throws {
    let saved = savedKavitaSession()
    let store = FakeStore(saved)
    let pair = KavitaSession(accessToken: "new", refreshToken: "rotated", apiKey: nil)
    let subject = coordinator(.init(renewedSession: renew ? pair : nil), store)
    var input = connection
    input.password = ""
    input.displayName = "Renamed"
    input.backupBaseUrl = "https://backup.example"
    let preparation = try ready(subject.prepareConnect(connection: input))
    guard case .success = try await subject.executeConnect(preparation: preparation)
    else { Issue.record("Expected success"); return }
    #expect(store.sessionFlow.value?.displayName == input.displayName)
    #expect(store.sessionFlow.value?.backupBaseUrl == input.backupBaseUrl)
    #expect(store.sessionFlow.value?.refreshToken == (renew ? pair.refreshToken : saved.refreshToken))
  }

  @Test(arguments: [false, true])
  func renewalKeepsNetworkChange(catalog: Bool) async throws {
    let saved = savedKavitaSession().copy {
      $0.backupBaseUrl = "https://backup.example"
      $0.activeBaseUrl = $0.backupBaseUrl
    }
    let store = FakeStore(saved)
    let subject = coordinator(.init(), store)
    let run = try ready(subject.prepareRefresh(connection: connection))
    let save = store.renewedTokensSaver(preparation: run)
    let pair = KavitaSession(accessToken: "new", refreshToken: "rotated", apiKey: nil)
    try await SourceSessionServerAddressPreference(store: store) { current in
      current.copy { $0.activeBaseUrl = nil }
    }.preferPrimaryAddresses()
    if catalog {
      try await save(pair)
      try await store.saveAfterRun(preparation: run, session: pair, activeBaseUrl: saved.activeBaseUrl)
    } else {
      try await store.saveRenewedTokens(renewed: pair, runSession: saved)
    }
    #expect(store.sessionFlow.value == saved.withTokens(pair).copy { $0.activeBaseUrl = nil })
  }

  @Test func renewalRejectsChangedCredentials() async throws {
    let saved = savedKavitaSession().withActiveBaseUrl("https://kavita.example")
    let replacement = saved.copy {
      $0.activeBaseUrl = nil
      $0.refreshToken = "another-sign-in"
    }
    let store = FakeStore(replacement)
    try await store.saveRenewedTokens(
      renewed: .init(accessToken: "late", refreshToken: "rotated", apiKey: nil), runSession: saved)
    #expect(store.sessionFlow.value == replacement)
  }

  @Test("execute fast sync rearms missing covers when catalog is unchanged")
  func executeFastSyncSkipsCoverResetWhenCatalogIsUnchanged() async throws {
    try await checkCoverReset(changed: false)
  }

  @Test("execute fast sync resets covers when catalog changed")
  func executeFastSyncResetsCoversWhenCatalogChanged() async throws {
    try await checkCoverReset(changed: true)
  }

  private func checkCoverReset(changed: Bool) async throws {
    let subject = coordinator(
      .init(
        result: .init(
          libraryCount: 1, itemCount: 1, supportedFormatCounts: [:],
          catalogChangedItemIds: changed ? ["kavita:item:99"] : [])))
    let resets = Mutex(0)
    let result = try await subject.executeFastSync(
      preparation: ready(subject.prepareConnect(connection: connection)),
      clearCoverState: { resets.withLock { $0 += 1 } })
    guard case .success(_, _, _, _, let hasChanges, _) = result else {
      Issue.record("Expected success")
      return
    }
    #expect(resets.withLock { $0 } == 1)
    #expect(hasChanges == changed)
  }

  @Test("sync on the saved sign-in keeps a pair renewed while it ran")
  func syncOnTheSavedSignInKeepsAPairRenewedWhileItRan() async throws {
    let store = FakeKavitaCredentialStore(savedKavitaSession())
    let subject = coordinator(
      .init(
        result: .init(
          libraryCount: 0, itemCount: 0, supportedFormatCounts: [:],
          activeBaseUrl: "https://kavita.example")), store)
    let preparation = try ready(subject.prepareRefresh(connection: .init(source: .KAVITA)))
    try await store.saveRenewedTokens(
      renewed: .init(accessToken: "covers-access-token", refreshToken: "covers-refresh-token", apiKey: nil),
      runSession: savedKavitaSession())
    let result = try await subject.executeFastSync(preparation: preparation, clearCoverState: {})
    guard case .success = result else {
      Issue.record("Expected success")
      return
    }
    #expect(store.sessionFlow.value?.accessToken == "covers-access-token")
    #expect(store.sessionFlow.value?.refreshToken == "covers-refresh-token")
    #expect(store.sessionFlow.value?.activeBaseUrl == "https://kavita.example")
  }

  @Test("sync that renews and then fails keeps the renewed pair")
  func syncThatRenewsAndThenFailsKeepsTheRenewedPair() async throws {
    let store = FakeKavitaCredentialStore(savedKavitaSession())
    let subject = coordinator(
      .init(
        failure: KavitaError("Server error"),
        renewedSession: .init(
          accessToken: "renewed-access-token", refreshToken: "renewed-refresh-token", apiKey: nil)),
      store)
    let result = try await subject.executeSync(
      preparation: ready(subject.prepareRefresh(connection: .init(source: .KAVITA))),
      clearCoverState: {})
    guard case .failure(let message, _) = result else {
      Issue.record("Expected failure")
      return
    }
    #expect(message == "Unable to sync Kavita: Server error")
    #expect(store.sessionFlow.value?.accessToken == "renewed-access-token")
    #expect(store.sessionFlow.value?.refreshToken == "renewed-refresh-token")
    #expect(store.sessionFlow.value?.apiKey == "saved-api-key")
  }

  @Test("password connect saves its own sign-in, not a renewal of the old one")
  func passwordConnectSavesItsOwnSignInNotARenewalOfTheOldOne() async throws {
    let store = FakeKavitaCredentialStore(savedKavitaSession())
    let subject = coordinator(
      .init(
        connectionResult: .init(
          libraryCount: 0,
          session: .init(
            accessToken: "login-access-token", refreshToken: "login-refresh-token",
            apiKey: "login-api-key"))), store)
    _ = try await subject.executeConnect(
      preparation: ready(subject.prepareConnect(connection: connection)))
    #expect(store.sessionFlow.value?.accessToken == "login-access-token")
    #expect(store.sessionFlow.value?.apiKey == "login-api-key")
  }

  @Test("execute connect rethrows cancellation")
  func executeConnectRethrowsCancellation() async throws {
    let store = FakeKavitaCredentialStore(nil)
    let subject = coordinator(.init(failure: CancellationError()), store)
    let preparation = try ready(subject.prepareConnect(connection: connection))
    await #expect(throws: CancellationError.self) {
      try await subject.executeConnect(preparation: preparation)
    }
    #expect(store.sessionFlow.value == nil)
  }

  @Test("execute sync rethrows cancellation")
  func executeSyncRethrowsCancellation() async throws {
    let store = FakeKavitaCredentialStore(nil)
    let subject = coordinator(.init(failure: CancellationError()), store)
    let preparation = try ready(subject.prepareConnect(connection: connection))
    await #expect(throws: CancellationError.self) {
      try await subject.executeSync(preparation: preparation, clearCoverState: {})
    }
    #expect(store.sessionFlow.value == nil)
  }
}
