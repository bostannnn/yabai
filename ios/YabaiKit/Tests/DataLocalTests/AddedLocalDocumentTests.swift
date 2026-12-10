import CoreCommon
import CoreDatabase
import CoreModel
import FeatureReaderComics
import FeatureReaderCore
import Foundation
import Synchronization
import Testing
@testable import DataLocal

struct AddedLocalDocumentTests {
  @Test("added: copied import uses source name, relative row, stable id and addedAt on equal bytes") func copyAndRepeat() async throws {
    let folders = try LocalTestFolders(), dao = RepositoryImportedComicArchiveDao(), repository = folders.repository(dao: dao)
    let source = try folders.file("Saga Vol 1.pdf")
    let first = try #require(try await repository.import(url: source)), owned = folders.imports.appendingPathComponent("Saga Vol 1.pdf")
    #expect(repository.getDocumentUri(item: first) == owned)
    #expect(FileManager.default.contentsEqual(atPath: source.path, andPath: owned.path))
    #expect(dao.getByItemId(first.id)?.documentUri == "Saga Vol 1.pdf")
    // Pin the preserved timestamp to a different known value, without time-based sleeps.
    var entity = try #require(dao.getByItemId(first.id)); entity.updatedAtEpochMillis = 123
    try await dao.insertOrReplace(entity: entity)
    let restarted = folders.repository(dao: dao); try await restarted.hydrate()
    let second = try #require(try await restarted.import(url: source))
    #expect(second.id == first.id); #expect(second.addedAtEpochMillis == 123)
    #expect(try FileManager.default.contentsOfDirectory(atPath: folders.imports.path) == ["Saga Vol 1.pdf"])
    #expect(try FileManager.default.contentsOfDirectory(atPath: folders.cache.appendingPathComponent("local-import-staging").path).isEmpty)
    try await repository.awaitCoverWarmups()
    try await restarted.awaitCoverWarmups()
  }
  @Test("added: different bytes with same name choose first free numbered filename and new id") func duplicateName() async throws {
    let folders = try LocalTestFolders(), repository = folders.repository()
    let source = try folders.file("Saga Vol 1.pdf")
    let first = try #require(try await repository.import(url: source))
    try Data("%PDF-another".utf8).write(to: source)
    let second = try #require(try await repository.import(url: source))
    #expect(second.id != first.id)
    #expect(repository.getDocumentUri(item: second)?.lastPathComponent == "Saga Vol 1 (2).pdf")
    try Data("%PDF-third".utf8).write(to: source)
    let third = try #require(try await repository.import(url: source))
    #expect(repository.getDocumentUri(item: third)?.lastPathComponent == "Saga Vol 1 (3).pdf")
    #expect(try Data(contentsOf: #require(repository.getDocumentUri(item: first))) == Data("%PDF-1.7\nmock pdf".utf8))
    try await repository.awaitCoverWarmups()
  }
  @Test("added: file directly inside imports is probed in place without staging or copying") func ownedImport() async throws {
    let folders = try LocalTestFolders(), repository = folders.repository()
    let owned = folders.imports.appendingPathComponent("Owned.pdf")
    try Data("%PDF-owned".utf8).write(to: owned)
    let first = try #require(try await repository.import(url: owned))
    try Data("%PDF-changed".utf8).write(to: owned)
    let second = try #require(try await repository.import(url: owned))
    #expect(first.id == second.id); #expect(first.addedAtEpochMillis == second.addedAtEpochMillis)
    #expect(repository.getDocumentUri(item: second) == owned)
    #expect(try FileManager.default.contentsOfDirectory(atPath: folders.imports.path) == ["Owned.pdf"])
    #expect(!FileManager.default.fileExists(atPath: folders.cache.appendingPathComponent("local-import-staging").path))
    try await repository.awaitCoverWarmups()
  }
  @Test("added: rejected and unreadable imports leave imports and staging empty") func rejected() async throws {
    let folders = try LocalTestFolders(), repository = folders.repository()
    let invalid = try folders.file("invalid.pdf", bytes: Data("text".utf8))
    #expect(try await repository.import(url: invalid) == nil)
    #expect(try await repository.import(url: folders.source.appendingPathComponent("missing.pdf")) == nil)
    #expect(try FileManager.default.contentsOfDirectory(atPath: folders.imports.path).isEmpty)
    #expect(try FileManager.default.contentsOfDirectory(atPath: folders.cache.appendingPathComponent("local-import-staging").path).isEmpty)
    try await repository.awaitCoverWarmups()
  }
  @Test("added: hydration resolves relative names after container relocation and retains legacy URIs") func relocated() async throws {
    let folders = try LocalTestFolders(), dao = RepositoryImportedComicArchiveDao(), repository = folders.repository(dao: dao)
    let item = try #require(try await repository.import(url: folders.file("Moved.pdf")))
    let newFolder = folders.root.appendingPathComponent("NewDocuments")
    try FileManager.default.moveItem(at: folders.imports, to: newFolder)
    let restarted = LocalDocumentRepository(importsDirectory: newFolder, cacheDirectory: folders.cache,
      filesDirectory: folders.files, importedComicArchiveDao: dao, scope: folders.scope)
    try await restarted.hydrate()
    #expect(restarted.getDocumentUri(item: item) == newFolder.appendingPathComponent("Moved.pdf"))
    #expect(try Data(contentsOf: #require(restarted.getDocumentUri(item: item))).starts(with: PDF_SIGNATURE))
    for value in ["content://imports/x.pdf", "file:///old/container/x.pdf", "../x.pdf", "/old/x.pdf"] {
      #expect(resolvedLocalDocumentUri(value, importsDirectory: newFolder) == value)
    }
    try await repository.awaitCoverWarmups()
    try await restarted.awaitCoverWarmups()
  }
  @Test("added: remove deletes app copy and all item covers but keeps other files") func removeFiles() async throws {
    let folders = try LocalTestFolders(), repository = folders.repository()
    let source = try await folders.zip("comic.cbz", entries: [("001.png", testPng)])
    let item = try #require(try await repository.import(url: source)), owned = try #require(repository.getDocumentUri(item: item))
    let cover = try #require(item.coverUrl.flatMap(URL.init(string:)))
    let temp = cover.deletingLastPathComponent().appendingPathComponent(item.id + ".orphan.jpg.tmp")
    let other = cover.deletingLastPathComponent().appendingPathComponent("other.cover.jpg")
    try testPng.write(to: temp); try testPng.write(to: other)
    #expect(try await repository.removeById(itemId: item.id))
    for file in [owned, cover, temp] { #expect(!FileManager.default.fileExists(atPath: file.path)) }
    #expect(FileManager.default.fileExists(atPath: source.path)); #expect(FileManager.default.fileExists(atPath: other.path))
    #expect(try await !repository.removeById(itemId: item.id))
    try await repository.awaitCoverWarmups()
  }
  @Test("added: fixed relative filename uses unsigned Java hash hex for item id") func itemId() {
    #expect(buildItemId("Saga Vol 1.cbz", .CBZ) == "comic-b01f8b9")
    #expect(buildItemId("Saga Vol 1.cbz", .EPUB) == "document-b01f8b9")
  }
  @Test("added: EPUB and PDF detection accepts names or MIME types independently") func detection() {
    #expect(isEpubDocument("Book.EPUB", nil)); #expect(isEpubDocument("book", "APPLICATION/EPUB+ZIP"))
    #expect(!isEpubDocument("book.pdf", "application/pdf")); #expect(!isEpubDocument("book.epub.tmp", nil))
    #expect(isPdfDocument("Book.PDF", nil)); #expect(isPdfDocument("book", "APPLICATION/PDF"))
    #expect(!isPdfDocument("book.epub", "application/epub+zip")); #expect(!isPdfDocument("book.pdf.tmp", nil))
  }
  @Test("added: every local format maps its fallback title and readable item", arguments: FormatType.allCases) func formats(_ format: FormatType) {
    let suffix = format.rawValue.lowercased()
    #expect(format.localImportTitleFallback("Book." + suffix.uppercased()) == "Book")
    var record = sampleRecord(format: format, author: " One, , Two ")
    record.summary = " <p>Summary</p> "; record.coverUri = "file:///cover.jpg"
    let item = recordToReadableItem(record)
    #expect(item.isLocalImport); #expect(item.sourceType == .LOCAL); #expect(item.libraryId == "local-imports")
    #expect(item.id == record.id); #expect(item.title == record.title); #expect(item.format == format)
    #expect(item.pageCount == 2); #expect(item.description == record.summary); #expect(item.coverUrl == record.coverUri)
    if format == .CBZ || format == .CBR { #expect(item.comicMetadata?.writers == ["One", "Two"]); #expect(item.bookMetadata == nil) }
    else { #expect(item.bookMetadata?.author == " One, , Two "); #expect(item.comicMetadata == nil) }
    record.pageCount = 0; record.summary = " \n "
    #expect(recordToReadableItem(record).pageCount == nil); #expect(recordToReadableItem(record).description == nil)
  }
  @Test("added: entity unknown format falls back to CBZ and blank title and empty page strings map faithfully") func mapping() throws {
    var entity = try row("test", name: "Fallback.CBZ", title: " \n ")
    entity.format = "UNKNOWN"; entity.pageEntryNamesJson = "[\"\",\"001.jpg\",\"\",\"002.jpg\"]"
    let record = try entityToRecord(entity)
    #expect(record.format == .CBZ); #expect(record.title == "Fallback"); #expect(record.pageEntryNames == ["001.jpg", "002.jpg"])
    entity.pageEntryNamesJson = "broken"
    #expect(throws: (any Error).self) { try entityToRecord(entity) }
  }
  @Test("added: ComicInfo DOM preserves local names mixed text CDATA and document order") func xml() {
    for prefix in ["", "c:"] {
      let xml = "<\(prefix)ComicInfo xmlns:c=\"urn:comics\"><\(prefix)Series> </\(prefix)Series><\(prefix)Series> Saga </\(prefix)Series><\(prefix)Writer>A, B</\(prefix)Writer><\(prefix)Summary>before<b>middle</b><![CDATA[<after>]]></\(prefix)Summary></\(prefix)ComicInfo>"
      let metadata = parseComicInfoMetadata(Data(xml.utf8))
      #expect(metadata?.series == "Saga"); #expect(metadata?.writer == "A, B"); #expect(metadata?.summary == "beforemiddle<after>")
    }
    #expect(parseComicInfoMetadata(Data("<ComicInfo>broken".utf8)) == nil)
  }
  @Test("added: EPUB2 cover id precedes EPUB3 properties and invalid id has no fallback") func coverResolution() throws {
    func document(_ meta: String) throws -> LocalXmlElement {
      try #require(parseXmlDocument(Data("<package>\(meta)<manifest><item id=\"old\" href=\"old.jpg\"/><item id=\"new\" href=\"new.jpg\" properties=\"other cover-image other\"/></manifest></package>".utf8)))
    }
    #expect(try document("<meta name=\"COVER\" content=\" old \"/>").resolveEpubCoverEntryPath("OPS/content.opf") == "OPS/old.jpg")
    #expect(try document("").resolveEpubCoverEntryPath("OPS/content.opf") == "OPS/new.jpg")
    #expect(try document("<meta name=\"cover\" content=\"absent\"/>").resolveEpubCoverEntryPath("OPS/content.opf") == nil)
    #expect(try document("<meta name=\"cover\" content=\" \"/>").resolveEpubCoverEntryPath("OPS/content.opf") == "OPS/new.jpg")
  }
  @Test("added: stable sorting uses root lowercase and Kotlin UTF16 order") func stableSort() async throws {
    let dao = RepositoryImportedComicArchiveDao()
    for (id, title) in [("one", "Book"), ("two", "book"), ("three", "apple")] {
      try await dao.insertOrReplace(entity: row(id, title: title))
    }
    let store = LocalDocumentStore(importedComicArchiveDao: dao)
    _ = try await store.hydrate()
    #expect(store.getImportedItems().map { $0.id } == ["three", "one", "two"])
    #expect(store.isHydratedFlow.value)
  }
}
