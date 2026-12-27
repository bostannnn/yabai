import AppCore
import CoreDatabase
import CoreModel
@testable import DataLocal
import DataRepository
import FeatureReaderComics
import FeatureReaderCore
import FeatureReaderPDF
@testable import FeatureReaderEPUB
import FeatureLibrary
import Foundation
import Testing
@testable import YabaiApp

@Suite @MainActor struct SyntheticLibrarySeederTests {
  @Test func parsesOnlyAnExplicitPositiveCount() {
    let flag = "-YabaiSeedSyntheticLibrary"
    for arguments in [[], [flag], [flag, "0"], [flag, "-1"], [flag, "1.5"], [flag, "100001"],
                      [flag, String(repeating: "9", count: 40)], ["-Other", "20000"]] {
      #expect(SyntheticLibrarySeeder.count(in: arguments) == nil)
    }
    #expect(SyntheticLibrarySeeder.count(in: ["app", flag, "20000", "-Other"]) == 20_000)
    #expect(SyntheticLibrarySeeder.count(in: [flag, "1"]) == 1)
  }

  @Test func seedsBothOfflineCatalogsBeforeHydration() async throws {
    let box = Sandbox()
    var config = box.config
    config.syntheticLibraryCount = 2_000
    config.syntheticStartOnKavita = true
    let graph = try await YabaiAppGraph(configuration: config)
    defer { graph.cancel() }
    let defaults = UserDefaults(suiteName: config.suiteName("first_launch"))
    #expect(!SourceStartRoute(preferences: defaults).resolved)
    graph.owner.openLibrarySource(.LOCAL)
    try await graph.start()
    #expect(SourceStartRoute(preferences: defaults).resolved)
    try await eventually {
      let ui = graph.owner.uiState
      return ui.sourceItems.count == 1_000 && ui.libraryShelvesState.continueReading.count == 24
        && ui.hydratedSources.count == SourceType.allCases.count
    }
    let ui = graph.owner.uiState
    #expect(ui.topLevel == .Library && ui.selectedSource == .KAVITA)
    #expect(ui.orderedRemoteConnections().allSatisfy { !$0.hasStoredSession })
    #expect(ui.libraryCatalogKind() == .Books)
    #expect(ui.shouldShowLibraryShelves)
    let finished = ui.sourceItems.filter { ui.progressByItemId[$0.id].readingStatus() == .FINISHED }
    #expect(finished.count == 97)
    #expect(ui.libraryShelvesState.pile.count == libraryPileMost)
    let reading = ui.libraryShelvesState.continueReading
    #expect(reading.first?.item.title == "The Lighthouse at the Far End of the Northern Passage")
    #expect(reading.dropFirst().first?.item.title.hasPrefix("A Natural History of the Islands") == true)
    for source in [SourceType.KAVITA, .GRIMMORY] {
      let catalog = try await graph.stores.remoteCatalog.getItemsForSourceType(sourceType: source)
      #expect(catalog.count == 1_000)
      let latest = try #require(catalog.max { ($0.addedAtEpochMillis ?? 0) < ($1.addedAtEpochMillis ?? 0) })
      #expect(latest.title.utf16.count >= 40)
      #expect(latest.bookMetadata?.primaryAuthor() != nil)
      if source == .KAVITA {
        #expect(catalog.filter { $0.kavitaCatalogSeriesKey() == latest.kavitaCatalogSeriesKey() }.count == 4)
      }
      let window = graph.owner.libraryGridPagingData(source: source, sortMode: .LAST_READ, filters: .init())
      try await window.refresh()
      // Last read pages have no placeholders. Check the full order separately.
      let ids = try await graph.stores.remoteCatalog.orderedGridRootIds(
        source: source, sortMode: .LAST_READ, limit: 1_001)
      #expect(ids.count == 1_000)
      #expect(window.canLoadMore)
      #expect(window.loadedItems.first?.id == latest.id)
    }
    graph.owner.openLibrarySource(.GRIMMORY)
    try await eventually {
      let ui = graph.owner.uiState
      return ui.sourceItems.count == 1_000 && ui.sourceItems.first?.sourceType == .GRIMMORY
        && ui.libraryShelvesState.continueReading.first?.item.sourceType == .GRIMMORY
    }
    try await stop(graph)
  }

