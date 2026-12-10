import CoreCommon
import CoreDatabase
import CoreModel
import FeatureReaderComics
import FeatureReaderCore
import Foundation
import Synchronization
import Testing
@testable import DataLocal

extension LocalTestFolders {
  func repository(dao: RepositoryImportedComicArchiveDao = RepositoryImportedComicArchiveDao(),
    startup: any AppStartupTasks = TestStartupTasks(), preview: PersistentComicPagePreviewStore? = nil,
    onImported: @escaping @Sendable (String) -> Void = { _ in }) -> LocalDocumentRepository {
    LocalDocumentRepository(importsDirectory: imports, cacheDirectory: cache, filesDirectory: files,
      importedComicArchiveDao: dao, appStartupTasks: startup, scope: scope,
      onItemImported: onImported, previewStore: preview)
  }
}
struct ImportedComicArchiveRepositoryTest {
  @Test("epub import reads package title and author") func epub() async throws {
    let folders = try LocalTestFolders(), repository = folders.repository()
    let url = try await folders.zip("topic-of-cancer.epub", entries: epubEntries())
    let item = try #require(try await repository.import(url: url))
    #expect(item.format == .EPUB); #expect(item.sourceType == .LOCAL); #expect(item.libraryId == LOCAL_LIBRARY_ID)
    #expect(item.title == "The Dispossessed"); #expect(item.bookMetadata?.author == "Ursula K. Le Guin")
    #expect(item.description == "<p>Shevek leaves Anarres.</p>"); #expect(item.coverUrl?.hasPrefix("file:") == true)
    try await repository.awaitCoverWarmups()
  }
  @Test("epub import with a space in the cover href keeps its metadata and cover") func epubSpace() async throws {
    let folders = try LocalTestFolders(), repository = folders.repository()
    let url = try await folders.zip("space-cover.epub", entries: epubEntries(title: "Space Cover", href: "images/my cover.jpg"))
    let item = try #require(try await repository.import(url: url))
    #expect(item.title == "Space Cover"); #expect(item.coverUrl?.hasPrefix("file:") == true)
    try await repository.awaitCoverWarmups()
  }
  @Test("clear all trim clears copied zip archive cache", .disabled("Content-URI copy cache does not exist on iOS (slice 25 mapping 2)")) func trimCopyCache() {}
  @Test("comic archive import reads comic info metadata") func comicInfo() async throws {
    let folders = try LocalTestFolders(), repository = folders.repository()
    let url = try await folders.zip("akira-001.cbz", entries: [
      ("ComicInfo.xml", Data("""
      <?xml version="1.0" encoding="utf-8"?><ComicInfo><Series>Akira</Series><Title>The Bike Chase</Title><Volume>1</Volume><Number>001</Number><Summary>Kaneda's gang races into the ruins.</Summary></ComicInfo>
      """.utf8)), ("001.jpg", testJpeg), ("002.jpg", testJpeg)])
    let item = try #require(try await repository.import(url: url))
    #expect(item.format == .CBZ); #expect(item.sourceType == .LOCAL); #expect(item.libraryId == LOCAL_LIBRARY_ID)
    #expect(item.title == "akira-001"); #expect(item.pageCount == 2)
    #expect(item.comicMetadata == ComicMetadata(series: "Akira", issueTitle: "The Bike Chase", volume: "1", issueNumber: "001"))
    #expect(item.description == "Kaneda's gang races into the ruins."); #expect(item.coverUrl?.hasPrefix("file:") == true)
    try await repository.awaitCoverWarmups()
  }
  @Test("invalid epub file is rejected during import") func invalidEpub() async throws {
    let folders = try LocalTestFolders(), repository = folders.repository()
    #expect(try await repository.import(url: folders.file("not-a-book.epub", bytes: Data("plain text".utf8))) == nil)
    try await repository.awaitCoverWarmups()
  }
  @Test("pdf import creates local readable item") func pdf() async throws {
    let folders = try LocalTestFolders(), repository = folders.repository()
    let item = try #require(try await repository.import(url: folders.file("left-hand-of-darkness.pdf")))
    #expect(item.format == .PDF); #expect(item.sourceType == .LOCAL); #expect(item.libraryId == LOCAL_LIBRARY_ID)
    #expect(item.title == "left-hand-of-darkness"); #expect(item.description == nil); #expect(item.coverUrl == nil)
    try await repository.awaitCoverWarmups()
  }
  @Test("import initializes startup tasks before persisting room data") func startup() async throws {
    let folders = try LocalTestFolders(), dao = RepositoryImportedComicArchiveDao(), initialized = Mutex(false)
    dao.beforeInsert.withLock { $0 = { #expect(initialized.withLock { $0 }) } }
    let repository = folders.repository(dao: dao, startup: TestStartupTasks { initialized.withLock { $0 = true } })
    _ = try await repository.import(url: folders.file("bootstrap-guard.pdf"))
    #expect(initialized.withLock { $0 })
    try await repository.awaitCoverWarmups()
  }
  @Test("persisted pdf rows are hydrated as local items") func persistedPdf() async throws {
    let folders = try LocalTestFolders(), dao = RepositoryImportedComicArchiveDao()
    try await dao.insertOrReplace(entity: row("pdf-legacy"))
    let repository = folders.repository(dao: dao)
    try await repository.hydrate()
    let items = repository.getImportedItems()
    try #require(items.count == 1)
    let item = try #require(items.first)
    #expect(item.id == "pdf-legacy"); #expect(item.format == .PDF); #expect(item.title == "Legacy PDF"); #expect(item.sourceType == .LOCAL)
    try await repository.awaitCoverWarmups()
  }
  @Test("hydration sorts imported items by visible title") func sort() async throws {
    let folders = try LocalTestFolders(), dao = RepositoryImportedComicArchiveDao()
    try await dao.insertOrReplace(entity: row("epub-z", name: "zzz.epub", title: "A Fire Upon the Deep", format: .EPUB))
    try await dao.insertOrReplace(entity: row("epub-a", name: "aaa.epub", title: "Zorba the Greek", format: .EPUB))
    let repository = folders.repository(dao: dao)
    try await repository.hydrate()
    #expect(repository.getImportedItems().map { $0.title } == ["A Fire Upon the Deep", "Zorba the Greek"])
    try await repository.awaitCoverWarmups()
  }
  @Test("remove imported item deletes persisted row and publishes updated list") func remove() async throws {
    let folders = try LocalTestFolders(), dao = RepositoryImportedComicArchiveDao(), repository = folders.repository(dao: dao)
    let url = try await folders.zip("akira-001.cbz", entries: [("001.jpg", Data([1, 2, 3]))])
    let item = try #require(try await repository.import(url: url))
    #expect(try await repository.removeById(itemId: item.id))
    #expect(repository.getImportedItems().isEmpty); #expect(dao.getByItemId(item.id) == nil)
    try await repository.awaitCoverWarmups()
  }
  @Test("remove imported item stays deleted when cover warmup is already persisting") func warmupRemove() async throws {
    let folders = try LocalTestFolders(), dao = RepositoryImportedComicArchiveDao()
    let id = "comic-stale-cover"
    try await dao.insertOrReplace(entity: row(id, name: "stale-cover.cbz", title: "Stale Cover", format: .CBZ))
    let started = CurrentValueFlow(false), allow = CurrentValueFlow(false)
    dao.beforeInsert.withLock { $0 = {
      started.set(true)
      for try await value in allow { if value { break } }
    } }
    let repository = LocalDocumentRepository.createForTesting(importsDirectory: folders.imports,
      cacheDirectory: folders.cache, filesDirectory: folders.files, importedComicArchiveDao: dao,
      appStartupTasks: TestStartupTasks(), scope: folders.scope, comicArchiveCodecs: [],
      coverSupport: TestLocalDocumentCoverSupport { record in
        var result = record; result.coverFileName = record.id + ".cover.jpg"; result.coverUri = "file:///tmp/" + record.id + ".cover.jpg"; return result
      })
    try await repository.hydrate()
    for try await value in started { if value { break } }
    let removing = Task { try await repository.removeById(itemId: id) }
    allow.set(true)
    #expect(try await removing.value)
    #expect(repository.getImportedItems().isEmpty); #expect(dao.getByItemId(id) == nil)
    try await repository.awaitCoverWarmups()
  }
  @Test("import notifies item restored callback") func callback() async throws {
    let folders = try LocalTestFolders(), restored = Mutex<String?>(nil)
    let repository = folders.repository(onImported: { id in restored.withLock { $0 = id } })
    let item = try await repository.import(url: folders.file("restored.pdf"))
    #expect(item?.id == restored.withLock { $0 })
    try await repository.awaitCoverWarmups()
  }
  @Test("reimporting same uri refreshes cached comic cover") func reimportCover() async throws {
    let folders = try LocalTestFolders(), repository = folders.repository()
    let original = try await folders.zip("akira-001.cbz", entries: [("001.png", testPng)])
    let first = try #require(try await repository.import(url: original))
    let oldCover = try #require(first.coverUrl.flatMap(URL.init(string:)))
    let owned = try #require(repository.getDocumentUri(item: first))
    let updated = testWhitePng
    try await rewriteZip(owned, entries: [("001.png", updated)])
    let second = try #require(try await repository.import(url: owned))
    #expect(first.id == second.id)
    #expect(try Data(contentsOf: #require(second.coverUrl.flatMap(URL.init(string:)))) == updated)
    #expect(!FileManager.default.fileExists(atPath: oldCover.path))
    try await repository.awaitCoverWarmups()
  }
  @Test("persisted cover metadata survives repository restart") func restartCover() async throws {
    let folders = try LocalTestFolders(), dao = RepositoryImportedComicArchiveDao(), repository = folders.repository(dao: dao)
    let original = try await folders.zip("akira-001.cbz", entries: [("001.png", testPng), ("002.png", testWhitePng)])
    let first = try #require(try await repository.import(url: original))
    let entity = try #require(dao.getByItemId(first.id))
    #expect(entity.coverFileName != nil)
    #expect(FileManager.default.fileExists(atPath: try #require(first.coverUrl.flatMap(URL.init(string:))).path))
    let restarted = folders.repository(dao: dao); try await restarted.hydrate()
    let hydratedItems = restarted.getImportedItems()
    try #require(hydratedItems.count == 1)
    #expect(hydratedItems.first?.coverUrl == first.coverUrl)
    #expect(dao.getByItemId(first.id)?.coverFileName == entity.coverFileName)
    try await repository.awaitCoverWarmups()
    try await restarted.awaitCoverWarmups()
  }
  @Test("imported comic page preview is stored in persistent preview cache") func preview() async throws {
    let folders = try LocalTestFolders()
    let directory = folders.cache.appendingPathComponent("imported-preview-cache-test")
    let repository = folders.repository(preview: PersistentComicPagePreviewStore(rootDirectory: directory))
    let original = try await folders.zip("local-preview-cache.cbz", entries: [("001.png", testPng)])
    let item = try #require(try await repository.import(url: original))
    let preview = try await repository.comicPages.loadPagePreview(item: item,
      page: ComicPageSpec(id: "001.png", pageIndex: 0, contentDescription: "Local page 1"), options: ComicPagePreviewOptions())
    guard case .success = preview else { Issue.record("Expected successful preview"); return }
    #expect(try FileManager.default.contentsOfDirectory(at: directory, includingPropertiesForKeys: nil).contains { $0.isRegularLocalFile && $0.localFileSize > 0 })
    try await repository.awaitCoverWarmups()
  }
  @Test("reimport preserves existing epub cover when refreshed cover cannot be read") func preserveEpubCover() async throws {
    let folders = try LocalTestFolders(), dao = RepositoryImportedComicArchiveDao(), repository = folders.repository(dao: dao)
    let original = try await folders.zip("topic-of-cancer.epub", entries: epubEntries(title: "Tropic of Cancer", author: "Henry Miller"))
    let first = try #require(try await repository.import(url: original)), owned = try #require(repository.getDocumentUri(item: first))
    try await rewriteZip(owned, entries: epubEntries(title: "Tropic of Cancer", author: "Henry Miller", href: "images/missing-cover.jpg", cover: nil))
    let second = try #require(try await repository.import(url: owned))
    #expect(first.id == second.id); #expect(first.coverUrl == second.coverUrl); #expect(dao.getByItemId(second.id)?.coverFileName != nil)
    try await repository.awaitCoverWarmups()
  }
  @Test("hydration regenerates zero byte persisted cover files") func zeroCover() async throws {
    try await regenerateCover(temporary: false)
  }
  @Test("hydration ignores persisted temp cover files") func tempCover() async throws {
    try await regenerateCover(temporary: true)
  }
  private func regenerateCover(temporary: Bool) async throws {
    let folders = try LocalTestFolders(), dao = RepositoryImportedComicArchiveDao(), repository = folders.repository(dao: dao)
    let original = try await folders.zip("akira-001.cbz", entries: [("001.png", testPng)])
    let first = try #require(try await repository.import(url: original)), cover = try #require(first.coverUrl.flatMap(URL.init(string:)))
    if temporary {
      let temp = cover.deletingLastPathComponent().appendingPathComponent(first.id + ".orphan.jpg.tmp")
      try testWhitePng.write(to: temp); try FileManager.default.removeItem(at: cover)
      var entity = try #require(dao.getByItemId(first.id)); entity.coverFileName = temp.lastPathComponent
      try await dao.insertOrReplace(entity: entity)
    } else { try Data().write(to: cover); #expect(cover.localFileSize == 0) }
    let restarted = folders.repository(dao: dao); try await restarted.hydrate()
    for try await items in restarted.importedItemsFlow {
      if items.count == 1, let item = items.first, let url = item.coverUrl.flatMap(URL.init(string:)), url.localFileSize > 0, !url.lastPathComponent.hasSuffix(".tmp") {
        try #require(items.count == 1)
        #expect(item.id == first.id); #expect(dao.getByItemId(first.id)?.coverFileName?.hasSuffix(".tmp") == false)
        try await repository.awaitCoverWarmups(); try await restarted.awaitCoverWarmups(); return
      }
    }
    Issue.record("Cover regeneration ended without a valid cover")
  }
}
