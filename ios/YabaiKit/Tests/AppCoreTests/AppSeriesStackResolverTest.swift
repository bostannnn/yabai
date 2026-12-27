import AppCore
import CoreDatabase
import CoreModel
import DataRepository
import FeatureLibrary
import FeatureReaderCore
import Synchronization
import Testing

private final class StackLookup: ReadableItemLookup {
  let catalog: DatabaseRemoteCatalogRepository
  let windows = Mutex<[[String]]>([])
  let batches = Mutex<[[String]]>([])

  init() throws {
    catalog = DatabaseRemoteCatalogRepository(
      remoteCatalogDao: RemoteCatalogDao(database: try UnifiedReaderDatabaseFactory.inMemory()))
  }

  func getMemberItemsForRoots(source: SourceType, rootIds: [String]) async throws -> [ReadableItem] {
    windows.withLock { $0.append(rootIds) }
    return try await catalog.getMemberItemsForRoots(source: source, rootIds: rootIds)
  }

  func getItemsByIds(itemIds: [String]) async throws -> [ReadableItem] {
    batches.withLock { $0.append(itemIds) }
    return try await catalog.getItemsByIds(itemIds: itemIds)
  }

  func getItemById(itemId: String) async throws -> ReadableItem? {
    Issue.record("Unexpected single lookup")
    return nil
  }

  func getSeriesMemberItems(item: ReadableItem) async throws -> [ReadableItem] {
    Issue.record("Unexpected per-root lookup")
    return []
  }
}

@MainActor struct AppSeriesStackResolverTest {
  @Test func oneDatabaseWindowHydratesNumbersAndJacketsForBothRoots() async throws {
    let lookup = try StackLookup()
    let members = [10, 4, 1, 2, 20].map { number in
      akiraIssue(number).copy {
        $0.title = "Same title"
        $0.remoteFileType = number == 20 ? "solo" : "akira"
        $0.comicMetadata?.issueNumber = String(number)
        $0.coverUrl = "https://example.invalid/\(number)"
      }
    }
    try await lookup.catalog.replaceSourceCatalog(
      sourceType: .KAVITA, libraries: [comicsLibrary.toEntity()],
      items: members.map { $0.toEntity(updatedAtEpochMillis: 1) })
    let roots = try deriveSeriesGrouping(sourceType: .KAVITA, items: members).rootItems
    let h = try LibraryCatalogHarness(members)
    defer { h.scope.cancel() }
    let one = akiraIssue(1)
    h.reader.store.progressByItemIdFlow.set([
      one.id: .init(itemId: one.id, locatorType: .PAGE, page: 9, isFinished: true, updatedAtEpochMillis: 10)
    ])
    let resolver = AppSeriesStackResolver(readableItemLookup: lookup, libraryStateAssembler: h.assembler,
                                           readerSessionStore: h.reader.store)
    let result = try await resolver.resolve(roots: roots + [one])
    #expect(result.count == 2)
    let main = try #require(roots.first { $0.issueCount == 4 })
    let solo = try #require(roots.first { $0.issueCount == 1 })
    let stack = try #require(result[main.id])
    #expect(stack.front.comicMetadata?.issueNumber == "2")
    #expect(stack.front.coverUrl == "https://example.invalid/2")
    #expect(stack.behind.map(\.id) == [akiraIssue(4).id, akiraIssue(10).id])
    #expect(result[solo.id]?.front.coverUrl == "https://example.invalid/20")
    #expect(result[solo.id]?.behind.isEmpty == true)
    #expect(lookup.windows.withLock { $0 } == [roots.map(\.id)])
    let batches = lookup.batches.withLock { $0 }
    #expect(batches.count == 1 && batches.first?.sorted() == members.map(\.id).sorted())
  }
}
