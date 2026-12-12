@testable import AppCore
import CoreModel
import DataRepository
import FeatureLibrary
import FeatureLibraryCovers
import Foundation
import Synchronization
import Testing

private struct CoverSession: AddressedSession {
  let sourceType = SourceType.KAVITA
  let displayName = "Test"
  let baseUrl = "https://primary.example"
  let backupBaseUrl: String? = "https://backup.example"
  var activeBaseUrl: String? = nil
  let username = "reader"
  func withActiveBaseUrl(_ activeBaseUrl: String) -> Self {
    var copy = self
    copy.activeBaseUrl = activeBaseUrl
    return copy
  }
}

private final class CoverSessions: SourceSessionStore {
  let sessionFlow = CurrentValueFlow<CoverSession?>(CoverSession())
  func save(session: CoverSession) async throws { sessionFlow.set(session) }
  func clear() async throws { sessionFlow.set(nil) }
}

private final class CoverDriver: SourceCoverDriver {
  let calls = Mutex<[String]>([])
  let failPrimary = CurrentValueFlow(false)
  let failAll = CurrentValueFlow(false)
  func coverCacheFileName(item: ReadableItem) -> String { "current.cover" }
  func legacyCoverCacheFileNames(item: ReadableItem, session: CoverSession?) -> [String] {
    session == nil ? [] : ["legacy.cover"]
  }
  func downloadCover(api: String, session: CoverSession, item: ReadableItem) async throws -> Data {
    calls.withLock { $0.append(api) }
    #expect(session.activeBaseUrl == api)
    if failAll.value || (failPrimary.value && api == session.baseUrl) { throw URLError(.cannotConnectToHost) }
    return try downloadedCoverBytes()
  }
}

struct SourceCoverRepositoryTest {
  private let dir: CoverDirectory
  private let driver = CoverDriver()
  private let sessions = CoverSessions()
  private let repository: SourceCoverRepository<CoverDriver>
  private let item = coverItem()
  private var original: URL { dir.files.appendingPathComponent("covers/current.cover") }

  init() throws {
    let directory = try CoverDirectory()
    dir = directory
    let store = PersistentRemoteCoverStore(filesDirectory: directory.files, cacheDirectory: directory.cache)
    repository = SourceCoverRepository(sourceType: .KAVITA, storage: .init(storageDirectoryName: "covers"),
      credentialStore: sessions, createApi: { $0 },
      coverCacheResolver: .init(coverStore: store, thumbnailGenerator: LibraryCoverThumbnailGenerator()),
      driver: driver, usesRemoteDisplayFallback: false)
  }

  @Test func addedCachedLegacyHitAfterWarmupDoesNotDownload() async throws {
    let legacy = dir.files.appendingPathComponent("covers/legacy.cover")
    try FileManager.default.createDirectory(at: legacy.deletingLastPathComponent(), withIntermediateDirectories: true)
    try downloadedCoverBytes().write(to: legacy)
    try await repository.warmCacheIndexes()
    #expect(repository.cachedCover(item: item, variant: .Grid)
      == CachedRemoteCover(uri: legacy, isPersistent: true, matchesRequestedVariant: false))
    let uri = try await repository.getCoverUri(item: item, variant: .Grid)
    #expect(uri != nil)
    #expect(repository.cachedCover(item: item, variant: .Grid)?.matchesRequestedVariant == true)
    #expect(driver.calls.withLock { $0.isEmpty })
  }

  @Test func addedMissFetchesPersistsAndClearsOriginalAndThumbnail() async throws {
    #expect(!repository.usesRemoteDisplayFallback)
    #expect(repository.cachedCover(item: item, variant: .Grid) == nil)
    let uri = try #require(try await repository.getCoverUri(item: item, variant: .Grid))
    #expect(try Data(contentsOf: original) == downloadedCoverBytes())
    #expect(repository.cachedCover(item: item, variant: .Grid) == CachedRemoteCover(uri: uri, isPersistent: true))
    try await sessions.clear()
    #expect(try await repository.getCoverUri(item: item, variant: .Grid) == uri)
    #expect(driver.calls.withLock { $0.count } == 1)
    try await repository.clearCachedCovers()
    #expect(repository.cachedCover(item: item, variant: .Grid) == nil)
    #expect(!FileManager.default.fileExists(atPath: original.path))
    #expect(!FileManager.default.fileExists(atPath: uri.path))
  }

  @Test func addedFailoverPersistsBackupAndFailureLeavesNoFile() async throws {
    driver.failAll.set(true)
    await #expect(throws: URLError.self) {
      try await repository.getCoverUri(item: item, variant: .Grid)
    }
    #expect(!FileManager.default.fileExists(atPath: original.path))
    #expect(repository.cachedCover(item: item, variant: .Grid) == nil)
    driver.failAll.set(false)
    driver.failPrimary.set(true)
    #expect(try await repository.getCoverUri(item: item, variant: .Grid) != nil)
    #expect(driver.calls.withLock { $0 } == ["https://primary.example", "https://backup.example",
                                           "https://primary.example", "https://backup.example"])
    #expect(sessions.sessionFlow.value?.activeBaseUrl == "https://backup.example")
  }

  @Test func addedMissingSessionAndWrongSourceNeverDownload() async throws {
    try await sessions.clear()
    let other = item.copy { $0.sourceType = .GRIMMORY }
    #expect(repository.cachedCover(item: other, variant: .Grid) == nil)
    #expect(try await repository.getCoverUri(item: other, variant: .Grid) == nil)
    do {
      _ = try await repository.getCoverUri(item: item, variant: .Grid)
      Issue.record("Missing session should throw")
    } catch {
      #expect(error.userFacingMessage() == "Connect to the active Kavita server before loading remote covers.")
    }
    #expect(driver.calls.withLock { $0.isEmpty })
  }
}
