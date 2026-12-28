import CoreModel
import DataRepository
import Foundation
import Synchronization
import Testing

@testable import FeatureDownloads

struct RemoteDocumentDownloadRepositoryTest {
  @Test("download invalidates stored document cache entry")
  func download_invalidates_stored_document_cache_entry() async throws {
    let fixture = try RepositoryFixture()
    defer { fixture.remove() }
    let item = fixture.item("download-cache-entry")
    #expect(try await fixture.repository.downloadToLocalStorage(item: item) != nil)
    #expect(fixture.records.invalidated.withLock { $0 } == [item.id])
  }
  @Test("delete invalidates stored document cache entry")
  func delete_invalidates_stored_document_cache_entry() async throws {
    let fixture = try RepositoryFixture()
    defer { fixture.remove() }
    let item = fixture.item("delete-cache-entry")
    _ = try await fixture.repository.downloadToLocalStorage(item: item)
    fixture.records.invalidated.withLock { $0 = [] }
    #expect(try await fixture.repository.deleteStoredDocument(item: item))
    #expect(fixture.records.invalidated.withLock { $0 } == [item.id])
    #expect(fixture.repository.storedDocumentUri(item: item) == nil)
  }
  @Test func added_cacheFileNameWithAndWithoutRemoteFileId() {
    let item = testReadableItem("kavita:item/1")
    #expect(item.remoteDocumentCacheFileName(extension: "cbz") == "kavita_item_1.cbz")
    #expect(
      item.copy { $0.remoteFileId = "file:2" }.remoteDocumentCacheFileName(extension: "epub")
        == "kavita_item_1-file_2.epub")
  }
  @Test func added_prepareThroughProtocolDispatchesOverride() async throws {
    let fixture = try RepositoryFixture()
    defer { fixture.remove() }
    let source: any RemoteItemDownloadDataSource = fixture.repository
    let first = try await source.prepareDocumentForReading(item: fixture.item("a"))
    let second = try await source.prepareDocumentForReading(item: fixture.item("a"))
    #expect(first?.downloadedFromNetwork == true)
    #expect(first?.uri.isFileURL == true)
    #expect(second?.downloadedFromNetwork == false)
    #expect(first?.uri == second?.uri)
  }
  @Test func added_concurrentPreparesDownloadOnce() async throws {
    let gate = TestGate()
    let started = CurrentValueFlow(false)
    let fixture = try RepositoryFixture(beforeWrite: {
      started.set(true)
      try await gate.wait()
    })
    defer { fixture.remove() }
    let a = Task { try await fixture.repository.prepareDocumentForReading(item: fixture.item("a")) }
    try await waitUntil { started.value }
    let b = Task { try await fixture.repository.prepareDocumentForReading(item: fixture.item("a")) }
    gate.open()
    let results = try await [a.value, b.value]
    #expect(fixture.records.downloads.withLock { $0 } == 1)
    #expect(results.compactMap { $0 }.filter(\.downloadedFromNetwork).count == 1)
    #expect(results.compactMap { $0?.uri }.count == 2)
  }
  @Test func differentFileFinishesWhileDuplicateReusesHeldDownload() async throws {
    let started = CurrentValueFlow(false), finished = CurrentValueFlow(false)
    let gate = TestGate()
    let fixture = try RepositoryFixture(beforeWrite: {
      if !started.value {
        started.set(true)
        try await gate.wait()
      }
    })
    defer { fixture.remove() }
    let held = fixture.item("held"), other = fixture.item("independent")
    async let worker = fixture.repository.downloadToLocalStorage(item: held)
    defer { gate.open() }
    try await waitUntil { started.value }
    async let duplicate = fixture.repository.prepareDocumentForReading(item: held)
    async let reader: URL? = {
      let uri = try await fixture.repository.prepareDocumentForReading(item: other)?.uri
      finished.set(true)
      return uri
    }()
    try await waitUntil { finished.value }
    let independentURI = try await reader
    #expect(independentURI != nil)
    #expect(fixture.repository.storedDocumentUri(item: held) == nil)
    gate.open()
    let reused = try await duplicate
    #expect(reused?.downloadedFromNetwork == false)
    let originalURI = try await worker
    #expect(originalURI == reused?.uri)
    #expect(fixture.records.downloads.withLock { $0 } == 2)
  }
  @Test func queueTransfersRunOneAtATimeWhileReaderOpensAnotherBook() async throws {
    let started = CurrentValueFlow(false), opened = CurrentValueFlow(false)
    let gate = TestGate()
    let fixture = try RepositoryFixture(beforeWrite: {
      if !started.value {
        started.set(true)
        try await gate.wait()
      }
    })
    defer { fixture.remove() }
    let first = fixture.item("first"), second = fixture.item("second"), book = fixture.item("reader")
    async let held = fixture.repository.downloadToLocalStorage(item: first)
    defer { gate.open() }
    try await waitUntil { started.value }
    let queued = Task.immediate { try await fixture.repository.downloadToLocalStorage(item: second) }
    defer { queued.cancel() }
    async let reader = {
      let result = try await fixture.repository.prepareDocumentForReading(item: book)
      opened.set(true)
      return result
    }()
    try await waitUntil { opened.value }
    let result = try await reader
    #expect(result?.downloadedFromNetwork == true)
    #expect(fixture.records.downloads.withLock { $0 } == 2)
    gate.open()
    let firstURI = try await held
    #expect(firstURI != nil)
    #expect(try await queued.value != nil)
    #expect(fixture.records.downloads.withLock { $0 } == 3)
    #expect(fixture.records.invalidated.withLock { $0 } == [book.id, first.id, second.id])
  }
  @Test func added_unsupportedItemHasNoFileOrDownload() async throws {
    let fixture = try RepositoryFixture()
    defer { fixture.remove() }
    let item = fixture.item("a").copy { $0.format = .PDF }
    #expect(!fixture.repository.supports(item: item))
    #expect(fixture.repository.storedDocumentUri(item: item) == nil)
    #expect(try await fixture.repository.prepareDocumentForReading(item: item) == nil)
    #expect(try await !fixture.repository.deleteStoredDocument(item: item))
    #expect(fixture.records.downloads.withLock { $0 } == 0)
  }
  @Test func added_zeroByteFileIsNotStored() async throws {
    let fixture = try RepositoryFixture()
    defer { fixture.remove() }
    let item = fixture.item("a")
    let directory = fixture.directory.appendingPathComponent("test-remote-document-downloads")
    try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
    try Data().write(
      to: directory.appendingPathComponent(item.remoteDocumentCacheFileName(extension: "cbz")))
    #expect(fixture.repository.storedDocumentUri(item: item) == nil)
    #expect(try await fixture.repository.storedDocumentItemIds(items: [item]).isEmpty)
    #expect(
      try await fixture.repository.prepareDocumentForReading(item: item)?.downloadedFromNetwork
        == true)
    #expect(try await fixture.repository.storedDocumentItemIds(items: [item, item]) == [item.id])
  }
  @Test func storedBooksAreFoundAmongManyByOneLookAtTheFolder() async throws {
    let fixture = try RepositoryFixture()
    defer { fixture.remove() }
    let items = (0..<2000).map { fixture.item("book-\($0)") }
    #expect(try await fixture.repository.storedDocumentItemIds(items: items).isEmpty)
    let directory = fixture.directory.appendingPathComponent("test-remote-document-downloads")
    try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
    for (index, content) in [(3, "x"), (7, ""), (1999, "x")] {
      try Data(content.utf8).write(to: directory.appendingPathComponent(items[index].remoteDocumentCacheFileName(extension: "cbz")))
    }
    try Data("x".utf8).write(to: directory.appendingPathComponent("of-another-app.tmp"))
    // An empty file is a broken download, not a book.
    #expect(try await fixture.repository.storedDocumentItemIds(items: items) == [items[3].id, items[1999].id])
  }
  @Test func added_missingSessionUsesExactMessage() async throws {
    let fixture = try RepositoryFixture(session: nil)
    defer { fixture.remove() }
    do {
      _ = try await fixture.repository.prepareDocumentForReading(item: fixture.item("a"))
      Issue.record("Expected missing session")
    } catch { #expect((error as? any LocalizedError)?.errorDescription == "Missing test session.") }
  }
  @Test func added_missingRemoteIdUsesLowercaseSourceName() async throws {
    let fixture = try RepositoryFixture()
    defer { fixture.remove() }
    do {
      _ = try await fixture.repository.prepareDocumentForReading(
        item: fixture.item("a").copy { $0.remoteId = nil })
      Issue.record("Expected missing id")
    } catch {
      #expect(
        (error as? any LocalizedError)?.errorDescription == "Unable to resolve kavita item id.")
    }
  }
  @Test func added_closureOwnsParentDirectoryAndDeletionRequiresExistence() async throws {
    let fixture = try RepositoryFixture()
    defer { fixture.remove() }
    #expect(
      !FileManager.default.fileExists(
        atPath: fixture.directory.appendingPathComponent("test-remote-document-downloads").path))
    #expect(try await !fixture.repository.deleteStoredDocument(item: fixture.item("a")))
    _ = try await fixture.repository.getDocumentUri(item: fixture.item("a"))
    #expect(try await fixture.repository.deleteStoredDocument(item: fixture.item("a")))
    #expect(try await !fixture.repository.deleteStoredDocument(item: fixture.item("a")))
  }
}
struct TestDownloadStoredSession: StoredSourceSession {
  let sourceType = SourceType.KAVITA
  let displayName = "Test Kavita", baseUrl = "https://example.test", username = "reader"
  let backupBaseUrl: String? = nil, activeBaseUrl: String? = nil
}
final class TestDownloadSourceSessionStore: SourceSessionStore {
  let sessionFlow: CurrentValueFlow<TestDownloadStoredSession?>
  init(_ session: TestDownloadStoredSession?) { sessionFlow = CurrentValueFlow(session) }
  func save(session: TestDownloadStoredSession) async throws { sessionFlow.set(session) }
  func clear() async throws { sessionFlow.set(nil) }
}
final class RepositoryRecords: Sendable {
  let invalidated = Mutex<[String]>([])
  let downloads = Mutex(0)
}
struct RepositoryFixture: Sendable {
  let directory: URL
  let records = RepositoryRecords()
  let repository: RemoteDocumentDownloadRepository<TestDownloadStoredSession>
  init(
    session: TestDownloadStoredSession? = TestDownloadStoredSession(),
    beforeWrite: @escaping @Sendable () async throws -> Void = {}
  ) throws {
    directory = FileManager.default.temporaryDirectory.appendingPathComponent(
      "yabai-downloads-\(UUID())")
    try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
    let records = self.records
    repository = RemoteDocumentDownloadRepository(
      sourceType: .KAVITA, filesDirectory: directory,
      storageDirectoryName: "test-remote-document-downloads", supportedFormats: [.CBZ],
      sessionStore: TestDownloadSourceSessionStore(session),
      missingSessionMessage: "Missing test session.",
      download: { _, _, id, destination in
        records.downloads.withLock { $0 += 1 }
        try await beforeWrite()
        try FileManager.default.createDirectory(
          at: destination.deletingLastPathComponent(), withIntermediateDirectories: true)
        try Data("downloaded:\(id)".utf8).write(to: destination)
      }, onStoredDocumentChanged: { item in records.invalidated.withLock { $0.append(item.id) } })
  }
  func item(_ id: String) -> ReadableItem {
    ReadableItem(
      id: SourceType.KAVITA.remoteItemId(id), sourceType: .KAVITA,
      libraryId: SourceType.KAVITA.remoteLibraryId("test-library"), remoteId: id,
      title: "Test Comic", format: .CBZ)
  }
  func remove() { try? FileManager.default.removeItem(at: directory) }
}
