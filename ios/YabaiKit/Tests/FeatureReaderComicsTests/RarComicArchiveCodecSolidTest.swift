import CoreModel
import Foundation
import Testing
import Unrar
@testable import FeatureReaderComics

func rarFixture() throws -> URL { try #require(Bundle.module.url(forResource: "rar4-solid", withExtension: "rar", subdirectory: "Fixtures")) }
struct RarComicArchiveCodecSolidTest {
  @Test("the fixture's later files cannot be read from a fresh archive") func adaptedSolidHeadersAndCache() async throws {
    // Adapted: UnRAR can read later files directly. The iOS contract is solid flags and one-pass cache extraction.
    let directory = try archiveTestDirectory(); defer { try? FileManager.default.removeItem(at: directory) }
    let fixture = try rarFixture(), headers = try await rarHeaders(archiveURL: fixture).filter { !$0.directory }
    #expect(headers.count >= 2); #expect(headers.dropFirst().allSatisfy { $0.solid })
    let codec = RarComicArchiveCodec(cacheDirectory: directory)
    let expected = try await withNativeRarSession {
      let archive = try Unrar.Archive(fileURL: fixture)
      return try archive.entries().filter { !$0.directory }.map { ($0.fileName, try archive.extract($0)) }
    }
    for (name, bytes) in expected.reversed() {
      #expect(try await codec.readEntryBytes(archiveURL: fixture, entryName: name) == bytes)
    }
    let extraction = try #require(codec.solidExtractionDirectory(fixture))
    #expect(FileManager.default.fileExists(atPath: extraction.appendingPathComponent(".complete").path))
  }
  @Test("every file of a solid archive reads, not only the first") func allSolidFiles() async throws {
    let directory = try archiveTestDirectory(); defer { try? FileManager.default.removeItem(at: directory) }
    let fixture = try rarFixture(), codec = RarComicArchiveCodec(cacheDirectory: directory)
    let expected = try await withNativeRarSession {
      let archive = try Unrar.Archive(fileURL: fixture)
      return try archive.entries().filter { !$0.directory }.map { ($0.fileName, try archive.extract($0)) }
    }
    let entries = try await codec.listEntries(archiveURL: fixture)
    #expect(entries.count >= 2); #expect(entries == expected.map(\.0))
    for name in entries.reversed() {
      let bytes = try #require(expected.first { $0.0 == name }?.1)
      #expect(try await codec.readEntryBytes(archiveURL: fixture, entryName: name) == bytes)
    }
  }
}
struct AddedRarComicArchiveCodecTests {
  @Test("added: RAR direct first file, cached solid files, marker, cache hit and clear") func rarCache() async throws {
    let directory = try archiveTestDirectory(); defer { try? FileManager.default.removeItem(at: directory) }
    let fixture = try rarFixture(), codec = RarComicArchiveCodec(cacheDirectory: directory)
    let headers = try await rarHeaders(archiveURL: fixture).filter { !$0.directory }
    let first = try #require(headers.first), last = try #require(headers.last)
    #expect(!first.solid); #expect(last.solid)
    #expect(try await codec.listEntries(archiveURL: fixture) == headers.map(\.name))
    #expect(try await codec.readEntryBytes(archiveURL: fixture, entryName: first.name) != nil)
    let extraction = try #require(codec.solidExtractionDirectory(fixture)), marker = extraction.appendingPathComponent(".complete")
    #expect(!FileManager.default.fileExists(atPath: extraction.path))
    #expect(try await codec.readEntryBytes(archiveURL: fixture, entryName: last.name) != nil)
    #expect(FileManager.default.fileExists(atPath: marker.path))
    let cachedFile = extraction.appendingPathComponent(last.name.sha256Hex()), replacement = Data("cache-hit".utf8)
    try replacement.write(to: cachedFile)
    #expect(try await codec.readEntryBytes(archiveURL: fixture, entryName: last.name) == replacement)
    #expect(try await codec.readEntryBytes(archiveURL: fixture, entryName: "missing") == nil)
    #expect(codec.matchesFileName(fileName: "book.CBR")); #expect(!codec.matchesFileName(fileName: "book.rar"))
    try await RarComicArchiveCodec.clearLocalArchiveCache(cacheDirectory: directory)
    #expect(!FileManager.default.fileExists(atPath: directory.appendingPathComponent("comic-archives-solid").path))
  }
  @Test("added: third RAR extraction drops oldest and file mtime change extracts again") func rarEvictionAndChange() async throws {
    let directory = try archiveTestDirectory(); defer { try? FileManager.default.removeItem(at: directory) }
    let fixture = try rarFixture(), codec = RarComicArchiveCodec(cacheDirectory: directory)
    let last = try #require(await rarHeaders(archiveURL: fixture).last)
    var extractions: [URL] = []
    for index in 0..<3 {
      let archive = directory.appendingPathComponent("\(index).rar")
      try FileManager.default.copyItem(at: fixture, to: archive)
      #expect(try await codec.readEntryBytes(archiveURL: archive, entryName: last.name) != nil)
      let extraction = try #require(codec.solidExtractionDirectory(archive)); extractions.append(extraction)
      try FileManager.default.setAttributes([.modificationDate: Date(timeIntervalSince1970: Double(index + 1))], ofItemAtPath: extraction.path)
    }
    #expect(!FileManager.default.fileExists(atPath: extractions[0].path))
    #expect(FileManager.default.fileExists(atPath: extractions[1].path)); #expect(FileManager.default.fileExists(atPath: extractions[2].path))
    let changed = directory.appendingPathComponent("2.rar")
    try FileManager.default.setAttributes([.modificationDate: Date(timeIntervalSince1970: 1_700_000_000)], ofItemAtPath: changed.path)
    let newExtraction = try #require(codec.solidExtractionDirectory(changed))
    #expect(newExtraction != extractions[2])
    #expect(try await codec.readEntryBytes(archiveURL: changed, entryName: last.name) != nil)
    #expect(FileManager.default.fileExists(atPath: newExtraction.appendingPathComponent(".complete").path))
  }
  @Test("added: RAR corrupt, missing and non-file archives return no data") func rarFailures() async throws {
    let directory = try archiveTestDirectory(); defer { try? FileManager.default.removeItem(at: directory) }
    let corrupt = directory.appendingPathComponent("bad.rar"); try Data([1, 2, 3]).write(to: corrupt)
    let codec = RarComicArchiveCodec(cacheDirectory: directory)
    for url in [corrupt, directory.appendingPathComponent("missing"), try #require(URL(string: "https://example.test/book.rar"))] {
      #expect(try await codec.listEntries(archiveURL: url).isEmpty)
      #expect(try await codec.readEntryBytes(archiveURL: url, entryName: "page") == nil)
    }
  }
}
