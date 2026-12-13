import AppCore
import CoreDatabase
import CoreModel
import DataRepository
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
    #expect(ui.libraryShelvesState.recentlyFinished.count == 97)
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

  @Test func relaunchRefusesASecondSeed() async throws {
    let box = Sandbox()
    var config = box.config
    config.syntheticLibraryCount = 9
    let first = try await YabaiAppGraph(configuration: config)
    defer { first.cancel() }
    try await first.start()
    // Mirror UnifiedReaderRoute once both absent sessions become known.
    first.owner.recordConnectedSources([])
    let original = try await first.stores.remoteDao.getItems()
    #expect(original.count == 9)
    try await stop(first)
    config.syntheticLibraryCount = 20
    let second = try await YabaiAppGraph(configuration: config)
    defer { second.cancel() }
    try await second.start()
    #expect(try await second.stores.remoteDao.getItems() == original)
    #expect(second.owner.uiState.selectedSource == .KAVITA)
    try await eventually { second.owner.uiState.sourceItems.count == 5 }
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
    try await seed.run(dao: dao, owner: graph.owner)
    #expect(try await dao.getItems().isEmpty)
    #expect(try await imports.hasAny())
    try await stop(graph)
  }

  @Test func refusesEvenOneExistingItemBeforeObservation() async throws {
    let box = Sandbox()
    var config = box.config
    config.syntheticLibraryCount = 2_000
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
    #expect(graph.owner.uiState.selectedSource == .GRIMMORY)
    let defaults = UserDefaults(suiteName: config.suiteName("first_launch"))
    #expect(!SourceStartRoute(preferences: defaults).resolved)
    try await stop(graph)
  }
}
