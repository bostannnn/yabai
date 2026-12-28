import AppCore
import Foundation
import CoreModel
import DataGrimmory
import DataRepository
import FeatureSettings
import Synchronization
import Testing

@testable import AppGrimmory

struct AppGrimmoryCoordinatorTest {
  private let policy = RemoteSourceConnectivityPolicy()
  private let connection = RemoteSourceConnectionUiState(
    source: .GRIMMORY, displayName: "Grimmory", baseUrl: "https://grimmory.example",
    username: "reader", password: "secret")

  private func coordinator(
    _ syncer: FakeGrimmoryCatalogSyncer,
    _ store: FakeGrimmoryCredentialStore = FakeGrimmoryCredentialStore()
  )
    -> AppGrimmoryCoordinator
  {
    AppGrimmoryCoordinator(
      grimmoryCatalogSyncer: syncer, grimmoryCredentialStore: store,
      remoteSourceConnectivityPolicy: policy)
  }

  private func ready(_ preparation: GrimmorySyncPreparation) throws -> GrimmorySyncReady {
    guard case .ready(let request, let state, let session, let success, let failure) = preparation
    else { throw GrimmoryError("Expected a ready preparation") }
    return GrimmorySyncReady(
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
    let subject = coordinator(.init(failure: GrimmoryError("Sync rejected")))
    let result = try await subject.executeSync(
      preparation: ready(subject.prepareConnect(connection: connection)), clearCoverState: {})
    guard case .failure(let message, _) = result else {
      Issue.record("Expected failure")
      return
    }
    #expect(message == "Unable to connect to Grimmory: Sync rejected")
    #expect(policy.reachabilityFor(.GRIMMORY) == .Online)
  }

  @Test func reconnectSavesEdits() async throws {
    let saved = savedGrimmorySession()
    let store = FakeGrimmoryCredentialStore(saved)
    let subject = coordinator(.init(), store)
    var input = connection
    input.password = ""
    input.displayName = "Renamed"
    input.backupBaseUrl = "https://backup.example"
    let preparation = try ready(subject.prepareConnect(connection: input))
    guard case .success = try await subject.executeConnect(preparation: preparation)
    else { Issue.record("Expected success"); return }
    #expect(store.sessionFlow.value?.displayName == input.displayName)
    #expect(store.sessionFlow.value?.backupBaseUrl == input.backupBaseUrl)
    #expect(store.sessionFlow.value?.refreshToken == saved.refreshToken)
  }

  @Test("executeConnect persists session and returns sync guidance message")
  func executeConnectPersistsSessionAndReturnsSyncGuidanceMessage() async throws {
    let store = FakeGrimmoryCredentialStore()
    let syncer = FakeGrimmoryCatalogSyncer(
      connectionResult: .init(
        libraryCount: 3,
        session: .init(accessToken: "fresh-access-token", refreshToken: "fresh-refresh-token"),
        activeBaseUrl: "https://backup.grimmory.example"))
    let subject = coordinator(syncer, store)
    var input = connection
    input.baseUrl = "https://primary.grimmory.example"
    input.backupBaseUrl = "https://backup.grimmory.example"
    let preparation = try ready(subject.prepareConnect(connection: input))
    let result = try await subject.executeConnect(preparation: preparation)
    guard case .success(let count, _, let state) = result else {
      Issue.record("Expected success")
      return
    }
    #expect(count == 3)
    #expect(state.message == "Connected to Grimmory. Tap Sync now to get your library.")
    #expect(state.hasStoredSession)
    #expect(state.password == "")
    #expect(store.sessionFlow.value?.activeBaseUrl == "https://backup.grimmory.example")
    #expect(syncer.lastConnectRequest == preparation.request)
    #expect(syncer.syncCount == 0)
    #expect(syncer.refreshCount == 0)
  }

  @Test("execute connect rethrows cancellation")
  func executeConnectRethrowsCancellation() async throws {
    let store = FakeGrimmoryCredentialStore(nil)
    let subject = coordinator(.init(failure: CancellationError()), store)
    let preparation = try ready(subject.prepareConnect(connection: connection))
    await #expect(throws: CancellationError.self) {
      try await subject.executeConnect(preparation: preparation)
    }
    #expect(store.sessionFlow.value == nil)
  }

  @Test("execute sync rethrows cancellation")
  func executeSyncRethrowsCancellation() async throws {
    let store = FakeGrimmoryCredentialStore(nil)
    let subject = coordinator(.init(failure: CancellationError()), store)
    let preparation = try ready(subject.prepareConnect(connection: connection))
    await #expect(throws: CancellationError.self) {
      try await subject.executeSync(preparation: preparation, clearCoverState: {})
    }
    #expect(store.sessionFlow.value == nil)
  }
}

extension AppGrimmoryCoordinatorTest {
  @Test func syncCannotRestoreOldDetailsAfterSameAccountSignIn() async throws {
    let old = savedGrimmorySession()
    let replacement = old.copy {
      $0.accessToken = "login"; $0.requiredRefreshToken = "login-refresh"
      $0.displayName = "New name"; $0.backupBaseUrl = "https://other.example"
    }
    let store = FakeGrimmoryCredentialStore(old)
    let subject = coordinator(.init(syncGate: {
      try await store.clear()
      try await store.save(session: replacement)
    }), store)
    let preparation = try ready(subject.prepareRefresh(connection: connection))
    guard case .success = try await subject.executeSync(preparation: preparation, clearCoverState: {})
    else { Issue.record("Expected success"); return }
    #expect(store.sessionFlow.value == replacement)
  }
}
