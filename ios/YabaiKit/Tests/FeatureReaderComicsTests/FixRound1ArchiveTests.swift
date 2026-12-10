import CoreModel
import Foundation
import Testing
@testable import FeatureReaderComics

@Suite(.serialized)
struct FixRound1ArchiveTests {
  @Test("fix round 1: the first RAR file reads with a damaged last payload")
  func fixRound1RarHeaderProbe() async throws {
    let directory = try archiveTestDirectory(); defer { try? FileManager.default.removeItem(at: directory) }
    let archive = try copyRar(to: directory)
    try damageLastPayload(archive)
    let codec = RarComicArchiveCodec(cacheDirectory: directory)
    #expect(try await codec.listEntries(archiveURL: archive) == (1...9).map { "file\($0).txt" })
    #expect(try await codec.readEntryBytes(archiveURL: archive, entryName: "file1.txt") == Data("file1\n".utf8))
  }

  @Test("fix round 1: a solid RAR cache hit survives payload damage with the same signature")
  func fixRound1RarDamagedCacheHit() async throws {
    let directory = try archiveTestDirectory(); defer { try? FileManager.default.removeItem(at: directory) }
    let archive = try copyRar(to: directory), codec = RarComicArchiveCodec(cacheDirectory: directory)
    #expect(try await codec.readEntryBytes(archiveURL: archive, entryName: "file9.txt") == Data("file9\n".utf8))
    let extraction = codec.solidExtractionDirectory(archive)
    try damageLastPayload(archive)
    #expect(codec.solidExtractionDirectory(archive) == extraction)
    #expect(try await codec.readEntryBytes(archiveURL: archive, entryName: "file9.txt") == Data("file9\n".utf8))
  }

  @Test("fix round 1: a solid RAR cache hit does no native work on an unreadable archive")
  func fixRound1RarUnreadableCacheHit() async throws {
    let directory = try archiveTestDirectory(); defer { try? FileManager.default.removeItem(at: directory) }
    let archive = try copyRar(to: directory), codec = RarComicArchiveCodec(cacheDirectory: directory)
    #expect(try await codec.readEntryBytes(archiveURL: archive, entryName: "file9.txt") == Data("file9\n".utf8))
    let extraction = codec.solidExtractionDirectory(archive)
    try FileManager.default.setAttributes([.posixPermissions: 0], ofItemAtPath: archive.path)
    defer { try? FileManager.default.setAttributes([.posixPermissions: 0o600], ofItemAtPath: archive.path) }
    #expect(!FileManager.default.isReadableFile(atPath: archive.path))
    #expect(codec.solidExtractionDirectory(archive) == extraction)
    #expect(try await codec.readEntryBytes(archiveURL: archive, entryName: "file9.txt") == Data("file9\n".utf8))
  }

  @Test("fix round 1: damaged RAR reads cannot contaminate healthy listings")
  func fixRound1RarNativeExclusion() async throws {
    let directory = try archiveTestDirectory(); defer { try? FileManager.default.removeItem(at: directory) }
    let damaged = try copyRar(to: directory), healthy = try rarFixture()
    try damageLastPayload(damaged)
    let codec = RarComicArchiveCodec(cacheDirectory: directory)
    let expected = (1...9).map { "file\($0).txt" }
    let failures = try await withThrowingTaskGroup(of: Int.self) { group in
      group.addTask {
        for _ in 0..<8 { _ = try await codec.readEntryBytes(archiveURL: damaged, entryName: "file9.txt") }
        return 0
      }
      group.addTask {
        var failures = 0
        for _ in 0..<8 {
          if try await codec.listEntries(archiveURL: healthy) != expected { failures += 1 }
        }
        return failures
      }
      var failures = 0
      for try await count in group { failures += count }
      return failures
    }
    #expect(failures == 0)
  }

  @Test("fix round 1: duplicate ZIP names read the last central entry without reordering listing")
  func fixRound1ZipDuplicateNames() async throws {
    let directory = try archiveTestDirectory(); defer { try? FileManager.default.removeItem(at: directory) }
    let archive = directory.appendingPathComponent("duplicate.cbz"), codec = ZipComicArchiveCodec()
    try await createTestZip(archive, entries: [("page1.png", Data("old page".utf8)), ("page1.png", Data("new page".utf8))])
    #expect(try await codec.listEntries(archiveURL: archive) == ["page1.png", "page1.png"])
    #expect(try await codec.readEntryBytes(archiveURL: archive, entryName: "page1.png") == Data("new page".utf8))
  }

