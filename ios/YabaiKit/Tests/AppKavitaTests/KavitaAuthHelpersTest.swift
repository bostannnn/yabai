import CoreModel
import DataKavita
import DataRepository
import Foundation
import Synchronization
import Testing

@testable import AppKavita

struct KavitaAuthHelpersTest {
  @Test("stored session request runner retries with refreshed api key")
  func storedSessionRequestRunnerRetriesWithRefreshedApiKey() async throws {
    let initial = storedSession(accessToken: "stale-access-token").copy {
      $0.apiKey = "stale-api-key"
    }
    let store = FakeStore(initial)
    let api = FakeApi(
      refreshedSession: KavitaSession(
        accessToken: "fresh-access-token", refreshToken: "fresh-refresh-token",
        apiKey: "fresh-api-key"))
    let runner = KavitaStoredSessionRequestRunner(credentialStore: store)
    let result = try await runner.run(api: api, session: initial) { accessToken, apiKey in
      api.pageRequests.withLock { $0.append([accessToken, apiKey]) }
      if accessToken == "stale-access-token" { throw KavitaUnauthorizedException() }
      return apiKey
    }
    #expect(result == "fresh-api-key")
    let requests = api.pageRequests.withLock { $0 }
    #expect(
      requests == [
        ["stale-access-token", "stale-api-key"], ["fresh-access-token", "fresh-api-key"],
      ])
    #expect(store.sessionFlow.value?.accessToken == "fresh-access-token")
    #expect(store.sessionFlow.value?.apiKey == "fresh-api-key")
  }

  @Test("stored session runner signs in with the api key when the refresh token is turned down")
  func storedSessionRunnerSignsInWithTheApiKeyWhenTheRefreshTokenIsTurnedDown() async throws {
    let initial = storedSession(accessToken: "expired-access-token")
    let store = FakeStore(initial)
    let api = FakeApi(
      refreshedSession: nil,
      keySession: KavitaSession(
        accessToken: "key-access-token", refreshToken: "key-refresh-token", apiKey: "api-key"))
    let runner = KavitaStoredSessionRequestRunner(credentialStore: store)
    let result = try await runner.run(api: api, session: initial) { token, _ in
      if token == "expired-access-token" { throw KavitaUnauthorizedException() }
      return token
    }
    #expect(result == "key-access-token")
    #expect(api.apiKeyLogins == ["api-key"])
    #expect(store.sessionFlow.value?.refreshToken == "key-refresh-token")
  }

  @Test("stored session runner renews a token past half its life before the request")
  func storedSessionRunnerRenewsATokenPastHalfItsLifeBeforeTheRequest() async throws {
    let now: Int64 = 10_000_000_000
    let aging = testJwt(
      issuedAtEpochSeconds: now / 1000 - 2 * 86_400, expiresAtEpochSeconds: now / 1000 + 86_400)
    let initial = storedSession(accessToken: aging)
    let store = FakeStore(initial)
    let api = FakeApi(
      refreshedSession: KavitaSession(
        accessToken: "fresh-access-token", refreshToken: "fresh-refresh-token", apiKey: nil))
    let runner = KavitaStoredSessionRequestRunner(credentialStore: store, nowEpochMillis: { now })
    let result = try await runner.run(api: api, session: initial) { token, _ in token }
    #expect(result == "fresh-access-token")
    #expect(api.refreshCount == 1)
    #expect(store.sessionFlow.value?.accessToken == "fresh-access-token")
    #expect(store.sessionFlow.value?.apiKey == "api-key")
  }

  @Test("early renewal that fails keeps the token and waits before trying again")
  func earlyRenewalThatFailsKeepsTheTokenAndWaitsBeforeTryingAgain() async throws {
    let now = Mutex<Int64>(10_000_000_000)
    let seconds = now.withLock { $0 / 1000 }
    let aging = testJwt(
      issuedAtEpochSeconds: seconds - 2 * 86_400, expiresAtEpochSeconds: seconds + 86_400)
    let initial = storedSession(accessToken: aging)
    let store = FakeStore(initial)
    let api = FakeApi(refreshedSession: nil, refreshFailure: KavitaError("Server error"))
    let runner = KavitaStoredSessionRequestRunner(
      credentialStore: store, nowEpochMillis: { now.withLock { $0 } })
    let first = try await runner.run(api: api, session: initial) { token, _ in token }
    now.withLock { $0 += 10 * 60 * 1000 }
    let second = try await runner.run(api: api, session: initial) { token, _ in token }
    now.withLock { $0 += 60 * 60 * 1000 }
    _ = try await runner.run(api: api, session: initial) { token, _ in token }
    #expect(first == aging)
    #expect(second == aging)
    #expect(api.refreshCount == 2)
    #expect(store.sessionFlow.value?.accessToken == aging)
  }
}

