import CoreDatabase
import CoreModel
import DataRepository
import Testing

struct RemoteCatalogRefreshTest {
  @Test("plan is null when every book and library matches what is stored")
  func planIsNullWhenEveryBookAndLibraryMatchesWhatIsStored() {
    let plan = planRemoteCatalogRefresh(
      sourceType: .GRIMMORY, libraries: [refreshLibrary().toEntity()],
      items: [book("2"), book("1")].map { $0.toEntity(updatedAtEpochMillis: 999) },
      stored: storedCatalog([book("1"), book("2")], 100))
    #expect(plan == nil)
  }
  @Test("plan writes only the new and changed books and removes the ones the server dropped")
  func planWritesOnlyTheNewAndChangedBooksAndRemovesTheOnesTheServerDropped() throws {
    let plan = try #require(
      planRemoteCatalogRefresh(
        sourceType: .GRIMMORY, libraries: [refreshLibrary().toEntity()],
        items: [
          book("1"),
          book("2").copy {
            $0.bookMetadata = BookMetadata(author: "Author 2", genres: ["Mystery"])
          }, book("4"),
        ]
        .map { $0.toEntity(updatedAtEpochMillis: 999) },
        stored: storedCatalog([book("1"), book("2"), book("3")], 100)))
    #expect(plan.upsertItems.map(\.id) == [book("2").id, book("4").id])
    #expect(plan.removeItemIds == [book("3").id])
    #expect(plan.libraries == [refreshLibrary().toEntity()])
  }
  @Test("plan writes the libraries when only a library changed")
  func planWritesTheLibrariesWhenOnlyALibraryChanged() throws {
    let plan = try #require(
      planRemoteCatalogRefresh(
        sourceType: .GRIMMORY, libraries: [refreshLibrary("Novels").toEntity()],
        items: [book("1").toEntity(updatedAtEpochMillis: 999)],
        stored: storedCatalog([book("1")], 100)))
    #expect(plan.upsertItems.isEmpty)
    #expect(plan.removeItemIds.isEmpty)
    #expect(plan.libraries.count == 1)
    #expect(plan.libraries.first?.title == "Novels")
  }
  @Test("a refresh that finds nothing new writes nothing and says so")
  func aRefreshThatFindsNothingNewWritesNothingAndSaysSo() async throws {
    let writer = RecordingCatalogWriter(stored: storedCatalog([book("1"), book("2")], 100))
    var pushed: [ReadableItem] = []
    let outcome = try await finalize(writer, books: [book("1"), book("2")], writeOnlyChanges: true)
    { pushed = $0 }
    #expect(!outcome.hasCatalogChanges)
    #expect(writer.state.value.replaceCalls == 0)
    #expect(writer.state.value.deltas == [])
    #expect(pushed == [book("1"), book("2")])
    #expect(outcome.itemCount == 2)
  }
  @Test("a refresh that finds a new book writes only that book")
  func aRefreshThatFindsANewBookWritesOnlyThatBook() async throws {
    let writer = RecordingCatalogWriter(stored: storedCatalog([book("1")], 100))
    let outcome = try await finalize(writer, books: [book("1"), book("2")], writeOnlyChanges: true)
    #expect(outcome.hasCatalogChanges)
    #expect(writer.state.value.replaceCalls == 0)
    #expect(writer.state.value.deltas.count == 1)
    #expect(writer.state.value.deltas.first?.upsertItems.map(\.id) == [book("2").id])
    #expect(writer.state.value.deltas.first?.removeItemIds.isEmpty == true)
  }
  @Test("a refresh replaces the catalog whole when the writer can't give its rows")
  func aRefreshReplacesTheCatalogWholeWhenTheWriterCantGiveItsRows() async throws {
    let writer = RecordingCatalogWriter()
    let outcome = try await finalize(writer, books: [book("1")], writeOnlyChanges: true)
    #expect(outcome.hasCatalogChanges)
    #expect(writer.state.value.replaceCalls == 1)
    #expect(writer.state.value.deltas.isEmpty)
  }
  @Test("a sync replaces the catalog whole even when nothing changed")
  func aSyncReplacesTheCatalogWholeEvenWhenNothingChanged() async throws {
    let writer = RecordingCatalogWriter(stored: storedCatalog([book("1")], 100))
    let outcome = try await finalize(writer, books: [book("1")], writeOnlyChanges: false)
    #expect(outcome.hasCatalogChanges)
    #expect(writer.state.value.replaceCalls == 1)
    #expect(writer.state.value.storedReads == 0)
  }
  private func finalize(
    _ writer: RecordingCatalogWriter, books: [ReadableItem], writeOnlyChanges: Bool,
    onPush: ([ReadableItem]) -> Void = { _ in }
  ) async throws -> RemoteCatalogSyncOutcome<Void> {
    try await finalizeRemoteCatalogSync(
      sourceType: .GRIMMORY,
      fetch: RemoteCatalogFetch(libraries: [refreshLibrary()], entries: books),
      remoteCatalogWriter: writer,
      progressSyncStore: nil, nowEpochMillis: 999, onProgress: { _, _ in }, savingMessage: "Saving",
      applyingProgressMessage: "Applying", itemOf: { $0 }, progressOf: { _ in nil },
      writeOnlyChanges: writeOnlyChanges
    ) { items in
      onPush(items)
      return RemoteCatalogProgressPushResult(session: (), failures: [])
    }
  }
}
func refreshLibrary(_ title: String = "Books") -> Library {
  Library(
    id: SourceType.GRIMMORY.remoteLibraryId("books"), sourceType: .GRIMMORY, title: title,
    remoteId: "books", contentType: .BOOKS)
}
func book(_ id: String) -> ReadableItem {
  ReadableItem(
    id: SourceType.GRIMMORY.remoteItemId(id), sourceType: .GRIMMORY,
    libraryId: SourceType.GRIMMORY.remoteLibraryId("books"), remoteId: id, title: "Book \(id)",
    format: .EPUB,
    pageCount: 300, coverUrl: "https://grimmory.example/api/v1/media/book/\(id)/cover",
    description: String(repeating: "A long description. ", count: 60), addedAtEpochMillis: 10,
    bookMetadata: BookMetadata(author: "Author \(id)", genres: ["Fiction"], tags: ["Paris"]))
}
func storedCatalog(_ books: [ReadableItem], _ writtenAt: Int64) -> StoredRemoteCatalog {
  StoredRemoteCatalog(
    libraries: [refreshLibrary().toEntity()],
    items: books.map { $0.toEntity(updatedAtEpochMillis: writtenAt) })
}
