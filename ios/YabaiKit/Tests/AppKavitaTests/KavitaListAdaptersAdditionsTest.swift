import CoreModel
import DataKavita
import FeatureLists
import Synchronization
import Testing

@testable import AppKavita

struct KavitaListAdaptersAdditionsTest {
  private let api = RecordingListsApi()
  private let store = FakeStore(savedKavitaSession())
  private var factory: ClosureKavitaApiFactory { ClosureKavitaApiFactory { _ in api } }

  @Test func addedReadingListsMapYearsOwnershipAndServerEntryPositions() async throws {
    let client = KavitaReadingListClientAdapter(
      kavitaApiFactory: factory, kavitaCredentialStore: store)
    #expect(client.isOrdered)
    #expect(client.kind == .ServerReadingList)
    let shelves = try #require(try await client.fetchShelves())
    #expect(shelves.map(\.shelf.isOwned) == [true, false])
    #expect(shelves.first?.shelf.startYear == 1998)
    #expect(shelves.first?.shelf.endYear == 2002)
    #expect(shelves.allSatisfy { $0.itemIds == nil })
    let ids = try await client.fetchItems(remoteId: "5")
    #expect(ids == ["kavita:item:99", "kavita:item:42"])
    try await client.move(remoteId: "5", itemId: "kavita:item:42", fromPosition: 7, toPosition: 0)
    try await client.setOnShelf(
      remoteId: "5", itemIds: ["local:42", "kavita:item:42"], onShelf: false)
    try await client.setOnShelf(remoteId: "5", itemIds: ids, onShelf: true)
    #expect(api.writes.withLock { $0 } == ["move 5 e2 1 0", "remove 5 e2", "add 5 99", "add 5 42"])
  }

  @Test func addedCollectionsMapSeriesAndSendCurrentCollectionOnRemoval() async throws {
    let client = KavitaCollectionClientAdapter(
      kavitaApiFactory: factory, kavitaCredentialStore: store)
    #expect(client.kind == .ServerCollection)
    let shelves = try #require(try await client.fetchShelves())
    #expect(shelves.map(\.shelf.isOwned) == [true, false, false])
    #expect(shelves.allSatisfy { $0.itemIds == nil })
    let ids = try await client.fetchItems(remoteId: "9")
    #expect(ids == ["kavita:series:kavita:library:5::12"])
    try await client.setOnShelf(remoteId: "9", itemIds: ids + ["bad", "bad::"], onShelf: false)
    #expect(api.writes.withLock { $0 } == ["remove series 9 12"])
    await #expect(throws: KavitaError("Series go into a Kavita collection from Kavita.")) {
      try await client.setOnShelf(remoteId: "9", itemIds: ids, onShelf: true)
    }
    await #expect(throws: KavitaError("Collections are made in Kavita.")) {
      try await client.createShelf(name: "New")
    }
  }

  @Test func addedWantToReadReadsSeriesAndPreservesWriteOrder() async throws {
    let client = KavitaWantToReadAdapter(kavitaApiFactory: factory, kavitaCredentialStore: store)
    #expect(client.seriesIdOf(kavitaCatalogItem()) == "12")
    #expect(client.seriesIdOf(sampleItem(format: .CBZ, isLocalImport: true)) == nil)
    try await client.add(seriesIds: ["12", "7", "12"])
    try await client.remove(seriesIds: ["7"])
    try await store.clear()
    try await client.add(seriesIds: ["13"])
    #expect(api.writes.withLock { $0 } == ["want 12 7", "unwant 7"])
  }
}

private final class RecordingListsApi: StubKavitaApi, KavitaListsApi {
  var lists: any KavitaListsApi { self }
  let writes = Mutex<[String]>([])
  private let collection = KavitaCollection(
    id: "9", title: "Series", summary: "Current", promoted: true, coverImageLocked: true,
    itemCount: 1, ownerUserName: "READER")

  func getCollections(accessToken: String) async throws -> [KavitaCollection] {
    #expect(accessToken == "saved-access-token")
    return [
      collection, .init(id: "10", title: "Other", promoted: true),
      .init(id: "11", title: "Plus", ownerUserName: "reader", isFromKavitaPlus: true),
    ]
  }

  func getCollectionSeries(accessToken: String, collectionId: String) async throws
    -> [KavitaCollectionSeries]
  {
    [.init(seriesId: "12", libraryId: "5")]
  }

  func removeSeriesFromCollection(
    accessToken: String, collection: KavitaCollection, seriesIds: [String]
  ) async throws {
    #expect(collection == self.collection)
    writes.withLock {
      $0.append("remove series \(collection.id) " + seriesIds.joined(separator: " "))
    }
  }

  func getReadingLists(accessToken: String) async throws -> [KavitaReadingList] {
    #expect(accessToken == "saved-access-token")
    return [
      .init(
        id: "5", title: "Ours", itemCount: 2, promoted: true, ownerUserName: "Reader",
        startingYear: 1998, endingYear: 2002),
      .init(id: "6", title: "Theirs", itemCount: 0, promoted: true, ownerUserName: nil),
    ]
  }

  func getReadingListEntries(accessToken: String, readingListId: String) async throws
    -> [KavitaReadingListEntry]
  {
    [.init(id: "e1", order: 0, chapterId: "99"), .init(id: "e2", order: 1, chapterId: "42")]
  }

  func addChapterToReadingList(accessToken: String, readingListId: String, chapterId: String)
    async throws
  {
    writes.withLock { $0.append("add \(readingListId) \(chapterId)") }
  }

  func removeReadingListEntry(accessToken: String, readingListId: String, entryId: String)
    async throws
  {
    writes.withLock { $0.append("remove \(readingListId) \(entryId)") }
  }

  func moveReadingListEntry(
    accessToken: String, readingListId: String, entryId: String, fromPosition: Int, toPosition: Int
  ) async throws {
    writes.withLock { $0.append("move \(readingListId) \(entryId) \(fromPosition) \(toPosition)") }
  }

  func addToWantToRead(accessToken: String, seriesIds: [String]) async throws {
    #expect(accessToken == "saved-access-token")
    writes.withLock { $0.append("want " + seriesIds.joined(separator: " ")) }
  }
  func removeFromWantToRead(accessToken: String, seriesIds: [String]) async throws {
    writes.withLock { $0.append("unwant " + seriesIds.joined(separator: " ")) }
  }

  func renameCollection(accessToken: String, collection: KavitaCollection, title: String)
    async throws
  {
    throw KavitaError("Unexpected rename")
  }
  func deleteCollection(accessToken: String, collectionId: String) async throws {
    throw KavitaError("Unexpected delete")
  }
  func createReadingList(accessToken: String, title: String) async throws -> KavitaReadingList {
    throw KavitaError("Unexpected create")
  }
  func renameReadingList(accessToken: String, readingListId: String, title: String) async throws {
    throw KavitaError("Unexpected rename")
  }
  func deleteReadingList(accessToken: String, readingListId: String) async throws {
    throw KavitaError("Unexpected delete")
  }
}
