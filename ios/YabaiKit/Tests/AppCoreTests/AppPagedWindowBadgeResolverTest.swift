import AppCore
import CoreModel
import DataRepository
import FeatureLibrary
import FeatureReaderCore
import Synchronization
import Testing

struct LibraryMemberLookup: ReadableItemLookup, LibraryShelvesInputSource {
  let members: [ReadableItem]
  var fail = false
  func getItemById(itemId: String) async throws -> ReadableItem? {
    if fail { throw PersistenceTestError.expected }
    return members.first { textEquals($0.id, itemId) }
  }
  func getItemsByIds(itemIds: [String]) async throws -> [ReadableItem] {
    if fail { throw PersistenceTestError.expected }
    return members.filter { ModelStringSet(itemIds).contains($0.id) }
  }
  func getSeriesMemberItems(item: ReadableItem) async throws -> [ReadableItem] {
    if fail { throw PersistenceTestError.expected }
    return members
  }
  func getMemberItemsForRoots(source: SourceType, rootIds: [String]) async throws -> [ReadableItem]
  {
    if fail { throw PersistenceTestError.expected }
    return members
  }
  func shelvesInputItems(source: SourceType) async throws -> [ReadableItem] { members }
}
private final class RecordingLocalCache: RemoteItemLocalStateCache {
  let calls = Mutex(0)
  func load(items: [ReadableItem]) -> RemoteItemLocalState? { nil }
  func store(items: [ReadableItem], state: RemoteItemLocalState) { calls.withLock { $0 += 1 } }
}
func akiraIssue(_ n: Int) -> ReadableItem {
  ReadableItem(
    id: "kavita:item:k-\(n)", sourceType: .KAVITA, libraryId: comicsID, remoteId: "k-\(n)",
    remoteFileType: "akira",
    title: "Akira \(n)", format: .CBZ, pageCount: 10,
    comicMetadata: .init(series: "Akira", issueTitle: "Akira \(n)"))
}

@MainActor struct AppPagedWindowBadgeResolverTest {
  private let one = akiraIssue(1), two = akiraIssue(2)
  private let book = ReadableItem(
    id: "kavita:item:book-1", sourceType: .KAVITA, libraryId: comicsID, remoteId: "book-1",
    title: "A Standalone Book", format: .EPUB, pageCount: 100)
  private var members: [ReadableItem] { [one, two, book] }
  @Test("resolves container badges from bounded progress, ratings and downloads")
  func resolvesContainerBadgesFromBoundedProgressRatingsAndDownloads() async throws {
    let roots = try deriveSeriesGrouping(sourceType: .KAVITA, items: members).rootItems
    let id = try #require(roots.first { $0.isSeriesContainer() }).id
    let h = try LibraryCatalogHarness(members, stored: [one.id, two.id])
    h.reader.store.progressByItemIdFlow.set([
      one.id: .init(
        itemId: one.id, locatorType: .PAGE, page: 9, isFinished: true, updatedAtEpochMillis: 10),
      two.id: .init(
        itemId: two.id, locatorType: .PAGE, page: 9, isFinished: true, updatedAtEpochMillis: 20),
    ])
    let resolver = AppPagedWindowBadgeResolver(
      readableItemLookup: LibraryMemberLookup(members: members), libraryStateAssembler: h.assembler,
      readerSessionStore: h.reader.store)
    let badges = try await resolver.resolve(
      source: .KAVITA, rootItems: roots, ratingByItemId: [one.id: 8, two.id: 10],
      downloadingItemIds: [])
    #expect(badges.displayProgressByItemId[id]?.isFinished == true)
    #expect(badges.displayProgressByItemId[id]?.lastReadAtEpochMillis == 20)
    #expect(badges.displayRatingByItemId[id]?.label == "Avg 4.5")
    #expect(badges.locallyAvailableItemIds.contains(id))
    #expect(badges.downloadActionAvailability.deletableDownloadedItemIds.contains(id))
    #expect(!badges.downloadActionAvailability.downloadableItemIds.contains(id))
    #expect(badges.displayProgressByItemId[book.id] == nil)
  }
  @Test("does not persist the window-scoped scan to the shared local-state cache")
  func doesNotPersistTheWindowScopedScanToTheSharedLocalStateCache() async throws {
    let roots = try deriveSeriesGrouping(sourceType: .KAVITA, items: members).rootItems
    let cache = RecordingLocalCache()
    let h = try LibraryCatalogHarness(members, stored: [one.id], cache: cache)
    let resolver = AppPagedWindowBadgeResolver(
      readableItemLookup: LibraryMemberLookup(members: members), libraryStateAssembler: h.assembler,
      readerSessionStore: h.reader.store)
    _ = try await resolver.resolve(
      source: .KAVITA, rootItems: roots, ratingByItemId: [:], downloadingItemIds: [])
    #expect(cache.calls.withLock { $0 } == 0)
  }
  @Test("empty window resolves to empty badges without touching sources")
  func emptyWindowResolvesToEmptyBadgesWithoutTouchingSources() async throws {
    let h = try LibraryCatalogHarness([])
    let resolver = AppPagedWindowBadgeResolver(
      readableItemLookup: LibraryMemberLookup(members: [], fail: true),
      libraryStateAssembler: .init(
        localDocumentRepository: h.documents, remoteDownloadDataSources: []),
      readerSessionStore: h.reader.store)
    let badges = try await resolver.resolve(
      source: .KAVITA, rootItems: [], ratingByItemId: [:], downloadingItemIds: [])
    #expect(badges.displayProgressByItemId.isEmpty)
    #expect(badges.locallyAvailableItemIds.isEmpty)
  }
}
