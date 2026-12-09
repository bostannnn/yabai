import CoreDatabase
import CoreModel
import Foundation
import Synchronization
import Testing

@testable import FeatureLibrary

struct BookDescriptionRepositoryTest {
  private let book = ReadableItem(
    id: "grimmory:item:12", sourceType: .GRIMMORY, libraryId: "grimmory:library:4", remoteId: "12",
    title: "Glass Meridian", format: .EPUB)
  @Test("the catalog's whole description wins and the server is not asked") func test0()
    async throws
  {
    let store = FakeItemDetailsStore(catalog: [book.id: "The whole description."])
    let source = FakeDescriptionSource(FetchedDescription("From the server"))
    let repository = BookDescriptionRepository(details: store, sourceFor: { _ in source })
    #expect(
      try await repository.description(book.copy { $0.description = "The whole" })
        == "The whole description.")
    #expect(source.calls == 0)
  }
  @Test("a description the catalog leaves out is fetched once and kept") func test1() async throws {
    let store = FakeItemDetailsStore()
    let source = FakeDescriptionSource(FetchedDescription("When the great lens cracks."))
    let repository = BookDescriptionRepository(
      details: store, sourceFor: { _ in source }, nowEpochMillis: { 1000 })
    #expect(try await repository.description(book) == "When the great lens cracks.")
    #expect(try await repository.description(book) == "When the great lens cracks.")
    #expect(source.calls == 1)
    #expect(
      try await store.get(book.id)
        == ItemDetailsEntity(
          itemId: book.id, description: "When the great lens cracks.", updatedAtEpochMillis: 1000))
  }
  @Test("a server with no description is remembered as none") func test2() async throws {
    let source = FakeDescriptionSource(FetchedDescription(nil))
    let repository = BookDescriptionRepository(
      details: FakeItemDetailsStore(), sourceFor: { _ in source })
    #expect(try await repository.description(book) == nil)
    #expect(try await repository.description(book) == nil)
    #expect(source.calls == 1)
  }
  @Test("an old answer is asked again, and kept when the server can't be reached") func test3()
    async throws
  {
    let store = FakeItemDetailsStore()
    try await store.put(
      ItemDetailsEntity(itemId: book.id, description: "Kept from before.", updatedAtEpochMillis: 0))
    let source = FakeDescriptionSource(nil)
    let repository = BookDescriptionRepository(
      details: store, sourceFor: { _ in source }, nowEpochMillis: { 31 * 24 * 60 * 60 * 1000 })
    #expect(try await repository.description(book) == "Kept from before.")
    #expect(source.calls == 1)
  }
  @Test("a source without a server gives the library's description") func test4() async throws {
    let local = book.copy {
      $0.id = "local:item:1"
      $0.sourceType = .LOCAL
      $0.description = "From the file."
    }
    let repository = BookDescriptionRepository(
      details: FakeItemDetailsStore(), sourceFor: { _ in nil })
    #expect(try await repository.description(local) == "From the file.")
  }
  @Test("a failing store gives the library's description") func test5() async throws {
    let repository = BookDescriptionRepository(
      details: FakeItemDetailsStore(failure: true), sourceFor: { _ in nil })
    #expect(
      try await repository.description(book.copy { $0.description = "The whole" }) == "The whole")
  }
}
private final class FakeItemDetailsStore: ItemDetailsStore {
  let catalog: ModelStringMap<String>
  let failure: Bool
  private let details = Mutex(ModelStringMap<ItemDetailsEntity>())
  init(catalog: ModelStringMap<String> = [:], failure: Bool = false) {
    self.catalog = catalog
    self.failure = failure
  }
  func catalogDescription(_ itemId: String) async throws -> String? {
    if failure { throw CocoaError(.fileReadUnknown) }
    return catalog[itemId]
  }
  func get(_ itemId: String) async throws -> ItemDetailsEntity? { details.withLock { $0[itemId] } }
  func put(_ detail: ItemDetailsEntity) async throws {
    details.withLock { $0[detail.itemId] = detail }
  }
}
private final class FakeDescriptionSource: RemoteBookDescriptionSource {
  let answer: FetchedDescription?
  private let count = Mutex(0)
  var calls: Int { count.withLock { $0 } }
  init(_ answer: FetchedDescription?) { self.answer = answer }
  func fetch(_ item: ReadableItem) async throws -> FetchedDescription? {
    count.withLock { $0 += 1 }
    return answer
  }
}

struct BookDescriptionRepositoryAddedTest {
  @Test("Added: cancellation is rethrown for both Swift and URLSession errors")
  func cancellation() async throws {
    let item = ReadableItem(
      id: "item", sourceType: .LOCAL, libraryId: "library", title: "Book", format: .EPUB,
      description: "fallback")
    for urlError in [false, true] {
      let repository = BookDescriptionRepository(
        details: CancellingDetailsStore(urlError: urlError), sourceFor: { _ in nil })
      let task = Task { try await repository.description(item) }
      do {
        _ = try await task.value
        Issue.record("Cancellation must not return the fallback")
      } catch is CancellationError {
        // Both the explicit exception and a cancelled URL request must arrive here.
      }
    }
  }
}
private struct CancellingDetailsStore: ItemDetailsStore {
  let urlError: Bool
  func catalogDescription(_ itemId: String) async throws -> String? {
    if urlError {
      withUnsafeCurrentTask { $0?.cancel() }
      throw URLError(.cancelled)
    }
    throw CancellationError()
  }
  func get(_ itemId: String) async throws -> ItemDetailsEntity? { nil }
  func put(_ details: ItemDetailsEntity) async throws {}
}
