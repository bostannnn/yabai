import CoreModel
import Foundation
import Testing
@testable import FeatureReaderComics

struct ComicArchiveSupportTest {
  @Test("natural page order sorts numbered filenames as expected") func naturalOrder() {
    #expect(["page10.jpg", "page2.jpg", "page1.jpg", "page11.jpg"].sorted(by: NaturalPageOrderComparator)
      == ["page1.jpg", "page2.jpg", "page10.jpg", "page11.jpg"])
  }
  @Test("page entries skip macOS metadata and keep every decodable image format") func imageEntries() {
    for name in ["page-1.jpg", "Chapter 1/page-2.JPEG", "Chapter 1\\page-3.png", "page-4.webp", "page-5.gif",
      "page-6.avif", "page-7.BMP", "page-8.heic", "page-9.heif"] { #expect(name.isImageEntryName()) }
    for name in ["__MACOSX/._page-1.jpg", "__MACOSX/Chapter 1/page-2.jpg", "Chapter 1/._page-2.jpg",
      "._page-1.jpg", ".DS_Store", "ComicInfo.xml", "Chapter 1/", "page-10.tif"] { #expect(!name.isImageEntryName()) }
  }
  @Test("zip codec lists pages without the AppleDouble copies a Mac archive adds") func appleDouble() async throws {
    let directory = try archiveTestDirectory(); defer { try? FileManager.default.removeItem(at: directory) }
    let url = directory.appendingPathComponent("metadata.cbz")
    let names = ["Issue 1/page-1.jpg", "__MACOSX/Issue 1/._page-1.jpg", "Issue 1/page-2.gif", "__MACOSX/Issue 1/._page-2.gif", "Issue 1/.DS_Store"]
    try await createTestZip(url, entries: names.map { ($0, Data($0.utf8)) })
    #expect(try await ZipComicArchiveCodec().listImageEntries(archiveURL: url) == ["Issue 1/page-1.jpg", "Issue 1/page-2.gif"])
  }
  @Test("zip codec reads deep entries from local archive file") func deepEntry() async throws {
    let directory = try archiveTestDirectory(); defer { try? FileManager.default.removeItem(at: directory) }
    let url = directory.appendingPathComponent("deep.cbz"), codec = ZipComicArchiveCodec()
    try await createTestZip(url, entries: (0..<150).map { (String(format: "page-%03d.jpg", $0), Data("image-\($0)".utf8)) })
    let entries = try await codec.listEntries(archiveURL: url)
    #expect(entries.count == 150); #expect(entries.first == "page-000.jpg"); #expect(entries.last == "page-149.jpg")
    #expect(try await codec.readEntryBytes(archiveURL: url, entryName: "page-149.jpg") == Data("image-149".utf8))
  }
  @Test("comic archive title strips cbz and cbr suffixes case insensitively", .disabled("comicArchiveTitle belongs to line 27 / DataLocal")) func title() {}
  @Test("zip codec caches content uri archive before reading deep entries", .disabled("Content-URI copy cache is excluded by mapping 2")) func contentURI() {}
  @Test("zip codec keeps colliding uri hash archives isolated", .disabled("Content-URI copy cache is excluded by mapping 2")) func collidingURI() {}
  @Test("zip codec keeps previous cached archive when refresh fails", .disabled("Content-URI copy cache is excluded by mapping 2")) func refreshFailure() {}
  @Test("cache refresh is skipped for unknown signature while ttl is still fresh", .disabled("Content-URI signature/TTL cache is excluded by mapping 2")) func freshTTL() {}
  @Test("cache refresh happens for unknown signature after ttl expires", .disabled("Content-URI signature/TTL cache is excluded by mapping 2")) func expiredTTL() {}
  @Test("cache refresh happens when signature changes", .disabled("Content-URI signature/TTL cache is excluded by mapping 2")) func changedSignature() {}
  @Test("build item progress summary clamps page index and returns null for empty page count", .disabled("AppProgressSummaries belongs to AppCore")) func progressSummary() {}
}
struct AddedComicArchiveCodecTests {
  @Test("added: natural order ordinary names and numeric boundaries", arguments: [
    ("page2", "page10"), ("Page2", "page10"), ("2cover", "cover2"), ("page2", "page2-extra"),
    ("page2a", "page2b"), ("page9", "page1234567890123456789012345"), ("page9", "page٢"), ("a", "ab")
  ]) func naturalTable(pair: (String, String)) {
    #expect(NaturalPageOrderComparator(pair.0, pair.1))
    #expect(!NaturalPageOrderComparator(pair.1, pair.0))
    #expect(!NaturalPageOrderComparator("PAGE2", "page2"))
  }
  @Test("added: zip list order, directories, missing entries and UTF-8 round trip") func zipRoundTrip() async throws {
    let directory = try archiveTestDirectory(); defer { try? FileManager.default.removeItem(at: directory) }
    let url = directory.appendingPathComponent("roundtrip.cbz"), codec = ZipComicArchiveCodec()
    try await createTestZip(url, entries: [("folder/", Data()), ("page10.png", Data([10])), ("page2.png", Data([2])), ("Глава/страница.jpg", Data([3]))])
    #expect(try await codec.listEntries(archiveURL: url) == ["page10.png", "page2.png", "Глава/страница.jpg"])
    #expect(try await codec.readEntryBytes(archiveURL: url, entryName: "folder/") == nil)
    #expect(try await codec.readEntryBytes(archiveURL: url, entryName: "missing") == nil)
    #expect(try await codec.readEntryBytes(archiveURL: url, entryName: "Глава/страница.jpg") == Data([3]))
    #expect(codec.matchesFileName(fileName: "comic.CBZ")); #expect(!codec.matchesFileName(fileName: "comic.zip"))
  }
  @Test("added: zip corrupt, missing and non-file archives are empty") func zipFailures() async throws {
    let directory = try archiveTestDirectory(); defer { try? FileManager.default.removeItem(at: directory) }
    let corrupt = directory.appendingPathComponent("corrupt.cbz")
    try Data([1, 2, 3]).write(to: corrupt)
    for url in [corrupt, directory.appendingPathComponent("missing.cbz"), try #require(URL(string: "https://example.test/comic.cbz"))] {
      #expect(try await ZipComicArchiveCodec().listEntries(archiveURL: url).isEmpty)
      #expect(try await ZipComicArchiveCodec().readEntryBytes(archiveURL: url, entryName: "page.png") == nil)
    }
  }
  @Test("added: zip detects a wrong stored CRC and codec default decodes an image") func zipCRCAndDecode() async throws {
    let directory = try archiveTestDirectory(); defer { try? FileManager.default.removeItem(at: directory) }
    let url = directory.appendingPathComponent("crc.cbz"), codec = ZipComicArchiveCodec()
    try await createTestZip(url, entries: [("page.png", LOCAL_TEST_PNG_BYTES)])
    #expect(try await codec.decodePageImage(archiveURL: url, entryName: "page.png")?.width == 1)
    var bytes = try Data(contentsOf: url)
    let central = try #require(bytes.range(of: Data([0x50, 0x4b, 0x01, 0x02])))
    bytes[central.lowerBound + 16] ^= 0xff
    try bytes.write(to: url)
    #expect(try await codec.readEntryBytes(archiveURL: url, entryName: "page.png") == nil)
  }
  @Test("added: cacheIdentity uses file signature or unknown record counts") func identity() throws {
    let directory = try archiveTestDirectory(); defer { try? FileManager.default.removeItem(at: directory) }
    let file = directory.appendingPathComponent("comic.cbz")
    try Data([1, 2, 3]).write(to: file)
    try FileManager.default.setAttributes([.modificationDate: Date(timeIntervalSince1970: 1_700_000_000)], ofItemAtPath: file.path)
    var record = sampleLocalRecord(); record.uri = file.absoluteString
    #expect(record.cacheIdentity() == "\(file.absoluteString)::3::1700000000000")
    record.uri = "content://comic/test"
    #expect(record.cacheIdentity() == "content://comic/test::unknown::12::12")
    record.uri = directory.appendingPathComponent("missing").absoluteString
    #expect(record.cacheIdentity() == "\(record.uri)::unknown::12::12")
    #expect(hasJpegSignature(Data([255, 216, 255])))
    #expect(!hasJpegSignature(Data([255, 216])))
    #expect(previewWindowKey(["a", "b"]) == String(UInt32(bitPattern: kotlinStringHashCode("a|b")), radix: 16))
  }
}