  @Test func allReaderFilesAreCompleteBeforeTheCatalogTransaction() async throws {
    let box = Sandbox()
    let graph = try await YabaiAppGraph(configuration: box.config)
    defer { graph.cancel() }
    let dao = graph.stores.remoteDao
    let imports = ImportedComicArchiveDao(database: dao.database)
    let books = SyntheticReaderBooks()
    do {
      _ = try await books.seed(into: graph.stores.documents,
        progress: ReadingProgressDao(database: dao.database), epoch: 42) {
          #expect(try await readZipEntryBytes(url: books.book, entryName: "chapter8.xhtml") != nil)
          #expect(try await readZipEntryBytes(url: books.comic, entryName: "40.png") != nil)
          #expect(try await renderPdfPage(documentUri: books.pdf, pageIndex: 29, targetLongEdgePx: 120).ready?.pageIndex == 29)
          #expect(try await dao.getItems().isEmpty)
          #expect(try await imports.getAll().isEmpty)
          throw CancellationError()
        }
      Issue.record("Expected interruption before inserting the catalog")
    } catch is CancellationError {}
    #expect(!FileManager.default.fileExists(atPath: books.book.path))
    #expect(!FileManager.default.fileExists(atPath: books.comic.path))
    #expect(!FileManager.default.fileExists(atPath: books.pdf.path))
    #expect(try await dao.getItems().isEmpty)
    #expect(try await imports.getAll().isEmpty)
    let seed = SyntheticLibrarySeeder(count: 9, firstLaunchSuite: box.config.suiteName("first_launch"))
    try await seed.run(stores: graph.stores, owner: graph.owner)
    #expect(try await dao.getItems().count == 9)
    #expect(try await imports.getAll().count == 3)
    try await stop(graph)
  }

