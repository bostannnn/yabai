import CoreCommon
import CoreModel
import FeatureReaderComics
import Foundation
import Synchronization
import Testing
@testable import DataLocal

private struct ProbeCodec: ComicArchiveCodec {
  let format: FormatType
  var matches = false
  let list: @Sendable () async throws -> [String]
  var read: @Sendable (String) async throws -> Data? = { _ in nil }
  func matchesFileName(fileName: String) -> Bool { matches }
  func listEntries(archiveURL: URL) async throws -> [String] { try await list() }
  func readEntryBytes(archiveURL: URL, entryName: String) async throws -> Data? { try await read(entryName) }
}
struct AddedLocalDocumentConcurrencyTests {
  @Test("added: probe prioritizes matching codecs stably and continues after errors with natural pages") func codecOrder() async throws {
    enum Failure: Error { case expected }
    let calls = Mutex<[String]>([])
    let codecs: [any ComicArchiveCodec] = [
      ProbeCodec(format: .CBZ, list: { calls.withLock { $0.append("unmatched") }; return ["p1.jpg"] }),
      ProbeCodec(format: .CBR, matches: true, list: { calls.withLock { $0.append("first match") }; throw Failure.expected }),
      ProbeCodec(format: .CBZ, matches: true, list: {
        calls.withLock { $0.append("second match") }
        return ["p10.jpg", "__MACOSX/._p1.jpg", "p2.jpg", "nested/ComicInfo.xml", "ComicInfo.xml"]
      }, read: { entry in
        calls.withLock { $0.append(entry) }
        return Data("<ComicInfo><Writer>First writer</Writer></ComicInfo>".utf8)
      })]
    let record = try #require(try await LocalDocumentImportProbe(comicArchiveCodecs: codecs).probe(
      url: URL(fileURLWithPath: "/fake.cbz"), displayName: "fake.cbz", contentType: nil,
      relativeName: "fake.cbz", persistedUri: "file:///fake.cbz"))
    #expect(calls.withLock { $0 } == ["first match", "second match", "nested/ComicInfo.xml"])
    #expect(record.pageEntryNames == ["p2.jpg", "p10.jpg"]); #expect(record.author == "First writer")
  }
  @Test("added: probe cancellation rethrows without trying another codec and removes staging") func cancellation() async throws {
    let folders = try LocalTestFolders(), calls = Mutex(0)
    let codec = ProbeCodec(format: .CBZ, list: { throw CancellationError() })
    let later = ProbeCodec(format: .CBR, list: { calls.withLock { $0 += 1 }; return ["p.jpg"] })
    let source = try folders.file("fake.cbz", bytes: Data([1]))
    do {
      _ = try await probeLocalDocumentCopy(url: source, importsDirectory: folders.imports, cacheDirectory: folders.cache,
        probe: LocalDocumentImportProbe(comicArchiveCodecs: [codec, later]))
      Issue.record("Expected cancellation")
    } catch is CancellationError {} catch { throw error }
    #expect(calls.withLock { $0 } == 0)
    #expect(try FileManager.default.contentsOfDirectory(atPath: folders.imports.path).isEmpty)
    #expect(try FileManager.default.contentsOfDirectory(atPath: folders.cache.appendingPathComponent("local-import-staging").path).isEmpty)
  }
  @Test("added: concurrent hydrate checks again inside the hydration lock") func hydrateOnce() async throws {
    let folders = try LocalTestFolders(), started = CurrentValueFlow(false), allow = CurrentValueFlow(false), calls = Mutex(0)
    let repository = folders.repository(startup: TestStartupTasks {
      calls.withLock { $0 += 1 }; started.set(true)
      do { for try await value in allow { if value { break } } } catch { Issue.record(error) }
    })
    let first = Task { try await repository.hydrate() }
    for try await value in started { if value { break } }
    let second = Task { try await repository.hydrate() }
    allow.set(true)
    try await first.value; try await second.value
    #expect(calls.withLock { $0 } == 1); #expect(repository.isHydratedFlow.value)
    try await repository.awaitCoverWarmups()
  }
  @Test("added: hydrate preserves imports already in memory and startup precedes read and delete") func hydrateMerge() async throws {
    let dao = RepositoryImportedComicArchiveDao(), initialized = Mutex(0)
    let store = LocalDocumentStore(appStartupTasks: TestStartupTasks { initialized.withLock { $0 += 1 } }, importedComicArchiveDao: dao)
    var current = sampleRecord(); current.title = "Current"
    try await store.upsert(record: current)
    var old = current; old.title = "Persisted old"
    try await dao.insertOrReplace(entity: old.toEntity())
    _ = try await store.hydrate()
    #expect(store.findRecord(itemId: current.id)?.title == "Current")
    #expect(initialized.withLock { $0 } == 2)
    #expect(try await store.remove(itemId: current.id)?.id == current.id)
    #expect(initialized.withLock { $0 } == 3)
  }
  @Test("added: cover cache rethrows cancellation and preserves an existing cover on other failures") func coverFailure() async throws {
    let folders = try LocalTestFolders()
    let cache = LocalCoverCache(filesDirectory: folders.files, comicArchiveCodecs: [
      ProbeCodec(format: .CBZ, list: { [] }, read: { _ in throw CancellationError() })])
    do { _ = try await cache.attach(record: sampleRecord(), forceRefresh: true); Issue.record("Expected cancellation") }
    catch is CancellationError {} catch { throw error }
    let directory = folders.files.appendingPathComponent("imported-cover-cache")
    try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
    let cover = directory.appendingPathComponent("comic-test.saved.jpg"); try testJpeg.write(to: cover)
    let fallback = LocalCoverCache(filesDirectory: folders.files, comicArchiveCodecs: [
      ProbeCodec(format: .CBZ, list: { [] }, read: { _ in throw CocoaError(.fileReadUnknown) })])
    let record = try await fallback.attach(record: sampleRecord(), forceRefresh: true)
    #expect(record.coverUri == cover.absoluteString)
  }
}
