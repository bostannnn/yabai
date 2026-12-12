import AppCore
import CoreModel
import FeatureReaderCore
import Testing

struct AppReaderNextItemResolverTest {
  private let store = PendingStore()
  private var resolver: AppReaderNextItemResolver {
    .init(
      libraryStateAssembler: .init(
        localDocumentRepository: LibraryTestDocuments(),
        remoteDownloadDataSources: []), readerSessionStore: store)
  }
  private let first = issue("1"), second = issue("2"), third = issue("3")

  @Test("next item resolution uses fresh session progress instead of stale ui summaries")
  func freshProgress() throws {
    store.progressByItemIdFlow.set([
      second.id: .init(
        itemId: second.id, locatorType: .PAGE, page: 27, isFinished: true,
        syncState: .CLEAN, updatedAtEpochMillis: 1_000)
    ])
    #expect(try resolver.nextUnreadAfter(currentItem: first, items: [first, second, third]) == third)
  }

  @Test("next item resolution follows active ordered item scope")
  func followsOrder() throws {
    #expect(
      try resolver.nextUnreadAfter(
        currentItem: first, items: [first, second, third],
        orderedItemIds: [first.id, third.id, second.id]) == third)
  }

  @Test("next item resolution does not fall back outside active ordered item scope")
  func respectsEnd() throws {
    #expect(
      try resolver.nextUnreadAfter(
        currentItem: second, items: [first, second, third],
        orderedItemIds: [first.id, second.id]) == nil)
  }
}

private func issue(_ id: String) -> ReadableItem {
  .init(
    id: SourceType.KAVITA.remoteItemId(id), sourceType: .KAVITA,
    libraryId: SourceType.KAVITA.remoteLibraryId("library"), remoteId: id,
    remoteFileType: "series-7", title: "One Piece \(id)", format: .CBZ, pageCount: 28,
    comicMetadata: .init(series: "One Piece", issueTitle: "Issue \(id)", issueNumber: id))
}