  @Test func localBooksOpenFromThePile() async throws {
    let box = Sandbox()
    var config = box.config
    config.syntheticLibraryCount = 9
    let graph = try await YabaiAppGraph(configuration: config)
    defer { graph.cancel() }
    try await graph.start()
    // The seed writes three real books (a 40-page CBZ and a 30-page PDF drawn with Core Graphics): allow a loaded Mac.
    try await eventually(timeout: .seconds(30)) { graph.owner.uiState.libraryShelvesState.continueReading.count == 3 }
    let ui = graph.owner.uiState
    #expect(ui.selectedSource == .LOCAL && ui.shouldShowLibraryShelves)
    let books = ui.libraryShelvesState.pile.map(\.item)
    #expect(books == ui.libraryShelvesState.continueReading.map(\.item))
    #expect(books.allSatisfy { $0.isLocalImport && $0.sourceType == .LOCAL })
    #expect(books.map(\.id) == ["comic-bceb809c", "document-f60b1a8c", "document-ec275520"])
    let comic = try #require(books.first)
    let epub = try #require(books.first { $0.format == .EPUB })
    let pdf = try #require(books.last)
    let documents = graph.stores.documents
    #expect(documents.getImportedItems().count == 3)
    for book in books {
      let url = try #require(documents.getDocumentUri(item: book))
      #expect(url.deletingLastPathComponent().standardizedFileURL == config.documents.standardizedFileURL)
      #expect(FileManager.default.fileExists(atPath: url.path))
    }
    #expect(pdf.format == .PDF && pdf.title == "Channel Markers")
    let pdfURL = try #require(documents.getDocumentUri(item: pdf))
    let place = try #require(graph.stores.sessions.getProgress(item: pdf))
    #expect(place.locatorType == .PERCENT && !place.isFinished)
    #expect(place.percent == 1.0 / 30)
    #expect(initialPdfPageIndex(savedProgress: place, pageCount: 30, openMode: .Default) == 0)
    #expect(try await inspectPdfDocument(item: pdf, documentUri: pdfURL) == .Ready(pageCount: 30))
    for (index, width, height) in [(0, 612, 792), (1, 396, 792), (2, 792, 612), (29, 612, 792)] {
      let result = try await renderPdfPage(documentUri: pdfURL, pageIndex: index, targetLongEdgePx: 792)
      let page = try #require(result.ready)
      #expect(page.pageIndex == index && page.bitmap.width == width && page.bitmap.height == height)
    }

    #expect(comic.format == .CBZ && comic.pageCount == 40)
    #expect(graph.stores.comicSession.loadPage(item: comic) == 11)
    let source = documents.comicPages
    let pages = source.getPages(item: comic)
    #expect(pages.map(\.id) == (1...40).map { String(format: "%02d.png", $0) })
    for page in pages {
      let result = try await source.loadPageImage(item: comic, page: page, priority: .Visible)
      let image = try #require(result.image)
      #expect(image.width < image.height)
    }

    #expect(epub.format == .EPUB && epub.title == "Harbour Lights")
    let url = try #require(documents.getDocumentUri(item: epub))
    let copy = try await prepareImportedEpubFile(cachesDirectory: config.caches, item: epub, documentUri: url)
    let metadata = try await extractEpubMetadata(url: copy)
    #expect(metadata != nil && epub.bookMetadata?.primaryAuthor() == "Clara North")
    let opf = try #require(try await readZipEntryBytes(url: copy, entryName: "package.opf"))
    let package = try #require(parseXmlDocument(opf))
    let manifest = package.manifestItemElements()
    let toc = try #require(manifest.first { $0.attribute("properties") == "nav" })
    let nav = try #require(try await readZipEntryBytes(url: copy, entryName: toc.attribute("href")))
    let navigation = try #require(parseXmlDocument(nav))
    let links = navigation.elementsByLocalName("a").map { EpubLink(href: $0.attribute("href"), title: $0.textContent) }
    let spine = try package.elementsByLocalName("itemref").map { ref in
      let item = try #require(manifest.first { $0.attribute("id") == ref.attribute("idref") })
      return EpubLink(href: item.attribute("href"), mediaType: item.attribute("media-type"))
    }
    #expect(spine.count == 8)
    #expect(links.map(\.href) == spine.map(\.href))
    for link in spine {
      let bytes = try #require(try await readZipEntryBytes(url: copy, entryName: link.href))
      let chapter = try #require(parseXmlDocument(bytes))
      #expect(chapter.textContent.utf8.count > 6_000)
    }
    let progress = try #require(graph.stores.sessions.getProgress(item: epub))
    let saved = try #require(progress.toReadiumLocator())
    let model = EpubPublicationModel(readingOrder: spine, tableOfContents: links)
    let restored = try #require(model.resolveEpubRestoredLocator(saved))
    #expect(restored.href == "chapter3.xhtml" && restored.locations.progression == 0)
    #expect(model.buildEpubBookProgress().tocEntries.currentEpubChapterTitle(
      currentProgress: progress.percent ?? 0, currentHref: restored.href) == "Chapter 3")
    try await stop(graph)
  }

  @Test(arguments: [false, true]) func relaunchRefusesASecondSeed(startOnKavita: Bool) async throws {
    let box = Sandbox()
    var config = box.config
    config.syntheticLibraryCount = 9
    config.syntheticStartOnKavita = startOnKavita
    let first = try await YabaiAppGraph(configuration: config)
    defer { first.cancel() }
    try await first.start()
    // Mirror UnifiedReaderRoute once both absent sessions become known.
    first.owner.recordConnectedSources([])
    let original = try await first.stores.remoteDao.getItems()
    #expect(original.count == 9)
    try await stop(first)
    config.syntheticLibraryCount = 20
    config.syntheticStartOnKavita.toggle()
    let second = try await YabaiAppGraph(configuration: config)
    defer { second.cancel() }
    try await second.start()
    #expect(try await second.stores.remoteDao.getItems() == original)
    #expect(second.owner.uiState.selectedSource == (startOnKavita ? .KAVITA : .LOCAL))
    try await eventually {
      second.owner.uiState.sourceItems.count == (startOnKavita ? 5 : 3)
        && second.stores.documents.isHydratedFlow.value
    }
    #expect(second.stores.documents.getImportedItems().count == 3)
    try await stop(second)
  }

  @Test func refusesLocalImportsOutsideTheRemoteCatalog() async throws {
    let box = Sandbox()
    let graph = try await YabaiAppGraph(configuration: box.config)
    defer { graph.cancel() }
    let dao = graph.stores.remoteDao
    let imports = ImportedComicArchiveDao(database: dao.database)
    try await imports.insertOrReplace(entity: .init(
      itemId: "local", documentUri: "file:///example.cbz", displayName: "example.cbz",
      title: "Example", coverFileName: nil, format: "CBZ", pageCount: 1,
      pageEntryNamesJson: #"["page.jpg"]"#, author: nil, series: nil, issueTitle: nil,
      volume: nil, issueNumber: nil, updatedAtEpochMillis: 42))
    let seed = SyntheticLibrarySeeder(count: 10, firstLaunchSuite: box.config.suiteName("first_launch"))
    try await seed.run(stores: graph.stores, owner: graph.owner)
    #expect(try await dao.getItems().isEmpty)
    #expect(try await imports.getAll().map(\.itemId) == ["local"])
    #expect(graph.stores.documents.getImportedItems().isEmpty)
    try await stop(graph)
  }

  @Test func refusesEvenOneExistingItemBeforeObservation() async throws {
    let box = Sandbox()
    var config = box.config
    config.syntheticLibraryCount = 2_000
    config.syntheticStartOnKavita = true
    let graph = try await YabaiAppGraph(configuration: config)
    defer { graph.cancel() }
    let existing = ReadableItem(
      id: "real", sourceType: .GRIMMORY, libraryId: "personal", title: "My book", format: .EPUB
    ).toEntity(updatedAtEpochMillis: 42)
    try await graph.stores.remoteDao.insertOrReplaceItems(items: [existing])
    graph.owner.openLibrarySource(.GRIMMORY)
    try await graph.start()
    #expect(try await graph.stores.remoteDao.getItems() == [existing])
    #expect(try await graph.stores.remoteDao.getLibraries().isEmpty)
    #expect(graph.stores.documents.getImportedItems().isEmpty)
    #expect(graph.owner.uiState.selectedSource == .GRIMMORY)
    let defaults = UserDefaults(suiteName: config.suiteName("first_launch"))
    #expect(!SourceStartRoute(preferences: defaults).resolved)
    try await stop(graph)
  }
}