  @Test("fix round 1: invalid UTF-8 ZIP names reject the entire archive")
  func fixRound1ZipInvalidUTF8() async throws {
    let directory = try archiveTestDirectory(); defer { try? FileManager.default.removeItem(at: directory) }
    let archive = directory.appendingPathComponent("cp437.cbz"), codec = ZipComicArchiveCodec()
    try storedZip([(Array("page1.png".utf8), Data("valid page".utf8)),
      ([0x63, 0x61, 0x66, 0x82, 0x2e, 0x70, 0x6e, 0x67], Data("legacy page".utf8))]).write(to: archive)
    #expect(try await codec.listEntries(archiveURL: archive) == [])
    #expect(try await codec.readEntryBytes(archiveURL: archive, entryName: "page1.png") == nil)
  }

  @Test("fix round 1: a genuinely empty ZIP name is valid UTF-8")
  func fixRound1ZipEmptyName() async throws {
    let directory = try archiveTestDirectory(); defer { try? FileManager.default.removeItem(at: directory) }
    let archive = directory.appendingPathComponent("empty-name.cbz"), codec = ZipComicArchiveCodec()
    try storedZip([([], Data("empty name".utf8)), (Array("page1.png".utf8), Data("valid page".utf8))]).write(to: archive)
    #expect(try await codec.listEntries(archiveURL: archive) == ["", "page1.png"])
    #expect(try await codec.readEntryBytes(archiveURL: archive, entryName: "page1.png") == Data("valid page".utf8))
    #expect(try await codec.readEntryBytes(archiveURL: archive, entryName: "") == Data("empty name".utf8))
  }

  private func copyRar(to directory: URL) throws -> URL {
    let archive = directory.appendingPathComponent("copy.rar")
    try FileManager.default.copyItem(at: rarFixture(), to: archive)
    return archive
  }
  private func damageLastPayload(_ archive: URL) throws {
    let modified = try #require(FileManager.default.attributesOfItem(atPath: archive.path)[.modificationDate] as? Date)
    var bytes = try Data(contentsOf: archive)
    try #require(bytes.count == 464)
    bytes[455] ^= 0xff
    try bytes.write(to: archive)
    try FileManager.default.setAttributes([.modificationDate: modified], ofItemAtPath: archive.path)
  }

  // Stored entries, no encoding flag: raw central/local names deliberately include CP437 or empty bytes.
  private func storedZip(_ entries: [([UInt8], Data)]) -> Data {
    var bytes = Data(), central = Data()
    func append(_ value: UInt32, _ width: Int, to data: inout Data) {
      for index in 0..<width { data.append(UInt8(truncatingIfNeeded: value >> (index * 8))) }
    }
    for (name, payload) in entries {
      let offset = UInt32(bytes.count)
      var crc = UInt32.max
      for byte in payload {
        crc ^= UInt32(byte)
        for _ in 0..<8 { crc = (crc >> 1) ^ (crc & 1 == 0 ? 0 : 0xedb88320) }
      }
      crc ^= UInt32.max
      append(0x04034b50, 4, to: &bytes)
      for value: UInt32 in [20, 0, 0, 0, 0] { append(value, 2, to: &bytes) }
      for value in [crc, UInt32(payload.count), UInt32(payload.count)] { append(value, 4, to: &bytes) }
      append(UInt32(name.count), 2, to: &bytes); append(0, 2, to: &bytes)
      bytes.append(contentsOf: name); bytes.append(payload)
      append(0x02014b50, 4, to: &central)
      for value: UInt32 in [20, 20, 0, 0, 0, 0] { append(value, 2, to: &central) }
      for value in [crc, UInt32(payload.count), UInt32(payload.count)] { append(value, 4, to: &central) }
      for value in [UInt32(name.count), 0, 0, 0, 0] { append(value, 2, to: &central) }
      append(0, 4, to: &central); append(offset, 4, to: &central); central.append(contentsOf: name)
    }
    let centralOffset = UInt32(bytes.count)
    bytes.append(central)
    append(0x06054b50, 4, to: &bytes)
    for value in [UInt32(0), 0, UInt32(entries.count), UInt32(entries.count)] { append(value, 2, to: &bytes) }
    append(UInt32(central.count), 4, to: &bytes); append(centralOffset, 4, to: &bytes); append(0, 2, to: &bytes)
    return bytes
  }
}