func storedSession(accessToken: String) -> KavitaStoredSession {
  KavitaStoredSession(
    displayName: "Kavita", baseUrl: "https://kavita.example", username: "reader",
    accessToken: accessToken, refreshToken: "refresh-token", apiKey: "api-key")
}

final class FakeStore: KavitaCredentialStore {
  let sessionFlow: CurrentValueFlow<KavitaStoredSession?>
  private let writes = Mutex(0)
  var saveCount: Int { writes.withLock { $0 } }
  init(_ initial: KavitaStoredSession?) { sessionFlow = CurrentValueFlow(initial) }
  func save(session: KavitaStoredSession) async throws {
    writes.withLock { $0 += 1 }
    sessionFlow.set(session)
  }
  func clear() async throws { sessionFlow.set(nil) }
}

final class FakeApi: StubKavitaApi {
  private let refreshedSession: KavitaSession?
  private let refreshFailure: (any Error)?
  private let keySession: KavitaSession?
  let pageRequests = Mutex<[[String?]]>([])
  private let logins = Mutex<[String]>([])
  private let refreshes = Mutex(0)
  var refreshCount: Int { refreshes.withLock { $0 } }
  var apiKeyLogins: [String] { logins.withLock { $0 } }

  init(
    refreshedSession: KavitaSession?, refreshFailure: (any Error)? = nil,
    keySession: KavitaSession? = nil
  ) {
    self.refreshedSession = refreshedSession
    self.refreshFailure = refreshFailure
    self.keySession = keySession
  }
  func refreshSession(refreshToken: String, accessToken: String?, apiKey: String?) async throws
    -> KavitaSession
  {
    refreshes.withLock { $0 += 1 }
    if let refreshFailure { throw refreshFailure }
    guard let refreshedSession else {
      throw KavitaUnauthorizedException(KAVITA_REFRESH_TOKEN_REJECTED_MESSAGE)
    }
    return refreshedSession
  }
  func loginWithApiKey(apiKey: String) async throws -> KavitaSession {
    logins.withLock { $0.append(apiKey) }
    guard let keySession else { throw KavitaUnauthorizedException(KAVITA_API_KEY_REJECTED_MESSAGE) }
    return keySession
  }
}

// Common unused requirements of the three Kotlin API fakes.
protocol StubKavitaApi: KavitaApi {}
extension StubKavitaApi {
  func login(username: String, password: String) async throws -> KavitaSession {
    throw KavitaError("Not needed in test.")
  }
  func refreshSession(refreshToken: String, accessToken: String?, apiKey: String?) async throws
    -> KavitaSession
  { throw KavitaError("Not needed in test.") }
  func getLibraries(accessToken: String) async throws -> [Library] { [] }
  func getSeries(accessToken: String, apiKey: String?) async throws -> [KavitaSeriesEntry] { [] }
  func getSeriesDetail(accessToken: String, series: KavitaSeriesEntry) async throws
    -> [KavitaChapterCatalogEntry]
  { [] }
  func getProgress(accessToken: String, chapterId: String) async throws -> KavitaProgressDto {
    throw KavitaError("Not needed in test.")
  }
  func getChapterInfo(accessToken: String, chapterId: String, includeDimensions: Bool) async throws
    -> KavitaChapterInfoDto
  { throw KavitaError("Not needed in test.") }
  func updateProgress(accessToken: String, progress: KavitaProgressUpdate) async throws {}
  func downloadPageImage(accessToken: String, chapterId: String, pageIndex: Int, apiKey: String?)
    async throws -> Data
  { throw KavitaError("Not needed in test.") }
  func downloadPageThumbnail(
    accessToken: String, chapterId: String, pageNumber: Int, apiKey: String?
  ) async throws -> Data { throw KavitaError("Not needed in test.") }
  func downloadCover(accessToken: String, coverUrl: String, apiKey: String?) async throws -> Data {
    throw KavitaError("Not needed in test.")
  }
  func downloadChapter(accessToken: String, chapterId: String, apiKey: String?, destination: URL)
    async throws
  { throw KavitaError("Not needed in test.") }
}
