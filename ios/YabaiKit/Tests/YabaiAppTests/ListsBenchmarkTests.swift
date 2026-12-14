import AppCore
import CoreModel
import FeatureLists
import FeatureSettings
import Foundation
import Testing
@testable import YabaiApp

@MainActor @Suite(.enabled(if: ProcessInfo.processInfo.environment["YABAI_BENCHMARKS"] == "1"))
struct ListsBenchmarkTests {
  @Test func openLists() async throws {
    let catalog = try LaunchCatalog()
    let books = catalog.items.filter { !$0.isSeriesContainer() }
    var first: [LaunchSample] = []
    var second: [LaunchSample] = []
    try await withFrame { frame, _ in
      let graph = frame.graph
      let store = graph.stores.lists
      for i in 0..<20 {
        let size = 20 + i * 280 / 19
        let slice = books.dropFirst(i * 950).prefix(size)
        let id = try await store.createList(name: "Winter \(i)", items: Array(slice))
        if i < 3 { try await store.markOpened(listId: id) }
        else { try await store.setOrder(listId: id, order: .DateAdded) }
      }
      try await eventually {
        let user = graph.lists.lists.filter { $0.kind == .User }
        return user.count == 20 && user.filter(\.isReadingOrder).count == 3
          && user.allSatisfy { !$0.entries.isEmpty }
      }
      let ui = AppUiState(libraries: catalog.libraries, items: catalog.items, progressByItemId: catalog.progress)
      try await graph.lists.refreshCatalog(.init(stored: graph.lists.lists, storedShelves: [], uiState: ui))
      frame.select(.lists)
      for _ in 0..<3 {
        let host = ListHosts(library: frame.library)
        let start = LaunchTimer()
        host.update()
        first.append(start.stop())
        let screen = try #require(host.screen)
        #expect(screen.itemsById.count == 20_000)
        #expect(screen.presentations.count >= 22)
        #expect(screen.underWay != nil)
        let revision = screen.revision
        host.route.disappear()
        let reopen = LaunchTimer()
        host.update()
        second.append(reopen.stop())
        #expect(host.screen === screen)
        #expect(screen.revision == revision)
      }
    }
    LaunchSample.check("Lists first open", first, cpuLimit: .milliseconds(300))
    LaunchSample.check("Lists unchanged", second, cpuLimit: .milliseconds(20))
  }
}

extension ListsBenchmarkTests {
  private func serverInputs(_ stored: [UserList]) throws -> ListsCatalogInputs {
    let catalog = try LaunchCatalog()
    let chapters = catalog.items.filter { $0.sourceType == .KAVITA && !$0.isSeriesContainer() }
    let series = catalog.items.filter { $0.isSeriesContainer() }
    var shelves: [ServerShelf] = []
    for index in 0..<80 {
      shelves.append(ServerShelf(
        id: "reading:\(index)", sourceType: .KAVITA,
        remote: .init(remoteId: String(index), name: "List \(index)"),
        order: .Custom, hideFinished: false,
        itemIds: chapters.dropFirst(index * 200).prefix(200).map(\.id), isOrdered: true))
    }
    for index in 0..<10 {
      shelves.append(ServerShelf(
        id: "collection:\(index)", sourceType: .KAVITA,
        remote: .init(remoteId: String(index), name: "Collection \(index)"),
        order: .Title, hideFinished: false,
        itemIds: series.dropFirst(index * 100).prefix(100).map(\.id), kind: .ServerCollection))
    }
    let ui = AppUiState(libraries: catalog.libraries, items: catalog.items,
      progressByItemId: catalog.progress,
      connections: [.KAVITA: .init(source: .KAVITA, hasStoredSession: true)])
    return ListsCatalogInputs(stored: stored, storedShelves: shelves, uiState: ui)
  }

  @Test func serverListsRefreshAndSearch() async throws {
    var refresh: [LaunchSample] = []
    var covers: [LaunchSample] = []
    var search: [LaunchSample] = []
    try await withFrame { frame, _ in
      let model = frame.graph.lists
      try await eventually { model.lists.contains { $0.kind == .WantToRead } }
      try await model.refreshCatalog(serverInputs(model.lists))
      frame.select(.lists)
      let host = ListHosts(library: frame.library)
      host.update()
      let screen = try #require(host.screen)
      #expect(screen.catalog.server.map(\.entries.count) ==
        Array(repeating: 200, count: 80) + Array(repeating: 100, count: 10))
      #expect(screen.presentations.count == 92)
      for _ in 0..<3 {
        let previous = try #require(model.catalogData)
        try await model.refreshCatalog(serverInputs(model.lists))
        let replacement = try #require(model.catalogData)
        #expect(previous.lookup !== replacement.lookup)
        #expect(screen.itemsById == replacement.itemsById)
        let revision = screen.revision
        let publish = LaunchTimer()
        host.update()
        refresh.append(publish.stop())
        #expect(host.screen === screen)
        #expect(screen.revision == revision + 1)
        #expect(screen.presentations.count == 92)
        #expect(screen.itemsById.count == 20_000)
      }
      for _ in 0..<3 {
        let revision = screen.revision
        var extra = screen.itemsById
        extra["extra"] = ReadableItem(id: "extra", sourceType: .GRIMMORY, libraryId: "g",
                                      title: "Extra", format: .EPUB)
        let miss = LaunchTimer()
        try screen.update(catalog: screen.catalog, underWay: screen.underWay,
                          itemsById: extra, choices: screen.choices)
        covers.append(miss.stop())
        #expect(screen.revision == revision)
        #expect(screen.itemsById.count == 20_001)
        host.update()
        #expect(screen.itemsById.count == 20_000)
      }
      for _ in 0..<3 {
        let query = LaunchTimer()
        try screen.setQuery("List 1")
        search.append(query.stop())
        #expect(screen.searchResult.lists.count == 11)
        #expect(screen.searchResult.books.isEmpty)
        try screen.setQuery("")
      }
    }
    LaunchSample.check("Lists equal refresh", refresh, cpuLimit: .milliseconds(100))
    LaunchSample.check("Lists cover miss", covers, cpuLimit: .milliseconds(30))
    LaunchSample.check("Lists query", search, cpuLimit: .milliseconds(200))
  }
}
