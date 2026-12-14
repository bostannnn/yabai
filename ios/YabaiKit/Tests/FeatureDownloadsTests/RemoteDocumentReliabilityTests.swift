import CoreModel
import DataRepository
import Foundation
import Synchronization
import Testing

@testable import FeatureDownloads

struct RemoteDocumentReliabilityTests {
  private let root = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
  private let item = testReadableItem("book")
  private var directory: URL { root.appendingPathComponent("books") }
  private var file: URL { directory.appendingPathComponent("book.cbz") }
  private var staging: URL { directory.appendingPathComponent("book.cbz.tmp") }
  private let records = RepositoryRecords()

  private func repository(
    online: Bool = true, transfer: @escaping @Sendable (URL) async throws -> Void
  ) -> RemoteDocumentDownloadRepository<TestDownloadStoredSession> {
    RemoteDocumentDownloadRepository(
      sourceType: .KAVITA, filesDirectory: root, storageDirectoryName: "books",
      supportedFormats: [.CBZ],
      sessionStore: TestDownloadSourceSessionStore(online ? TestDownloadStoredSession() : nil),
      missingSessionMessage: "No session",
      download: { [records] _, _, _, temporary in
        records.downloads.withLock { $0 += 1 }
        try await transfer(temporary)
      },
      onStoredDocumentChanged: { [records] item in
        records.invalidated.withLock { $0.append(item.id) }
      })
  }

  @Test func interruptionNeverPublishesAndRetryReopensOffline() async throws {
    defer { try? FileManager.default.removeItem(at: root) }
    let interrupted = repository { temporary in
      try Data(repeating: 3, count: 8_192).write(to: temporary)
      throw URLError(.networkConnectionLost)
    }
    await #expect(throws: URLError.self) {
      try await interrupted.downloadToLocalStorage(item: item)
    }
    #expect(interrupted.storedDocumentUri(item: item) == nil)
    #expect(!FileManager.default.fileExists(atPath: staging.path))
    #expect(records.invalidated.withLock { $0 }.isEmpty)

    // A previous process may have died before it could clean up.
    try Data(repeating: 0, count: 100).write(to: staging)
    let retry = repository { try Data([1, 2, 3]).write(to: $0) }
    #expect(try await retry.downloadToLocalStorage(item: item) == file)
    let offline = repository(online: false) { _ in Issue.record("Unexpected network read") }
    let reopened = try #require(try await offline.prepareDocumentForReading(item: item))
    #expect(!reopened.downloadedFromNetwork)
    #expect(try Data(contentsOf: reopened.uri) == Data([1, 2, 3]))
    #expect(records.downloads.withLock { $0 } == 2)
    #expect(records.invalidated.withLock { $0 } == [item.id])
  }

  @Test func cancellationAfterFinalByteDoesNotCommit() async throws {
    defer { try? FileManager.default.removeItem(at: root) }
    let source = repository { temporary in
      try Data([1, 2]).write(to: temporary)
      withUnsafeCurrentTask { $0?.cancel() }
    }
    let task = Task { try await source.downloadToLocalStorage(item: item) }
    await #expect(throws: CancellationError.self) { try await task.value }
    #expect(source.storedDocumentUri(item: item) == nil)
    #expect(!FileManager.default.fileExists(atPath: staging.path))
    #expect(records.invalidated.withLock { $0 }.isEmpty)
  }

  @Test func emptyTransferNeverInvalidatesOrPublishes() async throws {
    defer { try? FileManager.default.removeItem(at: root) }
    let source = repository { try Data().write(to: $0) }
    await #expect(throws: DownloadError.self) { try await source.downloadToLocalStorage(item: item) }
    #expect(try FileManager.default.contentsOfDirectory(atPath: directory.path).isEmpty)
    #expect(records.invalidated.withLock { $0 }.isEmpty)
  }

  @Test func stagingConflictPreservesDirectoryAndAvoidsNetwork() async throws {
    defer { try? FileManager.default.removeItem(at: root) }
    try FileManager.default.createDirectory(at: staging, withIntermediateDirectories: true)
    let existing = staging.appendingPathComponent("keep")
    try Data([3]).write(to: existing)
    let source = repository { try Data([1]).write(to: $0) }
    await #expect(throws: (any Error).self) { try await source.downloadToLocalStorage(item: item) }
    #expect(try Data(contentsOf: existing) == Data([3]))
    #expect(records.downloads.withLock { $0 } == 0)
    #expect(records.invalidated.withLock { $0 }.isEmpty)
  }

  @Test func failedRenamePreservesDirectoryAndCleansUp() async throws {
    defer { try? FileManager.default.removeItem(at: root) }
    try FileManager.default.createDirectory(at: file, withIntermediateDirectories: true)
    let existing = file.appendingPathComponent("keep")
    try Data([3]).write(to: existing)
    let source = repository { try Data([1]).write(to: $0) }
    await #expect(throws: AtomicFileFinalizationError.self) {
      try await source.downloadToLocalStorage(item: item)
    }
    #expect(try await !source.deleteStoredDocument(item: item))
    #expect(try Data(contentsOf: existing) == Data([3]))
    #expect(!FileManager.default.fileExists(atPath: staging.path))
    #expect(records.invalidated.withLock { $0 }.isEmpty)
  }

  @Test func deleteDuringTransferLeavesNoResurrectedCopy() async throws {
    defer { try? FileManager.default.removeItem(at: root) }
    let started = TestGate(), finish = TestGate()
    let source = repository { temporary in
      try Data([1]).write(to: temporary)
      started.open()
      try await finish.wait()
    }
    let second = repository { _ in Issue.record("Unexpected transfer") }
    let transfer = Task { try await source.downloadToLocalStorage(item: item) }
    defer { transfer.cancel() }
    try await waitUntil { started.state.value }
    #expect(second.storedDocumentUri(item: item) == nil)
    #expect(try await second.storedDocumentItemIds(items: [item]).isEmpty)
    let deletion = Task { try await second.deleteStoredDocument(item: item) }
    finish.open()
    #expect(try await transfer.value == file)
    #expect(try await deletion.value)
    #expect(source.storedDocumentUri(item: item) == nil)
    #expect(records.invalidated.withLock { $0 } == [item.id, item.id])
  }
}
