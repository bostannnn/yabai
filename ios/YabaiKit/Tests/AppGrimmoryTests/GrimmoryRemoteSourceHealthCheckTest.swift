import AppCore
import CoreModel
import DataGrimmory
import Foundation
import Synchronization
import Testing

@testable import AppGrimmory

struct GrimmoryRemoteSourceHealthCheckTest {
  private func store(_ access: String) -> FakeGrimmoryCredentialStore {
    FakeGrimmoryCredentialStore(
      .init(
        displayName: "Grimmory", baseUrl: "https://grimmory", username: "reader",
        accessToken: access, refreshToken: "old-refresh"))
  }

  private func check(_ api: RecordingStartupGrimmoryApi, _ store: FakeGrimmoryCredentialStore)
    async throws
    -> RemoteSourceHealthCheckResult
  {
    try await GrimmoryRemoteSourceHealthCheck(
      grimmoryApiFactory: ClosureGrimmoryApiFactory { _ in api }, grimmoryCredentialStore: store
    ).check()
  }

  @Test("grimmory startup health check refreshes its session without fetching catalogs")
  func grimmoryStartupHealthCheckRefreshesItsSessionWithoutFetchingCatalogs() async throws {
    let api = RecordingStartupGrimmoryApi()
    let store = store("old-access")
    #expect(try await check(api, store) == .online)
    #expect(api.getLibrariesCalls == 0)
    #expect(api.refreshSessionCalls == 1)
    #expect(store.sessionFlow.value?.accessToken == "new-access")
    #expect(store.sessionFlow.value?.refreshToken == "new-refresh")
  }

  @Test func addedNoSessionReturnsNotConfigured() async throws {
    let api = RecordingStartupGrimmoryApi()
    let probe = GrimmoryRemoteSourceHealthCheck(
      grimmoryApiFactory: ClosureGrimmoryApiFactory { _ in api }, grimmoryCredentialStore: FakeGrimmoryCredentialStore(nil))
    guard case .immediate(.notConfigured) = probe.beginCheck() else {
      Issue.record("A missing session must return notConfigured synchronously")
      return
    }
    #expect(try await probe.check() == .notConfigured)
    #expect(api.getLibrariesCalls == 0)
    #expect(api.refreshSessionCalls == 0)
  }
}

private final class RecordingStartupGrimmoryApi: StubGrimmoryApi {
  private let calls = Mutex((libraries: 0, refreshes: 0))
  var getLibrariesCalls: Int { calls.withLock { $0.libraries } }
  var refreshSessionCalls: Int { calls.withLock { $0.refreshes } }
  func getLibraries(accessToken: String) async throws -> [Library] {
    calls.withLock { $0.libraries += 1 }
    throw GrimmoryError("Not used")
  }
  func refreshSession(refreshToken: String) async throws -> GrimmorySession {
    calls.withLock { $0.refreshes += 1 }
    #expect(refreshToken == "old-refresh")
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
}
