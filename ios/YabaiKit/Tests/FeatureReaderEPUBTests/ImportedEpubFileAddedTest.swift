import Testing
import Foundation
import CoreModel
import FeatureReaderCore
@testable import FeatureReaderEPUB

struct ImportedEpubFileAddedTest {
    private var item: ReadableItem { ReadableItem(id: "local:ferry", sourceType: .LOCAL, libraryId: "local:library", title: "Ferry Notes", format: .EPUB) }
    @Test("Added: missing EPUB source throws file-not-found on the Mac")
    func addedMissingSource() async throws {
        let directory = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        defer { try? FileManager.default.removeItem(at: directory) }
        do {
            _ = try await prepareImportedEpubFile(cachesDirectory: directory, item: item, documentUri: directory.appendingPathComponent("nowhere/ferry.epub"))
            Issue.record("Expected a missing-source error")
        } catch { #expect(readerOpenFailureOf(error: error, item: item) == .LocalFileGone) }
    }
    @Test("Added: import copies bytes and replaces the previous EPUB without a stale tail")
    func addedCopyAndReplace() async throws {
        let directory = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
        defer { try? FileManager.default.removeItem(at: directory) }
        let source = directory.appendingPathComponent("source.epub")
        try Data("a longer original".utf8).write(to: source)
        let first = try await prepareImportedEpubFile(cachesDirectory: directory, item: item, documentUri: source)
        #expect(first == directory.appendingPathComponent("epub-imports/local:ferry.epub"))
        #expect(try Data(contentsOf: first) == Data("a longer original".utf8))
        try Data("short".utf8).write(to: source)
        let second = try await prepareImportedEpubFile(cachesDirectory: directory, item: item, documentUri: source)
        #expect(try Data(contentsOf: second) == Data("short".utf8))
    }
    @Test("Added: a cancelled import rethrows cancellation")
    func addedCancellation() async throws {
        let directory = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        let item = item
        let task = Task {
            withUnsafeCurrentTask { $0?.cancel() }
            return try await prepareImportedEpubFile(cachesDirectory: directory, item: item, documentUri: directory.appendingPathComponent("missing"))
        }
        do { _ = try await task.value; Issue.record("Expected cancellation") }
        catch { #expect(error is CancellationError) }
        #expect(!FileManager.default.fileExists(atPath: directory.path))
    }
}
