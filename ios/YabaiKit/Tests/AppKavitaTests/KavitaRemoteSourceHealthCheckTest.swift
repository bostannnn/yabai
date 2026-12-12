import AppCore
import CoreModel
import DataKavita
import Synchronization
import Testing

@testable import AppKavita

struct KavitaRemoteSourceHealthCheckTest {
  private func store(_ access: String) -> FakeStore {
    FakeStore(
      .init(
        displayName: "Kavita", baseUrl: "https://kavita", username: "reader",
        accessToken: access, refreshToken: "old-refresh", apiKey: "old-api-key"))
  }

  private func check(_ api: RecordingStartupKavitaApi, _ store: FakeStore) async throws
    -> RemoteSourceHealthCheckResult
  {
    try await KavitaRemoteSourceHealthCheck(
      kavitaApiFactory: ClosureKavitaApiFactory { _ in api }, kavitaCredentialStore: store
    ).check()
  }

  @Test("kavita startup health check accepts current access token before refreshing")
  func kavitaStartupHealthCheckAcceptsCurrentAccessTokenBeforeRefreshing() async throws {
    let api = RecordingStartupKavitaApi()
    let store = store("current-access")
    #expect(try await check(api, store) == .online)
    #expect(api.getLibrariesCalls == 1)
    #expect(api.refreshSessionCalls == 0)
    #expect(store.sessionFlow.value?.accessToken == "current-access")
  }

  @Test("kavita startup health check refreshes after rejected access token")
  func kavitaStartupHealthCheckRefreshesAfterRejectedAccessToken() async throws {
    let api = RecordingStartupKavitaApi(unauthorizedLibraryTokens: ["old-access"])
    let store = store("old-access")
    #expect(try await check(api, store) == .online)
    #expect(api.getLibrariesCalls == 1)
    #expect(api.refreshSessionCalls == 1)
    #expect(store.sessionFlow.value?.accessToken == "new-access")
    #expect(store.sessionFlow.value?.refreshToken == "new-refresh")
  }

  @Test func addedNoSessionReturnsNotConfigured() async throws {
    let api = RecordingStartupKavitaApi()
    let probe = KavitaRemoteSourceHealthCheck(
      kavitaApiFactory: ClosureKavitaApiFactory { _ in api }, kavitaCredentialStore: FakeStore(nil))
    guard case .immediate(.notConfigured) = probe.beginCheck() else {
      Issue.record("A missing session must return notConfigured synchronously")
      return
    }
    #expect(try await probe.check() == .notConfigured)
    #expect(api.getLibrariesCalls == 0)
    #expect(api.refreshSessionCalls == 0)
  }
}

private final class RecordingStartupKavitaApi: StubKavitaApi {
  private let unauthorizedLibraryTokens: ModelStringSet
  private let calls = Mutex((libraries: 0, refreshes: 0))
  var getLibrariesCalls: Int { calls.withLock { $0.libraries } }
  var refreshSessionCalls: Int { calls.withLock { $0.refreshes } }

  init(unauthorizedLibraryTokens: ModelStringSet = []) {
    self.unauthorizedLibraryTokens = unauthorizedLibraryTokens
  }

  func getLibraries(accessToken: String) async throws -> [Library] {
    calls.withLock { $0.libraries += 1 }
    if unauthorizedLibraryTokens.contains(accessToken) { throw KavitaUnauthorizedException() }
    return []
  }

  func refreshSession(refreshToken: String, accessToken: String?, apiKey: String?) async throws
    -> KavitaSession
  {
    calls.withLock { $0.refreshes += 1 }
    return KavitaSession(
      accessToken: "new-access", refreshToken: "new-refresh", apiKey: "new-api-key")
  }

  // Kotlin's fake fails every call the probe must not make (`error("Not used")`).
  func getSeries(accessToken: String, apiKey: String?) async throws -> [KavitaSeriesEntry] {
    throw KavitaError("Not used")
  }
  func getSeriesDetail(accessToken: String, series: KavitaSeriesEntry) async throws
    -> [KavitaChapterCatalogEntry]
  { throw KavitaError("Not used") }
  func updateProgress(accessToken: String, progress: KavitaProgressUpdate) async throws {
    throw KavitaError("Not used")
  }
}
