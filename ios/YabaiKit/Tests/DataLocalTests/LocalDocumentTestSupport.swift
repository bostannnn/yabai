import CoreGraphics
import ImageIO
import UniformTypeIdentifiers
import CoreCommon
import CoreDatabase
import CoreModel
import FeatureReaderComics
import Foundation
import ReadiumZIPFoundation
import Synchronization
import Testing
@testable import DataLocal

final class RepositoryImportedComicArchiveDao: LocalDocumentDao {
  let entities = Mutex(ModelStringMap<ImportedComicArchiveEntity>())
  let beforeInsert = Mutex<(@Sendable () async throws -> Void)?>(nil)
  func getAll() async throws -> [ImportedComicArchiveEntity] { entities.withLock { $0.values } }
  func insertOrReplace(entity: ImportedComicArchiveEntity) async throws {
    try await beforeInsert.withLock { $0 }?()
    entities.withLock { $0[entity.itemId] = entity }
  }
  func deleteByItemId(itemId: String) async throws { entities.withLock { $0[itemId] = nil } }
  func getByItemId(_ id: String) -> ImportedComicArchiveEntity? { entities.withLock { $0[id] } }
}
struct TestStartupTasks: AppStartupTasks {
  let operation: @Sendable () async -> Void
  init(_ operation: @escaping @Sendable () async -> Void = {}) { self.operation = operation }
  func initialize() async { await operation() }
}
struct TestLocalDocumentCoverSupport: LocalDocumentCoverSupport {
  var attachedRecord: @Sendable (LocalDocumentRecord) async throws -> LocalDocumentRecord = { $0 }
  func resolvePersistedCoverUri(itemId: String, coverFileName: String?) -> String? { coverFileName.map { "file:///tmp/" + $0 } }
  func attach(record: LocalDocumentRecord, forceRefresh: Bool) async throws -> LocalDocumentRecord { try await attachedRecord(record) }
  func clear(itemId: String) {}
}
final class LocalTestFolders: Sendable {
  let root: URL
  let imports: URL
  let cache: URL
  let files: URL
  let source: URL
  let scope = TaskScope()
  init() throws {
    root = FileManager.default.temporaryDirectory.appendingPathComponent("DataLocalTests-" + UUID().uuidString)
    imports = root.appendingPathComponent("Documents"); cache = root.appendingPathComponent("Caches")
    files = root.appendingPathComponent("Support"); source = root.appendingPathComponent("Source")
    for directory in [imports, cache, files, source] { try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true) }
  }
  deinit { scope.cancel(); try? FileManager.default.removeItem(at: root) }
  func file(_ name: String, bytes: Data = Data("%PDF-1.7\nmock pdf".utf8)) throws -> URL {
    let url = source.appendingPathComponent(name); try bytes.write(to: url); return url
  }
  func zip(_ name: String, entries: [(String, Data)]) async throws -> URL {
    let url = source.appendingPathComponent(name); try await rewriteZip(url, entries: entries); return url
  }
}
func rewriteZip(_ url: URL, entries: [(String, Data)]) async throws {
  try? FileManager.default.removeItem(at: url)
  let archive = try await ReadiumZIPFoundation.Archive(url: url, accessMode: .create)
  for (name, bytes) in entries {
    try await archive.addEntry(with: name, type: .file, uncompressedSize: Int64(bytes.count), compressionMethod: .deflate) { position, size in
      bytes.subdata(in: Int(position)..<min(bytes.count, Int(position) + size))
    }
  }
}
func pixelImage(white: Bool, jpeg: Bool = false) -> Data {
  let context = CGContext(data: nil, width: 1, height: 1, bitsPerComponent: 8, bytesPerRow: 4,
    space: CGColorSpaceCreateDeviceRGB(), bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue)!
  context.setFillColor(CGColor(gray: white ? 1 : 0, alpha: 1))
  context.fill(CGRect(x: 0, y: 0, width: 1, height: 1))
  let output = NSMutableData()
  let destination = CGImageDestinationCreateWithData(output, (jpeg ? UTType.jpeg.identifier : UTType.png.identifier) as CFString, 1, nil)!
  CGImageDestinationAddImage(destination, context.makeImage()!, nil)
  precondition(CGImageDestinationFinalize(destination))
  return output as Data
}
let testPng = pixelImage(white: false)
let testWhitePng = pixelImage(white: true)
let testJpeg = pixelImage(white: false, jpeg: true)

func sampleRecord(format: FormatType = .CBZ, author: String? = nil) -> LocalDocumentRecord {
  LocalDocumentRecord(id: "comic-test", uri: "file:///test/Look-Back.cbz", displayName: "Look-Back.cbz",
    title: "Look-Back", format: format, pageCount: 2, pageEntryNames: ["001.jpg", "002.jpg"],
    author: author, addedAtEpochMillis: 1)
}
func row(_ id: String, name: String = "legacy.pdf", title: String = "Legacy PDF", format: FormatType = .PDF) throws -> ImportedComicArchiveEntity {
  var record = sampleRecord(format: format)
  record.id = id; record.uri = URL(fileURLWithPath: "/old/" + name).absoluteString
  record.displayName = name; record.title = title
  if format == .PDF || format == .EPUB { record.pageCount = 0; record.pageEntryNames = [] }
  return try record.toEntity()
}
func epubEntries(title: String = "The Dispossessed", author: String = "Ursula K. Le Guin",
  href: String = "images/cover.jpg", cover: Data? = testJpeg, epub3: Bool = false) -> [(String, Data)] {
  var entries: [(String, Data)] = [
    ("mimetype", Data(IMPORTED_EPUB_MIMETYPE.utf8)),
    ("META-INF/container.xml", Data("""
      <?xml version="1.0"?><container xmlns="urn:oasis:names:tc:opendocument:xmlns:container"><rootfiles><rootfile full-path="OPS/content.opf"/></rootfiles></container>
      """.utf8)),
    ("OPS/content.opf", Data("""
      <?xml version="1.0" encoding="UTF-8"?><package xmlns="http://www.idpf.org/2007/opf"><metadata xmlns:dc="http://purl.org/dc/elements/1.1/"><dc:title>\(title)</dc:title><dc:creator>\(author)</dc:creator><dc:description>&lt;p&gt;Shevek leaves Anarres.&lt;/p&gt;</dc:description>\(epub3 ? "" : "<meta name=\"cover\" content=\"cover-image\"/>")</metadata><manifest><item id="cover-image" href="\(href)" properties="\(epub3 ? "cover-image" : "")"/></manifest></package>
      """.utf8))]
  if let cover { entries.append(("OPS/" + href, cover)) }
  return entries
}
